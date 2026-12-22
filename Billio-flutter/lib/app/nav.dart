// lib/router.js: go() adds to the history, setQuery() replaces the current entry.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'router.dart';

class AppNav {
  AppNav(this._router, this._history);
  final GoRouter _router;
  final List<String> _history;

  bool get canGoBack => _history.isNotEmpty;
  String get location => _router.routerDelegate.currentConfiguration.uri.toString();

  void go(String to) {
    final from = location;
    if (to == from) return;
    _history.add(from);
    _router.go(to);
  }

  /// The phone's back button, like the browser's.
  void back() {
    if (_history.isNotEmpty) _router.go(_history.removeLast());
  }

  /// Changes query values without adding a history entry. Empty removes a key.
  void setQuery(Map<String, String> patch) {
    final uri = Uri.parse(location);
    final next = {...uri.queryParameters, ...patch}..removeWhere((_, v) => v.isEmpty);
    _router.replace<void>(Uri(path: uri.path, queryParameters: next.isEmpty ? null : next).toString());
  }
}

final navProvider = Provider<AppNav>((ref) => AppNav(ref.watch(routerProvider), ref.watch(navHistoryProvider)));
