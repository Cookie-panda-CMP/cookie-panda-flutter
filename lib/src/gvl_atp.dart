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
class GvlVendor {
  final int id;
  final String name;

  /// Purposes the vendor asks consent for.
  final List<int> purposes;

  /// Purposes the vendor relies on legitimate interest for.
  final List<int> legIntPurposes;
  final String? policyUrl;
  final bool usesCookies;
  final int? cookieMaxAgeSeconds;

  /// `dataRetention.stdRetention` — standard retention period, in days.
  final int? stdRetention;

  /// Declared data-category ids (GVL `dataCategories`).
  final List<int> dataDeclaration;

  const GvlVendor({
    required this.id,
    required this.name,
    this.purposes = const [],
    this.legIntPurposes = const [],
    this.policyUrl,
    this.usesCookies = false,
    this.cookieMaxAgeSeconds,
    this.stdRetention,
    this.dataDeclaration = const [],
  });

  /// One compact meta line for the layer-2 vendor row. Fields the GVL omits are
  /// left out rather than rendered as an empty label.
  String get disclosure {
    final bits = <String>[];
    if (purposes.isNotEmpty) {
      bits.add('Consent purposes: ${purposes.join(', ')}');
    }
    if (legIntPurposes.isNotEmpty) {
      bits.add('Legitimate-interest purposes: ${legIntPurposes.join(', ')}');
    }
    if (usesCookies) {
      final secs = cookieMaxAgeSeconds;
      if (secs != null && secs > 0) {
        final days = (secs / 86400).round();
        bits.add('Device storage: cookies, up to ${days < 1 ? 1 : days} days');
      } else {
        bits.add('Device storage: cookies');
      }
    }
    final std = stdRetention;
    if (std != null && std > 0) bits.add('Data retention: $std days');
    if (dataDeclaration.isNotEmpty) {
      bits.add('Data categories: ${dataDeclaration.join(', ')}');
    }
    return bits.join(' · ');
  }
}

class Gvl {
  final int version;
  final Set<int> vendorIds;

  /// Full vendor records, sorted by name — what the Customize screen discloses.
  final List<GvlVendor> vendors;

  const Gvl({
    required this.version,
    required this.vendorIds,
    this.vendors = const [],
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
    final vendor = GvlVendor(
      id: id,
      name: (value['name'] as String?) ?? 'Vendor $id',
      purposes: _ints(value['purposes']),
      legIntPurposes: _ints(value['legIntPurposes']),
      policyUrl: value['policyUrl'] as String?,
      usesCookies: value['usesCookies'] == true,
      cookieMaxAgeSeconds: (value['cookieMaxAgeSeconds'] as num?)?.toInt(),
      stdRetention: retention is Map
          ? (retention['stdRetention'] as num?)?.toInt()
          : null,
      dataDeclaration: _ints(value['dataDeclaration']),
    );
    vendors.add(vendor);
  });
  vendors.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return Gvl(version: version, vendorIds: ids, vendors: vendors);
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
