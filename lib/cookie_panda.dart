/// Cookie Panda — Flutter SDK.
///
/// Drop-in consent banner for Flutter apps (iOS, Android, Android TV). Renders
/// the native templates, builds a spec-valid IAB TCF v2.2 TC string + Google AC
/// string on-device, writes the standard `IABTCF_*` keys (so ad SDKs read
/// consent), and posts the record to the Cookie Panda edge.
///
/// ```dart
/// MaterialApp(
///   home: CookiePandaScope(
///     token: 'cp_xxx',
///     apiBaseUrl: 'https://edge.cookiepanda.app',
///     child: const MyHomePage(),
///   ),
/// );
/// ```
library;

import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import 'src/aap/aap_forwarder.dart';
import 'src/aap/dma_consent.dart';
import 'src/api.dart';
import 'src/app_config.dart';
import 'src/consent.dart';
import 'src/custom_banner.dart';
import 'src/gvl_atp.dart';
import 'src/i18n.dart';
import 'src/gpp.dart';
import 'src/inapp_keys.dart';
import 'src/storage.dart';
import 'src/templates.dart';
import 'src/types.dart';

export 'src/inapp_keys.dart' show iabPrefsOptions;
export 'src/gpp.dart' show getAdParams, CookiePandaAdParams, buildGppString, GppOutput;
export 'src/types.dart' show ConsentCategories;
export 'src/app_config.dart';
export 'src/gvl_atp.dart' show Gvl, GvlVendor;
export 'src/vendor_storage.dart';
export 'src/templates.dart';
export 'src/consent.dart'
    show TcfSelection, ConsentStrings, buildConsentStrings;
export 'src/aap/dma_consent.dart' show DmaConsent;
export 'src/custom_banner.dart'
    show
        CustomBannerBuilder,
        CustomBannerContent,
        CustomBannerActions,
        CustomBannerColors,
        CustomBannerQr;
export 'src/aap/aap_forwarder.dart'
    show AapAdapter, FunctionAapAdapter, AapForwarder;

enum _Stage { loading, firstSurface, customize, hidden }

/// Public re-show entry point (TCF v2.2 policy checks #31/#32 — withdrawal must
/// be as easy as consent). Call it from your own settings screen:
///
/// ```dart
/// TextButton(
///   onPressed: CookiePandaPreferences.open,
///   child: const Text('Privacy choices'),
/// )
/// ```
///
/// Every mounted [CookiePandaScope] re-opens its consent UI. The SDK also
/// renders a floating control that calls this for you — pass
/// `resurfaceControl: false` to the scope to rely only on your own entry point.
class CookiePandaPreferences {
  CookiePandaPreferences._();

  /// Bumped on every [open] call; scopes listen and re-show.
  static final ValueNotifier<int> requests = ValueNotifier<int>(0);

  static void open() => requests.value++;
}

/// Wraps your app. Shows the consent banner on first launch (or after wiping
/// stored consent) and overlays it on top of [child]; already-decided visitors
/// see nothing.
class CookiePandaScope extends StatefulWidget {
  final Widget child;

  /// Website / app token from the Cookie Panda admin.
  final String token;

  /// Edge API base URL (e.g. "https://edge.cookiepanda.app").
  final String apiBaseUrl;

  /// Render the TV (10-foot, D-pad) template instead of the mobile sheet.
  /// Set true on Android TV / CTV builds.
  final bool tv;

  /// Skip the banner if a previous decision is stored. Default: true.
  final bool rememberDecision;

  /// Force a BCP-47 short code (e.g. `'de'`). Defaults to the device locale.
  final String? locale;

  /// Called whenever the user updates consent.
  final ValueChanged<ConsentCategories>? onChange;

  /// App Attribution Partner adapters. Each one forwards the user's consent to
  /// a measurement/attribution SDK (AppsFlyer, Adjust, Singular, Firebase, …)
  /// on first decision and on every change. See [FunctionAapAdapter].
  final List<AapAdapter> aapAdapters;

  /// Inject an API client (tests).
  final CookiePandaApi? api;

  /// Age-assurance auto-flag (COPPA / AB-1394). When the host already knows the
  /// user's age (e.g. a streaming profile), pass it here — under [coppaMinAge]
  /// the SDK locks consent to necessary-only and shows no banner. Change this
  /// prop on a profile switch to re-apply live (the native `setAge` equivalent).
  final int? knownAge;

  /// Shortcut for an age below the minimum — treat the user as a child.
  final bool knownChild;

  /// Age threshold for child mode. Default 13 (US COPPA); 16 for GDPR Art. 8.
  final int coppaMinAge;

  /// Show the floating "Privacy choices" control after a decision so consent
  /// can be withdrawn as easily as it was given (TCF v2.2 #31/#32). Set false
  /// if your app has its own settings entry and calls
  /// [CookiePandaPreferences.open] from there.
  final bool resurfaceControl;

  /// Fired with `true` when the consent UI surfaces and `false` when it is
  /// dismissed. TV hosts need this: a 10-foot app that drives its own remote
  /// handling (a global key listener, a hand-rolled focus model) has to stand
  /// down (release focus) while the banner is up and take over again
  /// afterwards. The scope claims focus itself right after this fires with
  /// `true` — see `_takeFocus`.
  final ValueChanged<bool>? onSurfaceChange;

  /// Enterprise: draw layer 1 yourself ("bring your own banner").
  ///
  /// Used only when the loaded config says `custom_ui_allowed: true` (the
  /// tenant has the `custom_banner` feature and has not switched it off in the
  /// dashboard). Otherwise, or when the config could not be loaded, the SDK
  /// shows its built-in banner and logs one warning. If this builder throws,
  /// the SDK falls back to the built-in banner for the rest of the session.
  ///
  /// The builder replaces only layer 1, on the phone and the TV scope alike.
  /// Customize and the vendor link open the SDK's own layer 2, and Back returns
  /// to your layer 1. Every decision goes through the SDK's commit path. See
  /// the README ("Your own banner") for the rules the drawing must follow.
  final CustomBannerBuilder? bannerBuilder;

  const CookiePandaScope({
    super.key,
    required this.child,
    required this.token,
    required this.apiBaseUrl,
    this.tv = false,
    this.rememberDecision = true,
    this.locale,
    this.onChange,
    this.aapAdapters = const [],
    this.api,
    this.knownAge,
    this.knownChild = false,
    this.coppaMinAge = 13,
    this.resurfaceControl = true,
    this.onSurfaceChange,
    this.bannerBuilder,
  });

  @override
  State<CookiePandaScope> createState() => _CookiePandaScopeState();
}

class _CookiePandaScopeState extends State<CookiePandaScope> {
  late final CookiePandaApi _api =
      widget.api ?? CookiePandaApi(baseUrl: widget.apiBaseUrl);
  late final AapForwarder _aap = AapForwarder(widget.aapAdapters);
  RemoteConfig _remote = const RemoteConfig();
  _Stage _stage = _Stage.loading;
  String _lang = 'EN'; // TC string consentLanguage (uppercase, 2-letter)
  String _localeStr = 'en'; // for copy localization + text direction
  AppBannerCopy _copy = const AppBannerCopy();

  // Disclosed sets, fetched in TCF jurisdictions to populate the TC vendor
  // section + the real Google AC string.
  Set<int> _allVendors = const {};
  List<GvlVendor> _vendorRecords = const [];

  /// GVL id→name maps for the per-vendor disclosure (#15/#19/#28).
  GvlNames _gvlNames = const GvlNames();

  /// Layer-2 rows: one per standard TCF purpose / special feature, named and
  /// described by the GVL we fetched (bundled catalog only as offline fallback).
  /// Derived in ONE place so the state maps keyed by row name cannot drift apart
  /// from the rows actually rendered.
  List<ConsentGroup> get _groups => tcfConsentGroups(_gvlNames);
  List<ConsentGroup> get _specialFeatureRows =>
      tcfSpecialFeatureGroups(_gvlNames);
  Set<int> _allAtp = const {};
  int _gvlVersion = 0;

  /// A decision exists → the resurface control may be shown (#31/#32).
  bool _decided = false;
  bool _configLoaded = false;

  /// Layer-1 "See our N vendors" → open layer 2 with the vendor list expanded.
  bool _openVendorList = false;

  /// `null` while the GVL hasn't landed, so the copy omits the count clause
  /// instead of claiming "0 vendors".
  int? get _vendorCount => _allVendors.isEmpty ? null : _allVendors.length;

  /// The custom builder threw once: use the built-in layer 1 from now on.
  bool _customFailed = false;

  /// "Not allowed" is logged once per scope, not on every rebuild.
  bool _warnedCustomNotAllowed = false;

  /// The layer 1 the user saw in this surfacing was the app's own. Tags the
  /// consent record's user agent (`; custom-ui`) so audits can tell.
  bool _customLayer1Shown = false;

  @override
  void initState() {
    super.initState();
    // A D-pad-driven template must render focus highlights even where the
    // platform defaults to touch mode (Android TV devices and emulators do —
    // in touch mode `onShowFocusHighlight` never fires and the focused button
    // would not read as focused).
    if (widget.tv) {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
    }
    FocusManager.instance.addListener(_onGlobalFocusChange);
    CookiePandaPreferences.requests.addListener(_onResurfaceRequest);
    _bootstrap();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onGlobalFocusChange);
    CookiePandaPreferences.requests.removeListener(_onResurfaceRequest);
    _overlayScope.dispose();
    super.dispose();
  }

  /// Host-app settings entry: CookiePandaPreferences.open() (#31/#32).
  Future<void> _onResurfaceRequest() async {
    if (!_configLoaded) await _loadConfig();
    if (!mounted) return;
    setState(() {
      _openVendorList = false;
      _stage = _Stage.firstSurface;
    });
  }

  @override
  void didUpdateWidget(covariant CookiePandaScope old) {
    super.didUpdateWidget(old);
    // Profile switch → re-apply the age outcome live (the `setAge` equivalent).
    if (old.knownAge != widget.knownAge ||
        old.knownChild != widget.knownChild ||
        old.coppaMinAge != widget.coppaMinAge) {
      _bootstrap();
    }
  }

  /// Auto-flag: host-provided age below the COPPA threshold.
  bool get _isKnownChild =>
      widget.knownChild ||
      (widget.knownAge != null && widget.knownAge! < widget.coppaMinAge);

  Future<void> _bootstrap() async {
    final knownChild = _isKnownChild;
    // Adults with a stored decision skip to hidden. A known child is always
    // re-evaluated — a kid profile must lock down even after a prior decision.
    if (!knownChild && widget.rememberDecision) {
      final stored = await CookiePandaStorage.loadConsent();
      if (stored != null) {
        _decided = true;
        // Still load config when the resurface control is on: it needs the
        // tenant copy and a tap must land on real vendors.
        if (widget.resurfaceControl) await _loadConfig();
        if (mounted) setState(() => _stage = _Stage.hidden);
        return;
      }
    }
    await _loadConfig();
    if (knownChild) {
      // Auto-pass: child → lock everything to necessary-only, show no banner.
      await _commit(TcfSelection.rejectAll());
      return;
    }
    if (mounted) setState(() => _stage = _Stage.firstSurface);
  }

  /// Fetch remote config + the disclosed GVL/ATP sets and localise the copy.
  Future<void> _loadConfig() async {
    try {
      _remote = await _api.fetchConfig(widget.token,
          platform: widget.tv ? 'tv' : 'flutter');
    } catch (_) {
      _remote = const RemoteConfig();
    }
    _localeStr = _detectLocale();
    _lang = normalizeLocale(_localeStr).toUpperCase();
    _copy = localizeCopy(
      _remote.banner.copy,
      _localeStr,
      _remote.translations,
      // Under TCF the layer-1 disclosure is not the customer's to rewrite.
      lockDisclosure: _remote.tcfApplies,
    );
    if (_remote.tcfApplies) await _loadDisclosed();
    _configLoaded = true;
  }

  /// Load the GVL + ATP lists so consent can disclose the full vendor/partner
  /// set and emit a real AC string. Both degrade gracefully.
  Future<void> _loadDisclosed() async {
    try {
      final gvl = await _api.fetchGvl(gvlUrl: _remote.gvlUrl);
      // Narrow the ~1,000-vendor GVL to what THIS property discloses. Roku always
      // did this; the mobile SDKs did not, so a property disclosing 12 vendors
      // announced "our 1013 third-party vendors" and, on Accept-all, signalled
      // consent for all 1,013 in the TC string.
      // An empty list means this property discloses NO vendors — never the
      // whole GVL ("our 1170 partners" on a property with none).
      final disclosed = _remote.vendorIds.toSet();
      _vendorRecords = gvl.vendors.where((v) => disclosed.contains(v.id)).toList();
      _allVendors = _vendorRecords.map((v) => v.id).toSet();
      _gvlNames = gvl.names;
      _gvlVersion = gvl.version;
    } catch (_) {
      /* GVL unavailable — TC string still valid, vendor section empty */
    }
    try {
      _allAtp = await _api.fetchAtp();
    } catch (_) {
      /* ATP mirror unavailable — AC string discloses none */
    }
  }

  String _detectLocale() {
    if (widget.locale != null && widget.locale!.isNotEmpty)
      return widget.locale!;
    try {
      return PlatformDispatcher.instance.locale.languageCode;
    } catch (_) {
      return 'en';
    }
  }

  AppBannerConfig get _config {
    final base = _remote.banner.copyWith(copy: _copy);
    return widget.tv
        ? base.copyWith(
            template: ConsentTemplate.tvFullscreen,
            tv: const TvSettings(enabled: true),
            // Under the IAB TCF the slim bar is shown as the bottom panel.
            tvLayout: base.tvLayout.shownWith(
              tcfApplies: _remote.tcfApplies,
            ),
          )
        : base;
  }

  ConsentCategories _categoriesFor(Set<int> purposes) {
    bool any(List<int> ids) => ids.any(purposes.contains);
    return ConsentCategories(
      necessary: true,
      analytics: any(const [7, 8, 9, 10]),
      advertising: any(const [2, 3, 4, 5, 6, 11]),
      preferences: purposes.contains(1),
    );
  }

  Future<void> _commit(TcfSelection selection) async {
    final categories = _categoriesFor(selection.purposes);

    var tcString = '';
    var acString = '';
    if (_remote.tcfApplies) {
      final strings = buildConsentStrings(
        selection: selection,
        cmpId: _remote.cmpId,
        cmpVersion: _remote.cmpVersion,
        consentLanguage: _lang,
        publisherCountryCode: _remote.country ?? 'AA',
        vendorListVersion:
            _gvlVersion > 0 ? _gvlVersion : _remote.vendorListVersion,
        disclosedVendors: _allVendors,
        disclosedAc: _allAtp,
      );
      tcString = strings.tcString;
      acString = strings.acString;
      await writeIabTcfKeys(buildIabTcfKeys(
        tcString: tcString,
        addtlConsent: acString,
        gdprApplies: true,
        cmpId: _remote.cmpId,
        cmpVersion: _remote.cmpVersion,
        publisherCC: _remote.country ?? '',
        // The TC String encodes legitimate interest, so the pre-parsed keys MUST
        // carry it too — technical check #4 is exactly that the stored values
        // match the string. These parameters default to empty, so omitting them
        // wrote all-zero LI while the string said purposes 2/7/9/10 were
        // established.
        purposeConsents: selection.purposes,
        purposeLegitimateInterests: selection.purposeLI,
        specialFeatureOptIns: selection.specialFeatures,
        vendorConsents: selection.vendors,
        vendorLegitimateInterests: selection.vendorLI,
      ));
    }

    // GPP: same sections + string as the web SDK; section 2 mirrors the TC string.
    final gpp = buildGppString(
      sections: _remote.gppSections,
      advertising: categories.advertising,
      analytics: categories.analytics,
      knownChild: _isKnownChild,
      tcString: _remote.tcfApplies ? tcString : null,
    );
    await writeIabGppKeys(gpp);

    await CookiePandaStorage.saveConsent(categories);

    // Fan consent out to every registered App Attribution Partner.
    if (!_aap.isEmpty) {
      await _aap.forward(DmaConsent.from(
        advertising: categories.advertising,
        analytics: categories.analytics,
        purposes: selection.purposes,
        gdprApplies: _remote.tcfApplies,
        tcString: tcString,
        acString: acString,
      ));
    }

    final subject = await CookiePandaStorage.getOrCreateSubjectId();
    try {
      await _api.recordConsent(
        token: widget.token,
        subjectId: subject,
        categories: Map<String, bool>.from(categories.toMap()),
        tcString: tcString,
        acString: acString,
        gppString: gpp.gppString,
        gppSid: gpp.sectionIds,
        source: widget.tv ? 'ctv' : 'mobile',
        userAgent: _userAgent(customUi: _customLayer1Shown),
      );
    } catch (_) {
      /* offline → kept locally, retried next launch */
    }

    widget.onChange?.call(categories);
    _decided = true;
    if (mounted) setState(() => _stage = _Stage.hidden);
  }

  // consent-li: LI-eligible purposes/vendors actually declared. Seeded on
  // accept-all (opt-out) and produced from the LI group state on save.
  bool get _liMode => _remote.liMode;
  Set<int> get _liPurposes => !_liMode
      ? const {}
      : liEligiblePurposes
          .where(
              (id) => _vendorRecords.any((v) => v.legIntPurposes.contains(id)))
          .toSet();
  Set<int> get _liVendors => !_liMode
      ? const {}
      : _vendorRecords
          .where((v) => v.legIntPurposes.any(liEligiblePurposes.contains))
          .map((v) => v.id)
          .toSet();

  // Selection builders.
  TcfSelection _acceptAll() => TcfSelection.acceptAll(
        allVendors: _allVendors,
        allAcProviders: _allAtp,
        liPurposes: _liPurposes,
        liVendors: _liVendors,
      );

  TcfSelection _fromGroups(Map<String, bool> groupState,
      Map<String, bool> sfState, Map<String, bool> liGroupState,
      [VendorChoices? vendorChoices]) {
    final purposes = <int>{};
    for (final g in _groups) {
      if (groupState[g.name] ?? false) purposes.addAll(g.purposeIds);
    }
    final sf = <int>{};
    for (final g in _specialFeatureRows) {
      if (sfState[g.name] ?? false) sf.addAll(g.purposeIds);
    }
    // consent-li: LI is opt-out. A group's LI toggle left ON keeps its
    // LI-eligible purposes established; vendor LI follows (any LI still
    // established → the LI-declaring vendors stay established).
    final purposeLI = <int>{};
    if (_liMode) {
      for (final g in _groups) {
        if (liGroupState[g.name] ?? false) {
          purposeLI.addAll(g.liEligibleIds.where((id) =>
              _vendorRecords.any((v) => v.legIntPurposes.contains(id))));
        }
      }
    }
    // Per-vendor choices from the vendor switches: consent only for the
    // vendors switched on; legitimate interest for the LI vendors not
    // objected to (and only while some purpose LI is still established).
    final Set<int> vendorLI;
    if (!_liMode || purposeLI.isEmpty) {
      vendorLI = const <int>{};
    } else if (vendorChoices != null) {
      vendorLI = vendorChoices.legitimateInterest.intersection(_liVendors);
    } else {
      vendorLI = _liVendors;
    }
    final hasAd = purposes.intersection(const {2, 3, 4, 5, 6, 11}).isNotEmpty;
    final hasAnalytics = purposes.intersection(const {7, 8, 9, 10}).isNotEmpty;
    // Vendors: the ones switched on in the vendor list. (Without vendor
    // choices — a host calling the templates' plain `onSave` — vendors
    // follow ad/analytics consent, as before.) ATP partners follow ad consent.
    final Set<int> vendors = vendorChoices != null
        ? vendorChoices.consent.intersection(_allVendors)
        : ((hasAd || hasAnalytics) ? _allVendors : const {});
    return TcfSelection(
      purposes: purposes,
      specialFeatures: sf,
      vendors: vendors,
      acProviders: hasAd ? _allAtp : const {},
      purposeLI: purposeLI,
      vendorLI: vendorLI,
    );
  }

  String _userAgent({bool customUi = false}) {
    String? os;
    try {
      os = Platform.operatingSystem;
    } catch (_) {}
    final parts = [if (os != null) os, if (customUi) 'custom-ui'];
    return parts.isEmpty
        ? 'CookiePanda-Flutter/0.2'
        : 'CookiePanda-Flutter/0.2 (${parts.join('; ')})';
  }

  /// Open layer 2 landing on the vendor list (TCF v2.2 policy check #6).
  void _showVendors() {
    setState(() {
      _openVendorList = true;
      _stage = _Stage.customize;
    });
    _refocusOnTv();
  }

  void _openCustomize() {
    setState(() {
      _openVendorList = false;
      _stage = _Stage.customize;
    });
    _refocusOnTv();
  }

  /// Layer 2 → layer 1 (the built-in one or the app's own).
  void _backToLayer1() {
    if (_stage != _Stage.customize) return;
    setState(() {
      _openVendorList = false;
      _stage = _Stage.firstSurface;
    });
    _refocusOnTv();
  }

  /// Switching between layer 1 and layer 2 disposes the focused control; on a
  /// D-pad there would be nothing focused, so step into the new screen.
  void _refocusOnTv() {
    if (!widget.tv) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _surfaced) _takeFocus();
    });
  }

  /// The app's own layer 1, or `null` to show the built-in one (no builder,
  /// not allowed by the config, or the builder threw).
  Widget? _customLayer1(BuildContext context) {
    final builder = widget.bannerBuilder;
    if (builder == null || _customFailed) return null;
    if (!_remote.customUiAllowed) {
      if (!_warnedCustomNotAllowed) {
        _warnedCustomNotAllowed = true;
        debugPrint(customBannerNotAllowedWarning);
      }
      return null;
    }
    final content = buildCustomBannerContent(
      config: _config,
      tcf: _remote.tcfApplies,
      tv: widget.tv,
      reopened: _decided,
      locale: _localeStr,
      vendorCount: _vendorCount,
      hasVendorList: _vendorRecords.isNotEmpty,
      gvlNames: _gvlNames,
    );
    // Actions are no-ops once layer 1 is gone, so a stale closure (a double
    // tap, a late callback) can never record a second decision.
    void onLayer1(void Function() f) {
      if (mounted && _stage == _Stage.firstSurface) f();
    }

    final actions = CustomBannerActions(
      acceptAll: () => onLayer1(() => _commit(_acceptAll())),
      rejectAll: () => onLayer1(() => _commit(TcfSelection.rejectAll())),
      customize: () => onLayer1(_openCustomize),
      showVendors: () => onLayer1(() {
        if (_vendorRecords.isEmpty) {
          debugPrint('CookiePanda: showVendors() ignored, no vendor list');
          return;
        }
        _showVendors();
      }),
      close: () => onLayer1(() {
        if (_decided) {
          // Reopened from Privacy choices: keep the stored decision.
          setState(() => _stage = _Stage.hidden);
        } else {
          _commit(TcfSelection.rejectAll());
        }
      }),
    );
    try {
      return Material(
        type: MaterialType.transparency,
        child: builder(context, content, actions),
      );
    } catch (e, st) {
      // Rule: never leave the user with no banner and no decision.
      _customFailed = true;
      debugPrint('CookiePanda: custom banner builder threw ($e); '
          'showing the standard banner');
      FlutterError.reportError(FlutterErrorDetails(
        exception: e,
        stack: st,
        library: 'cookie_panda',
        context: ErrorDescription('while calling CookiePandaScope.bannerBuilder'),
      ));
      return null;
    }
  }

  Widget _overlay(BuildContext context) {
    if (_stage == _Stage.customize && widget.tv) {
      // The 10-foot layer 2: publisher colors, button shape, D-pad focus.
      return TvCustomizeTemplate(
        config: _config,
        groups: _groups,
        specialFeatures: _specialFeatureRows,
        vendors: _vendorRecords,
        gvlNames: _gvlNames,
        vendorCount: _allVendors.length,
        partnerCount: _allAtp.length,
        openVendorList: _openVendorList,
        withLI: _liMode,
        onAcceptAll: () => _commit(_acceptAll()),
        onSave: (g, sf, li) => _commit(_fromGroups(g, sf, li)),
        onSaveWithVendors: (g, sf, li, v) =>
            _commit(_fromGroups(g, sf, li, v)),
        onBack: _backToLayer1,
        storageLoader: _api.fetchVendorStorage,
        apiBaseUrl: widget.apiBaseUrl,
        locale: _localeStr,
      );
    }
    if (_stage == _Stage.customize) {
      return MobileCustomizeTemplate(
        config: _config,
        groups: _groups,
        specialFeatures: _specialFeatureRows,
        // Real disclosed counts + records — never a hardcoded figure.
        vendors: _vendorRecords,
        gvlNames: _gvlNames,
        vendorCount: _allVendors.length,
        partnerCount: _allAtp.length,
        openVendorList: _openVendorList,
        withLI: _liMode,
        onAcceptAll: () => _commit(_acceptAll()),
        onSave: (g, sf, li) => _commit(_fromGroups(g, sf, li)),
        onSaveWithVendors: (g, sf, li, v) =>
            _commit(_fromGroups(g, sf, li, v)),
        onBack: _backToLayer1,
        storageLoader: _api.fetchVendorStorage,
        locale: _localeStr,
      );
    }
    final custom = _customLayer1(context);
    _customLayer1Shown = custom != null;
    if (custom != null) return custom;
    if (widget.tv) {
      return TvConsentTemplate(
        config: _config,
        vendorCount: _vendorCount,
        onAcceptAll: () => _commit(_acceptAll()),
        onRejectAll: () => _commit(TcfSelection.rejectAll()),
        onManage: _openCustomize,
        onShowVendors: _vendorRecords.isEmpty ? null : _showVendors,
        gvlNames: _gvlNames,
      );
    }
    return Stack(
      children: [
        Positioned.fill(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.35))),
        MobileSheetTemplate(
          config: _config,
          vendorCount: _vendorCount,
          onAcceptAll: () => _commit(_acceptAll()),
          onRejectAll: () => _commit(TcfSelection.rejectAll()),
          onCustomize: _openCustomize,
          onShowVendors: _vendorRecords.isEmpty ? null : _showVendors,
          gvlNames: _gvlNames,
        ),
      ],
    );
  }

  /// Last value handed to [CookiePandaScope.onSurfaceChange].
  bool _surfaced = false;

  /// Focus scope for the consent overlay.
  ///
  /// The banner cannot rely on the buttons' own `autofocus`: a TV host app
  /// often already holds primary focus itself (a global key listener, a
  /// hand-rolled focus model), and Flutter skips `autofocus` — on a button or
  /// on a FocusScope — whenever the enclosing scope already has a focused
  /// child. So the overlay claims focus explicitly in [_takeFocus], sequenced
  /// after the host has released it via [CookiePandaScope.onSurfaceChange].
  final FocusScopeNode _overlayScope =
      FocusScopeNode(debugLabel: 'CookiePanda');

  /// Report a visibility flip to the host. Called from `build`, so the work is
  /// deferred a frame — hosts typically respond with `setState`.
  void _notifySurface(bool visible) {
    if (_surfaced == visible) return;
    _surfaced = visible;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Host first: a TV host releases its own focus here, which must happen
      // before the overlay can claim it.
      widget.onSurfaceChange?.call(visible);
      if (visible) _takeFocus();
    });
  }

  /// One reclaim per frame at most, so a hostile focus ping-pong can never
  /// spin the UI thread.
  bool _reclaimScheduled = false;

  /// While the banner is surfaced, keep primary focus inside the overlay.
  ///
  /// The host app keeps running behind the banner and may push routes (splash
  /// → home, login redirects). Every push makes the navigator focus the new
  /// route's scope, which silently takes the D-pad away from the banner — so
  /// whenever primary focus leaves the overlay while it is up, pull it back.
  void _onGlobalFocusChange() {
    if (!_surfaced || _reclaimScheduled) return;
    FocusNode? n = FocusManager.instance.primaryFocus;
    while (n != null) {
      if (identical(n, _overlayScope)) return; // still inside the overlay
      n = n.parent;
    }
    _reclaimScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reclaimScheduled = false;
      if (mounted && _surfaced) _takeFocus();
    });
  }

  /// Move the D-pad into the banner: focus the overlay's scope, then step to
  /// its first focusable control. Runs on every surfacing, so a re-show from
  /// the host's settings screen lands on a button too.
  void _takeFocus() {
    if (!_overlayScope.hasFocus) _overlayScope.requestFocus();
    if (_overlayScope.focusedChild == null) _overlayScope.nextFocus();
  }

  @override
  Widget build(BuildContext context) {
    final showBanner =
        _stage == _Stage.firstSurface || _stage == _Stage.customize;
    _notifySurface(showBanner);
    // Withdrawal must be as easy as consent (TCF v2.2 #31/#32).
    final showResurface = !showBanner &&
        _decided &&
        widget.resurfaceControl &&
        _config.showResurfaceControl;
    return Stack(
      children: [
        widget.child,
        if (showBanner)
          Positioned.fill(
            // The overlay lives in its own FocusScope so [_takeFocus] can pull
            // the D-pad in when the banner surfaces.
            child: FocusScope(
              node: _overlayScope,
              child: Directionality(
                textDirection:
                    isRtl(_localeStr) ? TextDirection.rtl : TextDirection.ltr,
                // A Builder so a custom layer 1 gets a context below the
                // overlay's Directionality and FocusScope.
                child: Builder(builder: _overlay),
              ),
            ),
          ),
        if (showResurface)
          Positioned.fill(
            child: Directionality(
              textDirection:
                  isRtl(_localeStr) ? TextDirection.rtl : TextDirection.ltr,
              child: ResurfaceControl(
                config: _config,
                tv: widget.tv,
                onTap: CookiePandaPreferences.open,
              ),
            ),
          ),
      ],
    );
  }
}
