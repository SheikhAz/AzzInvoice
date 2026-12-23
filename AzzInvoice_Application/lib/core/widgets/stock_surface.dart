// `.stock` cotton paper and the shadow recipes from tokens.css.
// Flutter's BoxShadow has no inset, so both directions are painted here.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

const AssetImage kCottonTexture = AssetImage('assets/textures/cotton.png');

/// The cotton tile as one repeating shader, shared by every surface. A textured
/// card is then a single rounded-rect draw, with no image tiling and no clip.
class _CottonShader extends ChangeNotifier {
  ui.ImageShader? shader;
  bool _requested = false;

  void load(BuildContext context) {
    if (_requested) return;
    _requested = true;
    final stream = kCottonTexture.resolve(createLocalImageConfiguration(context));
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        // The 2x and 3x files are drawn back down to 360 logical pixels.
        final m = Matrix4.diagonal3Values(1 / info.scale, 1 / info.scale, 1);
        shader = ui.ImageShader(info.image, TileMode.repeated, TileMode.repeated, m.storage, filterQuality: FilterQuality.low);
        info.dispose();
        stream.removeListener(listener);
        notifyListeners();
      },
      onError: (error, stack) {
        _requested = false;
        stream.removeListener(listener);
        FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack));
      },
    );
    stream.addListener(listener);
  }
}

final _cotton = _CottonShader();

/// One CSS box-shadow layer: `x y blur spread colour`.
@immutable
class CssShadow {
  const CssShadow(this.x, this.y, this.blur, this.spread, this.color);
  final double x, y, blur, spread;
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is CssShadow && other.x == x && other.y == y && other.blur == blur && other.spread == spread && other.color == color;

  @override
  int get hashCode => Object.hash(x, y, blur, spread, color);
}

/// Outer and inset layers, listed top-most first as in CSS.
@immutable
class ShadowRecipe {
  const ShadowRecipe({this.outer = const [], this.inset = const []});
  final List<CssShadow> outer, inset;

  ShadowRecipe operator +(ShadowRecipe o) => ShadowRecipe(outer: [...outer, ...o.outer], inset: [...inset, ...o.inset]);

  /// --edge-stock
  static ShadowRecipe edge(AppColors c) => ShadowRecipe(
    inset: [CssShadow(0, 1, 0, 0, c.lit.withValues(alpha: 0.9)), CssShadow(0, -1, 0, 0, c.shade.withValues(alpha: 0.07))],
    outer: [CssShadow(0, 0, 0, 0.5, c.shade.withValues(alpha: 0.22)), CssShadow(0, 1, 0, 0, c.shade.withValues(alpha: 0.12))],
  );

  /// --cast-stock
  static ShadowRecipe cast(AppColors c) => ShadowRecipe(outer: [CssShadow(6, 5, 10, -6, c.shade.withValues(alpha: 0.3))]);

  /// --cast-stock-lift
  static ShadowRecipe castLift(AppColors c) => ShadowRecipe(outer: [CssShadow(12, 10, 18, -8, c.shade.withValues(alpha: 0.3))]);

  /// --press-groove
  static ShadowRecipe pressGroove(AppColors c) => ShadowRecipe(
    inset: [CssShadow(1, 1.5, 2, 0, c.shade.withValues(alpha: 0.16)), CssShadow(-1, -1, 0, 0, c.lit.withValues(alpha: 0.9))],
    outer: [CssShadow(0, 0, 0, 0.5, c.shade.withValues(alpha: 0.2))],
  );

  @override
  bool operator ==(Object other) =>
      other is ShadowRecipe &&
      other.outer.length == outer.length &&
      other.inset.length == inset.length &&
      List.generate(outer.length, (i) => outer[i] == other.outer[i]).every((e) => e) &&
      List.generate(inset.length, (i) => inset[i] == other.inset[i]).every((e) => e);

  @override
  int get hashCode => Object.hash(Object.hashAll(outer), Object.hashAll(inset));
}

Paint _shadowPaint(CssShadow s) {
  final p = Paint()..color = s.color;
  if (s.blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, s.blur / 2);
  return p;
}

/// Outer shadows, fill, cotton, wash, inset shadows and border, in CSS order.
class _SurfacePainter extends CustomPainter {
  _SurfacePainter({required this.color, required this.radius, required this.recipe, required this.textured, required this.washed})
    : super(repaint: textured ? _cotton : null);

  final Color color;
  final double radius;
  final ShadowRecipe recipe;
  final bool textured, washed;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final box = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // The fill is opaque wherever there are outer shadows, so it simply covers
    // the part CSS would not paint. That avoids a path clip on every surface.
    if (kDiagShadows) {
      for (final s in recipe.outer.reversed) {
        canvas.drawRRect(box.shift(Offset(s.x, s.y)).inflate(s.spread), _shadowPaint(s));
      }
    }
    if (color.a > 0) canvas.drawRRect(box, Paint()..color = color);

    final cotton = textured && kDiagTexture ? _cotton.shader : null;
    if (cotton != null) canvas.drawRRect(box, Paint()..shader = cotton);

    if (washed) {
      // linear-gradient(100deg, colour, transparent 45%)
      const angle = 100 * math.pi / 180;
      final dir = Offset(math.sin(angle), -math.cos(angle));
      final half = dir * ((size.width * dir.dx.abs() + size.height * dir.dy.abs()) / 2);
      canvas.drawRRect(
        box,
        Paint()..shader = ui.Gradient.linear(rect.center - half, rect.center + half, [color, color.withValues(alpha: 0)], [0, 0.45]),
      );
    }

    if (kDiagShadows && recipe.inset.isNotEmpty) {
      canvas.save();
      canvas.clipRRect(box);
      final around = RRect.fromRectAndRadius(rect.inflate(24), Radius.zero);
      for (final s in recipe.inset.reversed) {
        final hole = box.shift(Offset(s.x, s.y)).deflate(s.spread);
        if (s.blur == 0) {
          canvas.drawDRRect(around, hole, Paint()..color = s.color);
        } else {
          // Two half-strength rings stand in for a small gaussian, which would
          // need its own offscreen blur pass on every frame.
          final soft = Paint()..color = s.color.withValues(alpha: s.color.a / 2);
          canvas.drawDRRect(around, hole, soft);
          canvas.drawDRRect(around, hole.deflate(s.blur / 2), soft);
        }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SurfacePainter old) =>
      old.color != color || old.radius != radius || old.recipe != recipe || old.textured != textured || old.washed != washed;
}

/// A rounded box with a colour, optional cotton texture, and CSS-style shadows.
class SurfaceBox extends StatelessWidget {
  const SurfaceBox({
    super.key,
    required this.color,
    required this.child,
    this.radius = Radii.stock,
    this.shadows = const ShadowRecipe(),
    this.textured = false,
    this.washed = false,
    this.padding,
  });

  final Color color;
  final Widget child;
  final double radius;
  final ShadowRecipe shadows;
  final bool textured, washed;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final cotton = textured && context.colors.textured;
    if (cotton) _cotton.load(context);
    final pad = padding;
    return CustomPaint(
      painter: _SurfacePainter(color: color, radius: radius, recipe: shadows, textured: cotton, washed: washed),
      child: pad == null ? child : Padding(padding: pad, child: child),
    );
  }
}

/// `.stock`: the cotton card used for forms, the ledger strip and filters.
class StockSurface extends StatelessWidget {
  const StockSurface({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SurfaceBox(
      color: c.cotton,
      textured: true,
      washed: true,
      shadows: ShadowRecipe.edge(c) + ShadowRecipe.cast(c),
      padding: padding,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: c.print),
        child: child,
      ),
    );
  }
}
