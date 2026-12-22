const states = {
  '01': 'Jammu & Kashmir', '02': 'Himachal Pradesh', '03': 'Punjab', '04': 'Chandigarh', '05': 'Uttarakhand',
  '06': 'Haryana', '07': 'Delhi', '08': 'Rajasthan', '09': 'Uttar Pradesh', '10': 'Bihar', '11': 'Sikkim',
  '12': 'Arunachal Pradesh', '13': 'Nagaland', '14': 'Manipur', '15': 'Mizoram', '16': 'Tripura', '17': 'Meghalaya',
  '18': 'Assam', '19': 'West Bengal', '20': 'Jharkhand', '21': 'Odisha', '22': 'Chhattisgarh', '23': 'Madhya Pradesh',
  '24': 'Gujarat', '26': 'Dadra & Nagar Haveli and Daman & Diu', '27': 'Maharashtra', '29': 'Karnataka', '30': 'Goa',
  '31': 'Lakshadweep', '32': 'Kerala', '33': 'Tamil Nadu', '34': 'Puducherry', '35': 'Andaman & Nicobar Islands',
  '36': 'Telangana', '37': 'Andhra Pradesh', '38': 'Ladakh',
};
const _chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

String cleanGstin(String v) {
  final g = v.toUpperCase().replaceAll(RegExp('[^0-9A-Z]'), '');
  return g.length > 15 ? g.substring(0, 15) : g;
}

/// Null when valid.
String? gstinProblem(String g) {
  final left = 15 - g.length;
  if (g.isEmpty) return 'Enter the 15-character GSTIN';
  if (left > 0) return '$left more character${left == 1 ? '' : 's'} to go';
  if (!RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$').hasMatch(g)) return 'This is not in GSTIN format';
  final code = g.substring(0, 2);
  if (!states.containsKey(code)) return 'State code $code does not exist';
  var sum = 0;
  for (var i = 0; i < 14; i++) {
    final v = _chars.indexOf(g[i]) * (i.isEven ? 1 : 2);
    sum += v ~/ 36 + v % 36;
  }
  return _chars[(36 - sum % 36) % 36] == g[14] ? null : 'The last character does not match. Check for a typo';
}
