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

  const AppBannerCopy({
    this.title = 'We use cookies',
    this.message =
        'We use cookies to improve your experience. Choose how your data is used.',
    this.acceptAll = 'Accept all',
    this.rejectAll = 'Reject all',
    this.customize = 'Customize',
    this.save = 'Save choices',
    this.poweredBy = 'Powered by Cookie Panda',
  });
}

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

  const AppBannerConfig({
    this.template = ConsentTemplate.mobileSheet,
    this.theme = const AppBannerTheme(),
    this.copy = const AppBannerCopy(),
    this.tv = const TvSettings(),
    this.showLogo = true,
    this.showPoweredBy = true,
    this.showRejectAll = true,
  });

  AppBannerConfig copyWith({
    ConsentTemplate? template,
    AppBannerTheme? theme,
    AppBannerCopy? copy,
    TvSettings? tv,
    bool? showLogo,
    bool? showPoweredBy,
    bool? showRejectAll,
  }) {
    return AppBannerConfig(
      template: template ?? this.template,
      theme: theme ?? this.theme,
      copy: copy ?? this.copy,
      tv: tv ?? this.tv,
      showLogo: showLogo ?? this.showLogo,
      showPoweredBy: showPoweredBy ?? this.showPoweredBy,
      showRejectAll: showRejectAll ?? this.showRejectAll,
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
@immutable
class ConsentGroup {
  final String name;
  final String detail;
  final List<int> purposeIds;
  final bool defaultOn;

  const ConsentGroup({
    required this.name,
    required this.detail,
    required this.purposeIds,
    this.defaultOn = false,
  });
}

/// Default mobile grouping, matching the approved mockups. All three are
/// consent-based, so all three start OFF (see [ConsentGroup.defaultOn]).
const List<ConsentGroup> defaultConsentGroups = [
  ConsentGroup(name: 'Store & access info', detail: 'Purpose 1', purposeIds: [1]),
  ConsentGroup(
      name: 'Personalised ads', detail: 'Purposes 2–6, 11', purposeIds: [2, 3, 4, 5, 6, 11]),
  ConsentGroup(name: 'Analytics', detail: 'Purposes 7–10', purposeIds: [7, 8, 9, 10]),
];

/// Special features — opt-in, default OFF (per spec).
const List<ConsentGroup> defaultSpecialFeatures = [
  ConsentGroup(
      name: 'Precise geolocation', detail: 'Special feature 1', purposeIds: [1], defaultOn: false),
  ConsentGroup(
      name: 'Scan device characteristics',
      detail: 'Special feature 2',
      purposeIds: [2],
      defaultOn: false),
];
