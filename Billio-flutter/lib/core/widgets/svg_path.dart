// Minimal parser for the SVG path commands used by the icon set. Pure Dart.

/// One absolute drawing command: 'M', 'L', 'C', 'A' or 'Z'.
class PathOp {
  const PathOp(this.cmd, [this.args = const []]);
  final String cmd;
  final List<double> args;
}

List<PathOp> parseSvgPath(String d) {
  var i = 0;
  void skip() {
    while (i < d.length && (d[i] == ' ' || d[i] == ',')) {
      i++;
    }
  }

  bool isLetter(String c) => RegExp('[a-zA-Z]').hasMatch(c);
  final number = RegExp(r'[-+]?(\d+\.?\d*|\.\d+)');
  double next() {
    skip();
    final m = number.matchAsPrefix(d, i)!;
    i = m.end;
    return double.parse(m.group(0)!);
  }

  // Arc flags are single digits and may be written with no separator.
  double flag() {
    skip();
    return d[i++] == '1' ? 1 : 0;
  }

  final ops = <PathOp>[];
  var cmd = '';
  var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0;
  double? cx, cy; // last cubic control point, for S
  while (true) {
    skip();
    if (i >= d.length) break;
    if (isLetter(d[i])) cmd = d[i++];
    final rel = cmd == cmd.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    double? ncx, ncy;
    switch (cmd.toUpperCase()) {
      case 'M':
        x = next() + ox;
        y = next() + oy;
        sx = x;
        sy = y;
        ops.add(PathOp('M', [x, y]));
        cmd = rel ? 'l' : 'L';
      case 'L':
        x = next() + ox;
        y = next() + oy;
        ops.add(PathOp('L', [x, y]));
      case 'H':
        x = next() + ox;
        ops.add(PathOp('L', [x, y]));
      case 'V':
        y = next() + oy;
        ops.add(PathOp('L', [x, y]));
      case 'C':
      case 'S':
        final smooth = cmd.toUpperCase() == 'S';
        final x1 = smooth ? 2 * x - (cx ?? x) : next() + ox;
        final y1 = smooth ? 2 * y - (cy ?? y) : next() + oy;
        ncx = next() + ox;
        ncy = next() + oy;
        x = next() + ox;
        y = next() + oy;
        ops.add(PathOp('C', [x1, y1, ncx, ncy, x, y]));
      case 'A':
        final rx = next(), ry = next(), rotation = next(), large = flag(), sweep = flag();
        x = next() + ox;
        y = next() + oy;
        ops.add(PathOp('A', [rx, ry, rotation, large, sweep, x, y]));
      case 'Z':
        x = sx;
        y = sy;
        ops.add(const PathOp('Z'));
        cmd = '';
      default:
        throw FormatException('Unsupported path command "$cmd"', d, i);
    }
    cx = ncx;
    cy = ncy;
  }
  return ops;
}
