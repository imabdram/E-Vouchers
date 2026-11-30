import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int status;
  final String message;

  ApiException(this.status, this.message);

  bool get isNetwork => status == 0;
  bool get isUnauthorized => status == 401;

  @override
  String toString() => message;
}

class User {
  final String id;
  final String username;
  final String? email;
  final String role;
  final bool isActive;
  final bool mustChangePassword;

  const User({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    required this.isActive,
    required this.mustChangePassword,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        username: json['username'] as String,
        email: json['email'] as String?,
        role: json['role'] as String? ?? 'user',
        isActive: json['isActive'] as bool? ?? true,
        mustChangePassword: json['mustChangePassword'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'role': role,
        'isActive': isActive,
        'mustChangePassword': mustChangePassword,
      };

  User copyWith({bool? mustChangePassword}) => User(
        id: id,
        username: username,
        email: email,
        role: role,
        isActive: isActive,
        mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      );
}

class ApiClient {
  ApiClient({
    String? baseUrl,
  }) : baseUrl = baseUrl ??
            const String.fromEnvironment(
              'API_BASE_URL',
              defaultValue: 'http://10.0.2.2:8787',
            );

  final String baseUrl;
  String? token;

  Map<String, String> _headers({bool auth = true}) => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (auth && token != null) 'Authorization': 'Bearer $token',
        'X-Client': 'android',
      };

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      late http.Response response;
      if (method == 'GET') {
        response = await http.get(uri, headers: _headers(auth: auth)).timeout(const Duration(seconds: 20));
      } else if (method == 'PATCH') {
        response = await http
            .patch(uri, headers: _headers(auth: auth), body: jsonEncode(body ?? {}))
            .timeout(const Duration(seconds: 20));
      } else {
        response = await http
            .post(uri, headers: _headers(auth: auth), body: jsonEncode(body ?? {}))
            .timeout(const Duration(seconds: 20));
      }

      final decoded = response.body.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode >= 400) {
        throw ApiException(
          response.statusCode,
          decoded['error'] as String? ?? 'Request failed (${response.statusCode}).',
        );
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on SocketException {
      throw ApiException(0, 'No internet connection. Your data is saved on the phone.');
    } on TimeoutException {
      throw ApiException(0, 'The server took too long to answer. Try again.');
    } on FormatException {
      throw ApiException(0, 'The server returned an unexpected response.');
    }
  }

  Future<({String token, User user})> login(String username, String password) async {
    final json = await _request(
      'POST',
      '/api/auth/login',
      auth: false,
      body: {'username': username, 'password': password, 'client': 'android'},
    );
    return (
      token: json['token'] as String,
      user: User.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<User> me() async {
    final json = await _request('GET', '/api/auth/me');
    return User.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await _request('POST', '/api/auth/logout');
    } on ApiException {
      // Clearing the local session is enough if the server is unreachable.
    }
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    await _request('POST', '/api/auth/change-password', body: {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
  }

  Future<Map<String, dynamic>> forgotPassword(String email) =>
      _request('POST', '/api/auth/forgot-password', auth: false, body: {'email': email});

  Future<Map<String, dynamic>> pushTransactions(List<Map<String, dynamic>> transactions) =>
      _request('POST', '/api/sync/transactions', body: {'transactions': transactions});

  Future<List<Map<String, dynamic>>> fetchTransactions({String? kind}) async {
    final today = DateTime.now().toUtc();
    final to = '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final json = await _request(
      'GET',
      '/api/me/transactions?from=2000-01-01&to=$to&limit=1000${kind == null ? '' : '&kind=$kind'}',
    );
    return (json['transactions'] as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }
}
