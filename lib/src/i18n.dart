/// Bundled default translations. Kept in sync with:
///   sdks/web/src/i18n.ts
///   apps/admin-api/app/banner/translations.py
///
/// Each value is a Map<field name, translated string> applied to the banner
/// copy via [localizeCopy]. Customers can also pass their own per-locale
/// overrides via `RemoteConfig.translations[locale]` (which take precedence).
library;

import 'app_config.dart';

const Map<String, Map<String, String>> defaultTranslations = {
  'en': {
    'title': 'We use cookies',
    'message': 'We use cookies to make this site work and improve your experience. You can accept all, reject non-essential, or customize your preferences.',
    'accept_text': 'Accept all',
    'reject_text': 'Reject all',
    'settings_text': 'Customize',
  },
  'de': {
    'title': 'Wir verwenden Cookies',
    'message': 'Wir verwenden Cookies, damit diese Seite funktioniert und Ihre Erfahrung verbessert wird. Sie können alle akzeptieren, nicht notwendige ablehnen oder Ihre Einstellungen anpassen.',
    'accept_text': 'Alle akzeptieren',
    'reject_text': 'Alle ablehnen',
    'settings_text': 'Anpassen',
  },
  'fr': {
    'title': 'Nous utilisons des cookies',
    'message': 'Nous utilisons des cookies pour faire fonctionner cette app et améliorer votre expérience. Vous pouvez tout accepter, refuser ce qui n\'est pas essentiel ou personnaliser vos préférences.',
    'accept_text': 'Tout accepter',
    'reject_text': 'Tout refuser',
    'settings_text': 'Personnaliser',
  },
  'es': {
    'title': 'Usamos cookies',
    'message': 'Usamos cookies para que esta aplicación funcione y mejorar tu experiencia. Puedes aceptar todas, rechazar las no esenciales o personalizar tus preferencias.',
    'accept_text': 'Aceptar todo',
    'reject_text': 'Rechazar todo',
    'settings_text': 'Personalizar',
  },
  'it': {
    'title': 'Utilizziamo i cookie',
    'message': 'Utilizziamo i cookie per far funzionare questa app e migliorare la tua esperienza. Puoi accettarli tutti, rifiutare quelli non essenziali o personalizzare le tue preferenze.',
    'accept_text': 'Accetta tutto',
    'reject_text': 'Rifiuta tutto',
    'settings_text': 'Personalizza',
  },
  'nl': {
    'title': 'We gebruiken cookies',
    'message': 'We gebruiken cookies om deze app te laten werken en uw ervaring te verbeteren. U kunt alles accepteren, niet-essentiële weigeren, of uw voorkeuren aanpassen.',
    'accept_text': 'Alles accepteren',
    'reject_text': 'Alles weigeren',
    'settings_text': 'Aanpassen',
  },
  'pt': {
    'title': 'Usamos cookies',
    'message': 'Usamos cookies para fazer este aplicativo funcionar e melhorar sua experiência. Você pode aceitar todos, recusar os não essenciais ou personalizar suas preferências.',
    'accept_text': 'Aceitar tudo',
    'reject_text': 'Recusar tudo',
    'settings_text': 'Personalizar',
  },
  'pl': {
    'title': 'Używamy plików cookie',
    'message': 'Używamy plików cookie, aby ta aplikacja działała i aby poprawić Twoje wrażenia. Możesz zaakceptować wszystkie, odrzucić nieistotne lub dostosować swoje preferencje.',
    'accept_text': 'Akceptuj wszystkie',
    'reject_text': 'Odrzuć wszystkie',
    'settings_text': 'Dostosuj',
  },
  'ja': {
    'title': 'Cookieの使用について',
    'message': '本アプリの動作および体験向上のためにCookieを使用しています。すべて受け入れる、必須以外を拒否する、または設定をカスタマイズすることができます。',
    'accept_text': 'すべて受け入れる',
    'reject_text': 'すべて拒否',
    'settings_text': 'カスタマイズ',
  },
  'ar': {
    'title': 'نستخدم ملفات تعريف الارتباط',
    'message': 'نستخدم ملفات تعريف الارتباط لتشغيل هذا التطبيق وتحسين تجربتك. يمكنك قبول الكل أو رفض غير الضرورية أو تخصيص تفضيلاتك.',
    'accept_text': 'قبول الكل',
    'reject_text': 'رفض الكل',
    'settings_text': 'تخصيص',
  },
};

/// Normalise a long code ('en-US', 'fr_CA') to its short form ('en', 'fr').
String normalizeLocale(String? locale) {
  if (locale == null || locale.isEmpty) return 'en';
  return locale.split(RegExp(r'[-_]')).first.toLowerCase();
}

/// Locales that render right-to-left.
const Set<String> rtlLocales = {'ar', 'he', 'fa', 'ur'};

bool isRtl(String? locale) => rtlLocales.contains(normalizeLocale(locale));

/// Localise [base] copy for [locale]: bundled translation first, then the
/// customer's per-locale overrides from remote config (which win).
AppBannerCopy localizeCopy(
  AppBannerCopy base,
  String? locale,
  Map<String, Map<String, dynamic>> customerTranslations,
) {
  final loc = normalizeLocale(locale);
  final bundled = defaultTranslations[loc] ?? const {};
  final custom = customerTranslations[loc] ?? const {};
  String pick(String key, String fallback) =>
      (custom[key] as String?) ?? bundled[key] ?? fallback;
  return AppBannerCopy(
    title: pick('title', base.title),
    message: pick('message', base.message),
    acceptAll: pick('accept_text', base.acceptAll),
    rejectAll: pick('reject_text', base.rejectAll),
    customize: pick('settings_text', base.customize),
    save: (custom['save_text'] as String?) ?? base.save,
    poweredBy: base.poweredBy,
  );
}
