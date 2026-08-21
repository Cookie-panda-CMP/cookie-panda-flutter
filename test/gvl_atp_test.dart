import 'package:cookie_panda/src/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cookie_panda/src/gvl_atp.dart';

void main() {
  test('parseGvl reads version + live vendor ids (skips deleted)', () {
    final gvl = parseGvl(const {
      'vendorListVersion': 245,
      'vendors': {
        '1': {'id': 1, 'name': 'Acme'},
        '8': {'id': 8, 'name': 'Google'},
        '99': {'id': 99, 'name': 'Gone', 'deletedDate': '2025-01-01'},
      },
    });
    expect(gvl.version, 245);
    expect(gvl.vendorIds, {1, 8});
  });

  test('parseGvl decodes the TCF v2.2 disclosure fields', () {
    final gvl = parseGvl(const {
      'vendorListVersion': 245,
      'vendors': {
        '8': {
          'id': 8,
          'name': 'Google Advertising Products',
          'purposes': [1, 3, 4],
          'legIntPurposes': [7, 9],
          'usesCookies': true,
          'cookieMaxAgeSeconds': 63072000, // 730 days
          'dataRetention': {'stdRetention': 396},
          'dataDeclaration': [1, 2, 4],
          'policyUrl': 'https://example.test/privacy',
        },
      },
    });
    final v = gvl.vendors.single;
    expect(v.purposes, [1, 3, 4]);
    expect(v.legIntPurposes, [7, 9]);
    expect(v.usesCookies, isTrue);
    expect(v.stdRetention, 396);
    expect(v.dataDeclaration, [1, 2, 4]);
    // Without name maps the ids fall back to "Purpose N"/"Category N", and the
    // deprecated policyUrl still surfaces as the privacy link (#19).
    expect(
        v.disclosure,
        'Consent purposes: Purpose 1, Purpose 3, Purpose 4 · '
        'Legitimate-interest purposes: Purpose 7, Purpose 9 · '
        'Device storage: cookies, up to 730 days · Data retention: 396 days · '
        'Data categories: Category 1, Category 2, Category 4 · '
        'Privacy policy: https://example.test/privacy');
  });

  test('parseGvl resolves names, per-purpose retention and vendor urls', () {
    final gvl = parseGvl(const {
      'vendorListVersion': 246,
      'purposes': {
        '2': {'id': 2, 'name': 'Use limited data to select advertising'},
        '7': {'id': 7, 'name': 'Measure advertising performance'},
      },
      'dataCategories': {
        '1': {'id': 1, 'name': 'IP addresses'},
        '3': {'id': 3, 'name': 'Device identifiers'},
      },
      'specialPurposes': {
        '1': {'id': 1, 'name': 'Ensure security, prevent and detect fraud'},
      },
      'vendors': {
        '10': {
          'id': 10,
          'name': 'Index Exchange',
          'purposes': [2],
          'legIntPurposes': [7],
          'specialPurposes': [1],
          'usesCookies': true,
          'cookieMaxAgeSeconds': 31536000, // 365 days
          'cookieRefresh': true,
          'usesNonCookieAccess': true,
          'deviceStorageDisclosureUrl': 'https://ix.test/storage.json',
          // stdRetention 0 → per-purpose is the ONLY retention (#27).
          'dataRetention': {
            'stdRetention': 0,
            'purposes': {'7': 90},
          },
          'dataDeclaration': [1, 3],
          'urls': [
            {
              'langId': 'en',
              'privacy': 'https://ix.test/privacy',
              'legIntClaim': 'https://ix.test/li',
            },
          ],
        },
      },
    });
    final v = gvl.vendors.single;
    expect(v.purposeRetention, {7: 90});
    expect(v.cookieRefresh, isTrue);
    expect(v.usesNonCookieAccess, isTrue);
    expect(v.privacyUrl(), 'https://ix.test/privacy');
    expect(v.legIntUrl(), 'https://ix.test/li');

    final meta = v.disclosureNamed(names: gvl.names);
    expect(meta, contains('Use limited data to select advertising'));
    expect(meta, contains('Special purposes: Ensure security'));
    expect(meta, contains('which may be refreshed'));
    expect(meta, contains('other device storage or access methods'));
    // stdRetention 0 must NOT print, but per-purpose must.
    expect(meta, isNot(contains('Data retention: 0')));
    expect(meta,
        contains('Retention by purpose: Measure advertising performance: 90 days'));
    expect(meta, contains('Data categories: IP addresses, Device identifiers'));
    expect(meta, contains('Privacy policy: https://ix.test/privacy'));
    expect(meta, contains('Legitimate-interest disclosure: https://ix.test/li'));
    expect(meta, contains('Storage disclosure: https://ix.test/storage.json'));
  });

  test('legitimate-interest link only for vendors that actually rely on LI', () {
    const consentOnly = GvlVendor(
      id: 5,
      name: 'Consent only',
      purposes: [1],
      urls: [
        GvlVendorUrl(
          langId: 'en',
          privacy: 'https://x.test/p',
          legIntClaim: 'https://x.test/li',
        ),
      ],
    );
    expect(consentOnly.legIntUrl(), isNull);
    expect(consentOnly.privacyUrl(), 'https://x.test/p');
  });

  test('disclosure omits absent fields and floors cookie age at 1 day', () {
    const bare = GvlVendor(id: 1, name: 'Acme');
    expect(bare.disclosure, '');
    const brief = GvlVendor(
        id: 2, name: 'Brief', usesCookies: true, cookieMaxAgeSeconds: 600);
    expect(brief.disclosure, 'Device storage: cookies, up to 1 days');
  });

  test('parseAtp reads provider ids', () {
    final ids = parseAtp(const {
      'providers': [
        {'id': 100, 'name': 'Alpha'},
        {'id': 50, 'name': 'Beta'},
        {'id': 200, 'name': 'Gamma'},
      ],
    });
    expect(ids, {50, 100, 200});
  });

  test('parsers tolerate missing fields', () {
    expect(parseGvl(const {}).vendorIds, isEmpty);
    expect(parseAtp(const {}), isEmpty);
  });

  test('config vendor_ids is parsed from the TOP level, not compliance', () {
    // The disclosed set lives at the root of /v1/config. Reading it from
    // `compliance` (where gvl_url lives) yields an empty set, which silently
    // falls back to the whole ~1,000-vendor GVL — the bug that made the iOS
    // banner announce "our 1013 third-party vendors" for a property that
    // discloses 12, and consent to all of them on Accept-all.
    final cfg = RemoteConfig.fromJson({
      'vendor_ids': [755, 52, 76],
      'compliance': {'gvl_url': '', 'jurisdiction': 'gdpr'},
      'banner': {},
    });
    expect(cfg.vendorIds, {755, 52, 76});
  });
}