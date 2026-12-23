// PIN and fingerprint login. Kept only on this device, in secure storage.
// Flutter app only (Android and iOS); never offered on the web build.
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../core/services/storage/app_storage.dart';
import 'store.dart';

const kPinLength = 4;
const kMaxPinTries = 5;

/// Whether this build can offer quick login at all.
bool get lockSupported =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

@immutable
class LockInfo {
  const LockInfo({required this.owner, this.salt, this.hash, this.biometric = false, this.fails = 0});

  factory LockInfo.fromJson(Map<String, dynamic> j) => LockInfo(
    owner: j['owner'] as String,
    salt: j['salt'] as String?,
    hash: j['hash'] as String?,
    biometric: j['biometric'] == true,
    fails: j['fails'] as int? ?? 0,
  );

  /// account.login this lock belongs to.
  final String owner;

  /// Both null when the person chose "Not now" or turned the lock off.
  final String? salt, hash;
  final bool biometric;

  /// Wrong PINs in a row. Saved, so closing the app does not reset it.
  final int fails;

  bool get hasPin => salt != null && hash != null;

  LockInfo withFails(int n) => LockInfo(owner: owner, salt: salt, hash: hash, biometric: biometric, fails: n);

  Map<String, dynamic> toJson() => {'owner': owner, 'salt': salt, 'hash': hash, 'biometric': biometric, 'fails': fails};
}

/// PBKDF2-HMAC-SHA256, one block. Top level so it can run in [compute].
String hashPin((String pin, String salt) input) {
  final hmac = Hmac(sha256, utf8.encode(input.$1));
  var u = hmac.convert([...base64Decode(input.$2), 0, 0, 0, 1]).bytes;
  final out = List<int>.of(u);
  for (var i = 1; i < 20000; i++) {
    u = hmac.convert(u).bytes;
    for (var k = 0; k < out.length; k++) {
      out[k] ^= u[k];
    }
  }
  return base64Encode(out);
}

/// Set in main() once the saved lock has been read.
final initialLockProvider = Provider<LockInfo?>((ref) => null);

final lockProvider = NotifierProvider<LockController, LockInfo?>(LockController.new);

enum PinResult { ok, wrong, tooMany }

class LockController extends Notifier<LockInfo?> {
  @override
  LockInfo? build() => ref.read(initialLockProvider);

  static Future<LockInfo?> load(AppStorage storage) async {
    try {
      final raw = await storage.readLock();
      return raw == null ? null : LockInfo.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      // Unreadable: the password still works and setup is offered again.
      debugPrint('lock: $e');
      return null;
    }
  }

  Future<void> _write(LockInfo? next) async {
    await ref.read(storageProvider).writeLock(next == null ? null : jsonEncode(next.toJson()));
    state = next;
  }

  Future<void> setPin(String owner, String pin, {required bool biometric}) async {
    final random = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => random.nextInt(256)));
    final hash = await compute(hashPin, (pin, salt));
    await _write(LockInfo(owner: owner, salt: salt, hash: hash, biometric: biometric));
  }

  /// "Not now" and "Turn off": remembered, so setup is not asked again.
  Future<void> skip(String owner) => _write(LockInfo(owner: owner));

  Future<void> clear() => _write(null);

  Future<PinResult> checkPin(String pin) async {
    final lock = state;
    if (lock == null || !lock.hasPin || lock.fails >= kMaxPinTries) return PinResult.tooMany;
    // Count the try before checking it, so killing the app cannot skip the count.
    await _write(lock.withFails(lock.fails + 1));
    if (await compute(hashPin, (pin, lock.salt!)) == lock.hash) {
      await _write(lock.withFails(0));
      return PinResult.ok;
    }
    return lock.fails + 1 >= kMaxPinTries ? PinResult.tooMany : PinResult.wrong;
  }

  Future<void> resetFails() async {
    final lock = state;
    if (lock != null && lock.fails != 0) await _write(lock.withFails(0));
  }
}

final _auth = LocalAuthentication();

/// True only when the phone has a fingerprint (or face) enrolled.
Future<bool> hasBiometrics() async {
  if (!lockSupported) return false;
  try {
    return await _auth.canCheckBiometrics && (await _auth.getAvailableBiometrics()).isNotEmpty;
  } on LocalAuthException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// False when cancelled, locked out or not available. The PIN is the fallback.
Future<bool> askBiometric(String reason) async {
  try {
    return await _auth.authenticate(localizedReason: reason, biometricOnly: true, persistAcrossBackgrounding: true);
  } on LocalAuthException catch (e) {
    debugPrint('biometric: ${e.code}');
    return false;
  } on PlatformException catch (e) {
    debugPrint('biometric: $e');
    return false;
  }
}
