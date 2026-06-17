// Parity tests for the on-device TC + AC string encoders.
//
// The expected strings below were produced by the web SDK's encoder
// (sdks/web/src/tcf/encoder.ts + atp.ts), which is verified field-by-field
// against the official @iabtcf/core decoder. If the Dart port drifts, these
// fail — keeping the two encoders byte-identical.

import 'package:flutter_test/flutter_test.dart';
import 'package:cookie_panda/src/tcf/encoder.dart';
import 'package:cookie_panda/src/ac.dart';

void main() {
  final created = DateTime.utc(2026, 6, 17, 10, 0, 0);

  group('TC string parity with @iabtcf-verified web encoder', () {
    test('mixed consent (purposes 1,2,7,9 + LI + SF1 + vendors + disclosed)', () {
      final tc = encodeTcfCore(TcfInput(
        cmpId: 300,
        cmpVersion: 2,
        consentLanguage: 'EN',
        publisherCountryCode: 'GB',
        vendorListVersion: 200,
        tcfPolicyVersion: 4,
        isServiceSpecific: true,
        purposeConsents: {1, 2, 7, 9},
        purposeLITransparency: {2, 7, 10},
        specialFeatureOptIns: {1},
        vendorConsents: {1, 8, 755},
        vendorLI: {8},
        disclosedVendors: {1, 8, 755, 100},
        created: created,
        lastUpdated: created,
      ));
      expect(
        tc,
        'CQl-GFAQl-GFAEsACAENDIEoAMKAAEJAAAwIF5oEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAQAQAA.IF5oEAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAg',
      );
    });

    test('accept all (purposes 1..11, SF 1+2)', () {
      final tc = encodeTcfCore(TcfInput(
        cmpId: 300,
        cmpVersion: 2,
        consentLanguage: 'EN',
        publisherCountryCode: 'DE',
        vendorListVersion: 200,
        purposeConsents: {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11},
        specialFeatureOptIns: {1, 2},
        vendorConsents: {1, 2, 3, 755, 800},
        disclosedVendors: {1, 2, 3, 755, 800},
        created: created,
        lastUpdated: created,
      ));
      expect(
        tc,
        'CQl-GFAQl-GFAEsACAENDIEsAP_gAAAAAAYgGQOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAAAAEAAAAAA.IGQOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAAAAEA',
      );
    });

    test('reject all (everything empty)', () {
      final tc = encodeTcfCore(TcfInput(
        cmpId: 300,
        cmpVersion: 2,
        consentLanguage: 'EN',
        publisherCountryCode: 'FR',
        vendorListVersion: 200,
        disclosedVendors: {1, 2, 3},
        created: created,
        lastUpdated: created,
      ));
      expect(tc, 'CQl-GFAQl-GFAEsACAENDIEgAAAAAAAAAAqIAAAAAAAA.IABu');
    });
  });

  group('Google AC string parity', () {
    test('accept (consented + disclosed, sorted)', () {
      expect(encodeAcString({100, 50, 200}, {100, 50, 200, 999}),
          '2~50.100.200~dv.50.100.200.999');
    });

    test('reject (none consented, all disclosed)', () {
      expect(encodeAcString(<int>{}, {100, 50, 200}), '2~~dv.50.100.200');
    });
  });
}
