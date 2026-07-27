// Consent engine: selection → strings, and IABTCF_* key map.

import 'package:flutter_test/flutter_test.dart';
import 'package:cookie_panda/src/app_config.dart';
import 'package:cookie_panda/src/consent.dart';
import 'package:cookie_panda/src/inapp_keys.dart';

void main() {
  final created = DateTime.utc(2026, 6, 17, 10, 0, 0);

  group('buildConsentStrings', () {
    test('accept-all selection matches the verified accept-all TC string', () {
      final s = buildConsentStrings(
        selection: const TcfSelection(
          purposes: {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11},
          specialFeatures: {1, 2},
          vendors: {1, 2, 3, 755, 800},
          acProviders: {100, 50, 200},
        ),
        cmpId: 300,
        cmpVersion: 2,
        consentLanguage: 'EN',
        publisherCountryCode: 'DE',
        vendorListVersion: 200,
        disclosedVendors: {1, 2, 3, 755, 800},
        disclosedAc: {100, 50, 200, 999},
        created: created,
      );
      expect(
        s.tcString,
        'CQl-GFAQl-GFAEsACAENDIFsAP_gAAAAAAYgGQOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAAAAEAAAAAA.IGQOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAAAAEA',
      );
      expect(s.acString, '2~50.100.200~dv.50.100.200.999');
    });

    test('reject-all selection produces no purposes + empty AC', () {
      final s = buildConsentStrings(
        selection: TcfSelection.rejectAll(),
        cmpId: 300,
        cmpVersion: 2,
        consentLanguage: 'EN',
        publisherCountryCode: 'FR',
        vendorListVersion: 200,
        disclosedVendors: const {1, 2, 3},
        disclosedAc: const {},
        created: created,
      );
      expect(s.tcString, 'CQl-GFAQl-GFAEsACAENDIFgAAAAAAAAAAqIAAAAAAAA.IABu');
      expect(s.acString, '2~~dv.');
    });
  });

  group('buildIabTcfKeys', () {
    test('bitstrings + key names', () {
      final k = buildIabTcfKeys(
        tcString: 'TC',
        addtlConsent: '2~50~dv.50',
        gdprApplies: true,
        cmpId: 300,
        cmpVersion: 2,
        publisherCC: 'DE',
        purposeConsents: {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11},
        specialFeatureOptIns: {1, 2},
        vendorConsents: {1, 8},
      );
      expect(k['IABTCF_CmpSdkID'], 300);
      expect(k['IABTCF_PolicyVersion'], 5);
      expect(k['IABTCF_gdprApplies'], 1);
      expect(k['IABTCF_PublisherCC'], 'DE');
      expect(k['IABTCF_TCString'], 'TC');
      expect(k['IABTCF_AddtlConsent'], '2~50~dv.50');
      expect(k['IABTCF_PurposeConsents'], '111111111110000000000000');
      expect(k['IABTCF_SpecialFeaturesOptIns'], '110000000000');
      // VendorConsents length = max id (8): positions 1 and 8 set.
      expect(k['IABTCF_VendorConsents'], '10000001');
    });

    test('reject-all → all-zero purpose bits', () {
      final k = buildIabTcfKeys(
        tcString: '',
        addtlConsent: '2~~dv.',
        gdprApplies: true,
        cmpId: 300,
        cmpVersion: 2,
        publisherCC: 'FR',
        purposeConsents: const {},
      );
      expect(k['IABTCF_PurposeConsents'], '000000000000000000000000');
      expect(k['IABTCF_VendorConsents'], '');
    });
  });

  // TCF v2.2 policy (IAB validator check #21) + GDPR: no pre-ticked consent.
  group('customize defaults', () {
    test('every consent group and special feature starts OFF', () {
      for (final g in defaultConsentGroups) {
        expect(g.defaultOn, isFalse, reason: '${g.name} must not be pre-ticked');
      }
      for (final g in defaultSpecialFeatures) {
        expect(g.defaultOn, isFalse, reason: '${g.name} must not be pre-ticked');
      }
    });
  });
}
