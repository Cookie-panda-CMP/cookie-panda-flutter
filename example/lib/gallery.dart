// Template gallery — a validation harness, not part of the shipped SDK.
//
// Renders one native consent template chosen by URL query params, so a Flutter
// *web* build (same Dart/widgets as iOS/Android/Android-TV) can be screenshotted
// headlessly in CI:
//   ?t=sheet        mobile bottom sheet
//   ?t=customize    mobile full-screen preferences
//   ?t=tv           TV 10-foot UI         (&focus=accept|reject|manage)
// Import the template files directly (not the umbrella cookie_panda.dart, which
// pulls in dart:io via CookiePandaScope and won't compile on web).
import 'package:cookie_panda/src/app_config.dart';
import 'package:cookie_panda/src/gvl_atp.dart';
import 'package:cookie_panda/src/templates.dart';
import 'package:flutter/material.dart';

void main() {
  // View is chosen by URL query (web) or --dart-define (native screenshots):
  //   flutter run -t lib/gallery.dart --dart-define=CP_VIEW=tv --dart-define=CP_FOCUS=accept
  const envView = String.fromEnvironment('CP_VIEW');
  const envFocus = String.fromEnvironment('CP_FOCUS');
  final p = Uri.base.queryParameters;
  final view = envView.isNotEmpty ? envView : (p['t'] ?? 'sheet');
  final focus = envFocus.isNotEmpty ? envFocus : p['focus'];
  runApp(GalleryApp(view: view, focus: focus));
}

class GalleryApp extends StatelessWidget {
  final String view;
  final String? focus;
  const GalleryApp({super.key, required this.view, this.focus});

  @override
  Widget build(BuildContext context) {
    const base = AppBannerConfig();
    Widget body;
    Color bg;

    switch (view) {
      case 'customize':
        bg = const Color(0xFFFFFFFF);
        body = MobileCustomizeTemplate(
          config: base.copyWith(template: ConsentTemplate.mobileFullscreen),
          groups: defaultConsentGroups,
          specialFeatures: defaultSpecialFeatures,
          // consent-li: mock vendors that declare LI so the object controls show.
          vendors: const [
            GvlVendor(
              id: 755,
              name: 'Google Advertising Products',
              purposes: [1, 3, 4],
              legIntPurposes: [2, 7, 9, 10],
              usesCookies: true,
              cookieMaxAgeSeconds: 34186669,
              stdRetention: 365,
            ),
            GvlVendor(
              id: 52,
              name: 'The Rubicon Project',
              purposes: [1, 3, 4],
              legIntPurposes: [2, 7, 10],
              usesCookies: true,
              stdRetention: 396,
            ),
          ],
          vendorCount: 2,
          withLI: true,
          onSave: (_, __, ___) {},
          onAcceptAll: () {},
        );
      case 'tv':
        bg = const Color(0xFF15171C);
        body = TvConsentTemplate(
          config: base.copyWith(
            template: ConsentTemplate.tvFullscreen,
            tv: TvSettings(enabled: true, initialFocus: focus ?? 'manage'),
          ),
          onAcceptAll: () {},
          onRejectAll: () {},
          onManage: () {},
        );
      default: // 'sheet'
        bg = const Color(0xFFF3F4F6);
        body = Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.35))),
            MobileSheetTemplate(
              config: base,
              onAcceptAll: () {},
              onRejectAll: () {},
              onCustomize: () {},
            ),
          ],
        );
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(backgroundColor: bg, body: body),
    );
  }
}
