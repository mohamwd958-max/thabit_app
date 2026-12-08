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
    if (good && d is Map && d['blocked'] != null) return LoginResult.fail('blocked');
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
