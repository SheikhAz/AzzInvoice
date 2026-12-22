// Design-system widgets: components/ui.jsx plus the control classes in app.css.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';
import 'stock_surface.dart';

export 'app_icon.dart';
export 'overlays.dart';
export 'stock_surface.dart';

typedef PressableBuilder = Widget Function(BuildContext context, bool hovered, bool pressed);

/// Hover, press, keyboard activation and the 2px focus ring shared by every control.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.radius = Radii.input,
    this.semanticLabel,
    this.selected,
    this.focusNode,
  });

  final VoidCallback? onPressed;
  final PressableBuilder builder;
  final double radius;
  final String? semanticLabel;
  final bool? selected;
  final FocusNode? focusNode;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hover = false, _down = false, _focus = false;

  void _set(VoidCallback change) {
    if (mounted) setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: enabled,
        focusNode: widget.focusNode,
        mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
        onShowHoverHighlight: (v) => _set(() => _hover = v),
        onShowFocusHighlight: (v) => _set(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          onTapDown: enabled ? (_) => _set(() => _down = true) : null,
          onTapUp: (_) => _set(() => _down = false),
          onTapCancel: () => _set(() => _down = false),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: _focus
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.radius + 2),
                    border: Border.all(color: context.colors.focus, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
                  )
                : const BoxDecoration(),
            child: widget.semanticLabel == null
                ? widget.builder(context, _hover && enabled, _down && enabled)
                : ExcludeSemantics(child: widget.builder(context, _hover && enabled, _down && enabled)),
          ),
        ),
      ),
    );
  }
}

class Spinner extends StatefulWidget {
  const Spinner({super.key, this.size = 16, this.color});
  final double size;
  final Color? color;

  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? DefaultTextStyle.of(context).style.color ?? context.colors.ink;
    return RotationTransition(
      turns: _c,
      child: CustomPaint(size: Size.square(widget.size), painter: _ArcPainter(color)),
    );
  }
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawArc(
    (Offset.zero & size).deflate(1),
    0.785,
    4.712,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color,
  );

  @override
  bool shouldRepaint(_ArcPainter old) => old.color != color;
}

enum ButtonVariant { card, ink, bare }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    this.label,
    this.onPressed,
    this.variant = ButtonVariant.card,
    this.icon,
    this.busy = false,
    this.block = false,
    this.quiet = false,
    this.semanticLabel,
  }) : assert(label != null || icon != null);

  final String? label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final ButtonVariant variant;
  final AppIcons? icon;
  final bool busy, block, quiet;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final iconOnly = label == null;
    final side = isCoarsePointer ? 48.0 : 40.0;
    final fg = switch (variant) {
      ButtonVariant.card => quiet ? c.muted : c.print,
      ButtonVariant.ink => c.boardType,
      ButtonVariant.bare => quiet ? c.muted : c.ink,
    };
    final shadow = c.isDark || variant == ButtonVariant.bare
        ? null
        : variant == ButtonVariant.card
        ? [Shadow(offset: const Offset(0.5, 0.75), color: c.cotton)]
        : [Shadow(offset: const Offset(0, -0.75), color: c.ink)];

    return Opacity(
      opacity: onPressed == null || busy ? 0.55 : 1,
      child: Pressable(
        onPressed: busy ? null : onPressed,
        radius: Radii.stock,
        semanticLabel: semanticLabel,
        builder: (context, hovered, pressed) {
          final lift = hovered && variant != ButtonVariant.bare;
          final content = DefaultTextStyle(
            style: AppText.body(fg, weight: FontWeight.w500, height: 1).copyWith(shadows: shadow),
            child: IconTheme(
              data: IconThemeData(color: fg),
              child: Row(
                mainAxisSize: block ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy) Spinner(color: fg) else if (icon != null) AppIcon(icon!, size: iconOnly ? 20 : 18),
                  if (!iconOnly) ...[
                    if (busy || icon != null) const SizedBox(width: Space.xs),
                    Flexible(child: Text(label!, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                ],
              ),
            ),
          );
          final sized = ConstrainedBox(
            constraints: BoxConstraints(minHeight: side, minWidth: iconOnly ? side : 0),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: iconOnly ? 0 : Space.md),
              child: Center(widthFactor: block ? null : 1, heightFactor: 1, child: content),
            ),
          );
          final body = switch (variant) {
            ButtonVariant.card => SurfaceBox(
              color: c.cotton,
              textured: true,
              shadows: ShadowRecipe.edge(c) + (lift ? ShadowRecipe.castLift(c) : ShadowRecipe.cast(c)),
              child: sized,
            ),
            ButtonVariant.ink => SurfaceBox(color: c.board, shadows: lift ? ShadowRecipe.castLift(c) : ShadowRecipe.cast(c), child: sized),
            ButtonVariant.bare => SurfaceBox(color: hovered ? c.paper3 : Colors.transparent, child: sized),
          };
          return AnimatedContainer(
            duration: Motion.micro,
            curve: Motion.easeOut,
            transform: Matrix4.translationValues(0, pressed ? 1 : (lift ? -1 : 0), 0),
            child: body,
          );
        },
      ),
    );
  }
}

/// `.linkbtn`
class LinkButton extends StatelessWidget {
  const LinkButton(this.label, {super.key, required this.onPressed, this.style});
  final String label;
  final VoidCallback? onPressed;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      radius: 2,
      builder: (context, hovered, _) {
        final base = DefaultTextStyle.of(context).style.merge(style);
        return Text(
          label,
          style: base.copyWith(
            decoration: TextDecoration.underline,
            decorationThickness: 1,
            decorationColor: hovered ? context.colors.accent2 : base.color,
          ),
        );
      },
    );
  }
}

/// `.field__msg`. Always keeps one line of height so forms do not jump.
class FieldMessage extends StatelessWidget {
  const FieldMessage({super.key, this.error, this.hint});
  final String? error, hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isError = error != null && error!.isNotEmpty;
    final text = isError ? error! : (hint ?? '');
    return Semantics(
      liveRegion: isError,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(FontSizes.sm * 1.4)),
        child: Text(text, style: AppText.body(isError ? c.error : c.muted, size: FontSizes.sm, height: 1.4)),
      ),
    );
  }
}

/// Label, control and message.
class AppField extends StatelessWidget {
  const AppField({super.key, required this.label, required this.child, this.error, this.hint, this.showMessage = true});

  final String label;
  final Widget child;
  final String? error, hint;
  final bool showMessage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label),
        const SizedBox(height: Space.x2s),
        Semantics(label: label, child: child),
        if (showMessage) ...[const SizedBox(height: Space.x2s), FieldMessage(error: error, hint: hint)],
      ],
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: AppText.body(context.colors.muted, size: FontSizes.sm, weight: FontWeight.w500, height: 1.4),
  );
}

/// The bordered box behind inputs, selects and date fields.
class InputFrame extends StatelessWidget {
  const InputFrame({
    super.key,
    required this.child,
    this.focused = false,
    this.hovered = false,
    this.invalid = false,
    this.dimmed = false,
    this.minHeight,
    this.fill,
  });

  final Widget child;
  final bool focused, hovered, invalid, dimmed;
  final double? minHeight;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: dimmed ? 0.55 : 1,
      child: AnimatedContainer(
        duration: Motion.micro,
        constraints: BoxConstraints(minHeight: minHeight ?? (isCoarsePointer ? 48 : 40)),
        decoration: BoxDecoration(
          color: fill ?? (hovered ? c.paper : c.cotton),
          borderRadius: BorderRadius.circular(Radii.input),
          border: Border.all(color: invalid ? c.error : c.muted),
        ),
         // Always present, so the text field is not rebuilt when it gets focus.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.input),
          border: Border.all(color: focused ? c.focus : Colors.transparent, width: 2),
        ),
        child: child,
      ),
    );
  }
}

/// `.input`. Controlled like a React input: pass [value] and [onChanged].
class AppInput extends StatefulWidget {
  const AppInput({
    super.key,
    this.value = '',
    this.onChanged,
    this.onSubmitted,
    this.placeholder,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.autofillHints,
    this.obscureText = false,
    this.readOnly = false,
    this.enabled = true,
    this.invalid = false,
    this.autofocus = false,
    this.lines = 1,
    this.mono = false,
    this.fontSize = FontSizes.md,
    this.textAlign = TextAlign.start,
    this.prefix,
    this.suffix,
    this.minHeight,
    this.focusNode,
  });

  final String value;
  final ValueChanged<String>? onChanged, onSubmitted;
  final String? placeholder;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final bool obscureText, readOnly, enabled, invalid, autofocus, mono;

  /// More than one line renders the textarea style.
  final int lines;
  final double fontSize;
  final TextAlign textAlign;
  final Widget? prefix, suffix;
  final double? minHeight;
  final FocusNode? focusNode;

  @override
  State<AppInput> createState() => _AppInputState();
}

class _AppInputState extends State<AppInput> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);
  FocusNode? _ownNode;
  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());
  bool _hover = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void didUpdateWidget(AppInput old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _ownNode)?.removeListener(_refresh);
      _node.addListener(_refresh);
    }
    // Only controlled inputs are written back to, so an uncontrolled one keeps what was typed.
    if (widget.onChanged != null && widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _node.removeListener(_refresh);
    _ownNode?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = widget.lines > 1;
    final style = widget.mono
        ? AppText.mono(c.print, size: widget.fontSize, height: 1.4)
        : AppText.body(c.print, size: widget.fontSize, height: 1.4);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InputFrame(
        focused: _node.hasFocus,
        hovered: _hover,
        invalid: widget.invalid,
        dimmed: !widget.enabled || widget.readOnly,
        minHeight: widget.minHeight ?? (area ? 56 : null),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _node.requestFocus,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: Space.sm, vertical: area ? Space.xs : 0),
            child: Row(
              children: [
                if (widget.prefix != null) ...[widget.prefix!, const SizedBox(width: Space.xs)],
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _node,
                    onChanged: widget.onChanged,
                    onSubmitted: widget.onSubmitted,
                    keyboardType: widget.keyboardType ?? (area ? TextInputType.multiline : null),
                    textCapitalization: widget.textCapitalization,
                    inputFormatters: widget.inputFormatters,
                    autofillHints: widget.autofillHints,
                    obscureText: widget.obscureText,
                    readOnly: widget.readOnly,
                    enabled: widget.enabled,
                    autofocus: widget.autofocus,
                    minLines: widget.lines,
                    maxLines: area ? null : 1,
                    textAlign: widget.textAlign,
                    style: style,
                    decoration: InputDecoration.collapsed(
                      hintText: widget.placeholder,
                      hintStyle: style.copyWith(color: c.muted),
                    ),
                  ),
                ),
                if (widget.suffix != null) ...[const SizedBox(width: Space.xs), widget.suffix!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.search`. [onChanged] is debounced so long lists stay at 60fps.
class SearchInput extends StatefulWidget {
  const SearchInput({
    super.key,
    required this.value,
    required this.onChanged,
    required this.placeholder,
    this.delay = const Duration(milliseconds: 250),
  });

  final String value, placeholder;
  final ValueChanged<String> onChanged;
  final Duration delay;

  @override
  State<SearchInput> createState() => _SearchInputState();
}

class _SearchInputState extends State<SearchInput> {
  late String _text = widget.value;
  Timer? _timer;

  @override
  void didUpdateWidget(SearchInput old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value) {
      _timer?.cancel();
      _text = widget.value;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppInput(
      value: _text,
      placeholder: widget.placeholder,
      keyboardType: TextInputType.webSearch,
      prefix: Padding(
        padding: const EdgeInsets.only(right: Space.x3s),
        child: AppIcon(AppIcons.search, size: 18, color: context.colors.muted),
      ),
      onChanged: (v) {
        _text = v;
        _timer?.cancel();
        _timer = Timer(widget.delay, () => widget.onChanged(v));
      },
    );
  }
}

@immutable
class Option<T> {
  const Option(this.value, this.label);
  final T value;
  final String label;
}

class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.invalid = false,
    this.focusNode,
  });

  final T value;
  final List<Option<T>> options;
  final ValueChanged<T>? onChanged;
  final bool invalid;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = AppText.body(c.print, height: 1.4);
    return InputFrame(
      invalid: invalid,
      dimmed: onChanged == null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.sm),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            focusNode: focusNode,
            isExpanded: true,
            isDense: true,
            style: style,
            dropdownColor: c.cotton,
            borderRadius: BorderRadius.circular(Radii.card),
            padding: const EdgeInsets.symmetric(vertical: 9),
            icon: AppIcon(AppIcons.chevron, size: 16, color: c.print),
            items: [
              for (final o in options)
                DropdownMenuItem(
                  value: o.value,
                  child: Text(o.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: onChanged == null ? null : (v) => onChanged!(v as T),
          ),
        ),
      ),
    );
  }
}

/// `input[type=date]`. [value] and the callback use yyyy-mm-dd.
class AppDateField extends StatelessWidget {
  const AppDateField({super.key, required this.value, required this.onChanged, this.min, this.max});

  final String value;
  final ValueChanged<String> onChanged;
  final String? min, max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final date = DateTime.tryParse(value);
    final text = date == null ? 'dd-mm-yyyy' : value.split('-').reversed.join('-');
    Future<void> pick() async {
      final first = DateTime.tryParse(min ?? '') ?? DateTime(2000);
      final last = DateTime.tryParse(max ?? '') ?? DateTime(2100);
      var initial = date ?? DateUtils.dateOnly(DateTime.now());
      if (initial.isBefore(first)) initial = first;
      if (initial.isAfter(last)) initial = last;
      final d = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last);
      if (d != null) {
        onChanged('${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}');
      }
    }

    return Pressable(
      onPressed: pick,
      builder: (context, hovered, _) => InputFrame(
        hovered: hovered,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: Text(text, style: AppText.body(date == null ? c.muted : c.print, height: 1.4)),
          ),
        ),
      ),
    );
  }
}

/// Arrow keys move the selection, as in the radiogroups of ui.jsx.
KeyEventResult _arrowSelect<T>(KeyEvent e, List<Option<T>> options, T value, ValueChanged<T> onChanged) {
  if (e is! KeyDownEvent) return KeyEventResult.ignored;
  final k = e.logicalKey;
  final d = k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.arrowDown
      ? 1
      : k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowUp
      ? -1
      : 0;
  if (d == 0) return KeyEventResult.ignored;
  final i = options.indexWhere((o) => o.value == value);
  onChanged(options[(i + d) % options.length].value);
  return KeyEventResult.handled;
}

class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.showLabel = false,
  });

  final String label;
  final T value;
  final List<Option<T>> options;
  final ValueChanged<T> onChanged;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final narrow = MediaQuery.sizeOf(context).width <= Breakpoints.phone;

    Widget option(Option<T> o) {
      final on = o.value == value;
      return Pressable(
        onPressed: () => onChanged(o.value),
        selected: on,
        builder: (context, hovered, pressed) {
          final inner = ConstrainedBox(
            constraints: BoxConstraints(minHeight: isCoarsePointer ? 48 : 36),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: narrow ? Space.xs : Space.md),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  o.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(on ? c.print : (hovered ? c.ink : c.muted), weight: FontWeight.w500, height: 1.3),
                ),
              ),
            ),
          );
          return SurfaceBox(
            radius: Radii.input,
            color: pressed ? c.paper3 : (on ? c.cotton : Colors.transparent),
            textured: on,
            shadows: on ? ShadowRecipe.edge(c) + ShadowRecipe.cast(c) : const ShadowRecipe(),
            child: inner,
          );
        },
      );
    }

    final track = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, e) => _arrowSelect(e, options, value, onChanged),
      child: Semantics(
        container: true,
        label: label,
        child: SurfaceBox(
          radius: Radii.segTrack,
          color: c.paper2,
          shadows: ShadowRecipe.pressGroove(c),
          padding: const EdgeInsets.all(Space.x2s),
          child: Row(
            mainAxisSize: narrow ? MainAxisSize.max : MainAxisSize.min,
            spacing: Space.x2s,
            children: [for (final o in options) narrow ? Expanded(child: option(o)) : Flexible(child: option(o))],
          ),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: narrow ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        if (showLabel) ...[FieldLabel(label), const SizedBox(height: Space.x2s)],
        track,
      ],
    );
  }
}

/// `.chip` and `.choice__b`: a selectable pill.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.minHeight,
    this.small = false,
    this.mono = false,
  });

  final String label;
  final bool selected, small, mono;
  final VoidCallback onPressed;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final height = minHeight ?? (isCoarsePointer ? (small ? 44.0 : 48.0) : (small ? 32.0 : 36.0));
    final size = small ? FontSizes.sm : FontSizes.md;
    final fg = selected ? c.boardType : (small ? c.muted : c.ink);
    return Pressable(
      onPressed: onPressed,
      selected: selected,
      radius: Radii.pill,
      builder: (context, hovered, pressed) => Container(
        constraints: BoxConstraints(minHeight: height),
        padding: EdgeInsets.symmetric(horizontal: small ? Space.sm : Space.md),
        decoration: BoxDecoration(
          color: selected ? c.board : (pressed ? c.paper2 : (hovered ? c.paper3 : Colors.transparent)),
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: selected ? c.board : c.rule2),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: mono
                ? AppText.mono(fg, size: size, height: 1.3).copyWith(fontWeight: FontWeight.w500)
                : AppText.body(fg, size: size, weight: FontWeight.w500, height: 1.3),
          ),
        ),
      ),
    );
  }
}

/// Tap-to-pick pills that wrap onto new lines.
class Choice<T> extends StatelessWidget {
  const Choice({super.key, required this.label, required this.value, required this.options, required this.onChanged});

  final String label;
  final T value;
  final List<Option<T>> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label),
        const SizedBox(height: Space.x2s),
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (_, e) => _arrowSelect(e, options, value, onChanged),
          child: Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              for (final o in options)
                AppChip(
                  label: o.label,
                  selected: o.value == value,
                  onPressed: () => onChanged(o.value),
                  minHeight: isCoarsePointer ? 44 : 40,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

enum TagTone { neutral, ok, paid, pending, partial, gst }

class AppTag extends StatelessWidget {
  const AppTag(this.label, {super.key, this.tone = TagTone.neutral});
  final String label;
  final TagTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = switch (tone) {
      TagTone.neutral => c.ink,
      TagTone.ok || TagTone.paid => c.gain,
      TagTone.pending => c.loss,
      TagTone.partial => c.wait,
      TagTone.gst => c.info,
    };
    final alpha = tone == TagTone.neutral ? 0.0 : (tone == TagTone.partial ? 0.14 : 0.12);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.x3s),
      decoration: BoxDecoration(
        color: color.withValues(alpha: alpha),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Text(
        label,
        style: AppText.body(color, size: FontSizes.xs, weight: FontWeight.w500, height: 1.4),
      ),
    );
  }
}

class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.rows = 4});
  final int rows;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final Animation<double> _fade = Tween<double>(begin: 0.45, end: 1).animate(CurvedAnimation(parent: _c, curve: Motion.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.md),
        child: FadeTransition(
          opacity: _fade,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.md,
            children: [
              for (var i = 0; i < widget.rows; i++)
                FractionallySizedBox(
                  widthFactor: ((92 - i * 11) / 100).clamp(0.1, 1.0),
                  child: Container(
                    height: Space.lg,
                    decoration: BoxDecoration(color: context.colors.paper3, borderRadius: BorderRadius.circular(Radii.input)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, this.message, this.actions = const []});
  final String title;
  final String? message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: Space.xl, horizontal: Space.md),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.rule)),
      ),
      child: Column(
        spacing: Space.sm,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.h3(c.ink, size: FontSizes.lg),
          ),
          if (message != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Text(message!, textAlign: TextAlign.center, style: AppText.body(c.muted)),
            ),
          if (actions.isNotEmpty) Wrap(spacing: Space.sm, runSpacing: Space.sm, alignment: WrapAlignment.center, children: actions),
        ],
      ),
    );
  }
}

class ErrorBox extends StatelessWidget {
  const ErrorBox({super.key, this.title = 'Something broke', required this.message, this.action});
  final String title, message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(Space.md),
        decoration: BoxDecoration(
          border: Border.all(color: c.error),
          borderRadius: BorderRadius.circular(Radii.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.sm,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: Space.x3s),
              child: AppIcon(AppIcons.alert, color: c.error),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Space.xs,
                children: [
                  Text(title, style: AppText.h3(c.ink)),
                  Text(message, style: AppText.body(c.ink)),
                  ?action,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.banner`: an icon with a short warning.
class AppBanner extends StatelessWidget {
  const AppBanner({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm),
        decoration: BoxDecoration(
          color: c.paper2,
          border: Border.all(color: c.ink),
          borderRadius: BorderRadius.circular(Radii.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.sm,
          children: [
            AppIcon(AppIcons.alert, size: 18, color: c.ink),
            Expanded(
              child: DefaultTextStyle(
                style: AppText.body(c.ink, size: FontSizes.sm),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PageHead extends StatelessWidget {
  const PageHead({super.key, required this.title, this.onBack, this.action});
  final String title;
  final VoidCallback? onBack;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.md,
          runSpacing: Space.md,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: Space.xs,
              children: [
                if (onBack != null) AppButton(variant: ButtonVariant.bare, icon: AppIcons.back, semanticLabel: 'Back', onPressed: onBack),
                Flexible(
                  child: Semantics(header: true, child: Text(title, style: AppText.h1(context.colors.ink))),
                ),
              ],
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// `.toolbar`: search on the left, filters beside it from 768 up.
class AppToolbar extends StatelessWidget {
  const AppToolbar({super.key, required this.search, this.trailing});
  final Widget search;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < Breakpoints.md) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.sm,
              children: [search, ?trailing],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: Space.sm,
            children: [
              SizedBox(width: 384, child: search),
              Expanded(child: trailing ?? const SizedBox.shrink()),
            ],
          );
        },
      ),
    );
  }
}

/// `.pform__sec`: a numbered section inside a dialog form.
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.number, required this.title, required this.children, this.last = false});
  final int number;
  final String title;
  final List<Widget> children;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.only(bottom: last ? 0 : Space.lg),
      decoration: last
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: c.rule)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Row(
            spacing: Space.xs,
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.board, shape: BoxShape.circle),
                child: Text(
                  '$number',
                  style: AppText.body(c.boardType, size: FontSizes.xs, weight: FontWeight.w600, height: 1),
                ),
              ),
              Expanded(child: Text(title, style: AppText.h3(c.ink))),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}
