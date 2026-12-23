import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/services/api.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/ui.dart';
import '../state/biz_sync.dart';
import '../state/lock.dart';
import '../state/store.dart';
import 'lock_screen.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, required this.signup});
  final bool signup;

  @override
  ConsumerState<AuthScreen> createState() => _AuthState();
}

class _AuthState extends ConsumerState<AuthScreen> {
  String _login = '', _pw = '';
  String? _loginErr, _pwErr;
  bool _busy = false, _showPw = false, _usePassword = false;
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
    final mobile = RegExp(r'^[6-9]\d{9}$')
        .hasMatch(_login.replaceAll(RegExp(r'\s'), ''));
    setState(() {
      _loginErr = _login.contains('@') || mobile
          ? null
          : 'Enter a 10-digit mobile number or an email';
      _pwErr = _pw.length < 6 ? 'At least 6 characters' : null;
    });
    if (_loginErr != null || _pwErr != null) return _focusError();
    setState(() => _busy = true);
    final store = ref.read(storeProvider.notifier);
    try {
      final r = await authenticate(widget.signup, _login.trim(), _pw);
      // The router's redirect then moves to / or /setup.
      store.update(
        (s) => s.signIn(login: r.login, token: r.token, remote: r.shops),
      );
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

  void _switchMode(bool signup) {
    if (_busy || signup == widget.signup) return;
    ref.read(navProvider).go(signup ? '/signup' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final slip = _BillSlip(signup: widget.signup);
    // PIN or fingerprint is offered only to the account that set it, while its session is saved.
    final app = ref.watch(storeProvider.select((s) => (s.signedIn, s.account, s.token != null)));
    final lock = ref.watch(lockProvider);
    final quick = lockSupported && !widget.signup && !_usePassword && !app.$1 && app.$3 && lock != null && lock.hasPin && lock.owner == app.$2;
    final form = quick
        ? QuickLogin(
            onUsePassword: () => setState(() => _usePassword = true),
            onLockedOut: () => setState(() {
              _usePassword = true;
              _pwErr = 'Too many wrong PINs. Log in with your password.';
            }),
          )
        : _form(context);
    return Scaffold(
      backgroundColor: c.paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            // Phone: slip above the form. Wide: the two sit side by side.
            final wide = box.maxWidth >= Breakpoints.nav;
            return Align(
              alignment: wide ? Alignment.center : Alignment.topCenter,
              child: SingleChildScrollView(
                padding: EdgeInsets.all(wide ? Space.xl : Space.md),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 960 : 480),
                  child: wide
                      ? Row(
                          children: [
                            Expanded(child: slip),
                            const SizedBox(width: Space.x2l),
                            Expanded(child: form),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            slip,
                            const SizedBox(height: Space.lg),
                            form,
                          ],
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final c = context.colors;
    final signup = widget.signup;
    const gap = SizedBox(height: Space.sm);
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Segmented<bool>(
            label: 'Log in or create an account',
            value: signup,
            options: const [
              Option(false, 'Log in'),
              Option(true, 'Create account'),
            ],
            onChanged: _switchMode,
          ),
          const SizedBox(height: Space.lg),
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
              minHeight: 52,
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
              obscureText: !_showPw,
              autofillHints: [
                signup ? AutofillHints.newPassword : AutofillHints.password,
              ],
              minHeight: 52,
              suffix: LinkButton(
                _showPw ? 'Hide' : 'Show',
                style: AppText.body(
                  c.muted,
                  size: FontSizes.sm,
                  weight: FontWeight.w500,
                ),
                onPressed: () => setState(() => _showPw = !_showPw),
              ),
            ),
          ),
          gap,
          AppButton(
            label: _busy
                ? 'Please wait'
                : (signup ? 'Create account' : 'Log in'),
            variant: ButtonVariant.ink,
            block: true,
            onPressed: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }
}

/// The dark header, cut like the torn end of a printed bill.
class _BillSlip extends StatelessWidget {
  const _BillSlip({required this.signup});
  final bool signup;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ClipPath(
      clipper: const _TornEdge(),
      child: ColoredBox(
        color: c.board,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.lg,
            Space.lg,
            Space.lg,
            Space.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('AzzInvoice', style: AppText.wordmark(c.boardType)),
              const SizedBox(height: Space.xl),
              Container(width: Space.xl, height: 4, color: c.accent),
              const SizedBox(height: Space.md),
              Semantics(
                header: true,
                child: Text(
                  signup ? 'Create your account' : 'Welcome back',
                  style: AppText.h1(c.boardType, size: FontSizes.x3l),
                ),
              ),
              const SizedBox(height: Space.xs),
              Text(
                signup
                    ? 'One account for your shop, or several.'
                    : 'Sign in to your shop.',
                style: AppText.body(c.boardType.withValues(alpha: 0.78)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded top corners and a zigzag bottom.
class _TornEdge extends CustomClipper<Path> {
  const _TornEdge();

  @override
  Path getClip(Size size) {
    const r = Radius.circular(Radii.modal);
    const depth = 8.0;
    final teeth = (size.width / 16).round().clamp(1, 200);
    final step = size.width / teeth;
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, Radii.modal)
      ..arcToPoint(const Offset(Radii.modal, 0), radius: r)
      ..lineTo(size.width - Radii.modal, 0)
      ..arcToPoint(Offset(size.width, Radii.modal), radius: r)
      ..lineTo(size.width, size.height);
    for (var i = teeth - 1; i >= 0; i--) {
      path
        ..lineTo(step * i + step / 2, size.height - depth)
        ..lineTo(step * i, size.height);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge oldClipper) => false;
}
