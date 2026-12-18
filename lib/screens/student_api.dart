import 'dart:convert';
import 'package:http/http.dart' as http;
import '../api.dart';

/// Calls the same trainee_* functions the website uses, with the student's own session token.
Future<dynamic> trpc(String fn, String token, [Map<String, dynamic> args = const {}]) async {
  final r = await http.post(
    Uri.parse('$sbUrl/rest/v1/rpc/$fn'),
    headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': 'application/json'},
    body: jsonEncode({'p_token': token, ...args}),
  );
  if (r.statusCode < 200 || r.statusCode >= 300) throw Exception('server ${r.statusCode}');
  return jsonDecode(r.body);
}
