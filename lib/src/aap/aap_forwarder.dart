/// App Attribution Partner (AAP) consent forwarding for the Flutter SDK.
///
/// Dart can't reflect over optional packages the way the native SDKs probe the
/// classpath, so on Flutter the host registers a thin adapter per MMP it uses.
/// Each adapter is ~3 lines that call the partner plugin's consent API; Cookie
/// Panda derives the [DmaConsent] and fans it out on every consent change.
///
/// ```dart
/// CookiePandaScope(
///   token: 'cp_xxx',
///   apiBaseUrl: 'https://edge.cookiepanda.app',
///   aapAdapters: [
///     FunctionAapAdapter('appsflyer', (c) async {
///       await appsFlyerSdk.setConsentData(AppsFlyerConsent.forGDPRUser(
///         hasConsentForDataUsage: c.adUserData,
///         hasConsentForAdsPersonalization: c.adPersonalization,
///       ));
///     }),
///   ],
///   child: const MyApp(),
/// );
/// ```
library;

import 'dma_consent.dart';

/// One App Attribution Partner. Implementations call their partner plugin in
/// [apply]; throwing is safe — the forwarder isolates failures per adapter.
abstract class AapAdapter {
  String get id;
  Future<void> apply(DmaConsent consent);
}

/// Closure-based adapter so a host can wire an MMP in a couple of lines.
class FunctionAapAdapter implements AapAdapter {
  @override
  final String id;
  final Future<void> Function(DmaConsent consent) _fn;

  FunctionAapAdapter(this.id, this._fn);

  @override
  Future<void> apply(DmaConsent consent) => _fn(consent);
}

/// Fans a [DmaConsent] out to every registered adapter. Never throws.
class AapForwarder {
  final List<AapAdapter> _adapters;

  AapForwarder([List<AapAdapter>? adapters]) : _adapters = [...?adapters];

  void register(AapAdapter adapter) => _adapters.add(adapter);

  List<String> get ids => _adapters.map((a) => a.id).toList(growable: false);

  bool get isEmpty => _adapters.isEmpty;

  Future<void> forward(DmaConsent consent) async {
    for (final adapter in _adapters) {
      try {
        await adapter.apply(consent);
      } catch (_) {
        /* one partner failing must never break the consent flow */
      }
    }
  }
}
