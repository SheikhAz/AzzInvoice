// Connects the Shell widget to the store and the router.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/shell.dart';
import '../state/online.dart';
import '../state/store.dart';
import 'nav.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businesses = ref.watch(storeProvider.select((s) => s.businesses));
    final active = ref.watch(storeProvider.select((s) => s.activeBiz));
    final online = ref.watch(onlineProvider).value ?? true;
    final nav = ref.read(navProvider);

    return PopScope(
      canPop: !nav.canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) nav.back();
      },
      child: Shell(
        path: path,
        online: online,
        businesses: [for (final b in businesses) (id: b.id, name: b.name)],
        activeBusinessId: active ?? '',
        onNavigate: nav.go,
        onSwitchBusiness: (id) {
          ref.read(storeProvider.notifier).update((s) => s.switchBusiness(id));
          nav.go('/');
        },
        onAddBusiness: () => nav.go('/settings?add=1'),
        child: child,
      ),
    );
  }
}
