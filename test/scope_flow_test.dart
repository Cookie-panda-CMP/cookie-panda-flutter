// Widget test for the CookiePandaScope consent flow (Accept / Customize).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cookie_panda/cookie_panda.dart';
import 'package:cookie_panda/src/api.dart';

class _FakeApi extends CookiePandaApi {
  bool recorded = false;
  Map<String, bool>? categories;
  String tcString = '';
  String? acString;
  String? gppString;
  List<int> gppSid = const [];
  final RemoteConfig config;

  _FakeApi({
    this.config = const RemoteConfig(
      tcfApplies: true,
      cmpId: 300,
      cmpVersion: 2,
      vendorListVersion: 200,
      country: 'DE',
      gppSections: [2],
    ),
  }) : super(baseUrl: 'http://test.local');

  @override
  Future<RemoteConfig> fetchConfig(String token, {String platform = 'flutter'}) async => config;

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
    recorded = true;
    this.categories = categories;
    this.tcString = tcString;
    this.acString = acString;
    this.gppString = gppString;
    this.gppSid = gppSid;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Accept all hides the banner, posts consent, emits a real TC string', (tester) async {
    final api = _FakeApi();
    ConsentCategories? changed;

    await tester.pumpWidget(MaterialApp(
      home: CookiePandaScope(
        token: 'cp_test',
        apiBaseUrl: 'http://test.local',
        api: api,
        onChange: (c) => changed = c,
        child: const SizedBox.expand(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Accept all'), findsOneWidget, reason: 'banner should be shown on first launch');

    await tester.tap(find.text('Accept all'));
    await tester.pumpAndSettle();

    expect(api.recorded, isTrue);
    expect(changed?.advertising, isTrue);
    expect(changed?.analytics, isTrue);
    expect(api.tcString, isNotEmpty, reason: 'TC string must be real, not a stub');
    expect(api.tcString, startsWith('C'), reason: 'TCF v2.x strings start with the version-2 base64url byte');
    // Accept-all consents to every disclosed Google ad partner → a real AC string.
    expect(api.acString, '2~50.100.200~dv.50.100.200');
    // GPP (#39): EU → section 2 carrying the TC string unchanged.
    expect(api.gppString, 'DBABMA~${api.tcString}');
    expect(api.gppSid, [2]);
    expect(find.text('Accept all'), findsNothing, reason: 'banner should be dismissed after a decision');
  });

  testWidgets('US California: Reject all posts usnat + usca GPP, no TC string', (tester) async {
    final api = _FakeApi(
      config: const RemoteConfig(
        tcfApplies: false,
        cmpId: 300,
        country: 'US',
        region: 'CA',
        gppSections: [7, 8],
      ),
    );
    await tester.pumpWidget(MaterialApp(
      home: CookiePandaScope(
        token: 'cp_test',
        apiBaseUrl: 'http://test.local',
        api: api,
        child: const SizedBox.expand(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject all'));
    await tester.pumpAndSettle();

    expect(api.tcString, isEmpty, reason: 'TCF does not apply in the US');
    // Same string as the web SDK and the IAB reference vector for a CA opt-out.
    expect(api.gppString, 'DBACLYA~CVVVVVVVVQBY.QA~BVVVVUBY.QA');
    expect(api.gppSid, [7, 8]);
  });

  testWidgets('Customize opens the preferences screen', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: CookiePandaScope(
        token: 'cp_test',
        apiBaseUrl: 'http://test.local',
        api: api,
        child: const SizedBox.expand(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();

    expect(find.text('Privacy preferences'), findsOneWidget);
    expect(find.text('Save choices'), findsOneWidget);
    // Layer 2 lists the STANDARD TCF purposes, one row each. It used to show
    // three groups of our own invention ("Personalised ads", "Analytics"),
    // which named no standard purpose and carried no standard text — policy
    // checks #14/#15, plus per-purpose granularity.
    expect(find.text('Store and/or access information on a device'), findsOneWidget);
    expect(find.text('Use limited data to select advertising'), findsOneWidget);
    expect(find.text('Personalised ads'), findsNothing);
  });

  testWidgets('localizes copy to the forced locale', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: CookiePandaScope(
        token: 'cp_test',
        apiBaseUrl: 'http://test.local',
        api: _FakeApi(),
        locale: 'de',
        child: const SizedBox.expand(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Alle akzeptieren'), findsOneWidget, reason: 'German accept-all label');
    expect(find.text('Accept all'), findsNothing);
  });
}
