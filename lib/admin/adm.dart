import 'dart:convert';
import 'package:http/http.dart' as http;
import '../api.dart';

num nn(dynamic v) => v is num ? v : (num.tryParse('${v ?? ''}') ?? 0);
String ss(dynamic v) => v == null ? '' : '$v';

String fB(num n) {
  var v = n.toDouble();
  const u = ['B', 'KB', 'MB', 'GB', 'TB'];
  var i = 0;
  while (v >= 1024 && i < 4) {
    v /= 1024;
    i++;
  }
  return '${i > 0 ? v.toStringAsFixed(v < 10 ? 2 : 1) : v.round()} ${u[i]}';
}

String fT(num s) {
  final x = s.round();
  final h = x ~/ 3600, m = (x % 3600) ~/ 60;
  return h > 0 ? '${h}h ${m}m' : (m > 0 ? '${m}m' : '${x}s');
}

double pc(num x, num t) => t > 0 ? (x / t * 1000).round() / 10 : 0;
String egp(num n) => '${n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')} ج';
String f1(num n) => ((n * 10).round() / 10).toString();

/// Calls to Supabase as the signed-in staff member (the token is refreshed when needed).
class Adm {
  static Future<Map<String, String>> _h() async {
    final s = await StaffStore.load();
    if (s == null) throw Exception('الجلسة انتهت، سجّل دخول تاني.');
    return {'apikey': sbKey, 'Authorization': 'Bearer ${s.access}', 'Content-Type': 'application/json'};
  }

  static Future<dynamic> get(String path) async {
    final r = await http.get(Uri.parse('$sbUrl/rest/v1/$path'), headers: await _h());
    if (r.statusCode >= 300) throw Exception(r.body.length > 160 ? r.body.substring(0, 160) : r.body);
    return jsonDecode(r.body);
  }

  /// Short-lived link for a private storage object (admin only).
  static Future<String?> signedUrl(String bucket, String path) async {
    final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/sign/$bucket/$path'), headers: await _h(), body: jsonEncode({'expiresIn': 600}));
    if (r.statusCode >= 300) return null;
    final u = ss((jsonDecode(r.body) as Map)['signedURL']);
    return u.isEmpty ? null : '$sbUrl/storage/v1$u';
  }

  static Future<dynamic> rpc(String name, [Map<String, dynamic>? body]) async {
    final r = await http.post(Uri.parse('$sbUrl/rest/v1/rpc/$name'), headers: await _h(), body: jsonEncode(body ?? {}));
    if (r.statusCode >= 300) throw Exception(r.body.length > 160 ? r.body.substring(0, 160) : r.body);
    return r.body.isEmpty ? null : jsonDecode(r.body);
  }

  static Future<dynamic> postRet(String path, dynamic body) async {
    final r = await http.post(Uri.parse('$sbUrl/rest/v1/$path'), headers: {...await _h(), 'Prefer': 'return=representation'}, body: jsonEncode(body));
    if (r.statusCode >= 300) throw Exception(r.body.length > 160 ? r.body.substring(0, 160) : r.body);
    return jsonDecode(r.body);
  }

  static Future<void> post(String path, dynamic body) async {
    final r = await http.post(Uri.parse('$sbUrl/rest/v1/$path'), headers: {...await _h(), 'Prefer': 'return=minimal'}, body: jsonEncode(body));
    if (r.statusCode >= 300) throw Exception(r.body.length > 160 ? r.body.substring(0, 160) : r.body);
  }

  /// Exact row count of a table query (Content-Range), so we can prove nothing is missing.
  static Future<int> count(String path) async {
    final r = await http.get(Uri.parse('$sbUrl/rest/v1/$path'), headers: {...await _h(), 'Prefer': 'count=exact', 'Range': '0-0'});
    final m = RegExp(r'/(\d+)$').firstMatch(r.headers['content-range'] ?? '');
    return m == null ? -1 : int.parse(m[1]!);
  }

  /// Every row, 1000 at a time (PostgREST caps one reply at 1000).
  static Future<List<Map<String, dynamic>>> all(String path) async {
    final out = <Map<String, dynamic>>[];
    for (var o = 0;; o += 1000) {
      final d = await get('$path&limit=1000&offset=$o') as List;
      out.addAll(d.map((e) => Map<String, dynamic>.from(e as Map)));
      if (d.length < 1000) break;
    }
    return out;
  }

  /// Insert, or update when the primary key already exists.
  static Future<void> upsert(String path, Map<String, dynamic> body) async {
    final h = await _h();
    final r = await http.post(Uri.parse('$sbUrl/rest/v1/$path'), headers: {...h, 'Prefer': 'resolution=merge-duplicates,return=minimal'}, body: jsonEncode(body));
    if (r.statusCode >= 300) throw Exception(r.body.length > 160 ? r.body.substring(0, 160) : r.body);
  }

  static Future<void> delete(String path) async {
    final r = await http.delete(Uri.parse('$sbUrl/rest/v1/$path'), headers: await _h());
    if (r.statusCode >= 300) throw Exception(r.body.length > 160 ? r.body.substring(0, 160) : r.body);
  }

  static Future<void> patch(String path, Map<String, dynamic> body) async {
    final r = await http.patch(Uri.parse('$sbUrl/rest/v1/$path'), headers: {...await _h(), 'Prefer': 'return=minimal'}, body: jsonEncode(body));
    if (r.statusCode >= 300) throw Exception(r.body.length > 160 ? r.body.substring(0, 160) : r.body);
  }
}

/// Shared look of the admin cards (same dark glass as the website).
const kCardBg = 0x14FFFFFF;
