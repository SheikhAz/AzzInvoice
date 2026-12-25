import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/services/storage/app_storage.dart';
import 'core/theme/app_theme.dart';
import 'state/app_state.dart';
import 'state/device.dart';
import 'state/lock.dart';
import 'state/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const storage = AppStorage();
  await loadDeviceId();
  final theme = ThemePref.parse(await storage.readTheme());

  final lock = lockSupported ? await LockController.load(storage) : null;

  AppState initial;
  try {
    final raw = await storage.readData();
    if (raw != null) {
      final saved = AppState.fromJson(jsonDecode(raw) as Map<String, dynamic>, token: await storage.readToken());
      // Drops sample records saved by earlier test builds.
      initial = saved.withoutSample().stamped();
      if (!identical(initial, saved)) await storage.writeData(jsonEncode(initial.toJson()));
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
