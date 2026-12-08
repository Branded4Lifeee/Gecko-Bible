/// Books drawn in code and set in perspective: a spine, a cover and the edges
/// of the pages, lit from above and to the left. Ported from the mockup in
/// notes/mockups/immersive_library.dart.txt.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/bible_repository.dart';

const gold = Color(0xffe2b65c);
const ivory = Color(0xfff4f0e4);
const mist = Color(0xffb3bcd9);
const deep = Color(0xff070c20);

// ---------- projection ----------

class P3 {
  const P3(this.x, this.y, this.z);
  final double x, y, z;
}

/// A flat scene of [size] units, seen in perspective from in front of its
/// middle. Things nearer the viewer have a larger z.
class Stage {
  const Stage(this.size, {this.camera = 1900, this.eye});

  final Size size;
  final double camera;

  /// Where the lines of depth meet; the middle of the scene unless given.
  final Offset? eye;

  Offset get vanishing => eye ?? Offset(size.width / 2, size.height / 2);

  Offset project(P3 p) {
    final s = camera / (camera - p.z);
    final vp = vanishing;
    return vp + Offset(p.x - vp.dx, p.y - vp.dy) * s;
  }
}

/// Maps a [w] by [h] rectangle onto four points on the screen.
Float64List onto(double w, double h, List<Offset> q) {
  final dx1 = q[1].dx - q[2].dx,
      dx2 = q[3].dx - q[2].dx,
      dx3 = q[0].dx - q[1].dx + q[2].dx - q[3].dx;
  final dy1 = q[1].dy - q[2].dy,
      dy2 = q[3].dy - q[2].dy,
      dy3 = q[0].dy - q[1].dy + q[2].dy - q[3].dy;
  var g = 0.0, k = 0.0;
  if (dx3.abs() > 1e-9 || dy3.abs() > 1e-9) {
    final det = dx1 * dy2 - dx2 * dy1;
    g = (dx3 * dy2 - dx2 * dy3) / det;
    k = (dx1 * dy3 - dx3 * dy1) / det;
  }
  final a = q[1].dx - q[0].dx + g * q[1].dx,
      b = q[3].dx - q[0].dx + k * q[3].dx;
  final d = q[1].dy - q[0].dy + g * q[1].dy,
      e = q[3].dy - q[0].dy + k * q[3].dy;
  return Float64List.fromList([
    a / w, d / w, 0, g / w, //
    b / h, e / h, 0, k / h,
    0, 0, 1, 0,
    q[0].dx, q[0].dy, 0, 1,
  ]);
}

void face(
  Canvas c,
  Stage stage,
  List<P3> corners,
  Size size,
  void Function(Canvas, Size) paint, {
  double shading = 1,
}) {
  final q = [for (final p in corners) stage.project(p)];
  var area = 0.0;
  for (var i = 0; i < 4; i++) {
    final a = q[i], b = q[(i + 1) % 4];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  if (area <= 1) return;
  final u = P3(
    corners[1].x - corners[0].x,
    corners[1].y - corners[0].y,
    corners[1].z - corners[0].z,
  );
  final v = P3(
    corners[3].x - corners[0].x,
    corners[3].y - corners[0].y,
    corners[3].z - corners[0].z,
  );
  var nx = u.y * v.z - u.z * v.y,
      ny = u.z * v.x - u.x * v.z,
      nz = u.x * v.y - u.y * v.x;
  final len = math.sqrt(nx * nx + ny * ny + nz * nz);
  nx /= len;
  ny /= len;
  nz /= len;
  const lx = -.28, ly = -.55, lz = .79;
  final lambert = math.max(0.0, nx * lx + ny * ly + nz * lz);
  final dark = ((1 - (.42 + .75 * lambert)).clamp(0.0, .62)) * shading;
  c.save();
  c.transform(onto(size.width, size.height, q));
  paint(c, size);
  c.drawRect(
    Offset.zero & size,
    Paint()..color = Colors.black.withValues(alpha: dark),
  );
  c.restore();
}

// ---------- books ----------

class Spec {
  Spec(this.book, this.color, this.w, this.h, this.t);
  final Book book;
  final Color color;
  final double w, h, t;
}

class Pose {
  const Pose(
    this.x,
    this.y,
    this.z, {
    this.yaw = 0,
    this.pitch = 0,
    this.scale = 1,
  });
  final double x, y, z, yaw, pitch, scale;

  P3 at(double mx, double my, double mz) {
    final cy = math.cos(yaw), sy = math.sin(yaw);
    final rx = mx * cy + mz * sy, rz = -mx * sy + mz * cy;
    final cp = math.cos(pitch), sp = math.sin(pitch);
    final ry = my * cp - rz * sp, rz2 = my * sp + rz * cp;
    return P3(x + rx * scale, y + ry * scale, z + rz2 * scale);
  }
}

Color shade(Color c, double by) =>
    Color.lerp(c, by > 0 ? Colors.white : Colors.black, by.abs())!;

/// The leather of each shelf, in three shades so that neighbours differ.
const _leathers = {
  'Old Testament': [Color(0xff5c1f26), Color(0xff4d1b2c), Color(0xff642a1d)],
  'Apocrypha': [Color(0xff164536), Color(0xff1b3d44), Color(0xff2b4523)],
  'New Testament': [Color(0xff1c2f6e), Color(0xff232a61), Color(0xff16406a)],
  'Other writings': [Color(0xff4a2a5e), Color(0xff3c2a63), Color(0xff552a52)],
  'Apostolic Fathers': [
    Color(0xff1e4a4d),
    Color(0xff22454f),
    Color(0xff1d4d42),
  ],
  'Sayings & Gnostic': [
    Color(0xff5c4420),
    Color(0xff4f3a22),
    Color(0xff58471f),
  ],
  'Infancy & Mary': [Color(0xff5c3345), Color(0xff4f3050), Color(0xff573a3a)],
  'Passion & Pilate': [Color(0xff3a3f4f), Color(0xff2f3a4c), Color(0xff40404a)],
  'Acts': [Color(0xff5c3a1d), Color(0xff4f321f), Color(0xff58401f)],
  'Letters': [Color(0xff3f4a22), Color(0xff374a2c), Color(0xff44491f)],
  'Apocalypses': [Color(0xff241c4f), Color(0xff2b1d4d), Color(0xff1f2350)],
  'Fragment Gospels': [Color(0xff34343a), Color(0xff2d3037), Color(0xff383438)],
  'Psalms & Odes': [Color(0xff561f3a), Color(0xff4a1f45), Color(0xff5c2330)],
  'Sibylline Oracles': [
    Color(0xff3a1f5c),
    Color(0xff301f55),
    Color(0xff4a1f5a),
  ],
  'Twelve Patriarchs': [
    Color(0xff1f4a5c),
    Color(0xff1b4455),
    Color(0xff24505a),
  ],
  'Josephus': [Color(0xff5a3b22), Color(0xff4d3320), Color(0xff61401f)],
};

Color leather(Book b) {
  final shades = _leathers[b.section] ?? _leathers['New Testament']!;
  return shades[b.id % 3];
}

Paint gilt(Rect r) => Paint()
  ..shader = ui.Gradient.linear(
    r.topLeft,
    r.bottomRight,
    const [
      Color(0xffa67c2c),
      Color(0xfff8dc92),
      Color(0xffc99a41),
      Color(0xffffe9ad),
      Color(0xff9a7127),
    ],
    const [0, .3, .5, .72, 1],
  )
  ..isAntiAlias = true;

void grain(Canvas c, Size s, int seed, [double density = .09]) {
  final r = math.Random(seed * 977);
  final n = (s.width * s.height * density).round().clamp(60, 2600);
  for (final (color, count) in [
    (const Color(0x24ffffff), n ~/ 2),
    (const Color(0x45000000), n ~/ 2),
  ]) {
    final points = Float32List(count * 2);
    for (var i = 0; i < count; i++) {
      points[i * 2] = r.nextDouble() * s.width;
      points[i * 2 + 1] = r.nextDouble() * s.height;
    }
    c.drawRawPoints(
      ui.PointMode.points,
      points,
      Paint()
        ..color = color
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round,
    );
  }
}

TextPainter words(
  String text, {
  required double size,
  Color color = ivory,
  Paint? paint,
  String family = 'Spectral',
  FontWeight weight = FontWeight.w400,
  double spacing = 0,
  double maxWidth = 1000,
  TextAlign align = TextAlign.center,
  TextDirection direction = TextDirection.ltr,
  double height = 1.25,
  List<Shadow>? shadows,
}) => TextPainter(
  text: TextSpan(
    text: text,
    style: TextStyle(
      fontFamily: family,
      fontSize: size,
      color: paint == null ? color : null,
      foreground: paint,
      fontWeight: weight,
      letterSpacing: spacing,
      height: height,
      shadows: shadows,
    ),
  ),
  textAlign: align,
  textDirection: direction,
)..layout(minWidth: maxWidth < 1000 ? maxWidth : 0, maxWidth: maxWidth);

void centred(Canvas c, TextPainter t, Offset at) =>
    t.paint(c, at - Offset(t.width / 2, t.height / 2));

/// The picture a book wears on its cover and spine, by its place in the shelves.
int emblemOf(Book b) {
  const own = {1, 2, 3, 4, 5, 19, 40, 41, 43, 44, 47, 48};
  if (own.contains(b.id)) return b.id;
  final id = b.id;
  if (id <= 54) {
    if (id == 6 || id == 7) return 41; // a sword
    if (id >= 9 && id <= 14 || id == 17 || id == 27 || id == 42 || id == 46) {
      return 48; // a crown
    }
    if (id == 20 || id == 25) return 43; // a lamp
    if (id == 32) return 40; // a fish
    if (id >= 23 && id <= 39 || id == 45) return 44; // a scroll
    if (id == 52) return 19; // Psalm 151
    return 0;
  }
  if (id <= 58) return 101;
  if (id == 59) return 3;
  if (id <= 80) return 100;
  if (id == 81) return 47;
  return switch (b.section) {
    'Apostolic Fathers' || 'Letters' => 100,
    'Sayings & Gnostic' || 'Fragment Gospels' => 44,
    'Passion & Pilate' => 101,
    'Acts' => 3,
    'Apocalypses' => 47,
    'Psalms & Odes' => 19,
    'Twelve Patriarchs' => 4, // tents, for the twelve tribes
    'Josephus' => 44, // a scroll
    _ => 0,
  };
}

void emblem(Canvas c, Offset o, double r, int id) {
  final box = Rect.fromCircle(center: o, radius: r);
  final line = gilt(box)
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(.8, r * .075)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final fill = gilt(box);
  Offset p(double x, double y) => o + Offset(x * r, y * r);
  Path path(List<double> pts) {
    final path = Path()..moveTo(p(pts[0], pts[1]).dx, p(pts[0], pts[1]).dy);
    for (var i = 2; i < pts.length; i += 2) {
      final q = p(pts[i], pts[i + 1]);
      path.lineTo(q.dx, q.dy);
    }
    return path;
  }

  void curve(double x0, double y0, double cx, double cy, double x1, double y1) {
    c.drawPath(
      Path()
        ..moveTo(p(x0, y0).dx, p(x0, y0).dy)
        ..quadraticBezierTo(
          p(cx, cy).dx,
          p(cx, cy).dy,
          p(x1, y1).dx,
          p(x1, y1).dy,
        ),
      line,
    );
  }

  switch (id) {
    case 1: // a tree
      c.drawPath(path([0, .9, 0, -.1]), line);
      curve(0, .35, -.35, .1, -.55, -.2);
      curve(0, .15, .35, -.05, .55, -.35);
      curve(0, .9, -.2, .95, -.45, 1);
      curve(0, .9, .2, .95, .45, 1);
      for (final (x, y) in [
        (-.55, -.3),
        (-.28, -.58),
        (.08, -.72),
        (.42, -.62),
        (.62, -.38),
        (-.02, -.34),
        (.28, -.28),
        (-.34, -.16),
      ]) {
        c.drawCircle(p(x, y), r * .13, fill);
      }
    case 2: // the sea parted
      for (final y in [-.45, -.05, .35, .75]) {
        curve(-.95, y, -.7, y - .28, -.45, y);
        curve(-.45, y, -.3, y + .18, -.18, y - .12);
        curve(.95, y, .7, y - .28, .45, y);
        curve(.45, y, .3, y + .18, .18, y - .12);
      }
      c.drawPath(path([0, .9, 0, -.8]), line);
      c.drawCircle(p(0, -.8), r * .1, fill);
    case 3: // flame on an altar
      c.drawPath(path([-.7, .85, .7, .85, .5, .35, -.5, .35, -.7, .85]), line);
      curve(0, .3, -.7, -.1, 0, -.9);
      curve(0, -.9, .1, -.4, .38, -.3);
      curve(.38, -.3, .55, .05, 0, .3);
    case 4: // tents
      for (final (x, s) in [(-.5, .5), (.5, .5), (0.0, .75)]) {
        c.drawPath(
          path([
            x - s * .8,
            .7,
            x,
            .7 - s * 1.5,
            x + s * .8,
            .7,
            x - s * .8,
            .7,
          ]),
          line,
        );
      }
      c.drawCircle(p(0, -.8), r * .09, fill);
    case 5 || 19 when id == 5: // two tablets
      for (final x in [-.38, .38]) {
        c.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromPoints(p(x - .3, -.75), p(x + .3, .75)),
            topLeft: Radius.circular(r * .3),
            topRight: Radius.circular(r * .3),
          ),
          line,
        );
        for (var y = -.3; y < .55; y += .24) {
          c.drawPath(path([x - .16, y, x + .16, y]), line);
        }
      }
    case 19: // a lyre
      curve(-.55, -.8, -.95, .6, 0, .75);
      curve(.55, -.8, .95, .6, 0, .75);
      c.drawPath(path([-.6, -.55, .6, -.55]), line);
      for (var x = -.28; x <= .29; x += .14) {
        c.drawPath(path([x, -.55, x * .6, .7]), line);
      }
      c.drawPath(path([-.35, .92, .35, .92]), line);
    case 40: // a fish
      curve(-.8, 0, -.1, -.75, .55, 0);
      curve(-.8, 0, -.1, .75, .55, 0);
      c.drawPath(path([.55, 0, .95, -.4, .85, 0, .95, .4, .55, 0]), line);
      c.drawCircle(p(-.42, -.08), r * .07, fill);
    case 41: // a sword
      c.drawPath(
        path([0, -.95, .13, -.7, .13, .35, -.13, .35, -.13, -.7, 0, -.95]),
        line,
      );
      c.drawPath(path([-.45, .4, .45, .4]), line);
      c.drawPath(path([0, .4, 0, .78]), line);
      c.drawCircle(p(0, .86), r * .09, fill);
    case 43: // a lamp
      curve(-.7, .25, -.2, .8, .4, .25);
      curve(.4, .25, .75, .05, .85, .2);
      c.drawPath(path([-.7, .25, .4, .25]), line);
      curve(.83, .08, .6, -.35, .83, -.65);
      curve(.83, -.65, 1.02, -.3, .83, .08);
      c.drawPath(path([-.15, .5, -.15, .8, -.45, .8, .15, .8]), line);
    case 44: // a scroll
      c.drawRect(Rect.fromPoints(p(-.55, -.6), p(.55, .6)), line);
      for (final x in [-.68, .68]) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromPoints(p(x - .13, -.8), p(x + .13, .8)),
            Radius.circular(r * .13),
          ),
          line,
        );
      }
      for (var y = -.3; y < .4; y += .3) {
        c.drawPath(path([-.35, y, .35, y]), line);
      }
    case 47: // seven branched lamp
      for (final s in [.25, .5, .75]) {
        c.drawArc(
          Rect.fromCircle(center: p(0, -.4), radius: r * s),
          0,
          math.pi,
          false,
          line,
        );
      }
      c.drawPath(path([0, -.4, 0, .75]), line);
      c.drawPath(path([-.4, .85, .4, .85]), line);
      for (final x in [-.75, -.5, -.25, 0.0, .25, .5, .75]) {
        c.drawCircle(p(x, -.58), r * .07, fill);
      }
    case 48: // a crown
      c.drawPath(
        path([
          -.75,
          .45,
          -.85,
          -.45,
          -.4,
          -.05,
          0,
          -.7,
          .4,
          -.05,
          .85,
          -.45,
          .75,
          .45,
          -.75,
          .45,
        ]),
        line,
      );
      c.drawPath(path([-.75, .7, .75, .7]), line);
      for (final (x, y) in [(-.85, -.58), (0.0, -.84), (.85, -.58)]) {
        c.drawCircle(p(x, y), r * .09, fill);
      }
    case 100: // a quill
      c.drawPath(path([-.65, .92, .7, -.82]), line);
      curve(.7, -.82, .98, .02, -.02, .42);
      curve(.7, -.82, .12, -.6, -.3, .06);
      for (final (x, y) in [(.52, -.38), (.3, -.12), (.08, .14)]) {
        c.drawPath(path([x, y, x - .3, y + .06]), line);
      }
    case 101: // a cross
      c.drawPath(path([0, -.9, 0, .9]), line);
      c.drawPath(path([-.55, -.35, .55, -.35]), line);
      for (final (x, y) in [(0.0, -.9), (0.0, .9), (-.55, -.35), (.55, -.35)]) {
        c.drawCircle(p(x, y), r * .09, fill);
      }
      c.drawCircle(p(0, -.35), r * .2, line);
    default: // an eight pointed star
      final star = Path();
      for (var i = 0; i < 16; i++) {
        final a = i * math.pi / 8 - math.pi / 2;
        final d = i.isEven ? .85 : .38;
        final q = p(math.cos(a) * d, math.sin(a) * d);
        i == 0 ? star.moveTo(q.dx, q.dy) : star.lineTo(q.dx, q.dy);
      }
      c.drawPath(star..close(), line);
      c.drawCircle(o, r * .12, fill);
  }
}

void paintCover(Canvas c, Size s, Spec b) {
  final r = Offset.zero & s;
  c.drawRect(
    r,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(s.width * .35, s.height * .25),
        s.height * .95,
        [shade(b.color, .16), b.color, shade(b.color, -.5)],
        const [0, .45, 1],
      ),
  );
  grain(c, s, b.book.id);
  c.drawRect(
    Rect.fromLTWH(s.width * .065, 0, 2, s.height),
    Paint()..color = const Color(0x88000000),
  );
  c.drawRect(
    Rect.fromLTWH(s.width * .065 + 2, 0, 1, s.height),
    Paint()..color = const Color(0x30ffffff),
  );
  final outer = Rect.fromLTRB(
    s.width * .12,
    s.width * .07,
    s.width * .93,
    s.height - s.width * .07,
  );
  final inner = outer.deflate(s.width * .035);
  final line = gilt(r)..style = PaintingStyle.stroke;
  c.drawRect(outer, line..strokeWidth = s.width * .014);
  c.drawRect(inner, line..strokeWidth = s.width * .005);
  final k = s.width * .09;
  for (final (corner, dx, dy) in [
    (inner.topLeft, 1.0, 1.0),
    (inner.topRight, -1.0, 1.0),
    (inner.bottomLeft, 1.0, -1.0),
    (inner.bottomRight, -1.0, -1.0),
  ]) {
    c.drawPath(
      Path()
        ..moveTo(corner.dx + dx * k, corner.dy)
        ..quadraticBezierTo(
          corner.dx + dx * k * .25,
          corner.dy + dy * k * .25,
          corner.dx,
          corner.dy + dy * k,
        ),
      line..strokeWidth = s.width * .009,
    );
    c.drawCircle(
      corner + Offset(dx * k * .34, dy * k * .34),
      s.width * .012,
      gilt(r),
    );
  }
  final mid = Offset(s.width * .525, s.height * .545);
  final radius = s.width * .25;
  c.drawCircle(mid, radius, line..strokeWidth = s.width * .011);
  c.drawCircle(mid, radius * .86, line..strokeWidth = s.width * .004);
  for (var i = 0; i < 32; i++) {
    final a = i * math.pi / 16;
    c.drawCircle(
      mid + Offset(math.cos(a), math.sin(a)) * radius * 1.12,
      s.width * .006,
      gilt(r),
    );
  }
  emblem(c, mid, radius * .66, emblemOf(b.book));
  final title = words(
    b.book.name.toUpperCase(),
    size: s.width * (b.book.name.length > 12 ? .092 : .115),
    paint: gilt(r),
    weight: FontWeight.w600,
    spacing: s.width * .008,
    maxWidth: s.width * .72,
    height: 1.15,
  );
  centred(c, title, Offset(s.width * .525, s.height * .19));
  centred(
    c,
    words(
      b.book.section,
      size: s.width * .062,
      paint: gilt(r),
      maxWidth: s.width * .72,
    ),
    Offset(s.width * .525, s.height * .875),
  );
}

void paintSpine(Canvas c, Size s, Spec b) {
  final r = Offset.zero & s;
  c.drawRect(
    r,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(s.width, 0),
        [
          shade(b.color, -.55),
          shade(b.color, .17),
          b.color,
          shade(b.color, -.6),
        ],
        const [0, .34, .66, 1],
      ),
  );
  grain(c, s, b.book.id + 400);
  for (final y in [.07, .125, .815, .87]) {
    c.drawRect(
      Rect.fromLTWH(0, s.height * y + 2, s.width, 2.4),
      Paint()..color = const Color(0x90000000),
    );
    c.drawRect(Rect.fromLTWH(0, s.height * y, s.width, 2), gilt(r));
  }
  final name = words(
    b.book.name,
    size: (s.width * .44).clamp(9.5, 13.5),
    paint: gilt(r),
    weight: FontWeight.w600,
    maxWidth: 1000,
  );
  final room = s.height * .64;
  c.save();
  c.translate(s.width / 2, s.height * .47);
  c.rotate(math.pi / 2);
  if (name.width > room) c.scale(room / name.width);
  centred(c, name, Offset.zero);
  c.restore();
  emblem(
    c,
    Offset(s.width / 2, s.height * .94),
    math.min(s.width * .3, 9),
    emblemOf(b.book),
  );
}

void paintPages(Canvas c, Size s, bool across) {
  c.drawRect(Offset.zero & s, Paint()..color = const Color(0xffd8caa4));
  final line = Paint()
    ..color = const Color(0x55705a2c)
    ..strokeWidth = .6;
  if (across) {
    for (var x = 1.0; x < s.width; x += 2.2) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), line);
    }
  } else {
    for (var y = 1.0; y < s.height; y += 2.2) {
      c.drawLine(Offset(0, y), Offset(s.width, y), line);
    }
  }
}

/// The page the book opens to, before it fills the screen.
void paintTitlePage(Canvas c, Size s, Spec b) {
  paintVellum(c, Offset.zero & s);
  centred(
    c,
    words(
      b.book.name,
      size: s.width * .14,
      color: gold,
      weight: FontWeight.w600,
    ),
    Offset(s.width / 2, s.height * .4),
  );
  emblem(
    c,
    Offset(s.width / 2, s.height * .58),
    s.width * .12,
    emblemOf(b.book),
  );
}

void paintVellum(Canvas c, Rect r) {
  c.drawRect(
    r,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(r.center.dx, r.top + r.height * .32),
        r.height * .8,
        const [Color(0xff141c3d), Color(0xff0a1027), Color(0xff050815)],
        const [0, .6, 1],
      ),
  );
  c.drawRect(
    r.deflate(r.width * .035),
    gilt(r)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r.width * .005,
  );
  c.drawRect(
    r.deflate(r.width * .05),
    gilt(r)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r.width * .0018,
  );
}

void drawBook(Canvas c, Stage stage, Spec b, Pose p, {double open = 0}) {
  final w = b.w / 2, h = b.h / 2, t = b.t / 2;
  List<P3> quad(List<(double, double, double)> m) => [
    for (final (x, y, z) in m) p.at(x, y, z),
  ];
  face(
    c,
    stage,
    quad([(w, -h, -t), (-w, -h, -t), (-w, h, -t), (w, h, -t)]),
    Size(b.w, b.h),
    (c, s) => c.drawRect(Offset.zero & s, Paint()..color = shade(b.color, -.3)),
  );
  face(
    c,
    stage,
    quad([(-w, -h, -t), (-w, -h, t), (-w, h, t), (-w, h, -t)]),
    Size(b.t, b.h),
    (c, s) => paintSpine(c, s, b),
  );
  // The page block, with the boards of the cover showing round it.
  face(
    c,
    stage,
    quad([(w, -h, t), (w, -h, -t), (w, h, -t), (w, h, t)]),
    Size(b.t, b.h),
    (c, s) {
      c.drawRect(Offset.zero & s, Paint()..color = shade(b.color, -.35));
      c.save();
      c.translate(3, 4);
      paintPages(c, Size(s.width - 6, s.height - 8), true);
      c.restore();
    },
  );
  face(
    c,
    stage,
    quad([(-w, -h, -t), (w, -h, -t), (w, -h, t), (-w, -h, t)]),
    Size(b.w, b.t),
    (c, s) {
      c.drawRect(Offset.zero & s, Paint()..color = shade(b.color, -.3));
      c.save();
      c.translate(2, 3);
      paintPages(c, Size(s.width - 6, s.height - 6), false);
      c.restore();
    },
    shading: 1.3,
  );
  if (open <= 0) {
    face(
      c,
      stage,
      quad([(-w, -h, t), (w, -h, t), (w, h, t), (-w, h, t)]),
      Size(b.w, b.h),
      (c, s) => paintCover(c, s, b),
    );
    return;
  }
  face(
    c,
    stage,
    quad([
      (-w, -h + 4, t - 2),
      (w - 4, -h + 4, t - 2),
      (w - 4, h - 4, t - 2),
      (-w, h - 4, t - 2),
    ]),
    Size(b.w - 4, b.h - 8),
    (c, s) => paintTitlePage(c, s, b),
    shading: 0,
  );
  final angle = open * math.pi * .93;
  final ex = -w + b.w * math.cos(angle), ez = t + b.w * math.sin(angle);
  face(
    c,
    stage,
    quad([(-w, -h, t), (ex, -h, ez), (ex, h, ez), (-w, h, t)]),
    Size(b.w, b.h),
    (c, s) => paintCover(c, s, b),
  );
  face(
    c,
    stage,
    quad([(ex, -h, ez), (-w, -h, t), (-w, h, t), (ex, h, ez)]),
    Size(b.w, b.h),
    (c, s) {
      c.drawRect(Offset.zero & s, Paint()..color = shade(b.color, -.25));
      c.drawRect(
        (Offset.zero & s).deflate(7),
        Paint()..color = const Color(0xff2a3566),
      );
      grain(c, s, 9);
    },
  );
}
