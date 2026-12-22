// The 24 stroke icons from components/ui.jsx (24x24, 1.7 stroke, round caps).
import 'package:material_ui/material_ui.dart';

import 'svg_path.dart';

enum AppIcons {
  home('M4 11l8-7 8 7M6 10v9h12v-9'),
  file('M7 3h7l4 4v14H7zM14 3v4h4M10 12h5M10 16h5'),
  users('M9 11a3 3 0 100-6 3 3 0 000 6zM3 20c0-3 3-5 6-5s6 2 6 5M16 5.5a3 3 0 010 5.5M18 15c2 .6 3 2.300 3 5'),
  box('M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8'),
  gear(
    'M12 15a3 3 0 100-6 3 3 0 000 6zM19 12l2-1-1-3-2 .5-1.500-1.500.5-2-3-1-1 2h-2l-1-2-3 1 .5 2L6 8.500 4 8l-1 3 2 1v2l-2 1 1 3 2-.5L7.500 19l-.5 2 3 1 1-2h2l1 2 3-1-.5-2 1.500-1.500 2 .5 1-3-2-1z',
  ),
  plus('M12 5v14M5 12h14'),
  search('M11 18a7 7 0 100-14 7 7 0 000 14zM20 20l-4-4'),
  chevron('M6 9l6 6 6-6'),
  check('M5 12.500l4.500 4.500L19 7'),
  cloud('M7 18a4 4 0 01-.5-7.900A6 6 0 0118 9.500 4 4 0 0117 18z'),
  cloudoff('M3 3l18 18M7 18a4 4 0 01-.5-7.900M9.500 5.500A6 6 0 0118 9.500a4 4 0 012 6.800M10 18h7'),
  share('M12 4v11M8 8l4-4 4 4M5 14v6h14v-6'),
  download('M12 4v11M8 11l4 4 4-4M5 20h14'),
  printer('M7 9V3h10v6M7 17H4v-7h16v7h-3M7 14h10v7H7z'),
  trash('M4 7h16M10 7V4h4v3M6 7l1 13h10l1-13M10 11v6M14 11v6'),
  copy('M9 9h11v11H9zM5 15V4h11'),
  edit('M4 20h4L19 9l-4-4L4 16zM13 7l4 4'),
  x('M6 6l12 12M18 6L6 18'),
  refresh('M20 12a8 8 0 11-2.500-5.800M20 4v5h-5'),
  alert('M12 4l9 16H3zM12 10v4M12 17v.5'),
  back('M15 5l-7 7 7 7'),
  more('M5 12h.01M12 12h.01M19 12h.01'),
  logout('M10 4H5v16h5M15 8l4 4-4 4M19 12H9'),
  upload('M12 16V5M8 9l4-4 4 4M5 20h14');

  const AppIcons(this.d);
  final String d;
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size = 20, this.color});

  final AppIcons icon;
  final double size;

  /// Defaults to the surrounding icon or text colour, like currentColor.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? DefaultTextStyle.of(context).style.color ?? Colors.black;
    return ExcludeSemantics(
      child: CustomPaint(size: Size.square(size), painter: _IconPainter(icon, c)),
    );
  }
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color);

  final AppIcons icon;
  final Color color;

  static final Map<AppIcons, Path> _cache = {};

  static Path _build(AppIcons icon) {
    final path = Path();
    for (final op in parseSvgPath(icon.d)) {
      final a = op.args;
      switch (op.cmd) {
        case 'M':
          path.moveTo(a[0], a[1]);
        case 'L':
          path.lineTo(a[0], a[1]);
        case 'C':
          path.cubicTo(a[0], a[1], a[2], a[3], a[4], a[5]);
        case 'A':
          path.arcToPoint(
            Offset(a[5], a[6]),
            radius: Radius.elliptical(a[0], a[1]),
            rotation: a[2],
            largeArc: a[3] == 1,
            clockwise: a[4] == 1,
          );
        case 'Z':
          path.close();
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(
      _cache.putIfAbsent(icon, () => _build(icon)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.icon != icon || old.color != color;
}
