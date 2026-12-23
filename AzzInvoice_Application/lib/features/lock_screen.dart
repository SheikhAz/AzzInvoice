// Choosing a PIN after shop setup, and using it to log back in.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../app/router.dart';
import '../core/services/api.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/ui.dart';
import '../state/lock.dart';
import '../state/store.dart';

/// A 4-digit field that reports once it is full.
class _PinField extends StatelessWidget {
  const _PinField({super.key, required this.label, required this.value, required this.onChanged, this.error});
  final String label, value;
  final String? error;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => AppField(
    label: label,
    error: error,
    child: AppInput(
      value: value,
      onChanged: onChanged,
      autofocus: true,
      obscureText: true,
      invalid: error != null,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(kPinLength)],
      textAlign: TextAlign.center,
      fontSize: FontSizes.x2l,
      minHeight: 64,
    ),
  );
}

/// Asked once after sign up or log in, when the shop is set up.
class LockSetupScreen extends ConsumerStatefulWidget {
  const LockSetupScreen({super.key});

  @override
  ConsumerState<LockSetupScreen> createState() => _LockSetupState();
}

class _LockSetupState extends ConsumerState<LockSetupScreen> {
  String _pin = '';
  String? _first, _error;
  bool _busy = false;

  void _onPin(String value) {
    if (_busy) return;
    setState(() {
      _pin = value;
      _error = null;
    });
    if (value.length < kPinLength) return;
    if (_first == null) {
      setState(() {
        _first = value;
        _pin = '';
      });
    } else if (_first != value) {
      setState(() {
        _first = null;
        _pin = '';
        _error = 'The PINs did not match. Choose again.';
      });
    } else {
      _save(value);
    }
  }

  Future<void> _save(String pin) async {
    final owner = ref.read(storeProvider).account;
    if (owner == null) return;
    setState(() => _busy = true);
    try {
      // Fingerprint is only switched on after one successful scan.
      var biometric = false;
      if (await hasBiometrics()) biometric = await askBiometric('Scan your fingerprint to use it for log in');
      if (!mounted) return;
      await ref.read(lockProvider.notifier).setPin(owner, pin, biometric: biometric);
      if (mounted) _leave();
    } catch (e) {
      debugPrint('lock setup: $e');
      if (mounted) {
        setState(() {
          _first = null;
          _pin = '';
          _error = 'Could not save the PIN. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _skip() async {
    final owner = ref.read(storeProvider).account;
    if (owner == null) return;
    try {
      await ref.read(lockProvider.notifier).skip(owner);
      if (mounted) _leave();
    } catch (e) {
      debugPrint('lock skip: $e');
      if (mounted) setState(() => _error = 'Could not save. Try again.');
    }
  }

  void _leave() {
    ref.read(navProvider).go('/');
    // Back must not return to this screen.
    ref.read(navHistoryProvider).clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final confirming = _first != null;
    return Scaffold(
      backgroundColor: c.paper,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('AzzInvoice', style: AppText.wordmark(c.ink)),
                  const SizedBox(height: Space.xl),
                  Text(confirming ? 'Enter the PIN again' : 'Set a login PIN', style: AppText.h1(c.ink)),
                  const SizedBox(height: Space.xs),
                  Text(
                    'After you log out, use this PIN or your fingerprint to log back in on this phone.',
                    style: AppText.body(c.muted),
                  ),
                  const SizedBox(height: Space.lg),
                  _PinField(
                    // A new field for the second entry, so it takes focus again.
                    key: ValueKey(confirming),
                    label: confirming ? 'Confirm PIN' : '4-digit PIN',
                    value: _pin,
                    error: _error,
                    onChanged: _onPin,
                  ),
                  const SizedBox(height: Space.md),
                  if (_busy)
                    Text('Saving', textAlign: TextAlign.center, style: AppText.body(c.muted))
                  else
                    Center(child: LinkButton('Not now', onPressed: _skip)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown on the login screen after "Log out", in place of the password form.
class QuickLogin extends ConsumerStatefulWidget {
  const QuickLogin({super.key, required this.onUsePassword, required this.onLockedOut});
  final VoidCallback onUsePassword, onLockedOut;

  @override
  ConsumerState<QuickLogin> createState() => _QuickLoginState();
}

class _QuickLoginState extends ConsumerState<QuickLogin> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  bool _canScan = false;

  @override
  void initState() {
    super.initState();
    hasBiometrics().then((ok) {
      if (mounted) setState(() => _canScan = ok);
    });
  }

  void _open() => ref.read(storeProvider.notifier).update((s) => s.unlock());

  Future<void> _onPin(String value) async {
    if (_busy) return;
    setState(() {
      _pin = value;
      _error = null;
    });
    if (value.length < kPinLength) return;
    setState(() => _busy = true);
    try {
      final result = await ref.read(lockProvider.notifier).checkPin(value);
      if (!mounted) return;
      switch (result) {
        case PinResult.ok:
          _open();
        case PinResult.wrong:
          final left = kMaxPinTries - (ref.read(lockProvider)?.fails ?? 0);
          setState(() {
            _pin = '';
            _error = 'Wrong PIN. $left ${left == 1 ? 'try' : 'tries'} left.';
          });
        case PinResult.tooMany:
          await _lockOut();
      }
    } catch (e) {
      debugPrint('pin: $e');
      if (mounted) {
        setState(() {
          _pin = '';
          _error = 'Could not check the PIN. Use your password.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Too many wrong PINs: forget the PIN and the session. Only the password works now.
  Future<void> _lockOut() async {
    final token = ref.read(storeProvider).token;
    final store = ref.read(storeProvider.notifier);
    final lock = ref.read(lockProvider.notifier);
    unawaited(logout(token).catchError((Object _) {}));
    store.update((s) => s.logout());
    widget.onLockedOut();
    await lock.clear();
  }

  Future<void> _scan() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (await askBiometric('Log in to AzzInvoice') && mounted) {
        await ref.read(lockProvider.notifier).resetFails();
        if (mounted) _open();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final useScan = _canScan && (ref.watch(lockProvider)?.biometric ?? false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _PinField(label: 'Enter your PIN', value: _pin, error: _error, onChanged: _onPin),
        if (useScan) ...[
          const SizedBox(height: Space.sm),
          AppButton(label: 'Use fingerprint', variant: ButtonVariant.ink, block: true, onPressed: _busy ? null : _scan),
        ],
        const SizedBox(height: Space.md),
        Center(child: LinkButton('Use password instead', onPressed: widget.onUsePassword)),
      ],
    );
  }
}
