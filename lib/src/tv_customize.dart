/// TV Customize (layer 2): [TvCustomizeTemplate]. A part of `templates.dart`
/// so it shares the phone screen's helpers and texts.
part of 'templates.dart';

// ---------------------------------------------------------------------------
// TV Customize (layer 2)
// ---------------------------------------------------------------------------

/// The resolved TV colors and corners for layer 2 — the same publisher colors
/// the TV banners use on every Cookie Panda TV SDK: `bg` = banner background,
/// `fg` = banner text, `primary` / `primaryText` for focus and switched-on
/// state. Everything else is derived from `fg`, so nothing is hard-coded
/// white, black or gray.
@immutable
class _TvLook {
  final Color bg, fg, muted, line, tint, primary, primaryText, focusBg;

  /// Corners in TV px (1920 basis): button (h=52), box, focused row, switch,
  /// and the layer-1 card.
  final double btnR, boxR, rowR, trackR, cardR;
  final bool pill;
  final ButtonShape shape;

  const _TvLook._({
    required this.bg,
    required this.fg,
    required this.muted,
    required this.line,
    required this.tint,
    required this.primary,
    required this.primaryText,
    required this.focusBg,
    required this.btnR,
    required this.boxR,
    required this.rowR,
    required this.trackR,
    required this.cardR,
    required this.pill,
    required this.shape,
  });

  /// A button's corner radius at [height] TV px: a pill is fully round.
  double buttonRadius(double height) => pill ? height / 2 : btnR;

  /// Stronger hairline: tag borders.
  Color get line2 => fg.withValues(alpha: 0.2);

  /// Vendor initials badge of [size]: a circle (pill), 12 (rounded), 2
  /// (square).
  double logoRadius(double size) => switch (shape) {
        ButtonShape.pill => size / 2,
        ButtonShape.rounded => 12,
        ButtonShape.square => 2,
      };

  /// Tags and chips: 999 (pill), 8 (rounded), 0 (square).
  double get tagR => switch (shape) {
        ButtonShape.pill => 999,
        ButtonShape.rounded => 8,
        ButtonShape.square => 0,
      };

  /// QR code tile: 12 (pill), 8 (rounded), 0 (square).
  double get qrR => switch (shape) {
        ButtonShape.pill => 12,
        ButtonShape.rounded => 8,
        ButtonShape.square => 0,
      };

  /// Purpose badges (24 px): 7, or 2 when square.
  double get dotR => shape == ButtonShape.square ? 2 : 7;

  factory _TvLook.of(AppBannerConfig config) {
    final t = config.theme;
    final fg = t.text;
    final (btnR, boxR, rowR, trackR, cardR) = switch (config.buttonShape) {
      ButtonShape.pill => (26.0, 16.0, 12.0, 17.0, 28.0),
      ButtonShape.rounded => (10.0, 12.0, 10.0, 10.0, 16.0),
      ButtonShape.square => (0.0, 2.0, 0.0, 0.0, 4.0),
    };
    return _TvLook._(
      bg: t.surface,
      fg: fg,
      muted: fg.withValues(alpha: 0.72),
      line: fg.withValues(alpha: 0.16),
      tint: fg.withValues(alpha: 0.06),
      primary: t.primary,
      primaryText: t.primaryText,
      focusBg: t.primary.withValues(alpha: 0.14),
      btnR: btnR,
      boxR: boxR,
      rowR: rowR,
      trackR: trackR,
      cardR: cardR,
      pill: config.buttonShape == ButtonShape.pill,
      shape: config.buttonShape,
    );
  }
}

/// TV Customize screen (layer 2) — the 10-foot version of
/// [MobileCustomizeTemplate] with the same content, order, defaults and save
/// path, drawn in the publisher's TV colors and `behavior.button_shape`.
///
/// Layout: a fixed header (title, `Accept all` / `Save` buttons, remote hint,
/// hairline) over a scroll list of section captions and tinted boxes of
/// switch rows. Sizes are TV px on a 1920-wide screen, scaled to the actual
/// width (a 1080p Android TV at DPR 2 is 960 logical px wide, so every size is
/// halved).
///
/// D-pad: Up / Down move between the focusable items (header buttons, LI
/// buttons, rows) and scroll so the focused one stays readable; Left / Right
/// move within a button row; OK switches a row or runs a button; Back returns
/// to layer 1 (system Back, as on the phone screen).
class TvCustomizeTemplate extends StatefulWidget {
  final AppBannerConfig config;
  final List<ConsentGroup> groups;
  final List<ConsentGroup> specialFeatures;
  final int vendorCount;
  final int partnerCount;

  /// Disclosed GVL vendors (per-purpose counts, vendor disclosures).
  final List<GvlVendor> vendors;

  /// GVL id→name maps so the vendor disclosure reads as words.
  final GvlNames gvlNames;

  /// Opened from the layer-1 vendor link: land on the vendor list (#6).
  final bool openVendorList;

  /// consent-li mode: render the legitimate-interest OBJECT controls.
  final bool withLI;
  final void Function(
    Map<String, bool> groupState,
    Map<String, bool> sfState,
    Map<String, bool> liGroupState,
  ) onSave;

  /// Save with the per-vendor choices (the vendor switches). When set it is
  /// called instead of [onSave].
  final CustomizeSaveWithVendors? onSaveWithVendors;
  final VoidCallback onAcceptAll;

  /// Back to layer 1 (system Back / the remote's Back key).
  final VoidCallback? onBack;

  /// Loads a vendor's device storage disclosure for its details page. `null`
  /// shows the storage list as unavailable (with its address).
  final VendorStorageLoader? storageLoader;

  /// Edge base URL for the vendor QR codes
  /// (`{apiBaseUrl}/v1/vendor-qr/{id}/{kind}.png`). `null` = addresses as
  /// text only.
  final String? apiBaseUrl;

  /// UI language (picks the vendor's URLs and the QR code's language).
  final String locale;

  const TvCustomizeTemplate({
    super.key,
    required this.config,
    required this.groups,
    required this.specialFeatures,
    required this.onSave,
    required this.onAcceptAll,
    this.onBack,
    this.vendors = const [],
    this.gvlNames = const GvlNames(),
    this.vendorCount = 0,
    this.partnerCount = 0,
    this.openVendorList = false,
    this.withLI = false,
    this.onSaveWithVendors,
    this.storageLoader,
    this.apiBaseUrl,
    this.locale = 'en',
  });

  /// The remote key hint at the end of the header's button row.
  static const String keyHint = '↑ ↓ Move · OK Switch · Back Return';

  /// The hint while a vendor row (or its Details button) is focused.
  static const String vendorKeyHint =
      '↑ ↓ Move · OK Switch · → Details · Back Return';

  @override
  State<TvCustomizeTemplate> createState() => _TvCustomizeTemplateState();
}

class _TvCustomizeTemplateState extends State<TvCustomizeTemplate>
    with _VendorChoicesState<TvCustomizeTemplate> {
  @override
  List<GvlVendor> get vendorList => widget.vendors;
  @override
  bool get vendorLiMode => widget.withLI;
  @override
  VendorStorageLoader? get vendorStorageLoader => widget.storageLoader;

  /// The vendor whose details page is open (index into the vendors).
  int? _detail;

  void _openDetail(int i) {
    setState(() => _detail = i);
  }

  /// Back to the list, on that vendor's row.
  void _closeDetail() {
    final i = _detail;
    setState(() => _detail = null);
    if (i == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final n = _node('v:$i');
      n.requestFocus();
      _reveal(n, animate: false);
    });
  }

  void _save() {
    final withVendors = widget.onSaveWithVendors;
    if (withVendors != null) {
      withVendors(_groups, _sf, _liState, vendorChoices);
    } else {
      widget.onSave(_groups, _sf, _liState);
    }
  }

  String? _qrUrl(GvlVendor v, String kind) {
    final base = widget.apiBaseUrl;
    if (base == null || base.isEmpty) return null;
    final lang = widget.locale.toLowerCase().split(RegExp('[-_]')).first;
    return '$base/v1/vendor-qr/${v.id}/$kind.png'
        '?lang=${Uri.encodeQueryComponent(lang)}';
  }
  // Same state and defaults as the phone screen: nothing pre-ticked for
  // consent (#21); legitimate interest on until objected to.
  late final Map<String, bool> _groups = {
    for (final g in widget.groups) g.name: g.defaultOn,
  };
  late final Map<String, bool> _sf = {
    for (final g in widget.specialFeatures) g.name: g.defaultOn,
  };
  List<ConsentGroup> get _liGroups =>
      _liGroupsFor(widget.withLI, widget.groups, widget.vendors);
  late final Map<String, bool> _liState = {
    for (final g in _liGroups) g.name: true,
  };

  final ScrollController _scroll = ScrollController();
  final Map<String, FocusNode> _nodes = {};

  /// Focusable items, top to bottom; each inner list is one line (a button
  /// row or a single row). Rebuilt on every build.
  List<List<String>> _lines = const [];

  /// TV px → logical px for the current screen width.
  double _u = 0.5;

  FocusNode _node(String key) =>
      _nodes.putIfAbsent(key, () => FocusNode(debugLabel: 'cp-tv-$key'));

  @override
  void initState() {
    super.initState();
    // First focus: Accept all, or the first vendor when opened from the
    // layer-1 vendor link. Runs after the scope's own focus pass.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final toVendors = widget.openVendorList && widget.vendors.isNotEmpty;
      final n = _node(toVendors ? 'v:0' : 'accept');
      n.requestFocus();
      if (toVendors) _reveal(n, animate: false);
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

  double p(double px) => px * _u;

  // ---- D-pad ---------------------------------------------------------------

  (int, int)? _position() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return null;
    for (var i = 0; i < _lines.length; i++) {
      for (var j = 0; j < _lines[i].length; j++) {
        if (identical(_nodes[_lines[i][j]], primary)) return (i, j);
      }
    }
    return null;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    if (k == LogicalKeyboardKey.arrowDown) {
      _moveLine(1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      _moveLine(-1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _moveInLine(rtl ? -1 : 1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _moveInLine(rtl ? 1 : -1);
    } else {
      return KeyEventResult.ignored;
    }
    // Arrows never leave the screen (no geometric jump into the host app).
    return KeyEventResult.handled;
  }

  void _moveLine(int dir) {
    if (_lines.isEmpty) return;
    final pos = _position();
    if (pos == null) {
      _focus(_lines.first.first);
      return;
    }
    final next = pos.$1 + dir;
    if (next >= _lines.length) {
      // Past the last row: scroll on, so the notes under it can be read.
      if (_scroll.hasClients) {
        final s = _scroll.position;
        final to = (s.pixels + s.viewportDimension * 0.6)
            .clamp(s.minScrollExtent, s.maxScrollExtent);
        _scroll.animateTo(
          to,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    if (next < 0) return;
    _focus(_lines[next].first);
  }

  void _moveInLine(int dir) {
    final pos = _position();
    if (pos == null) return;
    final line = _lines[pos.$1];
    final j = pos.$2 + dir;
    if (j < 0 || j >= line.length) return;
    _focus(line[j]);
  }

  void _focus(String key) {
    final n = _node(key);
    n.requestFocus();
    _reveal(n);
  }

  /// Scroll so [n] is on screen with room for the caption above it. Header
  /// items (outside the list) scroll the list back to the top.
  void _reveal(FocusNode n, {bool animate = true}) {
    if (!_scroll.hasClients) return;
    final s = _scroll.position;
    void go(double to) {
      to = to.clamp(s.minScrollExtent, s.maxScrollExtent);
      if ((to - s.pixels).abs() < 0.5) return;
      if (animate) {
        _scroll.animateTo(
          to,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(to);
      }
    }

    final ro = n.context?.findRenderObject();
    final vp = ro == null ? null : RenderAbstractViewport.maybeOf(ro);
    if (ro == null || vp == null) {
      if (_lines.isNotEmpty && _lines.first.contains(_keyOf(n))) go(0);
      return;
    }
    final top = vp.getOffsetToReveal(ro, 0).offset - p(72);
    final bottom = vp.getOffsetToReveal(ro, 1).offset + p(40);
    if (top < s.pixels) {
      go(top);
    } else if (bottom > s.pixels) {
      go(bottom < top ? bottom : top);
    }
  }

  String? _keyOf(FocusNode n) {
    for (final e in _nodes.entries) {
      if (identical(e.value, n)) return e.key;
    }
    return null;
  }

  // ---- build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final look = _TvLook.of(widget.config);
    final c = widget.config.copy;
    final lines = <List<String>>[];

    // The screen is full-bleed, so the window size is the layout size.
    final size = MediaQuery.sizeOf(context);
    _u = (size.width > 0 ? size.width : 960) / 1920;

    final detail = _detail;
    if (detail != null && detail < widget.vendors.length) {
      final v = widget.vendors[detail];
      return _wrapBack(
        Material(
          color: look.bg,
          child: _TvVendorDetails(
            key: ValueKey('cp-tv-vendor-${v.id}'),
            look: look,
            u: _u,
            facts: VendorFacts.of(
              v,
              names: widget.gvlNames,
              locale: widget.locale,
            ),
            consentOn: vendorOn[v.id] ?? false,
            showLi: liVendorIds.contains(v.id),
            liOn: vendorLiOn[v.id] ?? true,
            onToggleConsent: () =>
                setState(() => vendorOn[v.id] = !(vendorOn[v.id] ?? false)),
            onToggleLi: () =>
                setState(() => vendorLiOn[v.id] = !(vendorLiOn[v.id] ?? true)),
            onClose: _closeDetail,
            storage: storageFor(v),
            qrUrl: (kind) => _qrUrl(v, kind),
          ),
        ),
      );
    }
    lines.add(['accept', 'save']);
    final listChildren = _listChildren(look, lines);
    _lines = lines;
    final screen = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(p(160), p(56), p(160), 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Privacy preferences',
            style: TextStyle(
              fontSize: p(32),
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: look.fg,
            ),
          ),
          SizedBox(height: p(24)),
          Row(
            children: [
              _TvActionButton(
                look: look,
                u: _u,
                node: _node('accept'),
                label: c.acceptAll,
                onPressed: widget.onAcceptAll,
              ),
              SizedBox(width: p(16)),
              _TvActionButton(
                look: look,
                u: _u,
                node: _node('save'),
                label: c.save,
                onPressed: _save,
              ),
              SizedBox(width: p(24)),
              Expanded(child: _keyHint(look)),
            ],
          ),
          SizedBox(height: p(24)),
          Container(height: p(2), color: look.line),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              child: Padding(
                // Room after the last item so it can scroll up to a
                // readable spot.
                padding: EdgeInsets.only(bottom: size.height * 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: listChildren,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final page = Material(
      color: look.bg,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: screen,
      ),
    );
    return _wrapBack(page);
  }

  /// System Back / the remote's Back: closes the vendor details page, else
  /// returns to layer 1.
  Widget _wrapBack(Widget page) {
    final back = widget.onBack;
    if (back == null && _detail == null) return page;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_detail != null) {
          _closeDetail();
        } else {
          back?.call();
        }
      },
      child: page,
    );
  }

  /// `↑ ↓ Move · OK Switch · Back Return`, with `→ Details` while a vendor
  /// row or its Details button is focused.
  Widget _keyHint(_TvLook look) {
    final style = TextStyle(fontSize: p(18), color: look.muted);
    return ListenableBuilder(
      listenable: FocusManager.instance,
      builder: (context, _) {
        final label = FocusManager.instance.primaryFocus?.debugLabel ?? '';
        final onVendor =
            label.startsWith('cp-tv-v:') || label.startsWith('cp-tv-vd:');
        if (!onVendor) {
          return Text(
            TvCustomizeTemplate.keyHint,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
        }
        return Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: '↑ ↓ Move · OK Switch · '),
              TextSpan(
                text: '→ Details',
                style: TextStyle(color: look.fg, fontWeight: FontWeight.w600),
              ),
              const TextSpan(text: ' · Back Return'),
            ],
          ),
          textAlign: TextAlign.end,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }

  /// The scroll list. Registers each focusable line in [lines] in order.
  List<Widget> _listChildren(_TvLook look, List<List<String>> lines) {
    final c = widget.config.copy;
    final mutedText =
        TextStyle(fontSize: p(18), height: 1.5, color: look.muted);
    final liGroups = _liGroups;
    final out = <Widget>[];

    if (widget.withLI) {
      // consent-li: bulk object / allow, then the transparency note.
      lines.add(['li-object', 'li-allow']);
      out.add(
        Padding(
          padding: EdgeInsets.only(top: p(24)),
          child: Row(
            children: [
              _TvActionButton(
                look: look,
                u: _u,
                node: _node('li-object'),
                label: 'Object to all legitimate interest',
                onPressed: () => setState(() {
                  for (final g in liGroups) {
                    _liState[g.name] = false;
                  }
                  setAllVendorLi(false);
                }),
              ),
              SizedBox(width: p(16)),
              _TvActionButton(
                look: look,
                u: _u,
                node: _node('li-allow'),
                label: 'Allow all legitimate interest',
                onPressed: () => setState(() {
                  for (final g in liGroups) {
                    _liState[g.name] = true;
                  }
                  setAllVendorLi(true);
                }),
              ),
            ],
          ),
        ),
      );
      out.add(
        Padding(
          padding: EdgeInsets.only(top: p(16)),
          child: Text(legitimateInterestNote, style: mutedText),
        ),
      );
    }

    // Purposes — one row each, with counts (#25) and illustrations (#15).
    out.add(_caption(look, c.purposesLabel));
    final purposeRows = <Widget>[];
    for (var i = 0; i < widget.groups.length; i++) {
      final g = widget.groups[i];
      lines.add(['p:$i']);
      purposeRows.add(
        _toggleRow(
          look,
          key: 'p:$i',
          name: g.name,
          meta: _vendorCountsLine(widget.vendors, g),
          description: g.detail,
          illustrations: g.illustrations,
          on: _groups[g.name] ?? false,
          onToggle: () =>
              setState(() => _groups[g.name] = !(_groups[g.name] ?? false)),
        ),
      );
      // The legitimate-interest OBJECT control (opt-out, on until objected).
      if (widget.withLI && liGroups.contains(g)) {
        lines.add(['pli:$i']);
        purposeRows.add(
          _toggleRow(
            look,
            key: 'pli:$i',
            name: 'Legitimate interest — on unless you object',
            sub: true,
            on: _liState[g.name] ?? true,
            onToggle: () =>
                setState(() => _liState[g.name] = !(_liState[g.name] ?? true)),
          ),
        );
      }
    }
    out.add(_box(look, purposeRows));

    // Special features — opt-in, off by default (#20/#21).
    out.add(_caption(look, 'SPECIAL FEATURES · OFF BY DEFAULT'));
    final sfRows = <Widget>[];
    for (var i = 0; i < widget.specialFeatures.length; i++) {
      final g = widget.specialFeatures[i];
      lines.add(['sf:$i']);
      sfRows.add(
        _toggleRow(
          look,
          key: 'sf:$i',
          name: g.name,
          description: g.detail,
          on: _sf[g.name] ?? false,
          onToggle: () => setState(() => _sf[g.name] = !(_sf[g.name] ?? false)),
        ),
      );
    }
    out.add(_box(look, sfRows));

    // Vendors — a switch per vendor (consent, off until chosen) with a
    // one-line summary; every TCF disclosure (#17/#19/#24/#26/#27/#28) is on
    // the vendor's details page (Right → Details ›, OK).
    out.add(_caption(look, 'Vendors (${widget.vendorCount})'));
    if (widget.vendors.isNotEmpty) {
      lines.add(['v-all', 'v-none']);
      out.add(
        Padding(
          padding: EdgeInsets.only(bottom: p(16)),
          child: Row(
            children: [
              _TvActionButton(
                look: look,
                u: _u,
                node: _node('v-all'),
                label: 'Allow all vendors',
                onPressed: () => setAllVendors(true),
              ),
              SizedBox(width: p(16)),
              _TvActionButton(
                look: look,
                u: _u,
                node: _node('v-none'),
                label: 'Allow no vendors',
                onPressed: () => setAllVendors(false),
              ),
            ],
          ),
        ),
      );
      final liIds = liVendorIds;
      final vendorRows = <Widget>[];
      for (var i = 0; i < widget.vendors.length; i++) {
        final v = widget.vendors[i];
        lines.add(['v:$i', 'vd:$i']);
        vendorRows.add(_vendorRow(look, i, v));
        // consent-li: the vendor's legitimate-interest OBJECT control.
        if (liIds.contains(v.id)) {
          lines.add(['vli:$i']);
          vendorRows.add(
            _toggleRow(
              look,
              key: 'vli:$i',
              name: 'Legitimate interest — on unless you object',
              sub: true,
              on: vendorLiOn[v.id] ?? true,
              onToggle: () => setState(
                () => vendorLiOn[v.id] = !(vendorLiOn[v.id] ?? true),
              ),
            ),
          );
        }
      }
      out.add(_box(look, vendorRows));
    }

    out.add(_caption(look, 'Google partners (${widget.partnerCount})'));

    // About your choices: the consent-only LI statement (#18/#22/#23/#26) and
    // the CMP's own storage (#30).
    out.add(_caption(look, 'About your choices'));
    if (!widget.withLI) {
      out.add(Text(legitimateInterestStatement, style: mutedText));
      out.add(SizedBox(height: p(12)));
    }
    out.add(
      Text(
        _MobileCustomizeTemplateState.storageDisclosure,
        style: mutedText,
      ),
    );
    return out;
  }

  /// A vendor row: initials · name + summary · [Legitimate interest tag] ·
  /// `Details ›` · switch. OK on the row switches the vendor; Right focuses
  /// Details (OK opens the details page); Left goes back to the row.
  Widget _vendorRow(_TvLook look, int i, GvlVendor v) {
    final on = vendorOn[v.id] ?? false;
    final name = v.name.trim();
    return _TvFocusable(
      node: _node('v:$i'),
      onActivate: () => setState(() => vendorOn[v.id] = !on),
      // Focused = the row or its Details button.
      builder: (focused) {
        final radius = BorderRadius.circular(p(look.rowR));
        return Container(
          decoration: BoxDecoration(
            color: focused ? look.focusBg : null,
            borderRadius: radius,
          ),
          foregroundDecoration: focused
              ? BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: look.primary, width: p(3)),
                )
              : null,
          padding: EdgeInsets.symmetric(horizontal: p(24), vertical: p(18)),
          child: Row(
            children: [
              _VendorBadge(
                name: name,
                size: p(52),
                fontSize: p(19),
                radius: p(look.logoRadius(52)),
                fill: look.line,
                color: look.fg,
              ),
              SizedBox(width: p(22)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: p(22),
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: look.fg,
                      ),
                    ),
                    SizedBox(height: p(5)),
                    Text(
                      vendorSummaryLine(v),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: p(17), color: look.muted),
                    ),
                  ],
                ),
              ),
              if (v.legIntPurposes.isNotEmpty) ...[
                SizedBox(width: p(20)),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: p(12),
                    vertical: p(5),
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: look.line2, width: p(1.5)),
                    borderRadius: BorderRadius.circular(p(look.tagR)),
                  ),
                  child: Text(
                    'Legitimate interest',
                    style: TextStyle(
                      fontSize: p(15),
                      fontWeight: FontWeight.w600,
                      color: look.muted,
                    ),
                  ),
                ),
              ],
              SizedBox(width: p(20)),
              _TvFocusable(
                node: _node('vd:$i'),
                onActivate: () => _openDetail(i),
                builder: (f) => Semantics(
                  button: true,
                  label: 'Details for $name',
                  excludeSemantics: true,
                  child: Container(
                    height: p(44),
                    padding: EdgeInsets.symmetric(horizontal: p(20)),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: f ? look.primary : null,
                      border: Border.all(
                        color: f ? look.primary : Colors.transparent,
                        width: p(2),
                      ),
                      borderRadius:
                          BorderRadius.circular(p(look.buttonRadius(44))),
                    ),
                    child: Text(
                      'Details ›',
                      style: TextStyle(
                        fontSize: p(19),
                        fontWeight: FontWeight.w600,
                        color: f ? look.primaryText : look.fg,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: p(22)),
              Semantics(
                toggled: on,
                value: on ? 'On' : 'Off',
                label: 'Allow $name',
                child: _TvSwitch(look: look, u: _u, on: on),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _caption(_TvLook look, String text) => Padding(
        padding: EdgeInsets.only(top: p(32), bottom: p(10)),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: p(16),
            fontWeight: FontWeight.w700,
            letterSpacing: p(16) * 0.08,
            color: look.muted,
          ),
        ),
      );

  /// A tinted box of rows, 2 px hairlines between them (none after the last).
  Widget _box(_TvLook look, List<Widget> rows) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: look.tint,
        borderRadius: BorderRadius.circular(p(look.boxR)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Container(height: p(2), color: look.line),
            rows[i],
          ],
        ],
      ),
    );
  }

  /// A focusable row. With [onToggle] it carries a switch and OK flips it;
  /// without, it is a read-only disclosure row (vendors).
  Widget _toggleRow(
    _TvLook look, {
    required String key,
    required String name,
    String meta = '',
    String description = '',
    List<String> illustrations = const [],
    bool sub = false,
    bool on = false,
    VoidCallback? onToggle,
  }) {
    final muted = TextStyle(fontSize: p(18), height: 1.5, color: look.muted);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: TextStyle(
            fontSize: p(sub ? 20 : 22),
            fontWeight: sub ? FontWeight.w500 : FontWeight.w600,
            height: 1.3,
            color: look.fg,
          ),
        ),
        // Per-purpose legal-basis counts (TCF v2.2 check #25).
        if (meta.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: p(4)),
            child: Text(
              meta,
              style: TextStyle(fontSize: p(17), color: look.muted),
            ),
          ),
        if (description.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: p(8)),
            child: Text(description, style: muted),
          ),
        // TCF v2.2 policy check #15 — standard illustrations.
        for (final ex in illustrations)
          Padding(
            padding: EdgeInsets.only(top: p(6)),
            child: Text('• $ex', style: muted),
          ),
      ],
    );
    return _TvFocusable(
      node: _node(key),
      onActivate: onToggle,
      builder: (focused) {
        final radius = BorderRadius.circular(p(look.rowR));
        return Semantics(
          container: true,
          toggled: onToggle == null ? null : on,
          value: onToggle == null ? null : (on ? 'On' : 'Off'),
          child: Container(
            decoration: BoxDecoration(
              color: focused ? look.focusBg : null,
              borderRadius: radius,
            ),
            // The focus ring is drawn inside the row edge, so focus never
            // shifts the layout.
            foregroundDecoration: focused
                ? BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: look.primary, width: p(3)),
                  )
                : null,
            padding: EdgeInsetsDirectional.fromSTEB(
              p(sub ? 24 + 48 : 24),
              p(18),
              p(24),
              p(18),
            ),
            child: Row(
              children: [
                Expanded(child: text),
                if (onToggle != null) ...[
                  SizedBox(width: p(24)),
                  _TvSwitch(look: look, u: _u, on: on),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Focus + OK/Enter/Select activation + tap, with the focus state handed to
/// [builder].
class _TvFocusable extends StatefulWidget {
  final FocusNode node;
  final VoidCallback? onActivate;
  final Widget Function(bool focused) builder;
  const _TvFocusable({
    required this.node,
    required this.onActivate,
    required this.builder,
  });

  @override
  State<_TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<_TvFocusable> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final run = widget.onActivate;
    return FocusableActionDetector(
      focusNode: widget.node,
      onFocusChange: (v) => setState(() => _focused = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            run?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          widget.node.requestFocus();
          run?.call();
        },
        child: widget.builder(_focused),
      ),
    );
  }
}

/// The TV button: 52 high, 2 px `fg` outline; focused = filled `primary`,
/// `primaryText` label, scaled 1.04. Sizes are TV px (scaled by [u]); layer 1
/// passes its own height, font and minimum width per layout.
class _TvActionButton extends StatelessWidget {
  final _TvLook look;
  final double u;
  final FocusNode node;
  final String label;
  final VoidCallback onPressed;
  final double height;
  final double fontSize;
  final double minWidth;
  const _TvActionButton({
    required this.look,
    required this.u,
    required this.node,
    required this.label,
    required this.onPressed,
    this.height = 52,
    this.fontSize = 22,
    this.minWidth = 220,
  });

  @override
  Widget build(BuildContext context) {
    return _TvFocusable(
      node: node,
      onActivate: onPressed,
      builder: (focused) => Semantics(
        button: true,
        child: AnimatedScale(
          scale: focused ? 1.04 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: height * u,
            constraints: BoxConstraints(minWidth: minWidth * u),
            padding: EdgeInsets.symmetric(horizontal: 28 * u),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: focused ? look.primary : Colors.transparent,
              borderRadius:
                  BorderRadius.circular(look.buttonRadius(height) * u),
              border: Border.all(
                color: focused ? look.primary : look.fg,
                width: 2 * u,
              ),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: fontSize * u,
                fontWeight: FontWeight.w500,
                color: focused ? look.primaryText : look.fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Track 64×34, knob 26 with a 4 px inset. Off: `line` track, `fg` knob.
/// On: `primary` track, `primaryText` knob.
class _TvSwitch extends StatelessWidget {
  final _TvLook look;
  final double u;
  final bool on;
  const _TvSwitch({required this.look, required this.u, required this.on});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 64 * u,
      height: 34 * u,
      padding: EdgeInsets.all(4 * u),
      decoration: BoxDecoration(
        color: on ? look.primary : look.line,
        borderRadius: BorderRadius.circular(look.trackR * u),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 140),
        alignment: on
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Container(
          width: 26 * u,
          height: 26 * u,
          decoration: BoxDecoration(
            color: on ? look.primaryText : look.fg,
            borderRadius: BorderRadius.circular(look.trackR * u * 26 / 34),
          ),
        ),
      ),
    );
  }
}
