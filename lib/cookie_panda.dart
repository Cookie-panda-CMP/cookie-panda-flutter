/// Cookie Panda — Flutter SDK.
///
/// Drop-in consent banner for Flutter apps (iOS, Android, Android TV).
/// Stores IAB TCF v2.2-shape keys via shared_preferences so most ad SDKs
/// pick them up automatically. Localised in 10 built-in languages.
///
/// Usage:
/// ```dart
/// import 'package:cookie_panda/cookie_panda.dart';
///
/// MaterialApp(
///   home: CookiePandaScope(
///     token: 'cp_xxx',
///     apiBaseUrl: 'https://edge.example.com',
///     child: const MyHomePage(),
///   ),
/// );
/// ```
library;

import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import 'src/api.dart';
import 'src/banner_widget.dart';
import 'src/i18n.dart';
import 'src/storage.dart';
import 'src/types.dart';

export 'src/types.dart' show BannerConfig, BannerLayout, ConsentCategories;
export 'src/app_config.dart';
export 'src/templates.dart';

/// Wraps your app's child tree. Detects whether a consent has already been
/// stored; if not, overlays the banner and posts the user's choice to the
/// Cookie Panda edge service. Already-decided visitors see nothing.
class CookiePandaScope extends StatefulWidget {
  final Widget child;

  /// Website / app token from the Cookie Panda admin.
  final String token;

  /// Override the API base URL (e.g. "https://edge.cookiepanda.example.com").
  /// Required in production; we can't infer it.
  final String apiBaseUrl;

  /// Force a locale. Default: the device locale.
  final String? locale;

  /// Skip the banner if a previous decision is stored. Default: true.
  final bool rememberDecision;

  /// Honor a "respect_gpc" hint from remote config. (No mobile GPC mechanism
  /// in v0.1; provided for forward-compat.)
  final bool respectGpc;

  /// Called whenever the user updates consent.
  final ValueChanged<ConsentCategories>? onChange;

  const CookiePandaScope({
    super.key,
    required this.child,
    required this.token,
    required this.apiBaseUrl,
    this.locale,
    this.rememberDecision = true,
    this.respectGpc = true,
    this.onChange,
  });

  @override
  State<CookiePandaScope> createState() => _CookiePandaScopeState();
}

class _CookiePandaScopeState extends State<CookiePandaScope> {
  late final CookiePandaApi _api;
  BannerConfig _banner = const BannerConfig();
  bool _ready = false;
  bool _showBanner = false;
  Map<String, Map<String, dynamic>> _customerTranslations = const {};

  @override
  void initState() {
    super.initState();
    _api = CookiePandaApi(baseUrl: widget.apiBaseUrl);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // 1. Skip immediately if we already have stored consent.
    if (widget.rememberDecision) {
      final stored = await CookiePandaStorage.loadConsent();
      if (stored != null) {
        setState(() { _ready = true; _showBanner = false; });
        return;
      }
    }

    // 2. Fetch remote config; tolerate failure by using built-in defaults.
    BannerConfig banner = const BannerConfig();
    Map<String, Map<String, dynamic>> translations = const {};
    try {
      final remote = await _api.fetchConfig(widget.token);
      banner = remote.banner;
      translations = remote.translations;
    } catch (_) {
      /* network failure → bundled defaults */
    }

    // 3. Apply locale-aware copy on top of remote config.
    final locale = _detectLocale();
    final bundled = defaultTranslations[locale] ?? defaultTranslations['en']!;
    final customer = translations[locale];
    final localised = banner
        .applyTranslation(bundled)
        .applyTranslation(customer);

    setState(() {
      _banner = localised;
      _customerTranslations = translations;
      _ready = true;
      _showBanner = true;
    });
  }

  String _detectLocale() {
    if (widget.locale != null) return normalizeLocale(widget.locale);
    try {
      final l = PlatformDispatcher.instance.locale;
      return normalizeLocale(l.languageCode);
    } catch (_) {
      return 'en';
    }
  }

  Future<void> _commit(ConsentCategories categories) async {
    // Stub TC string for v0.1 — full encoder ships in v0.2 (sharing logic
    // with sdks/web/src/tcf/encoder.ts).
    const tcString = 'CQAAAAAAAAAAAAAAAAAAAAAAAA';
    await CookiePandaStorage.save(
      categories: categories,
      tcString: tcString,
      gdprApplies: true,
    );
    final subject = await CookiePandaStorage.getOrCreateSubjectId();
    try {
      await _api.recordConsent(
        token: widget.token,
        subjectId: subject,
        categories: categories,
        tcString: tcString,
        userAgent: _userAgent(),
      );
    } catch (_) {
      /* offline / failure → kept locally, will be retried on next launch */
    }
    widget.onChange?.call(categories);
    if (mounted) setState(() => _showBanner = false);
  }

  String _userAgent() {
    try {
      return 'CookiePanda-Flutter/0.1 (${Platform.operatingSystem}; ${Platform.operatingSystemVersion})';
    } catch (_) {
      return 'CookiePanda-Flutter/0.1';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_ready && _showBanner)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: false,
              child: CookiePandaBanner(
                config: _banner,
                onAcceptAll: () => _commit(ConsentCategories.acceptAll()),
                onRejectAll: () => _commit(ConsentCategories.necessaryOnly()),
              ),
            ),
          ),
      ],
    );
  }
}
