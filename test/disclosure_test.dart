import 'package:cookie_panda/cookie_panda.dart';
import 'package:cookie_panda/src/i18n.dart';
import 'package:flutter_test/flutter_test.dart';

/// TCF v2.2 layer-1 disclosure (policy checks #3/4/5/7/8/9/12), the
/// vendor-count interpolation behind it (#12), the layer-1 vendor link (#6),
/// the consent-only legitimate-interest statement (#18/#22/#23/#26) and the
/// resurface control defaults (#31/#32).
void main() {
  final en = defaultTranslations['en']!['message']!;

  test('English layer-1 copy covers all seven disclosures', () {
    // 1. storage of / access to information on the device, with examples
    expect(en, contains('store and/or access information on your device'));
    expect(en, contains('cookies'));
    expect(en, contains('device identifiers'));
    expect(en, contains('IP address'));
    // 2. personal data processed by the publisher AND third parties
    expect(en, contains('We and our'));
    expect(en, contains('third-party vendors'));
    expect(en, contains('process personal data'));
    // 3. an example of that personal data
    expect(en, contains('browsing data'));
    expect(en, contains('unique identifiers'));
    // 4. purposes, pointing at the standard list
    expect(en, contains('under Customize'));
    expect(en, contains('personalised advertising'));
    expect(en, contains('measurement'));
    // 5. scope — service-specific
    expect(en, contains('applies to this app only'));
    // 6. withdrawal right + how
    expect(en, contains('withdraw'));
    expect(en, contains('as easily as you gave it'));
    expect(en, contains('Privacy choices'));
    // 7. vendor count placeholder
    expect(en, contains('{vendors}'));
  });

  test('the const default and the en translation stay identical', () {
    expect(const AppBannerCopy().message, en);
    expect(layerOneDisclosure, en);
  });

  test('every bundled locale ships the disclosure keys', () {
    for (final entry in defaultTranslations.entries) {
      final t = entry.value;
      expect(t['message'], isNotNull, reason: '${entry.key} message');
      expect(t['vendors_text'], isNotNull, reason: '${entry.key} vendors_text');
      expect(t['privacy_text'], isNotNull, reason: '${entry.key} privacy_text');
      expect(t['message'], contains('{vendors}'), reason: entry.key);
      // The optional count span must be balanced or it can't be dropped.
      expect(
        '[['.allMatches(t['message']!).length,
        ']]'.allMatches(t['message']!).length,
        reason: '${entry.key} has unbalanced [[ ]] markers',
      );
    }
    expect(defaultTranslations.keys.length, greaterThanOrEqualTo(10));
  });

  test('render substitutes the live vendor count', () {
    final out = renderDisclosure(en, 12);
    expect(out, contains('our 12 third-party vendors'));
    expect(out, isNot(contains('{vendors}')));
    expect(out, isNot(contains('[[')));
    expect(out, isNot(contains(']]')));
  });

  test('render drops the count clause when the GVL has not landed', () {
    for (final unknown in <int?>[null, 0]) {
      final out = renderDisclosure(en, unknown);
      expect(out, contains('We and our third-party vendors store'));
      expect(out, isNot(contains('0 third-party')));
      expect(out, isNot(contains('{vendors}')));
      expect(out, isNot(contains('[[')));
    }
  });

  test('customer copy without markers passes through unchanged', () {
    const custom = 'Our own message, no tokens at all.';
    expect(renderDisclosure(custom, 12), custom);
    expect(renderDisclosure(custom, null), custom);
  });

  test('vendor link label uses the same interpolation', () {
    const label = 'See our [[{vendors} ]]vendors';
    expect(const AppBannerCopy().vendors, label);
    expect(renderDisclosure(label, 12), 'See our 12 vendors');
    expect(renderDisclosure(label, null), 'See our vendors');
  });

  test('legitimate-interest statement is accurate', () {
    expect(legitimateInterestStatement,
        contains('No processing here relies on legitimate interest'));
    expect(legitimateInterestStatement, contains('object to'));
    // Must not claim vendors never declare LI — the GVL says they can.
    expect(legitimateInterestStatement, contains('we do not act on them'));
  });

  test('resurface control is on by default', () {
    expect(const AppBannerConfig().showResurfaceControl, isTrue);
    expect(const AppBannerCopy().privacyChoices, 'Privacy choices');
  });

  test('CookiePandaPreferences.open bumps the notifier', () {
    final before = CookiePandaPreferences.requests.value;
    CookiePandaPreferences.open();
    expect(CookiePandaPreferences.requests.value, before + 1);
  });
}
