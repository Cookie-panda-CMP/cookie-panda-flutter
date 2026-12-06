/// A vendor's device storage disclosure (IAB TCF "deviceStorageDisclosureUrl"
/// JSON): what it stores on the device, for how long, on which domains and
/// for which purposes. Shown as the "What it stores on your device" table on
/// the vendor details page.
///
/// The JSON comes from the edge (`GET /v1/vendor-storage/{id}.js`, a cached
/// copy) or straight from the vendor's own URL; both have the same shape:
/// `{"disclosures": [{identifier, type, maxAgeSeconds, cookieRefresh,
/// domain | domains, purposes, specialPurposes, description, optOut}],
/// "domains": [{domain, use}]}`.
library;

/// One item a vendor stores on the device (a cookie, a web or app storage key).
class VendorStorageItem {
  /// Cookie name or storage key.
  final String identifier;

  /// `cookie`, `web`, `app` or whatever the vendor wrote.
  final String type;

  /// Lifetime in seconds. `null`, 0 or negative = session.
  final int? maxAgeSeconds;
  final bool cookieRefresh;

  /// Domains it is set on; `*` = all sites.
  final List<String> domains;

  /// TCF purpose ids it is used for.
  final List<int> purposes;
  final List<int> specialPurposes;
  final String? description;

  /// The item only remembers the user's opt-out.
  final bool optOut;

  const VendorStorageItem({
    required this.identifier,
    this.type = 'cookie',
    this.maxAgeSeconds,
    this.cookieRefresh = false,
    this.domains = const [],
    this.purposes = const [],
    this.specialPurposes = const [],
    this.description,
    this.optOut = false,
  });
}

/// A domain the vendor uses, and what for.
class VendorStorageDomain {
  final String domain;
  final String? use;
  const VendorStorageDomain({required this.domain, this.use});
}

class VendorStorageDisclosure {
  final List<VendorStorageItem> items;
  final List<VendorStorageDomain> domains;
  const VendorStorageDisclosure({
    this.items = const [],
    this.domains = const [],
  });
}

/// Parse the disclosure JSON. Throws [FormatException] when it is not a
/// disclosure at all (no `disclosures` list), so the caller can fall back.
VendorStorageDisclosure parseVendorStorage(Object? json) {
  if (json is! Map || json['disclosures'] is! List) {
    throw const FormatException('not a device storage disclosure');
  }
  final items = <VendorStorageItem>[];
  for (final d in json['disclosures'] as List) {
    if (d is! Map) continue;
    final id = d['identifier'];
    if (id is! String || id.isEmpty) continue;
    final domains = <String>[];
    final one = d['domain'];
    if (one is String && one.isNotEmpty) domains.add(one);
    final many = d['domains'];
    if (many is List) {
      domains.addAll(many.whereType<String>().where((s) => s.isNotEmpty));
    } else if (many is String && many.isNotEmpty) {
      domains.add(many);
    }
    final desc = d['description'];
    items.add(
      VendorStorageItem(
        identifier: id,
        type: (d['type'] is String && (d['type'] as String).isNotEmpty)
            ? d['type'] as String
            : 'cookie',
        maxAgeSeconds: (d['maxAgeSeconds'] as num?)?.toInt(),
        cookieRefresh: d['cookieRefresh'] == true,
        domains: domains,
        purposes: _ints(d['purposes']),
        specialPurposes: _ints(d['specialPurposes']),
        description: desc is String && desc.trim().isNotEmpty ? desc : null,
        optOut: d['optOut'] == true,
      ),
    );
  }
  final domains = <VendorStorageDomain>[];
  final rawDomains = json['domains'];
  if (rawDomains is List) {
    for (final d in rawDomains) {
      if (d is! Map || d['domain'] is! String) continue;
      final use = d['use'];
      domains.add(
        VendorStorageDomain(
          domain: d['domain'] as String,
          use: use is String && use.isNotEmpty ? use : null,
        ),
      );
    }
  }
  return VendorStorageDisclosure(items: items, domains: domains);
}

List<int> _ints(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<num>().map((n) => n.toInt()).toList();
}
