# Changelog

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
