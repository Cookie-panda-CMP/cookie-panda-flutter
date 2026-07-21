/// IAB TCF v2.2 core string encoder (on-device).
///
/// 1:1 Dart port of `sdks/web/src/tcf/encoder.ts`. Mobile / CTV apps decide
/// consent offline, so the TC string is built on-device rather than fetched.
/// Parity with the web encoder (and therefore spec-validity via `@iabtcf/core`)
/// is locked by `test/tcf_encoder_test.dart`, which asserts byte-identical
/// output against vectors generated from the verified web encoder.
library;

import 'bitstream.dart';

class TcfInput {
  final int cmpId; // assigned by IAB Europe (0 = unregistered, dev only)
  final int cmpVersion;
  final String consentLanguage; // 2-letter ISO 639-1, uppercase
  final String publisherCountryCode; // 2-letter ISO 3166-1, uppercase
  final int vendorListVersion;
  final int tcfPolicyVersion; // 5 for TCF v2.3 (4 = legacy v2.2)
  final bool isServiceSpecific;
  final Set<int> purposeConsents;
  final Set<int> purposeLITransparency;
  final Set<int> specialFeatureOptIns;
  final bool purposeOneTreatment;
  final bool useNonStandardStacks;
  final Set<int> vendorConsents;
  final Set<int> vendorLI;
  final Set<int> disclosedVendors;
  final DateTime? created;
  final DateTime? lastUpdated;

  const TcfInput({
    required this.cmpId,
    required this.cmpVersion,
    required this.consentLanguage,
    required this.publisherCountryCode,
    required this.vendorListVersion,
    this.tcfPolicyVersion = 5,
    this.isServiceSpecific = true,
    this.purposeConsents = const {},
    this.purposeLITransparency = const {},
    this.specialFeatureOptIns = const {},
    this.purposeOneTreatment = false,
    this.useNonStandardStacks = false,
    this.vendorConsents = const {},
    this.vendorLI = const {},
    this.disclosedVendors = const {},
    this.created,
    this.lastUpdated,
  });
}

// Field widths (bits) — must match encoder.ts.
const int _wVersion = 6;
const int _wCreated = 36;
const int _wLastUpdated = 36;
const int _wCmpId = 12;
const int _wCmpVersion = 12;
const int _wConsentScreen = 6;
const int _wVendorListVersion = 12;
const int _wTcfPolicyVersion = 6;
const int _wSpecialFeatureOptIns = 12;
const int _wPurposeConsents = 24;
const int _wPurposeLiTransparency = 24;
const int _wPublisherRestrictions = 12;
const int _wMaxVendorId = 16;
const int _wIsRangeEncoding = 1;

/// TCF stores timestamps as deciseconds since 1970-01-01T00:00:00Z.
int _deciseconds(DateTime d) => d.millisecondsSinceEpoch ~/ 100;

int _maxId(Set<int> set) {
  var m = 0;
  for (final v in set) {
    if (v > m) m = v;
  }
  return m;
}

/// Write a vendor section as a bitfield (encoding = 0).
void _writeVendorSection(BitWriter w, Set<int> consents) {
  final max = _maxId(consents);
  w.writeInt(max, _wMaxVendorId);
  w.writeInt(0, _wIsRangeEncoding); // 0 = bitfield
  for (var id = 1; id <= max; id++) {
    w.writeBool(consents.contains(id));
  }
}

/// Encode the TCF core segment (+ Disclosed Vendors segment) into a TC string.
String encodeTcfCore(TcfInput input) {
  final now = DateTime.now();
  final w = BitWriter();

  w.writeInt(2, _wVersion);
  w.writeInt(_deciseconds(input.created ?? now), _wCreated);
  w.writeInt(_deciseconds(input.lastUpdated ?? input.created ?? now), _wLastUpdated);
  w.writeInt(input.cmpId, _wCmpId);
  w.writeInt(input.cmpVersion, _wCmpVersion);
  w.writeInt(0, _wConsentScreen); // 0 = banner default
  w.writeAlpha2(input.consentLanguage);
  w.writeInt(input.vendorListVersion, _wVendorListVersion);
  w.writeInt(input.tcfPolicyVersion, _wTcfPolicyVersion);
  w.writeBool(input.isServiceSpecific);
  w.writeBool(input.useNonStandardStacks);
  w.writeBitfield(input.specialFeatureOptIns, _wSpecialFeatureOptIns);
  w.writeBitfield(input.purposeConsents, _wPurposeConsents);
  w.writeBitfield(input.purposeLITransparency, _wPurposeLiTransparency);
  w.writeBool(input.purposeOneTreatment);
  w.writeAlpha2(input.publisherCountryCode);

  _writeVendorSection(w, input.vendorConsents);
  _writeVendorSection(w, input.vendorLI);

  w.writeInt(0, _wPublisherRestrictions); // PubRestrictions count = 0

  var out = base64UrlEncode(w.toBytes());

  // Disclosed Vendors segment (segmentType = 1) — the full disclosure set.
  if (input.disclosedVendors.isNotEmpty) {
    final seg = BitWriter();
    seg.writeInt(1, 3); // segment type 1
    _writeVendorSection(seg, input.disclosedVendors);
    out += '.${base64UrlEncode(seg.toBytes())}';
  }

  return out;
}

/// Maps the coarse 4-category model to TCF purposes. Mirrors
/// `CATEGORY_TO_PURPOSES` in encoder.ts.
const Map<String, List<int>> categoryToPurposes = {
  'necessary': [1],
  'preferences': [],
  'analytics': [7, 8, 9, 10],
  'advertising': [2, 3, 4, 5, 6, 11],
};

/// Build a purpose-consent set from category choices.
Set<int> purposesFromCategories(Map<String, bool> categories) {
  final out = <int>{};
  categories.forEach((cat, on) {
    if (!on) return;
    for (final p in categoryToPurposes[cat] ?? const <int>[]) {
      out.add(p);
    }
  });
  return out;
}
