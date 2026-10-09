# cookie_panda

Cookie Panda consent management for Flutter — a drop-in IAB TCF v2.2 + Google
consent banner. Works on **iOS, Android, and Android TV** from one codebase.

- Spec-valid **TC string** + **Google Additional Consent (AC) string**, encoded
  **on-device** (verified byte-for-byte against the official `@iabtcf` decoder).
- Writes the standard **`IABTCF_*` keys** (unprefixed) so Google Mobile Ads,
  AppLovin, etc. read consent automatically.
- **IAB GPP v1.1** string (EU `tcfeuv2`, US `usnat` + state sections) built
  on-device, identical to the web SDK, written to the **`IABGPP_*` keys**.
- Native **templates**: mobile bottom sheet, full-screen preferences, and a
  10-foot **TV** layout with D-pad focus.
- Monochrome default theme, restyleable from the Cookie Panda designer.

## Install

```yaml
dependencies:
  cookie_panda: ^0.2.0
```

## Quick start (mobile)

Wrap your app once. That's the whole integration:

```dart
import 'package:cookie_panda/cookie_panda.dart';

MaterialApp(
  home: CookiePandaScope(
    token: 'cp_your_app_token',
    apiBaseUrl: 'https://edge.cookiepanda.app',
    onChange: (c) => debugPrint('analytics=${c.analytics} ads=${c.advertising}'),
    child: const MyHomePage(),
  ),
);
```

On first launch (or after consent is wiped) the banner overlays your app; an
already-decided user sees nothing.

## Android TV / CTV

Pass `tv: true` to render the 10-foot, remote-navigable layout instead of the
mobile sheet:

```dart
CookiePandaScope(
  token: 'cp_your_app_token',
  apiBaseUrl: 'https://edge.cookiepanda.app',
  tv: true,
  child: const MyTvHome(),
);
```

## What it does

1. Fetches your config from `GET /v1/config/{token}?platform=flutter` (banner
   copy, theme, jurisdiction, CMP id). Falls back to the monochrome default if
   offline.
2. In a TCF jurisdiction, fetches the **GVL** + the edge **ATP** list to disclose
   vendors and Google ad partners.
3. Renders the template → captures the user's purpose / special-feature /
   vendor / partner selection.
4. Builds the **TC string** + **Google AC string** on-device.
5. Writes the standard **`IABTCF_*` keys** to native storage
   (`SharedPreferencesAsync` → `NSUserDefaults` / `SharedPreferences`,
   **unprefixed**), and persists Cookie Panda's own consent record.
6. Builds the **GPP string** for the visitor's jurisdiction (EU → section 2,
   mirroring the TC string; US → 7 `usnat` plus the state's section, e.g.
   California → `7_8`; elsewhere → none) and writes the `IABGPP_*` keys next to
   the `IABTCF_*` ones. `CookiePandaStorage.clear()` removes them all.
7. `POST /v1/consents` with `app_token`, `tcf_string`, `gac_string`,
   `gpp_string`, `gpp_sid`, `categories`, and `source` (`mobile` / `ctv`).

### Keys written (TCF jurisdictions)

`IABTCF_CmpSdkID`, `IABTCF_CmpSdkVersion`, `IABTCF_PolicyVersion`,
`IABTCF_gdprApplies`, `IABTCF_PublisherCC`, `IABTCF_PurposeOneTreatment`,
`IABTCF_UseNonStandardStacks`, `IABTCF_TCString`, `IABTCF_AddtlConsent`,
`IABTCF_PurposeConsents`, `IABTCF_PurposeLegitimateInterests`,
`IABTCF_SpecialFeaturesOptIns`, `IABTCF_VendorConsents`,
`IABTCF_VendorLegitimateInterests`.

### Keys written (GPP)

| Key | Value |
|---|---|
| `IABGPP_HDR_Version` | `1` |
| `IABGPP_HDR_Sections` / `IABGPP_GppSID` | section ids, `_`-separated (e.g. `7_8`) |
| `IABGPP_HDR_GppString` | the full GPP string |
| `IABGPP_<id>_String` | each section's payload (e.g. `IABGPP_2_String`) |

## API

`CookiePandaScope`:

| Prop | Type | Default | Notes |
|------|------|---------|-------|
| `child` | `Widget` | required | Your app. |
| `token` | `String` | required | App token from the Cookie Panda admin. |
| `apiBaseUrl` | `String` | required | Edge base URL, e.g. `https://edge.cookiepanda.app`. |
| `tv` | `bool` | `false` | Render the TV (10-foot, D-pad) template. |
| `rememberDecision` | `bool` | `true` | Skip the banner if consent is already stored. |
| `locale` | `String?` | device locale | Force a short code, e.g. `'de'`. |
| `resurfaceControl` | `bool` | `true` | Float the "Privacy choices" control after a decision (TCF v2.2 #31/#32). |
| `onChange` | `ValueChanged<ConsentCategories>?` | — | Fired when the user decides. |

Read consent later with the same callback, or persisted state via the SDK on
next launch.

### Ad-request params

Same fields as the web SDK's `CookiePanda.getAdParams()`:

```dart
final p = await getAdParams();
// p.gdpr (0/1), p.gdprConsent, p.addtlConsent, p.gpp, p.gppSid (List<int>)
```

## Resurfacing the CMP (TCF v2.2 policy checks #31 / #32)

Users must be able to withdraw consent as easily as they gave it. Once a
decision exists the SDK floats a monochrome **"Privacy choices"** chip (a
focusable button on TV) that re-opens layer 1. Turn it off with
`resurfaceControl: false` and drive it from your own settings screen instead:

```dart
TextButton(
  onPressed: CookiePandaPreferences.open,
  child: const Text('Privacy choices'),
)
```

`CookiePandaPreferences.open()` re-opens the consent UI on every mounted
`CookiePandaScope`. It does **not** wipe the stored decision — the previous
choice stays in force until the user commits a new one. The banner's own
layer-1 "See our N vendors" link (policy check #6) opens layer 2 with the vendor
list expanded; the count comes from the live GVL, never a hardcoded figure.

## Localization

Banner copy ships in 10 languages (`en de fr es it nl pt pl ja ar`), selected by
the device locale (or the `locale` override). Customer per-locale overrides from
the designer take precedence, and RTL locales (e.g. Arabic) render
right-to-left automatically.

## Theming & templates

Theme (colors, logo, copy) and the chosen template come from the **remote config
you publish in the Cookie Panda designer** — no app rebuild to restyle. The
default is the monochrome Cookie Panda house style (`#15171C` on white,
inverted on TV). Templates: `mobile_sheet`, `mobile_fullscreen` (Customize),
`tv_fullscreen`.

## Platform support

| Platform | Status |
|----------|--------|
| iOS | ✅ validated on simulator (keys persist unprefixed) |
| Android / Android TV | ✅ one codebase, TV layout via `tv: true` |
| tvOS | Flutter target works; treat as beta |
| Roku | separate SDK (not Flutter) |

## Verify

```bash
flutter test                                   # encoder parity + consent engine + widget flow
flutter test integration_test/iabtcf_keys_test.dart -d <device>   # on-device IABTCF_* keys
```

## Current limitations

- Mobile Customize shows **purpose groups** (Storage / Ads / Analytics) + special
  features; a full per-vendor toggle list (like the web SDK) is on the roadmap.
- TV uses the mobile Customize screen for "Manage options" (a TV-native
  preferences screen is planned).
- No IFA (IDFA/AAID) collection or ATT prompt — the app owns the system prompts;
  the SDK owns consent. `subject_id` is a per-install UUID.
- Consent-only model (no legitimate-interest claims) → Reject-all is full parity.

## Local dev

```bash
cd sdks/flutter/cookie_panda/example
flutter run                                   # points at the OrbStack dev edge
flutter run -t lib/gallery.dart --dart-define=CP_VIEW=tv   # preview a template
```
