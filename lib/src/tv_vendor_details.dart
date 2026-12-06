/// TV vendor details page: [_TvVendorDetails]. A part of `templates.dart` so
/// it shares the TV Customize look, focus and switch widgets.
part of 'templates.dart';

/// The TV vendor details page — full screen, in place of the Customize
/// screen. Sizes are TV px on a 1920-wide screen, scaled by [u].
///
/// A fixed header (breadcrumb, initials badge, name and subline on the left;
/// the consent / legitimate-interest switches and "‹ Back to all vendors" on
/// the right) over a scrolling body: two columns of cards (what the vendor
/// asks consent for, its legitimate interests, special purposes, features,
/// special features | storage on this TV, data it collects, privacy policy
/// and legitimate-interest claim as QR cards), then the full-width "What it
/// stores on your device" table, loaded lazily.
///
/// D-pad: Up / Down move between the header rows; Down on the last row
/// scrolls the body by 40% of its height, Up there scrolls it back before
/// focus moves up again. OK switches a row or goes back. Back (handled by the
/// Customize screen) returns to the list.
class _TvVendorDetails extends StatefulWidget {
  final _TvLook look;
  final double u;
  final VendorFacts facts;
  final bool consentOn;

  /// consent-li mode and the vendor relies on legitimate interest.
  final bool showLi;
  final bool liOn;
  final VoidCallback onToggleConsent;
  final VoidCallback onToggleLi;
  final VoidCallback onClose;

  /// The storage disclosure load (`null` = nothing to load).
  final Future<VendorStorageDisclosure>? storage;

  /// The QR image URL for `privacy` / `legint` / `storage`, or `null` (then
  /// the cards show the URL as text only).
  final String? Function(String kind)? qrUrl;

  const _TvVendorDetails({
    super.key,
    required this.look,
    required this.u,
    required this.facts,
    required this.consentOn,
    required this.showLi,
    required this.liOn,
    required this.onToggleConsent,
    required this.onToggleLi,
    required this.onClose,
    this.storage,
    this.qrUrl,
  });

  @override
  State<_TvVendorDetails> createState() => _TvVendorDetailsState();
}

class _TvVendorDetailsState extends State<_TvVendorDetails> {
  final ScrollController _body = ScrollController();
  final Map<String, FocusNode> _nodes = {};

  FocusNode _node(String key) =>
      _nodes.putIfAbsent(key, () => FocusNode(debugLabel: 'cp-tv-$key'));

  List<String> get _rows =>
      ['d-consent', if (widget.showLi) 'd-li', 'd-back'];

  double p(double px) => px * widget.u;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _node('d-consent').requestFocus();
    });
  }

  @override
  void dispose() {
    for (final n in _nodes.values) {
      n.dispose();
    }
    _body.dispose();
    super.dispose();
  }

  int? _index() {
    final primary = FocusManager.instance.primaryFocus;
    final rows = _rows;
    for (var i = 0; i < rows.length; i++) {
      if (identical(_nodes[rows[i]], primary)) return i;
    }
    return null;
  }

  void _scrollBody(int dir) {
    if (!_body.hasClients) return;
    final s = _body.position;
    final to = (s.pixels + dir * s.viewportDimension * 0.4)
        .clamp(s.minScrollExtent, s.maxScrollExtent);
    _body.animateTo(
      to,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    final rows = _rows;
    final i = _index();
    if (k == LogicalKeyboardKey.arrowDown) {
      if (i == null) {
        _node(rows.first).requestFocus();
      } else if (i >= rows.length - 1) {
        _scrollBody(1);
      } else {
        _node(rows[i + 1]).requestFocus();
      }
    } else if (k == LogicalKeyboardKey.arrowUp) {
      final scrolled = _body.hasClients && _body.position.pixels > 0.5;
      if (i == null) {
        _node(rows.first).requestFocus();
      } else if (i == rows.length - 1 && scrolled) {
        _scrollBody(-1);
      } else if (i > 0) {
        _node(rows[i - 1]).requestFocus();
      }
    } else if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.arrowRight) {
      // Nothing sideways here; never leave the page.
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final f = widget.facts;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Privacy preferences › '),
              TextSpan(
                text: 'Vendors',
                style: TextStyle(color: look.fg, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          style: TextStyle(fontSize: p(18), color: look.muted),
        ),
        SizedBox(height: p(8)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Row(
                children: [
                  _VendorBadge(
                    name: f.name,
                    size: p(76),
                    fontSize: p(27),
                    radius: p(look.logoRadius(76)),
                    fill: look.line,
                    color: look.fg,
                  ),
                  SizedBox(width: p(28)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          f.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: p(38),
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                            color: look.fg,
                          ),
                        ),
                        SizedBox(height: p(6)),
                        Text(
                          vendorSubline(f.vendor),
                          style: TextStyle(fontSize: p(19), color: look.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: p(32)),
            SizedBox(width: p(560), child: _controls(look, f)),
          ],
        ),
        SizedBox(height: p(22)),
        Container(height: p(2), color: look.line),
      ],
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 13,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _leftCards(look, f),
              ),
            ),
            SizedBox(width: p(32)),
            Expanded(
              flex: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _rightCards(look, f),
              ),
            ),
          ],
        ),
        _storageCard(look, f),
      ],
    );

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: Padding(
        // The body runs 40 px past the content edge so its scrollbar sits at
        // x = 1920 - 120.
        padding: EdgeInsetsDirectional.fromSTEB(p(160), p(56), p(120), 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(end: p(40)),
              child: header,
            ),
            Expanded(
              child: RawScrollbar(
                controller: _body,
                thumbVisibility: true,
                trackVisibility: true,
                thickness: p(4),
                radius: Radius.circular(p(2)),
                trackRadius: Radius.circular(p(2)),
                thumbColor: look.muted,
                trackColor: look.line,
                trackBorderColor: Colors.transparent,
                mainAxisMargin: p(26),
                child: SingleChildScrollView(
                  controller: _body,
                  child: Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      0,
                      p(26),
                      p(40),
                      p(56),
                    ),
                    child: body,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- header controls -------------------------------------------------------

  Widget _controls(_TvLook look, VendorFacts f) {
    final rows = <Widget>[
      _controlRow(
        look,
        key: 'd-consent',
        title: 'Allow ${f.name}',
        sub: f.consentLine,
        on: widget.consentOn,
        onActivate: widget.onToggleConsent,
      ),
      if (widget.showLi)
        _controlRow(
          look,
          key: 'd-li',
          title: 'Legitimate interest',
          sub: 'On unless you object',
          on: widget.liOn,
          onActivate: widget.onToggleLi,
        ),
      _controlRow(
        look,
        key: 'd-back',
        title: '‹ Back to all vendors',
        onActivate: widget.onClose,
      ),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.symmetric(vertical: p(6)),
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

  Widget _controlRow(
    _TvLook look, {
    required String key,
    required String title,
    String? sub,
    bool? on,
    required VoidCallback onActivate,
  }) {
    final isSwitch = on != null;
    return _TvFocusable(
      node: _node(key),
      onActivate: onActivate,
      builder: (focused) {
        final radius = BorderRadius.circular(p(look.rowR));
        return Semantics(
          container: true,
          button: !isSwitch,
          toggled: on,
          value: on == null ? null : (on ? 'On' : 'Off'),
          child: Container(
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
            padding: EdgeInsets.symmetric(
              horizontal: p(22),
              vertical: p(isSwitch ? 14 : 12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: p(isSwitch ? 21 : 19),
                          fontWeight: FontWeight.w600,
                          color: look.fg,
                        ),
                      ),
                      if (sub != null)
                        Text(
                          sub,
                          style: TextStyle(fontSize: p(16), color: look.muted),
                        ),
                    ],
                  ),
                ),
                if (isSwitch) ...[
                  SizedBox(width: p(16)),
                  _TvSwitch(look: look, u: widget.u, on: on),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ---- cards -----------------------------------------------------------------

  Widget _card(
    _TvLook look, {
    required String title,
    int? count,
    String? note,
    required List<Widget> children,
    EdgeInsetsGeometry? margin,
  }) {
    return Container(
      margin: margin ?? EdgeInsets.only(bottom: p(20)),
      padding: EdgeInsets.symmetric(horizontal: p(26), vertical: p(22)),
      decoration: BoxDecoration(
        color: look.tint,
        borderRadius: BorderRadius.circular(p(look.boxR)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardTitle(look, title, count: count, note: note),
          SizedBox(height: p(12)),
          ...children,
        ],
      ),
    );
  }

  Widget _cardTitle(_TvLook look, String title, {int? count, String? note}) {
    return Row(
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: p(16),
            fontWeight: FontWeight.w700,
            letterSpacing: p(16) * 0.08,
            color: look.muted,
          ),
        ),
        if (count != null) ...[
          SizedBox(width: p(10)),
          Container(
            height: p(24),
            constraints: BoxConstraints(minWidth: p(30)),
            padding: EdgeInsets.symmetric(horizontal: p(9)),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: look.line,
              borderRadius: BorderRadius.circular(
                p(look.shape == ButtonShape.square ? 2 : 12),
              ),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: p(14),
                fontWeight: FontWeight.w700,
                color: look.fg,
              ),
            ),
          ),
        ],
        if (note != null) ...[
          SizedBox(width: p(16)),
          Expanded(
            child: Text(
              note,
              textAlign: TextAlign.end,
              maxLines: 2,
              style: TextStyle(
                fontSize: p(15),
                fontWeight: FontWeight.w500,
                color: look.muted,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// A bullet list: [badge] decides the 24 px marker (`c` filled purpose id,
  /// `l` outlined purpose id, `a` check mark).
  List<Widget> _items(_TvLook look, List<VendorPurpose> items, String badge) {
    return [
      for (final it in items)
        Padding(
          padding: EdgeInsets.symmetric(vertical: p(7)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: p(24),
                height: p(24),
                margin: EdgeInsetsDirectional.only(top: p(2), end: p(14)),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: switch (badge) {
                    'c' => look.primary,
                    'l' => null,
                    _ => look.line,
                  },
                  border: badge == 'l'
                      ? Border.all(color: look.primary, width: p(2))
                      : null,
                  borderRadius: BorderRadius.circular(p(look.dotR)),
                ),
                child: badge == 'a'
                    ? Icon(Icons.check_rounded, size: p(16), color: look.fg)
                    : Text(
                        '${it.id}',
                        style: TextStyle(
                          fontSize: p(13),
                          fontWeight: FontWeight.w700,
                          height: 1,
                          color: badge == 'c' ? look.primaryText : look.fg,
                        ),
                      ),
              ),
              Expanded(
                child: Text(
                  it.name,
                  style: TextStyle(
                    fontSize: p(19),
                    height: 1.4,
                    color: look.fg,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _leftCards(_TvLook look, VendorFacts f) => [
        if (f.consent.isNotEmpty)
          _card(
            look,
            title: 'Asks your consent for',
            count: f.consent.length,
            children: _items(look, f.consent, 'c'),
          ),
        if (f.legitimateInterest.isNotEmpty)
          _card(
            look,
            title: 'Legitimate interest',
            count: f.legitimateInterest.length,
            note: 'You can object',
            children: _items(look, f.legitimateInterest, 'l'),
          ),
        if (f.specialPurposes.isNotEmpty)
          _card(
            look,
            title: 'Always on',
            count: f.specialPurposes.length,
            note: "Special purposes · you can't switch these off",
            children: _items(look, f.specialPurposes, 'a'),
          ),
        if (f.features.isNotEmpty)
          _card(
            look,
            title: 'Features it uses',
            count: f.features.length,
            children: _items(look, f.features, 'a'),
          ),
        if (f.specialFeatures.isNotEmpty)
          _card(
            look,
            title: 'Special features',
            count: f.specialFeatures.length,
            note: 'Only with your opt-in above',
            children: _items(look, f.specialFeatures, 'a'),
          ),
      ];

  List<Widget> _rightCards(_TvLook look, VendorFacts f) {
    final days = f.cookieDays;
    final (String cookieBig, String? cookieUnit, String cookieLabel) =
        !f.usesCookies
            ? ('No cookies', null, 'It does not set cookies')
            : days == null
                ? ('Session', null, 'Cookies last for the session')
                : _split(
                    durationText(days),
                    'Cookies last up to ${countLabel(days, 'day')}',
                  );
    final std = f.stdRetention;
    final (String keepBig, String? keepUnit) = std == null
        ? ('Not stated', null)
        : ('$std', std == 1 ? 'day' : 'days');
    final v = f.vendor;
    String yes(bool b) => b ? 'Yes' : 'No';
    return [
      _card(
        look,
        title: 'Storage on this TV',
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _stat(look, cookieBig, cookieUnit, cookieLabel),
                ),
                Container(width: p(2), color: look.line),
                SizedBox(width: p(24)),
                Expanded(
                  child: _stat(look, keepBig, keepUnit, 'Keeps your data'),
                ),
              ],
            ),
          ),
          Container(
            margin: EdgeInsets.only(top: p(16)),
            padding: EdgeInsets.only(top: p(12)),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: look.line, width: p(2)),
              ),
            ),
            child: Column(
              children: [
                _fact(look, 'Uses cookies', yes(v.usesCookies)),
                _fact(look, 'Refreshes cookies', yes(v.cookieRefresh)),
                _fact(
                  look,
                  'Other storage (not cookies)',
                  yes(v.usesNonCookieAccess),
                ),
                for (final r in f.retention)
                  _fact(look, 'Kept for ${r.name}', countLabel(r.days, 'day')),
              ],
            ),
          ),
        ],
      ),
      if (f.dataCategories.isNotEmpty)
        _card(
          look,
          title: 'Data it collects',
          count: f.dataCategories.length,
          children: [
            Wrap(
              spacing: p(8),
              runSpacing: p(8),
              children: [
                for (final c in f.dataCategories)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: p(14),
                      vertical: p(7),
                    ),
                    decoration: BoxDecoration(
                      color: look.bg,
                      border: Border.all(color: look.line, width: p(1.5)),
                      borderRadius: BorderRadius.circular(p(look.tagR)),
                    ),
                    child: Text(
                      c,
                      style: TextStyle(fontSize: p(16), color: look.fg),
                    ),
                  ),
              ],
            ),
          ],
        ),
      if (f.privacyUrl != null)
        _TvQrCard(
          look: look,
          u: widget.u,
          title: 'Privacy policy',
          url: f.privacyUrl!,
          qrUrl: widget.qrUrl?.call('privacy'),
        ),
      if (f.legIntUrl != null)
        _TvQrCard(
          look: look,
          u: widget.u,
          title: 'Legitimate interest claim',
          url: f.legIntUrl!,
          qrUrl: widget.qrUrl?.call('legint'),
        ),
    ];
  }

  /// "13 months" → ("13", "months", label).
  (String, String?, String) _split(String text, String label) {
    final i = text.indexOf(' ');
    return i < 0
        ? (text, null, label)
        : (text.substring(0, i), text.substring(i + 1), label);
  }

  Widget _stat(_TvLook look, String big, String? unit, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: big),
              if (unit != null)
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    fontSize: p(20),
                    fontWeight: FontWeight.w600,
                    color: look.muted,
                  ),
                ),
            ],
          ),
          style: TextStyle(
            fontSize: p(40),
            fontWeight: FontWeight.w700,
            height: 1.1,
            color: look.fg,
          ),
        ),
        SizedBox(height: p(4)),
        Text(label, style: TextStyle(fontSize: p(16), color: look.muted)),
      ],
    );
  }

  Widget _fact(_TvLook look, String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: p(5)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: p(18), color: look.muted),
            ),
          ),
          SizedBox(width: p(16)),
          Text(value, style: TextStyle(fontSize: p(18), color: look.fg)),
        ],
      ),
    );
  }

  // ---- storage table ---------------------------------------------------------

  Widget _storageCard(_TvLook look, VendorFacts f) {
    const title = 'What it stores on your device';
    final muted = TextStyle(fontSize: p(17), color: look.muted);
    final url = f.storageUrl;
    final future = widget.storage;
    if (url == null) {
      return _card(
        look,
        title: title,
        margin: EdgeInsets.zero,
        children: [Text('No storage items declared.', style: muted)],
      );
    }
    Widget failed() => _card(
          look,
          title: title,
          margin: EdgeInsets.zero,
          children: [
            Text("Couldn't load the storage list.", style: muted),
            SizedBox(height: p(14)),
            _TvQrCard(
              look: look,
              u: widget.u,
              framed: false,
              title: 'Full storage list',
              url: url,
              qrUrl: widget.qrUrl?.call('storage'),
            ),
          ],
        );
    if (future == null) return failed();
    return FutureBuilder<VendorStorageDisclosure>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return _card(
            look,
            title: title,
            margin: EdgeInsets.zero,
            children: [Text('Loading what it stores…', style: muted)],
          );
        }
        final d = snap.data;
        if (snap.hasError || d == null) return failed();
        if (d.items.isEmpty) {
          return _card(
            look,
            title: title,
            margin: EdgeInsets.zero,
            children: [Text('No storage items declared.', style: muted)],
          );
        }
        final shown = d.items.take(maxStorageRows).toList();
        final more = d.items.length - shown.length;
        return _card(
          look,
          title: title,
          count: d.items.length,
          note: "From ${f.name}'s device storage disclosure",
          margin: EdgeInsets.zero,
          children: [
            _tableRow(
              look,
              header: true,
              cells: const ['Name', 'Type', 'Expires', 'Domain', 'Used for'],
            ),
            for (final it in shown)
              _tableRow(
                look,
                cells: [
                  it.identifier,
                  storageTypeLabel(it.type),
                  storageExpires(it),
                  storageDomain(it),
                  storageUsedFor(it),
                ],
              ),
            if (more > 0) ...[
              SizedBox(height: p(14)),
              _TvQrCard(
                look: look,
                u: widget.u,
                framed: false,
                title: '+ $more more — scan the QR code for the full list',
                titleNoQr: '+ $more more — see the full list',
                lead: 'Or go to',
                leadNoQr: 'Read it on your phone or computer at',
                url: url,
                qrUrl: widget.qrUrl?.call('storage'),
              ),
            ],
          ],
        );
      },
    );
  }

  static const List<int> _flex = [20, 17, 14, 15, 34];

  Widget _tableRow(
    _TvLook look, {
    required List<String> cells,
    bool header = false,
  }) {
    final th = TextStyle(
      fontSize: p(14),
      fontWeight: FontWeight.w700,
      letterSpacing: p(14) * 0.06,
      color: look.muted,
    );
    Widget cell(int i) {
      final text = cells[i];
      if (header) return Text(text.toUpperCase(), style: th);
      if (i == 0) {
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: p(8), vertical: p(2)),
            decoration: BoxDecoration(
              color: look.bg,
              border: Border.all(color: look.line, width: p(1.5)),
              borderRadius: BorderRadius.circular(
                p(look.shape == ButtonShape.square ? 0 : 6),
              ),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: p(16),
                fontFamily: 'monospace',
                fontFamilyFallback: const [
                  'Menlo',
                  'Courier New',
                  'Roboto Mono',
                ],
                color: look.fg,
              ),
            ),
          ),
        );
      }
      return Text(
        text,
        style: TextStyle(
          fontSize: p(17),
          height: 1.35,
          color: i >= 3 ? look.muted : look.fg,
        ),
      );
    }

    return Container(
      padding: header
          ? EdgeInsets.only(bottom: p(10), top: p(4))
          : EdgeInsets.symmetric(vertical: p(11)),
      decoration: header
          ? null
          : BoxDecoration(
              border: Border(
                top: BorderSide(color: look.line, width: p(2)),
              ),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: _flex[i],
              child: Padding(
                padding: EdgeInsetsDirectional.only(end: p(12)),
                child: cell(i),
              ),
            ),
        ],
      ),
    );
  }
}

/// A link for the TV: a QR code (white 132 px tile) the viewer scans with a
/// phone, plus the address as text. The QR image comes from [qrUrl] (the edge
/// `/v1/vendor-qr/...` PNG); until it loads, or if it can't, only the text
/// shows — never a broken image.
class _TvQrCard extends StatefulWidget {
  final _TvLook look;
  final double u;
  final String title;
  final String? titleNoQr;
  final String lead;
  final String leadNoQr;
  final String url;
  final String? qrUrl;

  /// Drawn as its own tinted card (`true`) or inside another card.
  final bool framed;

  const _TvQrCard({
    required this.look,
    required this.u,
    required this.title,
    required this.url,
    this.qrUrl,
    this.titleNoQr,
    this.lead = 'Scan with your phone to read it, or go to',
    this.leadNoQr = 'Read it on your phone or computer at',
    this.framed = true,
  });

  @override
  State<_TvQrCard> createState() => _TvQrCardState();
}

class _TvQrCardState extends State<_TvQrCard> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _TvQrCard old) {
    super.didUpdateWidget(old);
    if (old.qrUrl != widget.qrUrl) _resolve();
  }

  void _resolve() {
    final url = widget.qrUrl;
    _stop();
    if (url == null || url.isEmpty) return;
    final stream = NetworkImage(url).resolve(
      createLocalImageConfiguration(context),
    );
    final listener = ImageStreamListener(
      (info, _) {
        if (mounted) setState(() => _image = info);
      },
      // 404 until the endpoint is live, offline, not an image: text only.
      onError: (_, __) {
        if (mounted && _image != null) setState(() => _image = null);
      },
    );
    stream.addListener(listener);
    _stream = stream;
    _listener = listener;
  }

  void _stop() {
    final s = _stream, l = _listener;
    if (s != null && l != null) s.removeListener(l);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    double p(double v) => v * widget.u;
    final image = _image;
    final qr = image != null;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          qr ? widget.title : (widget.titleNoQr ?? widget.title),
          style: TextStyle(
            fontSize: p(20),
            fontWeight: FontWeight.w700,
            color: look.fg,
          ),
        ),
        SizedBox(height: p(6)),
        Text(
          qr ? widget.lead : widget.leadNoQr,
          style: TextStyle(fontSize: p(16), height: 1.45, color: look.muted),
        ),
        Text(
          displayUrl(widget.url),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: p(16), height: 1.45, color: look.muted),
        ),
      ],
    );
    final row = Row(
      children: [
        if (qr) ...[
          Container(
            width: p(132),
            height: p(132),
            padding: EdgeInsets.all(p(10)),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(p(look.qrR)),
            ),
            child: RawImage(
              image: image.image,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
            ),
          ),
          SizedBox(width: p(22)),
        ],
        Expanded(child: text),
      ],
    );
    if (!widget.framed) return row;
    return Container(
      margin: EdgeInsets.only(bottom: p(20)),
      padding: EdgeInsets.symmetric(horizontal: p(26), vertical: p(22)),
      decoration: BoxDecoration(
        color: look.tint,
        borderRadius: BorderRadius.circular(p(look.boxR)),
      ),
      child: row,
    );
  }
}
