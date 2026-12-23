// components/Modal.jsx: glass dialog, a bottom sheet on phones and a centred panel above 640.
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'ui.dart';

/// saturate(1.5)
const List<double> _saturate = [
  1.3935, -0.3575, -0.036, 0, 0, //
  -0.1065, 1.1425, -0.036, 0, 0, //
  -0.1065, -0.3575, 1.464, 0, 0, //
  0, 0, 0, 1, 0,
];

/// Opens [builder] (which should return an [AppModal]) over a blurred scrim.
Future<T?> showAppModal<T>(BuildContext context, {required WidgetBuilder builder}) {
  final reduce = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: reduce ? Duration.zero : Motion.long,
    pageBuilder: (context, _, _) => builder(context),
    transitionBuilder: (context, animation, _, child) => AppModalTransition(animation: animation, child: child),
  );
}

/// Scrim fade plus the panel's "sheetup". Also usable from a router's custom page.
class AppModalTransition extends StatelessWidget {
  const AppModalTransition({super.key, required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rise = CurvedAnimation(parent: animation, curve: Motion.easeOut);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            // The blur and tint are animated directly: an opacity layer around a
            // BackdropFilter leaves it nothing to blur until the fade ends.
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, _) {
                // .modal__scrim fades over --dur-short (220 of the 420ms route).
                final v = const Interval(0, 220 / 420, curve: Motion.easeOut).transform(animation.value);
                return BackdropFilter(
                  enabled: kDiagBlur && v > 0,
                  filter: ui.ImageFilter.blur(sigmaX: 6 * v, sigmaY: 6 * v),
                  child: ColoredBox(color: context.colors.deep.withValues(alpha: 0.5 * v)),
                );
              },
            ),
          ),
        ),
        AnimatedBuilder(
          animation: rise,
          builder: (context, child) => Opacity(
            opacity: rise.value.clamp(0.0, 1.0),
            child: Transform.translate(offset: Offset(0, Space.xl * (1 - rise.value)), child: child),
          ),
          child: child,
        ),
      ],
    );
  }
}

class AppModal extends StatelessWidget {
  const AppModal({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.total,
    this.onClose,
    this.wide = false,
    this.bodyController,
    this.closable = true,
    this.sheenKey,
  });

  final String title;
  final Widget child;

  /// Footer buttons.
  final List<Widget> actions;

  /// The running total shown in the bill dialog's footer.
  final ({String label, String value})? total;

  /// Defaults to popping the current route.
  final VoidCallback? onClose;
  final bool wide;

  /// Lets a dialog scroll its body, for example back to the top on a new step.
  final ScrollController? bodyController;

  /// False for a dialog that must be completed: no close button or Escape.
  final bool closable;

  /// A new value replays the shine.
  final Object? sheenKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = MediaQuery.of(context);
    final size = media.size;
    final phone = size.width < Breakpoints.sm;
    final VoidCallback close = !closable ? () {} : onClose ?? () => Navigator.of(context).maybePop();
    final radius = phone ? const BorderRadius.vertical(top: Radius.circular(Radii.modal)) : BorderRadius.circular(Radii.modal);
    final maxWidth = wide && size.width >= Breakpoints.wide ? 1088.0 : 576.0;
    final available = size.height - media.viewInsets.bottom;
    final maxHeight = (available * (phone ? 0.94 : 0.90)).clamp(0.0, available);

    final header = Stack(
      children: [
        if (phone)
          Positioned(
            top: Space.xs,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: c.rule2, borderRadius: BorderRadius.circular(Radii.pill)),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.md, Space.xs),
          child: Row(
            spacing: Space.md,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: Space.xs),
                  child: Semantics(
                    header: true,
                    child: Text(title, style: AppText.h2(c.ink, size: FontSizes.xl)),
                  ),
                ),
              ),
              if (closable) AppButton(variant: ButtonVariant.bare, icon: AppIcons.x, semanticLabel: 'Close', onPressed: close),
            ],
          ),
        ),
      ],
    );

    Widget? footer;
    if (actions.isNotEmpty) {
      final sum = total == null
          ? null
          : Row(
              mainAxisAlignment: phone ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: Space.md,
              children: [
                Text(total!.label, style: AppText.body(c.muted)),
                Text(total!.value, style: AppText.mono(c.ink, size: FontSizes.xl)),
              ],
            );
      final buttons = Row(
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: phone ? MainAxisSize.max : MainAxisSize.min,
        spacing: Space.sm,
        children: [
          for (final a in actions)
            phone
                ? Expanded(child: a)
                : ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 144),
                    child: IntrinsicWidth(child: a),
                  ),
        ],
      );
      footer = Container(
        padding: EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, Space.md + (media.viewInsets.bottom > 0 ? 0 : media.padding.bottom)),
        decoration: BoxDecoration(
          color: c.cotton.withValues(alpha: 0.6),
          border: Border(top: BorderSide(color: c.lit.withValues(alpha: 0.35))),
        ),
        child: sum == null
            ? Align(alignment: Alignment.centerRight, heightFactor: 1, child: buttons)
            : phone
            ? Column(mainAxisSize: MainAxisSize.min, spacing: Space.sm, children: [sum, buttons])
            : Row(
                spacing: Space.sm,
                children: [
                  Expanded(child: sum),
                  buttons,
                ],
              ),
      );
    }

    final panel = CustomPaint(
      painter: _PanelShadow(
        color: c.deep.withValues(alpha: phone ? 0.5 : 0.55),
        offset: phone ? -20 : 30,
        blur: phone ? 50 : 70,
        spread: phone ? -20 : -24,
        radius: radius,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          enabled: kDiagBlur,
          filter: ui.ImageFilter.compose(outer: const ColorFilter.matrix(_saturate), inner: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22)),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [c.cotton.withValues(alpha: 0.86), c.cotton.withValues(alpha: 0.70)],
              ),
            ),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: c.lit.withValues(alpha: 0.5)),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: const Alignment(-1, -0.55),
                    end: const Alignment(1, 0.55),
                    colors: [
                      c.lit.withValues(alpha: 0.4),
                      c.lit.withValues(alpha: 0),
                      c.lit.withValues(alpha: 0),
                      c.lit.withValues(alpha: 0.16),
                    ],
                    stops: const [0, 0.26, 0.72, 1],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(child: IgnorePointer(child: _Sheen(key: ValueKey(sheenKey)))),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        Flexible(
                          child: SingleChildScrollView(
                            controller: bodyController,
                            padding: const EdgeInsets.fromLTRB(Space.lg, Space.xs, Space.lg, Space.md),
                            child: child,
                          ),
                        ),
                        ?footer,
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
      child: FocusScope(
        autofocus: true,
        child: Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: Align(
            alignment: phone ? Alignment.bottomCenter : Alignment.center,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
              child: SizedBox(
                width: double.infinity,
                child: Material(
                  type: MaterialType.transparency,
                  child: Semantics(scopesRoute: true, namesRoute: true, label: title, explicitChildNodes: true, child: panel),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The panel's outer box-shadow. As in CSS it is never painted underneath the
/// panel, which matters here because the panel is translucent.
class _PanelShadow extends CustomPainter {
  const _PanelShadow({required this.color, required this.offset, required this.blur, required this.spread, required this.radius});
  final Color color;
  final double offset, blur, spread;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (!kDiagShadows) return;
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipPath(
      Path.combine(PathOperation.difference, Path()..addRect(rect.inflate(blur * 2)), Path()..addRRect(radius.toRRect(rect))),
    );
    // Equal corners keep the blur on the renderer's rounded-rect fast path.
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(Radii.modal)).shift(Offset(0, offset)).inflate(spread),
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PanelShadow old) =>
      old.color != color || old.offset != offset || old.blur != blur || old.spread != spread || old.radius != radius;
}

/// The one-time highlight that sweeps across the glass as it opens.
class _Sheen extends StatefulWidget {
  const _Sheen({super.key});

  @override
  State<_Sheen> createState() => _SheenState();
}

class _SheenState extends State<_Sheen> with SingleTickerProviderStateMixin {
  // 250ms delay followed by a 1400ms sweep.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1650));
  late final Animation<double> _sweep = CurvedAnimation(
    parent: _c,
    curve: const Interval(250 / 1650, 1, curve: Motion.easeOut),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !MediaQuery.disableAnimationsOf(context)) {
      _started = true;
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lit = context.colors.lit;
    return AnimatedBuilder(
      animation: _sweep,
      builder: (context, child) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: 0.4,
        child: FractionalTranslation(
          translation: Offset(-1.2 + 4.6 * _sweep.value, 0),
          child: Transform(alignment: Alignment.center, transform: Matrix4.skewX(-0.314), child: child),
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [lit.withValues(alpha: 0), lit.withValues(alpha: 0.35), lit.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}
