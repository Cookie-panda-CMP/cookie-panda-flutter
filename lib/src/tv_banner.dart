/// TV layer 1: [TvConsentTemplate], design "B" in the five
/// `behavior.tv_layout` placements. A part of `templates.dart` so it shares
/// the TV look, buttons and focus helpers with the TV Customize screen.
part of 'templates.dart';

/// TV / CTV consent banner (layer 1) with D-pad / remote focus.
///
/// Design "B", the same banner as the Roku, Android TV, tvOS and TV-HTML5
/// SDKs: the title, the full layer-1 notice (it scrolls when long), the
/// purposes in a tinted box, the buttons Accept all · Reject all · Manage
/// options with the "See our N partners ›" link, and "Powered by Cookie
/// Panda". Colors are the banner's own (`colors.background`, `colors.text`,
/// `colors.primary`, `colors.primary_text`), the same as the TV Customize
/// screen; corners follow `behavior.button_shape`.
///
/// `behavior.tv_layout` ([AppBannerConfig.tvLayout]) picks where it sits:
/// [TvLayout.card] (centered on a dimmed app), [TvLayout.panel] (bottom edge),
/// [TvLayout.drawer] (right side), [TvLayout.bar] (slim bottom strip, no
/// purposes box; never under the TCF) or [TvLayout.full] (whole screen).
///
/// Sizes are TV px on a 1920×1080 screen, scaled to the actual screen (a
/// 1080p Android TV at DPR 2 is 960×540 logical px, so every size is halved;
/// 1280×720 at DPR 2 is a third).
///
/// D-pad: in card, bar and full the buttons are a row: Left / Right move
/// along it and Up / Down scroll the notice. In panel and drawer they are a
/// column: Up / Down move, and Up on the first / Down on the last scroll the
/// notice. OK runs the focused button.
class TvConsentTemplate extends StatefulWidget {
  final AppBannerConfig config;
  final VoidCallback onAcceptAll;
  final VoidCallback onRejectAll;
  final VoidCallback onManage;

  /// Disclosed GVL vendor count; `null` while the GVL is still loading.
  final int? vendorCount;

  /// Direct, D-pad-focusable route from layer 1 to the vendor list (#6).
  final VoidCallback? onShowVendors;

  /// Fetched GVL — layer 1 must name Purposes/Special Features with ITS names (#7).
  final GvlNames gvlNames;

  const TvConsentTemplate({
    super.key,
    required this.config,
    required this.onAcceptAll,
    required this.onRejectAll,
    required this.onManage,
    this.vendorCount,
    this.onShowVendors,
    this.gvlNames = const GvlNames(),
  });

  @override
  State<TvConsentTemplate> createState() => _TvConsentTemplateState();
}

class _TvConsentTemplateState extends State<TvConsentTemplate> {
  final ScrollController _scroll = ScrollController();
  final Map<String, FocusNode> _nodes = {};

  /// The focusable controls in focus order: accept, reject, manage, vendors.
  List<String> _order = const [];

  /// TV px → logical px for the current screen.
  double _u = 0.5;

  /// Line height of the notice in TV px, for the three-line scroll step.
  double _noticeLine = 33;

  FocusNode _node(String key) =>
      _nodes.putIfAbsent(key, () => FocusNode(debugLabel: 'cp-tv1-$key'));

  double p(double px) => px * _u;

  TvLayout get _layout => widget.config.tvLayout;
  bool get _stacked => _layout == TvLayout.panel || _layout == TvLayout.drawer;

  @override
  void initState() {
    super.initState();
    // First focus: as before, `tv.initialFocus` (accept | reject | manage).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final want = widget.config.tv.initialFocus;
      final key = _order.contains(want) ? want : 'accept';
      _node(key).requestFocus();
    });
  }

  @override
  void dispose() {
    for (final n in _nodes.values) {
      n.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  // ---- D-pad ---------------------------------------------------------------

  int? _focusedIndex() {
    final primary = FocusManager.instance.primaryFocus;
    for (var i = 0; i < _order.length; i++) {
      if (identical(_nodes[_order[i]], primary)) return i;
    }
    return null;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final i = _focusedIndex();
    if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.arrowRight) {
      if (_stacked) return KeyEventResult.handled; // a column: nothing to do
      var dir = k == LogicalKeyboardKey.arrowRight ? 1 : -1;
      if (rtl) dir = -dir;
      _focusAt(i == null ? 0 : i + dir);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown) {
      final dir = k == LogicalKeyboardKey.arrowDown ? 1 : -1;
      if (_stacked && i != null) {
        final j = i + dir;
        if (j >= 0 && j < _order.length) {
          _focusAt(j);
          return KeyEventResult.handled;
        }
      }
      // Every word stays reachable: Up/Down scroll the notice.
      _scrollNotice(dir);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _focusAt(int i) {
    if (i < 0 || i >= _order.length) return;
    _node(_order[i]).requestFocus();
  }

  void _scrollNotice(int dir) {
    if (!_scroll.hasClients) return;
    final s = _scroll.position;
    final to = (s.pixels + dir * p(_noticeLine) * 3)
        .clamp(s.minScrollExtent, s.maxScrollExtent);
    if (to == s.pixels) return;
    _scroll.animateTo(
      to,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  // ---- build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final look = _TvLook.of(widget.config);
    final size = MediaQuery.sizeOf(context);
    // Fit the 1920×1080 design into the screen, whatever its shape.
    final w = size.width > 0 ? size.width : 960.0;
    final h = size.height > 0 ? size.height : 540.0;
    _u = math.min(w / 1920, h / 1080);
    _order = [
      'accept',
      if (widget.config.showRejectAll) 'reject',
      'manage',
      if (widget.onShowVendors != null) 'vendors',
    ];
    final body = switch (_layout) {
      TvLayout.card => _card(look, size),
      TvLayout.panel => _panel(look, size),
      TvLayout.drawer => _drawer(look, size),
      TvLayout.bar => _bar(look, size),
      TvLayout.full => _full(look, size),
    };
    return Material(
      type: MaterialType.transparency,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: body,
      ),
    );
  }

  // ---- shared pieces -------------------------------------------------------

  Widget _title(_TvLook look, double px) => Text(
        widget.config.copy.title,
        style: TextStyle(
          fontSize: p(px),
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: look.fg,
        ),
      );

  /// The layer-1 notice with the live vendor count (TCF v2.2 #3–#12), and the
  /// purposes box under it ([boxItem] null = no box). Scrolls, never clips:
  /// every word must stay reachable.
  Widget _notice(
    _TvLook look, {
    required double font,
    double? boxItem,
    double boxGap = 20,
    double endPad = 28,
  }) {
    _noticeLine = font * 1.5;
    final items = layer1PurposeItems(names: widget.gvlNames, useStack: true);
    final c = widget.config.copy;
    return RawScrollbar(
      controller: _scroll,
      thumbVisibility: true,
      thickness: p(4),
      radius: Radius.circular(p(2)),
      thumbColor: look.fg.withValues(alpha: 0.3),
      child: SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsetsDirectional.only(end: p(endPad)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              renderDisclosure(c.message, widget.vendorCount),
              style: TextStyle(
                fontSize: p(font),
                height: 1.5,
                color: look.muted,
              ),
            ),
            if (boxItem != null && !items.isEmpty) ...[
              SizedBox(height: p(boxGap)),
              // The purposes as a list (GVL names, check #7): purpose 1 +
              // Stack 42, which covers 2-11 exactly.
              Layer1PurposesBox(
                items: items,
                purposesLabel: c.purposesLabel,
                specialFeaturesLabel: c.specialFeaturesLabel,
                ink: look.fg,
                style: Layer1PurposesBoxStyle(
                  p(24),
                  p(look.boxR),
                  p(boxItem * 0.75),
                  p(boxItem),
                  p(boxItem * 0.9),
                  p(6),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<(String, String, VoidCallback)> get _actions => [
        ('accept', widget.config.copy.acceptAll, widget.onAcceptAll),
        if (widget.config.showRejectAll)
          ('reject', widget.config.copy.rejectAll, widget.onRejectAll),
        ('manage', 'Manage options', widget.onManage),
      ];

  Widget _button(
    _TvLook look,
    (String, String, VoidCallback) a, {
    required double height,
    required double font,
  }) =>
      _TvActionButton(
        look: look,
        u: _u,
        node: _node(a.$1),
        label: a.$2,
        onPressed: a.$3,
        height: height,
        fontSize: font,
        minWidth: 180,
      );

  /// "See our N partners ›" (TCF v2.2 #6): quiet text that takes the filled
  /// button look when focused.
  Widget? _vendorLink(
    _TvLook look, {
    required double height,
    double font = 21,
  }) {
    final show = widget.onShowVendors;
    if (show == null) return null;
    final label =
        '${renderDisclosure(widget.config.copy.vendors, widget.vendorCount)}  ›';
    return _TvFocusable(
      node: _node('vendors'),
      onActivate: show,
      builder: (focused) => Semantics(
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: p(height),
          padding: EdgeInsets.symmetric(horizontal: p(20)),
          decoration: BoxDecoration(
            color: focused ? look.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(p(look.buttonRadius(height))),
          ),
          // As wide as the label (an aligned Container would take the whole
          // row and push the link under the buttons).
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: p(font),
                fontWeight: FontWeight.w500,
                color: focused ? look.primaryText : look.fg,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The buttons in a row with the vendor link at the far end; the link drops
  /// under the buttons when both do not fit.
  Widget _actionRow(
    _TvLook look, {
    double height = 52,
    double font = 22,
    double linkFont = 21,
  }) {
    final link = _vendorLink(look, height: height, font: linkFont);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: p(14),
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, a) in _actions.indexed) ...[
              if (i > 0) SizedBox(width: p(14)),
              _button(look, a, height: height, font: font),
            ],
          ],
        ),
        if (link != null) link,
      ],
    );
  }

  /// The buttons as a full-width column (panel, drawer), the link under them.
  Widget _buttonColumn(_TvLook look) {
    final link = _vendorLink(look, height: 54);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, a) in _actions.indexed) ...[
          if (i > 0) SizedBox(height: p(12)),
          _button(look, a, height: 54, font: 22),
        ],
        if (link != null) ...[
          SizedBox(height: p(16)),
          Center(child: link),
        ],
      ],
    );
  }

  Widget _poweredBy(_TvLook look, double px) => Text(
        widget.config.copy.poweredBy,
        style: TextStyle(
          fontSize: p(px),
          height: 1.25,
          color: look.fg.withValues(alpha: 0.4),
        ),
      );

  BoxShadow _shadow(double blur, Offset offset) => BoxShadow(
        color: const Color(0x80000000),
        blurRadius: p(blur),
        offset: offset * _u,
      );

  // ---- the five layouts ----------------------------------------------------

  /// Design "B": a centered card on a dimmed app, one row of buttons.
  Widget _card(_TvLook look, Size size) {
    return ColoredBox(
      color: const Color(0x9E000000), // rgba(0,0,0,.62)
      child: Center(
        child: Container(
          width: math.min(p(1120), size.width * 0.92),
          constraints: BoxConstraints(maxHeight: size.height * 0.92),
          padding: EdgeInsetsDirectional.fromSTEB(p(60), p(48), p(48), p(36)),
          decoration: BoxDecoration(
            color: look.bg,
            borderRadius: BorderRadius.circular(p(look.cardR)),
            boxShadow: [_shadow(60, const Offset(0, 30))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(look, 28),
              SizedBox(height: p(16)),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: p(400)),
                  child: _notice(look, font: 22, boxItem: 20),
                ),
              ),
              SizedBox(height: p(28)),
              _actionRow(look),
              if (widget.config.showPoweredBy) ...[
                SizedBox(height: p(22)),
                _poweredBy(look, 16),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Docked to the bottom edge, full width, no dim: text | stacked buttons.
  Widget _panel(_TvLook look, Size size) {
    final r = Radius.circular(p(look.cardR));
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        height: math.min(p(500), size.height * 0.7),
        decoration: BoxDecoration(
          color: look.bg,
          borderRadius: BorderRadius.only(topLeft: r, topRight: r),
          boxShadow: [_shadow(48, const Offset(0, -12))],
        ),
        child: Stack(
          children: [
            Padding(
              padding:
                  EdgeInsetsDirectional.fromSTEB(p(80), p(44), p(48), p(52)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _title(look, 28),
                        SizedBox(height: p(16)),
                        Flexible(
                          child: _notice(
                            look,
                            font: 21,
                            boxItem: 19,
                            boxGap: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: p(48)),
                  Padding(
                    padding: EdgeInsets.only(top: p(8)),
                    child: SizedBox(width: p(340), child: _buttonColumn(look)),
                  ),
                ],
              ),
            ),
            if (widget.config.showPoweredBy)
              PositionedDirectional(
                start: p(80),
                bottom: p(18),
                child: _poweredBy(look, 16),
              ),
          ],
        ),
      ),
    );
  }

  /// Down the right side, full height, on a light dim: stacked buttons.
  Widget _drawer(_TvLook look, Size size) {
    return ColoredBox(
      color: const Color(0x59000000), // rgba(0,0,0,.35)
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Container(
          width: math.min(p(720), size.width * 0.6),
          height: double.infinity,
          padding: EdgeInsetsDirectional.fromSTEB(p(56), p(52), p(56), p(20)),
          decoration: BoxDecoration(
            color: look.bg,
            boxShadow: [_shadow(60, const Offset(-15, 0))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(look, 30),
              SizedBox(height: p(16)),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: p(480)),
                  child: _notice(
                    look,
                    font: 21,
                    boxItem: 19,
                    boxGap: 18,
                    endPad: 12,
                  ),
                ),
              ),
              SizedBox(height: p(24)),
              _buttonColumn(look),
              if (widget.config.showPoweredBy) ...[
                SizedBox(height: p(14)),
                _poweredBy(look, 16),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// A slim strip along the bottom, one row, no dim. Outside the IAB TCF
  /// only (the scope shows the panel there), so no purposes box.
  Widget _bar(_TvLook look, Size size) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(p(60), 0, p(60), p(48)),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: look.bg,
            borderRadius: BorderRadius.circular(p(math.min(look.cardR, 22))),
            boxShadow: [_shadow(40, const Offset(0, 12))],
          ),
          child: Stack(
            children: [
              Padding(
                padding:
                    EdgeInsetsDirectional.fromSTEB(p(40), p(24), p(30), p(34)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _title(look, 23),
                          SizedBox(height: p(4)),
                          // At most three lines; Up/Down scroll the rest.
                          ConstrainedBox(
                            constraints:
                                BoxConstraints(maxHeight: p(20 * 1.5 * 3)),
                            child: _notice(look, font: 20, endPad: 12),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: p(32)),
                    for (final (i, a) in _actions.indexed) ...[
                      if (i > 0) SizedBox(width: p(14)),
                      _button(look, a, height: 50, font: 21),
                    ],
                    if (widget.onShowVendors != null) ...[
                      SizedBox(width: p(14)),
                      _vendorLink(look, height: 50)!,
                    ],
                  ],
                ),
              ),
              if (widget.config.showPoweredBy)
                PositionedDirectional(
                  start: p(40),
                  bottom: p(8),
                  child: _poweredBy(look, 13),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The whole screen in the banner background, no dim.
  Widget _full(_TvLook look, Size size) {
    return ColoredBox(
      color: look.bg,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(p(140), p(60), p(110), p(60)),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: p(1400)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _title(look, 46),
                SizedBox(height: p(22)),
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: p(620)),
                    child: _notice(look, font: 25, boxItem: 22, boxGap: 24),
                  ),
                ),
                SizedBox(height: p(40)),
                _actionRow(look, height: 58, font: 24, linkFont: 24),
                if (widget.config.showPoweredBy) ...[
                  SizedBox(height: p(30)),
                  _poweredBy(look, 16),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
