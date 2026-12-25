import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/services/gst.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/invoice_table.dart';
import '../core/widgets/shell.dart';
import '../core/widgets/ui.dart';
import '../state/device.dart';
import '../state/store.dart';
import 'package:go_router/go_router.dart';

class InvoicesScreen extends ConsumerStatefulWidget {
  const InvoicesScreen({super.key});
  @override
  ConsumerState<InvoicesScreen> createState() => _InvoicesState();
}

class _InvoicesState extends ConsumerState<InvoicesScreen> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _set(Map<String, String> patch) => ref.read(navProvider).setQuery(patch);

  void _clear() {
    _debounce?.cancel();
    _set({'q': '', 't': '', 's': '', 'from': '', 'to': '', 'r': ''});
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(storeProvider.select((s) => s.shop.invoices));
    final query = GoRouterState.of(context).uri.queryParameters;
    final t = query['t'] ?? 'all', s = query['s'] ?? 'all';
    final q = (query['q'] ?? '').trim().toLowerCase();
    final from = query['from'] ?? '', to = query['to'] ?? '';
    final rangeOpen = query['r'] == '1' || from.isNotEmpty || to.isNotEmpty;
    final filtered = t != 'all' || s != 'all' || q.isNotEmpty || from.isNotEmpty || to.isNotEmpty;

    var billed = 0.0, pending = 0.0;
    final list = all.where((i) {
      if (t != 'all' && i.mode != t) return false;
      if (s != 'all' && (statusOf(i) == PayStatus.paid) != (s == 'paid')) return false;
      if (from.isNotEmpty && i.date.compareTo(from) < 0) return false;
      if (to.isNotEmpty && i.date.compareTo(to) > 0) return false;
      return q.isEmpty || [i.number, i.customer.legalName, i.customer.tradeName, i.customer.gstin].any((v) => v.toLowerCase().contains(q));
    }).toList();
    for (final i in list) {
      billed += i.calc.grand;
      pending += dueOf(i);
    }

    final c = context.colors;
    final nav = ref.read(navProvider);
    final store = ref.read(storeProvider.notifier);
    final toast = ToastHost.of(context);
    const gap = SizedBox(height: Space.md);
    Widget create(String label) => AppButton(label: label, icon: AppIcons.plus, variant: ButtonVariant.ink, onPressed: () => nav.go('/bill/new'));
    Widget date(String key, String label, String value, {String? min, String? max}) => Expanded(
      child: AppField(label: label, showMessage: false, child: AppDateField(value: value, min: min, max: max, onChanged: (v) => _set({key: v}))),
    );
    Widget stat(String label, String value) => Row(mainAxisSize: MainAxisSize.min, children: [
      Text('$label  ', style: AppText.body(c.muted, size: FontSizes.sm)),
      Text(value, style: AppText.mono(c.ink)),
    ]);

    final head = <Widget>[
      PageHead(
        title: 'Invoices',
        action: Wrap(spacing: Space.sm, runSpacing: Space.sm, children: [
          AppButton(label: 'Quick bill', icon: AppIcons.file, onPressed: () => nav.go('/bill/quick')),
          create('Create new bill'),
        ]),
      ),
      StockSurface(
        padding: const EdgeInsets.all(Space.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppInput(
            value: query['q'] ?? '',
            placeholder: 'Invoice number, customer or GSTIN',
            prefix: const AppIcon(AppIcons.search, size: 18),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 250), () {
                if (mounted) _set({'q': v});
              });
            },
          ),
          gap,
          Segmented<String>(
            label: 'Bill type',
            showLabel: true,
            value: t,
            options: const [Option('all', 'All'), Option('gst', 'GST'), Option('simple', 'Simple')],
            onChanged: (v) => _set({'t': v == 'all' ? '' : v}),
          ),
          gap,
          Segmented<String>(
            label: 'Payment',
            showLabel: true,
            value: s,
            options: const [Option('all', 'All'), Option('paid', 'Paid'), Option('pending', 'Pending')],
            onChanged: (v) => _set({'s': v == 'all' ? '' : v}),
          ),
          gap,
          AppButton(
            label: 'Date range',
            icon: AppIcons.file,
            variant: ButtonVariant.bare,
            block: true,
            onPressed: () => _set(rangeOpen ? {'r': '', 'from': '', 'to': ''} : {'r': '1'}),
          ),
          if (rangeOpen) ...[
            gap,
            Row(children: [
              date('from', 'From', from, max: to.isEmpty ? null : to),
              const SizedBox(width: Space.md),
              date('to', 'To', to, min: from.isEmpty ? null : from),
            ]),
          ],
          if (filtered) ...[
            gap,
            Align(alignment: Alignment.centerLeft, child: LinkButton('Clear all filters', style: AppText.body(c.muted, size: FontSizes.sm), onPressed: _clear)),
          ],
        ]),
      ),
      gap,
      if (all.isEmpty)
        EmptyState(title: 'No invoices yet', message: 'Every bill you make is listed here, searchable by number, customer or GSTIN.', actions: [create('Create a bill')])
      else if (list.isEmpty)
        EmptyState(title: 'Nothing matches', message: 'Try a different number or name, or clear the filters.', actions: [AppButton(label: 'Clear filters', onPressed: _clear)])
      else
        Wrap(spacing: Space.lg, runSpacing: Space.xs, children: [
          stat('Showing', '${list.length} of ${all.length}'),
          stat('Billed', '₹${inr0(billed)}'),
          stat('Pending', '₹${inr0(pending)}'),
        ]),
    ];

    return PageScroll(slivers: [
      SliverList.list(children: head),
      if (list.isNotEmpty)
        SliverInvoiceTable(
          invoices: list,
          onOpen: (i) => nav.go('/invoice/${i.id}'),
          actions: (inv) => InvoiceRowMenu(
            invoice: inv,
            onOpen: (i) => nav.go('/invoice/${i.id}'),
            onDuplicate: (i) => nav.go('/bill/new?copy=${i.id}'),
            onEdit: (i) => isMine(i) ? nav.go('/bill/new?edit=${i.id}') : toast.show('Created on another device. Edit it there.'),
            onPaid: (i) {
              if (!isMine(i)) return toast.show('Created on another device. Mark it paid there.');
              store.update((s) => s.markPaid(i.id));
              toast.show('${i.number} marked paid');
            },
            onDelete: (i) {
              if (!isMine(i)) return toast.show('Created on another device. Delete it there.');
              store.update((s) => s.deleteInvoice(i.id));
              toast.show('Deleted ${i.number}', action: (label: 'Undo', run: () => store.update((s) => s.restoreInvoice(i))));
            },
          ),
        ),
    ]);
  }
}
