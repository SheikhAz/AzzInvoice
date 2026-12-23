// Port of lib/gst.js: tax engine, GSTIN checks, Indian number formatting. No UI in here.
import 'dart:math';

import '../models/invoice.dart';

const Map<String, String> kStates = {
  '01': 'Jammu & Kashmir',
  '02': 'Himachal Pradesh',
  '03': 'Punjab',
  '04': 'Chandigarh',
  '05': 'Uttarakhand',
  '06': 'Haryana',
  '07': 'Delhi',
  '08': 'Rajasthan',
  '09': 'Uttar Pradesh',
  '10': 'Bihar',
  '11': 'Sikkim',
  '12': 'Arunachal Pradesh',
  '13': 'Nagaland',
  '14': 'Manipur',
  '15': 'Mizoram',
  '16': 'Tripura',
  '17': 'Meghalaya',
  '18': 'Assam',
  '19': 'West Bengal',
  '20': 'Jharkhand',
  '21': 'Odisha',
  '22': 'Chhattisgarh',
  '23': 'Madhya Pradesh',
  '24': 'Gujarat',
  '26': 'Dadra & Nagar Haveli and Daman & Diu',
  '27': 'Maharashtra',
  '29': 'Karnataka',
  '30': 'Goa',
  '31': 'Lakshadweep',
  '32': 'Kerala',
  '33': 'Tamil Nadu',
  '34': 'Puducherry',
  '35': 'Andaman & Nicobar Islands',
  '36': 'Telangana',
  '37': 'Andhra Pradesh',
  '38': 'Ladakh',
};

/// kStates sorted by code, for drop-downs.
final List<({String code, String name})> kStateList = [
  for (final code in kStates.keys.toList()..sort()) (code: code, name: kStates[code]!),
];

const List<int> kGstSlabs = [0, 5, 12, 18, 28];
const List<String> kUnits = ['Litre', 'ML', 'Kg', 'Piece', 'Tin', 'Bucket', 'Carton'];

final RegExp _gstinRe = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');
const String _chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

String cleanGstin(String v) {
  final s = v.toUpperCase().replaceAll(RegExp('[^0-9A-Z]'), '');
  return s.length > 15 ? s.substring(0, 15) : s;
}

class GstinCheck {
  const GstinCheck.ok(this.gstin, this.stateCode, this.pan) : ok = true, reason = '', msg = '';
  const GstinCheck.fail(this.reason, [this.msg = '']) : ok = false, gstin = '', stateCode = '', pan = '';

  final bool ok;

  /// '', 'empty', 'short', 'format', 'state' or 'checksum'.
  final String reason;
  final String msg, gstin, stateCode, pan;
}

GstinCheck checkGstin(String raw) {
  final g = cleanGstin(raw);
  if (g.isEmpty) return const GstinCheck.fail('empty');
  if (g.length < 15) {
    final n = 15 - g.length;
    return GstinCheck.fail('short', '$n more character${n == 1 ? '' : 's'} to go');
  }
  if (!_gstinRe.hasMatch(g)) return const GstinCheck.fail('format', 'This is not in GSTIN format');
  final state = g.substring(0, 2);
  if (!kStates.containsKey(state)) return GstinCheck.fail('state', 'State code $state does not exist');
  var sum = 0;
  for (var i = 0; i < 14; i++) {
    final v = _chars.indexOf(g[i]) * (i.isEven ? 1 : 2);
    sum += v ~/ 36 + v % 36;
  }
  if (_chars[(36 - sum % 36) % 36] != g[14]) {
    return const GstinCheck.fail('checksum', 'The last character does not match. Check for a typo');
  }
  return GstinCheck.ok(g, state, g.substring(2, 12));
}

/// JavaScript's Math.round (halves go up), which the React totals rely on.
double _jsRound(double n) => (n + 0.5).floorToDouble();
double r2(num n) => _jsRound((n + 2.220446049250313e-16) * 100) / 100;

String _group(String digits) {
  if (digits.length <= 3) return digits;
  var head = digits.substring(0, digits.length - 3);
  final parts = <String>[digits.substring(digits.length - 3)];
  while (head.length > 2) {
    parts.insert(0, head.substring(head.length - 2));
    head = head.substring(0, head.length - 2);
  }
  parts.insert(0, head);
  return parts.join(',');
}

String _enIn(num n, {required int minDecimals, required int maxDecimals}) {
  final v = n.isFinite ? n.toDouble() : 0.0;
  final fixed = v.abs().toStringAsFixed(maxDecimals);
  final dot = fixed.indexOf('.');
  final whole = dot < 0 ? fixed : fixed.substring(0, dot);
  var frac = dot < 0 ? '' : fixed.substring(dot + 1);
  while (frac.length > minDecimals && frac.endsWith('0')) {
    frac = frac.substring(0, frac.length - 1);
  }
  final sign = v < 0 ? '-' : '';
  return '$sign${_group(whole)}${frac.isEmpty ? '' : '.$frac'}';
}

String inr(num n) => _enIn(r2(n.isFinite ? n : 0), minDecimals: 2, maxDecimals: 2);
String inr0(num n) => _enIn(_jsRound(n.toDouble()), minDecimals: 0, maxDecimals: 0);
String rupee(num n) => '\u20B9${inr(n)}';
String qtyFmt(num n) => _enIn(n, minDecimals: 0, maxDecimals: 3);

/// Place of supply decides the split: same state is CGST + SGST, different state is IGST.
InvoiceCalc calcInvoice({required List<InvoiceItem> items, required String mode, required String bizState, required String custState}) {
  final gst = mode == 'gst';
  final inter = gst && bizState.isNotEmpty && custState.isNotEmpty && bizState != custState;
  final lines = [
    for (final it in items)
      () {
        final gross = r2(it.qty * it.rate);
        final disc = r2(gross * it.discount / 100);
        final taxable = r2(gross - disc);
        final gstRate = gst ? it.gst : 0.0;
        final tax = r2(taxable * gstRate / 100);
        final half = r2(tax / 2);
        return CalcLine(
          item: it,
          gross: gross,
          disc: disc,
          taxable: taxable,
          gstRate: gstRate,
          igst: inter ? tax : 0,
          cgst: inter ? 0 : half,
          sgst: inter ? 0 : r2(tax - half),
          tax: tax,
          amount: r2(taxable + tax),
        );
      }(),
  ];
  double sum(double Function(CalcLine) f) => r2(lines.fold<double>(0, (a, l) => a + f(l)));
  final taxable = sum((l) => l.taxable);
  final tax = sum((l) => l.tax);
  final total = r2(taxable + tax);
  final grand = _jsRound(total);

  final hsn = <String, HsnRow>{};
  for (final l in lines) {
    final code = l.item.hsn.isEmpty ? '-' : l.item.hsn;
    final key = '$code|${l.gstRate}';
    final row = hsn[key] ?? HsnRow(hsn: code, rate: l.gstRate);
    hsn[key] = HsnRow(
      hsn: code,
      rate: l.gstRate,
      taxable: r2(row.taxable + l.taxable),
      cgst: r2(row.cgst + l.cgst),
      sgst: r2(row.sgst + l.sgst),
      igst: r2(row.igst + l.igst),
    );
  }
  return InvoiceCalc(
    lines: lines,
    inter: inter,
    gst: gst,
    gross: sum((l) => l.gross),
    discount: sum((l) => l.disc),
    taxable: taxable,
    cgst: sum((l) => l.cgst),
    sgst: sum((l) => l.sgst),
    igst: sum((l) => l.igst),
    tax: tax,
    total: total,
    roundOff: r2(grand - total),
    grand: grand,
    hsn: hsn.values.toList(),
  );
}

const _ones = [
  '',
  'One',
  'Two',
  'Three',
  'Four',
  'Five',
  'Six',
  'Seven',
  'Eight',
  'Nine',
  'Ten',
  'Eleven',
  'Twelve',
  'Thirteen',
  'Fourteen',
  'Fifteen',
  'Sixteen',
  'Seventeen',
  'Eighteen',
  'Nineteen',
];
const _tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];
String _below100(int n) => n < 20 ? _ones[n] : '${_tens[n ~/ 10]}${n % 10 != 0 ? ' ${_ones[n % 10]}' : ''}';
String _below1000(int n) => n >= 100
    ? '${n ~/ 100 < 20 ? _ones[n ~/ 100] : _below1000(n ~/ 100)} Hundred${n % 100 != 0 ? ' ${_below100(n % 100)}' : ''}'
    : _below100(n);

String amountInWords(num amount) {
  final total = _jsRound(amount * 100).toInt();
  var rupees = total ~/ 100;
  final paise = total % 100;
  if (rupees == 0 && paise == 0) return 'Zero Rupees Only';
  final parts = <String>[];
  final crore = rupees ~/ 10000000;
  rupees %= 10000000;
  final lakh = rupees ~/ 100000;
  rupees %= 100000;
  final thousand = rupees ~/ 1000;
  rupees %= 1000;
  if (crore > 0) parts.add('${_below1000(crore)} Crore');
  if (lakh > 0) parts.add('${_below100(lakh)} Lakh');
  if (thousand > 0) parts.add('${_below100(thousand)} Thousand');
  if (rupees > 0) parts.add(_below1000(rupees));
  final rs = parts.isEmpty ? '' : '${parts.join(' ')} Rupees';
  final ps = paise > 0 ? '${rs.isEmpty ? '' : ' and '}${_below100(paise)} Paise' : '';
  return '$rs$ps Only';
}

String _pad2(int n) => '$n'.padLeft(2, '0');
String isoDate(DateTime d) => '${d.year}-${_pad2(d.month)}-${_pad2(d.day)}';

/// The current wall-clock time in India, whatever the device time zone.
DateTime nowIst([DateTime? now]) => (now ?? DateTime.now()).toUtc().add(const Duration(hours: 5, minutes: 30));

/// Today's date in IST. (The React app used the UTC date, a day behind before 5:30 AM.)
String todayISO([DateTime? now]) => isoDate(nowIst(now));

/// Indian financial year, April to March, e.g. 2026-27.
String fyOf(String iso) {
  final d = DateTime.parse(iso);
  final y = d.year + (d.month >= 4 ? 0 : -1);
  return '$y-${_pad2((y + 1) % 100)}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];
String fmtDate(String iso) {
  if (iso.isEmpty) return '';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final local = d.isUtc ? nowIst(d) : d;
  return '${_pad2(local.day)} ${_months[local.month - 1]} ${local.year}';
}

String invoiceNumber(String prefix, int n) => '$prefix${'$n'.padLeft(3, '0')}';

double paidOf(Invoice inv) => r2(inv.payments.fold<double>(0, (a, p) => a + p.amount));
double dueOf(Invoice inv) => r2(max(0.0, inv.calc.grand - paidOf(inv)));

enum PayStatus {
  paid('Paid'),
  partial('Partial'),
  pending('Pending');

  const PayStatus(this.label);
  final String label;
}

PayStatus statusOf(Invoice inv) {
  final paid = paidOf(inv);
  if (paid >= inv.calc.grand && inv.calc.grand > 0) return PayStatus.paid;
  return paid > 0 ? PayStatus.partial : PayStatus.pending;
}

final Random _rng = Random();
String uid([String prefix = 'id']) {
  final r = List.generate(6, (_) => _rng.nextInt(36).toRadixString(36)).join();
  final t = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  return '${prefix}_$r${t.substring(t.length - 4)}';
}
