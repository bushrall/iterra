import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small settings kept on the phone as JSON, one entry per feature. A value
/// that cannot be read is treated as missing: preferences must never stop
/// the app from opening.
class LocalPreferences {
  const LocalPreferences();

  static const settings = 'settings.v1';
  static const searches = 'searches.v1';
  static const onboarding = 'onboarding.v1';

  Future<Map<String, dynamic>> read(String key) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Iterra: $key not readable ($e)');
      return {};
    }
  }

  Future<void> write(String key, Map<String, Object?> value) async {
    try {
      await (await SharedPreferences.getInstance()).setString(key, jsonEncode(value));
    } catch (e) {
      debugPrint('Iterra: $key not saved ($e)');
    }
  }

  Future<void> remove(String key) async {
    try {
      await (await SharedPreferences.getInstance()).remove(key);
    } catch (e) {
      debugPrint('Iterra: $key not removed ($e)');
    }
  }
}
