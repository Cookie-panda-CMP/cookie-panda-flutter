/// Native consent template widgets (mobile sheet, mobile full-screen customize,
/// TV full-screen). All render from [AppBannerConfig] — the same Dart code runs
/// on iOS, Android, Android TV, and (for validation) Flutter web.
library;

import 'package:flutter/material.dart';

import 'app_config.dart';
import 'gvl_atp.dart';

class _Logo extends StatelessWidget {
  final Color bg;
  final Color fg;
  final double size;
  const _Logo({required this.bg, required this.fg, this.size = 24});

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

  const MobileSheetTemplate({
    super.key,
    required this.config,
    required this.onAcceptAll,
    required this.onRejectAll,
    required this.onCustomize,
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
                  Text(c.message,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: t.text.withValues(alpha: 0.7))),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: onAcceptAll,
                    style: FilledButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: t.primaryText,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(t.cornerRadius)),
                    ),
                    child: Text(c.acceptAll,
                        style: const TextStyle(fontWeight: FontWeight.w500)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (config.showRejectAll)
                        Expanded(
                            child: _OutlineButton(
                                t: t,
                                label: c.rejectAll,
                                onPressed: onRejectAll)),
                      if (config.showRejectAll) const SizedBox(width: 8),
                      Expanded(
                          child: _OutlineButton(
                              t: t,
                              label: c.customize,
                              onPressed: onCustomize)),
                    ],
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
  final void Function(Map<String, bool> groupState, Map<String, bool> sfState)
      onSave;
  final VoidCallback onAcceptAll;

  const MobileCustomizeTemplate({
    super.key,
    required this.config,
    required this.groups,
    required this.specialFeatures,
    required this.onSave,
    required this.onAcceptAll,
    this.vendors = const [],
    this.vendorCount = 0,
    this.partnerCount = 0,
  });

  @override
  State<MobileCustomizeTemplate> createState() =>
      _MobileCustomizeTemplateState();
}

class _MobileCustomizeTemplateState extends State<MobileCustomizeTemplate> {
  late final Map<String, bool> _groups = {
    for (final g in widget.groups) g.name: g.defaultOn,
  };
  late final Map<String, bool> _sf = {
    for (final g in widget.specialFeatures) g.name: g.defaultOn,
  };
  bool _vendorsOpen = false;

  /// TCF v2.2 policy check #30 — the CMP must disclose its own storage.
  static const String storageDisclosure =
      "Cookie Panda stores your consent choices in this device's storage for up "
      'to 12 months (not refreshed without a new choice), so your decision is '
      'remembered in this app.';

  /// TCF v2.2 policy check #25 — how many disclosed vendors seek consent for
  /// this group's purposes and how many rely on legitimate interest. Empty
  /// until the GVL lands, so a loading screen never claims "0 vendors".
  String _counts(ConsentGroup g) {
    if (widget.vendors.isEmpty) return '';
    final ids = g.purposeIds.toSet();
    final consent =
        widget.vendors.where((v) => v.purposes.any(ids.contains)).length;
    final li =
        widget.vendors.where((v) => v.legIntPurposes.any(ids.contains)).length;
    final s = '$consent vendor${consent == 1 ? '' : 's'} seek consent';
    return li > 0 ? '$s, $li rely on legitimate interest' : s;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.config.theme;
    final c = widget.config.copy;
    return Material(
      color: t.surface,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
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
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                children: [
                  for (final g in widget.groups)
                    _row(t, g.name, g.detail, _groups, g.name,
                        counts: _counts(g)),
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
                  // TCF v2.2 vendor disclosures (#17/#24/#27/#28): legal bases,
                  // device-storage duration, retention, data categories.
                  if (_vendorsOpen)
                    for (final v in widget.vendors) _vendorRow(t, v),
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
                      onPressed: () => widget.onSave(_groups, _sf),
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
  }

  /// A read-only vendor disclosure row. Vendor-level consent on Flutter follows
  /// the purpose groups (see `_fromGroups`), so this list discloses rather than
  /// toggles — but every field the TCF requires is on screen.
  Widget _vendorRow(AppBannerTheme t, GvlVendor v) {
    final meta = v.disclosure;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(v.name,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w500, color: t.text)),
          if (meta.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(meta,
                  style: TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: t.text.withValues(alpha: 0.5))),
            ),
        ],
      ),
    );
  }

  Widget _row(AppBannerTheme t, String name, String detail,
      Map<String, bool> state, String key,
      {String counts = ''}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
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
                        fontSize: 11, color: t.text.withValues(alpha: 0.5))),
                // Per-purpose legal-basis counts (TCF v2.2 check #25).
                if (counts.isNotEmpty)
                  Text(counts,
                      style: TextStyle(
                          fontSize: 11, color: t.text.withValues(alpha: 0.5))),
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
    return GestureDetector(onTap: onTap, child: text);
  }
}

/// TV / CTV full-screen 10-foot UI with D-pad / remote focus.
class TvConsentTemplate extends StatelessWidget {
  final AppBannerConfig config;
  final VoidCallback onAcceptAll;
  final VoidCallback onRejectAll;
  final VoidCallback onManage;

  const TvConsentTemplate({
    super.key,
    required this.config,
    required this.onAcceptAll,
    required this.onRejectAll,
    required this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    final t = config.theme;
    final c = config.copy;
    final initial = config.tv.initialFocus;
    return Material(
      color: t.surfaceDark,
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Logo(bg: t.textDark, fg: t.surfaceDark, size: 30),
                const SizedBox(width: 12),
                Text('Cookie Panda',
                    style: TextStyle(
                        fontSize: 14,
                        color: t.textDark.withValues(alpha: 0.8))),
              ],
            ),
            const Spacer(),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.title,
                      style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w600,
                          color: t.textDark)),
                  const SizedBox(height: 12),
                  Text(
                    'We and our partners use cookies to personalise content and ads. '
                    'Use your remote to choose how your data is used.',
                    style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: t.textDark.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                _TvButton(
                  t: t,
                  label: c.acceptAll,
                  autofocus: initial == 'accept',
                  onPressed: onAcceptAll,
                ),
                const SizedBox(width: 14),
                if (config.showRejectAll)
                  _TvButton(
                    t: t,
                    label: c.rejectAll,
                    autofocus: initial == 'reject',
                    onPressed: onRejectAll,
                  ),
                if (config.showRejectAll) const SizedBox(width: 14),
                _TvButton(
                  t: t,
                  label: 'Manage options',
                  autofocus: initial == 'manage',
                  onPressed: onManage,
                ),
              ],
            ),
            const Spacer(),
            if (config.tv.remoteHint)
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.settings_remote,
                        size: 16, color: t.textDark.withValues(alpha: 0.45)),
                    const SizedBox(width: 6),
                    Text('Navigate with your remote',
                        style: TextStyle(
                            fontSize: 12,
                            color: t.textDark.withValues(alpha: 0.45))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A focusable 10-foot button. Focused = filled (focus_style 'fill'); unfocused
/// = outlined. Genuinely focus-driven so D-pad / remote navigation validates.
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
