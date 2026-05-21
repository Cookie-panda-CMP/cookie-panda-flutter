/// Public types for the Cookie Panda Flutter SDK.

/// Strongly-typed consent categories used by the banner.
class ConsentCategories {
  final bool necessary;
  final bool analytics;
  final bool advertising;
  final bool preferences;

  const ConsentCategories({
    this.necessary = true, // always on
    this.analytics = false,
    this.advertising = false,
    this.preferences = false,
  });

  factory ConsentCategories.acceptAll() => const ConsentCategories(
        necessary: true,
        analytics: true,
        advertising: true,
        preferences: true,
      );

  factory ConsentCategories.necessaryOnly() => const ConsentCategories();

  factory ConsentCategories.fromMap(Map<String, dynamic> json) {
    return ConsentCategories(
      necessary: json['necessary'] as bool? ?? true,
      analytics: json['analytics'] as bool? ?? false,
      advertising: json['advertising'] as bool? ?? false,
      preferences: json['preferences'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'necessary': necessary,
        'analytics': analytics,
        'advertising': advertising,
        'preferences': preferences,
      };
}

/// Banner layout style.
enum BannerLayout { bottomBar, topBar, modal, corner }

BannerLayout layoutFromString(String? s) {
  switch (s) {
    case 'top-bar':
      return BannerLayout.topBar;
    case 'modal':
      return BannerLayout.modal;
    case 'corner':
      return BannerLayout.corner;
    case 'bottom-bar':
    default:
      return BannerLayout.bottomBar;
  }
}

/// All visual + behavioural settings the banner needs to render.
/// Merged in this order: bundled defaults < remote config < customer overrides.
class BannerConfig {
  final String title;
  final String message;
  final String acceptText;
  final String rejectText;
  final String settingsText;
  final String saveText;

  final BannerLayout layout;
  final bool showReject;
  final bool showSettings;
  final bool respectGpc;

  final int primaryColor;        // 0xFFRRGGBB
  final int primaryTextColor;
  final int backgroundColor;
  final int backgroundDarkColor;
  final int textColor;
  final int textDarkColor;

  final String? icon; // unused for v0.1 — kept for parity with web SDK

  const BannerConfig({
    this.title = 'We use cookies',
    this.message = 'We use cookies to make this site work and improve your experience.',
    this.acceptText = 'Accept all',
    this.rejectText = 'Reject all',
    this.settingsText = 'Customize',
    this.saveText = 'Save preferences',
    this.layout = BannerLayout.bottomBar,
    this.showReject = true,
    this.showSettings = true,
    this.respectGpc = true,
    this.primaryColor = 0xFF6366F1,
    this.primaryTextColor = 0xFFFFFFFF,
    this.backgroundColor = 0xFFFFFFFF,
    this.backgroundDarkColor = 0xFF0B0B0E,
    this.textColor = 0xFF0A0A0C,
    this.textDarkColor = 0xFFFAFAFA,
    this.icon,
  });

  BannerConfig copyWith({
    String? title,
    String? message,
    String? acceptText,
    String? rejectText,
    String? settingsText,
    String? saveText,
    BannerLayout? layout,
    bool? showReject,
    bool? showSettings,
    bool? respectGpc,
    int? primaryColor,
  }) {
    return BannerConfig(
      title: title ?? this.title,
      message: message ?? this.message,
      acceptText: acceptText ?? this.acceptText,
      rejectText: rejectText ?? this.rejectText,
      settingsText: settingsText ?? this.settingsText,
      saveText: saveText ?? this.saveText,
      layout: layout ?? this.layout,
      showReject: showReject ?? this.showReject,
      showSettings: showSettings ?? this.showSettings,
      respectGpc: respectGpc ?? this.respectGpc,
      primaryColor: primaryColor ?? this.primaryColor,
      primaryTextColor: primaryTextColor,
      backgroundColor: backgroundColor,
      backgroundDarkColor: backgroundDarkColor,
      textColor: textColor,
      textDarkColor: textDarkColor,
      icon: icon,
    );
  }

  /// Convert the wire-format banner config (a JSON map from edge-go /v1/config)
  /// into a BannerConfig. Tolerant of missing fields.
  factory BannerConfig.fromRemote(Map<String, dynamic>? raw) {
    if (raw == null) return const BannerConfig();
    final copy = (raw['copy'] as Map?)?.cast<String, dynamic>() ?? {};
    final colors = (raw['colors'] as Map?)?.cast<String, dynamic>() ?? {};
    final behavior = (raw['behavior'] as Map?)?.cast<String, dynamic>() ?? {};

    int _hex(dynamic v, int fallback) {
      if (v is String && v.startsWith('#') && v.length == 7) {
        return 0xFF000000 | int.parse(v.substring(1), radix: 16);
      }
      return fallback;
    }

    return BannerConfig(
      title: copy['title'] as String? ?? 'We use cookies',
      message: copy['message'] as String? ?? '',
      acceptText: copy['accept_text'] as String? ?? 'Accept all',
      rejectText: copy['reject_text'] as String? ?? 'Reject all',
      settingsText: copy['settings_text'] as String? ?? 'Customize',
      saveText: copy['save_text'] as String? ?? 'Save preferences',
      layout: layoutFromString(behavior['layout'] as String?),
      showReject: behavior['show_reject'] as bool? ?? true,
      showSettings: behavior['show_settings'] as bool? ?? true,
      respectGpc: behavior['respect_gpc'] as bool? ?? true,
      primaryColor: _hex(colors['primary'], 0xFF6366F1),
      primaryTextColor: _hex(colors['primary_text'], 0xFFFFFFFF),
      backgroundColor: _hex(colors['background'], 0xFFFFFFFF),
      backgroundDarkColor: _hex(colors['background_dark'], 0xFF0B0B0E),
      textColor: _hex(colors['text'], 0xFF0A0A0C),
      textDarkColor: _hex(colors['text_dark'], 0xFFFAFAFA),
      icon: raw['icon'] as String?,
    );
  }

  /// Apply a partial copy override on top of this config. Used for i18n.
  BannerConfig applyTranslation(Map<String, dynamic>? overrides) {
    if (overrides == null || overrides.isEmpty) return this;
    return copyWith(
      title: overrides['title'] as String?,
      message: overrides['message'] as String?,
      acceptText: overrides['accept_text'] as String?,
      rejectText: overrides['reject_text'] as String?,
      settingsText: overrides['settings_text'] as String?,
      saveText: overrides['save_text'] as String?,
    );
  }
}
