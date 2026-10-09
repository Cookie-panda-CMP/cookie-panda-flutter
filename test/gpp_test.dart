// GPP parity with the web SDK and the IAB reference library: every vector in
// sdks/gpp-test-vectors.json (generated from @iabgpp/cmpapi) must match.
import 'dart:convert';
import 'dart:io';

import 'package:cookie_panda/src/gpp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // `flutter test` runs from the package root: sdks/flutter/cookie_panda.
  final v = jsonDecode(File('../../gpp-test-vectors.json').readAsStringSync())
      as Map<String, dynamic>;

  test('header vectors', () {
    (v['header'] as Map<String, dynamic>).forEach((ids, want) {
      expect(encodeGppHeader(ids.split(',').map(int.parse).toList()), want,
          reason: ids);
    });
  });

  test('section vectors (IAB reference)', () {
    final sections = v['sections'] as List;
    expect(sections, hasLength(256));
    for (final s in sections.cast<Map<String, dynamic>>()) {
      final c = StateConsent.from(
        advertising: s['advertising'] as bool,
        analytics: s['analytics'] as bool,
        gpc: s['gpc'] as bool,
        knownChild: s['child'] as bool,
      );
      expect(encodeGppSection(s['id'] as int, c, gpc: s['gpc'] as bool),
          s['expected'],
          reason: '$s');
    }
  });

  test('full-string vectors', () {
    for (final f in (v['full'] as List).cast<Map<String, dynamic>>()) {
      final out = buildGppString(
        sections: (f['sections'] as List).cast<int>(),
        advertising: f['advertising'] as bool,
        analytics: f['analytics'] as bool,
        gpc: f['gpc'] as bool,
        tcString: f['tcString'] as String?,
      );
      expect(out.gppString, f['expected'], reason: '${f['sections']}');
    }
  });

  test('jurisdiction → sections', () {
    expect(gppSectionsFor(country: 'DE'), [2]);
    expect(gppSectionsFor(country: 'US', region: 'CA'), [7, 8]);
    expect(gppSectionsFor(country: 'US', region: 'WA'), [7]);
    expect(gppSectionsFor(country: 'PK'), isEmpty);
    expect(gppSectionsFor(country: 'PK', override: 'gdpr'), [2]);
    expect(gppSectionsFor(country: 'US', region: 'CA', forced: [7]), [7]);
  });

  test('IABGPP_* keys', () {
    const tc = 'CQr0dEAQr0dEAIDABAENC0FsAP_gAAAABaYAAAAAAAA';
    final eu = buildIabGppKeys(buildGppString(
        sections: [2], advertising: true, analytics: true, tcString: tc));
    expect(eu['IABGPP_HDR_GppString'], 'DBABMA~$tc');
    expect(eu['IABGPP_GppSID'], '2');
    expect(eu['IABGPP_2_String'], tc);
    expect(eu['IABGPP_HDR_Version'], 1);
    final ca = buildIabGppKeys(
        buildGppString(sections: [7, 8], advertising: false, analytics: false));
    expect(ca['IABGPP_GppSID'], '7_8');
    expect(ca['IABGPP_HDR_GppString'], 'DBACLYA~CVVVVVVVVQBY.QA~BVVVVUBY.QA');
    expect(
        buildIabGppKeys(
            buildGppString(sections: [], advertising: true, analytics: true)),
        isEmpty);
  });
}
