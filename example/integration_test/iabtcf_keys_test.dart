// Runs on a real iOS/Android device/simulator. Proves the IABTCF_* keys are
// written UNPREFIXED to NSUserDefaults / SharedPreferences via the real plugin
// (SharedPreferencesAsync) after the user accepts — i.e. exactly where ad SDKs
// read them. Run: flutter test integration_test/iabtcf_keys_test.dart -d <sim>

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cookie_panda/cookie_panda.dart';
import 'package:cookie_panda/src/api.dart';
import 'package:cookie_panda/src/gvl_atp.dart';

class _FakeApi extends CookiePandaApi {
  _FakeApi() : super(baseUrl: 'http://test.local');

  @override
  Future<RemoteConfig> fetchConfig(String token, {String platform = 'flutter'}) async =>
      const RemoteConfig(
        tcfApplies: true,
        cmpId: 300,
        cmpVersion: 2,
        vendorListVersion: 200,
        country: 'DE',
      );

  @override
  Future<Gvl> fetchGvl({String? gvlUrl}) async => const Gvl(version: 200, vendorIds: {1, 2, 8});

  @override
  Future<Set<int>> fetchAtp() async => {50, 100, 200};

  @override
  Future<void> recordConsent({
    required String token,
    required String subjectId,
    required Map<String, bool> categories,
    required String tcString,
    String? acString,
    String? gppString,
    List<int> gppSid = const [],
    String source = 'mobile',
    String? userAgent,
  }) async {
    /* no network on-device */
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Accept all writes unprefixed IABTCF_* keys readable by ad SDKs', (tester) async {
    final prefs = SharedPreferencesAsync();
    await prefs.clear();

    await tester.pumpWidget(MaterialApp(
      home: CookiePandaScope(
        token: 'cp_test',
        apiBaseUrl: 'http://test.local',
        api: _FakeApi(),
        child: const SizedBox.expand(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Accept all'));
    await tester.pumpAndSettle();
    await Future<void>.delayed(const Duration(milliseconds: 400));

    final tc = await prefs.getString('IABTCF_TCString');
    final purposes = await prefs.getString('IABTCF_PurposeConsents');
    final sf = await prefs.getString('IABTCF_SpecialFeaturesOptIns');
    final addtl = await prefs.getString('IABTCF_AddtlConsent');
    final gdpr = await prefs.getInt('IABTCF_gdprApplies');
    final cmp = await prefs.getInt('IABTCF_CmpSdkID');

    expect(tc, isNotNull, reason: 'IABTCF_TCString must persist unprefixed');
    expect(tc!.startsWith('C'), isTrue);
    expect(purposes, '111111111110000000000000');
    expect(sf, '110000000000');
    expect(addtl, '2~50.100.200~dv.50.100.200');
    expect(gdpr, 1);
    expect(cmp, 300);
  });
}
