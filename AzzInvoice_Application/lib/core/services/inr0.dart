/// Whole rupees with Indian grouping, without the sign.
String inr0(num v) {
  final s = v.round().abs().toString();
  final head = s.length > 3 ? s.substring(0, s.length - 3) : '';
  final grouped = head.replaceAllMapped(RegExp(r'\B(?=(\d\d)+$)'), (_) => ',');
  return '${v.round() < 0 ? '-' : ''}${head.isEmpty ? s : '$grouped,${s.substring(s.length - 3)}'}';
}
