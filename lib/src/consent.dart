/// Granular TCF v2.2 consent selection + on-device string building.
///
/// Ties the Dart encoder (tcf/encoder.dart) and AC encoder (ac.dart) to a
/// concrete user selection. Mirrors the web SDK's `finalize()` flow.
library;

import 'ac.dart';
import 'tcf/encoder.dart';

/// What the visitor consented to.
class TcfSelection {
  final Set<int> purposes; // IAB purposes 1..11
  final Set<int> specialFeatures; // special features (opt-in)
  final Set<int> vendors; // GVL vendor ids
  final Set<int> acProviders; // Google AC provider ids
  /// LI-eligible purposes the user did NOT object to (opt-out). Empty in
  /// consent-only mode and on reject-all.
  final Set<int> purposeLI;

  /// Vendors whose legitimate interest the user did NOT object to.
  final Set<int> vendorLI;

  const TcfSelection({
    this.purposes = const {},
    this.specialFeatures = const {},
    this.vendors = const {},
    this.acProviders = const {},
    this.purposeLI = const {},
    this.vendorLI = const {},
  });

  /// Accept-all: every disclosed purpose / special feature / vendor / partner.
  /// In consent-li mode, LI is opt-out, so accept-all leaves every eligible LI
  /// established (`liPurposes`/`liVendors`); empty for consent-only.
  factory TcfSelection.acceptAll({
    required Set<int> allVendors,
    required Set<int> allAcProviders,
    Set<int> allSpecialFeatures = const {1, 2},
    Set<int> liPurposes = const {},
    Set<int> liVendors = const {},
  }) {
    return TcfSelection(
      purposes: {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11},
      specialFeatures: allSpecialFeatures,
      vendors: allVendors,
      acProviders: allAcProviders,
      purposeLI: liPurposes,
      vendorLI: liVendors,
    );
  }

  /// Reject-all: nothing consented AND every LI objected to → true parity.
  factory TcfSelection.rejectAll() => const TcfSelection();
}

/// The encoded strings the SDK persists + posts + exposes via IABTCF_* keys.
class ConsentStrings {
  final String tcString;
  final String acString;
  const ConsentStrings({required this.tcString, required this.acString});
}

/// Today at midnight UTC — TCF v2.2 requires imprecise Created/LastUpdated
/// (a precise timestamp could fingerprint the user; IAB validator check #11).
DateTime _tcfDay() {
  final now = DateTime.now().toUtc();
  return DateTime.utc(now.year, now.month, now.day);
}

/// Build the TC + AC strings for a selection. [disclosedVendors] / [disclosedAc]
/// are the full sets shown to the visitor (default to the consented sets).
ConsentStrings buildConsentStrings({
  required TcfSelection selection,
  required int cmpId,
  required int cmpVersion,
  required String consentLanguage,
  required String publisherCountryCode,
  required int vendorListVersion,
  Set<int>? disclosedVendors,
  Set<int>? disclosedAc,
  DateTime? created,
}) {
  final disclosedV = disclosedVendors ?? selection.vendors;
  final disclosedA = disclosedAc ?? selection.acProviders;

  final tc = encodeTcfCore(TcfInput(
    cmpId: cmpId,
    cmpVersion: cmpVersion,
    consentLanguage: consentLanguage,
    publisherCountryCode: publisherCountryCode,
    vendorListVersion: vendorListVersion,
    isServiceSpecific: true,
    purposeConsents: selection.purposes,
    purposeLITransparency: selection.purposeLI,
    specialFeatureOptIns: selection.specialFeatures,
    vendorConsents: selection.vendors,
    vendorLI: selection.vendorLI,
    disclosedVendors: disclosedV,
    // TCF v2.2 policy: default Created/LastUpdated to the (imprecise) day so
    // a fresh consent can't fingerprint the user.
    created: created ?? _tcfDay(),
    lastUpdated: created ?? _tcfDay(),
  ));

  final ac = encodeAcString(selection.acProviders, disclosedA);
  return ConsentStrings(tcString: tc, acString: ac);
}
