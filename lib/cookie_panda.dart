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
import 'src/gvl_atp.dart';
import 'src/i18n.dart';
import 'src/inapp_keys.dart';
import 'src/storage.dart';
import 'src/templates.dart';
import 'src/types.dart';

export 'src/types.dart' show ConsentCategories;
export 'src/app_config.dart';
export 'src/gvl_atp.dart' show Gvl, GvlVendor;
export 'src/templates.dart';
export 'src/consent.dart' show TcfSelection, ConsentStrings, buildConsentStrings;
export 'src/aap/dma_consent.dart' show DmaConsent;
export 'src/aap/aap_forwarder.dart' show AapAdapter, FunctionAapAdapter, AapForwarder;

enum _Stage { loading, firstSurface, customize, hidden }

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
  });

  @override
  State<CookiePandaScope> createState() => _CookiePandaScopeState();
}

class _CookiePandaScopeState extends State<CookiePandaScope> {
  late final CookiePandaApi _api = widget.api ?? CookiePandaApi(baseUrl: widget.apiBaseUrl);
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
  Set<int> _allAtp = const {};
  int _gvlVersion = 0;

  @override
  void initState() {
    super.initState();
    _bootstrap();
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
      widget.knownChild || (widget.knownAge != null && widget.knownAge! < widget.coppaMinAge);

  Future<void> _bootstrap() async {
    final knownChild = _isKnownChild;
    // Adults with a stored decision skip to hidden. A known child is always
    // re-evaluated — a kid profile must lock down even after a prior decision.
    if (!knownChild && widget.rememberDecision) {
      final stored = await CookiePandaStorage.loadConsent();
      if (stored != null) {
        if (mounted) setState(() => _stage = _Stage.hidden);
        return;
      }
    }
    try {
      _remote = await _api.fetchConfig(widget.token, platform: widget.tv ? 'tv' : 'flutter');
    } catch (_) {
      _remote = const RemoteConfig();
    }
    _localeStr = _detectLocale();
    _lang = normalizeLocale(_localeStr).toUpperCase();
    _copy = localizeCopy(_remote.banner.copy, _localeStr, _remote.translations);
    if (_remote.tcfApplies) await _loadDisclosed();
    if (knownChild) {
      // Auto-pass: child → lock everything to necessary-only, show no banner.
      await _commit(TcfSelection.rejectAll());
      return;
    }
    if (mounted) setState(() => _stage = _Stage.firstSurface);
  }

  /// Load the GVL + ATP lists so consent can disclose the full vendor/partner
  /// set and emit a real AC string. Both degrade gracefully.
  Future<void> _loadDisclosed() async {
    try {
      final gvl = await _api.fetchGvl(gvlUrl: _remote.gvlUrl);
      _allVendors = gvl.vendorIds;
      _vendorRecords = gvl.vendors;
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
    if (widget.locale != null && widget.locale!.isNotEmpty) return widget.locale!;
    try {
      return PlatformDispatcher.instance.locale.languageCode;
    } catch (_) {
      return 'en';
    }
  }

  AppBannerConfig get _config {
    final base = _remote.banner.copyWith(copy: _copy);
    return widget.tv
        ? base.copyWith(template: ConsentTemplate.tvFullscreen, tv: const TvSettings(enabled: true))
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
        vendorListVersion: _gvlVersion > 0 ? _gvlVersion : _remote.vendorListVersion,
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
        purposeConsents: selection.purposes,
        specialFeatureOptIns: selection.specialFeatures,
        vendorConsents: selection.vendors,
      ));
    }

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
        source: widget.tv ? 'ctv' : 'mobile',
        userAgent: _userAgent(),
      );
    } catch (_) {
      /* offline → kept locally, retried next launch */
    }

    widget.onChange?.call(categories);
    if (mounted) setState(() => _stage = _Stage.hidden);
  }

  // Selection builders.
  TcfSelection _acceptAll() =>
      TcfSelection.acceptAll(allVendors: _allVendors, allAcProviders: _allAtp);

  TcfSelection _fromGroups(Map<String, bool> groupState, Map<String, bool> sfState) {
    final purposes = <int>{};
    for (final g in defaultConsentGroups) {
      if (groupState[g.name] ?? false) purposes.addAll(g.purposeIds);
    }
    final sf = <int>{};
    for (final g in defaultSpecialFeatures) {
      if (sfState[g.name] ?? false) sf.addAll(g.purposeIds);
    }
    // Vendors follow ad/analytics consent; ATP partners follow ad consent.
    final hasAd = purposes.intersection(const {2, 3, 4, 5, 6, 11}).isNotEmpty;
    final hasAnalytics = purposes.intersection(const {7, 8, 9, 10}).isNotEmpty;
    return TcfSelection(
      purposes: purposes,
      specialFeatures: sf,
      vendors: (hasAd || hasAnalytics) ? _allVendors : const {},
      acProviders: hasAd ? _allAtp : const {},
    );
  }

  String _userAgent() {
    try {
      return 'CookiePanda-Flutter/0.2 (${Platform.operatingSystem})';
    } catch (_) {
      return 'CookiePanda-Flutter/0.2';
    }
  }

  Widget _overlay() {
    if (_stage == _Stage.customize) {
      return MobileCustomizeTemplate(
        config: _config,
        groups: defaultConsentGroups,
        specialFeatures: defaultSpecialFeatures,
        // Real disclosed counts + records — never a hardcoded figure.
        vendors: _vendorRecords,
        vendorCount: _allVendors.length,
        partnerCount: _allAtp.length,
        onAcceptAll: () => _commit(_acceptAll()),
        onSave: (g, sf) => _commit(_fromGroups(g, sf)),
      );
    }
    if (widget.tv) {
      return TvConsentTemplate(
        config: _config,
        onAcceptAll: () => _commit(_acceptAll()),
        onRejectAll: () => _commit(TcfSelection.rejectAll()),
        onManage: () => setState(() => _stage = _Stage.customize),
      );
    }
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.35))),
        MobileSheetTemplate(
          config: _config,
          onAcceptAll: () => _commit(_acceptAll()),
          onRejectAll: () => _commit(TcfSelection.rejectAll()),
          onCustomize: () => setState(() => _stage = _Stage.customize),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final showBanner = _stage == _Stage.firstSurface || _stage == _Stage.customize;
    return Stack(
      children: [
        widget.child,
        if (showBanner)
          Positioned.fill(
            child: Directionality(
              textDirection: isRtl(_localeStr) ? TextDirection.rtl : TextDirection.ltr,
              child: _overlay(),
            ),
          ),
      ],
    );
  }
}
