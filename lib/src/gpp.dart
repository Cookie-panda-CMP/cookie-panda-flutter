/// IAB GPP v1.1 — header, US sections, jurisdiction → sections, and the
/// `IABGPP_*` in-app keys. A 1:1 port of the web SDK (sdks/web/src/gpp/),
/// tested against the shared IAB-generated vectors in sdks/gpp-test-vectors.json.
library;

import 'package:shared_preferences/shared_preferences.dart';

import 'inapp_keys.dart' show iabPrefsOptions;
import 'tcf/bitstream.dart';

/// Fibonacci coding: Zeckendorf bits from F(2)=1 upward, then a terminating 1.
void _writeFibonacci(BitWriter w, int n) {
  final fibs = <int>[1, 2];
  while (fibs.last <= n) {
    fibs.add(fibs[fibs.length - 1] + fibs[fibs.length - 2]);
  }
  final used = List<bool>.filled(fibs.length, false);
  var rem = n;
  var top = 0;
  for (var i = fibs.length - 1; i >= 0; i--) {
    if (fibs[i] <= rem) {
      used[i] = true;
      rem -= fibs[i];
      if (i > top) top = i;
    }
  }
  for (var i = 0; i <= top; i++) {
    w.writeBool(used[i]);
  }
  w.writeBool(true);
}

/// Type 3, Version 1, then a Fibonacci range: 12-bit NumEntries, and per entry
/// IsARange = 0 + the offset from the previous id.
String encodeGppHeader(List<int> sectionIds) {
  final ids = sectionIds.toSet().toList()..sort();
  final w = BitWriter()
    ..writeInt(3, 6)
    ..writeInt(1, 6)
    ..writeInt(ids.length, 12);
  var prev = 0;
  for (final id in ids) {
    w.writeBool(false);
    _writeFibonacci(w, id - prev);
    prev = id;
  }
  return base64UrlEncode(w.toBytes());
}

/// 0 = not applicable, 1 = yes (opted out / no consent), 2 = no.
class StateConsent {
  final int saleOptOut;
  final int sharingOptOut;
  final int targetedAdsOptOut;
  final int sensitiveDataOptOut;
  final bool knownChild;

  const StateConsent(
    this.saleOptOut,
    this.sharingOptOut,
    this.targetedAdsOptOut,
    this.sensitiveDataOptOut,
    this.knownChild,
  );

  /// Same rule as web `stateConsentFromCategories`.
  factory StateConsent.from({
    required bool advertising,
    required bool analytics,
    bool gpc = false,
    bool knownChild = false,
  }) {
    final adsRejected = !advertising || gpc;
    final out = adsRejected ? 1 : 2;
    return StateConsent(out, out, out, adsRejected && !analytics ? 1 : 2, knownChild);
  }
}

class _Layout {
  final int version;
  final bool gpc;

  /// (field name, element count); every field is 2 bits per element.
  final List<(String, int)> core;
  const _Layout(this.version, this.gpc, this.core);
}

const _mspa = [('MspaCoveredTransaction', 1), ('MspaOptOutOptionMode', 1), ('MspaServiceProviderMode', 1)];

List<(String, int)> _processing(int sensitive, int child) => [
      ('ProcessingNotice', 1), ('SaleOptOutNotice', 1), ('TargetedAdvertisingOptOutNotice', 1), ('SaleOptOut', 1),
      ('TargetedAdvertisingOptOut', 1), ('SensitiveDataProcessing', sensitive), ('KnownChildSensitiveDataConsents', child),
      ('AdditionalDataProcessingConsent', 1), ..._mspa,
    ];

/// Core-segment layouts from the IAB GPP US-section specs (ids 7–22).
final Map<int, _Layout> _sections = {
  7: const _Layout(2, true, [
    ('SharingNotice', 1), ('SaleOptOutNotice', 1), ('SharingOptOutNotice', 1), ('TargetedAdvertisingOptOutNotice', 1),
    ('SensitiveDataProcessingOptOutNotice', 1), ('SensitiveDataLimitUseNotice', 1), ('SaleOptOut', 1), ('SharingOptOut', 1),
    ('TargetedAdvertisingOptOut', 1), ('SensitiveDataProcessing', 16), ('KnownChildSensitiveDataConsents', 3),
    ('PersonalDataConsents', 1), ..._mspa,
  ]),
  8: const _Layout(1, true, [
    ('SaleOptOutNotice', 1), ('SharingOptOutNotice', 1), ('SensitiveDataLimitUseNotice', 1), ('SaleOptOut', 1),
    ('SharingOptOut', 1), ('SensitiveDataProcessing', 9), ('KnownChildSensitiveDataConsents', 2),
    ('PersonalDataConsents', 1), ..._mspa,
  ]),
  9: const _Layout(1, false, [
    ('SharingNotice', 1), ('SaleOptOutNotice', 1), ('TargetedAdvertisingOptOutNotice', 1), ('SaleOptOut', 1),
    ('TargetedAdvertisingOptOut', 1), ('SensitiveDataProcessing', 8), ('KnownChildSensitiveDataConsents', 1), ..._mspa,
  ]),
  10: const _Layout(1, true, [
    ('SharingNotice', 1), ('SaleOptOutNotice', 1), ('TargetedAdvertisingOptOutNotice', 1), ('SaleOptOut', 1),
    ('TargetedAdvertisingOptOut', 1), ('SensitiveDataProcessing', 7), ('KnownChildSensitiveDataConsents', 1), ..._mspa,
  ]),
  11: const _Layout(1, false, [
    ('SharingNotice', 1), ('SaleOptOutNotice', 1), ('TargetedAdvertisingOptOutNotice', 1),
    ('SensitiveDataProcessingOptOutNotice', 1), ('SaleOptOut', 1), ('TargetedAdvertisingOptOut', 1),
    ('SensitiveDataProcessing', 8), ('KnownChildSensitiveDataConsents', 1), ..._mspa,
  ]),
  12: const _Layout(1, true, [
    ('SharingNotice', 1), ('SaleOptOutNotice', 1), ('TargetedAdvertisingOptOutNotice', 1), ('SaleOptOut', 1),
    ('TargetedAdvertisingOptOut', 1), ('SensitiveDataProcessing', 8), ('KnownChildSensitiveDataConsents', 3), ..._mspa,
  ]),
  13: _Layout(1, false, _processing(8, 3)),
  14: const _Layout(1, true, [
    ('SharingNotice', 1), ('SaleOptOutNotice', 1), ('TargetedAdvertisingOptOutNotice', 1), ('SaleOptOut', 1),
    ('TargetedAdvertisingOptOut', 1), ('SensitiveDataProcessing', 8), ('KnownChildSensitiveDataConsents', 3),
    ('AdditionalDataProcessingConsent', 1), ..._mspa,
  ]),
  15: _Layout(1, true, _processing(11, 3)),
  16: _Layout(1, true, _processing(8, 1)),
  17: _Layout(1, true, _processing(9, 5)),
  18: const _Layout(1, true, [
    ('ProcessingNotice', 1), ('SaleOptOutNotice', 1), ('TargetedAdvertisingOptOutNotice', 1),
    ('SensitiveDataOptOutNotice', 1), ('SaleOptOut', 1), ('TargetedAdvertisingOptOut', 1),
    ('SensitiveDataProcessing', 8), ('KnownChildSensitiveDataConsents', 1), ..._mspa,
  ]),
  19: _Layout(1, true, _processing(8, 1)),
  20: _Layout(1, true, _processing(8, 3)),
  21: _Layout(1, true, _processing(10, 5)),
  22: _Layout(1, true, _processing(8, 1)),
};

/// The value written for one element of a field. Same mapping as web `fieldValue`.
int _fieldValue(String field, StateConsent c) {
  switch (field) {
    case 'SharingNotice':
    case 'ProcessingNotice':
    case 'SaleOptOutNotice':
    case 'SharingOptOutNotice':
    case 'TargetedAdvertisingOptOutNotice':
    case 'SensitiveDataProcessingOptOutNotice':
    case 'SensitiveDataOptOutNotice':
    case 'SensitiveDataLimitUseNotice':
      return 1;
    case 'SaleOptOut':
      return c.saleOptOut;
    case 'SharingOptOut':
      return c.sharingOptOut;
    case 'TargetedAdvertisingOptOut':
      return c.targetedAdsOptOut;
    case 'SensitiveDataProcessing':
      return c.sensitiveDataOptOut;
    case 'KnownChildSensitiveDataConsents':
      return c.knownChild ? 1 : 0;
    case 'MspaCoveredTransaction':
      return 1;
    case 'MspaOptOutOptionMode':
      return 1;
    case 'MspaServiceProviderMode':
      return 2;
    default:
      return 0;
  }
}

/// One US section: the core segment, plus ".<gpc segment>" where the spec defines one.
String encodeGppSection(int id, StateConsent c, {bool gpc = false}) {
  final layout = _sections[id];
  if (layout == null) return '';
  final w = BitWriter()..writeInt(layout.version, 6);
  for (final (name, count) in layout.core) {
    final v = _fieldValue(name, c);
    for (var i = 0; i < count; i++) {
      w.writeInt(v, 2);
    }
  }
  final core = base64UrlEncode(w.toBytes());
  if (!layout.gpc) return core;
  final g = BitWriter()
    ..writeInt(1, 2)
    ..writeBool(gpc);
  return '$core.${base64UrlEncode(g.toBytes())}';
}

class GppOutput {
  final String gppString;
  final List<int> sectionIds;

  /// Encoded payload per section id, for the `IABGPP_<id>_String` keys.
  final Map<int, String> payloads;
  const GppOutput(this.gppString, this.sectionIds, this.payloads);
  static const empty = GppOutput('', [], {});
}

/// Same as web `buildGppString`. Section 2 carries [tcString] unchanged.
GppOutput buildGppString({
  required List<int> sections,
  required bool advertising,
  required bool analytics,
  bool gpc = false,
  bool knownChild = false,
  String? tcString,
}) {
  final hasTc = tcString != null && tcString.isNotEmpty;
  final ids = {...sections, if (hasTc) 2}.where((id) => id == 2 ? hasTc : _sections.containsKey(id)).toList()
    ..sort();
  if (ids.isEmpty) return GppOutput.empty;
  final consent = StateConsent.from(advertising: advertising, analytics: analytics, gpc: gpc, knownChild: knownChild);
  final payloads = {for (final id in ids) id: id == 2 ? tcString! : encodeGppSection(id, consent, gpc: gpc)};
  final s = [encodeGppHeader(ids), ...ids.map((id) => payloads[id]!)].join('~');
  return GppOutput(s, ids, payloads);
}

const _gdprCountries = {
  'AT', 'BE', 'BG', 'CY', 'CZ', 'DE', 'DK', 'EE', 'ES', 'FI', 'FR', 'GB', 'GR', //
  'HR', 'HU', 'IE', 'IS', 'IT', 'LI', 'LT', 'LU', 'LV', 'MT', 'NL', 'NO', 'PL',
  'PT', 'RO', 'SE', 'SI', 'SK', 'CH', 'UK',
};
const _stateSections = {
  'CA': 8, 'VA': 9, 'CO': 10, 'UT': 11, 'CT': 12, 'MT': 14, 'OR': 15, 'TX': 16, //
  'DE': 17, 'IA': 18, 'NE': 19, 'NH': 20, 'NJ': 21, 'TN': 22,
};
const _frameworkSections = {
  'gdpr': [2], 'usnat': [7], 'ccpa': [7, 8], 'vcdpa': [7, 9], 'cpa': [7, 10], 'ctdpa': [7, 12], //
  'ucpa': [7, 11], 'tdpsa': [7, 16], 'mtcdpa': [7, 14], 'ocpa': [7, 15], 'tipa': [7, 22],
  'ddpa': [7, 17], 'idpa': [7, 18], 'nhpa': [7, 20], 'njdpa': [7, 21],
};

/// Which GPP sections apply to a visitor. Same rule as web `resolveJurisdiction`.
/// [forced] is the workspace's `compliance.gpp_sections` override (wins when non-empty).
List<int> gppSectionsFor({String? country, String? region, String? override, List<int> forced = const []}) {
  if (forced.isNotEmpty) return forced;
  if (override != null && override.isNotEmpty) return _frameworkSections[override] ?? const [];
  final cc = (country ?? '').toUpperCase();
  if (_gdprCountries.contains(cc)) return const [2];
  if (cc == 'US') {
    final s = _stateSections[(region ?? '').toUpperCase()];
    return s == null ? const [7] : [7, s];
  }
  return const [];
}

/// The `IABGPP_*` key/value map. Pure — unit-testable without a platform.
Map<String, Object> buildIabGppKeys(GppOutput out) {
  if (out.gppString.isEmpty) return const {};
  final sid = out.sectionIds.join('_');
  return {
    'IABGPP_HDR_Version': 1,
    'IABGPP_HDR_Sections': sid,
    'IABGPP_HDR_GppString': out.gppString,
    'IABGPP_GppSID': sid,
    for (final e in out.payloads.entries) 'IABGPP_${e.key}_String': e.value,
  };
}

/// Replaces every `IABGPP_*` key with [out]'s (none when no section applies),
/// in the same unprefixed store as the `IABTCF_*` keys. Best-effort.
Future<void> writeIabGppKeys(GppOutput out) async {
  try {
    final prefs = SharedPreferencesAsync(options: iabPrefsOptions());
    for (final k in await prefs.getKeys()) {
      if (k.startsWith('IABGPP_')) await prefs.remove(k);
    }
    for (final e in buildIabGppKeys(out).entries) {
      final v = e.value;
      if (v is int) {
        await prefs.setInt(e.key, v);
      } else {
        await prefs.setString(e.key, v.toString());
      }
    }
  } catch (_) {
    /* storage unavailable — the consent record still carries gpp_string */
  }
}

/// The ad-request privacy params, same names as the web SDK's `getAdParams()`.
class CookiePandaAdParams {
  /// 1 when TCF applies, else 0.
  final int gdpr;
  final String gdprConsent;
  final String addtlConsent;
  final String gpp;
  final List<int> gppSid;
  const CookiePandaAdParams(this.gdpr, this.gdprConsent, this.addtlConsent, this.gpp, this.gppSid);
}

/// Current consent signals for ad requests, read from the IAB keys the SDK
/// wrote on the last decision. Empty strings / [] before any decision.
Future<CookiePandaAdParams> getAdParams() async {
  final prefs = SharedPreferencesAsync(options: iabPrefsOptions());
  final gdpr = await prefs.getInt('IABTCF_gdprApplies') ?? 0;
  final sid = (await prefs.getString('IABGPP_GppSID') ?? '').split('_').map(int.tryParse).whereType<int>().toList();
  return CookiePandaAdParams(
    gdpr,
    gdpr == 1 ? await prefs.getString('IABTCF_TCString') ?? '' : '',
    gdpr == 1 ? await prefs.getString('IABTCF_AddtlConsent') ?? '' : '',
    await prefs.getString('IABGPP_HDR_GppString') ?? '',
    sid,
  );
}
