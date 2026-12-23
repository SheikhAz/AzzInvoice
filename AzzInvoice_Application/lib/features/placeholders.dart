// TEMPORARY screens, only to exercise routing, saving and sample data.
// Stages 3 to 8 replace them with the real screens.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/services/sample.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/invoice_table.dart';
import '../core/widgets/shell.dart';
import '../core/widgets/ui.dart';
import '../state/store.dart';

Widget _note(BuildContext context, int stage) => Padding(
  padding: const EdgeInsets.only(bottom: Space.md),
  child: Text(
    'Temporary screen. The real one is built in stage $stage.',
    style: AppText.body(context.colors.muted, size: FontSizes.sm),
  ),
);

/// A page outside the tab shell.
class _Entry extends StatelessWidget {
  const _Entry(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: PageScroll(slivers: [SliverList.list(children: children)]),
    ),
  );
}

/// A page inside the tab shell.
class _Page extends StatelessWidget {
  const _Page(this.children, {this.list});
  final List<Widget> children;
  final Widget? list;

  @override
  Widget build(BuildContext context) => PageScroll(
    slivers: [
      SliverList.list(children: children),
      ?list,
    ],
  );
}

class LoadErrorScreen extends ConsumerWidget {
  const LoadErrorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Entry([
    ErrorBox(
      title: 'Saved data could not be read',
      message: 'The browser would not return what was saved.',
      action: AppButton(
        label: 'Start fresh',
        onPressed: ref.read(storeProvider.notifier).startFresh,
      ),
    ),
  ]);
}

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Entry([
    const PageHead(title: 'AzzInvoice'),
    _note(context, 3),
    Align(
      alignment: Alignment.centerLeft,
      child: LinkButton(
        'Skip',
        onPressed: () {
          ref.read(storeProvider.notifier).update((s) => s.setOnboarded());
          ref.read(navProvider).go('/login');
        },
      ),
    ),
  ]);
}

class AuthScreen extends ConsumerWidget {
  const AuthScreen({super.key, required this.signup});
  final bool signup;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Entry([
    PageHead(title: signup ? 'Create your account' : 'Welcome back'),
    _note(context, 3),
    Align(
      alignment: Alignment.centerLeft,
      child: LinkButton(
        signup ? 'Log in' : 'Create an account',
        onPressed: () =>
            ref.read(navProvider).go(signup ? '/login' : '/signup'),
      ),
    ),
  ]);
}

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      _Entry([const PageHead(title: 'Set up your shop'), _note(context, 3)]);
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(storeProvider.select((s) => s.business));
    final shop = ref.watch(storeProvider.select((s) => s.shop));
    final nav = ref.read(navProvider);
    if (business == null) return const SizedBox.shrink();
    return _Page([
      PageHead(
        title: business.owner.isEmpty
            ? 'Today'
            : 'Hello, ${business.owner.split(' ').first}',
      ),
      _note(context, 4),
      Text(
        '${shop.invoices.length} invoices, ${shop.customers.length} customers, ${shop.products.length} products saved.',
      ),
      const SizedBox(height: Space.md),
      Wrap(
        spacing: Space.sm,
        runSpacing: Space.sm,
        children: [
          AppButton(
            label: 'Create new bill',
            icon: AppIcons.plus,
            variant: ButtonVariant.ink,
            onPressed: () => nav.go('/bill/new'),
          ),
          if (shop.invoices.isEmpty)
            AppButton(
              label: 'Try with sample paint-shop data',
              onPressed: () {
                final s = sampleSet(business);
                ref
                    .read(storeProvider.notifier)
                    .update(
                      (a) => a.seed(
                        customers: s.customers,
                        products: s.products,
                        invoices: s.invoices,
                        next: s.next,
                      ),
                    );
              },
            ),
        ],
      ),
    ]);
  }
}

class InvoicesScreen extends ConsumerWidget {
  const InvoicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoices = ref.watch(storeProvider.select((s) => s.shop.invoices));
    final store = ref.read(storeProvider.notifier);
    final nav = ref.read(navProvider);
    final toast = ToastHost.of(context);
    return _Page(
      [const PageHead(title: 'Invoices'), _note(context, 4)],
      list: SliverInvoiceTable(
        invoices: invoices,
        onOpen: (i) => nav.go('/invoice/${i.id}'),
        actions: (inv) => InvoiceRowMenu(
          invoice: inv,
          onOpen: (i) => nav.go('/invoice/${i.id}'),
          onDuplicate: (i) => nav.go('/bill/new?copy=${i.id}'),
          onEdit: (i) => nav.go('/bill/new?edit=${i.id}'),
          onPaid: (i) {
            store.update((s) => s.markPaid(i.id));
            toast.show('${i.number} marked paid');
          },
          onDelete: (i) {
            store.update((s) => s.deleteInvoice(i.id));
            toast.show(
              'Deleted ${i.number}',
              action: (
                label: 'Undo',
                run: () => store.update((s) => s.restoreInvoice(i)),
              ),
            );
          },
        ),
      ),
    );
  }
}
