import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';

/// Keeps the signed-in session in Android's encrypted storage and validates it
/// against the backend on launch. Offline launches keep the cached user so the
/// local SMS records remain usable.
class SessionController extends ChangeNotifier {
  SessionController({required this.api, FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'ev_token';
  static const _userKey = 'ev_user';

  final ApiClient api;
  final FlutterSecureStorage _storage;

  User? user;
  bool loading = true;
  bool offline = false;
  String? error;

  Future<void> restore() async {
    loading = true;
    notifyListeners();
    try {
      final token = await _storage.read(key: _tokenKey);
      final cached = await _storage.read(key: _userKey);
      if (token == null || token.isEmpty) {
        loading = false;
        notifyListeners();
        return;
      }
      api.token = token;
      try {
        user = await api.me();
        offline = false;
        await _saveUser(user!);
      } on ApiException catch (e) {
        if (e.isUnauthorized) {
          await _clear();
          user = null;
        } else if (cached != null) {
          user = User.fromJson(jsonDecode(cached) as Map<String, dynamic>);
          offline = true;
          error = e.message;
        } else {
          error = e.message;
        }
      }
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> login(String username, String password) async {
    final result = await api.login(username, password);
    api.token = result.token;
    user = result.user;
    offline = false;
    error = null;
    await _storage.write(key: _tokenKey, value: result.token);
    await _saveUser(result.user);
    notifyListeners();
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    await api.changePassword(currentPassword, newPassword);
    if (user != null) {
      user = user!.copyWith(mustChangePassword: false);
      await _saveUser(user!);
      notifyListeners();
    }
  }

  Future<void> refreshUser() async {
    try {
      user = await api.me();
      offline = false;
      await _saveUser(user!);
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await logout(remote: false);
        return;
      }
      offline = true;
      error = e.message;
    }
    notifyListeners();
  }

  Future<void> logout({bool remote = true}) async {
    if (remote) await api.logout();
    await _clear();
    api.token = null;
    user = null;
    offline = false;
    error = null;
    notifyListeners();
  }

  Future<void> _saveUser(User value) =>
      _storage.write(key: _userKey, value: jsonEncode(value.toJson()));

  Future<void> _clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}
