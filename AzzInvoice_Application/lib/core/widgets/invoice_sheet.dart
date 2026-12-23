// components/InvoiceSheet.jsx: the bill, as cotton stationery.
// Used live in Create Bill and as the final preview.
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/business.dart';
import '../models/invoice.dart';
import '../services/gst.dart';
import '../theme/app_theme.dart';
import 'stock_surface.dart';

/// Sheet-only colours of tokens.css (not part of [AppColors]).
abstract final class SheetColors {
  static const gain = Color(0xFF005F2E); // oklch(42% 0.12 155)
  static const info = Color(0xFF07519D); // oklch(44% 0.14 255)
  static const hl = Color(0xFFD5F9E0); // oklch(95% 0.05 155)
  static const paid = Color(0xFFBA4A34); // oklch(55.5% 0.15 33)
}

/// JavaScript's String(number) for the few places the sheet prints a raw value.
String _numText(num n) {
  final v = n.toDouble();
  if (!v.isFinite) return '0';
  if (v == v.truncateToDouble()) return v.toInt().toString();
  return v.toString();
}

ImageProvider? _qrImage(String src) {
  if (src.isEmpty) return null;
  if (src.startsWith('data:image')) {
    final i = src.indexOf(',');
    if (i < 0) return null;
    try {
      return MemoryImage(base64Decode(src.substring(i + 1)));
    } catch (_) {
      return null;
    }
  }
  if (src.startsWith('http://') || src.startsWith('https://')) return NetworkImage(src);
  return null;
}

class InvoiceSheet extends StatelessWidget {
  const InvoiceSheet({super.key, required this.inv, required this.biz, this.paper = 'a4', this.live = false});

  final Invoice inv;
  final Business biz;

  /// 'a4' or 'thermal'.
  final String paper;

  /// True in the Create Bill preview: no Paid stamp.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gst = inv.mode == 'gst';
    final sheetTheme = theme.copyWith(extensions: [AppColors.sheet]);
    return Theme(
      data: sheetTheme,
      child: Builder(
        builder: (context) {
          final c = context.colors;
          final pad = MediaQuery.sizeOf(context).width >= Breakpoints.sm ? Space.lg : Space.md;
          Widget sheet = StockSurface(
            padding: EdgeInsets.all(pad),
            child: DefaultTextStyle.merge(
              style: AppText.body(c.print, size: FontSizes.sm, height: 1.45),
              child: LayoutBuilder(builder: (context, box) => _content(context, box.maxWidth)),
            ),
          );
          if (paper == 'thermal') {
            sheet = Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 320), child: sheet),
            );
          }
          if (!live && statusOf(inv) == PayStatus.paid) {
            sheet = Stack(
              children: [
                sheet,
                Positioned.fill(
                  child: IgnorePointer(
                    child: Padding(
                      padding: const EdgeInsets.only(right: Space.lg),
                      child: Align(
                        alignment: const Alignment(1, -0.32),
                        child: Transform.rotate(
                          angle: -9 * math.pi / 180,
                          child: Text(
                            'Paid',
                            style: AppText.body(
                              SheetColors.paid,
                              size: FontSizes.x2l,
                              weight: FontWeight.w600,
                              height: 1,
                            ).copyWith(letterSpacing: -0.03 * FontSizes.x2l),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          return Semantics(
            container: true,
            label: '${gst ? 'Tax invoice' : 'Bill'} ${inv.number}',
            child: sheet,
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context, double innerW) {
    final c = context.colors;
    final gst = inv.mode == 'gst';
    final k = inv.calc;
    final hasLines = k.lines.isNotEmpty;
    final thermal = paper == 'thermal';
    final hideDisc = paper == 'a4' && innerW <= 480;

    TextStyle body(Color color, {double size = FontSizes.sm, FontWeight weight = FontWeight.w400}) =>
        AppText.body(color, size: size, weight: weight, height: 1.45);
    TextStyle mono(Color color, {double size = FontSizes.sm, FontWeight? weight}) =>
        AppText.mono(color, size: size, height: 1.45).copyWith(fontWeight: weight);

    Widget metaPair(String label, String value) => Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$label ', style: body(c.muted)),
          TextSpan(text: value, style: mono(c.muted)),
        ],
      ),
    );

    // ---- head ----
    final idBlock = Column(
      crossAxisAlignment: thermal ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      spacing: Space.x3s,
      children: [
        Text(gst ? 'Tax invoice' : 'Bill', style: body(c.print, size: FontSizes.md, weight: FontWeight.w600)),
        Text(inv.number, style: mono(SheetColors.info, size: FontSizes.md, weight: FontWeight.w500)),
        Text(fmtDate(inv.date), style: body(c.print)),
        if (inv.vehicle.isNotEmpty)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Vehicle ', style: body(c.print)),
                TextSpan(text: inv.vehicle, style: mono(c.print)),
              ],
            ),
          ),
      ],
    );
    final bizMeta = <Widget>[
      if (biz.gstin.isNotEmpty && !biz.nonGst) metaPair('GSTIN', biz.gstin),
      if (biz.phone.isNotEmpty) metaPair('Phone', biz.phone),
    ];
    final bizBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(biz.name.isEmpty ? 'Your shop name' : biz.name, style: AppText.h2(c.print, size: FontSizes.lg)),
        if (biz.address.isNotEmpty) Text(biz.address, style: body(c.print)),
        if (bizMeta.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Space.x3s),
            child: Wrap(spacing: Space.md, runSpacing: Space.x3s, children: bizMeta),
          ),
      ],
    );
    final head = Container(
      padding: const EdgeInsets.only(bottom: Space.md),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.print))),
      child: thermal
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: Space.md, children: [bizBlock, idBlock])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.md,
              children: [Expanded(child: bizBlock), idBlock],
            ),
    );

    // ---- bill to ----
    final cust = inv.customer;
    final toMeta = <Widget>[
      if (cust.gstin.isNotEmpty) metaPair('GSTIN', cust.gstin),
      if (cust.stateCode.isNotEmpty)
        Text('State ${cust.stateCode}, ${kStates[cust.stateCode] ?? ''}', style: body(c.muted)),
      if (cust.phone.isNotEmpty) metaPair('Phone', cust.phone),
    ];
    final billTo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Bill to', style: AppText.h3(c.muted, size: FontSizes.sm)),
        const SizedBox(height: Space.x3s),
        if (cust.legalName.isNotEmpty) ...[
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: cust.legalName, style: body(c.print, weight: FontWeight.w600)),
                if (cust.tradeName.isNotEmpty && cust.tradeName != cust.legalName)
                  TextSpan(text: ' (${cust.tradeName})', style: body(c.print)),
              ],
            ),
          ),
          if (cust.address.isNotEmpty) Text(cust.address, style: body(c.print)),
          if (toMeta.isNotEmpty) Wrap(spacing: Space.md, runSpacing: Space.x3s, children: toMeta),
        ] else
          Text('Customer details appear here as you type them.', style: body(c.muted)),
      ],
    );

    // ---- items ----
    final showDisc = !thermal && !hideDisc;

    Widget thCell(String label, {bool right = false, bool first = false, bool last = false}) => Container(
      padding: EdgeInsets.fromLTRB(first ? 0 : Space.xs, Space.x2s, last ? 0 : Space.xs, Space.x2s),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.print))),
      alignment: right ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(label, maxLines: 1, style: body(c.muted, size: FontSizes.xs, weight: FontWeight.w500)),
    );

    Widget tdCell(Widget child, {bool right = false, bool first = false, bool last = false}) => Container(
      padding: EdgeInsets.fromLTRB(first ? 0 : Space.xs, Space.xs, last ? 0 : Space.xs, Space.xs),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rule))),
      alignment: right ? Alignment.topRight : Alignment.topLeft,
      child: child,
    );

    Widget itemsTable = const SizedBox.shrink();
    {
      final f = showDisc ? const [5, 1, 2, 1, 2] : const [5, 1, 2, 2];
      Widget row(List<Widget> cells) => IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
          );
      final header = row([
        Expanded(flex: f[0], child: thCell('Item', first: true)),
        Expanded(flex: f[1], child: thCell('Qty', right: true)),
        Expanded(flex: f[2], child: thCell('Rate', right: true)),
        if (showDisc) Expanded(flex: f[3], child: thCell('Disc.', right: true)),
        Expanded(flex: showDisc ? f[4] : f[3], child: thCell('Amount', right: true, last: true)),
      ]);
      if (!hasLines) {
        itemsTable = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Container(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rule))),
              child: Text('Items you add land here.', style: body(c.muted)),
            ),
          ],
        );
      } else {
        itemsTable = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            for (final l in k.lines)
              row([
                Expanded(
                  flex: f[0],
                  child: tdCell(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l.item.name.isEmpty ? 'Item' : l.item.name,
                          style: body(c.print, weight: FontWeight.w600),
                        ),
                        if (_lineSub(l, gst).isNotEmpty)
                          Text(_lineSub(l, gst), style: body(c.muted, size: FontSizes.xs)),
                        if (gst)
                          Text(
                            _lineGst(l, k.inter),
                            style: body(SheetColors.info, size: FontSizes.xs, weight: FontWeight.w600),
                          ),
                      ],
                    ),
                    first: true,
                  ),
                ),
                Expanded(
                  flex: f[1],
                  child: tdCell(Text(qtyFmt(l.item.qty), maxLines: 1, style: mono(c.print)), right: true),
                ),
                Expanded(
                  flex: f[2],
                  child: tdCell(Text(inr(l.item.rate), maxLines: 1, style: mono(c.print)), right: true),
                ),
                if (showDisc)
                  Expanded(
                    flex: f[3],
                    child: tdCell(
                      Text(
                        l.item.discount != 0 ? '${_numText(l.item.discount)}%' : '',
                        maxLines: 1,
                        style: mono(c.print),
                      ),
                      right: true,
                    ),
                  ),
                Expanded(
                  flex: showDisc ? f[4] : f[3],
                  child: tdCell(
                    Text(
                      inr(l.taxable),
                      maxLines: 1,
                      style: mono(SheetColors.gain, weight: FontWeight.w600),
                    ),
                    right: true,
                    last: true,
                  ),
                ),
              ]),
          ],
        );
      }
    }

    // ---- sum ----
    Widget? hsnTable;
    if (gst && hasLines && !thermal) {
      Widget hCell(String text, {bool head = false, bool right = false}) => Container(
        padding: head
            ? const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.x2s)
            : const EdgeInsets.all(Space.xs),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: head ? c.print : c.rule))),
        alignment: right ? Alignment.topRight : Alignment.topLeft,
        child: Text(
          text,
          maxLines: 1,
          style: head
              ? body(c.muted, size: FontSizes.xs, weight: FontWeight.w500)
              : mono(c.print, size: FontSizes.xs),
        ),
      );
      Widget hRow(List<Widget> cells) => IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
          );
      const hf = [5, 5, 3, 6];
      hsnTable = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          hRow([
            Expanded(flex: hf[0], child: hCell('HSN', head: true)),
            Expanded(flex: hf[1], child: hCell('Taxable', head: true, right: true)),
            Expanded(flex: hf[2], child: hCell('Rate', head: true, right: true)),
            Expanded(flex: hf[3], child: hCell(k.inter ? 'IGST' : 'CGST + SGST', head: true, right: true)),
          ]),
          for (final h in k.hsn)
            hRow([
              Expanded(flex: hf[0], child: hCell(h.hsn)),
              Expanded(flex: hf[1], child: hCell(inr(h.taxable), right: true)),
              Expanded(flex: hf[2], child: hCell('${_numText(h.rate)}%', right: true)),
              Expanded(flex: hf[3], child: hCell(inr(h.igst + h.cgst + h.sgst), right: true)),
            ]),
        ],
      );
    }

    final rates = <double>[];
    for (final l in k.lines) {
      if (!rates.any((r) => r == l.gstRate)) rates.add(l.gstRate);
    }
    String rateTag(String label, [double div = 1]) =>
        rates.length == 1 ? '$label @ ${_numText(rates.first / div)}%' : label;

    Widget totRow(String label, String value) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.md,
      children: [
        Expanded(child: Text(label, style: body(c.muted))),
        Text(value, style: mono(SheetColors.info, weight: FontWeight.w500)),
      ],
    );

    final totals = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: Space.x2s,
      children: [
        totRow('Subtotal', inr(k.gross)),
        if (k.discount > 0) totRow('Discount', '-${inr(k.discount)}'),
        if (gst) totRow('Taxable value', inr(k.taxable)),
        if (gst && k.inter) totRow(rateTag('IGST'), inr(k.igst)),
        if (gst && !k.inter) ...[
          totRow(rateTag('CGST', 2), inr(k.cgst)),
          totRow(rateTag('SGST', 2), inr(k.sgst)),
        ],
        if (hasLines && k.roundOff != 0)
          totRow('Round off', '${k.roundOff > 0 ? '+' : ''}${inr(k.roundOff)}'),
        Container(
          margin: const EdgeInsets.only(top: Space.x2s),
          padding: const EdgeInsets.only(top: Space.xs),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.print))),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: Space.md,
            children: [
              Expanded(
                child: Text(
                  'Total',
                  style: body(c.print, size: FontSizes.lg, weight: FontWeight.w600),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.x3s),
                decoration: BoxDecoration(
                  color: SheetColors.hl,
                  borderRadius: BorderRadius.circular(Radii.input),
                ),
                child: Text(
                  '₹${inr(k.grand)}',
                  style: mono(SheetColors.gain, size: FontSizes.lg, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    Widget sum;
    if (innerW >= 576) {
      sum = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.md,
        children: hsnTable != null
            ? [Expanded(child: hsnTable), SizedBox(width: 224, child: totals)]
            : [const Spacer(), SizedBox(width: 224, child: totals)],
      );
    } else {
      sum = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [?hsnTable, totals],
      );
    }

    // ---- words ----
    final words = hasLines
        ? Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'In words', style: body(c.print, weight: FontWeight.w600)),
                TextSpan(text: ' ${amountInWords(k.grand)}', style: body(c.print)),
              ],
            ),
          )
        : null;

    // ---- foot ----
    final payText = body(c.print);
    final showPay = biz.showBank && (biz.bank.account.isNotEmpty || biz.upi.isNotEmpty || biz.upiQr.isNotEmpty);
    Widget? pay;
    if (showPay) {
      final qr = _qrImage(biz.upiQr);
      final bank = biz.bank;
      pay = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.sm,
        children: [
          if (qr != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.input),
              child: Image(
                image: qr,
                width: 72,
                height: 72,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Pay to', style: AppText.h3(c.muted, size: FontSizes.sm)),
                const SizedBox(height: Space.x3s),
                if (bank.holder.isNotEmpty) Text(bank.holder, style: payText),
                if (bank.account.isNotEmpty)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${bank.bank} account ', style: payText),
                        TextSpan(text: bank.account, style: mono(c.print)),
                      ],
                    ),
                  ),
                if (bank.ifsc.isNotEmpty)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: 'IFSC ', style: payText),
                        TextSpan(text: bank.ifsc, style: mono(c.print)),
                      ],
                    ),
                  ),
                if (biz.upi.isNotEmpty)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: 'UPI ', style: payText),
                        TextSpan(text: biz.upi, style: mono(c.print)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    final sign = Container(
      constraints: const BoxConstraints(minWidth: 144),
      padding: const EdgeInsets.only(top: Space.xl),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.rule2))),
      alignment: Alignment.center,
      child: Text(
        'For ${biz.name.isEmpty ? 'your shop' : biz.name}',
        textAlign: TextAlign.center,
        style: body(c.muted),
      ),
    );
    final footer = Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: pay == null
          ? Align(alignment: Alignment.centerRight, child: sign)
          : innerW >= 440
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: Space.md,
              children: [Expanded(child: pay), sign],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [pay, Align(alignment: Alignment.centerRight, child: sign)],
            ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [head, billTo, itemsTable, sum, ?words, footer],
    );
  }

  String _lineSub(CalcLine l, bool gst) {
    final it = l.item;
    final parts = <String>[
      if (gst && it.hsn.isNotEmpty) 'HSN ${it.hsn}',
      if (it.pack.isNotEmpty) '${it.pack} ${it.unit}',
      if (it.discount > 0) 'Disc ${_numText(it.discount)}%',
    ];
    return parts.join(', ');
  }

  /// e.g. "GST 18% (CGST 9% + SGST 9%): ₹873.00"
  String _lineGst(CalcLine l, bool inter) {
    final rate = _numText(l.gstRate);
    final half = _numText(l.gstRate / 2);
    final split = inter ? 'IGST $rate%' : 'CGST $half% + SGST $half%';
    return 'GST $rate% ($split): ₹${inr(l.tax)}';
  }
}
