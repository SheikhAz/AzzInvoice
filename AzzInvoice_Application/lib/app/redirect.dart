// The redirect rules of Routes() in App.jsx.
import '../state/app_state.dart';

const _open = ['/login', '/signup'];

/// Where [path] should go instead, or null to stay.
String? redirectFor(AppState s, String path, {bool askLock = false}) {
  String? to(String target) => path == target ? null : target;
  if (s.failed) return to('/error');
  if (!s.onboarded && !s.signedIn) return to('/welcome');
  if (!s.signedIn) return _open.contains(path) ? null : (s.account != null ? '/login' : '/signup');
  if (s.business == null) return to('/setup');
  if (askLock) return to('/lock-setup');
  if (_open.contains(path) || path == '/welcome' || path == '/setup' || path == '/error') return '/';
  return null;
}
