import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Names the user gives to customer numbers, kept on this phone only.
///
/// Keyed by the customer's number; a blank name removes the entry and the
/// Customers tab falls back to showing the number again.
class CustomerNames extends ChangeNotifier {
  CustomerNames({required this.userId, FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final String userId;
  final FlutterSecureStorage _storage;

  Map<String, String> _names = const {};
  bool _loaded = false;

  String get _key => 'ev_customer_names_$userId';

  /// Current map; safe to read before [load] finishes (returns an empty map).
  Map<String, String> get names => _names;

  bool get loaded => _loaded;

  String? nameFor(String number) => _names[number];

  Future<void> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _names = {
            for (final entry in decoded.entries)
              if (entry.value is String && (entry.value as String).trim().isNotEmpty)
                entry.key.toString(): (entry.value as String).trim(),
          };
        }
      }
    } catch (_) {
      // A corrupt value must never block the Customers tab.
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> setName(String number, String name) async {
    if (number.isEmpty) return;
    final clean = name.trim();
    final next = Map<String, String>.from(_names);
    if (clean.isEmpty) {
      next.remove(number);
    } else {
      next[number] = clean;
    }
    _names = next;
    notifyListeners();
    try {
      await _storage.write(key: _key, value: jsonEncode(_names));
    } catch (_) {
      // Keep the name for this session if storage is unavailable.
    }
  }
}
