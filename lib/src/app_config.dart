/// `app_banner` config model for the native (mobile / CTV) consent templates.
///
/// Mirrors the JSON contract in `docs/NATIVE_APP_CONSENT.md`. Defaults are the
/// Cookie Panda monochrome house style (near-black on white, inverting on TV);
/// a customer overrides them in the designer.
library;

import 'gvl_atp.dart';
import 'tcf_catalog.dart';

import 'package:flutter/material.dart';

/// Which surface the SDK renders.
enum ConsentTemplate { mobileSheet, mobileFullscreen, tvFullscreen }

@immutable
class AppBannerTheme {
  final Color primary; // filled buttons / toggle-on / accents
  final Color primaryText; // text on `primary`
  final Color surface; // light background
  final Color surfaceDark; // dark / TV background
  final Color text; // body text on `surface`
  final Color textDark; // body text on `surfaceDark`
  final Color border;
  final double cornerRadius;

  const AppBannerTheme({
    this.primary = const Color(0xFF15171C),
    this.primaryText = const Color(0xFFFFFFFF),
    this.surface = const Color(0xFFFFFFFF),
    this.surfaceDark = const Color(0xFF15171C),
    this.text = const Color(0xFF0A0A0C),
    this.textDark = const Color(0xFFFAFAFA),
    this.border = const Color(0xFFE4E4E7),
    this.cornerRadius = 14,
  });
}

@immutable
class AppBannerCopy {
  final String title;
  final String message;
  final String acceptAll;
  final String rejectAll;
  final String customize;
  final String save;
  final String poweredBy;

  /// Layer-1 tap-through to the vendor list (TCF v2.2 policy check #6).
  final String vendors;

  /// Label of the resurface control (checks #31/#32).
  final String privacyChoices;

  /// Section labels for the generated layer-1 purpose sentence (check #7).
  /// Only these labels are ours to translate — the Purpose, Stack and Special
  /// Feature names themselves must stay verbatim from the GVL.
  final String purposesLabel;
  final String specialFeaturesLabel;

  const AppBannerCopy({
    this.title = 'We use cookies',
    // The TCF v2.2 layer-1 disclosure (checks #3/4/5/7/8/9/12). `{vendors}` is
    // filled in at render time from the disclosed GVL set; the `[[ … ]]` span
    // is dropped while the count is unknown. See `i18n.dart`.
    this.message = layerOneDisclosure,
    this.acceptAll = 'Accept all',
    this.rejectAll = 'Reject all',
    this.customize = 'Customize',
    this.save = 'Save choices',
    this.poweredBy = 'Powered by Cookie Panda',
    this.vendors = 'See our [[{vendors} ]]partners',
    this.privacyChoices = 'Privacy choices',
    this.purposesLabel = 'Purposes',
    this.specialFeaturesLabel = 'Special features',
  });
}

/// @see [AppBannerCopy.message]. Duplicated from `i18n.dart`'s `en` entry so it
/// can be a `const` default here; the i18n test asserts they stay identical.
const String layerOneDisclosure =
    'We and our [[{vendors} ]]partners store and access information on your '
    'device, such as cookies and device identifiers, and process personal data '
    'like your IP address and browsing data, for the purposes below. Your '
    'choice applies to this app only. You can change or withdraw it anytime in '
    'Privacy choices.';

/// TCF v2.2 policy checks #18/#22/#23/#26 — legitimate interest.
///
/// Cookie Panda makes no legitimate-interest claims: every TC string we emit
/// has empty LI bitfields. A vendor's own GVL entry may still declare LI
/// purposes (and we show them on the vendor row, per check #17), so the wording
/// says we do not *act* on them rather than that they don't exist.
const String legitimateInterestStatement =
    'No processing here relies on legitimate interest. Every purpose and vendor '
    'is requested on the basis of your consent alone, so nothing happens unless '
    'you switch it on and there is no legitimate-interest processing for you to '
    "object to. Where a vendor's IAB entry lists legitimate-interest purposes "
    'we do not act on them: we ask for your consent instead and send no '
    'legitimate-interest signal.';

/// CTV-only knobs (honoured by the TV template).
@immutable
class TvSettings {
  final bool enabled;
  final String focusStyle; // 'fill' | 'ring'
  final String initialFocus; // 'accept' | 'reject' | 'manage'
  final bool remoteHint;

  const TvSettings({
    this.enabled = false,
    this.focusStyle = 'fill',
    this.initialFocus = 'accept',
    this.remoteHint = true,
  });
}

/// `behavior.button_shape` in the config: the corners of the TV buttons, boxes,
/// focused rows and switches. Anything unknown is [pill].
enum ButtonShape {
  pill,
  rounded,
  square;

  static ButtonShape parse(Object? v) => switch (v) {
        'rounded' => ButtonShape.rounded,
        'square' => ButtonShape.square,
        _ => ButtonShape.pill,
      };
}

/// `behavior.tv_layout` in the config: where the TV banner (layer 1) sits.
/// Anything unknown is [card].
enum TvLayout {
  /// Centered card on a dimmed app (design "B", the default).
  card,

  /// Docked to the bottom edge, full width; buttons stacked on the right.
  panel,

  /// Down the right side, full height; buttons stacked.
  drawer,

  /// A slim strip along the bottom, one row. Never under the IAB TCF.
  bar,

  /// The whole screen in the banner background.
  full;

  static TvLayout parse(Object? v) => switch (v) {
        'panel' => TvLayout.panel,
        'drawer' => TvLayout.drawer,
        'bar' => TvLayout.bar,
        'full' => TvLayout.full,
        _ => TvLayout.card,
      };

  /// The layout actually shown: under the IAB TCF the bar has no room for
  /// the full notice and the purposes, so it becomes the [panel].
  TvLayout shownWith({required bool tcfApplies}) =>
      tcfApplies && this == TvLayout.bar ? TvLayout.panel : this;
}

@immutable
class AppBannerConfig {
  final ConsentTemplate template;
  final AppBannerTheme theme;
  final AppBannerCopy copy;
  final TvSettings tv;
  final bool showLogo;
  final bool showPoweredBy;
  final bool showRejectAll; // do not hide — TCF parity requirement

  /// Show the floating "Privacy choices" control once a decision exists, so
  /// consent can be withdrawn as easily as it was given (TCF v2.2 #31/#32).
  /// Turn it off for hosts that surface their own settings entry.
  final bool showResurfaceControl;

  /// `behavior.button_shape` (TV): pill (default), rounded or square.
  final ButtonShape buttonShape;

  /// `behavior.tv_layout` (TV layer 1): card (default), panel, drawer, bar or
  /// full. `CookiePandaScope` folds bar into panel where the TCF applies.
  final TvLayout tvLayout;

  const AppBannerConfig({
    this.template = ConsentTemplate.mobileSheet,
    this.theme = const AppBannerTheme(),
    this.copy = const AppBannerCopy(),
    this.tv = const TvSettings(),
    this.showLogo = true,
    this.showPoweredBy = true,
    this.showRejectAll = true,
    this.showResurfaceControl = true,
    this.buttonShape = ButtonShape.pill,
    this.tvLayout = TvLayout.card,
  });

  AppBannerConfig copyWith({
    ConsentTemplate? template,
    AppBannerTheme? theme,
    AppBannerCopy? copy,
    TvSettings? tv,
    bool? showLogo,
    bool? showPoweredBy,
    bool? showRejectAll,
    bool? showResurfaceControl,
    ButtonShape? buttonShape,
    TvLayout? tvLayout,
  }) {
    return AppBannerConfig(
      template: template ?? this.template,
      theme: theme ?? this.theme,
      copy: copy ?? this.copy,
      tv: tv ?? this.tv,
      showLogo: showLogo ?? this.showLogo,
      showPoweredBy: showPoweredBy ?? this.showPoweredBy,
      showRejectAll: showRejectAll ?? this.showRejectAll,
      showResurfaceControl: showResurfaceControl ?? this.showResurfaceControl,
      buttonShape: buttonShape ?? this.buttonShape,
      tvLayout: tvLayout ?? this.tvLayout,
    );
  }
}

/// A row in the Customize screen. On mobile we present the IAB purposes as a
/// few human-readable groups (the underlying purpose ids are tracked for the
/// TC string); special features are listed separately.
///
/// [defaultOn] is `false` for everything: TCF v2.2 policy (IAB validator check
/// #21) forbids pre-ticked consent, and a pre-ticked box is not valid consent
/// under the GDPR either (CJEU, Planet49). Only "Accept all" turns rows on.
/// LI-eligible purposes under TCF v2.2 — legitimate interest is permitted ONLY
/// for 2, 7, 8, 9, 10, 11 (never the personalisation purposes 3–6).
const Set<int> liEligiblePurposes = {2, 7, 8, 9, 10, 11};

/// consent-li transparency note (validator checks #18/#22/#23/#26).
const String legitimateInterestNote =
    'Some vendors process a limited set of your data under legitimate interest '
    'instead of asking for consent — permitted only for measurement, audience '
    'insight and service-improvement purposes. It is active by default; use the '
    'legitimate-interest toggles to object.';

@immutable
class ConsentGroup {
  final String name;
  final String detail;
  final List<int> purposeIds;
  final bool defaultOn;

  /// Standard TCF "illustrations" — plain-language examples (IAB check #15).
  final List<String> illustrations;

  const ConsentGroup({
    required this.name,
    required this.detail,
    required this.purposeIds,
    this.defaultOn = false,
    this.illustrations = const [],
  });

  /// The group's LI-eligible purposes (2,7,8,9,10,11 ∩ this group). The
  /// vendor-declares-it gate is applied at the call site (where the GVL is in
  /// scope), so this stays free of GVL types.
  Set<int> get liEligibleIds =>
      purposeIds.toSet().intersection(liEligiblePurposes);
}

/// The layer-2 rows: **one row per standard TCF purpose**, never a grouping of
/// our own.
///
/// This used to be three invented groups ("Store & access info", "Personalised
/// ads", "Analytics") whose `detail` was the literal string "Purpose 1". That
/// fails TCF policy on three counts: the names were not the standardised ones
/// (#14), no standard user-friendly text was shown at all (#15), and bundling
/// several purposes behind one toggle denies the per-purpose granularity the
/// framework requires.
///
/// Names and texts prefer the fetched GVL and fall back to the bundled
/// [tcfPurposes] only when the fetch failed — see `scripts/gen-tcf-catalog.py`.
List<ConsentGroup> tcfConsentGroups([GvlNames names = const GvlNames()]) =>
    tcfPurposes
        .map((p) => ConsentGroup(
              name: names.purposes[p.id] ?? p.name,
              detail: names.purposeDescriptions[p.id] ?? p.detail,
              purposeIds: [p.id],
              illustrations:
                  names.purposeIllustrations[p.id] ?? p.illustrations,
            ))
        .toList(growable: false);

/// Special features — opt-in, default OFF (policy check #20/#21), one row each
/// with its standardised name and text.
List<ConsentGroup> tcfSpecialFeatureGroups(
        [GvlNames names = const GvlNames()]) =>
    tcfSpecialFeatures
        .map((f) => ConsentGroup(
              name: names.specialFeatures[f.id] ?? f.name,
              detail: names.specialFeatureDescriptions[f.id] ?? f.detail,
              purposeIds: [f.id],
              defaultOn: false,
              illustrations:
                  names.specialFeatureIllustrations[f.id] ?? f.illustrations,
            ))
        .toList(growable: false);

/// Offline defaults, for callers with no GVL in hand.
final List<ConsentGroup> defaultConsentGroups = tcfConsentGroups();
final List<ConsentGroup> defaultSpecialFeatures = tcfSpecialFeatureGroups();
