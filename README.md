# cookie_panda

Cookie Panda consent banner for Flutter. Drop-in. Three lines.

Works on **iOS, Android, and Android TV** out of the box. (tvOS / Roku / Smart TV are separate SDKs.)

## Install

```yaml
dependencies:
  cookie_panda: ^0.1.0
```

## Use

```dart
import 'package:cookie_panda/cookie_panda.dart';

MaterialApp(
  home: CookiePandaScope(
    token: 'cp_xxx_your_website_token',
    apiBaseUrl: 'https://edge.cookiepanda.example.com',
    child: const MyHomePage(),
  ),
);
```

That's the whole integration. The SDK:

1. Detects the device locale (`PlatformDispatcher.instance.locale`).
2. Checks `shared_preferences` for a stored consent. If present, the banner stays hidden.
3. Otherwise fetches your remote banner config from `GET /v1/config/{token}`, layers built-in translations (10 languages) and your customer-supplied per-locale overrides, then renders.
4. On the user's choice: stores categories + IAB TCF keys (`IABTCF_CmpSdkID`, `IABTCF_TCString`, `IABTCF_PurposeConsents`, etc.) in `shared_preferences` so ad SDKs (Google Mobile Ads, AppLovin, AdMob, ...) pick them up, then `POST /v1/consents` to your edge service.

## API

| Prop | Type | Default | Notes |
|------|------|---------|-------|
| `token` | `String` | required | Website token from the admin. |
| `apiBaseUrl` | `String` | required | Base URL of the edge service. |
| `locale` | `String?` | device locale | Force a BCP-47 short code (e.g. `'de'`). |
| `rememberDecision` | `bool` | `true` | Skip the banner if consent already stored. |
| `respectGpc` | `bool` | `true` | Reserved for future mobile-GPC standards. |
| `onChange` | `ValueChanged<ConsentCategories>?` | — | Called whenever the user updates consent. |

## Layouts

The banner layout (`bottom-bar`, `top-bar`, `modal`, `corner`) comes from the **remote config you saved in the Cookie Panda designer**, not from the SDK call site. Change the layout in the admin → next app launch reflects it (cached ~60s at the edge).

## Languages built in

`en`, `de`, `fr`, `es`, `it`, `nl`, `pt`, `pl`, `ja`, `ar`. Anything outside this list falls back to English. Override per-locale from the designer (`copy.translations[locale] = { title: "...", ... }`).

## Known limitations (v0.1)

- **`shared_preferences` prefixes keys with `flutter.` on some platforms.** Some ad SDKs that strictly expect unprefixed `IABTCF_*` keys won't see them yet. v0.2 ships a platform-channel writer that uses raw `NSUserDefaults` / `SharedPreferences` to bypass the prefix.
- **No IFA collection.** `subject_id` is a random UUID per device install. IDFA (iOS) + AAID (Android) detection lands in v0.2.
- **No ATT / Privacy Sandbox prompt.** Customers handle the system-level prompts; the SDK only handles the cookie/consent banner.
- **TC string is a stub.** The full client-side encoder (matching `sdks/web/src/tcf/encoder.ts`) is being ported in v0.2.
- **Single banner only.** A "Customize" view with per-category toggles ships in v0.2.

## Roadmap

- v0.1 — banner, layouts, i18n (10 langs), shared_preferences storage, edge-go API
- v0.2 — full TCF v2.2 client encoder + platform-channel IAB key writer (unprefixed) + Customize view + IDFA/AAID
- v0.3 — IAB GPP (USNAT, USCA, …) for CTV / US apps
- v0.4 — Per-vendor consent UI (sources from the workspace's vendor pick list)
- v0.5 — Android TV remote-friendly large-button layout

## Local test against your dev stack

If you're running the Cookie Panda OrbStack dev environment:

```bash
cd sdks/flutter/cookie_panda/example
flutter pub get
flutter run
```

The example points at `http://edge-go.cookie-panda.orb.local` and uses the seeded `cp_test_token_local` website token.
