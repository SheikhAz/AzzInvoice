// lib/pdf.js: the A4 invoice PDF (jsPDF + autoTable layout and colours) and the
// thermal print PDF. Text is Helvetica, as in the web app, so no font assets are needed.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/business.dart';
import '../models/invoice.dart';
import 'gst.dart';

/// The PDF themes of `business.pdfTheme`. `band` is the dark colour (header,
/// balance bar, footer); `accent` is the light colour (table heads, text on the band).
class PdfTheme {
  const PdfTheme(this.id, this.name, this.band, this.accent);
  final String id, name;
  final List<int> band, accent;
}

const List<PdfTheme> kPdfThemes = [
  PdfTheme('green', 'Green and yellow', [0, 102, 58], [255, 232, 122]),
  PdfTheme('graphite', 'Black and grey', [34, 34, 34], [214, 214, 214]),
  PdfTheme('navy', 'Navy and gold', [20, 40, 80], [232, 196, 104]),
  PdfTheme('maroon', 'Maroon and cream', [110, 24, 40], [248, 226, 200]),
  PdfTheme('blue', 'Royal blue and sky', [23, 78, 140], [190, 224, 250]),
  PdfTheme('teal', 'Teal and mint', [14, 96, 100], [178, 236, 222]),
];

const List<int> _ink = [25, 25, 25];
const List<int> _grey = [105, 105, 105];
const List<int> _line = [208, 208, 208];

/// Blend a colour with white; t = share of the colour kept.
List<int> _tint(List<int> rgb, double t) => [for (final v in rgb) (255 - (255 - v) * t).round()];

const double _pt = PdfPageFormat.mm; // points per mm
const double _pW = 210, _pH = 297, _mL = 12, _mR = 198, _cW = 186, _foot = 12;

/// JavaScript's String(number), e.g. 18.0 -> '18', 2.5 -> '2.5'.
String _num(num n) {
  final v = n.toDouble();
  if (!v.isFinite) return '0';
  if (v == v.truncateToDouble()) return v.toInt().toString();
  return v.toString();
}

/// Helvetica only holds Latin-1; anything else becomes '?' instead of a crash.
String _latin1(String s) => s.replaceAll(RegExp(r'[^\x00-\xFF]'), '?');

PdfColor _rgb(List<int> c) => PdfColor(c[0] / 255, c[1] / 255, c[2] / 255);

/// One cell of a table (a copy of the autoTable cell styles this app uses).
class _Txt {
  const _Txt(
    this.text, {
    this.bold = false,
    this.size = 9,
    this.color = _ink,
    this.align = 'left',
    this.fill,
    this.topLine = 0,
    this.bottomLine = 0,
    this.lineColor = _line,
    this.valign = 'top',
  });

  final String text;
  final bool bold;
  final double size;
  final List<int> color;
  final String align; // left | right | center
  final List<int>? fill;
  final double topLine, bottomLine; // mm; 0 = no border
  final List<int> lineColor;
  final String valign; // top | middle
}

/// Draws A4 pages in jsPDF's coordinate system: x from the left, y from the
/// top, all in mm.
class _Art {
  _Art() : doc = PdfDocument() {
    regular = PdfFont.helvetica(doc);
    bold = PdfFont.helveticaBold(doc);
  }

  final PdfDocument doc;
  late final PdfFont regular, bold;
  final List<PdfPage> pages = [];
  late PdfGraphics g;

  PdfPage addPage() {
    final page = PdfPage(doc, pageFormat: PdfPageFormat.a4);
    pages.add(page);
    g = page.getGraphics();
    return page;
  }

  /// A new content stream on an old page (for the footers).
  void usePage(int i) => g = pages[i].getGraphics();

  double width(String s, PdfFont f, double size) => f.stringMetrics(_latin1(s)).advanceWidth * size / _pt;

  /// jsPDF splitTextToSize: greedy word wrap; new lines are kept.
  List<String> wrap(String text, PdfFont f, double size, double maxWidth) {
    final out = <String>[];
    for (final para in _latin1(text).split('\n')) {
      if (para.isEmpty) {
        out.add('');
        continue;
      }
      var line = '';
      for (final w in para.split(' ')) {
        final test = line.isEmpty ? w : '$line $w';
        if (line.isNotEmpty && width(test, f, size) > maxWidth) {
          out.add(line);
          line = w;
        } else {
          line = test;
        }
      }
      out.add(line);
    }
    return out;
  }

  void text(String s, double x, double y, {PdfFont? font, double size = 9, List<int> color = _ink, String align = 'left'}) {
    final f = font ?? regular;
    final t = _latin1(s);
    var tx = x;
    if (align == 'right') {
      tx -= width(t, f, size);
    } else if (align == 'center') {
      tx -= width(t, f, size) / 2;
    }
    g
      ..setFillColor(_rgb(color))
      ..drawString(f, size, t, tx * _pt, (_pH - y) * _pt);
  }

  void rect(double x, double y, double w, double h, List<int> color) {
    g
      ..setFillColor(_rgb(color))
      ..drawRect(x * _pt, (_pH - y - h) * _pt, w * _pt, h * _pt)
      ..fillPath();
  }

  void rrect(double x, double y, double w, double h, double r, {List<int>? fill, List<int>? stroke, double lw = 0.25}) {
    final py = (_pH - y - h) * _pt;
    if (fill != null) {
      g
        ..setFillColor(_rgb(fill))
        ..drawRRect(x * _pt, py, w * _pt, h * _pt, r * _pt, r * _pt)
        ..fillPath();
    }
    if (stroke != null) {
      g
        ..setStrokeColor(_rgb(stroke))
        ..setLineWidth(lw * _pt)
        ..drawRRect(x * _pt, py, w * _pt, h * _pt, r * _pt, r * _pt)
        ..strokePath();
    }
  }

  void line(double x1, double y1, double x2, double y2, List<int> color, double lw) {
    g
      ..setStrokeColor(_rgb(color))
      ..setLineWidth(lw * _pt)
      ..drawLine(x1 * _pt, (_pH - y1) * _pt, x2 * _pt, (_pH - y2) * _pt)
      ..strokePath();
  }

  // ---- tables (jsPDF-AutoTable, theme 'plain', line height 1.15) ----

  static const double _lineH = 1.15;
  static const double _pageTop = 40 / _pt; // autoTable's default top margin (40pt)

  double _padV = 0, _padH = 0;

  List<String> _lines(_Txt c, double colW) {
    final f = c.bold ? bold : regular;
    return wrap(c.text, f, c.size, colW - _padH + 1 / _pt);
  }

  double _rowHeight(List<_Txt> row, List<double> widths) {
    var h = 0.0;
    for (var i = 0; i < row.length; i++) {
      final c = row[i];
      final ch = _lines(c, widths[i]).length * (c.size / _pt) * _lineH + _padV;
      if (ch > h) h = ch;
    }
    return h;
  }

  void _drawRow(List<_Txt> row, List<double> widths, double left, double y, double h) {
    var x = left;
    for (var i = 0; i < row.length; i++) {
      final c = row[i];
      final w = widths[i];
      final f = c.bold ? bold : regular;
      final lines = _lines(c, w);
      if (c.fill != null) rect(x, y, w, h, c.fill!);
      if (c.topLine > 0) line(x, y, x + w, y, c.lineColor, c.topLine);
      if (c.bottomLine > 0) line(x, y + h, x + w, y + h, c.lineColor, c.bottomLine);
      final lh = (c.size / _pt) * _lineH;
      var ty = c.valign == 'middle'
          ? y + (h - _padV) / 2 + _padV / 2 + (c.size / _pt) * (2 - _lineH) - (lines.length / 2) * lh
          : y + _padV / 2 + (c.size / _pt) * (2 - _lineH);
      for (final ln in lines) {
        if (ln.isNotEmpty) {
          final tx = switch (c.align) {
            'right' => x + w - _padH / 2,
            'center' => x + (w - _padH) / 2 + _padH / 2,
            _ => x + _padH / 2,
          };
          text(ln, tx, ty, font: f, size: c.size, color: c.color, align: c.align);
        }
        ty += lh;
      }
      x += w;
    }
  }

  /// Natural width of one column (widest single line + left and right padding).
  double natural(List<_Txt> cells) {
    var w = 0.0;
    for (final c in cells) {
      final f = c.bold ? bold : regular;
      for (final ln in _latin1(c.text).split('\n')) {
        final tw = width(ln, f, c.size);
        if (tw > w) w = tw;
      }
    }
    return w;
  }

  /// autoTable 'auto' columns: natural widths, stretched or shrunk to [total].
  List<double> autoWidths(double total, List<double> natural) {
    final sum = natural.fold<double>(0, (a, b) => a + b);
    if (sum <= 0) return [for (final _ in natural) total / natural.length];
    final extra = total - sum;
    return [for (final n in natural) n + extra * (n / sum)];
  }

  /// Draws [head] then [body] from [startY] and returns the y below the table.
  /// [bottom] is the free space kept at the bottom of every page.
  double table({
    required double left,
    required double startY,
    required List<double> widths,
    required List<List<_Txt>> head,
    required List<List<_Txt>> body,
    required double bottom,
    required double padV,
    required double padH,
    bool repeatHead = true,
  }) {
    _padV = padV;
    _padH = padH;
    var y = startY;
    var headH = 0.0;
    for (final r in head) {
      headH += _rowHeight(r, widths);
    }
    void printHead() {
      for (final r in head) {
        final h = _rowHeight(r, widths);
        _drawRow(r, widths, left, y, h);
        y += h;
      }
    }

    printHead();
    final maxY = _pH - bottom;
    for (final r in body) {
      final h = _rowHeight(r, widths);
      if (y + h > maxY && y > _pageTop + (repeatHead ? headH : 0) && h <= maxY - _pageTop - (repeatHead ? headH : 0)) {
        addPage();
        y = _pageTop;
        if (repeatHead) printHead();
      }
      _drawRow(r, widths, left, y, h);
      y += h;
    }
    return y;
  }
}

/// Builds the A4 invoice PDF (port of lib/pdf.js buildInvoicePdf).
Future<Uint8List> buildInvoicePdf(Invoice inv, Business biz) async {
  final p = _Art()..addPage();
  final gst = inv.mode == 'gst';
  final k = inv.calc;
  final c = inv.customer;
  final paid = paidOf(inv);
  final due = dueOf(inv) < 0.005 ? 0.0 : dueOf(inv);
  final theme = kPdfThemes.firstWhere((t) => t.id == biz.pdfTheme, orElse: () => kPdfThemes.first);
  final band = theme.band, acc = theme.accent;
  final soft = _tint(acc, 0.35);
  final status = due <= 0 ? 'PAID' : (paid > 0 ? 'PARTLY PAID' : 'PAYMENT PENDING');
  final regular = p.regular, bold = p.bold;

  // ---------- header band ----------
  const hb = 38.0;
  p.rect(0, 0, _pW, hb, band);
  p.rect(0, hb, _pW, 1.2, acc);
  p.text(biz.name.toUpperCase(), _mL, 15, font: bold, size: 19, color: acc);
  final head = <String>[
    if (biz.address.isNotEmpty) biz.address,
    if (biz.gstin.isNotEmpty) 'GSTIN: ${biz.gstin}',
    if (biz.phone.isNotEmpty) 'Mobile: ${biz.phone}',
  ];
  var hy = 21.5;
  for (final t in head) {
    for (final ln in p.wrap(t, regular, 9, 120)) {
      p.text(ln, _mL, hy, size: 9, color: acc);
      hy += 4.6;
    }
  }
  p.text(gst ? 'TAX INVOICE' : 'BILL', _mR, 17, font: bold, size: 24, color: acc, align: 'right');
  p.text(status, _mR, 25, size: 8.5, color: acc, align: 'right');

  // ---------- bill to (left box) + invoice facts (right box) ----------
  const bt = hb + 8, gap = 6.0, pad = 4.0;
  final bw = (_cW - gap) / 2;
  final rx = _mL + bw + gap;

  final name = p.wrap(c.legalName, bold, 10.5, bw - 2 * pad);
  final sub = <String>[
    if (c.tradeName.isNotEmpty && c.tradeName != c.legalName) 'Trade name: ${c.tradeName}',
    if (c.address.isNotEmpty) c.address,
    if (c.gstin.isNotEmpty) 'GSTIN: ${c.gstin}',
    if (c.stateCode.isNotEmpty) 'State: ${c.stateCode} ${kStates[c.stateCode] ?? ''}',
    if (c.phone.isNotEmpty) 'Phone: ${c.phone}',
  ];
  final cl = <String>[];
  for (final t in sub) {
    cl.addAll(p.wrap(t, regular, 9, bw - 2 * pad));
  }

  final facts = <List<String>>[
    ['Invoice No', inv.number],
    ['Invoice Date', fmtDate(inv.date)],
    if (gst && c.stateCode.isNotEmpty) ['Place of Supply', '${c.stateCode} ${kStates[c.stateCode] ?? ''}'],
    if (inv.vehicle.isNotEmpty) ['Vehicle', inv.vehicle],
    ['Status', '${status[0]}${status.substring(1).toLowerCase()}'],
  ];

  final leftH = 9 + name.length * 4.8 + cl.length * 4.4 + 4;
  final rightH = 5 + facts.length * 6.6 + 2;
  final boxH = math.max(math.max(leftH, rightH), 30.0);

  p.rrect(_mL, bt, bw, boxH, 1.5, fill: soft, stroke: _line, lw: 0.25);
  p.rrect(rx, bt, bw, boxH, 1.5, fill: const [255, 255, 255], stroke: _line, lw: 0.25);

  p.text('BILL TO', _mL + pad, bt + 6, font: bold, size: 8, color: band);
  var ly = bt + 11.5;
  for (final ln in name) {
    p.text(ln, _mL + pad, ly, font: bold, size: 10.5);
    ly += 4.8;
  }
  for (final ln in cl) {
    p.text(ln, _mL + pad, ly, size: 9);
    ly += 4.4;
  }

  for (var i = 0; i < facts.length; i++) {
    final fy = bt + 8 + i * 6.6;
    final strong = i == 0;
    p.text(facts[i][0], rx + pad, fy, size: 9, color: _grey);
    p.text(
      p.wrap(facts[i][1], bold, strong ? 11.5 : 9, bw - 2 * pad - 32).first,
      rx + bw - pad,
      fy,
      font: bold,
      size: strong ? 11.5 : 9,
      align: 'right',
    );
    if (i < facts.length - 1) p.line(rx + pad, fy + 2.4, rx + bw - pad, fy + 2.4, _line, 0.15);
  }

  var y = bt + boxH + 7;

  // ---------- items table (full width) ----------
  String split(double r) => k.inter ? 'IGST ${_num(r)}%' : 'CGST ${_num(r / 2)}% + SGST ${_num(r / 2)}%';
  final rates = <double>[];
  for (final l in k.lines) {
    if (!rates.any((r) => r == l.gstRate)) rates.add(l.gstRate);
  }
  String rateTag(String label, [double div = 1]) => rates.length == 1 ? '$label @ ${_num(rates.first / div)}%' : label;

  final headLabels = gst
      ? const ['#', 'Description', 'HSN', 'Qty', 'Rate', 'Disc %', 'Taxable', 'GST %', 'Amount']
      : const ['#', 'Description', 'Qty', 'Rate', 'Disc %', 'Amount'];
  final aligns = gst
      ? const ['center', 'left', 'center', 'right', 'right', 'right', 'right', 'right', 'right']
      : const ['center', 'left', 'right', 'right', 'right', 'right'];
  final widths = gst ? const [9.0, 46.0, 18.0, 13.0, 22.0, 14.0, 24.0, 14.0, 26.0] : const [10.0, 80.0, 18.0, 28.0, 18.0, 32.0];

  _Txt cell(String t, String align, {List<int>? fill}) =>
      _Txt(t, size: 9, align: align, valign: 'middle', fill: fill, bottomLine: 0.1);

  final body = <List<_Txt>>[];
  for (var i = 0; i < k.lines.length; i++) {
    final l = k.lines[i];
    final it = l.item;
    final nm =
        '${it.name}${it.pack.isNotEmpty ? '  (${it.pack} ${it.unit})' : ''}${gst ? '\nGST ${_num(l.gstRate)}% (${split(l.gstRate)})' : ''}';
    final fill = i.isOdd ? const [248, 248, 248] : null;
    body.add(
      gst
          ? [
              cell('${i + 1}', aligns[0], fill: fill),
              cell(nm, aligns[1], fill: fill),
              cell(it.hsn, aligns[2], fill: fill),
              cell(qtyFmt(it.qty), aligns[3], fill: fill),
              cell(inr(it.rate), aligns[4], fill: fill),
              cell(_num(it.discount), aligns[5], fill: fill),
              cell(inr(l.taxable), aligns[6], fill: fill),
              cell(_num(l.gstRate), aligns[7], fill: fill),
              cell(inr(l.amount), aligns[8], fill: fill),
            ]
          : [
              cell('${i + 1}', aligns[0], fill: fill),
              cell(nm, aligns[1], fill: fill),
              cell(qtyFmt(it.qty), aligns[2], fill: fill),
              cell(inr(it.rate), aligns[3], fill: fill),
              cell(_num(it.discount), aligns[4], fill: fill),
              cell(inr(l.taxable), aligns[5], fill: fill),
            ],
    );
  }

  final header = <_Txt>[
    for (var i = 0; i < headLabels.length; i++)
      _Txt(headLabels[i], bold: true, size: 8.5, color: acc, align: aligns[i], fill: band, valign: 'middle'),
  ];

  y = p.table(
        left: _mL,
        startY: y,
        widths: widths,
        head: [header],
        body: body,
        bottom: _foot + 6,
        padV: 5.2,
        padH: 4.0,
      ) +
      7;

  // keep totals + words + signature together on one page
  if (y > _pH - _foot - 95) {
    p.addPage();
    y = 18;
  }
  final top = y;

  // ---------- right column: totals ----------
  const tw = 88.0;
  final tx = _mR - tw;
  final rows = <List<String>>[
    ['Subtotal', inr(k.gross)],
    if (k.discount > 0) ['Discount', '- ${inr(k.discount)}'],
    if (gst) ...[
      ['Taxable value', inr(k.taxable)],
      if (k.inter) [rateTag('IGST'), inr(k.igst)] else ...[
        [rateTag('CGST', 2), inr(k.cgst)],
        [rateTag('SGST', 2), inr(k.sgst)],
      ],
    ],
    if (k.roundOff != 0) ['Round off', '${k.roundOff > 0 ? '+ ' : '- '}${inr(k.roundOff.abs())}'],
    ['Total', 'Rs. ${inr(k.grand)}'],
    if (paid > 0)
      [
        'Paid${inv.payments.isNotEmpty && inv.payments.first.date.isNotEmpty ? ' (${fmtDate(inv.payments.first.date)})' : ''}',
        'Rs. ${inr(paid)}',
      ],
  ];
  final totBody = <List<_Txt>>[
    for (final r in rows)
      [
        _Txt(r[0], bold: r[0] == 'Total', size: r[0] == 'Total' ? 10.5 : 9.5, color: r[0] == 'Total' ? _ink : _grey, topLine: r[0] == 'Total' ? 0.3 : 0, lineColor: const [150, 150, 150]),
        _Txt(r[1], bold: r[0] == 'Total', size: r[0] == 'Total' ? 10.5 : 9.5, align: 'right', topLine: r[0] == 'Total' ? 0.3 : 0, lineColor: const [150, 150, 150]),
      ],
  ];
  final totWidths = p.autoWidths(
    tw,
    [
      p.natural([for (final r in totBody) r[0]]) + 4.0,
      p.natural([for (final r in totBody) r[1]]) + 4.0,
    ],
  );
  final ty0 = p.table(
    left: tx,
    startY: top,
    widths: totWidths,
    head: const [],
    body: totBody,
    bottom: 0,
    padV: 3.6,
    padH: 4.0,
  );
  var ty = ty0 + 3;

  // balance due bar
  p.rrect(tx, ty, tw * 0.5, 11, 5.5, fill: band);
  p.rect(tx + 8, ty, tw * 0.5 - 8, 11, band);
  p.rect(tx + tw * 0.5, ty, tw * 0.5, 11, acc);
  p.text('Balance Due', tx + tw * 0.5 - 4, ty + 7.2, font: bold, size: 10, color: acc, align: 'right');
  p.text('Rs. ${inr(due)}', _mR - 3, ty + 7.3, font: bold, size: 12, color: band, align: 'right');
  ty += 11;

  // ---------- left column: words, HSN summary, payment details ----------
  final lw = tx - _mL - 8;
  var ly2 = top;
  p.text('AMOUNT IN WORDS', _mL, ly2 + 3, font: bold, size: 8, color: band);
  final wl = p.wrap(amountInWords(k.grand), regular, 9.5, lw);
  final wlh = 9.5 * 1.15 / _pt;
  for (var i = 0; i < wl.length; i++) {
    p.text(wl[i], _mL, ly2 + 8.5 + i * wlh, size: 9.5);
  }
  ly2 += 8.5 + wl.length * 4.6 + 5;

  if (gst && k.hsn.isNotEmpty) {
    p.text('TAX SUMMARY (HSN)', _mL, ly2 + 3, font: bold, size: 8, color: band);
    final hHead = <List<_Txt>>[
      [
        _Txt('HSN', bold: true, size: 8.5, color: band, fill: soft),
        _Txt('Taxable', bold: true, size: 8.5, color: band, align: 'right', fill: soft),
        _Txt(k.inter ? 'IGST' : 'CGST + SGST', bold: true, size: 8.5, color: band, align: 'right', fill: soft),
      ],
    ];
    final hBody = <List<_Txt>>[
      for (final h in k.hsn)
        [
          _Txt('${h.hsn} @ ${_num(h.rate)}%', size: 8.5, bottomLine: 0.1),
          _Txt(inr(h.taxable), size: 8.5, align: 'right', bottomLine: 0.1),
          _Txt(inr(h.igst + h.cgst + h.sgst), size: 8.5, align: 'right', bottomLine: 0.1),
        ],
    ];
    final hW = p.autoWidths(lw, [
      p.natural([for (final r in [...hHead, ...hBody]) r[0]]) + 3.2,
      p.natural([for (final r in [...hHead, ...hBody]) r[1]]) + 3.2,
      p.natural([for (final r in [...hHead, ...hBody]) r[2]]) + 3.2,
    ]);
    ly2 = p.table(
          left: _mL,
          startY: ly2 + 5,
          widths: hW,
          head: hHead,
          body: hBody,
          bottom: 0,
          padV: 3.2,
          padH: 3.2,
          repeatHead: false,
        ) +
        6;
  }

  if (biz.showBank && (biz.bank.account.isNotEmpty || biz.upi.isNotEmpty)) {
    final bl = <List<String>>[
      if (biz.bank.holder.isNotEmpty) ['A/c holder', biz.bank.holder],
      if (biz.bank.bank.isNotEmpty) ['Bank', biz.bank.bank],
      if (biz.bank.account.isNotEmpty) ['A/c no.', biz.bank.account],
      if (biz.bank.ifsc.isNotEmpty) ['IFSC', biz.bank.ifsc],
      if (biz.upi.isNotEmpty) ['UPI', biz.upi],
    ];
    final bh = 9 + bl.length * 4.6;
    p.rrect(_mL, ly2, lw, bh, 1.5, fill: soft, stroke: _line, lw: 0.25);
    p.text('PAYMENT DETAILS', _mL + 3.5, ly2 + 5.5, font: bold, size: 8, color: band);
    for (var i = 0; i < bl.length; i++) {
      final by = ly2 + 10.5 + i * 4.6;
      p.text(bl[i][0], _mL + 3.5, by, size: 8.5, color: _grey);
      p.text(bl[i][1], _mL + 24, by, font: bold, size: 8.5);
    }
    ly2 += bh + 4;
  }

  // ---------- signatory (right, under totals) ----------
  var sy = math.max(ty, ly2) + 14;
  if (sy > _pH - _foot - 28) {
    p.addPage();
    sy = 30;
  }
  p.text('For ${biz.name.toUpperCase()}', _mR, sy, font: bold, size: 9, color: _grey, align: 'right');
  p.line(_mR - 56, sy + 15, _mR, sy + 15, _grey, 0.25);
  p.text('Authorized Signatory', _mR, sy + 20, font: bold, size: 9, align: 'right');
  p.text('Thank you for your business.', _mL, sy + 20, size: 8, color: _grey);

  // ---------- footer band + page numbers on every page ----------
  final pages = p.pages.length;
  for (var i = 0; i < pages; i++) {
    p.usePage(i);
    p.rect(0, _pH - _foot, _pW, _foot, band);
    p.text('This is a computer generated invoice.', _mL, _pH - 4.6, size: 8, color: acc);
    p.text('Invoice ${inv.number}   |   Page ${i + 1} of $pages', _mR, _pH - 4.6, size: 8, color: acc, align: 'right');
  }

  return p.doc.save();
}

/// The PDF file name: `Invoice <number with unsafe characters replaced>.pdf`.
String invoiceFileName(Invoice inv) => 'Invoice ${inv.number.replaceAll(RegExp(r'[^0-9A-Za-z.-]+'), '-')}.pdf';

/// The 80mm thermal print of the on-screen thermal sheet (same content, no
/// colours, page height fits the content).
Future<Uint8List> buildThermalInvoicePdf(Invoice inv, Business biz) async {
  const mm = PdfPageFormat.mm;
  const ink = PdfColor.fromInt(0x000000);
  const grey = PdfColor.fromInt(0xFF615955);
  const ruleColor = PdfColor.fromInt(0xFFD0D0D0);
  const paidColor = PdfColor.fromInt(0xFFBA4A34);
  final gst = inv.mode == 'gst';
  final k = inv.calc;
  final c = inv.customer;
  final paid = paidOf(inv);
  final hasLines = k.lines.isNotEmpty;
  final rates = <double>[];
  for (final l in k.lines) {
    if (!rates.any((r) => r == l.gstRate)) rates.add(l.gstRate);
  }
  String rateTag(String label, [double div = 1]) => rates.length == 1 ? '$label @ ${_num(rates.first / div)}%' : label;

  pw.TextStyle s(double size, {bool bold = false, PdfColor color = ink}) =>
      pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color);
  pw.Widget gap(double h) => pw.SizedBox(height: h * mm);
  pw.Widget rule({double width = 0.6, PdfColor color = ink}) => pw.Container(height: width, color: color);

  final shopName = biz.name.isEmpty ? 'Your shop name' : biz.name;
  final payShow = biz.showBank && (biz.bank.account.isNotEmpty || biz.upi.isNotEmpty || biz.upiQr.isNotEmpty);

  pw.Widget cell(pw.Widget child, {bool right = false, bool head = false}) => pw.Container(
    padding: pw.EdgeInsets.symmetric(vertical: (head ? 1.0 : 1.2) * mm, horizontal: 0.6 * mm),
    decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: head ? ink : ruleColor, width: head ? 0.6 : 0.3))),
    alignment: right ? pw.Alignment.topRight : pw.Alignment.topLeft,
    child: child,
  );

  pw.MemoryImage? qr;
  if (payShow && biz.upiQr.startsWith('data:image')) {
    final i = biz.upiQr.indexOf(',');
    if (i > 0) {
      try {
        qr = pw.MemoryImage(base64Decode(biz.upiQr.substring(i + 1)));
      } catch (_) {
        qr = null;
      }
    }
  }

  final items = <pw.TableRow>[
    pw.TableRow(
      children: [
        cell(pw.Text('Item', style: s(8, bold: true, color: grey)), head: true),
        cell(pw.Text('Qty', style: s(8, bold: true, color: grey)), right: true, head: true),
        cell(pw.Text('Rate', style: s(8, bold: true, color: grey)), right: true, head: true),
        cell(pw.Text('Amount', style: s(8, bold: true, color: grey)), right: true, head: true),
      ],
    ),
    for (final l in k.lines)
      pw.TableRow(
        children: [
          cell(
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(l.item.name.isEmpty ? 'Item' : l.item.name, style: s(8.5, bold: true)),
                if (_lineSub(l, gst).isNotEmpty) pw.Text(_lineSub(l, gst), style: s(7.5, color: grey)),
              ],
            ),
          ),
          cell(pw.Text(qtyFmt(l.item.qty), style: s(8.5)), right: true),
          cell(pw.Text(inr(l.item.rate), style: s(8.5)), right: true),
          cell(pw.Text(inr(l.taxable), style: s(8.5, bold: true)), right: true),
        ],
      ),
  ];

  pw.Widget totRow(String label, String value) => pw.Padding(
    padding: pw.EdgeInsets.symmetric(vertical: 0.7 * mm),
    child: pw.Row(
      children: [
        pw.Expanded(child: pw.Text(label, style: s(9, color: grey))),
        pw.Text(value, style: s(9)),
      ],
    ),
  );

  final doc = pw.Document();
  doc.addPage(
    pw.Page(
      pageFormat: const PdfPageFormat(80 * mm, double.infinity, marginAll: 3 * mm),
      theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold()),
      build: (_) => pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(shopName, style: s(13, bold: true)),
          if (biz.address.isNotEmpty) pw.Text(biz.address, style: s(8.5)),
          if (biz.gstin.isNotEmpty && !biz.nonGst) pw.Text('GSTIN ${biz.gstin}', style: s(8.5)),
          if (biz.phone.isNotEmpty) pw.Text('Phone ${biz.phone}', style: s(8.5)),
          gap(4),
          pw.Text(gst ? 'Tax invoice' : 'Bill', style: s(11, bold: true)),
          pw.Text(inv.number, style: s(10, bold: true)),
          pw.Text(fmtDate(inv.date), style: s(8.5)),
          if (inv.vehicle.isNotEmpty) pw.Text('Vehicle ${inv.vehicle}', style: s(8.5)),
          gap(3),
          rule(),
          gap(3),
          pw.Text('BILL TO', style: s(7.5, bold: true, color: grey)),
          if (c.legalName.isNotEmpty) ...[
            pw.Text(
              '${c.legalName}${c.tradeName.isNotEmpty && c.tradeName != c.legalName ? ' (${c.tradeName})' : ''}',
              style: s(10, bold: true),
            ),
            if (c.address.isNotEmpty) pw.Text(c.address, style: s(8.5)),
            if (c.gstin.isNotEmpty) pw.Text('GSTIN ${c.gstin}', style: s(8.5)),
            if (c.stateCode.isNotEmpty) pw.Text('State ${c.stateCode}, ${kStates[c.stateCode] ?? ''}', style: s(8.5, color: grey)),
            if (c.phone.isNotEmpty) pw.Text('Phone ${c.phone}', style: s(8.5)),
          ],
          gap(3),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(),
              1: pw.FixedColumnWidth(10 * mm),
              2: pw.FixedColumnWidth(16 * mm),
              3: pw.FixedColumnWidth(19 * mm),
            },
            children: items,
          ),
          gap(3),
          totRow('Subtotal', inr(k.gross)),
          if (k.discount > 0) totRow('Discount', '-${inr(k.discount)}'),
          if (gst) totRow('Taxable value', inr(k.taxable)),
          if (gst && k.inter) totRow(rateTag('IGST'), inr(k.igst)),
          if (gst && !k.inter) ...[totRow(rateTag('CGST', 2), inr(k.cgst)), totRow(rateTag('SGST', 2), inr(k.sgst))],
          if (hasLines && k.roundOff != 0) totRow('Round off', '${k.roundOff > 0 ? '+' : ''}${inr(k.roundOff)}'),
          gap(1.5),
          rule(width: 0.6),
          gap(1.5),
          pw.Row(
            children: [
              pw.Expanded(child: pw.Text('Total', style: s(12, bold: true))),
              pw.Text('Rs. ${inr(k.grand)}', style: s(12, bold: true)),
            ],
          ),
          if (paid > 0)
            pw.Padding(
              padding: pw.EdgeInsets.only(top: 1.5 * mm),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      'Paid${inv.payments.isNotEmpty && inv.payments.first.date.isNotEmpty ? ' (${fmtDate(inv.payments.first.date)})' : ''}',
                      style: s(9, color: grey),
                    ),
                  ),
                  pw.Text('Rs. ${inr(paid)}', style: s(9)),
                ],
              ),
            ),
          if (statusOf(inv) == PayStatus.paid)
            pw.Padding(
              padding: pw.EdgeInsets.only(top: 2 * mm),
              child: pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  'PAID',
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: paidColor, letterSpacing: 1),
                ),
              ),
            ),
          if (hasLines) ...[
            gap(3),
            pw.Text('In words ${amountInWords(k.grand)}', style: s(8.5)),
          ],
          if (payShow) ...[
            gap(3),
            pw.Text('Pay to', style: s(7.5, bold: true, color: grey)),
            if (biz.bank.holder.isNotEmpty) pw.Text(biz.bank.holder, style: s(8.5)),
            if (biz.bank.account.isNotEmpty) pw.Text('${biz.bank.bank} account ${biz.bank.account}', style: s(8.5)),
            if (biz.bank.ifsc.isNotEmpty) pw.Text('IFSC ${biz.bank.ifsc}', style: s(8.5)),
            if (biz.upi.isNotEmpty) pw.Text('UPI ${biz.upi}', style: s(8.5)),
            if (qr != null)
              pw.Padding(
                padding: pw.EdgeInsets.only(top: 1.5 * mm),
                child: pw.Align(
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Image(qr, width: 19 * mm, height: 19 * mm),
                ),
              ),
          ],
          gap(6),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              width: 42 * mm,
              padding: pw.EdgeInsets.only(top: 5 * mm),
              decoration: pw.BoxDecoration(
                border: pw.Border(top: pw.BorderSide(color: ruleColor, width: 0.4)),
              ),
              child: pw.Text(
                'For $shopName',
                textAlign: pw.TextAlign.center,
                style: s(8.5, color: grey),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

String _lineSub(CalcLine l, bool gst) {
  final it = l.item;
  final parts = <String>[
    if (gst && it.hsn.isNotEmpty) 'HSN ${it.hsn}',
    if (it.pack.isNotEmpty) '${it.pack} ${it.unit}',
    if (gst) 'GST ${_num(l.gstRate)}%',
    if (it.discount > 0) 'Disc ${_num(it.discount)}%',
  ];
  return parts.join(', ');
}
