import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/ui.dart';
import '../state/biz_sync.dart';
import '../state/store.dart';
import '../state/sync.dart';
import 'router.dart';

class BillioApp extends ConsumerWidget {
  const BillioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(bizSyncProvider);
    ref.watch(syncProvider);
    return MaterialApp.router(
      title: 'AzzInvoice',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeProvider).themeMode,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en', 'IN')],
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => ToastHost(child: child!),
    );
  }
}
