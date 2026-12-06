// "Bring your own banner" (Enterprise): config flag, content building, and the
// CookiePandaScope flow with a custom layer 1.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cookie_panda/cookie_panda.dart';
import 'package:cookie_panda/src/api.dart';
import 'package:cookie_panda/src/custom_banner.dart'
    show buildCustomBannerContent;
import 'package:cookie_panda/src/i18n.dart' show renderDisclosure;

const _vendors = [
  GvlVendor(id: 1, name: 'Vendor One', purposes: [1, 3, 4]),
  GvlVendor(id: 2, name: 'Vendor Two', purposes: [1, 7]),
  GvlVendor(id: 8, name: 'Vendor Eight', purposes: [1, 2]),
];

class _FakeApi extends CookiePandaApi {
  int records = 0;
  Map<String, bool>? categories;
  String tcString = '';
  String? userAgent;
  final RemoteConfig config;

  _FakeApi({required this.config}) : super(baseUrl: 'http://test.local');

  @override
  Future<RemoteConfig> fetchConfig(String token,
          {String platform = 'flutter'}) async =>
      config;

  @override
  Future<Gvl> fetchGvl({String? gvlUrl}) async =>
      const Gvl(version: 200, vendorIds: {1, 2, 8}, vendors: _vendors);

  @override
  Future<Set<int>> fetchAtp() async => {50, 100};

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
    records++;
    this.categories = categories;
    this.tcString = tcString;
    this.userAgent = userAgent;
  }
}

RemoteConfig _config({bool allowed = true, bool tcf = true}) => RemoteConfig(
      tcfApplies: tcf,
      cmpId: 300,
      cmpVersion: 2,
      vendorListVersion: 200,
      country: tcf ? 'DE' : 'US',
      vendorIds: const {1, 2, 8},
      customUiAllowed: allowed,
    );

/// A sample custom layer 1: every field the rules ask for, on its own keys.
Widget _sampleBanner(
    BuildContext context, CustomBannerContent c, CustomBannerActions a) {
  return Align(
    key: const Key('custom-banner'),
    alignment: Alignment.bottomCenter,
    child: Container(
      color: c.colors.background,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(c.title),
          Text(c.message, key: const Key('custom-message')),
          for (final p in c.purposes) Text(p),
          if (c.vendorsText != null)
            TextButton(
                key: const Key('custom-vendors'),
                onPressed: a.showVendors,
                child: Text(c.vendorsText!)),
          Row(children: [
            TextButton(
                key: const Key('custom-reject'),
                onPressed: a.rejectAll,
                child: Text(c.rejectText)),
            TextButton(
                key: const Key('custom-accept'),
                onPressed: a.acceptAll,
                child: Text(c.acceptText)),
          ]),
          TextButton(
              key: const Key('custom-customize'),
              onPressed: a.customize,
              child: Text(c.customizeText)),
          TextButton(
              key: const Key('custom-close'),
              onPressed: a.close,
              child: const Text('Close')),
        ],
      ),
    ),
  );
}

Widget _app(_FakeApi api,
        {CustomBannerBuilder? builder = _sampleBanner,
        ValueChanged<ConsentCategories>? onChange,
        bool tv = false}) =>
    MaterialApp(
      home: CookiePandaScope(
        token: 'cp_test',
        apiBaseUrl: 'http://test.local',
        api: api,
        tv: tv,
        onChange: onChange,
        bannerBuilder: builder,
        child: const SizedBox.expand(),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('custom_ui_allowed', () {
    test('missing → false', () {
      expect(RemoteConfig.fromJson({}).customUiAllowed, isFalse);
    });
    test('true → true', () {
      expect(RemoteConfig.fromJson({'custom_ui_allowed': true}).customUiAllowed,
          isTrue);
    });
    test('false or not a bool → false', () {
      expect(
          RemoteConfig.fromJson({'custom_ui_allowed': false}).customUiAllowed,
          isFalse);
      expect(
          RemoteConfig.fromJson({'custom_ui_allowed': 'true'}).customUiAllowed,
          isFalse);
    });
  });

  group('buildCustomBannerContent', () {
    test('TCF: locked message with the count, purposes and vendor link', () {
      const config = AppBannerConfig();
      final c = buildCustomBannerContent(
        config: config,
        tcf: true,
        tv: false,
        reopened: false,
        locale: 'en',
        vendorCount: 34,
        hasVendorList: true,
      );
      expect(c.message, renderDisclosure(layerOneDisclosure, 34));
      expect(c.message, startsWith('We and our 34 partners store'));
      expect(c.message, isNot(contains('[[')));
      expect(c.purposes, isNotEmpty);
      expect(c.purposes.first, 'Store and/or access information on a device');
      expect(c.specialFeatures, hasLength(2));
      expect(c.vendorCount, 34);
      expect(c.vendorsText, 'See our 34 partners');
      expect(c.showReject, isTrue);
      expect(c.canCustomize, isTrue);
      expect(c.isTv, isFalse);
      expect(c.qr, isNull);
      expect(c.colors.background, config.theme.surface);
      expect(c.acceptText, 'Accept all');
      expect(c.rejectText, 'Reject all');
      expect(c.customizeText, 'Customize');
    });

    test('TCF with the count unknown drops the count clause', () {
      final c = buildCustomBannerContent(
        config: const AppBannerConfig(),
        tcf: true,
        tv: false,
        reopened: false,
        locale: 'en',
      );
      expect(c.message, startsWith('We and our partners store'));
      expect(c.vendorCount, isNull);
      expect(c.vendorsText, isNull);
    });

    test('outside TCF: customer message, no purposes, no vendor list', () {
      const config = AppBannerConfig(
          copy: AppBannerCopy(message: 'We use cookies to run this app.'));
      final c = buildCustomBannerContent(
        config: config,
        tcf: false,
        tv: false,
        reopened: true,
        locale: 'en',
      );
      expect(c.message, 'We use cookies to run this app.');
      expect(c.purposes, isEmpty);
      expect(c.specialFeatures, isEmpty);
      expect(c.vendorCount, isNull);
      expect(c.vendorsText, isNull);
      expect(c.reopened, isTrue);
    });

    test('TV: dark surface colors', () {
      const config = AppBannerConfig();
      final c = buildCustomBannerContent(
        config: config,
        tcf: true,
        tv: true,
        reopened: false,
        locale: 'en',
      );
      expect(c.isTv, isTrue);
      expect(c.colors.background, config.theme.surfaceDark);
      expect(c.colors.text, config.theme.textDark);
      expect(c.qr, isNull);
    });
  });

  group('CookiePandaScope with bannerBuilder', () {
    testWidgets('allowed: the custom banner shows and acceptAll commits',
        (tester) async {
      final api = _FakeApi(config: _config());
      ConsentCategories? changed;
      await tester.pumpWidget(_app(api, onChange: (c) => changed = c));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('custom-banner')), findsOneWidget);
      expect(find.text('Powered by Cookie Panda'), findsNothing,
          reason: 'built-in layer 1 must not show');
      // Same legal text as the built-in banner, with the real vendor count.
      final msg = tester.widget<Text>(find.byKey(const Key('custom-message')));
      expect(msg.data, startsWith('We and our 3 partners store'));

      await tester.tap(find.byKey(const Key('custom-accept')));
      await tester.pumpAndSettle();

      expect(api.records, 1);
      expect(changed?.advertising, isTrue);
      expect(api.tcString, startsWith('C'));
      expect(api.userAgent, contains('custom-ui'));
      expect(api.userAgent, matches(RegExp(r'^CookiePanda-Flutter/\S+ \(.*; custom-ui\)$')));
      expect(find.byKey(const Key('custom-banner')), findsNothing);
    });

    testWidgets('not allowed: the built-in banner shows', (tester) async {
      final api = _FakeApi(config: _config(allowed: false));
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('custom-banner')), findsNothing);
      expect(find.text('Powered by Cookie Panda'), findsOneWidget);
      await tester.tap(find.text('Accept all'));
      await tester.pumpAndSettle();
      expect(api.records, 1);
      expect(api.userAgent, isNot(contains('custom-ui')));
    });

    testWidgets('config fetch failed: the built-in banner shows',
        (tester) async {
      final api = _ThrowingApi();
      await tester.pumpWidget(MaterialApp(
        home: CookiePandaScope(
          token: 'cp_test',
          apiBaseUrl: 'http://test.local',
          api: api,
          bannerBuilder: _sampleBanner,
          child: const SizedBox.expand(),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('custom-banner')), findsNothing);
      expect(find.text('Accept all'), findsOneWidget);
    });

    testWidgets('builder throws: falls back to the built-in banner',
        (tester) async {
      final api = _FakeApi(config: _config());
      await tester.pumpWidget(_app(api,
          builder: (context, c, a) => throw StateError('broken banner')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isA<StateError>());
      expect(find.text('Powered by Cookie Panda'), findsOneWidget);
      await tester.tap(find.text('Reject all'));
      await tester.pumpAndSettle();
      expect(api.records, 1);
    });

    testWidgets('customize opens layer 2; Back returns to the custom banner',
        (tester) async {
      final api = _FakeApi(config: _config());
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('custom-customize')));
      await tester.pumpAndSettle();
      expect(find.text('Privacy preferences'), findsOneWidget);
      expect(find.byKey(const Key('custom-banner')), findsNothing);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Privacy preferences'), findsNothing);
      expect(find.byKey(const Key('custom-banner')), findsOneWidget);
      expect(api.records, 0, reason: 'Back is not a decision');

      // System Back (Android gesture / TV remote) does the same.
      await tester.tap(find.byKey(const Key('custom-customize')));
      await tester.pumpAndSettle();
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('custom-banner')), findsOneWidget);

      // A decision in layer 2 still commits (and is tagged custom-ui).
      await tester.tap(find.byKey(const Key('custom-customize')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save choices'));
      await tester.pumpAndSettle();
      expect(api.records, 1);
      expect(api.userAgent, contains('custom-ui'));
    });

    testWidgets('showVendors opens layer 2 with the vendor list',
        (tester) async {
      final api = _FakeApi(config: _config());
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-vendors')));
      await tester.pumpAndSettle();
      expect(find.text('Privacy preferences'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Vendor One'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Vendor One'), findsOneWidget);
    });

    testWidgets('close on first show = Reject all', (tester) async {
      final api = _FakeApi(config: _config());
      ConsentCategories? changed;
      await tester.pumpWidget(_app(api, onChange: (c) => changed = c));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-close')));
      await tester.pumpAndSettle();
      expect(api.records, 1);
      expect(changed?.advertising, isFalse);
      expect(changed?.analytics, isFalse);
      expect(find.byKey(const Key('custom-banner')), findsNothing);
    });

    testWidgets('close when reopened keeps the stored decision',
        (tester) async {
      final api = _FakeApi(config: _config());
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-accept')));
      await tester.pumpAndSettle();
      expect(api.records, 1);

      CookiePandaPreferences.open();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('custom-banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('custom-close')));
      await tester.pumpAndSettle();
      expect(api.records, 1, reason: 'close() on a reopen records nothing');
      expect(find.byKey(const Key('custom-banner')), findsNothing);
    });

    testWidgets('TV scope uses the builder too', (tester) async {
      final api = _FakeApi(config: _config());
      bool? isTv;
      await tester.pumpWidget(_app(api, tv: true, builder: (context, c, a) {
        isTv = c.isTv;
        return _sampleBanner(context, c, a);
      }));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('custom-banner')), findsOneWidget);
      expect(find.text('Navigate with your remote'), findsNothing);
      expect(isTv, isTrue);
    });
  });
}

class _ThrowingApi extends CookiePandaApi {
  _ThrowingApi() : super(baseUrl: 'http://test.local');

  @override
  Future<RemoteConfig> fetchConfig(String token,
          {String platform = 'flutter'}) async =>
      throw Exception('offline');

  @override
  Future<Gvl> fetchGvl({String? gvlUrl}) async => throw Exception('offline');

  @override
  Future<Set<int>> fetchAtp() async => throw Exception('offline');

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
  }) async {}
}
