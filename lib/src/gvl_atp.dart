/// Global Vendor List (GVL) + Google Additional Consent (ATP) parsing.
///
/// Mobile/CTV needs the disclosed vendor + ad-partner sets to populate the TC
/// string's vendor section and the real Google AC string. The lists come from
/// the IAB GVL (or a customer mirror) and the edge ATP mirror
/// (`/v1/ac-providers.json`, since Google's CSV has no CORS).
library;

/// Official IAB GVL endpoint (overridable via `compliance.gvl_url`).
const String defaultGvlUrl =
    'https://vendor-list.consensu.org/v3/vendor-list.json';

/// One GVL vendor, including the TCF v2.2 disclosure fields the vendor list has
/// to surface (IAB validator policy checks #17/#24/#27/#28): legal bases,
/// device-storage duration, retention period, data categories.
/// LI-eligible purposes under TCF v2.2 — 1/3/4/5/6 can never carry LI. Kept
/// private here; `app_config.dart` exports the public `liEligiblePurposes`.
const _liEligiblePurposes = <int>{2, 7, 8, 9, 10, 11};

/// GVL id → human-readable name maps, so the vendor disclosure reads as words
/// rather than numbers (IAB policy checks #15/#19/#28).
class GvlNames {
  final Map<int, String> purposes;
  final Map<int, String> specialPurposes;
  final Map<int, String> features;
  final Map<int, String> specialFeatures;
  final Map<int, String> dataCategories;

  /// Standard user-friendly TEXT and illustrations, straight from the GVL.
  ///
  /// TCF Policy Appendix B(b) requires the *standard* text and the GVL is its only
  /// authoritative copy. These win over the bundled `tcfPurposes` whenever the
  /// fetch succeeded — bundling alone is how Special Feature 2's name went stale
  /// when GVL v172 renamed it.
  final Map<int, String> purposeDescriptions;
  final Map<int, List<String>> purposeIllustrations;
  final Map<int, String> specialFeatureDescriptions;
  final Map<int, List<String>> specialFeatureIllustrations;

  /// GVL Stack id → name (a Stack may stand in for its purposes on layer 1).
  final Map<int, String> stacks;

  const GvlNames({
    this.purposes = const {},
    this.specialPurposes = const {},
    this.features = const {},
    this.specialFeatures = const {},
    this.dataCategories = const {},
    this.purposeDescriptions = const {},
    this.purposeIllustrations = const {},
    this.specialFeatureDescriptions = const {},
    this.specialFeatureIllustrations = const {},
    this.stacks = const {},
  });

  /// True when a fetch populated this; callers fall back to the bundled catalog.
  bool get isPopulated => purposes.isNotEmpty;
}

/// A vendor's per-language URLs (GVL v2.2+ replaced the flat `policyUrl`).
class GvlVendorUrl {
  final String langId;
  final String? privacy;
  final String? legIntClaim;
  const GvlVendorUrl({required this.langId, this.privacy, this.legIntClaim});
}

class GvlVendor {
  final int id;
  final String name;

  /// Purposes the vendor asks consent for.
  final List<int> purposes;

  /// Purposes the vendor relies on legitimate interest for.
  final List<int> legIntPurposes;
  final List<int> specialPurposes;
  final List<int> features;
  final List<int> specialFeatures;

  /// Deprecated pre-v2.2 single privacy URL; modern GVL uses [urls].
  final String? policyUrl;

  /// v2.2+ per-language URLs: `privacy` (#19) and `legIntClaim` (#26).
  final List<GvlVendorUrl> urls;
  final bool usesCookies;
  final int? cookieMaxAgeSeconds;

  /// Whether the vendor refreshes the storage duration (#24).
  final bool cookieRefresh;

  /// Vendor also stores/accesses by means other than cookies (#24).
  final bool usesNonCookieAccess;

  /// The vendor's additional purpose-specific storage disclosure (#24).
  final String? deviceStorageDisclosureUrl;

  /// `dataRetention.stdRetention` — standard retention period, in days.
  final int? stdRetention;

  /// `dataRetention.purposes` — per-purpose retention. Required: some vendors
  /// declare `stdRetention: 0` and ONLY these, so printing just the standard
  /// period discloses nothing at all (#19/#27).
  final Map<int, int> purposeRetention;

  /// `dataRetention.specialPurposes` — per-special-purpose retention, in days.
  final Map<int, int> specialPurposeRetention;

  /// Declared data-category ids (GVL `dataCategories`).
  final List<int> dataDeclaration;

  const GvlVendor({
    required this.id,
    required this.name,
    this.purposes = const [],
    this.legIntPurposes = const [],
    this.specialPurposes = const [],
    this.features = const [],
    this.specialFeatures = const [],
    this.policyUrl,
    this.urls = const [],
    this.usesCookies = false,
    this.cookieMaxAgeSeconds,
    this.cookieRefresh = false,
    this.usesNonCookieAccess = false,
    this.deviceStorageDisclosureUrl,
    this.stdRetention,
    this.purposeRetention = const {},
    this.specialPurposeRetention = const {},
    this.dataDeclaration = const [],
  });

  GvlVendorUrl? _pick(String locale) {
    for (final u in urls) {
      if (u.langId == locale) return u;
    }
    for (final u in urls) {
      if (u.langId == 'en') return u;
    }
    return urls.isNotEmpty ? urls.first : null;
  }

  /// Privacy policy for the locale, falling back to the deprecated field.
  String? privacyUrl([String locale = 'en']) {
    final p = _pick(locale)?.privacy;
    if (p != null && p.isNotEmpty) return p;
    final legacy = policyUrl;
    return (legacy != null && legacy.isNotEmpty) ? legacy : null;
  }

  /// LI explanation — only for vendors that actually rely on LI (#26).
  String? legIntUrl([String locale = 'en']) {
    if (!legIntPurposes.any(_liEligiblePurposes.contains)) return null;
    final u = _pick(locale)?.legIntClaim;
    return (u != null && u.isNotEmpty) ? u : null;
  }

  /// The layer-2 vendor disclosure — NAMED, never numeric: legal bases, special
  /// purposes/features, device storage incl. refresh + non-cookie access,
  /// retention (standard AND per-purpose), data categories, and the privacy /
  /// legitimate-interest / storage-disclosure links
  /// (policy checks #15/#17/#19/#24/#26/#27/#28). Absent fields are omitted.
  String disclosureNamed({
    GvlNames names = const GvlNames(),
    String locale = 'en',
  }) {
    String nm(List<int> ids, Map<int, String> map, String prefix) =>
        ids.map((i) => map[i] ?? '$prefix$i').join(', ');

    final bits = <String>[];
    if (purposes.isNotEmpty) {
      bits.add('Consent purposes: ${nm(purposes, names.purposes, 'Purpose ')}');
    }
    if (legIntPurposes.isNotEmpty) {
      bits.add(
        'Legitimate-interest purposes: '
        '${nm(legIntPurposes, names.purposes, 'Purpose ')}',
      );
    }
    if (specialPurposes.isNotEmpty) {
      bits.add(
        'Special purposes: '
        '${nm(specialPurposes, names.specialPurposes, 'Special purpose ')}',
      );
    }
    if (features.isNotEmpty) {
      bits.add('Features: ${nm(features, names.features, 'Feature ')}');
    }
    if (specialFeatures.isNotEmpty) {
      bits.add(
        'Special features: '
        '${nm(specialFeatures, names.specialFeatures, 'Special feature ')}',
      );
    }

    final storage = <String>[];
    if (usesCookies) {
      final secs = cookieMaxAgeSeconds;
      if (secs != null && secs > 0) {
        final days = (secs / 86400).round();
        storage.add(
          'cookies, up to ${days < 1 ? 1 : days} days'
          '${cookieRefresh ? ', which may be refreshed' : ''}',
        );
      } else {
        storage.add('cookies');
      }
    }
    if (usesNonCookieAccess) {
      storage.add('other device storage or access methods');
    }
    if (storage.isNotEmpty) {
      bits.add('Device storage: ${storage.join('; ')}');
    }

    final std = stdRetention;
    if (std != null && std > 0) bits.add('Data retention: $std days');
    if (purposeRetention.isNotEmpty) {
      final keys = purposeRetention.keys.toList()..sort();
      bits.add(
        'Retention by purpose: '
        '${keys.map((k) => '${names.purposes[k] ?? 'Purpose $k'}: ${purposeRetention[k]} days').join(', ')}',
      );
    }
    if (dataDeclaration.isNotEmpty) {
      bits.add(
        'Data categories: '
        '${nm(dataDeclaration, names.dataCategories, 'Category ')}',
      );
    }

    final p = privacyUrl(locale);
    if (p != null) bits.add('Privacy policy: $p');
    final li = legIntUrl(locale);
    if (li != null) bits.add('Legitimate-interest disclosure: $li');
    final ds = deviceStorageDisclosureUrl;
    if (ds != null && ds.isNotEmpty) bits.add('Storage disclosure: $ds');
    return bits.join(' · ');
  }

  /// Back-compat: un-named disclosure. Prefer [disclosureNamed].
  String get disclosure => disclosureNamed();
}

class Gvl {
  final int version;
  final Set<int> vendorIds;

  /// Full vendor records, sorted by name — what the Customize screen discloses.
  final List<GvlVendor> vendors;

  /// id→name maps so the per-vendor disclosure reads as words (#15/#19/#28).
  final GvlNames names;

  const Gvl({
    required this.version,
    required this.vendorIds,
    this.vendors = const [],
    this.names = const GvlNames(),
  });
}

/// Parse a GVL JSON document into the vendor-list version + live vendors
/// (skipping vendors marked deleted).
Gvl parseGvl(Map<String, dynamic> json) {
  final version = (json['vendorListVersion'] as num?)?.toInt() ?? 0;
  final raw = (json['vendors'] as Map?) ?? const {};
  final ids = <int>{};
  final vendors = <GvlVendor>[];
  raw.forEach((key, value) {
    final id = int.tryParse(key.toString());
    if (id == null) return;
    if (value is! Map) {
      ids.add(id);
      return;
    }
    if (value['deletedDate'] != null) return;
    ids.add(id);
    final retention = value['dataRetention'];
    // Per-purpose retention — JSON keys are Strings, so parse them.
    Map<int, int> perId(String key) {
      final out = <int, int>{};
      if (retention is Map && retention[key] is Map) {
        (retention[key] as Map).forEach((k, v) {
          final pid = int.tryParse(k.toString());
          final days = (v as num?)?.toInt();
          if (pid != null && days != null) out[pid] = days;
        });
      }
      return out;
    }

    final perPurpose = perId('purposes');
    final urls = <GvlVendorUrl>[];
    final rawUrls = value['urls'];
    if (rawUrls is List) {
      for (final u in rawUrls) {
        if (u is! Map) continue;
        urls.add(
          GvlVendorUrl(
            langId: (u['langId'] as String?) ?? 'en',
            privacy: u['privacy'] as String?,
            legIntClaim: u['legIntClaim'] as String?,
          ),
        );
      }
    }
    final vendor = GvlVendor(
      id: id,
      name: (value['name'] as String?) ?? 'Vendor $id',
      purposes: _ints(value['purposes']),
      legIntPurposes: _ints(value['legIntPurposes']),
      specialPurposes: _ints(value['specialPurposes']),
      features: _ints(value['features']),
      specialFeatures: _ints(value['specialFeatures']),
      policyUrl: value['policyUrl'] as String?,
      urls: urls,
      usesCookies: value['usesCookies'] == true,
      cookieMaxAgeSeconds: (value['cookieMaxAgeSeconds'] as num?)?.toInt(),
      cookieRefresh: value['cookieRefresh'] == true,
      usesNonCookieAccess: value['usesNonCookieAccess'] == true,
      deviceStorageDisclosureUrl:
          value['deviceStorageDisclosureUrl'] as String?,
      stdRetention: retention is Map
          ? (retention['stdRetention'] as num?)?.toInt()
          : null,
      purposeRetention: perPurpose,
      specialPurposeRetention: perId('specialPurposes'),
      dataDeclaration: _ints(value['dataDeclaration']),
    );
    vendors.add(vendor);
  });
  vendors.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return Gvl(
    version: version,
    vendorIds: ids,
    vendors: vendors,
    names: _names(json),
  );
}

/// Build the id→name maps from the GVL's own sections. Keys are Strings.
GvlNames _names(Map<String, dynamic> json) {
  Map<int, String> field(String key, String prop) {
    final raw = json[key];
    if (raw is! Map) return const {};
    final out = <int, String>{};
    raw.forEach((k, v) {
      final id = int.tryParse(k.toString());
      final value = (v is Map) ? v[prop] as String? : null;
      if (id != null && value != null && value.isNotEmpty) out[id] = value;
    });
    return out;
  }

  Map<int, String> section(String key) => field(key, 'name');

  Map<int, List<String>> illustrations(String key) {
    final raw = json[key];
    if (raw is! Map) return const {};
    final out = <int, List<String>>{};
    raw.forEach((k, v) {
      final id = int.tryParse(k.toString());
      final list = (v is Map) ? v['illustrations'] : null;
      if (id != null && list is List) {
        final items =
            list.whereType<String>().where((s) => s.isNotEmpty).toList();
        if (items.isNotEmpty) out[id] = items;
      }
    });
    return out;
  }

  return GvlNames(
    purposes: section('purposes'),
    specialPurposes: section('specialPurposes'),
    features: section('features'),
    specialFeatures: section('specialFeatures'),
    dataCategories: section('dataCategories'),
    // The standard user-friendly texts (#15).
    purposeDescriptions: field('purposes', 'description'),
    purposeIllustrations: illustrations('purposes'),
    specialFeatureDescriptions: field('specialFeatures', 'description'),
    specialFeatureIllustrations: illustrations('specialFeatures'),
    stacks: section('stacks'),
  );
}

List<int> _ints(dynamic raw) {
  if (raw is! List) return const [];
  return raw.whereType<num>().map((n) => n.toInt()).toList();
}

/// Parse the edge ATP mirror (`{providers: [{id, name, ...}]}`) into provider ids.
Set<int> parseAtp(Map<String, dynamic> json) {
  final providers = (json['providers'] as List?) ?? const [];
  final ids = <int>{};
  for (final p in providers) {
    if (p is Map && p['id'] != null) {
      final raw = p['id'];
      final id = raw is num ? raw.toInt() : int.tryParse(raw.toString());
      if (id != null) ids.add(id);
    }
  }
  return ids;
}
