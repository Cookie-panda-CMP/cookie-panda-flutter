/// `app_banner` config model for the native (mobile / CTV) consent templates.
///
/// Mirrors the JSON contract in `docs/NATIVE_APP_CONSENT.md`. Defaults are the
/// Cookie Panda monochrome house style (near-black on white, inverting on TV);
/// a customer overrides them in the designer.
library;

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
    this.vendors = 'See our [[{vendors} ]]vendors',
    this.privacyChoices = 'Privacy choices',
  });
}

/// @see [AppBannerCopy.message]. Duplicated from `i18n.dart`'s `en` entry so it
/// can be a `const` default here; the i18n test asserts they stay identical.
const String layerOneDisclosure =
    'We and our [[{vendors} ]]third-party vendors store and/or access '
    'information on your device — such as cookies, device identifiers and IP '
    'address — and process personal data (for example browsing data and unique '
    'identifiers) for the purposes shown under Customize, including '
    'personalised advertising, content and measurement. Your choice applies to '
    'this app only. You can withdraw or change your consent at any time, as '
    'easily as you gave it, from Privacy choices.';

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
    this.initialFocus = 'manage',
    this.remoteHint = true,
  });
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

  const AppBannerConfig({
    this.template = ConsentTemplate.mobileSheet,
    this.theme = const AppBannerTheme(),
    this.copy = const AppBannerCopy(),
    this.tv = const TvSettings(),
    this.showLogo = true,
    this.showPoweredBy = true,
    this.showRejectAll = true,
    this.showResurfaceControl = true,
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

/// Default mobile grouping, matching the approved mockups. All three are
/// consent-based, so all three start OFF (see [ConsentGroup.defaultOn]).
const List<ConsentGroup> defaultConsentGroups = [
  ConsentGroup(name: 'Store & access info', detail: 'Purpose 1', purposeIds: [
    1
  ], illustrations: [
    'A vendor or publisher might need to store a cookie on your device during your first visit, to be able to recognise your device during your next visits.'
  ]),
  ConsentGroup(
      name: 'Personalised ads',
      detail: 'Purposes 2–6, 11',
      purposeIds: [
        2,
        3,
        4,
        5,
        6,
        11
      ],
      illustrations: [
        'An advertisement for a sale on running shoes is shown to you because a profile built about you indicated you were previously looking at running shoes on a retailer’s mobile app.'
      ]),
  ConsentGroup(name: 'Analytics', detail: 'Purposes 7–10', purposeIds: [
    7,
    8,
    9,
    10
  ], illustrations: [
    'You have read an article on how to start a vegetable garden: the publisher wants to measure how many readers, like you, read the whole article or only a portion of it.'
  ]),
];

/// Special features — opt-in, default OFF (per spec).
const List<ConsentGroup> defaultSpecialFeatures = [
  ConsentGroup(
      name: 'Precise geolocation',
      detail: 'Special feature 1',
      purposeIds: [1],
      defaultOn: false),
  ConsentGroup(
      name: 'Scan device characteristics',
      detail: 'Special feature 2',
      purposeIds: [2],
      defaultOn: false),
];
