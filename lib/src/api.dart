import 'dart:convert';

import 'package:http/http.dart' as http;

import 'types.dart';

class RemoteConfig {
  final BannerConfig banner;
  final Map<String, Map<String, dynamic>> translations; // locale → field overrides

  const RemoteConfig({required this.banner, this.translations = const {}});

  factory RemoteConfig.fromJson(Map<String, dynamic> json) {
    final rawBanner = json['banner'] as Map?;
    final banner = BannerConfig.fromRemote(rawBanner?.cast<String, dynamic>());

    final translationsRaw = (rawBanner?.cast<String, dynamic>())?['copy'] is Map
        ? ((rawBanner!.cast<String, dynamic>())['copy'] as Map?)?['translations']
        : null;
    final translations = <String, Map<String, dynamic>>{};
    if (translationsRaw is Map) {
      for (final entry in translationsRaw.entries) {
        if (entry.value is Map) {
          translations[entry.key.toString()] =
              Map<String, dynamic>.from(entry.value as Map);
        }
      }
    }
    return RemoteConfig(banner: banner, translations: translations);
  }
}

class CookiePandaApi {
  final String baseUrl;
  final http.Client _http;

  CookiePandaApi({required this.baseUrl, http.Client? client})
      : _http = client ?? http.Client();

  Future<RemoteConfig> fetchConfig(String token) async {
    final uri = Uri.parse('$baseUrl/v1/config/${Uri.encodeComponent(token)}');
    final res = await _http.get(uri).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      throw Exception('config fetch failed (${res.statusCode})');
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return RemoteConfig.fromJson(json);
  }

  Future<void> recordConsent({
    required String token,
    required String subjectId,
    required ConsentCategories categories,
    required String tcString,
    String? userAgent,
    String? pageUrl,
  }) async {
    final uri = Uri.parse('$baseUrl/v1/consents');
    final body = jsonEncode({
      'website_token': token, // single endpoint accepts website_token OR app_token
      'app_token': token,
      'source': 'flutter',
      'subject_id': subjectId,
      'categories': categories.toMap(),
      'tcf_string': tcString,
      if (userAgent != null) 'user_agent': userAgent,
      if (pageUrl != null) 'page_url': pageUrl,
      'idempotency_key': '$subjectId:${DateTime.now().toUtc().toIso8601String()}',
    });
    await _http
        .post(uri, body: body, headers: const {'content-type': 'application/json'})
        .timeout(const Duration(seconds: 10));
  }
}
