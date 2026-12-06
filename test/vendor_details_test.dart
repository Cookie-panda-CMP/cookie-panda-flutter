// The vendor list + vendor details page (0.4.9): text formatting, the
// storage-disclosure loader (edge → vendor URL → failed), the TV and phone
// lists and details pages, per-vendor consent (row switch, details switch,
// Allow all / no vendors) and how it reaches the TC string.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cookie_panda/cookie_panda.dart';
import 'package:cookie_panda/src/api.dart';
import 'package:cookie_panda/src/gvl_atp.dart' show GvlNames, GvlVendorUrl;
import 'package:cookie_panda/src/vendor_format.dart';

const _criteo = GvlVendor(
  id: 91,
  name: 'Criteo SA',
  purposes: [1, 2, 3, 4, 7, 9, 10],
  specialPurposes: [1, 3],
  features: [1, 2, 3],
  usesCookies: true,
  cookieMaxAgeSeconds: 33696000,
  usesNonCookieAccess: true,
  stdRetention: 390,
  dataDeclaration: [1, 2, 3],
  urls: [
    GvlVendorUrl(
      langId: 'en',
      privacy: 'https://www.criteo.com/privacy/',
      legIntClaim: 'https://www.criteo.com/privacy/how-we-use-your-data/',
    ),
    GvlVendorUrl(langId: 'fr', privacy: 'https://www.criteo.com/fr/privacy/'),
  ],
  deviceStorageDisclosureUrl:
      'https://privacy.criteo.com/iab-europe/tcfv2/disclosure.json',
);

const _google = GvlVendor(
  id: 755,
  name: 'Google Advertising Products',
  purposes: [1, 3, 4],
  legIntPurposes: [2, 7, 9, 10],
  specialPurposes: [1, 2, 3],
  features: [1, 2],
  specialFeatures: [1],
  usesCookies: true,
  cookieMaxAgeSeconds: 34186669,
  cookieRefresh: true,
  stdRetention: 548,
  purposeRetention: {3: 180, 4: 180},
  specialPurposeRetention: {1: 1096},
  urls: [
    GvlVendorUrl(
      langId: 'en',
      privacy: 'https://business.safety.google/privacy/',
      legIntClaim: 'https://policies.google.com/privacy#europeanrequirements',
    ),
  ],
  deviceStorageDisclosureUrl:
      'https://www.gstatic.com/iabtcf/deviceStorageDisclosure.json',
);

const _quiet = GvlVendor(id: 8, name: 'Quiet Ltd', purposes: [1]);

const _vendors = [_criteo, _google, _quiet];

const _names = GvlNames(
  purposes: {
    1: 'Store and/or access information on a device',
    2: 'Use limited data to select advertising',
    3: 'Create profiles for personalised advertising',
    4: 'Use profiles to select personalised advertising',
    7: 'Measure advertising performance',
    9: 'Understand audiences through statistics or combinations of data from different sources',
    10: 'Develop and improve services',
  },
  specialPurposes: {
    1: 'Ensure security, prevent and detect fraud, and fix errors',
    2: 'Deliver and present advertising and content',
    3: 'Save and communicate privacy choices',
  },
  features: {
    1: 'Match and combine data from other data sources',
    2: 'Link different devices',
    3: 'Identify devices based on information transmitted automatically',
  },
  specialFeatures: {1: 'Use precise geolocation data'},
  dataCategories: {
    1: 'IP addresses',
    2: 'Device characteristics',
    3: 'Device identifiers',
  },
);

const _storageJson = {
  'disclosures': [
    {
      'identifier': 'uid',
      'type': 'cookie',
      'maxAgeSeconds': 33696000,
      'domains': ['criteo.com'],
      'purposes': [1, 2, 4],
    },
    {
      'identifier': 'optout',
      'type': 'cookie',
      'maxAgeSeconds': 33696000,
      'domain': 'criteo.com',
      'purposes': <int>[],
      'optOut': true,
    },
    {
      'identifier': 'cto_bundle',
      'type': 'web',
      'maxAgeSeconds': null,
      'domains': ['*'],
      'purposes': [7],
    },
    {
      'identifier': 'sync',
      'type': 'app',
      'maxAgeSeconds': 0,
      'description': 'Syncs ids',
    },
  ],
  'domains': [
    {'domain': '*.criteo.com', 'use': 'Personalized ads'},
  ],
};

String? _focused() => FocusManager.instance.primaryFocus?.debugLabel;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void _tvView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

void _phoneView(WidgetTester tester) {
  // 585×1266 logical: the test font (every glyph a square) is wider than a
  // real one, so a 390 px wide phone would overflow the existing header.
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Finder _semanticsValue(String v) =>
    find.byWidgetPredicate((w) => w is Semantics && w.properties.value == v);

/// Reads the vendor consent / LI bitfields out of a TC string's core segment.
({Set<int> consents, Set<int> li}) _decodeVendors(String tc) {
  final core = tc.split('.').first;
  final bytes = base64Url.decode(base64Url.normalize(core));
  final bits = StringBuffer();
  for (final b in bytes) {
    bits.write(b.toRadixString(2).padLeft(8, '0'));
  }
  final s = bits.toString();
  var pos = 213; // version … publisherCC
  int read(int n) {
    final v = int.parse(s.substring(pos, pos + n), radix: 2);
    pos += n;
    return v;
  }

  Set<int> section() {
    final max = read(16);
    expect(read(1), 0, reason: 'bitfield encoding');
    final out = <int>{};
    for (var id = 1; id <= max; id++) {
      if (read(1) == 1) out.add(id);
    }
    return out;
  }

  final consents = section();
  final li = section();
  return (consents: consents, li: li);
}

void main() {
  group('formatting', () {
    test('durations', () {
      expect(durationText(1), '1 day');
      expect(durationText(59), '59 days');
      expect(durationText(60), '2 months');
      expect(durationText(390), '13 months');
      expect(daysFromSeconds(100), 1);
      expect(daysFromSeconds(33696000), 390);
    });

    test('row summary line', () {
      expect(
        vendorSummaryLine(_criteo),
        '7 purposes  ·  cookies up to 13 months  ·  keeps data 13 months',
      );
      expect(
        vendorSummaryLine(_google),
        '3 purposes  ·  4 on legitimate interest  ·  '
        'cookies up to 13 months  ·  keeps data 18 months',
      );
      expect(vendorSummaryLine(_quiet), '1 purpose  ·  no cookies');
      expect(
        vendorSummaryLine(
          const GvlVendor(id: 2, name: 'S', usesCookies: true),
        ),
        'No consent purposes  ·  session cookies',
      );
    });

    test('details subline, initials, urls', () {
      expect(
        vendorSubline(_criteo),
        'IAB TCF vendor 91 · 7 purposes · 2 special purposes · 3 features',
      );
      expect(vendorSubline(_quiet), 'IAB TCF vendor 8 · 1 purpose');
      expect(
        vendorSubline(_google),
        'IAB TCF vendor 755 · 3 purposes · 3 special purposes · '
        '2 features · 1 special feature',
      );
      expect(vendorInitials('Criteo SA'), 'CS');
      expect(vendorInitials('Magnite, Inc. '), 'MI');
      expect(vendorInitials('1plusX AG'), '1A');
      expect(vendorInitials('Ößa'), 'Ö');
      expect(displayUrl('https://www.criteo.com/privacy/'), 'www.criteo.com/privacy');
    });

    test('facts keep every disclosure, with the real purpose ids', () {
      final f = VendorFacts.of(_google, names: _names);
      expect(f.consent.map((p) => p.id), [1, 3, 4]);
      expect(f.legitimateInterest.map((p) => p.id), [2, 7, 9, 10]);
      expect(f.consent.first.name, 'Store and/or access information on a device');
      expect(f.specialPurposes.map((p) => p.name), contains('Save and communicate privacy choices'));
      expect(f.features.length, 2);
      expect(f.specialFeatures.single.name, 'Use precise geolocation data');
      expect(f.retention.map((r) => '${r.name}: ${r.days}'), [
        'Create profiles for personalised advertising: 180',
        'Use profiles to select personalised advertising: 180',
        'Ensure security, prevent and detect fraud, and fix errors: 1096',
      ]);
      expect(f.privacyUrl, 'https://business.safety.google/privacy/');
      expect(f.legIntUrl, 'https://policies.google.com/privacy#europeanrequirements');
      expect(f.storageUrl, endsWith('deviceStorageDisclosure.json'));
      expect(f.cookieDays, 396);
      expect(f.stdRetention, 548);
      expect(f.consentLine, 'Consent for the 3 purposes below');

      final c = VendorFacts.of(_criteo, names: _names, locale: 'fr');
      expect(c.consent.map((p) => p.id), [1, 2, 3, 4, 7, 9, 10]);
      expect(c.privacyUrl, 'https://www.criteo.com/fr/privacy/');
      expect(c.legIntUrl, isNull, reason: 'no LI purposes → no LI claim link');
      expect(c.dataCategories, ['IP addresses', 'Device characteristics', 'Device identifiers']);
      expect(VendorFacts.of(_quiet).consentLine, 'Consent for the 1 purpose below');
    });

    test('storage disclosure parsing and table cells', () {
      final d = parseVendorStorage(_storageJson);
      expect(d.items.length, 4);
      expect(d.domains.single.use, 'Personalized ads');
      final uid = d.items[0], optout = d.items[1], bundle = d.items[2], sync = d.items[3];
      expect(storageTypeLabel(uid.type), 'Cookie');
      expect(storageTypeLabel(bundle.type), 'Web storage');
      expect(storageTypeLabel(sync.type), 'App storage');
      expect(storageTypeLabel('indexedDb'), 'IndexedDb');
      expect(storageExpires(uid), '13 months');
      expect(storageExpires(bundle), 'Session');
      expect(storageExpires(sync), 'Session');
      expect(storageDomain(optout), 'criteo.com', reason: '`domain` string');
      expect(storageDomain(bundle), '*');
      expect(storageUsedFor(uid), 'Purposes 1, 2, 4');
      expect(storageUsedFor(bundle), 'Purpose 7');
      expect(storageUsedFor(optout), 'Remembers your opt-out');
      expect(storageUsedFor(sync), 'Syncs ids');
      expect(() => parseVendorStorage({'nope': 1}), throwsFormatException);
    });
  });

  group('CookiePandaApi.fetchVendorStorage', () {
    test('edge copy first', () async {
      final calls = <Uri>[];
      final api = CookiePandaApi(
        baseUrl: 'https://edge.test',
        client: MockClient((r) async {
          calls.add(r.url);
          return http.Response(jsonEncode(_storageJson), 200);
        }),
      );
      final d = await api.fetchVendorStorage(_criteo);
      expect(d.items.length, 4);
      expect(calls.single.toString(), 'https://edge.test/v1/vendor-storage/91.js');
      // Cached for the session.
      await api.fetchVendorStorage(_criteo);
      expect(calls.length, 1);
    });

    test('edge 404 → the vendor URL directly', () async {
      final calls = <String>[];
      final api = CookiePandaApi(
        baseUrl: 'https://edge.test',
        client: MockClient((r) async {
          calls.add(r.url.toString());
          if (r.url.host == 'edge.test') return http.Response('not found', 404);
          return http.Response(jsonEncode(_storageJson), 200);
        }),
      );
      final d = await api.fetchVendorStorage(_criteo, directFallback: true);
      expect(d.items.first.identifier, 'uid');
      expect(calls, [
        'https://edge.test/v1/vendor-storage/91.js',
        'https://privacy.criteo.com/iab-europe/tcfv2/disclosure.json',
      ]);
    });

    test('both fail → error (and the failure is not cached)', () async {
      var n = 0;
      final api = CookiePandaApi(
        baseUrl: 'https://edge.test',
        client: MockClient((r) async {
          n++;
          return http.Response('nope', 404);
        }),
      );
      await expectLater(
        api.fetchVendorStorage(_criteo, directFallback: true),
        throwsException,
      );
      expect(n, 2);
      await expectLater(
        api.fetchVendorStorage(_criteo, directFallback: true),
        throwsException,
      );
      expect(n, 4, reason: 'retried');
    });

    test('no direct fetch on web, for http, or when too large', () async {
      final seen = <String>[];
      final big = 'x' * (CookiePandaApi.maxStorageDisclosureBytes + 10);
      final api = CookiePandaApi(
        baseUrl: 'https://edge.test',
        client: MockClient((r) async {
          seen.add(r.url.toString());
          if (r.url.host == 'edge.test') return http.Response('', 404);
          return http.Response(big, 200);
        }),
      );
      // Web (CORS): only the edge.
      await expectLater(
        api.fetchVendorStorage(_criteo, directFallback: false),
        throwsException,
      );
      expect(seen, ['https://edge.test/v1/vendor-storage/91.js']);
      // http:// is never fetched.
      seen.clear();
      await expectLater(
        api.fetchVendorStorage(
          const GvlVendor(
            id: 5,
            name: 'Plain',
            deviceStorageDisclosureUrl: 'http://plain.test/ds.json',
          ),
          directFallback: true,
        ),
        throwsException,
      );
      expect(seen, ['https://edge.test/v1/vendor-storage/5.js']);
      // More than ~512 KB is refused.
      await expectLater(
        api.fetchVendorStorage(_criteo, directFallback: true),
        throwsException,
      );
    });
  });

  group('TV vendor list and details', () {
    late List<VendorChoices> saved;
    late int accepts;
    late int backs;

    Widget app({
      bool withLI = false,
      VendorStorageLoader? loader,
      bool openVendorList = true,
      TextDirection dir = TextDirection.ltr,
    }) =>
        MaterialApp(
          home: Directionality(
            textDirection: dir,
            child: TvCustomizeTemplate(
            config: const AppBannerConfig(),
            groups: tcfConsentGroups(),
            specialFeatures: tcfSpecialFeatureGroups(),
            vendors: _vendors,
            gvlNames: _names,
            vendorCount: _vendors.length,
            openVendorList: openVendorList,
            withLI: withLI,
            storageLoader: loader,
            onAcceptAll: () => accepts++,
            onSave: (_, __, ___) => fail('onSaveWithVendors wins'),
            onSaveWithVendors: (g, sf, li, v) => saved.add(v),
            onBack: () => backs++,
            ),
          ),
        );

    setUp(() {
      saved = [];
      accepts = 0;
      backs = 0;
    });

    testWidgets('rows: summary, LI tag, Details, switch; no old text block',
        (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Criteo SA'), findsOneWidget);
      expect(find.text(vendorSummaryLine(_criteo)), findsOneWidget);
      expect(find.text('Legitimate interest'), findsOneWidget, reason: 'Google only');
      expect(find.text('Details ›'), findsNWidgets(3));
      expect(find.text('Allow all vendors'), findsOneWidget);
      expect(find.text('Allow no vendors'), findsOneWidget);
      expect(find.textContaining('Consent purposes:'), findsNothing);
      expect(find.textContaining('Storage disclosure:'), findsNothing);
      // Lands on the first vendor row; the hint shows → Details.
      expect(_focused(), 'cp-tv-v:0');
      expect(find.text(TvCustomizeTemplate.vendorKeyHint), findsOneWidget);
      // Vendors start off.
      expect(_semanticsValue('On'), findsNothing);
    });

    testWidgets('OK switches a row; Right → Details → page; Back to the row',
        (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      await _key(tester, LogicalKeyboardKey.enter);
      expect(_semanticsValue('On'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'cp-tv-v:1');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_focused(), 'cp-tv-vd:1');
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_focused(), 'cp-tv-v:1');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);

      // The details page: Google.
      expect(find.text('Google Advertising Products'), findsOneWidget);
      expect(find.text('Allow Google Advertising Products'), findsOneWidget);
      expect(_focused(), 'cp-tv-d-consent');
      expect(find.text(vendorSubline(_google)), findsOneWidget);
      expect(find.text('ASKS YOUR CONSENT FOR'), findsOneWidget);
      expect(find.text('LEGITIMATE INTEREST'), findsOneWidget);
      expect(find.text('ALWAYS ON'), findsOneWidget);
      expect(find.text('FEATURES IT USES'), findsOneWidget);
      expect(find.text('SPECIAL FEATURES'), findsOneWidget);
      expect(find.text('STORAGE ON THIS TV'), findsOneWidget);
      expect(find.text('Privacy policy'), findsOneWidget);
      expect(find.text('Legitimate interest claim'), findsOneWidget);
      // Real purpose ids in the badges (3, 4 … not 1..n).
      expect(find.text('Create profiles for personalised advertising'), findsOneWidget);
      expect(find.text('Kept for Create profiles for personalised advertising'), findsOneWidget);
      expect(find.text('Kept for Ensure security, prevent and detect fraud, and fix errors'), findsOneWidget);
      // The stats: "13 months" (13 + a smaller unit) and "548 days".
      expect(find.text('13 months'), findsOneWidget);
      expect(find.text('548 days'), findsOneWidget);
      // No loader: failed state with the address.
      expect(find.text("Couldn't load the storage list."), findsOneWidget);
      expect(find.text('www.gstatic.com/iabtcf/deviceStorageDisclosure.json'), findsOneWidget);
      // Not in consent-li mode: no LI switch.
      expect(find.text('On unless you object'), findsNothing);

      // OK switches the vendor on here.
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_semanticsValue('On'), findsOneWidget);
      // Down to Back, Down again scrolls the body, Up scrolls back first.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'cp-tv-d-back');
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable).last);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(scroll.position.pixels, greaterThan(0));
      expect(_focused(), 'cp-tv-d-back');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(scroll.position.pixels, 0);
      expect(_focused(), 'cp-tv-d-back');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_focused(), 'cp-tv-d-consent');

      // System Back → the list, on Google's row, now switched on.
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(backs, 0, reason: 'Back closes the details page only');
      expect(find.text('Details ›'), findsNWidgets(3));
      expect(_focused(), 'cp-tv-v:1');
      expect(_semanticsValue('On'), findsNWidgets(2));

      // Save carries Criteo (row) + Google (details page).
      await tester.tap(find.text('Save choices'));
      await tester.pumpAndSettle();
      expect(saved.single.consent, {91, 755});
      expect(saved.single.legitimateInterest, isEmpty);
    });

    testWidgets('Back to all vendors row; Allow all / Allow no vendors',
        (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text('Allow Criteo SA'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_focused(), 'cp-tv-v:0');

      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_focused(), 'cp-tv-v-all');
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_semanticsValue('On'), findsNWidgets(3));
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_focused(), 'cp-tv-v-none');
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_semanticsValue('On'), findsNothing);
      // The hint is the plain one off the vendor rows.
      expect(find.text(TvCustomizeTemplate.keyHint), findsOneWidget);
    });

    testWidgets('consent-li: LI sub-row and LI switch on the page',
        (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app(withLI: true));
      await tester.pumpAndSettle();
      // Google's LI sub-row under its row, on until objected.
      expect(_focused(), 'cp-tv-v:0');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'cp-tv-vli:1');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text('On unless you object'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'cp-tv-d-li');
      await _key(tester, LogicalKeyboardKey.enter); // object
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save choices'));
      await tester.pumpAndSettle();
      expect(saved.single.legitimateInterest, isEmpty);
      expect(saved.single.consent, isEmpty);
    });

    testWidgets('storage: loading, then the table; empty',
        (tester) async {
      _tvView(tester);
      final pending = <int, Future<VendorStorageDisclosure>>{};
      Future<VendorStorageDisclosure> loader(GvlVendor v) => pending[v.id] ??=
          Future.delayed(
            const Duration(seconds: 1),
            () => v.id == 91
                ? parseVendorStorage(_storageJson)
                : v.id == 755
                    ? const VendorStorageDisclosure()
                    : throw Exception('x'),
          );
      await tester.pumpWidget(app(loader: loader));
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump();
      expect(find.text('Loading what it stores…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('WHAT IT STORES ON YOUR DEVICE'), findsOneWidget);
      expect(find.text('uid'), findsOneWidget);
      expect(find.text('Purposes 1, 2, 4'), findsOneWidget);
      expect(find.text('Remembers your opt-out'), findsOneWidget);
      expect(find.text('Web storage'), findsOneWidget);
      expect(find.text("From Criteo SA's device storage disclosure"), findsOneWidget);

      // Google: an empty disclosure.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Allow Google Advertising Products'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('No storage items declared.'), findsOneWidget);
    });

    testWidgets('storage fails: the address, and a retry next time',
        (tester) async {
      _tvView(tester);
      var calls = 0;
      Future<VendorStorageDisclosure> loader(GvlVendor v) async {
        calls++;
        throw Exception('404');
      }

      await tester.pumpWidget(app(loader: loader));
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text("Couldn't load the storage list."), findsOneWidget);
      expect(
        find.text('privacy.criteo.com/iab-europe/tcfv2/disclosure.json'),
        findsOneWidget,
      );
      expect(find.text('Full storage list'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.enter); // back to the list
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(calls, 2);
    });

    testWidgets('right-to-left mirrors the details page', (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app(dir: TextDirection.rtl));
      await tester.pumpAndSettle();
      // In RTL, Left moves to Details.
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_focused(), 'cp-tv-vd:0');
      await _key(tester, LogicalKeyboardKey.enter);
      final name = tester.getRect(find.text('Criteo SA'));
      final allow = tester.getRect(find.text('Allow Criteo SA'));
      expect(name.left, greaterThan(allow.right), reason: 'name on the right');
    });
  });

  group('phone vendor list and details', () {
    testWidgets('row switch, tap opens details, switch there, Back, Save',
        (tester) async {
      _phoneView(tester);
      VendorChoices? saved;
      final opened = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: MobileCustomizeTemplate(
            config: const AppBannerConfig(),
            groups: tcfConsentGroups(),
            specialFeatures: tcfSpecialFeatureGroups(),
            vendors: _vendors,
            gvlNames: _names,
            vendorCount: _vendors.length,
            openVendorList: true,
            withLI: true,
            onAcceptAll: () {},
            onSave: (_, __, ___) {},
            onSaveWithVendors: (_, __, ___, v) => saved = v,
            onBack: () {},
            storageLoader: (v) async => parseVendorStorage(_storageJson),
            openLink: opened.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Quiet Ltd'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(vendorSummaryLine(_criteo)), findsOneWidget);
      expect(find.textContaining('Consent purposes:'), findsNothing);
      // Row switch: Criteo on.
      final criteoRow = find.ancestor(
        of: find.text('Criteo SA'),
        matching: find.byType(InkWell),
      );
      await tester.tap(
        find.descendant(of: criteoRow.first, matching: find.byType(Switch)),
      );
      await tester.pumpAndSettle();

      // Tap Google's row → its details page.
      await tester.tap(find.text('Google Advertising Products'));
      await tester.pumpAndSettle();
      expect(find.text('Allow Google Advertising Products'), findsOneWidget);
      expect(find.text('Legitimate interest'), findsWidgets);
      expect(find.text('On unless you object'), findsOneWidget);
      expect(find.text(vendorSubline(_google)), findsOneWidget);
      expect(find.text('ASKS YOUR CONSENT FOR'), findsOneWidget);
      // Consent on, LI objected.
      final switches = find.byType(Switch);
      expect(switches, findsNWidgets(2));
      await tester.tap(switches.first);
      await tester.tap(switches.last);
      await tester.pumpAndSettle();
      // Storage items as compact cards; the links open the browser.
      await tester.scrollUntilVisible(
        find.text('Legitimate interest claim ↗'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Cookie · 13 months · criteo.com'), findsWidgets);
      expect(find.text('Used for: Purposes 1, 2, 4'), findsOneWidget);
      await tester.tap(find.text('Privacy policy ↗'));
      await tester.tap(find.text('Legitimate interest claim ↗'));
      expect(opened, [
        'https://business.safety.google/privacy/',
        'https://policies.google.com/privacy#europeanrequirements',
      ]);

      // System Back → the list; Google's switch shows on.
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Privacy preferences'), findsOneWidget);
      final on = tester
          .widgetList<Switch>(find.byType(Switch))
          .where((s) => s.value)
          .length;
      expect(on, 2);

      await tester.tap(find.text('Save choices'));
      await tester.pumpAndSettle();
      expect(saved!.consent, {91, 755});
      expect(saved!.legitimateInterest, isEmpty);
    });
  });

  group('CookiePandaScope: vendor choices reach the TC string', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('TV: one vendor switched on its page → only that vendor',
        (tester) async {
      _tvView(tester);
      final api = _ScopeApi();
      await tester.pumpWidget(
        MaterialApp(
          home: CookiePandaScope(
            token: 'cp_test',
            apiBaseUrl: 'http://test.local',
            api: api,
            tv: true,
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('See our 3 partners'));
      await tester.pumpAndSettle();
      // Google's row (sorted: Criteo, Google, Quiet) → Details → switch on.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(api.storageCalls, [755], reason: 'loaded when the page opened');
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pumpAndSettle();
      // Purpose 1 on too, then Save.
      await tester.tap(find.text('Save choices'));
      await tester.pumpAndSettle();
      expect(api.tcStrings.length, 1);
      final v = _decodeVendors(api.tcStrings.single);
      expect(v.consents, {755});
    });

    testWidgets('phone: Save with no vendor switched → no vendor consent; '
        'Accept all → every disclosed vendor', (tester) async {
      _phoneView(tester);
      final api = _ScopeApi();
      await tester.pumpWidget(
        MaterialApp(
          home: CookiePandaScope(
            token: 'cp_test',
            apiBaseUrl: 'http://test.local',
            api: api,
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customize'));
      await tester.pumpAndSettle();
      // Purpose 1 on, no vendors.
      await tester.tap(find.byType(Switch).first);
      await tester.tap(find.text('Save choices'));
      await tester.pumpAndSettle();
      expect(_decodeVendors(api.tcStrings.last).consents, isEmpty);

      CookiePandaPreferences.open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept all'));
      await tester.pumpAndSettle();
      expect(_decodeVendors(api.tcStrings.last).consents, {8, 91, 755});
    });
  });
}

class _ScopeApi extends CookiePandaApi {
  final tcStrings = <String>[];
  final storageCalls = <int>[];
  _ScopeApi() : super(baseUrl: 'http://test.local');

  @override
  Future<RemoteConfig> fetchConfig(
    String token, {
    String platform = 'flutter',
  }) async =>
      RemoteConfig.fromJson({
        'gdpr_applies': true,
        'tcf_enabled': true,
        'country': 'DE',
        'cmp_id': 300,
        'vendor_ids': [8, 91, 755],
      });

  @override
  Future<Gvl> fetchGvl({String? gvlUrl}) async => Gvl(
        version: 200,
        vendorIds: {8, 91, 755},
        vendors: [..._vendors]..sort((a, b) => a.name.compareTo(b.name)),
        names: _names,
      );

  @override
  Future<Set<int>> fetchAtp() async => {50};

  @override
  Future<VendorStorageDisclosure> fetchVendorStorage(
    GvlVendor vendor, {
    bool? directFallback,
  }) async {
    storageCalls.add(vendor.id);
    return parseVendorStorage(_storageJson);
  }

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
    tcStrings.add(tcString);
  }
}
