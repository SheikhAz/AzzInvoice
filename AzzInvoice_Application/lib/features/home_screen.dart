import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/services/gst.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/invoice_table.dart';
import '../core/widgets/shell.dart';
import '../core/widgets/ui.dart';
import '../state/store.dart';
import '../core/services/sample.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(storeProvider.select((s) => s.business));
    final invoices = ref.watch(storeProvider.select((s) => s.shop.invoices));
    if (business == null) return const SizedBox.shrink();
    final c = context.colors;
    final nav = ref.read(navProvider);
    final today = todayISO(), month = today.substring(0, 7);
    var day = 0.0, mon = 0.0, tax = 0.0, due = 0.0;
    for (final i in invoices) {
      if (i.date == today) day += i.calc.grand;
      if (i.date.startsWith(month)) {
        mon += i.calc.grand;
        tax += i.calc.tax;
      }
      due += dueOf(i);
    }

    Widget cell(String label, double v, Color color, {bool right = false, String? to}) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(Space.md),
        decoration: BoxDecoration(border: Border(left: right ? BorderSide(color: c.rule) : BorderSide.none)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (to != null)
            LinkButton(label, style: AppText.body(c.muted, size: FontSizes.sm), onPressed: () => nav.go(to))
          else
            Text(label, style: AppText.body(c.muted, size: FontSizes.sm)),
          const SizedBox(height: Space.x2s),
          FittedBox(child: Text('₹${inr0(v)}', style: AppText.mono(color, size: FontSizes.lg))),
        ]),
      ),
    );
    Widget short(String label, AppIcons icon, String to) => Expanded(child: AppButton(label: label, icon: icon, block: true, onPressed: () => nav.go(to)));
    const gap = SizedBox(width: Space.sm);
    void open(String id) => nav.go('/invoice/$id');

    final head = <Widget>[
      PageHead(title: business.owner.isEmpty ? 'Today' : 'Hello, ${business.owner.split(' ').first}'),
      Text('Bills for ${business.name}', style: AppText.body(c.muted)),
      const SizedBox(height: Space.md),
      AppButton(label: 'Create new bill', icon: AppIcons.plus, variant: ButtonVariant.ink, block: true, onPressed: () => nav.go('/bill/new')),
      const SizedBox(height: Space.lg),
      StockSurface(
        padding: EdgeInsets.zero,
        child: Column(children: [
          Row(children: [cell('Today’s sales', day, c.gain), cell('This month', mon, c.gain, right: true)]),
          Divider(height: 1, color: c.rule),
          Row(children: [cell(business.nonGst ? 'Tax collected' : 'GST collected', tax, c.info), cell('Pending udhaar', due, c.loss, right: true, to: '/customers?due=1')]),
        ]),
      ),
      const SizedBox(height: Space.md),
      Row(children: [short('Customers', AppIcons.users, '/customers'), gap, short('Products', AppIcons.box, '/products')]),
      const SizedBox(height: Space.sm),
      Row(children: [short('Pending ledger', AppIcons.file, '/customers?due=1'), gap, short('Monthly export', AppIcons.file, '/settings?s=export')]),
      const SizedBox(height: Space.xl),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('Recent invoices', style: AppText.h2(c.ink)),
        if (invoices.isNotEmpty) LinkButton('See all', onPressed: () => nav.go('/invoices')),
      ]),
      const SizedBox(height: Space.sm),
      if (invoices.isEmpty)
        EmptyState(
          title: 'No bills yet',
          message: 'Your bills show up here with their payment status. Sample data can be removed from Settings.',
          actions: [
            AppButton(label: 'Create your first bill', icon: AppIcons.plus, variant: ButtonVariant.ink, onPressed: () => nav.go('/bill/new')),
            AppButton(
              label: 'Try with sample paint-shop data',
              onPressed: () {
                final s = sampleSet(business);
                ref.read(storeProvider.notifier).update((a) => a.seed(customers: s.customers, products: s.products, invoices: s.invoices, next: s.next));
              },
            ),
          ],
        ),
    ];
    return PageScroll(slivers: [
      SliverList.list(children: head),
      if (invoices.isNotEmpty) SliverInvoiceTable(invoices: invoices.take(6).toList(), onOpen: (i) => open(i.id)),
    ]);
  }
}
