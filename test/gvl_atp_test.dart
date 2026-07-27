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
    expect(
        v.disclosure,
        'Consent purposes: 1, 3, 4 · Legitimate-interest purposes: 7, 9 · '
        'Device storage: cookies, up to 730 days · Data retention: 396 days · '
        'Data categories: 1, 2, 4');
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
}
