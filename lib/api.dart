import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const sbUrl = 'https://vkfexceitwjmxncwceqb.supabase.co';
// Public anon key (same one the web platform ships in its pages).
const sbKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZrZmV4Y2VpdHdqbXhuY3djZXFiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTAzMzY5MTEsImV4cCI6MjEwNTkxMjkxMX0.6ArXtykrZhdNInphpg_LQTIvULkpwnnlzHA3dKhrNoI';

class LoginResult {
  final bool ok;
  final String kind; // wrong | rate | net | server | blocked | ''
  final String token;
  final Map<String, dynamic> profile;
  String statusToken = '';
  LoginResult.ok(this.token, this.profile)
      : ok = true,
        kind = '';
  LoginResult.fail(this.kind)
      : ok = false,
        token = '',
        profile = const {};
}

/// Same call the website's login makes: rpc/trainee_login.
Future<LoginResult> login(String u, String p) async {
  try {
    final uname = u.contains('@') ? u : '$u@thabit.com';
    final r = await http.post(
      Uri.parse('$sbUrl/rest/v1/rpc/trainee_login'),
      headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': 'application/json'},
      body: jsonEncode({'p_username': uname, 'p_password': p}),
    );
    dynamic d;
    try {
      d = jsonDecode(r.body);
    } catch (_) {}
    final good = r.statusCode >= 200 && r.statusCode < 300;
    if (good && d is Map && d['token'] != null) {
      return LoginResult.ok(d['token'] as String, Map<String, dynamic>.from((d['profile'] as Map?) ?? {}));
    }
    if (good && d is Map && d['blocked'] != null) return LoginResult.fail('blocked')..statusToken = '${d['status_token'] ?? ''}';
    if (d is Map && d['message'] == 'too_many_attempts') return LoginResult.fail('rate');
    if (!good) return LoginResult.fail('server');
    return LoginResult.fail('wrong');
  } catch (_) {
    return LoginResult.fail('net');
  }
}

class Session {
  static Future<void> save(String token, Map<String, dynamic> profile) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('token', token);
    await sp.setString('profile', jsonEncode(profile));
  }

  static Future<(String, Map<String, dynamic>)?> load() async {
    final sp = await SharedPreferences.getInstance();
    final tk = sp.getString('token');
    if (tk == null || tk.isEmpty) return null;
    Map<String, dynamic> pr = {};
    try {
      pr = Map<String, dynamic>.from(jsonDecode(sp.getString('profile') ?? '{}') as Map);
    } catch (_) {}
    return (tk, pr);
  }

  static Future<void> clear() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove('token');
    await sp.remove('profile');
  }
}

/// True when a trainee with this username (without @thabit.com) exists.
Future<bool> usernameExists(String u) async {
  try {
    final r = await http.post(
      Uri.parse('$sbUrl/rest/v1/rpc/trainee_username_exists'),
      headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': 'application/json'},
      body: jsonEncode({'p_user': u}),
    );
    return r.statusCode == 200 && r.body.trim() == 'true';
  } catch (_) {
    return false;
  }
}

class StaffSession {
  final String access, refresh, role;
  final int exp; // epoch seconds
  StaffSession(this.access, this.refresh, this.role, this.exp);
}

class StaffAttempt {
  final StaffSession? ok;
  final String? access, factor; // set when a 6-digit authenticator code is still needed
  const StaffAttempt({this.ok, this.access, this.factor});
}

Map<String, String> get _hd => {'apikey': sbKey, 'Content-Type': 'application/json'};

Future<StaffSession?> _finishStaff(Map<String, dynamic> j) async {
  final at = j['access_token'] as String?;
  if (at == null) return null;
  final rr = await http.post(Uri.parse('$sbUrl/rest/v1/rpc/my_role'), headers: {..._hd, 'Authorization': 'Bearer $at'}, body: '{}');
  if (rr.statusCode != 200) return null;
  final role = jsonDecode(rr.body);
  if (role != 'admin' && role != 'trainer') return null;
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + ((j['expires_in'] as num?)?.toInt() ?? 3600);
  final s = StaffSession(at, (j['refresh_token'] as String?) ?? '', role as String, exp);
  await StaffStore.save(s);
  return s;
}

/// Email + password through Supabase Auth, then my_role (admin / trainer). If the account has a verified
/// authenticator (TOTP) factor, the caller must ask for the code and finish with [staffMfa].
Future<StaffAttempt> staffLogin(String email, String pass) async {
  try {
    final r = await http.post(Uri.parse('$sbUrl/auth/v1/token?grant_type=password'), headers: _hd, body: jsonEncode({'email': email, 'password': pass}));
    if (r.statusCode != 200) return const StaffAttempt();
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final at = j['access_token'] as String?;
    if (at == null) return const StaffAttempt();
    final u = await http.get(Uri.parse('$sbUrl/auth/v1/user'), headers: {..._hd, 'Authorization': 'Bearer $at'});
    if (u.statusCode == 200) {
      final fs = ((jsonDecode(u.body) as Map)['factors'] as List?) ?? [];
      for (final f in fs) {
        if (f is Map && f['factor_type'] == 'totp' && f['status'] == 'verified') return StaffAttempt(access: at, factor: '${f['id']}');
      }
    }
    return StaffAttempt(ok: await _finishStaff(j));
  } catch (_) {
    return const StaffAttempt();
  }
}

Future<StaffSession?> staffMfa(String access, String factor, String code) async {
  try {
    final h = {..._hd, 'Authorization': 'Bearer $access'};
    final c = await http.post(Uri.parse('$sbUrl/auth/v1/factors/$factor/challenge'), headers: h, body: '{}');
    if (c.statusCode != 200) return null;
    final cid = (jsonDecode(c.body) as Map)['id'];
    final v = await http.post(Uri.parse('$sbUrl/auth/v1/factors/$factor/verify'), headers: h, body: jsonEncode({'challenge_id': cid, 'code': code}));
    if (v.statusCode != 200) return null;
    return _finishStaff(jsonDecode(v.body) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

class StaffStore {
  static Future<void> save(StaffSession s) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('staff', jsonEncode({'a': s.access, 'r': s.refresh, 'role': s.role, 'e': s.exp}));
  }

  static Future<StaffSession?> load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString('staff');
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      var s = StaffSession(m['a'] as String, m['r'] as String, m['role'] as String, (m['e'] as num).toInt());
      if (s.exp - 60 < DateTime.now().millisecondsSinceEpoch ~/ 1000) {
        final r = await http.post(Uri.parse('$sbUrl/auth/v1/token?grant_type=refresh_token'), headers: {'apikey': sbKey, 'Content-Type': 'application/json'}, body: jsonEncode({'refresh_token': s.refresh}));
        if (r.statusCode != 200) {
          await clear();
          return null;
        }
        final j = jsonDecode(r.body) as Map<String, dynamic>;
        s = StaffSession(j['access_token'] as String, (j['refresh_token'] as String?) ?? s.refresh, s.role, DateTime.now().millisecondsSinceEpoch ~/ 1000 + ((j['expires_in'] as num?)?.toInt() ?? 3600));
        await save(s);
      }
      return s;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove('staff');
  }
}

Future<List<Map<String, dynamic>>> adminStudents(String access) async {
  final r = await http.get(
    Uri.parse('$sbUrl/rest/v1/basic_info?select=id,trainee,status_as_of_today,subscription,session_time&order=trainee.asc'),
    headers: {'apikey': sbKey, 'Authorization': 'Bearer $access'},
  );
  if (r.statusCode != 200) return [];
  return (jsonDecode(r.body) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}
