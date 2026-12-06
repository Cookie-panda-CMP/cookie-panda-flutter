/// Native consent template widgets (mobile sheet, mobile full-screen customize,
/// TV full-screen, TV customize). All render from [AppBannerConfig] — the
/// same Dart code runs on iOS, Android, Android TV, and (for validation)
/// Flutter web.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';

import 'package:url_launcher/url_launcher.dart';

import 'app_config.dart';
import 'gvl_atp.dart';
import 'layer1_disclosure.dart';
import 'i18n.dart' show renderDisclosure;
import 'vendor_format.dart';
import 'vendor_storage.dart';

part 'tv_banner.dart';
part 'tv_customize.dart';
part 'tv_vendor_details.dart';
part 'vendor_details.dart';

class _Logo extends StatelessWidget {
  final Color bg;
  final Color fg;
  final double size = 24;
  const _Logo({required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          color: bg, borderRadius: BorderRadius.circular(size / 3.5)),
      child: Icon(Icons.cookie_outlined, size: size * 0.62, color: fg),
    );
  }
}

/// Compact first surface — a bottom sheet with Accept / Reject / Customize.
class MobileSheetTemplate extends StatelessWidget {
  final AppBannerConfig config;
  final VoidCallback onAcceptAll;
  final VoidCallback onRejectAll;
  final VoidCallback onCustomize;

  /// Disclosed GVL vendor count, interpolated into the layer-1 disclosure and
  /// the vendor link. `null` while the GVL loads — the count clause is dropped
  /// rather than rendered as "0".
  final int? vendorCount;

  /// Direct tap-through from layer 1 to the vendor list (TCF v2.2 check #6).
  final VoidCallback? onShowVendors;

  /// Fetched GVL — layer 1 must name Purposes/Special Features with ITS names (#7).
  final GvlNames gvlNames;

  const MobileSheetTemplate({
    super.key,
    required this.config,
    required this.onAcceptAll,
    required this.onRejectAll,
    required this.onCustomize,
    this.vendorCount,
    this.onShowVendors,
    this.gvlNames = const GvlNames(),
  });

  @override
  Widget build(BuildContext context) {
    final t = config.theme;
    final c = config.copy;
    final radius = Radius.circular(t.cornerRadius + 6);
    // Material ancestor is required: without it, Text falls back to the
    // framework's debug DefaultTextStyle (yellow underline + monospace).
    return Material(
      type: MaterialType.transparency,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.only(topLeft: radius, topRight: radius),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (config.showLogo) ...[
                        _Logo(bg: t.primary, fg: t.primaryText),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(c.title,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: t.text)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // The layer-1 legal disclosure (TCF v2.2 #3/4/5/7/8/9/12)
                  // with the live vendor count filled in. Long by design, so it
                  // scrolls on short screens rather than being clipped.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(renderDisclosure(c.message, vendorCount),
                              style: TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: t.text.withValues(alpha: 0.7))),
                          // The purposes as a list (GVL names, check #7):
                          // purpose 1 + Stack 42, which covers 2-11 exactly.
                          const SizedBox(height: 12),
                          Layer1PurposesBox(
                            items: layer1PurposeItems(
                                names: gvlNames, useStack: true),
                            purposesLabel: c.purposesLabel,
                            specialFeaturesLabel: c.specialFeaturesLabel,
                            ink: t.text,
                            style: Layer1PurposesBoxStyle.phone,
                          ),
                        ],
                      ),
                    ),
                  ),
                  // TCF v2.2 policy check #6 — a DIRECT link to the third-party
                  // vendor list from layer 1, not only via Customize.
                  if (onShowVendors != null) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: onShowVendors,
                      child: Text(
                        renderDisclosure(c.vendors, vendorCount),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: t.text,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Reject all and Accept all side by side, the same size
                  // (equal prominence); Customize is the quieter text button.
                  Row(
                    children: [
                      if (config.showRejectAll) ...[
                        Expanded(
                            child: _OutlineButton(
                                t: t,
                                label: c.rejectAll,
                                onPressed: onRejectAll)),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed: onAcceptAll,
                          style: FilledButton.styleFrom(
                            backgroundColor: t.primary,
                            foregroundColor: t.primaryText,
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(t.cornerRadius)),
                          ),
                          child: Text(c.acceptAll,
                              maxLines: 1,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: onCustomize,
                    style: TextButton.styleFrom(
                        foregroundColor: t.text.withValues(alpha: 0.85),
                        minimumSize: const Size.fromHeight(40)),
                    child: Text(c.customize,
                        style: const TextStyle(fontWeight: FontWeight.w500)),
                  ),
                  if (config.showPoweredBy) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: Text(c.poweredBy,
                          style: TextStyle(
                              fontSize: 11,
                              color: t.text.withValues(alpha: 0.4))),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  final AppBannerTheme t;
  final String label;
  final VoidCallback onPressed;
  const _OutlineButton(
      {required this.t, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: t.text,
        minimumSize: const Size.fromHeight(44),
        side: BorderSide(color: t.border),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(t.cornerRadius)),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
    );
  }
}

/// consent-li: the groups that carry an LI object toggle — LI-eligible
/// purposes actually declared by a disclosed vendor. Empty outside consent-li.
List<ConsentGroup> _liGroupsFor(
  bool withLI,
  List<ConsentGroup> groups,
  List<GvlVendor> vendors,
) =>
    !withLI
        ? const []
        : groups
            .where(
              (g) => g.liEligibleIds.any(
                (id) => vendors.any((v) => v.legIntPurposes.contains(id)),
              ),
            )
            .toList();

/// TCF v2.2 policy check #25 — how many disclosed vendors seek consent for
/// this group's purposes and how many rely on legitimate interest. Empty
/// until the GVL lands, so a loading screen never claims "0 vendors".
String _vendorCountsLine(List<GvlVendor> vendors, ConsentGroup g) {
  if (vendors.isEmpty) return '';
  final ids = g.purposeIds.toSet();
  final consent = vendors.where((v) => v.purposes.any(ids.contains)).length;
  final li = vendors.where((v) => v.legIntPurposes.any(ids.contains)).length;
  final s = '$consent vendor${consent == 1 ? '' : 's'} seek consent';
  return li > 0 ? '$s, $li rely on legitimate interest' : s;
}

/// Full-screen Customize screen — purpose groups + special features + links.
class MobileCustomizeTemplate extends StatefulWidget {
  final AppBannerConfig config;
  final List<ConsentGroup> groups;
  final List<ConsentGroup> specialFeatures;
  final int vendorCount;
  final int partnerCount;

  /// Disclosed GVL vendors. Drives the per-purpose legal-basis counts (TCF v2.2
  /// policy check #25) and the expandable vendor disclosure list
  /// (#17/#24/#27/#28). Empty until the GVL lands.
  final List<GvlVendor> vendors;

  /// GVL id→name maps so the vendor disclosure reads as words (#15/#19/#28).
  final GvlNames gvlNames;

  /// Open with the vendor list already expanded — how the layer-1
  /// "See our N vendors" link lands here (TCF v2.2 policy check #6).
  final bool openVendorList;

  /// consent-li mode: render the legitimate-interest OBJECT controls.
  final bool withLI;
  final void Function(Map<String, bool> groupState, Map<String, bool> sfState,
      Map<String, bool> liGroupState) onSave;

  /// Save with the per-vendor choices (the vendor switches). When set it is
  /// called instead of [onSave].
  final CustomizeSaveWithVendors? onSaveWithVendors;
  final VoidCallback onAcceptAll;

  /// Back to layer 1. When set, the header shows a back arrow and the system
  /// Back (phone gesture, TV remote) returns to layer 1 instead of popping the
  /// host route.
  final VoidCallback? onBack;

  /// Loads a vendor's device storage disclosure for its details page. `null`
  /// shows the storage list as unavailable (with the link to it).
  final VendorStorageLoader? storageLoader;

  /// UI language (picks the vendor's privacy-policy URL).
  final String locale;

  /// Opens the privacy-policy / legitimate-interest / storage links. Default:
  /// the system browser.
  final VendorLinkOpener openLink;

  const MobileCustomizeTemplate({
    super.key,
    required this.config,
    required this.groups,
    required this.specialFeatures,
    required this.onSave,
    required this.onAcceptAll,
    this.onSaveWithVendors,
    this.onBack,
    this.vendors = const [],
    this.gvlNames = const GvlNames(),
    this.vendorCount = 0,
    this.partnerCount = 0,
    this.openVendorList = false,
    this.withLI = false,
    this.storageLoader,
    this.locale = 'en',
    this.openLink = openVendorLink,
  });

  @override
  State<MobileCustomizeTemplate> createState() =>
      _MobileCustomizeTemplateState();
}

class _MobileCustomizeTemplateState extends State<MobileCustomizeTemplate>
    with _VendorChoicesState<MobileCustomizeTemplate> {
  @override
  List<GvlVendor> get vendorList => widget.vendors;
  @override
  bool get vendorLiMode => widget.withLI;
  @override
  VendorStorageLoader? get vendorStorageLoader => widget.storageLoader;

  /// The vendor whose details page is open (index into the vendors).
  int? _detail;
  final ScrollController _list = ScrollController();
  double _listOffset = 0;

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  void _openDetail(int i) {
    if (_list.hasClients) _listOffset = _list.offset;
    setState(() => _detail = i);
  }

  void _closeDetail() {
    setState(() => _detail = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _list.hasClients) {
        _list.jumpTo(
          _listOffset.clamp(
            _list.position.minScrollExtent,
            _list.position.maxScrollExtent,
          ),
        );
      }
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

  late final Map<String, bool> _groups = {
    for (final g in widget.groups) g.name: g.defaultOn,
  };
  late final Map<String, bool> _sf = {
    for (final g in widget.specialFeatures) g.name: g.defaultOn,
  };
  // consent-li: which groups carry an LI object toggle (LI-eligible purposes
  // actually declared by a disclosed vendor), and their opt-out state (LI is
  // established until the user objects, so it starts ON).
  List<ConsentGroup> get _liGroups =>
      _liGroupsFor(widget.withLI, widget.groups, widget.vendors);
  late final Map<String, bool> _liState = {
    for (final g in _liGroups) g.name: true,
  };
  late bool _vendorsOpen = widget.openVendorList;

  /// TCF v2.2 policy check #30 — the CMP must disclose its own storage, named.
  static const String storageDisclosure =
      "Cookie Panda stores your consent in this app's storage under the standard "
      'IAB TCF keys (IABTCF_TCString, IABTCF_gdprApplies and the other IABTCF_* '
      'entries) for up to 12 months, so your decision is remembered on this device.';

  /// TCF v2.2 policy check #25 — how many disclosed vendors seek consent for
  /// this group's purposes and how many rely on legitimate interest. Empty
  /// until the GVL lands, so a loading screen never claims "0 vendors".
  String _counts(ConsentGroup g) => _vendorCountsLine(widget.vendors, g);

  @override
  Widget build(BuildContext context) {
    final t = widget.config.theme;
    final c = widget.config.copy;
    final look = _TvLook.of(widget.config);
    final detail = _detail;
    if (detail != null && detail < widget.vendors.length) {
      final v = widget.vendors[detail];
      return _PhoneVendorDetails(
        key: ValueKey('cp-vendor-${v.id}'),
        look: look,
        facts: VendorFacts.of(
          v,
          names: widget.gvlNames,
          locale: widget.locale,
        ),
        consentOn: vendorOn[v.id] ?? false,
        showLi: liVendorIds.contains(v.id),
        liOn: vendorLiOn[v.id] ?? true,
        onConsent: (on) => setState(() => vendorOn[v.id] = on),
        onLi: (on) => setState(() => vendorLiOn[v.id] = on),
        onClose: _closeDetail,
        storage: storageFor(v),
        openLink: widget.openLink,
      );
    }
    final screen = Material(
      color: t.surface,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                  widget.onBack != null ? 4 : 16, 12, 16, 12),
              child: Row(
                children: [
                  if (widget.onBack != null) ...[
                    IconButton(
                      onPressed: widget.onBack,
                      tooltip: 'Back',
                      color: t.text,
                      focusColor: t.text.withValues(alpha: 0.18),
                      icon: const BackButtonIcon(),
                    ),
                    const SizedBox(width: 2),
                  ],
                  if (widget.config.showLogo) ...[
                    _Logo(bg: t.primary, fg: t.primaryText),
                    const SizedBox(width: 10),
                  ],
                  Text('Privacy preferences',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: t.text)),
                ],
              ),
            ),
            Divider(height: 1, color: t.border),
            Expanded(
              child: ListView(
                controller: _list,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                children: [
                  if (widget.withLI) ...[
                    // consent-li transparency note + bulk object/allow.
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Text(legitimateInterestNote,
                          style: TextStyle(
                              fontSize: 11,
                              height: 1.4,
                              color: t.text.withValues(alpha: 0.6))),
                    ),
                    Row(children: [
                      _link('Object to all LI', t,
                          onTap: () => setState(() {
                                for (final g in _liGroups)
                                  _liState[g.name] = false;
                                setAllVendorLi(false);
                              })),
                      const SizedBox(width: 16),
                      _link('Allow all LI', t,
                          onTap: () => setState(() {
                                for (final g in _liGroups)
                                  _liState[g.name] = true;
                                setAllVendorLi(true);
                              })),
                    ]),
                    const SizedBox(height: 6),
                  ],
                  for (final g in widget.groups)
                    _row(t, g.name, g.detail, _groups, g.name,
                        counts: _counts(g),
                        illustrations: g.illustrations,
                        liKey: (widget.withLI && _liGroups.contains(g))
                            ? g.name
                            : null),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 14, 0, 2),
                    child: Text('SPECIAL FEATURES · OFF BY DEFAULT',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.5,
                            color: t.text.withValues(alpha: 0.45))),
                  ),
                  for (final g in widget.specialFeatures)
                    _row(t, g.name, g.detail, _sf, g.name),
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Wrap(
                      spacing: 16,
                      children: [
                        _link('Vendors (${widget.vendorCount})', t,
                            onTap: widget.vendors.isEmpty
                                ? null
                                : () => setState(
                                    () => _vendorsOpen = !_vendorsOpen)),
                        _link('Google partners (${widget.partnerCount})', t),
                      ],
                    ),
                  ),
                  // Consent-only mode: no LI claimed, stated explicitly next to
                  // the purposes (#18/#22/#23/#26). In consent-li mode the object
                  // toggles above evidence these checks instead.
                  if (!widget.withLI)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(legitimateInterestStatement,
                          style: TextStyle(
                              fontSize: 11,
                              height: 1.4,
                              color: t.text.withValues(alpha: 0.6))),
                    ),
                  // The vendor list: a switch per vendor (consent, off until
                  // chosen) and a details page per vendor with every TCF
                  // disclosure (#17/#19/#24/#26/#27/#28).
                  if (_vendorsOpen && widget.vendors.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 8),
                      child: Wrap(
                        spacing: 16,
                        children: [
                          _link('Allow all vendors', t,
                              onTap: () => setAllVendors(true)),
                          _link('Allow no vendors', t,
                              onTap: () => setAllVendors(false)),
                        ],
                      ),
                    ),
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: look.tint,
                        borderRadius: BorderRadius.circular(look.boxR),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < widget.vendors.length; i++) ...[
                            if (i > 0) Container(height: 1, color: look.line),
                            _vendorRow(look, i, widget.vendors[i]),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Divider(height: 1, color: t.border),
            // TCF v2.2: disclose the CMP's own signal storage (#30).
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Text(storageDisclosure,
                  style: TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: t.text.withValues(alpha: 0.5))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _OutlineButton(
                      t: t,
                      label: c.save,
                      onPressed: _save,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: widget.onAcceptAll,
                      style: FilledButton.styleFrom(
                        backgroundColor: t.primary,
                        foregroundColor: t.primaryText,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(t.cornerRadius)),
                      ),
                      child: Text(c.acceptAll,
                          style: const TextStyle(fontWeight: FontWeight.w500)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final back = widget.onBack;
    if (back == null) return screen;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: screen,
    );
  }

  /// A vendor row: initials, name, the one-line summary, `›` and the consent
  /// switch. Tapping the row (anywhere but the switch) opens its details page.
  Widget _vendorRow(_TvLook look, int i, GvlVendor v) {
    final on = vendorOn[v.id] ?? false;
    final name = v.name.trim();
    return InkWell(
      onTap: () => _openDetail(i),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
        child: Row(
          children: [
            _VendorBadge(
              name: name,
              size: 40,
              fontSize: 15,
              radius: look.logoRadius(40),
              fill: look.line,
              color: look.fg,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                button: true,
                hint: 'Opens the details',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: look.fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      vendorSummaryLine(v),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: look.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            ExcludeSemantics(
              child: Text(
                '›',
                style: TextStyle(fontSize: 22, color: look.muted),
              ),
            ),
            Semantics(
              label: 'Allow $name',
              child: _phoneSwitch(
                look,
                value: on,
                onChanged: (v2) => setState(() => vendorOn[v.id] = v2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(AppBannerTheme t, String name, String detail,
      Map<String, bool> state, String key,
      {String counts = '',
      List<String> illustrations = const [],
      String? liKey}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: t.text)),
                    const SizedBox(height: 2),
                    Text(detail,
                        style: TextStyle(
                            fontSize: 11,
                            color: t.text.withValues(alpha: 0.5))),
                    // Per-purpose legal-basis counts (TCF v2.2 check #25).
                    if (counts.isNotEmpty)
                      Text(counts,
                          style: TextStyle(
                              fontSize: 11,
                              color: t.text.withValues(alpha: 0.5))),
                    // TCF v2.2 policy check #15 — standard illustrations.
                    for (final ex in illustrations)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• $ex',
                            style: TextStyle(
                                fontSize: 11,
                                height: 1.35,
                                color: t.text.withValues(alpha: 0.5))),
                      ),
                  ],
                ),
              ),
              Switch(
                value: state[key] ?? false,
                activeColor: t.primaryText,
                activeTrackColor: t.primary,
                onChanged: (v) => setState(() => state[key] = v),
              ),
            ],
          ),
          // The legitimate-interest OBJECT control (opt-out, on until objected).
          if (liKey != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text('↳ Legitimate interest — on unless you object',
                        style: TextStyle(
                            fontSize: 12,
                            color: t.text.withValues(alpha: 0.6))),
                  ),
                  Switch(
                    value: _liState[liKey] ?? true,
                    activeColor: t.primaryText,
                    activeTrackColor: t.primary,
                    onChanged: (v) => setState(() => _liState[liKey] = v),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _link(String label, AppBannerTheme t, {VoidCallback? onTap}) {
    final text = Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: t.text,
        decoration: TextDecoration.underline,
      ),
    );
    if (onTap == null) return text;
    // InkWell, not GestureDetector: focusable + activatable from a D-pad, with
    // a visible focus highlight, so TV hosts can reach these links. Tap
    // behaviour on touch platforms is unchanged.
    return InkWell(
      onTap: onTap,
      focusColor: t.text.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: text,
      ),
    );
  }
}

/// The floating control shown once a decision exists — a monochrome pill pinned
/// bottom-start (clear of the usual end-aligned FAB). Tapping it re-opens the
/// consent UI so consent can be withdrawn as easily as it was given (TCF v2.2
/// policy checks #31/#32). On TV it is a focusable button instead of a chip.
class ResurfaceControl extends StatelessWidget {
  final AppBannerConfig config;
  final VoidCallback onTap;
  final bool tv;

  const ResurfaceControl({
    super.key,
    required this.config,
    required this.onTap,
    this.tv = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = config.theme;
    final label = config.copy.privacyChoices;
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: EdgeInsets.all(tv ? 48 : 16),
            child: tv
                ? _TvButton(
                    t: t, label: label, autofocus: false, onPressed: onTap)
                : GestureDetector(
                    onTap: onTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: t.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Text(label,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: t.text)),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// A focusable 10-foot button (the TV "Privacy choices" control). Focused =
/// filled (focus_style 'fill'); unfocused = outlined.
class _TvButton extends StatefulWidget {
  final AppBannerTheme t;
  final String label;
  final bool autofocus;
  final VoidCallback onPressed;
  const _TvButton({
    required this.t,
    required this.label,
    required this.autofocus,
    required this.onPressed,
  });

  @override
  State<_TvButton> createState() => _TvButtonState();
}

class _TvButtonState extends State<_TvButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final filled = _focused;
    return FocusableActionDetector(
      autofocus: widget.autofocus,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      onFocusChange: (v) => setState(() => _focused = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onPressed();
          return null;
        }),
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
          decoration: BoxDecoration(
            color: filled ? t.textDark : Colors.transparent,
            borderRadius: BorderRadius.circular(t.cornerRadius - 3),
            border: Border.all(
              color: filled ? t.textDark : t.textDark.withValues(alpha: 0.25),
              width: filled ? 3 : 1,
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color:
                  filled ? t.surfaceDark : t.textDark.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sizes for [Layer1PurposesBox]: phone, or the 10-foot TV template.
class Layer1PurposesBoxStyle {
  const Layer1PurposesBoxStyle(
      this.pad, this.radius, this.cap, this.item, this.sf, this.gap);
  final double pad, radius, cap, item, sf, gap;
  static const phone = Layer1PurposesBoxStyle(14, 12, 11, 13, 12, 6);
  static const tv = Layer1PurposesBoxStyle(16, 10, 10, 13, 12, 6);
}

/// The layer-1 purposes and special features (GVL names, TCF check #7) as a list
/// on a light tint under the notice: "PURPOSES", one bullet per name, then the
/// special features. Names come from [layer1PurposeItems]; only the layout is ours.
class Layer1PurposesBox extends StatelessWidget {
  const Layer1PurposesBox({
    super.key,
    required this.items,
    required this.purposesLabel,
    required this.specialFeaturesLabel,
    required this.ink,
    required this.style,
  });
  final Layer1Items items;
  final String purposesLabel;
  final String specialFeaturesLabel;
  final Color ink;
  final Layer1PurposesBoxStyle style;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final itemStyle = TextStyle(
        fontSize: style.item, height: 1.4, color: ink.withValues(alpha: 0.85));
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: style.pad, vertical: style.pad * 0.8),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(style.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(purposesLabel.toUpperCase(),
              style: TextStyle(
                  fontSize: style.cap,
                  fontWeight: FontWeight.w700,
                  letterSpacing: style.cap * 0.08,
                  color: ink.withValues(alpha: 0.6))),
          SizedBox(height: style.gap),
          for (final name in items.purposes)
            Padding(
              padding: EdgeInsets.symmetric(vertical: style.gap / 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('\u2022',
                      style: itemStyle.copyWith(
                          color: ink.withValues(alpha: 0.6))),
                  SizedBox(width: style.item * 0.5),
                  Expanded(child: Text(name, style: itemStyle)),
                ],
              ),
            ),
          if (items.specialFeatures.isNotEmpty) ...[
            SizedBox(height: style.gap),
            Text('$specialFeaturesLabel: ${items.specialFeatures.join(', ')}',
                style: TextStyle(
                    fontSize: style.sf,
                    height: 1.4,
                    color: ink.withValues(alpha: 0.65))),
          ],
        ],
      ),
    );
  }
}
