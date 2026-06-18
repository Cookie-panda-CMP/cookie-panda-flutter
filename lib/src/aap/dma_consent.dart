/// Google DMA / EEA consent signals — the lingua franca every App Attribution
/// Partner (AAP) speaks. Cookie Panda derives this once from the visitor's
/// consent and fans it out to whatever partner SDKs the host registered.
///
/// The four ad/analytics booleans are exactly Google Consent Mode v2's
/// `ad_storage` / `ad_user_data` / `ad_personalization` / `analytics_storage`,
/// so the same record drives web (gtag), Firebase, and every MMP identically.
library;

class DmaConsent {
  final bool gdprApplies;
  final bool adStorage;
  final bool adUserData;
  final bool adPersonalization;
  final bool analyticsStorage;
  final String tcString;
  final String acString;

  const DmaConsent({
    required this.gdprApplies,
    required this.adStorage,
    required this.adUserData,
    required this.adPersonalization,
    required this.analyticsStorage,
    this.tcString = '',
    this.acString = '',
  });

  // TCF purpose ids that gate each Google ad signal under the IAB↔Google DMA
  // mapping: personalisation needs P3+P4; user-data needs P1+P7.
  static const Set<int> _adUserData = {1, 7};
  static const Set<int> _adPersonalization = {3, 4};

  /// Build from the high-level categories plus the granular TCF purpose set.
  /// When [purposes] is empty (GPC / category-only paths) the ad signals
  /// collapse to the advertising category — parity with the web Consent Mode
  /// mapping in `sdks/web/src/gcm.ts`.
  factory DmaConsent.from({
    required bool advertising,
    required bool analytics,
    required Set<int> purposes,
    required bool gdprApplies,
    String tcString = '',
    String acString = '',
  }) {
    bool granular(Set<int> required) =>
        advertising && (purposes.isEmpty || required.every(purposes.contains));
    return DmaConsent(
      gdprApplies: gdprApplies,
      adStorage: advertising,
      adUserData: granular(_adUserData),
      adPersonalization: granular(_adPersonalization),
      analyticsStorage: analytics,
      tcString: tcString,
      acString: acString,
    );
  }

  /// Consent-Mode-shaped map — handy for passing straight to a partner plugin.
  Map<String, bool> toConsentMap() => {
        'ad_storage': adStorage,
        'ad_user_data': adUserData,
        'ad_personalization': adPersonalization,
        'analytics_storage': analyticsStorage,
      };
}
