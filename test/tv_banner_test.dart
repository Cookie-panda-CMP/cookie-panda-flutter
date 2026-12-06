// The TV banner (layer 1, `TvConsentTemplate`): the five `behavior.tv_layout`
// placements fit real TV screens, shapes, colors, D-pad focus, and bar → panel
// under the IAB TCF.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cookie_panda/cookie_panda.dart';
import 'package:cookie_panda/src/api.dart';

const _navy = Color(0xFF0F1B3D);
const _white = Color(0xFFFFFFFF);
const _amber = Color(0xFFFFB400);
const _ink = Color(0xFF111111);

AppBannerConfig _config({
  TvLayout layout = TvLayout.card,
  ButtonShape shape = ButtonShape.pill,
  String focus = 'accept',
  String? message,
}) =>
    AppBannerConfig(
      theme: const AppBannerTheme(
        surface: _navy,
        text: _white,
        primary: _amber,
        primaryText: _ink,
      ),
      copy: message == null
          ? const AppBannerCopy()
          : AppBannerCopy(message: message),
      tv: TvSettings(enabled: true, initialFocus: focus),
      tvLayout: layout,
      buttonShape: shape,
    );

Widget _app(AppBannerConfig config, {bool vendors = true}) => MaterialApp(
      home: TvConsentTemplate(
        config: config,
        vendorCount: 12,
        onAcceptAll: () {},
        onRejectAll: () {},
        onManage: () {},
        onShowVendors: vendors ? () {} : null,
      ),
    );

void _screen(WidgetTester tester, Size physical, double dpr) {
  tester.view.physicalSize = physical;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

String? _focused() => FocusManager.instance.primaryFocus?.debugLabel;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// The decorated container that carries [color] as its fill.
BoxDecoration? _filled(WidgetTester tester, Color color) => [
      ...tester
          .widgetList<Container>(find.byType(Container))
          .map((c) => c.decoration),
      ...tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .map((c) => c.decoration),
    ].whereType<BoxDecoration>().where((d) => d.color == color).firstOrNull;

void main() {
  // 1080p TV at DPR 2 (960×540 logical), 720p at DPR 2 (640×360) and DPR 1
  // (1280×720), 1080p at DPR 1.5 (1280×720).
  const screens = [
    (Size(1920, 1080), 2.0),
    (Size(1280, 720), 2.0),
    (Size(1280, 720), 1.0),
    (Size(1920, 1080), 1.5),
  ];
  final long = '${layerOneDisclosure * 3} [[{vendors} ]]';

  for (final layout in TvLayout.values) {
    for (final (physical, dpr) in screens) {
      testWidgets(
          '${layout.name} fits ${physical.width.toInt()}x'
          '${physical.height.toInt()} at DPR $dpr', (tester) async {
        _screen(tester, physical, dpr);
        await tester.pumpWidget(_app(_config(layout: layout)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'no overflow');
        expect(find.text('Accept all'), findsOneWidget);
        expect(find.text('Reject all'), findsOneWidget);
        expect(find.text('Manage options'), findsOneWidget);
        expect(find.text('See our 12 partners  ›'), findsOneWidget);
        expect(find.text('Powered by Cookie Panda'), findsOneWidget);
        // The purposes box everywhere but the slim bar.
        expect(
          find.text('PURPOSES'),
          layout == TvLayout.bar ? findsNothing : findsOneWidget,
        );

        // A notice three times as long still fits: it scrolls.
        await tester.pumpWidget(
          _app(_config(layout: layout, message: long), vendors: false),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'long notice');
      });
    }
  }

  testWidgets('colors: banner background, text and primary focus',
      (tester) async {
    _screen(tester, const Size(1920, 1080), 2);
    await tester.pumpWidget(_app(_config()));
    await tester.pumpAndSettle();
    expect(_filled(tester, _navy), isNotNull, reason: 'card background');
    final title = tester.widget<Text>(find.text('We use cookies'));
    expect(title.style?.color, _white);
    // Accept all is focused: filled primary, label in primary text.
    expect(_focused(), 'cp-tv1-accept');
    expect(_filled(tester, _amber), isNotNull);
    final accept = tester.widget<Text>(find.text('Accept all'));
    expect(accept.style?.color, _ink);
  });

  testWidgets('shapes: card and button corners', (tester) async {
    _screen(tester, const Size(1920, 1080), 2);
    for (final (shape, card, button) in [
      (ButtonShape.pill, 14.0, 13.0),
      (ButtonShape.rounded, 8.0, 5.0),
      (ButtonShape.square, 2.0, 0.0),
    ]) {
      await tester.pumpWidget(_app(_config(shape: shape)));
      await tester.pumpAndSettle();
      final cardBox = _filled(tester, _navy)!;
      expect(
        (cardBox.borderRadius as BorderRadius).topLeft.x,
        card,
        reason: '$shape card',
      );
      final focusedButton = _filled(tester, _amber)!;
      expect(
        (focusedButton.borderRadius as BorderRadius).topLeft.x,
        button,
        reason: '$shape button',
      );
      // Rebuild from scratch for the next shape.
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('card: Left/Right along the row, Up/Down scroll the notice',
      (tester) async {
    _screen(tester, const Size(1280, 720), 2); // 640×360: the notice overflows
    await tester.pumpWidget(_app(_config(message: long)));
    await tester.pumpAndSettle();
    expect(_focused(), 'cp-tv1-accept');
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focused(), 'cp-tv1-reject');
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focused(), 'cp-tv1-manage');
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focused(), 'cp-tv1-vendors');
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focused(), 'cp-tv1-vendors', reason: 'end of the row');
    await _key(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focused(), 'cp-tv1-manage');

    final scroll =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(scroll.pixels, greaterThan(0));
    expect(_focused(), 'cp-tv1-manage', reason: 'Down scrolls, focus stays');
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(scroll.pixels, 0);
  });

  testWidgets('panel: Up/Down move down the column, past it they scroll',
      (tester) async {
    _screen(tester, const Size(1280, 720), 2);
    var managed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TvConsentTemplate(
          config: _config(layout: TvLayout.panel, message: long),
          vendorCount: 12,
          onAcceptAll: () {},
          onRejectAll: () {},
          onManage: () => managed++,
          onShowVendors: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_focused(), 'cp-tv1-accept');
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focused(), 'cp-tv1-accept', reason: 'Left/Right do nothing');
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focused(), 'cp-tv1-reject');
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focused(), 'cp-tv1-vendors');
    final scroll =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focused(), 'cp-tv1-vendors');
    expect(scroll.pixels, greaterThan(0), reason: 'Down at the last scrolls');
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(managed, 1, reason: 'OK runs Manage options');
  });

  testWidgets('initial focus follows tv.initialFocus', (tester) async {
    _screen(tester, const Size(1920, 1080), 2);
    await tester.pumpWidget(_app(_config(focus: 'manage')));
    await tester.pumpAndSettle();
    expect(_focused(), 'cp-tv1-manage');
  });

  testWidgets('parsing: unknown layout is the card, bar folds under TCF',
      (_) async {
    expect(TvLayout.parse('nope'), TvLayout.card);
    expect(TvLayout.parse(null), TvLayout.card);
    expect(TvLayout.parse('drawer'), TvLayout.drawer);
    expect(TvLayout.bar.shownWith(tcfApplies: true), TvLayout.panel);
    expect(TvLayout.bar.shownWith(tcfApplies: false), TvLayout.bar);
    expect(TvLayout.full.shownWith(tcfApplies: true), TvLayout.full);
  });

  for (final (tcf, expected) in [
    (true, TvLayout.panel),
    (false, TvLayout.bar),
  ]) {
    testWidgets('scope: tv_layout bar is ${expected.name} when TCF=$tcf',
        (tester) async {
      _screen(tester, const Size(1920, 1080), 2);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          home: CookiePandaScope(
            token: 'cp_test',
            apiBaseUrl: 'http://test.local',
            api: _FakeApi(tcf: tcf),
            tv: true,
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final t =
          tester.widget<TvConsentTemplate>(find.byType(TvConsentTemplate));
      expect(t.config.tvLayout, expected);
      expect(t.config.buttonShape, ButtonShape.square);
      expect(t.config.theme.surface, _navy);
      expect(
        find.text('PURPOSES'),
        expected == TvLayout.bar ? findsNothing : findsOneWidget,
      );
    });
  }
}

class _FakeApi extends CookiePandaApi {
  final bool tcf;
  _FakeApi({required this.tcf}) : super(baseUrl: 'http://test.local');

  @override
  Future<RemoteConfig> fetchConfig(
    String token, {
    String platform = 'flutter',
  }) async =>
      RemoteConfig.fromJson({
        if (tcf) ...{'gdpr_applies': true, 'tcf_enabled': true},
        'country': tcf ? 'DE' : 'US',
        'cmp_id': 300,
        'vendor_ids': [1],
        'banner': {
          'colors': {
            'background': '#0f1b3d',
            'text': '#ffffff',
            'primary': '#ffb400',
            'primary_text': '#111111',
          },
          'behavior': {'tv_layout': 'bar', 'button_shape': 'square'},
        },
      });

  @override
  Future<Gvl> fetchGvl({String? gvlUrl}) async => const Gvl(
        version: 200,
        vendorIds: {1},
        vendors: [
          GvlVendor(id: 1, name: 'Vendor One', purposes: [1, 3]),
        ],
      );

  @override
  Future<Set<int>> fetchAtp() async => {};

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
