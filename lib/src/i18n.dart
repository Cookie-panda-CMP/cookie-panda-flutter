/// Bundled default translations. Kept in sync with:
///   sdks/web/src/i18n.ts
///   sdks/ios/CookiePanda/Sources/CookiePanda/Translations.swift
///   apps/admin-api/app/banner/translations.py
///
/// Each value is a Map<field name, translated string> applied to the banner
/// copy via [localizeCopy]. Customers can also pass their own per-locale
/// overrides via `RemoteConfig.translations[locale]` (which take precedence).
///
/// ## Layer-1 disclosure copy (TCF v2.2 policy checks #3/4/5/7/8/9/12)
///
/// `message` is not marketing copy — it is the first-layer legal disclosure the
/// IAB requires, and it must cover all seven items: storage of / access to
/// information ON the device (cookies, device identifiers, IP address); that
/// personal data is processed by the publisher AND third-party vendors; an
/// example of that data (browsing data, unique identifiers); the purposes,
/// pointing at the full standard list under Customize; the scope of consent
/// ("this app only"); the right to withdraw and how; and the number of
/// third-party vendors.
///
/// `{vendors}` is substituted at render time with the count of *disclosed* GVL
/// vendors — never a hardcoded figure. The clause that mentions it is wrapped
/// in `[[ … ]]` so it can be dropped while the count is unknown rather than
/// printing "0". See [renderDisclosure].
library;

import 'app_config.dart';

const Map<String, Map<String, String>> defaultTranslations = {
  'en': {
    'title': 'We use cookies',
    'message':
        'We and our [[{vendors} ]]third-party vendors store and/or access information on your device — such as cookies, device identifiers and IP address — and process personal data (for example browsing data and unique identifiers). Your choice applies to this app only. You can withdraw or change your consent at any time, as easily as you gave it, from Privacy choices.',
    'accept_text': 'Accept all',
    'reject_text': 'Reject all',
    'settings_text': 'Customize',
    'vendors_text': 'See our [[{vendors} ]]vendors',
    'privacy_text': 'Privacy choices',
    'purposes_label': 'Purposes',
    'special_features_label': 'Special features',
  },
  'de': {
    'title': 'Wir verwenden Cookies',
    'message':
        'Wir und unsere [[{vendors} ]]Drittanbieter speichern Informationen auf Ihrem Gerät und/oder greifen darauf zu – etwa Cookies, Gerätekennungen und Ihre IP-Adresse – und verarbeiten personenbezogene Daten (zum Beispiel Nutzungsdaten und eindeutige Kennungen). Ihre Entscheidung gilt nur für diese App. Sie können Ihre Einwilligung jederzeit widerrufen oder ändern – so einfach, wie Sie sie erteilt haben – über „Datenschutzeinstellungen“.',
    'accept_text': 'Alle akzeptieren',
    'reject_text': 'Alle ablehnen',
    'settings_text': 'Anpassen',
    'vendors_text': 'Unsere [[{vendors} ]]Anbieter ansehen',
    'privacy_text': 'Datenschutzeinstellungen',
    'purposes_label': 'Zwecke',
    'special_features_label': 'Besondere Funktionen',
  },
  'fr': {
    'title': 'Nous utilisons des cookies',
    'message':
        "Nous et nos [[{vendors} ]]fournisseurs tiers stockons des informations sur votre appareil et/ou y accédons — cookies, identifiants d'appareil et adresse IP — et traitons des données personnelles (par exemple des données de navigation et des identifiants uniques). Votre choix ne s'applique qu'à cette application. Vous pouvez retirer ou modifier votre consentement à tout moment, aussi facilement que vous l'avez donné, depuis « Choix de confidentialité ».",
    'accept_text': 'Tout accepter',
    'reject_text': 'Tout refuser',
    'settings_text': 'Personnaliser',
    'vendors_text': 'Voir nos [[{vendors} ]]fournisseurs',
    'privacy_text': 'Choix de confidentialité',
    'purposes_label': 'Finalités',
    'special_features_label': 'Fonctionnalités spéciales',
  },
  'es': {
    'title': 'Usamos cookies',
    'message':
        'Nosotros y nuestros [[{vendors} ]]proveedores externos almacenamos información en tu dispositivo o accedemos a ella —como cookies, identificadores del dispositivo y la dirección IP— y tratamos datos personales (por ejemplo, datos de navegación e identificadores únicos). Tu elección se aplica solo a esta aplicación. Puedes retirar o cambiar tu consentimiento en cualquier momento, con la misma facilidad con la que lo diste, desde «Opciones de privacidad».',
    'accept_text': 'Aceptar todo',
    'reject_text': 'Rechazar todo',
    'settings_text': 'Personalizar',
    'vendors_text': 'Ver nuestros [[{vendors} ]]proveedores',
    'privacy_text': 'Opciones de privacidad',
    'purposes_label': 'Finalidades',
    'special_features_label': 'Funciones especiales',
  },
  'it': {
    'title': 'Utilizziamo i cookie',
    'message':
        'Noi e i nostri [[{vendors} ]]fornitori terzi archiviamo informazioni sul tuo dispositivo e/o vi accediamo — come cookie, identificativi del dispositivo e indirizzo IP — e trattiamo dati personali (ad esempio dati di navigazione e identificativi univoci). La tua scelta vale solo per questa app. Puoi revocare o modificare il consenso in qualsiasi momento, con la stessa facilità con cui lo hai prestato, da «Scelte sulla privacy».',
    'accept_text': 'Accetta tutto',
    'reject_text': 'Rifiuta tutto',
    'settings_text': 'Personalizza',
    'vendors_text': 'Vedi i nostri [[{vendors} ]]fornitori',
    'privacy_text': 'Scelte sulla privacy',
    'purposes_label': 'Finalità',
    'special_features_label': 'Funzionalità speciali',
  },
  'nl': {
    'title': 'We gebruiken cookies',
    'message':
        "Wij en onze [[{vendors} ]]externe leveranciers slaan informatie op uw apparaat op en/of hebben er toegang toe — zoals cookies, apparaat-ID's en uw IP-adres — en verwerken persoonsgegevens (bijvoorbeeld surfgedrag en unieke identificatiegegevens). Uw keuze geldt alleen voor deze app. U kunt uw toestemming op elk moment intrekken of wijzigen, net zo eenvoudig als u die hebt gegeven, via 'Privacykeuzes'.",
    'accept_text': 'Alles accepteren',
    'reject_text': 'Alles weigeren',
    'settings_text': 'Aanpassen',
    'vendors_text': 'Bekijk onze [[{vendors} ]]leveranciers',
    'privacy_text': 'Privacykeuzes',
    'purposes_label': 'Doeleinden',
    'special_features_label': 'Speciale functies',
  },
  'pt': {
    'title': 'Usamos cookies',
    'message':
        'Nós e nossos [[{vendors} ]]fornecedores terceiros armazenamos informações no seu dispositivo e/ou acessamos essas informações — como cookies, identificadores de dispositivo e endereço IP — e tratamos dados pessoais (por exemplo, dados de navegação e identificadores únicos). Sua escolha vale somente para este aplicativo. Você pode retirar ou alterar seu consentimento a qualquer momento, com a mesma facilidade com que o deu, em «Opções de privacidade».',
    'accept_text': 'Aceitar tudo',
    'reject_text': 'Recusar tudo',
    'settings_text': 'Personalizar',
    'vendors_text': 'Ver nossos [[{vendors} ]]fornecedores',
    'privacy_text': 'Opções de privacidade',
    'purposes_label': 'Finalidades',
    'special_features_label': 'Funcionalidades especiais',
  },
  'pl': {
    'title': 'Używamy plików cookie',
    'message':
        'My i nasi [[{vendors} ]]zewnętrzni dostawcy przechowujemy informacje na Twoim urządzeniu lub uzyskujemy do nich dostęp — takie jak pliki cookie, identyfikatory urządzenia i adres IP — oraz przetwarzamy dane osobowe (na przykład dane o przeglądaniu i unikalne identyfikatory). Twój wybór dotyczy wyłącznie tej aplikacji. W każdej chwili możesz wycofać lub zmienić zgodę — równie łatwo, jak jej udzielono — w sekcji „Wybory dotyczące prywatności”.',
    'accept_text': 'Akceptuj wszystkie',
    'reject_text': 'Odrzuć wszystkie',
    'settings_text': 'Dostosuj',
    'vendors_text': 'Zobacz naszych [[{vendors} ]]dostawców',
    'privacy_text': 'Wybory dotyczące prywatności',
    'purposes_label': 'Cele',
    'special_features_label': 'Funkcje specjalne',
  },
  'ja': {
    'title': 'Cookieの使用について',
    'message':
        '当社および第三者ベンダー[[（{vendors}社）]]は、Cookie・端末識別子・IPアドレスなどの情報をお客様の端末に保存し、または端末上の情報にアクセスし、以下の目的のために個人データ（例：閲覧データ、固有識別子）を処理します。お客様の選択は本アプリにのみ適用されます。同意はいつでも、与えたときと同じ簡単さで「プライバシーの選択」から撤回または変更できます。',
    'accept_text': 'すべて受け入れる',
    'reject_text': 'すべて拒否',
    'settings_text': 'カスタマイズ',
    'vendors_text': '第三者ベンダー[[（{vendors}社）]]を見る',
    'privacy_text': 'プライバシーの選択',
    'purposes_label': '目的',
    'special_features_label': '特別な機能',
  },
  'ar': {
    'title': 'نستخدم ملفات تعريف الارتباط',
    'message':
        'نقوم نحن وموردونا الخارجيون[[ البالغ عددهم {vendors}]] بتخزين معلومات على جهازك و/أو الوصول إليها — مثل ملفات تعريف الارتباط ومعرّفات الجهاز وعنوان IP — ومعالجة بيانات شخصية (مثل بيانات التصفح والمعرّفات الفريدة). ينطبق اختيارك على هذا التطبيق فقط. يمكنك سحب موافقتك أو تغييرها في أي وقت، بنفس سهولة منحها، من «خيارات الخصوصية».',
    'accept_text': 'قبول الكل',
    'reject_text': 'رفض الكل',
    'settings_text': 'تخصيص',
    'vendors_text': 'عرض موردينا[[ البالغ عددهم {vendors}]]',
    'privacy_text': 'خيارات الخصوصية',
    'purposes_label': 'الأغراض',
    'special_features_label': 'الميزات الخاصة',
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

/// Substitute the live disclosed-vendor count into a layer-1 template.
///
/// `{vendors}` becomes the count. `[[ … ]]` marks the span that only makes
/// sense once the count is known: with an unknown count (GVL still loading, or
/// the fetch failed) the whole span is removed, so the banner never claims "0
/// vendors" or leaves a dangling number. Copy with neither marker — a customer
/// override, say — passes through untouched.
String renderDisclosure(String template, int? vendorCount) {
  String out;
  if (vendorCount != null && vendorCount > 0) {
    out = template
        .replaceAll('[[', '')
        .replaceAll(']]', '')
        .replaceAll('{vendors}', '$vendorCount');
  } else {
    out = _stripOptionalSpans(template).replaceAll('{vendors}', '');
  }
  return out.replaceAll('  ', ' ');
}

String _stripOptionalSpans(String s) {
  final out = StringBuffer();
  var i = 0;
  while (i < s.length) {
    final open = s.indexOf('[[', i);
    if (open < 0) {
      out.write(s.substring(i));
      break;
    }
    out.write(s.substring(i, open));
    final close = s.indexOf(']]', open + 2);
    // Unbalanced marker — keep the remainder verbatim.
    if (close < 0) {
      out.write(s.substring(open + 2));
      break;
    }
    i = close + 2;
  }
  return out.toString();
}

/// Localise [base] copy for [locale]: bundled translation first, then the
/// customer's per-locale overrides from remote config (which win).
/// Merge bundled + customer translations into the copy actually rendered.
///
/// [lockDisclosure] is set whenever TCF applies. The customer MAY write their own
/// layer-1 disclosure — they need to, to translate it and match their voice. What
/// they may not do is drop one of its seven mandatory items (checks
/// #3/#4/#5/#8/#9/#12), so the admin API validates the wording element by element
/// and refuses to store copy missing any of them.
///
/// This is the belt to that braces: settings saved before those rules existed are
/// still out there. `{vendors}` is the machine-checkable marker of a real
/// disclosure — the validator requires it (a hardcoded number goes stale, check
/// #12) and the old marketing defaults never had it. No marker under TCF means
/// the copy predates validation, so we keep our own compliant wording.
AppBannerCopy localizeCopy(
  AppBannerCopy base,
  String? locale,
  Map<String, Map<String, dynamic>> customerTranslations, {
  bool lockDisclosure = false,
}) {
  final loc = normalizeLocale(locale);
  final bundled = defaultTranslations[loc] ?? const {};
  final custom = customerTranslations[loc] ?? const {};
  String pick(String key, String fallback) =>
      (custom[key] as String?) ?? bundled[key] ?? fallback;
  // Accept the customer's disclosure only when it carries the {vendors} marker.
  String pickDisclosure(String key, String fallback) {
    final custom0 = custom[key] as String?;
    if (custom0 != null && custom0.contains('{vendors}')) return custom0;
    return bundled[key] ?? fallback;
  }
  return AppBannerCopy(
    title: pick('title', base.title),
    message: lockDisclosure
        ? pickDisclosure('message', base.message)
        : pick('message', base.message),
    acceptAll: pick('accept_text', base.acceptAll),
    rejectAll: pick('reject_text', base.rejectAll),
    customize: pick('settings_text', base.customize),
    save: (custom['save_text'] as String?) ?? base.save,
    poweredBy: base.poweredBy,
    vendors: pick('vendors_text', base.vendors),
    privacyChoices: pick('privacy_text', base.privacyChoices),
    // Section labels for the generated layer-1 purpose sentence. These ARE the
    // customer's to translate — they are our words, not the GVL's.
    purposesLabel: pick('purposes_label', base.purposesLabel),
    specialFeaturesLabel:
        pick('special_features_label', base.specialFeaturesLabel),
  );
}
