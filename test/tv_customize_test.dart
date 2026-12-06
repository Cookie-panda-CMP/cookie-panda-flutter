// The TV Customize screen (layer 2 on `tv: true`): sections, D-pad focus,
// switching a row, brand colors and shape, Save / Back, and the scope wiring.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cookie_panda/cookie_panda.dart';
import 'package:cookie_panda/src/api.dart';

const _vendors = [
  GvlVendor(id: 1, name: 'Vendor One', purposes: [1, 3, 4]),
  GvlVendor(id: 2, name: 'Vendor Two', purposes: [1, 7], legIntPurposes: [8]),
];

const _navy = Color(0xFF0F1B3D);
const _white = Color(0xFFFFFFFF);
const _amber = Color(0xFFFFB400);
const _ink = Color(0xFF111111);

AppBannerConfig _brand({ButtonShape shape = ButtonShape.square}) =>
    AppBannerConfig(
      theme: const AppBannerTheme(
        surface: _navy,
        text: _white,
        primary: _amber,
        primaryText: _ink,
      ),
      buttonShape: shape,
    );

String? _focused() => FocusManager.instance.primaryFocus?.debugLabel;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// The switch tracks, in order: their fill says on (primary) or off.
List<Color?> _tracks(WidgetTester tester) => tester
    .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
    .map((c) => c.decoration)
    .whereType<BoxDecoration>()
    .map((d) => d.color)
    .toList();

void _tvView(WidgetTester tester, {double dpr = 2}) {
  // A 1080p TV at DPR 2 = 960×540 logical px.
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

void main() {
  group('TvCustomizeTemplate', () {
    late Map<String, bool>? saved;
    late Map<String, bool>? savedLi;
    late int accepts;
    late int backs;

    Widget app({bool withLI = false, bool openVendorList = false}) =>
        MaterialApp(
          home: TvCustomizeTemplate(
            config: _brand(),
            groups: tcfConsentGroups(),
            specialFeatures: tcfSpecialFeatureGroups(),
            vendors: _vendors,
            vendorCount: _vendors.length,
            partnerCount: 3,
            withLI: withLI,
            openVendorList: openVendorList,
            onAcceptAll: () => accepts++,
            onSave: (g, sf, li) {
              saved = Map.of(g);
              savedLi = Map.of(li);
            },
            onBack: () => backs++,
          ),
        );

    setUp(() {
      saved = null;
      savedLi = null;
      accepts = 0;
      backs = 0;
    });

    testWidgets('renders every section in the brand colors', (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      expect(find.text('Privacy preferences'), findsOneWidget);
      expect(find.text('Accept all'), findsOneWidget);
      expect(find.text('Save choices'), findsOneWidget);
      expect(find.text(TvCustomizeTemplate.keyHint), findsOneWidget);
      expect(find.text('PURPOSES'), findsOneWidget);
      expect(find.text('SPECIAL FEATURES · OFF BY DEFAULT'), findsOneWidget);
      expect(find.text('VENDORS (2)'), findsOneWidget);
      expect(find.text('GOOGLE PARTNERS (3)'), findsOneWidget);
      expect(find.text('ABOUT YOUR CHOICES'), findsOneWidget);
      for (final g in tcfConsentGroups()) {
        expect(find.text(g.name), findsOneWidget);
      }
      for (final f in tcfSpecialFeatureGroups()) {
        expect(find.text(f.name), findsOneWidget);
      }
      expect(find.text('Vendor One'), findsOneWidget);
      expect(find.text('Vendor Two'), findsOneWidget);
      expect(find.text(legitimateInterestStatement), findsOneWidget);
      // Per-purpose counts (#25).
      expect(find.text('2 vendors seek consent'), findsOneWidget);

      // Background = the banner background; first focus = Accept all, filled
      // with the brand primary; every switch off (nothing pre-ticked, #21).
      final material = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Privacy preferences'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color, _navy);
      expect(_focused(), 'cp-tv-accept');
      final tracks = _tracks(tester);
      expect(tracks.first, _amber, reason: 'focused Accept all is primary');
      final title = tester.widget<Text>(find.text('Privacy preferences'));
      expect(title.style?.color, _white);
      final switchesOn = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.value == 'On',
      );
      final switchesOff = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.value == 'Off',
      );
      expect(switchesOn, findsNothing);
      // Purposes, special features and (0.4.9) one switch per vendor.
      expect(
        switchesOff,
        findsNWidgets(
          tcfConsentGroups().length +
              tcfSpecialFeatureGroups().length +
              _vendors.length,
        ),
      );
    });

    testWidgets(
        'D-pad: Left/Right in the button row, Down to a row, OK flips it',
        (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_focused(), 'cp-tv-save');
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_focused(), 'cp-tv-accept');

      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'cp-tv-p:0');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'cp-tv-p:1');
      // Left/Right do nothing on a row.
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_focused(), 'cp-tv-p:1');

      await _key(tester, LogicalKeyboardKey.enter);
      final on = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.value == 'On',
      );
      expect(on, findsOneWidget);
      // The switched-on track is the brand primary.
      expect(_tracks(tester).where((c) => c == _amber).length, 1);

      // OK again flips it back; then on once more and Save.
      await _key(tester, LogicalKeyboardKey.select);
      expect(on, findsNothing);
      await _key(tester, LogicalKeyboardKey.select);
      expect(on, findsOneWidget);

      await _key(tester, LogicalKeyboardKey.arrowUp);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_focused(), 'cp-tv-accept');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      final second = tcfConsentGroups()[1].name;
      expect(saved, isNotNull);
      expect(saved![second], isTrue);
      expect(saved!.values.where((v) => v).length, 1);
      expect(accepts, 0);
    });

    testWidgets('tapping a row flips it; Accept all and Back', (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      final first = tcfConsentGroups().first.name;
      await tester.tap(find.text(first));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.value == 'On',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Accept all'));
      await tester.pumpAndSettle();
      expect(accepts, 1);

      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(backs, 1);
    });

    testWidgets('consent-li: LI buttons and sub-rows, on until objected',
        (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app(withLI: true));
      await tester.pumpAndSettle();

      expect(find.text('Object to all legitimate interest'), findsOneWidget);
      expect(find.text(legitimateInterestNote), findsOneWidget);
      // Vendor Two declares LI for purpose 8 only: purpose 8's sub-row and
      // (0.4.9) Vendor Two's own sub-row under its vendor row.
      expect(
        find.text('Legitimate interest — on unless you object'),
        findsNWidgets(2),
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.value == 'On',
        ),
        findsNWidgets(2),
      );

      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'cp-tv-li-object');
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(savedLi, isNotNull);
      expect(savedLi!.values, everyElement(isFalse));
    });

    testWidgets('from the vendor link: lands on the first vendor',
        (tester) async {
      _tvView(tester);
      await tester.pumpWidget(app(openVendorList: true));
      await tester.pumpAndSettle();
      expect(_focused(), 'cp-tv-v:0');
    });

    testWidgets('shapes: pill buttons are round, square ones are not',
        (tester) async {
      _tvView(tester);
      BorderRadius? acceptRadius(ButtonShape shape) {
        final c = tester
            .widgetList<AnimatedContainer>(
              find.ancestor(
                of: find.text('Accept all'),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .first;
        return (c.decoration as BoxDecoration).borderRadius as BorderRadius?;
      }

      for (final (shape, r) in [
        (ButtonShape.pill, 13.0),
        (ButtonShape.rounded, 5.0),
        (ButtonShape.square, 0.0),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(shape),
            home: TvCustomizeTemplate(
              config: _brand(shape: shape),
              groups: tcfConsentGroups(),
              specialFeatures: tcfSpecialFeatureGroups(),
              onAcceptAll: () {},
              onSave: (_, __, ___) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(acceptRadius(shape)!.topLeft.x, r, reason: '$shape');
      }
      expect(ButtonShape.parse('nope'), ButtonShape.pill);
      expect(ButtonShape.parse(null), ButtonShape.pill);
    });
  });

  group('CookiePandaScope tv: true', () {
    testWidgets('Manage options opens the TV Customize; Back returns',
        (tester) async {
      _tvView(tester);
      SharedPreferences.setMockInitialValues({});
      final api = _FakeApi();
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

      await tester.tap(find.text('Manage options'));
      await tester.pumpAndSettle();
      expect(find.byType(TvCustomizeTemplate), findsOneWidget);
      expect(find.byType(MobileCustomizeTemplate), findsNothing);
      expect(find.byTooltip('Back'), findsNothing, reason: 'no app bar on TV');
      // Colors and shape come from /v1/config.
      final tv =
          tester.widget<TvCustomizeTemplate>(find.byType(TvCustomizeTemplate));
      expect(tv.config.theme.surface, _navy);
      expect(tv.config.theme.primaryText, _ink);
      expect(tv.config.buttonShape, ButtonShape.rounded);

      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(TvCustomizeTemplate), findsNothing);
      expect(find.text('Manage options'), findsOneWidget);
      expect(api.records, 0, reason: 'Back is not a decision');

      await tester.tap(find.text('Manage options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save choices'));
      await tester.pumpAndSettle();
      expect(api.records, 1);
      expect(find.byType(TvCustomizeTemplate), findsNothing);
    });
  });
}

class _FakeApi extends CookiePandaApi {
  int records = 0;
  _FakeApi() : super(baseUrl: 'http://test.local');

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
        'vendor_ids': [1, 2],
        'banner': {
          'colors': {
            'background': '#0f1b3d',
            'text': '#ffffff',
            'primary': '#ffb400',
            'primary_text': '#111111',
          },
          'behavior': {'button_shape': 'rounded'},
        },
      });

  @override
  Future<Gvl> fetchGvl({String? gvlUrl}) async =>
      const Gvl(version: 200, vendorIds: {1, 2}, vendors: _vendors);

  @override
  Future<Set<int>> fetchAtp() async => {50};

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
  }
}
