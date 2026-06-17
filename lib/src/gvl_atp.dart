/// Global Vendor List (GVL) + Google Additional Consent (ATP) parsing.
///
/// Mobile/CTV needs the disclosed vendor + ad-partner sets to populate the TC
/// string's vendor section and the real Google AC string. The lists come from
/// the IAB GVL (or a customer mirror) and the edge ATP mirror
/// (`/v1/ac-providers.json`, since Google's CSV has no CORS).
library;

/// Official IAB GVL endpoint (overridable via `compliance.gvl_url`).
const String defaultGvlUrl = 'https://vendor-list.consensu.org/v3/vendor-list.json';

class Gvl {
  final int version;
  final Set<int> vendorIds;
  const Gvl({required this.version, required this.vendorIds});
}

/// Parse a GVL JSON document into the vendor-list version + live vendor ids
/// (skipping vendors marked deleted).
Gvl parseGvl(Map<String, dynamic> json) {
  final version = (json['vendorListVersion'] as num?)?.toInt() ?? 0;
  final vendors = (json['vendors'] as Map?) ?? const {};
  final ids = <int>{};
  vendors.forEach((key, value) {
    final id = int.tryParse(key.toString());
    if (id == null) return;
    if (value is Map && value['deletedDate'] != null) return;
    ids.add(id);
  });
  return Gvl(version: version, vendorIds: ids);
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
