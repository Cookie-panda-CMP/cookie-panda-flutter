import 'gvl_atp.dart';
import 'tcf_catalog.dart';

/// GVL Stack 42 covers exactly purposes 2–11. We disclose 1–11, so
/// "Purpose 1 + Stack 42" is an exact, lossless restatement of our disclosure —
/// which is the condition under which a Stack may be shown at all.
const Set<int> stack42Purposes = {2, 3, 4, 5, 6, 7, 8, 9, 10, 11};

/// Builds the first-layer sentence that names the Purposes and Special Features.
///
/// TCF policy check #7 (Appendix B, Policy C(b)(IV) and (V)) requires the first
/// layer to name them **using the standardised names or Stack names from the GVL**.
/// Summarising them in our own words — which is what shipped before Aug 2026 —
/// fails the check; that is precisely why the Roku submission was rejected.
///
/// So the sentence is generated, never translated by hand: names come from the
/// fetched [GvlNames] and fall back to the bundled [tcfPurposes] only when the
/// fetch failed. Only the two labels are localised, because only they are ours.
///
/// [useStack] collapses purposes 2–11 into Stack 42. Set it on TV, where the ten
/// individual names overflow the notice and truncate — and a truncated list fails
/// check #7 just as surely as a paraphrase does.
String layer1PurposeLine({
  GvlNames names = const GvlNames(),
  List<int>? purposeIds,
  List<int> specialFeatureIds = const [1, 2],
  required bool useStack,
  required String purposesLabel,
  required String specialFeaturesLabel,
}) {
  final ids = [...(purposeIds ?? List<int>.generate(11, (i) => i + 1))]..sort();

  String? purposeName(int id) {
    final live = names.purposes[id];
    if (live != null && live.isNotEmpty) return live;
    for (final p in tcfPurposes) {
      if (p.id == id) return p.name;
    }
    return null;
  }

  String? specialFeatureName(int id) {
    final live = names.specialFeatures[id];
    if (live != null && live.isNotEmpty) return live;
    for (final f in tcfSpecialFeatures) {
      if (f.id == id) return f.name;
    }
    return null;
  }

  // A Stack may only stand in when the purposes it covers are exactly the ones we
  // disclose — otherwise it would over- or under-state them.
  final stackApplies = useStack && ids.toSet().containsAll(stack42Purposes);

  final buffer = StringBuffer();
  if (stackApplies) {
    final stackName = names.stacks[42] ?? tcfStack42Name;
    final parts = <String>[
      ...ids
          .where((id) => !stack42Purposes.contains(id))
          .map(purposeName)
          .whereType<String>(),
      stackName,
    ];
    buffer.write('$purposesLabel: ${parts.join('; ')}.');
  } else {
    final parts = ids.map(purposeName).whereType<String>().toList();
    if (parts.isEmpty) return '';
    buffer.write('$purposesLabel: ${parts.join(', ')}.');
  }

  final sf = ([...specialFeatureIds]..sort())
      .map(specialFeatureName)
      .whereType<String>()
      .toList();
  if (sf.isNotEmpty) {
    buffer.write(' $specialFeaturesLabel: ${sf.join(', ')}.');
  }
  return buffer.toString();
}

/// The same disclosure as [layer1PurposeLine], as list items for the layer-1
/// purposes box: Purpose 1 + the Stack 42 name when [useStack] applies (else one
/// item per purpose), and the special-feature names. Same names, same Stack rule.
class Layer1Items {
  const Layer1Items(this.purposes, this.specialFeatures);
  final List<String> purposes;
  final List<String> specialFeatures;
  bool get isEmpty => purposes.isEmpty && specialFeatures.isEmpty;
}

Layer1Items layer1PurposeItems({
  GvlNames names = const GvlNames(),
  List<int>? purposeIds,
  List<int> specialFeatureIds = const [1, 2],
  required bool useStack,
}) {
  final ids = [...(purposeIds ?? List<int>.generate(11, (i) => i + 1))]..sort();
  String? purposeName(int id) {
    final live = names.purposes[id];
    if (live != null && live.isNotEmpty) return live;
    for (final p in tcfPurposes) {
      if (p.id == id) return p.name;
    }
    return null;
  }

  String? specialFeatureName(int id) {
    final live = names.specialFeatures[id];
    if (live != null && live.isNotEmpty) return live;
    for (final f in tcfSpecialFeatures) {
      if (f.id == id) return f.name;
    }
    return null;
  }

  final List<String> purposes;
  if (useStack && ids.toSet().containsAll(stack42Purposes)) {
    purposes = [
      ...ids
          .where((id) => !stack42Purposes.contains(id))
          .map(purposeName)
          .whereType<String>(),
      names.stacks[42] ?? tcfStack42Name,
    ];
  } else {
    purposes = ids.map(purposeName).whereType<String>().toList();
  }
  final sf = ([...specialFeatureIds]..sort())
      .map(specialFeatureName)
      .whereType<String>()
      .toList();
  return Layer1Items(purposes, sf);
}
