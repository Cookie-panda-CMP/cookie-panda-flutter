/// "Bring your own banner" (Enterprise, feature `custom_banner`).
///
/// The app draws layer 1 of the consent UI itself through
/// `CookiePandaScope.bannerBuilder`. Cookie Panda keeps everything else: the
/// config, the locked legal text, the purposes, the vendor count, translations,
/// the decision logic (TC string, GPP, storage, consent record) and layer 2.
library;

import 'package:flutter/widgets.dart';

import 'app_config.dart';
import 'gvl_atp.dart';
import 'i18n.dart' show renderDisclosure;
import 'layer1_disclosure.dart';

/// The dashboard colors, resolved for the surface the banner sits on (the
/// light phone sheet, or the dark 10-foot TV screen).
@immutable
class CustomBannerColors {
  final Color primary;
  final Color primaryText;
  final Color background;
  final Color text;

  const CustomBannerColors({
    required this.primary,
    required this.primaryText,
    required this.background,
    required this.text,
  });
}

/// TV "Choose on your phone" pairing. The Flutter TV template has no phone
/// pairing, so [CustomBannerContent.qr] is always `null` on this SDK; the type
/// exists so the content shape matches the other Cookie Panda SDKs.
@immutable
class CustomBannerQr {
  final String url;
  final String code;
  final String title;
  final String hint;

  const CustomBannerQr({
    required this.url,
    required this.code,
    required this.title,
    required this.hint,
  });
}

/// Everything a custom layer 1 must show, already localized and filled in.
@immutable
class CustomBannerContent {
  /// Localized title.
  final String title;

  /// The layer-1 notice. Under the TCF it is the locked, certified disclosure
  /// with the vendor count filled in (the same text the built-in banner shows);
  /// outside the TCF it is your own message. Show it in full.
  final String message;

  /// The IAB TCF applies (EU / EEA / UK / CH).
  final bool tcf;

  /// e.g. "Purposes".
  final String purposesLabel;

  /// TCF only: the layer-1 purpose and Stack names, exactly as the built-in
  /// banner lists them. Empty outside the TCF.
  final List<String> purposes;

  /// e.g. "Special features".
  final String specialFeaturesLabel;

  /// TCF only: the special feature names. Empty outside the TCF.
  final List<String> specialFeatures;

  /// Number of disclosed vendors; `null` when unknown or outside the TCF.
  final int? vendorCount;

  /// "See our 34 partners"; `null` when there is no vendor list.
  final String? vendorsText;

  final String acceptText;
  final String rejectText;
  final String customizeText;

  /// Show a Reject all button. Always true under the TCF.
  final bool showReject;

  /// Whether [CustomBannerActions.customize] opens a layer 2. Always true on
  /// Flutter (phone and TV both have the SDK's preferences screen).
  final bool canCustomize;

  /// Shown again from Privacy choices: a decision already exists.
  final bool reopened;

  /// Rendering for the TV (10-foot, D-pad) scope.
  final bool isTv;

  final CustomBannerColors colors;

  /// Language code used for the copy, e.g. `en`.
  final String locale;

  /// Always `null` on Flutter: the TV template has no phone pairing.
  final CustomBannerQr? qr;

  const CustomBannerContent({
    required this.title,
    required this.message,
    required this.tcf,
    required this.purposesLabel,
    required this.purposes,
    required this.specialFeaturesLabel,
    required this.specialFeatures,
    required this.vendorCount,
    required this.vendorsText,
    required this.acceptText,
    required this.rejectText,
    required this.customizeText,
    required this.showReject,
    required this.canCustomize,
    required this.reopened,
    required this.isTv,
    required this.colors,
    required this.locale,
    this.qr,
  });
}

/// What a custom layer 1 can do. Every decision goes through the SDK's own
/// commit path (TC string, GPP, storage, consent record, `onChange`).
@immutable
class CustomBannerActions {
  /// Accept all purposes, special features and disclosed vendors.
  final VoidCallback acceptAll;

  /// Reject everything but strictly necessary.
  final VoidCallback rejectAll;

  /// Open the SDK's layer 2 (preferences). Back returns to your layer 1.
  final VoidCallback customize;

  /// Open the SDK's layer 2 with the vendor list expanded. Does nothing when
  /// there is no vendor list ([CustomBannerContent.vendorsText] is `null`).
  final VoidCallback showVendors;

  /// The built-in Back / close behavior: on the first show it is Reject all;
  /// reopened from Privacy choices it closes and keeps the stored decision.
  final VoidCallback close;

  const CustomBannerActions({
    required this.acceptAll,
    required this.rejectAll,
    required this.customize,
    required this.showVendors,
    required this.close,
  });
}

/// Draws your own layer 1. See `CookiePandaScope.bannerBuilder`.
typedef CustomBannerBuilder = Widget Function(
  BuildContext context,
  CustomBannerContent content,
  CustomBannerActions actions,
);

/// The warning logged when a [CustomBannerBuilder] is registered but the
/// config does not allow it (or could not be loaded).
const String customBannerNotAllowedWarning =
    'CookiePanda: custom banner needs the Enterprise plan (custom_banner) or '
    'was switched off in the dashboard; showing the standard banner';

/// Builds the content handed to a custom layer 1 from the same values the
/// built-in templates render, so the legal text is identical. Pure: no I/O.
CustomBannerContent buildCustomBannerContent({
  required AppBannerConfig config,
  required bool tcf,
  required bool tv,
  required bool reopened,
  required String locale,
  int? vendorCount,
  bool hasVendorList = false,
  GvlNames gvlNames = const GvlNames(),
}) {
  final c = config.copy;
  final t = config.theme;
  // Same call the built-in sheet and TV template make (purpose 1 + Stack 42).
  final items = tcf
      ? layer1PurposeItems(names: gvlNames, useStack: true)
      : const Layer1Items([], []);
  final count = tcf && vendorCount != null && vendorCount > 0 ? vendorCount : null;
  return CustomBannerContent(
    title: c.title,
    message: renderDisclosure(c.message, count),
    tcf: tcf,
    purposesLabel: c.purposesLabel,
    purposes: List.unmodifiable(items.purposes),
    specialFeaturesLabel: c.specialFeaturesLabel,
    specialFeatures: List.unmodifiable(items.specialFeatures),
    vendorCount: count,
    vendorsText: hasVendorList ? renderDisclosure(c.vendors, count) : null,
    acceptText: c.acceptAll,
    rejectText: c.rejectAll,
    customizeText: c.customize,
    showReject: tcf || config.showRejectAll,
    canCustomize: true,
    reopened: reopened,
    isTv: tv,
    colors: tv
        ? CustomBannerColors(
            primary: t.primary,
            primaryText: t.primaryText,
            background: t.surfaceDark,
            text: t.textDark,
          )
        : CustomBannerColors(
            primary: t.primary,
            primaryText: t.primaryText,
            background: t.surface,
            text: t.text,
          ),
    locale: locale,
  );
}
