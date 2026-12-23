import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/services/sample.dart';
import 'core/services/storage/app_storage.dart';
import 'core/theme/app_theme.dart';
import 'state/app_state.dart';
import 'state/lock.dart';
import 'state/store.dart';

/// `--dart-define=DEMO=true` starts signed in with sample data when nothing is saved yet.
const bool kDemo = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const storage = AppStorage();
  final theme = ThemePref.parse(await storage.readTheme());

  final lock = lockSupported ? await LockController.load(storage) : null;

  AppState initial;
  try {
    final raw = await storage.readData();
    if (raw != null) {
      initial = AppState.fromJson(jsonDecode(raw) as Map<String, dynamic>, token: await storage.readToken());
    } else if (kDemo) {
      initial = demoState();
      await storage.writeData(jsonEncode(initial.toJson()));
    } else {
      initial = const AppState();
    }
  } catch (e) {
    debugPrint('load: $e');
    initial = const AppState(failed: true);
  }

  runApp(
    ProviderScope(
      overrides: [
        initialStateProvider.overrideWithValue(initial),
        initialThemeProvider.overrideWithValue(theme),
        initialLockProvider.overrideWithValue(lock),
      ],
      child: const BillioApp(),
    ),
  );
}
