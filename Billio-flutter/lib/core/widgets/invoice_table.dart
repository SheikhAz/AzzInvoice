// components/InvoiceTable.jsx. Columns when there is room, stacked rows below 704 wide.
import 'package:material_ui/material_ui.dart';

import '../models/invoice.dart';
import '../services/gst.dart';
import '../theme/app_theme.dart';
import 'shell.dart';
import 'ui.dart';

typedef InvoiceActions = Widget Function(Invoice invoice);

/// The row menu used on the Invoices screen.
class InvoiceRowMenu extends StatelessWidget {
  const InvoiceRowMenu({
    super.key,
    required this.invoice,
    required this.onOpen,
    required this.onDuplicate,
    required this.onEdit,
    required this.onPaid,
    required this.onDelete,
  });

  final Invoice invoice;
  final ValueChanged<Invoice> onOpen, onDuplicate, onEdit, onPaid, onDelete;

  @override
  Widget build(BuildContext context) {
    return AppMenuButton(
      label: 'Actions for ${invoice.number}',
      items: [
        (label: 'Open', icon: AppIcons.file, run: () => onOpen(invoice)),
        (label: 'Duplicate', icon: AppIcons.copy, run: () => onDuplicate(invoice)),
        (label: 'Edit', icon: AppIcons.edit, run: () => onEdit(invoice)),
        if (statusOf(invoice) != PayStatus.paid) (label: 'Mark paid', icon: AppIcons.check, run: () => onPaid(invoice)),
        (label: 'Delete', icon: AppIcons.trash, run: () => onDelete(invoice)),
      ],
    );
  }
}

/// Non-scrolling table for short lists (Home, a customer's ledger).
class InvoiceTable extends StatelessWidget {
  const InvoiceTable({super.key, required this.invoices, required this.onOpen, this.actions, this.showCustomer = true});

  final List<Invoice> invoices;
  final ValueChanged<Invoice> onOpen;
  final InvoiceActions? actions;
  final bool showCustomer;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final stacked = box.maxWidth <= Breakpoints.tableStack;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!stacked) _Header(showCustomer: showCustomer, hasActions: actions != null),
            for (final inv in invoices)
              _Row(key: ValueKey(inv.id), invoice: inv, stacked: stacked, showCustomer: showCustomer, onOpen: onOpen, actions: actions),
          ],
        );
      },
    );
  }
}

/// Lazily built variant for a [CustomScrollView].
class SliverInvoiceTable extends StatelessWidget {
  const SliverInvoiceTable({super.key, required this.invoices, required this.onOpen, this.actions, this.showCustomer = true});

  final List<Invoice> invoices;
  final ValueChanged<Invoice> onOpen;
  final InvoiceActions? actions;
  final bool showCustomer;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    final stacked = (PageWidth.maybeOf(context) ?? screen - 2 * wrapInset(screen)) <= Breakpoints.tableStack;
    final head = stacked ? 0 : 1;
    return SliverList.builder(
      itemCount: invoices.length + head,
      itemBuilder: (context, i) {
        if (i < head) return _Header(showCustomer: showCustomer, hasActions: actions != null);
        final inv = invoices[i - head];
        return _Row(key: ValueKey(inv.id), invoice: inv, stacked: stacked, showCustomer: showCustomer, onOpen: onOpen, actions: actions);
      },
    );
  }
}

const double _actionsWidth = 72;

/// Fixed flex per column keeps lazily built rows aligned.
Widget _cell(int flex, Widget child, {bool right = false}) => Expanded(
  flex: flex,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.sm),
    child: Align(alignment: right ? Alignment.centerRight : Alignment.centerLeft, heightFactor: 1, child: child),
  ),
);

class _Header extends StatelessWidget {
  const _Header({required this.showCustomer, required this.hasActions});
  final bool showCustomer, hasActions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget th(String s) => Text(
      s,
      maxLines: 1,
      style: AppText.body(c.muted, size: FontSizes.sm, weight: FontWeight.w500),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.rule2)),
      ),
      child: Row(
        children: [
          _cell(14, th('Invoice')),
          if (showCustomer) _cell(22, th('Customer')),
          _cell(13, th('Date')),
          _cell(9, th('Type')),
          _cell(12, th('Amount'), right: true),
          _cell(18, th('Status')),
          if (hasActions) const SizedBox(width: _actionsWidth),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.invoice, required this.stacked, required this.showCustomer, required this.onOpen, this.actions});

  final Invoice invoice;
  final bool stacked, showCustomer;
  final ValueChanged<Invoice> onOpen;
  final InvoiceActions? actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final status = statusOf(invoice);
    final small = AppText.body(stacked ? c.muted : c.ink, size: stacked ? FontSizes.sm : FontSizes.md);

    final link = Pressable(
      onPressed: () => onOpen(invoice),
      radius: 2,
      builder: (context, hovered, _) => Text(
        invoice.number,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.mono(c.ink)
            .copyWith(decoration: TextDecoration.underline, decorationThickness: 1, decorationColor: hovered ? c.accent2 : c.ink),
      ),
    );
    final customer = Text(invoice.customer.displayName, style: AppText.body(c.ink));
    final date = Text(stacked ? 'Date ${fmtDate(invoice.date)}' : fmtDate(invoice.date), style: small);
    final type = AppTag(invoice.isGst ? 'GST' : 'Simple', tone: invoice.isGst ? TagTone.gst : TagTone.neutral);
    final amount = Text(inr(invoice.calc.grand), maxLines: 1, style: AppText.mono(c.ink));
    final state = Wrap(
      spacing: Space.x2s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppTag(
          status.label,
          tone: switch (status) {
            PayStatus.paid => TagTone.paid,
            PayStatus.partial => TagTone.partial,
            PayStatus.pending => TagTone.pending,
          },
        ),
        if (status == PayStatus.partial) Text('due ${inr(dueOf(invoice))}', style: AppText.mono(c.muted, size: FontSizes.sm)),
      ],
    );
    final menu = actions?.call(invoice);

    // On phones the web shows "Type" and "Status" before their values.
    Widget labelled(String label, Widget value) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Space.x2s,
      children: [
        Text(label, style: small),
        Flexible(child: value),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.rule)),
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.x2s,
              children: [
                Row(
                  spacing: Space.sm,
                  children: [
                    Expanded(
                      child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: link),
                    ),
                    amount,
                    ?menu,
                  ],
                ),
                if (showCustomer) customer,
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.x2s,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [date, labelled('Type', type), labelled('Status', state)],
                ),
              ],
            )
          : Row(
              children: [
                _cell(14, link),
                if (showCustomer) _cell(22, customer),
                _cell(13, date),
                _cell(9, type),
                _cell(12, amount, right: true),
                _cell(18, state),
                if (menu != null)
                  SizedBox(
                    width: _actionsWidth,
                    child: Align(alignment: Alignment.centerRight, heightFactor: 1, child: menu),
                  ),
              ],
            ),
    );
  }
}
