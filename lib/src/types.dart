/// Public types for the Cookie Panda Flutter SDK.
library;

/// Strongly-typed consent categories — the high-level rollup of the IAB
/// purposes, used by the `onChange` callback and stored locally.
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
