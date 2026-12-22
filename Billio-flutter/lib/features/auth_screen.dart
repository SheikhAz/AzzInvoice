import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/services/api.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/ui.dart';
import '../state/biz_sync.dart';
import '../state/store.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, required this.signup});
  final bool signup;

  @override
  ConsumerState<AuthScreen> createState() => _AuthState();
}

class _AuthState extends ConsumerState<AuthScreen> {
  String _login = '', _pw = '';
  String? _loginErr, _pwErr;
  bool _busy = false;
  final _loginFocus = FocusNode(), _pwFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _pwErr = sessionNotice;
    sessionNotice = null;
  }

  @override
  void dispose() {
    _loginFocus.dispose();
    _pwFocus.dispose();
    super.dispose();
  }

  void _focusError() {
    if (_loginErr != null) {
      _loginFocus.requestFocus();
    } else if (_pwErr != null) {
      _pwFocus.requestFocus();
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final mobile = RegExp(r'^[6-9]\d{9}$').hasMatch(_login.replaceAll(RegExp(r'\s'), ''));
    setState(() {
      _loginErr = _login.contains('@') || mobile ? null : 'Enter a 10-digit mobile number or an email';
      _pwErr = _pw.length < 6 ? 'At least 6 characters' : null;
    });
    if (_loginErr != null || _pwErr != null) return _focusError();
    setState(() => _busy = true);
    final store = ref.read(storeProvider.notifier);
    try {
      final r = await authenticate(widget.signup, _login.trim(), _pw);
      // The router's redirect then moves to / or /setup.
      store.update((s) => s.signIn(login: r.login, token: r.token, remote: r.shops));
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _loginErr = e.fields['login'];
        _pwErr = e.fields['password'] ?? (_loginErr == null ? e.message : null);
      });
      _focusError();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final signup = widget.signup;
    final muted = AppText.body(c.muted);
    final small = AppText.body(c.muted, size: FontSizes.sm);
    const gap = SizedBox(height: Space.md);
    return Scaffold(
      backgroundColor: c.paper,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 544),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.lg),
              children: [
                Text('Rangbill', style: AppText.wordmark(c.ink)),
                const SizedBox(height: Space.lg),
                StockSurface(
                  padding: const EdgeInsets.all(Space.lg),
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(signup ? 'Create your account' : 'Welcome back', style: AppText.h1(c.print)),
                        const SizedBox(height: Space.x2s),
                        Text(signup ? 'One account for your shop, or several.' : 'Sign in to your shop.', style: muted),
                        gap,
                        AppField(
                          label: 'Mobile number or email',
                          error: _loginErr,
                          child: AppInput(
                            value: _login,
                            onChanged: (v) => _login = v,
                            onSubmitted: (_) => _pwFocus.requestFocus(),
                            focusNode: _loginFocus,
                            invalid: _loginErr != null,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.username],
                          ),
                        ),
                        gap,
                        AppField(
                          label: 'Password',
                          error: _pwErr,
                          hint: signup ? 'At least 6 characters' : null,
                          child: AppInput(
                            value: _pw,
                            onChanged: (v) => _pw = v,
                            onSubmitted: (_) => _submit(),
                            focusNode: _pwFocus,
                            invalid: _pwErr != null,
                            obscureText: true,
                            autofillHints: [signup ? AutofillHints.newPassword : AutofillHints.password],
                          ),
                        ),
                        gap,
                        AppButton(
                          label: _busy ? 'Please wait' : (signup ? 'Create account' : 'Log in'),
                          variant: ButtonVariant.ink,
                          block: true,
                          onPressed: _busy ? null : _submit,
                        ),
                        gap,
                        Wrap(
                          children: [
                            Text(signup ? 'Already have an account? ' : 'New here? ', style: small),
                            LinkButton(
                              signup ? 'Log in' : 'Create an account',
                              style: small,
                              onPressed: () => ref.read(navProvider).go(signup ? '/login' : '/signup'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
