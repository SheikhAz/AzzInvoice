import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth_screen.dart';
import '../features/bill_new_screen.dart';
import '../features/customers_screen.dart';
import '../features/home_screen.dart';
import '../features/invoices_screen.dart';
import '../features/lock_screen.dart';
import '../features/placeholders.dart' hide AuthScreen, WelcomeScreen, SetupScreen, InvoicesScreen;
import '../features/preview_screen.dart';
import '../features/products_screen.dart';
import '../features/quick_bill_screen.dart';
import '../features/settings_screen.dart';
import '../features/setup_screen.dart';
import '../features/welcome_screen.dart';
import '../state/lock.dart';
import '../state/store.dart';
import 'app_shell.dart';
import 'redirect.dart';

/// Addresses the back button returns to.
final navHistoryProvider = Provider<List<String>>((ref) => []);

final routerProvider = Provider<GoRouter>((ref) {
  // Only changes that can move the user re-run the redirect.
  final refresh = ValueNotifier(0);
  ref.listen(
    storeProvider.select((s) => (s.failed, s.onboarded, s.signedIn, s.account, s.business == null)),
    (_, _) => refresh.value++,
  );
  ref.listen(lockProvider.select((l) => l?.owner), (_, _) => refresh.value++);
  // Back must never return into a signed-out session.
  ref.listen(storeProvider.select((s) => s.signedIn), (_, signedIn) {
    if (!signedIn) ref.read(navHistoryProvider).clear();
  });

  Page<void> page(GoRouterState state, Widget child) => NoTransitionPage(key: state.pageKey, child: child);
  GoRoute route(String path, Widget Function(GoRouterState s) build) =>
      GoRoute(path: path, pageBuilder: (context, s) => page(s, build(s)));

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, s) {
      final app = ref.read(storeProvider);
      final askLock = lockSupported && app.account != null && ref.read(lockProvider)?.owner != app.account;
      return redirectFor(app, s.uri.path, askLock: askLock);
    },
    onException: (context, s, router) => router.go('/'),
    routes: [
      route('/error', (_) => const LoadErrorScreen()),
      route('/welcome', (_) => const WelcomeScreen()),
      route('/login', (_) => const AuthScreen(signup: false)),
      route('/signup', (_) => const AuthScreen(signup: true)),
      route('/setup', (_) => const SetupScreen()),
      route('/lock-setup', (_) => const LockSetupScreen()),
      ShellRoute(
        builder: (context, s, child) => AppShell(path: s.uri.path, child: child),
        routes: [
          route('/', (_) => const HomeScreen()),
          route('/bill/quick', (_) => const QuickBillScreen()),
          route('/bill/new', (s) {
            final q = s.uri.queryParameters;
            return NewBillScreen(key: ValueKey(q['edit'] ?? q['copy'] ?? q['customer'] ?? 'new'));
          }),
          route('/invoice/:id', (s) => PreviewScreen(key: ValueKey(s.pathParameters['id']), id: s.pathParameters['id']!)),
          route('/invoices', (_) => const InvoicesScreen()),
          route('/customers', (_) => const CustomersScreen()),
          route('/customers/:id', (s) => CustomerDetailScreen(key: ValueKey(s.pathParameters['id']), id: s.pathParameters['id']!)),
          route('/products', (_) => const ProductsScreen()),
          route('/settings', (_) => const SettingsScreen()),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
