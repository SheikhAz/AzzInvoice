// The business sync effect of store.jsx: every new or changed shop is sent to the server.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/api.dart';
import 'store.dart';

/// Shown once on the login screen after the server rejects a session.
String? sessionNotice;

final bizSyncProvider = Provider<void>((ref) {
  final synced = <String, String>{};

  void expire() {
    sessionNotice = 'This account could not be verified on the server. Log in again.';
    ref.read(storeProvider.notifier).update((s) => s.logout());
  }

  Future<void> verify() async {
    final s = ref.read(storeProvider);
    if (!s.signedIn) return;
    final token = s.token;
    if (token == null) return expire();
    try {
      await checkSession(token);
    } on ApiError catch (e) {
      // Offline or a server fault keeps the person signed in.
      if (e.status == 401 && ref.read(storeProvider).token == token) expire();
    }
  }

  final life = AppLifecycleListener(onResume: verify);
  ref.onDispose(life.dispose);
  Future.microtask(verify);
  // A PIN or fingerprint login reuses the saved session, so check it again.
  ref.listen(storeProvider.select((s) => s.signedIn), (before, signedIn) {
    if (before == false && signedIn) Future.microtask(verify);
  });
  ref.listen(storeProvider.select((s) => (s.signedIn, s.token, s.businesses)), (_, next) async {
    final (signedIn, token, shops) = next;
    if (!signedIn || token == null) return;
    for (final b in shops) {
      final snap = jsonEncode(b.toJson());
      if (synced[b.id] == snap) continue;
      synced[b.id] = snap;
      try {
        await saveBusiness(b, token);
      } on ApiError catch (e) {
        synced.remove(b.id);
        debugPrint('business sync: ${e.status} ${e.message} ${e.fields}');
        if (e.status == 401) expire();
      }
    }
  }, fireImmediately: true);
});
