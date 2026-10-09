/// First-party storage: our own consent blob + a stable subject id.
///
/// The IAB-standard `IABTCF_*` keys that ad SDKs read are written separately by
/// `inapp_keys.dart` via `SharedPreferencesAsync` (unprefixed). This file holds
/// only Cookie Panda's own state, which we read back on the next launch.
library;

import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'gpp.dart' show GppOutput, writeIabGppKeys;
import 'types.dart';

class CookiePandaStorage {
  static const _kSubject = 'cookiepanda_subject';
  static const _kConsent = 'cookiepanda_consent';

  static String? _cachedSubject;

  static Future<String> getOrCreateSubjectId() async {
    if (_cachedSubject != null) return _cachedSubject!;
    final prefs = await SharedPreferences.getInstance();
    var subject = prefs.getString(_kSubject);
    if (subject == null) {
      subject = _newUuid();
      await prefs.setString(_kSubject, subject);
    }
    _cachedSubject = subject;
    return subject;
  }

  static Future<void> saveConsent(ConsentCategories categories) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kConsent,
      jsonEncode({
        'categories': categories.toMap(),
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
        'source': 'flutter',
      }),
    );
  }

  static Future<ConsentCategories?> loadConsent() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kConsent);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final cats = (decoded['categories'] as Map?)?.cast<String, dynamic>();
      if (cats == null) return null;
      return ConsentCategories.fromMap(cats);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kConsent);
    await writeIabGppKeys(GppOutput.empty); // no stale IABGPP_* after a reset
  }

  static String _newUuid() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // RFC 4122 v4
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
