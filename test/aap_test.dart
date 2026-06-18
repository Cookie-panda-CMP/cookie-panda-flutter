import 'package:cookie_panda/src/aap/aap_forwarder.dart';
import 'package:cookie_panda/src/aap/dma_consent.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DmaConsent.from', () {
    test('accept-all grants every signal', () {
      final c = DmaConsent.from(
        advertising: true,
        analytics: true,
        purposes: {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11},
        gdprApplies: true,
      );
      expect(c.adStorage, isTrue);
      expect(c.adUserData, isTrue);
      expect(c.adPersonalization, isTrue);
      expect(c.analyticsStorage, isTrue);
    });

    test('reject-all denies every signal', () {
      final c = DmaConsent.from(
        advertising: false,
        analytics: false,
        purposes: const {},
        gdprApplies: true,
      );
      expect(c.adStorage, isFalse);
      expect(c.adUserData, isFalse);
      expect(c.adPersonalization, isFalse);
      expect(c.analyticsStorage, isFalse);
    });

    test('category-only path collapses ad signals to advertising', () {
      final c = DmaConsent.from(
        advertising: true,
        analytics: false,
        purposes: const {},
        gdprApplies: true,
      );
      expect(c.adStorage, isTrue);
      expect(c.adUserData, isTrue);
      expect(c.adPersonalization, isTrue);
      expect(c.analyticsStorage, isFalse);
    });

    test('granular: ad_user_data needs P1+P7, ad_personalization needs P3+P4', () {
      final partial = DmaConsent.from(
        advertising: true,
        analytics: false,
        purposes: {1, 2},
        gdprApplies: true,
      );
      expect(partial.adStorage, isTrue);
      expect(partial.adUserData, isFalse);
      expect(partial.adPersonalization, isFalse);

      final full = DmaConsent.from(
        advertising: true,
        analytics: false,
        purposes: {1, 3, 4, 7},
        gdprApplies: true,
      );
      expect(full.adUserData, isTrue);
      expect(full.adPersonalization, isTrue);
    });

    test('toConsentMap mirrors the four signals', () {
      final c = DmaConsent.from(
        advertising: true, analytics: true, purposes: {1, 7}, gdprApplies: true);
      expect(c.toConsentMap(), {
        'ad_storage': true,
        'ad_user_data': true,
        'ad_personalization': false, // missing P3+P4
        'analytics_storage': true,
      });
    });
  });

  group('AapForwarder', () {
    test('forwards to every adapter and isolates failures', () async {
      final seen = <String, DmaConsent>{};
      final forwarder = AapForwarder([
        FunctionAapAdapter('ok', (c) async => seen['ok'] = c),
        FunctionAapAdapter('boom', (c) async => throw StateError('partner down')),
        FunctionAapAdapter('also-ok', (c) async => seen['also-ok'] = c),
      ]);

      final consent = DmaConsent.from(
        advertising: true, analytics: true, purposes: {1, 7}, gdprApplies: true);

      // The throwing adapter must not stop the others.
      await forwarder.forward(consent);

      expect(seen.keys, containsAll(['ok', 'also-ok']));
      expect(seen['ok']!.adUserData, isTrue);
      expect(forwarder.ids, ['ok', 'boom', 'also-ok']);
    });

    test('empty forwarder is a no-op', () async {
      final forwarder = AapForwarder();
      expect(forwarder.isEmpty, isTrue);
      await forwarder.forward(DmaConsent.from(
        advertising: false, analytics: false, purposes: const {}, gdprApplies: false));
    });
  });
}
