import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

class ApiError implements Exception {
  ApiError(this.message, this.status);
  final String message;
  final int status;
  bool get signedOut => status == 401 && message == 'signed_out';
  @override
  String toString() => message;
}

/// Talks to the same Movie Night server as the website (one persistent connection).
class Api {
  Api(this.token);
  String? token;
  final http.Client _client = http.Client();

  Future<Map<String, dynamic>> call(String path, [Map<String, dynamic>? body]) async {
    final uri = Uri.parse('$kApiBase$path');
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    http.Response r;
    try {
      r = body == null
          ? await _client.get(uri, headers: headers).timeout(const Duration(seconds: 20))
          : await _client.post(uri, headers: headers, body: jsonEncode(body)).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw ApiError('The server is taking too long — check your internet', 0);
    } catch (_) {
      throw ApiError("Can't reach the server — check your internet", 0);
    }
    Map<String, dynamic> data = const {};
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is Map<String, dynamic>) data = d;
    } catch (_) {}
    if (r.statusCode == 401 && data['error'] == 'signed_out') throw ApiError('signed_out', 401);
    if (r.statusCode < 200 || r.statusCode >= 300) throw ApiError('${data['error'] ?? 'Something went wrong'}', r.statusCode);
    return data;
  }
}
