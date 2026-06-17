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
