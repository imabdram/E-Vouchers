import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The monthly target shown on Home as a progress bar.
///
/// Stored per user in the phone's encrypted storage, so it survives restarts
/// and is never uploaded to the server.
class GoalController extends ChangeNotifier {
  GoalController({required this.userId, FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final String userId;
  final FlutterSecureStorage _storage;

  double? _target;
  bool _loaded = false;

  double? get target => _target;
  bool get loaded => _loaded;

  String get _key => 'ev_goal_$userId';

  Future<void> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is num && decoded > 0) _target = decoded.toDouble();
      }
    } catch (_) {
      // A corrupt value must never block the dashboard.
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> setTarget(double? value) async {
    _target = value != null && value > 0 ? value : null;
    notifyListeners();
    // Storage is best-effort: a locked keystore or a platform without a
    // secure-storage plugin must not break the dashboard.
    try {
      if (_target == null) {
        await _storage.delete(key: _key);
      } else {
        await _storage.write(key: _key, value: jsonEncode(_target));
      }
    } catch (_) {
      // Keep the value for this session; it simply will not survive a restart.
    }
  }
}
