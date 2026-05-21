import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'types.dart';

/// Persistent storage for consent state + IAB TCF/GPP keys.
///
/// Uses `shared_preferences` which writes to NSUserDefaults (iOS) and
/// SharedPreferences (Android) under the hood — the same backing store the
/// IAB Mobile In-App TCF spec mandates. (See limitations note in README:
/// shared_preferences prefixes some keys with `flutter.`. v0.2 will use a
/// platform channel to write the IABTCF_* / IABGPP_* keys with no prefix,
/// which is what ad SDKs actually read.)
class CookiePandaStorage {
  static const _kSubject = 'cookiepanda_subject';
  static const _kConsent = 'cookiepanda_consent';

  // IAB-mandated keys that ad SDKs read. We populate them on best-effort.
  static const _kIabTcfCmpSdkId = 'IABTCF_CmpSdkID';
  static const _kIabTcfCmpSdkVersion = 'IABTCF_CmpSdkVersion';
  static const _kIabTcfPolicyVersion = 'IABTCF_PolicyVersion';
  static const _kIabTcfGdprApplies = 'IABTCF_gdprApplies';
  static const _kIabTcfTcString = 'IABTCF_TCString';
  static const _kIabTcfPurposeConsents = 'IABTCF_PurposeConsents';
  // IAB GPP keys — read by the same ad-SDK ecosystem to learn which US/state
  // signals apply. The spec is "IABGPP_HDR_GppString" + "IABGPP_GppSID".
  static const _kIabGppString = 'IABGPP_HDR_GppString';
  static const _kIabGppSID = 'IABGPP_GppSID';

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

  static Future<void> save({
    required ConsentCategories categories,
    required String tcString,
    required bool gdprApplies,
    String gppString = '',
    List<int> gppSid = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // Our own stored consent (a JSON blob we own + read on next launch).
    await prefs.setString(_kConsent, jsonEncode({
      'categories': categories.toMap(),
      'recorded_at': DateTime.now().toUtc().toIso8601String(),
      'source': 'flutter',
    }));

    // IAB-mandated keys (best effort — see class doc).
    await prefs.setInt(_kIabTcfCmpSdkId, 0); // 0 = unregistered; replace when IAB assigns
    await prefs.setInt(_kIabTcfCmpSdkVersion, 1);
    await prefs.setInt(_kIabTcfPolicyVersion, 4);
    await prefs.setInt(_kIabTcfGdprApplies, gdprApplies ? 1 : 0);
    await prefs.setString(_kIabTcfTcString, tcString);

    // PurposeConsents is a 24-char "1"/"0" string. We map our categories
    // to a coarse purpose set; the encoder in the Web SDK does the real thing.
    final purposeBits = StringBuffer();
    for (var i = 1; i <= 24; i++) {
      purposeBits.write(_purposeBit(i, categories));
    }
    await prefs.setString(_kIabTcfPurposeConsents, purposeBits.toString());

    // GPP — same pattern, only written when we have a GPP string. The SID
    // list is encoded as underscore-joined section IDs per the IAB Mobile
    // In-App GPP spec ("IABGPP_GppSID = 7_8").
    if (gppString.isNotEmpty) {
      await prefs.setString(_kIabGppString, gppString);
      await prefs.setString(_kIabGppSID, gppSid.join('_'));
    } else {
      await prefs.remove(_kIabGppString);
      await prefs.remove(_kIabGppSID);
    }
  }

  /// Category → TCF purpose mapping (matches sdks/web/src/tcf/encoder.ts).
  static String _purposeBit(int purposeId, ConsentCategories c) {
    const necessary = [1];
    const analytics = [7, 8, 9, 10];
    const advertising = [2, 3, 4, 5, 6, 11];
    if (necessary.contains(purposeId)) return c.necessary ? '1' : '0';
    if (analytics.contains(purposeId)) return c.analytics ? '1' : '0';
    if (advertising.contains(purposeId)) return c.advertising ? '1' : '0';
    return '0';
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
  }

  static String _newUuid() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    // RFC 4122 v4 markers
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
