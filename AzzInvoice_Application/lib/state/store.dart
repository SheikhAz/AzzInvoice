// StoreProvider of store.jsx: holds AppState and saves it after every change.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/storage/app_storage.dart';
import '../core/theme/app_theme.dart';
import 'app_state.dart';

/// Set in main() once the saved data has been read.
final storageProvider = Provider<AppStorage>((ref) => const AppStorage());
final initialStateProvider = Provider<AppState>((ref) => const AppState());
final initialThemeProvider = Provider<ThemePref>((ref) => ThemePref.system);

final storeProvider = NotifierProvider<Store, AppState>(Store.new);

String _encode(Object? json) => jsonEncode(json);

class Store extends Notifier<AppState> {
  bool _dirty = false;
  Future<void>? _saving;

  @override
  AppState build() => ref.read(initialStateProvider);

  /// The only way to change the data: `update((s) => s.markPaid(id))`.
  void update(AppState Function(AppState s) change) {
    final before = state;
    final after = change(before);
    if (identical(before, after)) return;
    state = after;
    if (after.token != before.token) {
      unawaited(ref.read(storageProvider).writeToken(after.token).catchError((Object e) => debugPrint('token: $e')));
    }
    _save();
  }

  /// "Start fresh" after the saved data could not be read.
  Future<void> startFresh() async {
    await ref.read(storageProvider).clearData();
    await ref.read(storageProvider).writeToken(null).catchError((Object e) => debugPrint('token: $e'));
    state = const AppState();
  }

  void _save() {
    if (state.failed) return;
    _dirty = true;
    _saving ??= _drain();
  }

  /// One write at a time; changes made during a write are saved by the next.
  Future<void> _drain() async {
    final storage = ref.read(storageProvider);
    while (_dirty) {
      _dirty = false;
      try {
        await storage.writeData(await compute(_encode, state.toJson()));
      } catch (e) {
        // Storage full or blocked: the app keeps working in memory.
        debugPrint('save: $e');
      }
    }
    _saving = null;
  }
}

class ThemeController extends Notifier<ThemePref> {
  @override
  ThemePref build() => ref.read(initialThemeProvider);

  void choose(ThemePref pref) {
    state = pref;
    unawaited(ref.read(storageProvider).writeTheme(pref.name).catchError((Object e) => debugPrint('theme: $e')));
  }
}

final themeProvider = NotifierProvider<ThemeController, ThemePref>(ThemeController.new);
