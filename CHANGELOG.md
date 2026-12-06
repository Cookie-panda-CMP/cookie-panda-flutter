# Changelog

## 0.4.9

- **Per-vendor consent.** A switch per vendor (off until chosen) on the phone
  and TV vendor lists, "Allow all vendors" / "Allow no vendors", and the same
  switch on each vendor's details page. Save sends exactly the switched-on
  vendors to the TC string's `vendorConsents` (before: every vendor as soon as
  any ad or analytics purpose was on). Accept all = every disclosed vendor, as
  before. In consent-li mode each LI vendor also gets an object switch.
- **Vendor details page** (TV: full screen with QR cards; phone: a full screen
  with links that open the browser): consent and legitimate-interest purposes
  (real IAB ids), special purposes, features, special features, storage
  (cookie age, retention, refresh, other storage, per-purpose retention), data
  categories, privacy policy, legitimate-interest claim, and the vendor's
  device storage list, loaded lazily from the edge
  (`/v1/vendor-storage/{id}.js`), else the vendor's own disclosure URL.
- **Cleaner vendor list:** initials, name and a one-line summary per vendor
  (`7 purposes · cookies up to 13 months · keeps data 13 months`); the old
  disclosure text block moved to the details page. TV remote: Right →
  `Details ›`, OK opens it, Back returns to the row.
- New dependency `url_launcher`. See `changelog/0.4.9.md`.

## 0.4.8

- **TV opens on Accept all** (`TvSettings.initialFocus` default `accept`, was `manage`), and a custom TV banner gets the TV colors (`background` / `text`, not the `_dark` ones).
- **Customize on the TV matches the new banner.** With `tv: true`, layer 2 is
  now a 10-foot screen (`TvCustomizeTemplate`) instead of the phone screen
  stretched onto the TV: the publisher's colors, `behavior.button_shape`
  (pill, rounded, square), large type, switches, focused rows with a ring, and
  D-pad focus (Up/Down between items, Left/Right in button rows, OK switches,
  Back returns to layer 1). Same content, order, defaults and save path. The
  phone Customize is unchanged.
- **The TV banner (layer 1) is design "B"**, like the other TV SDKs: the
  banner colors, `behavior.tv_layout` (card, panel, drawer, bar, full; the bar
  becomes the panel under the IAB TCF) and `behavior.button_shape`. It now fits
  a 1080p Android TV at DPR 2 (960×540 logical px); the old button row
  overflowed there. New `TvLayout` enum and `AppBannerConfig.tvLayout`.
- `colors.primary_text` from the config is now honored (it was ignored).

## 0.4.7

- **Your own banner (Enterprise).** New `CookiePandaScope.bannerBuilder` lets an
  Enterprise app (feature `custom_banner`, `custom_ui_allowed` in the config)
  draw layer 1 itself from a `CustomBannerContent` and `CustomBannerActions`.
  Cookie Panda keeps the legal text, the decision logic and layer 2. Layer 2
  now has a Back arrow, and system Back returns to layer 1.
- **A calmer first screen.** The purposes and special features now sit as a
  bulleted list in a light-tinted box under the notice (purpose 1 + Stack 42),
  instead of a run-on "Purposes: …" sentence. On the phone sheet, Reject all and
  Accept all sit side by side at the same size, with Customize under them.
- **A shorter default notice** in all 10 languages: "We and our N partners store
  and access information on your device … You can change or withdraw it anytime
  in Privacy choices." The vendor link reads "See our N partners". Your own
  dashboard text still wins.

## 0.4.6

- **An empty vendor list means no vendors.** An app whose vendor list in the
  dashboard is empty no longer discloses, lists or records consent for every
  vendor in the IAB Global Vendor List. Vendors only come from the app's own list.
- `meta` is now a declared dependency (it was imported without one).

## 0.4.5

- **IAB GPP (#39).** GPP v1.1 string built on-device (`lib/src/gpp.dart`, a 1:1
  port of the web encoder), `IABGPP_*` keys written next to `IABTCF_*`,
  `gpp_string` + `gpp_sid` on the consent POST, and a new `getAdParams()`.
  Tested against the shared IAB-generated vectors (`sdks/gpp-test-vectors.json`)
  and through the real `CookiePandaScope` flow (EU accept, US-California reject).

## 0.3.4

TCF v2.2 policy pass for the IAB "Compliance Form For Non-Web CMPs".

- **Layer-1 disclosure copy** rewritten in all 10 bundled languages (policy
  checks #3/4/5/7/8/9/12): device storage/access, publisher **and** third-party
  processing, a data example, the purposes (pointing at Customize), the
  service-specific scope, the withdrawal right, and the vendor count.
- The vendor count is **interpolated from the live GVL** via `renderDisclosure`
  (`{vendors}` inside a `[[ … ]]` optional span) — never hardcoded, and the
  clause is dropped rather than showing "0" while the GVL loads.
- **Direct layer-1 link to the vendor list** (#6): "See our N vendors" opens the
  Customize screen with the vendor disclosures already expanded. Also on the TV
  template as a focusable button.
- **Explicit legitimate-interest statement** in Customize (#18/#22/#23/#26) —
  Cookie Panda is consent-only and now says so.
- **Resurface control** (#31/#32): a floating "Privacy choices" chip (focusable
  button on TV) once a decision exists, plus the public
  `CookiePandaPreferences.open()` for host settings screens. Disable with
  `resurfaceControl: false`.
- The TV template now shows the full layer-1 disclosure instead of a short
  CTV-only string.

## 0.2.0

- **Real on-device IAB TCF v2.2 TC string + Google AC string** — Dart port of the
  web encoder, verified byte-for-byte against the official `@iabtcf` decoder.
- **Unprefixed `IABTCF_*` keys** written via `SharedPreferencesAsync` (the legacy
  `flutter.` prefix made them invisible to ad SDKs). Validated on an iOS simulator.
- **Native templates**: mobile bottom sheet, full-screen Customize (purpose
  groups + special-features-off-by-default + vendor/partner links), and a TV
  10-foot layout with D-pad focus (`tv: true`).
- **GVL + ATP fetch** → real vendor consent + populated Google AC string.
- Monochrome default theme; theme/copy/template come from remote config.
- **Localization**: banner copy in 10 bundled languages by device locale (or
  `locale:` override) + customer per-locale overrides + RTL support.
- `CookiePandaScope` reworked: `tv` flag added; `locale`/`respectGpc` removed
  (locale auto-detected). Posts `gac_string` + `source: mobile/ctv`.
- Removed the legacy stub banner widget.

## 0.1.0

- Initial scaffold: banner, layouts, i18n, `shared_preferences` storage,
  edge-go config + consent API (stubbed TC string).
