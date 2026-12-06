/// Edge API client: fetch remote config, post consent.
library;

import 'dart:convert';

import 'package:flutter/material.dart' show Color;
import 'package:http/http.dart' as http;

import 'app_config.dart';
import 'gpp.dart' show gppSectionsFor;
import 'gvl_atp.dart';

// EU/EEA + UK + Switzerland — where the IAB TCF applies (mirrors the web SDK's
// jurisdiction resolver, condensed).
const Set<String> _tcfCountries = {
  'AT',
  'BE',
  'BG',
  'CY',
  'CZ',
  'DE',
  'DK',
  'EE',
  'ES',
  'FI',
  'FR',
  'GB',
  'GR',
  'HR',
  'HU',
  'IE',
  'IS',
  'IT',
  'LI',
  'LT',
  'LU',
  'LV',
  'MT',
  'NL',
  'NO',
  'PL',
  'PT',
  'RO',
  'SE',
  'SI',
  'SK',
  'CH',
  'UK',
};

class RemoteConfig {
  final AppBannerConfig banner;
  final Map<String, Map<String, dynamic>>
      translations; // locale → copy overrides
  final int cmpId;
  final int cmpVersion;
  final int vendorListVersion;
  final String? country;

  /// ISO-3166-2 subdivision without the country prefix (e.g. "CA" for California).
  final String? region;
  final bool tcfApplies;

  /// GPP section ids that apply to this visitor (empty = no GPP).
  final List<int> gppSections;
  final String? gvlUrl;

  /// GVL vendor ids THIS property discloses (`vendor_ids` in /v1/config).
  ///
  /// The GVL ships ~1,000 vendors; a publisher discloses a handful. Narrowing to
  /// this set is not cosmetic: the layer-1 count is a policy claim (check #12),
  /// and every id lands in the TC string's disclosedVendors and in vendorConsents
  /// on Accept-all. Empty = config said nothing; fall back to the full list
  /// rather than disclosing none.
  final Set<int> vendorIds;

  /// consent-li mode (compliance.tcf_mode == "consent-li"): surface LI object
  /// controls and emit PurposesLITransparency + VendorLegitimateInterest.
  final bool liMode;

  /// Top-level `custom_ui_allowed` in /v1/config: the tenant has the
  /// Enterprise `custom_banner` feature and has not switched it off in the
  /// dashboard. Only then does `CookiePandaScope.bannerBuilder` draw layer 1.
  /// Missing = false.
  final bool customUiAllowed;

  const RemoteConfig({
    this.banner = const AppBannerConfig(),
    this.translations = const {},
    this.cmpId = 0,
    this.cmpVersion = 1,
    this.vendorListVersion = 0,
    this.country,
    this.region,
    this.tcfApplies = true,
    this.gppSections = const [],
    this.gvlUrl,
    this.vendorIds = const {},
    this.liMode = false,
    this.customUiAllowed = false,
  });

  factory RemoteConfig.fromJson(Map<String, dynamic> json) {
    final rawBanner =
        (json['banner'] as Map?)?.cast<String, dynamic>() ?? const {};
    final colors =
        (rawBanner['colors'] as Map?)?.cast<String, dynamic>() ?? const {};
    final copy =
        (rawBanner['copy'] as Map?)?.cast<String, dynamic>() ?? const {};
    final compliance =
        (json['compliance'] as Map?)?.cast<String, dynamic>() ?? const {};
    final behavior =
        (rawBanner['behavior'] as Map?)?.cast<String, dynamic>() ?? const {};

    final theme = AppBannerTheme(
      primary: _hex(colors['primary'], const Color(0xFF15171C)),
      primaryText: _hex(colors['primary_text'], const Color(0xFFFFFFFF)),
      surface: _hex(colors['background'], const Color(0xFFFFFFFF)),
      surfaceDark: _hex(colors['background_dark'], const Color(0xFF15171C)),
      text: _hex(colors['text'], const Color(0xFF0A0A0C)),
      textDark: _hex(colors['text_dark'], const Color(0xFFFAFAFA)),
    );
    final bannerCopy = AppBannerCopy(
      title: copy['title'] as String? ?? const AppBannerCopy().title,
      message: copy['message'] as String? ?? const AppBannerCopy().message,
      acceptAll:
          copy['accept_text'] as String? ?? const AppBannerCopy().acceptAll,
      rejectAll:
          copy['reject_text'] as String? ?? const AppBannerCopy().rejectAll,
      customize:
          copy['settings_text'] as String? ?? const AppBannerCopy().customize,
      save: copy['save_text'] as String? ?? const AppBannerCopy().save,
      vendors: copy['vendors_text'] as String? ?? const AppBannerCopy().vendors,
      privacyChoices: copy['privacy_text'] as String? ??
          const AppBannerCopy().privacyChoices,
      purposesLabel: copy['purposes_label'] as String? ??
          const AppBannerCopy().purposesLabel,
      specialFeaturesLabel: copy['special_features_label'] as String? ??
          const AppBannerCopy().specialFeaturesLabel,
    );

    final translations = <String, Map<String, dynamic>>{};
    final tRaw = copy['translations'];
    if (tRaw is Map) {
      tRaw.forEach((k, v) {
        if (v is Map) translations[k.toString()] = Map<String, dynamic>.from(v);
      });
    }

    final country = (json['country'] as String?)?.toUpperCase();
    final jurisdiction = compliance['jurisdiction'] as String?;
    final region = (json['region'] as String?)?.toUpperCase();
    // The edge signals jurisdiction two ways: newer configs carry a
    // `compliance.jurisdiction` / `country` block, while the current
    // `/v1/config` responses put `gdpr_applies` + `tcf_enabled` at the top
    // level and omit `compliance` entirely. Accept both — parsing only the
    // former silently disabled the whole TCF path (no TC string, no
    // IABTCF_* keys) against edges that speak the latter.
    final tcfApplies = jurisdiction == 'gdpr' ||
        (json['gdpr_applies'] == true && json['tcf_enabled'] == true) ||
        (country != null && _tcfCountries.contains(country));

    return RemoteConfig(
      banner: AppBannerConfig(
        theme: theme,
        copy: bannerCopy,
        // Branding is server-controlled; the edge sends false only for a paid,
        // branding-removed tenant. Defaults true.
        showPoweredBy: rawBanner['show_powered_by'] as bool? ?? true,
        // TCF v2.2 #31/#32 — the floating resurface control. On unless the
        // tenant provides its own settings entry.
        showResurfaceControl: behavior['show_resurface'] as bool? ?? true,
        // TV corners: pill (default) | rounded | square.
        buttonShape: ButtonShape.parse(behavior['button_shape']),
        // TV layer 1: card (default) | panel | drawer | bar | full.
        tvLayout: TvLayout.parse(behavior['tv_layout']),
      ),
      translations: translations,
      cmpId: (json['cmp_id'] as num?)?.toInt() ?? 0,
      cmpVersion: (json['cmp_version'] as num?)?.toInt() ?? 1,
      vendorListVersion: (json['vendor_list_version'] as num?)?.toInt() ?? 0,
      country: country,
      region: region,
      tcfApplies: tcfApplies,
      gppSections: gppSectionsFor(
        country: country,
        region: region,
        override: jurisdiction,
        forced: ((compliance['gpp_sections'] as List?) ?? const [])
            .whereType<num>()
            .map((n) => n.toInt())
            .toList(),
      ),
      gvlUrl: compliance['gvl_url'] as String?,
      // Top level, NOT under `compliance` — see /v1/config.
      vendorIds: ((json['vendor_ids'] as List?) ?? const [])
          .whereType<num>()
          .map((n) => n.toInt())
          .toSet(),
      liMode: compliance['tcf_mode'] == 'consent-li',
      customUiAllowed: json['custom_ui_allowed'] == true,
    );
  }
}

Color _hex(dynamic v, Color fallback) {
  if (v is String && v.startsWith('#') && v.length == 7) {
    final parsed = int.tryParse(v.substring(1), radix: 16);
    if (parsed != null) return Color(0xFF000000 | parsed);
  }
  return fallback;
}

class CookiePandaApi {
  final String baseUrl;
  final http.Client _http;

  CookiePandaApi({required this.baseUrl, http.Client? client})
      : _http = client ?? http.Client();

  Future<RemoteConfig> fetchConfig(String token,
      {String platform = 'flutter'}) async {
    final uri = Uri.parse(
        '$baseUrl/v1/config/${Uri.encodeComponent(token)}?platform=$platform');
    final res = await _http.get(uri).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      throw Exception('config fetch failed (${res.statusCode})');
    }
    return RemoteConfig.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Fetch the Global Vendor List (from [gvlUrl] or the IAB default).
  Future<Gvl> fetchGvl({String? gvlUrl}) async {
    final uri =
        Uri.parse(gvlUrl != null && gvlUrl.isNotEmpty ? gvlUrl : defaultGvlUrl);
    final res = await _http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200)
      throw Exception('gvl fetch failed (${res.statusCode})');
    return parseGvl(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Fetch the Google ATP provider list from the edge mirror.
  Future<Set<int>> fetchAtp() async {
    final uri = Uri.parse('$baseUrl/v1/ac-providers.json');
    final res = await _http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200)
      throw Exception('atp fetch failed (${res.statusCode})');
    return parseAtp(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> recordConsent({
    required String token,
    required String subjectId,
    required Map<String, bool> categories,
    required String tcString,
    String? acString,
    String? gppString,
    List<int> gppSid = const [],
    String source = 'mobile',
    String? userAgent,
  }) async {
    final uri = Uri.parse('$baseUrl/v1/consents');
    final body = jsonEncode({
      'app_token': token,
      'source': source,
      'subject_id': subjectId,
      'categories': categories,
      if (tcString.isNotEmpty) 'tcf_string': tcString,
      if (acString != null && acString.isNotEmpty) 'gac_string': acString,
      if (gppString != null && gppString.isNotEmpty) 'gpp_string': gppString,
      if (gppSid.isNotEmpty) 'gpp_sid': gppSid,
      if (userAgent != null) 'user_agent': userAgent,
      'idempotency_key':
          '$subjectId:${DateTime.now().toUtc().toIso8601String()}',
    });
    await _http.post(uri, body: body, headers: const {
      'content-type': 'application/json'
    }).timeout(const Duration(seconds: 10));
  }
}
