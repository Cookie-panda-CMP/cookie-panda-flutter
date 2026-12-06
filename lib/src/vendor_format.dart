/// Text for the vendor list and the vendor details page, the same on every
/// Cookie Panda SDK: durations, the one-line row summary, the header subline,
/// the storage table cells, and the named disclosure facts ([VendorFacts]).
///
/// Names come from the GVL unchanged (it may say "personalised"); the bundled
/// purpose catalog only stands in when the GVL names are missing.
library;

import 'dart:math' as math;

import 'gvl_atp.dart';
import 'tcf_catalog.dart';
import 'vendor_storage.dart';

/// Separator between the parts of a summary line.
const String vendorSummarySeparator = '  ·  ';

/// `"1 purpose"`, `"3 purposes"`.
String countLabel(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// Whole days from seconds: `round(s / 86400)`, at least 1.
int daysFromSeconds(int seconds) => math.max(1, (seconds / 86400).round());

/// `d >= 60` → `"{round(d / 30.4)} months"`, else `"{d} days"` (`"1 day"`).
String durationText(int days) {
  if (days >= 60) return '${(days / 30.4).round()} months';
  return countLabel(days, 'day');
}

/// The cookie lifetime in days, or `null` for session cookies (0, negative or
/// no max age).
int? cookieDays(GvlVendor v) {
  final s = v.cookieMaxAgeSeconds;
  return (s == null || s <= 0) ? null : daysFromSeconds(s);
}

/// The vendor list row's summary line, parts joined by `  ·  `:
/// `"7 purposes  ·  4 on legitimate interest  ·  cookies up to 13 months  ·
/// keeps data 13 months"`.
String vendorSummaryLine(GvlVendor v) {
  final parts = <String>[
    v.purposes.isEmpty
        ? 'No consent purposes'
        : countLabel(v.purposes.length, 'purpose'),
    if (v.legIntPurposes.isNotEmpty)
      '${v.legIntPurposes.length} on legitimate interest',
  ];
  if (v.usesCookies) {
    final d = cookieDays(v);
    parts.add(d == null ? 'session cookies' : 'cookies up to ${durationText(d)}');
  } else {
    parts.add('no cookies');
  }
  final std = v.stdRetention;
  if (std != null && std > 0) parts.add('keeps data ${durationText(std)}');
  return parts.join(vendorSummarySeparator);
}

/// The details page subline: `"IAB TCF vendor 91 · 7 purposes · 2 special
/// purposes · 3 features"` (zero parts left out, except purposes).
String vendorSubline(GvlVendor v) => [
      'IAB TCF vendor ${v.id}',
      countLabel(v.purposes.length, 'purpose'),
      if (v.specialPurposes.isNotEmpty)
        countLabel(v.specialPurposes.length, 'special purpose'),
      if (v.features.isNotEmpty) countLabel(v.features.length, 'feature'),
      if (v.specialFeatures.isNotEmpty)
        countLabel(v.specialFeatures.length, 'special feature'),
    ].join(' · ');

/// Up to two initials from the vendor name: "Criteo SA" → "CS".
String vendorInitials(String name) {
  final words = name
      .replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), '')
      .split(' ')
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => String.fromCharCode(w.runes.first).toUpperCase())
      .join();
  if (words.isNotEmpty) return words;
  final t = name.trim();
  return t.isEmpty ? '?' : String.fromCharCode(t.runes.first).toUpperCase();
}

/// A URL as the user types it: no `https://`, no trailing slash.
String displayUrl(String url) => url
    .trim()
    .replaceFirst(RegExp(r'^https?://', caseSensitive: false), '')
    .replaceFirst(RegExp(r'/$'), '');

// ---- storage table cells ---------------------------------------------------

/// `cookie` → Cookie, `web` → Web storage, `app` → App storage, anything else
/// capitalized.
String storageTypeLabel(String type) {
  switch (type.toLowerCase()) {
    case 'cookie':
      return 'Cookie';
    case 'web':
      return 'Web storage';
    case 'app':
      return 'App storage';
  }
  if (type.isEmpty) return 'Cookie';
  return type[0].toUpperCase() + type.substring(1);
}

/// The item's lifetime, or "Session".
String storageExpires(VendorStorageItem i) {
  final s = i.maxAgeSeconds;
  if (s == null || s <= 0) return 'Session';
  return durationText(daysFromSeconds(s));
}

/// The domains, comma-separated (`*` = all sites).
String storageDomain(VendorStorageItem i) => i.domains.join(', ');

/// "Remembers your opt-out", "Purposes 1, 2, 4", the description, or "—".
String storageUsedFor(VendorStorageItem i) {
  if (i.optOut) return 'Remembers your opt-out';
  if (i.purposes.isNotEmpty) {
    return '${i.purposes.length == 1 ? 'Purpose' : 'Purposes'} '
        '${i.purposes.join(', ')}';
  }
  final d = i.description;
  return (d != null && d.isNotEmpty) ? d : '—';
}

/// At most this many storage rows; the rest are behind the full list's link.
const int maxStorageRows = 40;

// ---- the named disclosure --------------------------------------------------

/// A purpose with its real IAB id (so the storage table's "Purposes 1, 2, 4"
/// lines up with the badges).
class VendorPurpose {
  final int id;
  final String name;
  const VendorPurpose(this.id, this.name);
}

/// One retention row: "Kept for {name}" → days.
class VendorRetention {
  final String name;
  final int days;
  const VendorRetention(this.name, this.days);
}

/// Everything the vendor details page shows, named: the same facts the old
/// one-line disclosure listed (legal bases, special purposes and features,
/// device storage incl. refresh and non-cookie access, standard and
/// per-purpose retention, data categories, privacy / legitimate-interest /
/// storage-disclosure links).
class VendorFacts {
  final GvlVendor vendor;
  final String name;
  final List<VendorPurpose> consent;
  final List<VendorPurpose> legitimateInterest;
  final List<VendorPurpose> specialPurposes;
  final List<VendorPurpose> features;
  final List<VendorPurpose> specialFeatures;
  final List<VendorRetention> retention;
  final List<String> dataCategories;
  final String? privacyUrl;
  final String? legIntUrl;
  final String? storageUrl;

  const VendorFacts._({
    required this.vendor,
    required this.name,
    required this.consent,
    required this.legitimateInterest,
    required this.specialPurposes,
    required this.features,
    required this.specialFeatures,
    required this.retention,
    required this.dataCategories,
    required this.privacyUrl,
    required this.legIntUrl,
    required this.storageUrl,
  });

  factory VendorFacts.of(
    GvlVendor v, {
    GvlNames names = const GvlNames(),
    String locale = 'en',
  }) {
    String purposeName(int id) {
      final n = names.purposes[id];
      if (n != null) return n;
      for (final p in tcfPurposes) {
        if (p.id == id) return p.name;
      }
      return 'Purpose $id';
    }

    String specialFeatureName(int id) {
      final n = names.specialFeatures[id];
      if (n != null) return n;
      for (final p in tcfSpecialFeatures) {
        if (p.id == id) return p.name;
      }
      return 'Special feature $id';
    }

    List<VendorPurpose> list(List<int> ids, String Function(int) name) =>
        [for (final id in ids) VendorPurpose(id, name(id))];

    final retention = <VendorRetention>[];
    for (final id in (v.purposeRetention.keys.toList()..sort())) {
      retention.add(VendorRetention(purposeName(id), v.purposeRetention[id]!));
    }
    for (final id in (v.specialPurposeRetention.keys.toList()..sort())) {
      retention.add(
        VendorRetention(
          names.specialPurposes[id] ?? 'Special purpose $id',
          v.specialPurposeRetention[id]!,
        ),
      );
    }
    final lang = locale.toLowerCase().split(RegExp('[-_]')).first;
    final ds = v.deviceStorageDisclosureUrl?.trim();
    return VendorFacts._(
      vendor: v,
      name: v.name.trim(),
      consent: list(v.purposes, purposeName),
      legitimateInterest: list(v.legIntPurposes, purposeName),
      specialPurposes: list(
        v.specialPurposes,
        (id) => names.specialPurposes[id] ?? 'Special purpose $id',
      ),
      features: list(v.features, (id) => names.features[id] ?? 'Feature $id'),
      specialFeatures: list(v.specialFeatures, specialFeatureName),
      retention: retention,
      dataCategories: [
        for (final id in v.dataDeclaration)
          names.dataCategories[id] ?? 'Category $id',
      ],
      privacyUrl: v.privacyUrl(lang),
      legIntUrl: v.legIntUrl(lang),
      storageUrl: (ds == null || ds.isEmpty) ? null : ds,
    );
  }

  bool get usesCookies => vendor.usesCookies;

  /// Cookie lifetime in days; `null` = session cookies (or no cookies).
  int? get cookieDays => vendor.usesCookies ? _cookieDays(vendor) : null;

  /// Standard retention in days, when stated (> 0).
  int? get stdRetention {
    final s = vendor.stdRetention;
    return (s != null && s > 0) ? s : null;
  }

  /// "Consent for the 7 purposes below".
  String get consentLine => consent.isEmpty
      ? 'No purposes ask for consent'
      : 'Consent for the ${countLabel(consent.length, 'purpose')} below';
}

int? _cookieDays(GvlVendor v) => cookieDays(v);
