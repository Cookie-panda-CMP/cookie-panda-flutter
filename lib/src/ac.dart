/// Google Additional Consent (AC) string.
///
/// 1:1 Dart port of `encodeAcString` in `sdks/web/src/atp.ts`.
/// Format (AC v2): `2~<consented ids '.'-sep>~dv.<disclosed ids '.'-sep>`,
/// each id list sorted ascending.
library;

String _join(Set<int> s) {
  final list = s.toList()..sort();
  return list.join('.');
}

/// Build a Google Additional Consent string.
String encodeAcString(Set<int> consented, Set<int> disclosed) {
  return '2~${_join(consented)}~dv.${_join(disclosed)}';
}
