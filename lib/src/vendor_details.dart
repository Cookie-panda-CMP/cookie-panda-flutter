/// Per-vendor consent types, the vendor initials badge and the phone vendor
/// details page ([_PhoneVendorDetails]). A part of `templates.dart`.
part of 'templates.dart';

/// The viewer's per-vendor choices from the Customize screen.
@immutable
class VendorChoices {
  /// Vendor ids the viewer switched on (consent). Vendors start off.
  final Set<int> consent;

  /// consent-li mode: vendor ids whose legitimate interest the viewer did NOT
  /// object to (legitimate interest starts on).
  final Set<int> legitimateInterest;

  const VendorChoices({
    this.consent = const {},
    this.legitimateInterest = const {},
  });
}

/// Save from the Customize screen, with the per-vendor choices.
typedef CustomizeSaveWithVendors = void Function(
  Map<String, bool> groupState,
  Map<String, bool> sfState,
  Map<String, bool> liGroupState,
  VendorChoices vendors,
);

/// Loads a vendor's device storage disclosure for its details page
/// (`CookiePandaApi.fetchVendorStorage` in the scope).
typedef VendorStorageLoader = Future<VendorStorageDisclosure> Function(
  GvlVendor vendor,
);

/// Opens a link (privacy policy, legitimate-interest claim, storage list)
/// outside the app.
typedef VendorLinkOpener = void Function(String url);

/// Default [VendorLinkOpener]: the system browser.
void openVendorLink(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) {
    // No browser / no plugin (tests): nothing to do, the address is on
    // screen.
    return false;
  });
}

/// Customize-screen state shared by the TV and phone templates: the
/// per-vendor switches, their bulk buttons, and the storage loads.
mixin _VendorChoicesState<T extends StatefulWidget> on State<T> {
  List<GvlVendor> get vendorList;
  bool get vendorLiMode;
  VendorStorageLoader? get vendorStorageLoader;

  /// Consent per vendor: off until the viewer switches it on (#21).
  late final Map<int, bool> vendorOn = {
    for (final v in vendorList) v.id: false,
  };

  /// consent-li: legitimate interest per vendor, on until objected to.
  late final Map<int, bool> vendorLiOn = {
    for (final id in liVendorIds) id: true,
  };

  /// Vendors relying on legitimate interest for an LI-eligible purpose.
  Set<int> get liVendorIds => !vendorLiMode
      ? const {}
      : vendorList
          .where((v) => v.legIntPurposes.any(liEligiblePurposes.contains))
          .map((v) => v.id)
          .toSet();

  VendorChoices get vendorChoices => VendorChoices(
        consent: {
          for (final e in vendorOn.entries)
            if (e.value) e.key,
        },
        legitimateInterest: {
          for (final id in liVendorIds)
            if (vendorLiOn[id] ?? true) id,
        },
      );

  void setAllVendors(bool on) => setState(() {
        for (final v in vendorList) {
          vendorOn[v.id] = on;
        }
      });

  void setAllVendorLi(bool on) {
    for (final id in liVendorIds) {
      vendorLiOn[id] = on;
    }
  }

  final Map<int, Future<VendorStorageDisclosure>> _storage = {};

  /// The vendor's storage load, started once per session (a failed one is
  /// retried the next time the page opens). `null` = nothing to load.
  Future<VendorStorageDisclosure>? storageFor(GvlVendor v) {
    final load = vendorStorageLoader;
    final url = v.deviceStorageDisclosureUrl;
    if (load == null || url == null || url.trim().isEmpty) return null;
    return _storage.putIfAbsent(v.id, () {
      final f = load(v);
      f.then<void>(
        (_) {},
        onError: (Object _) {
          _storage.remove(v.id);
        },
      );
      return f;
    });
  }
}

/// Vendor initials on a `line` disc: a circle (pill), 12 (rounded) or 2
/// (square) corners.
class _VendorBadge extends StatelessWidget {
  final String name;
  final double size;
  final double fontSize;
  final double radius;
  final Color fill;
  final Color color;
  const _VendorBadge({
    required this.name,
    required this.size,
    required this.fontSize,
    required this.radius,
    required this.fill,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Text(
          vendorInitials(name),
          maxLines: 1,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: fontSize * 0.02,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// A Material switch in the Customize colors (on = `primary` track with a
/// `primaryText` knob).
Widget _phoneSwitch(
  _TvLook look, {
  required bool value,
  required ValueChanged<bool> onChanged,
}) {
  return Switch(
    value: value,
    onChanged: onChanged,
    thumbColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? look.primaryText : null,
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? look.primary : null,
    ),
  );
}

/// The phone vendor details page: a full-screen page over the Customize
/// screen (system Back and the back arrow return to the list). Header (badge,
/// name, subline), the consent / legitimate-interest switches, then one
/// column of cards: consent purposes, legitimate interest, always on (special
/// purposes), features, special features, storage on this device, data it
/// collects, what it stores on the device (one compact card per item), and
/// links to the privacy policy and legitimate-interest claim.
class _PhoneVendorDetails extends StatelessWidget {
  final _TvLook look;
  final VendorFacts facts;
  final bool consentOn;
  final bool showLi;
  final bool liOn;
  final ValueChanged<bool> onConsent;
  final ValueChanged<bool> onLi;
  final VoidCallback onClose;
  final Future<VendorStorageDisclosure>? storage;
  final VendorLinkOpener openLink;

  const _PhoneVendorDetails({
    super.key,
    required this.look,
    required this.facts,
    required this.consentOn,
    required this.showLi,
    required this.liOn,
    required this.onConsent,
    required this.onLi,
    required this.onClose,
    required this.openLink,
    this.storage,
  });

  double get _r => look.boxR;

  @override
  Widget build(BuildContext context) {
    final f = facts;
    final page = Material(
      color: look.bg,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 16, 12),
              child: Row(
                children: [
                  IconButton(
                    onPressed: onClose,
                    tooltip: 'Back to all vendors',
                    color: look.fg,
                    focusColor: look.fg.withValues(alpha: 0.18),
                    icon: const BackButtonIcon(),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        f.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: look.fg,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: look.line),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  Row(
                    children: [
                      _VendorBadge(
                        name: f.name,
                        size: 56,
                        fontSize: 20,
                        radius: look.logoRadius(56),
                        fill: look.line,
                        color: look.fg,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.name,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                color: look.fg,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              vendorSubline(f.vendor),
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: look.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _box(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _switchRow(
                        title: 'Allow ${f.name}',
                        sub: f.consentLine,
                        value: consentOn,
                        onChanged: onConsent,
                      ),
                      if (showLi) ...[
                        Container(height: 1, color: look.line),
                        _switchRow(
                          title: 'Legitimate interest',
                          sub: 'On unless you object',
                          value: liOn,
                          onChanged: onLi,
                        ),
                      ],
                    ],
                  ),
                  ..._cards(f),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onClose();
      },
      child: page,
    );
  }

  Widget _box({
    required List<Widget> children,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: look.tint,
        borderRadius: BorderRadius.circular(_r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _switchRow({
    required String title,
    required String sub,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: look.fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(fontSize: 13, color: look.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _phoneSwitch(look, value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }

  Widget _card({
    required String title,
    int? count,
    String? note,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _box(
        children: [
          Row(
            children: [
              Flexible(
                child: Semantics(
                  header: true,
                  child: Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 12 * 0.08,
                      color: look.muted,
                    ),
                  ),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 8),
                Container(
                  height: 20,
                  constraints: const BoxConstraints(minWidth: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: look.line,
                    borderRadius: BorderRadius.circular(
                      look.shape == ButtonShape.square ? 2 : 10,
                    ),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: look.fg,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                note,
                style: TextStyle(fontSize: 12, color: look.muted),
              ),
            ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  List<Widget> _items(List<VendorPurpose> items, String badge) => [
        for (final it in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsetsDirectional.only(top: 1, end: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: switch (badge) {
                      'c' => look.primary,
                      'l' => null,
                      _ => look.line,
                    },
                    border: badge == 'l'
                        ? Border.all(color: look.primary, width: 1.5)
                        : null,
                    borderRadius: BorderRadius.circular(look.dotR * 0.85),
                  ),
                  child: badge == 'a'
                      ? Icon(Icons.check_rounded, size: 14, color: look.fg)
                      : Text(
                          '${it.id}',
                          style: TextStyle(
                            fontSize: 11,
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
                      fontSize: 15,
                      height: 1.35,
                      color: look.fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ];

  List<Widget> _cards(VendorFacts f) {
    final v = f.vendor;
    final days = f.cookieDays;
    final String cookieBig;
    final String cookieLabel;
    if (!f.usesCookies) {
      cookieBig = 'No cookies';
      cookieLabel = 'It does not set cookies';
    } else if (days == null) {
      cookieBig = 'Session';
      cookieLabel = 'Cookies last for the session';
    } else {
      cookieBig = durationText(days);
      cookieLabel = 'Cookies last up to ${countLabel(days, 'day')}';
    }
    final std = f.stdRetention;
    String yes(bool b) => b ? 'Yes' : 'No';
    return [
      if (f.consent.isNotEmpty)
        _card(
          title: 'Asks your consent for',
          count: f.consent.length,
          children: _items(f.consent, 'c'),
        ),
      if (f.legitimateInterest.isNotEmpty)
        _card(
          title: 'Legitimate interest',
          count: f.legitimateInterest.length,
          note: 'You can object',
          children: _items(f.legitimateInterest, 'l'),
        ),
      if (f.specialPurposes.isNotEmpty)
        _card(
          title: 'Always on',
          count: f.specialPurposes.length,
          note: "Special purposes · you can't switch these off",
          children: _items(f.specialPurposes, 'a'),
        ),
      if (f.features.isNotEmpty)
        _card(
          title: 'Features it uses',
          count: f.features.length,
          children: _items(f.features, 'a'),
        ),
      if (f.specialFeatures.isNotEmpty)
        _card(
          title: 'Special features',
          count: f.specialFeatures.length,
          note: 'Only with your opt-in above',
          children: _items(f.specialFeatures, 'a'),
        ),
      _card(
        title: 'Storage on this device',
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _stat(cookieBig, cookieLabel)),
                Container(width: 1, color: look.line),
                const SizedBox(width: 14),
                Expanded(
                  child: _stat(
                    std == null ? 'Not stated' : countLabel(std, 'day'),
                    'Keeps your data',
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: look.line)),
            ),
            child: Column(
              children: [
                _fact('Uses cookies', yes(v.usesCookies)),
                _fact('Refreshes cookies', yes(v.cookieRefresh)),
                _fact('Other storage (not cookies)', yes(v.usesNonCookieAccess)),
                for (final r in f.retention)
                  _fact('Kept for ${r.name}', countLabel(r.days, 'day')),
              ],
            ),
          ),
        ],
      ),
      if (f.dataCategories.isNotEmpty)
        _card(
          title: 'Data it collects',
          count: f.dataCategories.length,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in f.dataCategories)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: look.bg,
                      border: Border.all(color: look.line, width: 1.5),
                      borderRadius: BorderRadius.circular(look.tagR),
                    ),
                    child: Text(
                      c,
                      style: TextStyle(fontSize: 13, color: look.fg),
                    ),
                  ),
              ],
            ),
          ],
        ),
      _storageCard(f),
      if (f.privacyUrl != null || f.legIntUrl != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _box(
            padding: EdgeInsets.zero,
            children: [
              if (f.privacyUrl != null)
                _linkRow('Privacy policy', f.privacyUrl!),
              if (f.privacyUrl != null && f.legIntUrl != null)
                Container(height: 1, color: look.line),
              if (f.legIntUrl != null)
                _linkRow('Legitimate interest claim', f.legIntUrl!),
            ],
          ),
        ),
    ];
  }

  Widget _stat(String big, String label) {
    final i = big.indexOf(' ');
    final (String n, String? unit) = (big.startsWith(RegExp(r'\d')) && i > 0)
        ? (big.substring(0, i), big.substring(i + 1))
        : (big, null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: n),
              if (unit != null)
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: look.muted,
                  ),
                ),
            ],
          ),
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            height: 1.15,
            color: look.fg,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 12, color: look.muted)),
      ],
    );
  }

  Widget _fact(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 14, color: look.muted),
              ),
            ),
            const SizedBox(width: 12),
            Text(value, style: TextStyle(fontSize: 14, color: look.fg)),
          ],
        ),
      );

  Widget _storageCard(VendorFacts f) {
    const title = 'What it stores on your device';
    final muted = TextStyle(fontSize: 14, color: look.muted);
    final url = f.storageUrl;
    if (url == null) {
      return _card(
        title: title,
        children: [Text('No storage items declared.', style: muted)],
      );
    }
    Widget failed() => _card(
          title: title,
          children: [
            Text("Couldn't load the storage list.", style: muted),
            const SizedBox(height: 8),
            _linkRow('Full storage list', url, inset: false),
          ],
        );
    final future = storage;
    if (future == null) return failed();
    return FutureBuilder<VendorStorageDisclosure>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return _card(
            title: title,
            children: [Text('Loading what it stores…', style: muted)],
          );
        }
        final d = snap.data;
        if (snap.hasError || d == null) return failed();
        if (d.items.isEmpty) {
          return _card(
            title: title,
            children: [Text('No storage items declared.', style: muted)],
          );
        }
        final shown = d.items.take(maxStorageRows).toList();
        final more = d.items.length - shown.length;
        return _card(
          title: title,
          count: d.items.length,
          note: "From ${f.name}'s device storage disclosure",
          children: [
            for (final it in shown) _storageItem(it),
            if (more > 0) ...[
              const SizedBox(height: 4),
              _linkRow('+ $more more — the full list', url, inset: false),
            ],
          ],
        );
      },
    );
  }

  Widget _storageItem(VendorStorageItem it) {
    final line = [
      storageTypeLabel(it.type),
      storageExpires(it),
      if (it.domains.isNotEmpty) storageDomain(it),
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: look.bg,
        border: Border.all(color: look.line),
        borderRadius: BorderRadius.circular(
          look.shape == ButtonShape.square ? 0 : 8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            it.identifier,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFamily: 'monospace',
              fontFamilyFallback: const ['Menlo', 'Courier New', 'Roboto Mono'],
              color: look.fg,
            ),
          ),
          const SizedBox(height: 4),
          Text(line, style: TextStyle(fontSize: 13, color: look.muted)),
          const SizedBox(height: 2),
          Text(
            'Used for: ${storageUsedFor(it)}',
            style: TextStyle(fontSize: 13, color: look.muted),
          ),
        ],
      ),
    );
  }

  Widget _linkRow(String title, String url, {bool inset = true}) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: () => openLink(url),
        borderRadius: BorderRadius.circular(_r),
        child: Padding(
          padding: inset
              ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
              : const EdgeInsets.symmetric(vertical: 8),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$title ↗',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: look.fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  displayUrl(url),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: look.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
