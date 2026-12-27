import 'dart:math' as math;
import 'dart:typed_data';

/// Work on photographed pages: find the paper, straighten it, clean it, and
/// cut out what the text model has to see. Plain Dart on raw pixels, so it
/// behaves the same everywhere and can run in a background isolate.

/// An RGBA picture.
class Pixels {
  Pixels(this.width, this.height, this.rgba) : assert(rgba.length == width * height * 4);
  Pixels.blank(this.width, this.height) : rgba = Uint8List(width * height * 4)..fillRange(0, width * height * 4, 255);
  final int width, height;
  final Uint8List rgba;
}

typedef Corner = ({double x, double y});

/// The four corners of a page, as fractions of the picture's width and
/// height, clockwise from the top left.
class Quad {
  const Quad(this.corners);
  final List<Corner> corners;

  static const whole = Quad([(x: 0, y: 0), (x: 1, y: 0), (x: 1, y: 1), (x: 0, y: 1)]);

  Quad move(int i, double x, double y) =>
      Quad([for (var k = 0; k < 4; k++) k == i ? (x: x.clamp(0.0, 1.0), y: y.clamp(0.0, 1.0)) : corners[k]]);

  /// Corners in order around a shape that never crosses itself.
  bool get isConvex {
    var sign = 0;
    for (var i = 0; i < 4; i++) {
      final a = corners[i], b = corners[(i + 1) % 4], c = corners[(i + 2) % 4];
      final cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      if (cross.abs() < 1e-5) return false;
      if (sign == 0) sign = cross.sign.toInt();
      if (cross.sign.toInt() != sign) return false;
    }
    return true;
  }
}

enum PageLook {
  /// As photographed, only straightened.
  photo,

  /// Even light on white paper, colours kept.
  clean,

  /// Black on white.
  ink,
}

// ------------------------------------------------------------ find the page

/// The sheet of paper in [src] (a small copy is enough), or null when no
/// clear outline stands out.
Quad? findPage(Pixels src) {
  final p = src.width > 360 || src.height > 360 ? _shrink(src, 320) : src;
  final w = p.width, h = p.height;
  // Paper is bright and has little colour.
  var paper = Float32List(w * h), light = Float32List(w * h);
  for (var i = 0, o = 0; i < w * h; i++, o += 4) {
    final r = p.rgba[o], g = p.rgba[o + 1], b = p.rgba[o + 2];
    light[i] = 0.3 * r + 0.59 * g + 0.11 * b;
    paper[i] = light[i] - 0.6 * (math.max(r, math.max(g, b)) - math.min(r, math.min(g, b)));
  }
  paper = _blur(_blur(paper, w, h), w, h);
  light = _blur(light, w, h);
  final edge = Float32List(w * h);
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      final gx =
          (light[i + 1] - light[i - 1]) * 2 + light[i + 1 - w] - light[i - 1 - w] + light[i + 1 + w] - light[i - 1 + w];
      final gy =
          (light[i + w] - light[i - w]) * 2 + light[i + w - 1] - light[i - w - 1] + light[i + w + 1] - light[i - w + 1];
      edge[i] = math.sqrt(gx * gx + gy * gy);
    }
  }
  final middle = _otsu(paper);
  Quad? best;
  var bestScore = 0.0;
  for (final shift in const [-30, -18, -8, 0, 8, 18, 30]) {
    final hull = _largestShape(paper, w, h, middle + shift);
    if (hull == null || hull.length < 4) continue;
    final q = _fourCorners(hull);
    final area = _area(q).abs() / (w * h);
    if (area < 0.12 || area > 0.985) continue;
    // A real page fills its outline; a lamp's glow or an L of paper doesn't.
    if (_area(hull).abs() / _area(q).abs() < 0.86) continue;
    final quad = Quad([for (final c in _clockwise(q)) (x: c.$1 / (w - 1), y: c.$2 / (h - 1))]);
    if (!quad.isConvex || !_plausible(quad, w, h)) continue;
    final score = _support(quad, edge, w, h) * math.sqrt(area);
    if (score > bestScore) {
      bestScore = score;
      best = quad;
    }
  }
  if (best == null || bestScore < 0.18) return null;
  // A hair inside the edge, so none of the table shows.
  final cx = best.corners.fold(0.0, (a, c) => a + c.x) / 4, cy = best.corners.fold(0.0, (a, c) => a + c.y) / 4;
  return Quad([
    for (final c in best.corners)
      (x: (c.x + (cx - c.x) * 0.014).clamp(0.0, 1.0), y: (c.y + (cy - c.y) * 0.014).clamp(0.0, 1.0)),
  ]);
}

Pixels _shrink(Pixels p, int side) {
  final k = side / math.max(p.width, p.height);
  return resize(p, math.max(1, (p.width * k).round()), math.max(1, (p.height * k).round()));
}

/// Averages what each new pixel covers, so thin strokes don't vanish.
Pixels resize(Pixels p, int w, int h) {
  if (w == p.width && h == p.height) return p;
  final out = Pixels.blank(w, h);
  final sx = p.width / w, sy = p.height / h;
  if (sx < 1 && sy < 1) {
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        _sample(p, (x + 0.5) * sx - 0.5, (y + 0.5) * sy - 0.5, out.rgba, (y * w + x) * 4);
      }
    }
    return out;
  }
  for (var y = 0; y < h; y++) {
    final y0 = (y * sy).floor(), y1 = math.max(y0 + 1, math.min(p.height, ((y + 1) * sy).ceil()));
    for (var x = 0; x < w; x++) {
      final x0 = (x * sx).floor(), x1 = math.max(x0 + 1, math.min(p.width, ((x + 1) * sx).ceil()));
      var r = 0, g = 0, b = 0;
      for (var v = y0; v < y1; v++) {
        var o = (v * p.width + x0) * 4;
        for (var u = x0; u < x1; u++, o += 4) {
          r += p.rgba[o];
          g += p.rgba[o + 1];
          b += p.rgba[o + 2];
        }
      }
      final n = (y1 - y0) * (x1 - x0), o = (y * w + x) * 4;
      out.rgba[o] = r ~/ n;
      out.rgba[o + 1] = g ~/ n;
      out.rgba[o + 2] = b ~/ n;
    }
  }
  return out;
}

Float32List _blur(Float32List a, int w, int h) {
  final out = Float32List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var sum = 0.0, n = 0;
      for (var v = math.max(0, y - 1); v <= math.min(h - 1, y + 1); v++) {
        for (var u = math.max(0, x - 1); u <= math.min(w - 1, x + 1); u++) {
          sum += a[v * w + u];
          n++;
        }
      }
      out[y * w + x] = sum / n;
    }
  }
  return out;
}

/// The level that best splits bright from dark.
double _otsu(Float32List a) {
  final hist = List.filled(256, 0);
  for (final v in a) {
    hist[v.clamp(0, 255).toInt()]++;
  }
  var total = 0.0;
  for (var i = 0; i < 256; i++) {
    total += i * hist[i];
  }
  var below = 0, sum = 0.0, best = 0.0, at = 128.0;
  for (var i = 0; i < 256; i++) {
    below += hist[i];
    if (below == 0) continue;
    final above = a.length - below;
    if (above == 0) break;
    sum += i * hist[i];
    final d = sum / below - (total - sum) / above;
    final between = below * above * d * d;
    if (between > best) {
      best = between;
      at = i.toDouble();
    }
  }
  return at;
}

/// Outline (convex hull) of the largest connected area brighter than [level].
List<(double, double)>? _largestShape(Float32List a, int w, int h, double level) {
  final seen = Uint8List(w * h);
  final stack = <int>[];
  var best = 0;
  List<int>? left, right;
  for (var s = 0; s < w * h; s++) {
    if (seen[s] != 0 || a[s] <= level) continue;
    final lo = List.filled(h, w), hi = List.filled(h, -1);
    var n = 0;
    stack.add(s);
    seen[s] = 1;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      final x = i % w, y = i ~/ w;
      n++;
      if (x < lo[y]) lo[y] = x;
      if (x > hi[y]) hi[y] = x;
      void go(int j) {
        if (seen[j] == 0 && a[j] > level) {
          seen[j] = 1;
          stack.add(j);
        }
      }

      if (x > 0) go(i - 1);
      if (x < w - 1) go(i + 1);
      if (y > 0) go(i - w);
      if (y < h - 1) go(i + w);
    }
    if (n > best) {
      best = n;
      left = lo;
      right = hi;
    }
  }
  if (left == null || best < w * h * 0.08) return null;
  final points = <(double, double)>[
    for (var y = 0; y < h; y++)
      if (right![y] >= 0) ...[(left[y].toDouble(), y.toDouble()), (right[y].toDouble(), y.toDouble())],
  ];
  return _hull(points);
}

double _cross((double, double) o, (double, double) a, (double, double) b) =>
    (a.$1 - o.$1) * (b.$2 - o.$2) - (a.$2 - o.$2) * (b.$1 - o.$1);

List<(double, double)> _hull(List<(double, double)> points) {
  points.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  List<(double, double)> half(Iterable<(double, double)> all) {
    final out = <(double, double)>[];
    for (final p in all) {
      while (out.length >= 2 && _cross(out[out.length - 2], out.last, p) <= 0) {
        out.removeLast();
      }
      out.add(p);
    }
    return out..removeLast();
  }

  return [...half(points), ...half(points.reversed)];
}

double _area(List<(double, double)> p) {
  var a = 0.0;
  for (var i = 0; i < p.length; i++) {
    final q = p[(i + 1) % p.length];
    a += p[i].$1 * q.$2 - q.$1 * p[i].$2;
  }
  return a / 2;
}

/// Reduces an outline to four corners by taking away, again and again, the
/// side whose neighbours can be extended over it at the lowest cost. Unlike
/// dropping points, this restores corners that are round or folded.
List<(double, double)> _fourCorners(List<(double, double)> hull) {
  final p = [...hull];
  while (p.length > 4) {
    var cost = double.infinity, at = -1;
    (double, double)? join;
    for (var i = 0; i < p.length; i++) {
      final a = p[(i - 1 + p.length) % p.length], b = p[i], c = p[(i + 1) % p.length], d = p[(i + 2) % p.length];
      final x = _meet(a, b, d, c);
      if (x == null) continue;
      final added = (_cross(b, x, c)).abs() / 2;
      if (added < cost) {
        cost = added;
        at = i;
        join = x;
      }
    }
    if (join == null) break;
    p[at] = join;
    p.removeAt((at + 1) % p.length);
  }
  return p;
}

/// Where the line a→b, carried on past b, meets d→c carried on past c.
(double, double)? _meet((double, double) a, (double, double) b, (double, double) d, (double, double) c) {
  final rx = b.$1 - a.$1, ry = b.$2 - a.$2, sx = c.$1 - d.$1, sy = c.$2 - d.$2;
  final den = rx * sy - ry * sx;
  if (den.abs() < 1e-9) return null;
  final t = ((d.$1 - a.$1) * sy - (d.$2 - a.$2) * sx) / den;
  final u = ((d.$1 - a.$1) * ry - (d.$2 - a.$2) * rx) / den;
  return t < 1 || u < 1 ? null : (a.$1 + t * rx, a.$2 + t * ry);
}

/// Clockwise on the screen, starting nearest to the top left.
List<(double, double)> _clockwise(List<(double, double)> p) {
  final q = _area(p) < 0 ? p.reversed.toList() : p;
  var start = 0;
  for (var i = 1; i < 4; i++) {
    if (q[i].$1 + q[i].$2 < q[start].$1 + q[start].$2) start = i;
  }
  return [for (var i = 0; i < 4; i++) q[(start + i) % 4]];
}

/// Corners between 50 and 130 degrees, at most a little outside the picture.
bool _plausible(Quad q, int w, int h) {
  for (var i = 0; i < 4; i++) {
    final a = q.corners[(i + 3) % 4], b = q.corners[i], c = q.corners[(i + 1) % 4];
    if (b.x < -0.06 || b.x > 1.06 || b.y < -0.06 || b.y > 1.06) return false;
    final ux = (a.x - b.x) * w, uy = (a.y - b.y) * h, vx = (c.x - b.x) * w, vy = (c.y - b.y) * h;
    final cos = (ux * vx + uy * vy) / (math.sqrt(ux * ux + uy * uy) * math.sqrt(vx * vx + vy * vy));
    if (cos.abs() > 0.643) return false;
  }
  return true;
}

/// How much of the outline lies on a visible edge, from 0 to 1. A side along
/// the picture's border counts a little: the page may be cut off there.
double _support(Quad q, Float32List edge, int w, int h) {
  var sum = 0.0;
  const n = 48;
  for (var s = 0; s < 4; s++) {
    final a = q.corners[s], b = q.corners[(s + 1) % 4];
    for (var k = 1; k < n; k++) {
      final x = (a.x + (b.x - a.x) * k / n) * (w - 1), y = (a.y + (b.y - a.y) * k / n) * (h - 1);
      if (x < 2 || y < 2 || x > w - 3 || y > h - 3) {
        sum += 0.35;
        continue;
      }
      var top = 0.0;
      for (var v = -2; v <= 2; v++) {
        for (var u = -2; u <= 2; u++) {
          final i = (y.round() + v).clamp(0, h - 1) * w + (x.round() + u).clamp(0, w - 1);
          if (edge[i] > top) top = edge[i];
        }
      }
      sum += math.min(1, top / 90);
    }
  }
  return sum / (4 * (n - 1));
}

// ------------------------------------------------------------- straighten it

void _sample(Pixels p, double x, double y, Uint8List out, int o) {
  final cx = x.clamp(0.0, p.width - 1.0), cy = y.clamp(0.0, p.height - 1.0);
  final x0 = cx.floor(), y0 = cy.floor();
  final x1 = math.min(x0 + 1, p.width - 1), y1 = math.min(y0 + 1, p.height - 1);
  final fx = cx - x0, fy = cy - y0;
  final a = (y0 * p.width + x0) * 4, b = (y0 * p.width + x1) * 4;
  final c = (y1 * p.width + x0) * 4, d = (y1 * p.width + x1) * 4;
  final s = p.rgba;
  for (var k = 0; k < 3; k++) {
    final top = s[a + k] + (s[b + k] - s[a + k]) * fx, bottom = s[c + k] + (s[d + k] - s[c + k]) * fx;
    out[o + k] = (top + (bottom - top) * fy).round();
  }
}

/// Coefficients that take a point of the unit square to its place in [q].
List<double> _projection(List<(double, double)> q) {
  final (x0, y0) = q[0];
  final (x1, y1) = q[1];
  final (x2, y2) = q[2];
  final (x3, y3) = q[3];
  final dx1 = x1 - x2, dx2 = x3 - x2, sx = x0 - x1 + x2 - x3;
  final dy1 = y1 - y2, dy2 = y3 - y2, sy = y0 - y1 + y2 - y3;
  final den = dx1 * dy2 - dx2 * dy1;
  final g = den == 0 ? 0.0 : (sx * dy2 - dx2 * sy) / den, h = den == 0 ? 0.0 : (dx1 * sy - sx * dy1) / den;
  return [x1 - x0 + g * x1, x3 - x0 + h * x3, x0, y1 - y0 + g * y1, y3 - y0 + h * y3, y0, g, h];
}

/// The page inside [quad], seen straight from above and turned by [turns]
/// quarter turns clockwise.
Pixels straighten(Pixels src, Quad quad, {int turns = 0, int maxSide = 2200}) {
  final c = [for (final p in quad.corners) (p.x * (src.width - 1), p.y * (src.height - 1))];
  double side(int a, int b) {
    final dx = c[a].$1 - c[b].$1, dy = c[a].$2 - c[b].$2;
    return math.sqrt(dx * dx + dy * dy);
  }

  var w = math.max(side(0, 1), side(3, 2)), h = math.max(side(0, 3), side(1, 2));
  final k = math.min(1.0, maxSide / math.max(w, h));
  w = math.max(8, w * k);
  h = math.max(8, h * k);
  // Turning the corners turns the page without a second pass.
  final t = turns % 4;
  final from = [for (var i = 0; i < 4; i++) c[(i - t + 4) % 4]];
  final width = (t.isEven ? w : h).round(), height = (t.isEven ? h : w).round();
  final m = _projection(from);
  final out = Pixels.blank(width, height);
  for (var y = 0; y < height; y++) {
    final v = (y + 0.5) / height;
    for (var x = 0; x < width; x++) {
      final u = (x + 0.5) / width;
      final d = m[6] * u + m[7] * v + 1;
      _sample(src, (m[0] * u + m[1] * v + m[2]) / d, (m[3] * u + m[4] * v + m[5]) / d, out.rgba, (y * width + x) * 4);
    }
  }
  return out;
}

// ----------------------------------------------------------------- clean it

/// Evens out the light and whitens the paper.
Pixels applyLook(Pixels p, PageLook look) {
  if (look == PageLook.photo) return p;
  final w = p.width, h = p.height;
  // The paper's brightness around each point: nearly the brightest value of
  // each tile, smoothed over its neighbours.
  final tile = math.max(12, math.max(w, h) ~/ 36);
  final cols = (w / tile).ceil(), rows = (h / tile).ceil();
  var paper = Float32List(cols * rows * 3);
  final hist = Int32List(256);
  for (var k = 0; k < 3; k++) {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        hist.fillRange(0, 256, 0);
        var n = 0;
        for (var y = r * tile; y < math.min(h, (r + 1) * tile); y += 2) {
          for (var x = c * tile; x < math.min(w, (c + 1) * tile); x += 2) {
            hist[p.rgba[(y * w + x) * 4 + k]]++;
            n++;
          }
        }
        var left = (n * 0.12).ceil(), v = 255;
        while (v > 0 && (left -= hist[v]) > 0) {
          v--;
        }
        paper[(r * cols + c) * 3 + k] = v.toDouble();
      }
    }
  }
  // Tiles full of ink or a picture take their light from around them.
  for (var pass = 0; pass < 2; pass++) {
    final next = Float32List(paper.length);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        for (var k = 0; k < 3; k++) {
          var top = 0.0, sum = 0.0, n = 0;
          for (var y = math.max(0, r - 1); y <= math.min(rows - 1, r + 1); y++) {
            for (var x = math.max(0, c - 1); x <= math.min(cols - 1, c + 1); x++) {
              final v = paper[(y * cols + x) * 3 + k];
              if (v > top) top = v;
              sum += v;
              n++;
            }
          }
          next[(r * cols + c) * 3 + k] = pass == 0 ? top : sum / n;
        }
      }
    }
    paper = next;
  }
  final out = Pixels.blank(w, h);
  for (var y = 0; y < h; y++) {
    final gy = ((y + 0.5) / tile - 0.5).clamp(0.0, rows - 1.0);
    final r0 = gy.floor(), r1 = math.min(r0 + 1, rows - 1), fy = gy - r0;
    for (var x = 0; x < w; x++) {
      final gx = ((x + 0.5) / tile - 0.5).clamp(0.0, cols - 1.0);
      final c0 = gx.floor(), c1 = math.min(c0 + 1, cols - 1), fx = gx - c0;
      final o = (y * w + x) * 4;
      var light = 0.0;
      for (var k = 0; k < 3; k++) {
        final a = paper[(r0 * cols + c0) * 3 + k], b = paper[(r0 * cols + c1) * 3 + k];
        final c = paper[(r1 * cols + c0) * 3 + k], d = paper[(r1 * cols + c1) * 3 + k];
        final top = a + (b - a) * fx, low = c + (d - c) * fx;
        final white = math.max(40.0, top + (low - top) * fy);
        // 0 is ink, 1 is paper.
        final v = p.rgba[o + k] / white;
        if (look == PageLook.clean) {
          out.rgba[o + k] = (((v - 0.18) / 0.72).clamp(0.0, 1.0) * 255).round();
        } else {
          light += v * const [0.3, 0.59, 0.11][k];
        }
      }
      if (look == PageLook.ink) {
        final v = (((light - 0.62) / 0.2).clamp(0.0, 1.0) * 255).round();
        out.rgba
          ..[o] = v
          ..[o + 1] = v
          ..[o + 2] = v;
      }
    }
  }
  return out;
}

/// Light writing on a dark ground (a blackboard, a dark screen) the other way
/// round. Pages that are light already come back as they are.
Pixels darkOnLight(Pixels p) {
  var dark = 0, n = 0;
  for (var i = 0; i < p.rgba.length; i += 4 * 7) {
    n++;
    if (p.rgba[i] * 3 + p.rgba[i + 1] * 6 + p.rgba[i + 2] < 1000) dark++;
  }
  if (dark < n * 0.7) return p;
  final out = Pixels.blank(p.width, p.height);
  for (var i = 0; i < p.rgba.length; i += 4) {
    for (var k = 0; k < 3; k++) {
      out.rgba[i + k] = 255 - p.rgba[i + k];
    }
  }
  return out;
}

// ------------------------------------------------- what the model has to see

/// Where the text is on a page and how tall its lines are, in pixels.
class TextArea {
  const TextArea(this.left, this.top, this.right, this.bottom, this.line, this.gaps);
  final int left, top, right, bottom;
  final double line;

  /// Middles of the blank rows between lines, with their heights.
  final List<(int y, int height)> gaps;
}

/// Finds the text on a cleaned page. Null when there is next to nothing on
/// it: a model asked to read an empty page makes something up.
TextArea? findText(Pixels p) {
  final w = p.width, h = p.height;
  // The very edge may still show the table under the page.
  final mx = (w * 0.012).ceil(), my = (h * 0.012).ceil();
  final ink = Uint8List(w * h);
  final cols = Int32List(w);
  var total = 0;
  for (var y = my; y < h - my; y++) {
    for (var x = mx; x < w - mx; x++) {
      final o = (y * w + x) * 4;
      if (p.rgba[o] * 3 + p.rgba[o + 1] * 6 + p.rgba[o + 2] >= 1500) continue;
      ink[y * w + x] = 1;
      cols[x]++;
      total++;
    }
  }
  // The lines of a table tie its rows together; text has no strokes as long.
  void dropRuns(int lines, int length, int Function(int line, int i) at, int longest) {
    for (var line = 0; line < lines; line++) {
      var run = 0;
      for (var i = 0; i <= length; i++) {
        if (i < length && ink[at(line, i)] == 1) {
          run++;
          continue;
        }
        if (run > longest) {
          for (var k = i - run; k < i; k++) {
            ink[at(line, k)] = 0;
          }
        }
        run = 0;
      }
    }
  }

  dropRuns(w, h, (x, y) => y * w + x, (h * 0.03).round());
  dropRuns(h, w, (y, x) => y * w + x, (w * 0.12).round());
  final rows = Int32List(h);
  for (var y = my; y < h - my; y++) {
    for (var x = mx; x < w - mx; x++) {
      rows[y] += ink[y * w + x];
    }
  }
  if (total < math.max(60, w * h * 0.00012)) return null;
  // A speck of dust is not text.
  final least = math.max(2, (w * 0.0025).round());
  final bands = <(int, int)>[];
  int? from;
  for (var y = my; y <= h - my; y++) {
    final on = y < h - my && rows[y] >= least;
    if (on) {
      from ??= y;
    } else if (from != null) {
      if (y - from >= 4) bands.add((from, y));
      from = null;
    }
  }
  if (bands.isEmpty) return null;
  final heights = [for (final (a, b) in bands) b - a]..sort();
  // Dots and vowel marks make bands of their own; lines are the upper ones.
  var line = heights[(heights.length * 0.6).floor()].toDouble();
  // Lines that run into each other (a slanted or crowded page) tell nothing.
  if (line > h * 0.09) line = h / 48;
  final gaps = <(int, int)>[
    for (var i = 1; i < bands.length; i++) ((bands[i - 1].$2 + bands[i].$1) ~/ 2, bands[i].$1 - bands[i - 1].$2),
  ];
  final leastCol = math.max(1, (h * 0.0012).round());
  var l = mx, r = w - mx - 1;
  while (l < r && cols[l] < leastCol) {
    l++;
  }
  while (r > l && cols[r] < leastCol) {
    r--;
  }
  final pad = (line * 0.9).round();
  return TextArea(
    math.max(0, l - pad),
    math.max(0, bands.first.$1 - pad),
    math.min(w, r + pad),
    math.min(h, bands.last.$2 + pad),
    line,
    gaps,
  );
}

Pixels cut(Pixels p, int left, int top, int right, int bottom) {
  final w = right - left, h = bottom - top;
  final out = Pixels.blank(w, h);
  for (var y = 0; y < h; y++) {
    final from = ((y + top) * p.width + left) * 4;
    out.rgba.setRange(y * w * 4, (y + 1) * w * 4, p.rgba, from);
  }
  return out;
}

/// Each token of the text model's eye covers this many pixels.
const pixelsPerToken = 32 * 32;

/// The page as the model gets it: only the text, at the size where letters
/// are just large enough, which is what decides how long reading takes. A
/// page that is still over [maxTokens] is divided between lines, at the
/// widest gaps, so that no line is cut.
List<Pixels> readingParts(Pixels page, {required int maxTokens, double lineHeight = 21}) {
  final area = findText(page);
  if (area == null) return const [];
  final width = area.right - area.left, height = area.bottom - area.top;
  // Enlarging doesn't add detail, except for very small print.
  final k = (lineHeight / area.line).clamp(0.2, 1.6);
  final tokens = width * height * k * k / pixelsPerToken;
  final cuts = <int>[area.top];
  var pieces = (tokens / maxTokens).ceil();
  if (pieces > 1) {
    for (var i = 1; i < pieces; i++) {
      final want = area.top + height * i ~/ pieces;
      // The widest gap near the even split; wide ones separate paragraphs.
      final near = area.gaps.where((g) => (g.$1 - want).abs() < height / pieces * 0.3 && g.$1 > cuts.last);
      if (near.isEmpty) continue;
      cuts.add(near.reduce((a, b) => b.$2 > a.$2 ? b : a).$1);
    }
  }
  cuts.add(area.bottom);
  return [
    for (var i = 0; i + 1 < cuts.length; i++)
      () {
        final part = cut(page, area.left, cuts[i], area.right, cuts[i + 1]);
        // Where no gap was found a part may be larger than allowed.
        final own = part.width * part.height * k * k / pixelsPerToken;
        final s = own > maxTokens ? k * math.sqrt(maxTokens / own) : k;
        return resize(part, math.max(32, (part.width * s).round()), math.max(32, (part.height * s).round()));
      }(),
  ];
}
