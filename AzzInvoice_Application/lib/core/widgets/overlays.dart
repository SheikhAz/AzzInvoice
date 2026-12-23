// Toast and pop-up menu from components/ui.jsx.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';
import 'stock_surface.dart';
import 'ui.dart' show AppButton, ButtonVariant, Pressable;

typedef ToastAction = ({String label, VoidCallback run});

/// Put once above the navigator: `MaterialApp(builder: (_, child) => ToastHost(child: child!))`.
class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.child});
  final Widget child;

  static ToastHostState of(BuildContext context) => context.findAncestorStateOfType<ToastHostState>()!;

  @override
  State<ToastHost> createState() => ToastHostState();
}

class ToastHostState extends State<ToastHost> {
  ({String message, ToastAction? action, int key})? _toast;
  Timer? _timer;
  int _count = 0;

  void show(String message, {ToastAction? action}) {
    _timer?.cancel();
    setState(() => _toast = (message: message, action: action, key: ++_count));
    _timer = Timer(Duration(milliseconds: action != null ? 7000 : 3500), _hide);
  }

  void _hide() {
    if (mounted) setState(() => _toast = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = _toast;
    final media = MediaQuery.of(context);
    final bottom = media.size.width >= Breakpoints.nav ? Space.lg : 60 + Space.md + media.padding.bottom;
    return Stack(
      children: [
        widget.child,
        if (t != null)
          Positioned(
            left: Space.md,
            right: Space.md,
            bottom: bottom + media.viewInsets.bottom,
            child: Center(
              child: TweenAnimationBuilder<double>(
                key: ValueKey(t.key),
                tween: Tween(begin: 0, end: 1),
                duration: media.disableAnimations ? Duration.zero : Motion.short,
                curve: Motion.easeOut,
                builder: (context, v, child) => Opacity(
                  opacity: v,
                  child: Transform.translate(offset: Offset(0, Space.xs * (1 - v)), child: child),
                ),
                child: Semantics(
                  liveRegion: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 512),
                    child: Material(
                      type: MaterialType.transparency,
                      child: SurfaceBox(
                        color: c.board,
                        radius: Radii.card,
                        shadows: ShadowRecipe.castLift(c),
                        padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: Space.md,
                          children: [
                            Flexible(child: Text(t.message, style: AppText.body(c.boardType))),
                            if (t.action != null)
                              Pressable(
                                onPressed: () {
                                  t.action!.run();
                                  _hide();
                                },
                                builder: (context, hovered, _) => ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: 32),
                                  child: Center(
                                    widthFactor: 1,
                                    heightFactor: 1,
                                    child: Text(
                                      t.action!.label,
                                      style: AppText.body(
                                        c.boardType,
                                        weight: FontWeight.w600,
                                      ).copyWith(decoration: TextDecoration.underline, decorationColor: hovered ? c.accent : c.boardType),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A button that opens a floating list under itself; closes on outside tap or Escape.
class AnchoredDropdown extends StatefulWidget {
  const AnchoredDropdown({super.key, required this.anchor, required this.itemsBuilder, this.alignEnd = false});

  final Widget Function(BuildContext context, VoidCallback toggle, bool open) anchor;
  final List<Widget> Function(BuildContext context, VoidCallback close) itemsBuilder;
  final bool alignEnd;

  @override
  State<AnchoredDropdown> createState() => _AnchoredDropdownState();
}

class _AnchoredDropdownState extends State<AnchoredDropdown> {
  final _controller = OverlayPortalController();
  final _link = LayerLink();

  void _toggle() => setState(_controller.toggle);

  void _close() {
    if (_controller.isShowing) setState(_controller.hide);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final end = widget.alignEnd;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
      child: TapRegion(
        groupId: _link,
        onTapOutside: (_) => _close(),
        child: CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _controller,
            overlayChildBuilder: (context) => Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: end ? Alignment.bottomRight : Alignment.bottomLeft,
                followerAnchor: end ? Alignment.topRight : Alignment.topLeft,
                child: TapRegion(
                  groupId: _link,
                  child: Material(
                    type: MaterialType.transparency,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 208, maxWidth: 320, maxHeight: 360),
                      child: IntrinsicWidth(
                        child: SurfaceBox(
                          color: c.cotton,
                          radius: Radii.card,
                          shadows: ShadowRecipe.edge(c) + ShadowRecipe.castLift(c),
                          padding: const EdgeInsets.all(Space.x2s),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: widget.itemsBuilder(context, _close),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            child: widget.anchor(context, _toggle, _controller.isShowing),
          ),
        ),
      ),
    );
  }
}

/// `.menu__item`
class MenuRow extends StatelessWidget {
  const MenuRow({super.key, required this.label, required this.onPressed, this.icon, this.selected});
  final String label;
  final VoidCallback onPressed;
  final AppIcons? icon;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onPressed: onPressed,
      selected: selected,
      builder: (context, hovered, pressed) => Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: Space.sm),
        decoration: BoxDecoration(
          color: pressed ? c.paper3 : (hovered ? c.paper2 : Colors.transparent),
          borderRadius: BorderRadius.circular(Radii.input),
        ),
        child: Row(
          spacing: Space.xs,
          children: [
            if (icon != null) AppIcon(icon!, size: 16, color: c.print) else const SizedBox(width: 16),
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(c.print)),
            ),
          ],
        ),
      ),
    );
  }
}

typedef AppMenuItem = ({String label, AppIcons icon, VoidCallback run});

/// The three-dot row menu.
class AppMenuButton extends StatelessWidget {
  const AppMenuButton({super.key, required this.label, required this.items});
  final String label;
  final List<AppMenuItem> items;

  @override
  Widget build(BuildContext context) {
    return AnchoredDropdown(
      alignEnd: true,
      anchor: (context, toggle, _) => AppButton(variant: ButtonVariant.bare, icon: AppIcons.more, semanticLabel: label, onPressed: toggle),
      itemsBuilder: (context, close) => [
        for (final it in items)
          MenuRow(
            label: it.label,
            icon: it.icon,
            onPressed: () {
              close();
              it.run();
            },
          ),
      ],
    );
  }
}
