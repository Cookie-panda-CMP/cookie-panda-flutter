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

## Your own banner (Enterprise)

On the Enterprise plan (feature `custom_banner`) your app can draw **layer 1**
of the consent UI itself. Cookie Panda keeps everything else: the config, the
locked legal text, the purposes, the vendor count, translations, the decision
logic (TC string, GPP, `IABTCF_*` keys, storage, consent record, `onChange`),
layer 2 (Customize and the vendor list) and the "Privacy choices" control.

```dart
CookiePandaScope(
  token: 'cp_your_app_token',
  apiBaseUrl: 'https://edge.cookiepanda.app',
  bannerBuilder: (context, content, actions) => MyConsentSheet(
    title: content.title,
    message: content.message,        // show in full
    purposes: content.purposes,      // TCF: show them
    vendorsText: content.vendorsText,
    onVendors: actions.showVendors,
    onReject: actions.rejectAll,     // as prominent as Accept all
    onAccept: actions.acceptAll,
    onCustomize: actions.customize,
    onClose: actions.close,
  ),
  child: const MyHomePage(),
);
```

How it works:

- The builder is used only when the loaded config says `custom_ui_allowed: true`
  (the plan includes `custom_banner` and it is not switched off in the
  dashboard). Otherwise, or when the config could not be loaded, the SDK shows
  its built-in banner and logs one warning: *custom banner needs the Enterprise
  plan (custom_banner) or was switched off in the dashboard; showing the
  standard banner*.
- If the builder **throws** when the SDK calls it, the SDK reports the error,
  shows its built-in banner and keeps it for the rest of the session. Flutter
  has no error boundary, so an exception thrown later inside your own widgets'
  `build` methods cannot be caught by the SDK: Flutter shows its usual error
  widget there. Test your banner.
- It covers the phone and the TV scope (`tv: true`); `content.isTv` tells you
  which. The SDK places your widget over the whole screen (above your app) and
  gives it a transparent `Material`, so draw your own scrim and layout. On TV
  the SDK moves D-pad focus into your banner when it appears; make every
  control focusable.
- `customize()` and `showVendors()` hide your layer 1 and open the SDK's own
  layer 2; its Back arrow (and the system Back / TV remote Back) returns to your
  layer 1.
- Decisions go through the same code as the built-in buttons. The consent
  record's user agent gets `; custom-ui` (e.g. `CookiePanda-Flutter/0.2 (ios;
  custom-ui)`) when the layer 1 the user saw was yours, including a decision
  made in layer 2 opened from it.
- No "Powered by Cookie Panda" is required on your layer 1.

`CustomBannerContent`:

| Field | Type | Meaning |
|---|---|---|
| `title` | `String` | Localized title. |
| `message` | `String` | The layer-1 notice. Under the TCF: the locked, certified disclosure with the vendor count filled in (the text the built-in banner shows). Outside the TCF: your dashboard message. Show it in full. |
| `tcf` | `bool` | The IAB TCF applies (EU / EEA / UK / CH). |
| `purposesLabel` | `String` | e.g. "Purposes". |
| `purposes` | `List<String>` | TCF only: the purpose and Stack names exactly as the built-in banner lists them (purpose 1 + Stack 42). Empty outside the TCF. |
| `specialFeaturesLabel` | `String` | e.g. "Special features". |
| `specialFeatures` | `List<String>` | TCF only: the special feature names. Empty otherwise. |
| `vendorCount` | `int?` | Disclosed vendors; `null` when unknown or outside the TCF. |
| `vendorsText` | `String?` | "See our 34 partners"; `null` when there is no vendor list. |
| `acceptText`, `rejectText`, `customizeText` | `String` | Localized button labels. |
| `showReject` | `bool` | Always `true` under the TCF. |
| `canCustomize` | `bool` | Always `true` on Flutter: phone and TV both have layer 2. |
| `reopened` | `bool` | Shown again from Privacy choices (a decision exists). |
| `isTv` | `bool` | The scope has `tv: true`. |
| `colors` | `CustomBannerColors` | `primary`, `primaryText`, `background`, `text` from the dashboard, resolved for the surface (light phone sheet, or the dark TV screen). |
| `locale` | `String` | Language code used, e.g. `en`. |
| `qr` | `CustomBannerQr?` | Always `null` on Flutter: the Flutter TV template has no "Choose on your phone" pairing. |

`CustomBannerActions`:

| Action | What it does |
|---|---|
| `acceptAll()` | Accept everything (same commit as the built-in button). |
| `rejectAll()` | Reject everything but strictly necessary. |
| `customize()` | Open the SDK's layer 2. Back returns to your layer 1. |
| `showVendors()` | Open layer 2 with the vendor list expanded. Does nothing (debug log) when `vendorsText` is `null`. |
| `close()` | The built-in Back / close: on the first show it is Reject all; reopened from Privacy choices it closes and keeps the stored decision. |

Actions do nothing once your layer 1 is gone, so a double tap never records two
decisions.

**Your banner must follow the rules.** The SDK cannot check what you draw, so
you, the publisher, are responsible for it:

- Show `message` in full, unchanged.
- Under the TCF (`tcf: true`) show the `purposes` (and `specialFeatures`) and a
  link to the vendor list (`vendorsText` → `showVendors()`).
- Accept all and Reject all equally prominent, on the same screen.
- Customize reachable from layer 1.
- Nothing pre-selected.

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
| `bannerBuilder` | `CustomBannerBuilder?` | — | Enterprise: draw layer 1 yourself. See [Your own banner](#your-own-banner-enterprise). |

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
default is the monochrome Cookie Panda house style (`#15171C` on white).
Templates: `mobile_sheet`, `mobile_fullscreen` (Customize), `tv_fullscreen`.

On TV (`tv: true`) the banner and the Customize screen use `colors.background`,
`colors.text`, `colors.primary` and `colors.primary_text`, and two TV settings
from `banner.behavior`:

- `tv_layout`: `card` (default; centered card on a dimmed app), `panel`
  (bottom edge), `drawer` (right side), `bar` (slim bottom strip; shown as the
  panel wherever the IAB TCF applies) or `full` (whole screen).
- `button_shape`: `pill` (default), `rounded` or `square`.

TV sizes follow the screen, so the same layout fits 1080p and 720p TVs at any
pixel ratio. D-pad: Left/Right along a row of buttons, Up/Down in a column (or
to scroll the notice), OK to choose.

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

- Customize shows one row per IAB purpose, the special features and the vendor
  list: a switch per vendor (off until chosen; "Allow all vendors" / "Allow no
  vendors") and a details page per vendor with every TCF disclosure and the
  vendor's device storage list (loaded from the edge, else from the vendor's
  own disclosure URL). On TV the links are QR codes; on the phone they open the
  system browser.
- On TV (`tv: true`), "Manage options" opens a TV-native Customize screen
  (`TvCustomizeTemplate`) in the banner colors and `behavior.button_shape`,
  driven by the remote: Up/Down move, Left/Right within a button row, OK
  switches, Back returns to layer 1. On a vendor row, Right moves to
  `Details ›` and OK opens the vendor's details page; Back returns to the row.
- No IFA (IDFA/AAID) collection or ATT prompt — the app owns the system prompts;
  the SDK owns consent. `subject_id` is a per-install UUID.
- Consent-only model (no legitimate-interest claims) → Reject-all is full parity.

## Local dev

```bash
cd sdks/flutter/cookie_panda/example
flutter run                                   # points at the OrbStack dev edge
flutter run -t lib/gallery.dart --dart-define=CP_VIEW=tv   # preview a template
```
