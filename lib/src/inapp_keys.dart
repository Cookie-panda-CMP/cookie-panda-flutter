/// IAB-standard `IABTCF_*` in-app storage keys.
///
/// Mobile / CTV ad SDKs read consent from these keys. The map produced by
/// [buildIabTcfKeys] mirrors `writeInAppStorage` in `sdks/web/src/tcf/api.ts`
/// (same key names + binary-string formats), so the same consent reads
/// identically on web and native.
///
/// IMPORTANT: these MUST be written WITHOUT the legacy `flutter.` key prefix or
/// no ad SDK will find them — hence [writeIabTcfKeys] uses `SharedPreferencesAsync`
/// (which stores raw keys) rather than the prefixed legacy `SharedPreferences`.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// IAB in-app binary string: char at index n-1 is '1' iff id n is in [set].
String bitString(Set<int> set, int length) {
  final b = StringBuffer();
  for (var i = 1; i <= length; i++) {
    b.write(set.contains(i) ? '1' : '0');
  }
  return b.toString();
}

int _maxId(Set<int> set) {
  var m = 0;
  for (final v in set) {
    if (v > m) m = v;
  }
  return m;
}

/// Build the `IABTCF_*` key/value map. Pure — unit-testable without a platform.
Map<String, Object> buildIabTcfKeys({
  required String tcString,
  required String addtlConsent,
  required bool gdprApplies,
  required int cmpId,
  required int cmpVersion,
  required String publisherCC,
  required Set<int> purposeConsents,
  Set<int> purposeLegitimateInterests = const {},
  Set<int> specialFeatureOptIns = const {},
  Set<int> vendorConsents = const {},
  Set<int> vendorLegitimateInterests = const {},
  bool purposeOneTreatment = false,
  bool useNonStandardStacks = false,
}) {
  return <String, Object>{
    'IABTCF_CmpSdkID': cmpId,
    'IABTCF_CmpSdkVersion': cmpVersion,
    'IABTCF_PolicyVersion': 5,
    'IABTCF_gdprApplies': gdprApplies ? 1 : 0,
    'IABTCF_PublisherCC': publisherCC,
    'IABTCF_PurposeOneTreatment': purposeOneTreatment ? 1 : 0,
    'IABTCF_UseNonStandardStacks': useNonStandardStacks ? 1 : 0,
    'IABTCF_TCString': tcString,
    'IABTCF_AddtlConsent': addtlConsent,
    'IABTCF_PurposeConsents': bitString(purposeConsents, 24),
    'IABTCF_PurposeLegitimateInterests': bitString(purposeLegitimateInterests, 24),
    'IABTCF_SpecialFeaturesOptIns': bitString(specialFeatureOptIns, 12),
    'IABTCF_VendorConsents': bitString(vendorConsents, _maxId(vendorConsents)),
    'IABTCF_VendorLegitimateInterests': bitString(vendorLegitimateInterests, _maxId(vendorLegitimateInterests)),
  };
}

/// Persist the keys via `SharedPreferencesAsync` (no `flutter.` prefix), so
/// native ad SDKs read them. Best-effort; storage errors are swallowed.
Future<void> writeIabTcfKeys(Map<String, Object> keys) async {
  try {
    final prefs = SharedPreferencesAsync();
    for (final entry in keys.entries) {
      final v = entry.value;
      if (v is int) {
        await prefs.setInt(entry.key, v);
      } else {
        await prefs.setString(entry.key, v.toString());
      }
    }
  } catch (_) {
    /* storage unavailable (private mode, or no platform binding in tests) —
       the consent record + our own stored state still persist */
  }
}
