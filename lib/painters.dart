import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'game.dart';
import 'models.dart';
import 'sprites.dart';

Color shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0).toDouble()).toColor();
}

Color _l(Color a, Color b, double t) => Color.lerp(a, b, t) ?? a;

/// بيغمّق اللون بالليل
Color _dim(Color c, double night, [double k = 0.5]) => _l(c, const Color(0xFF0C0C18), night * k);

/// رسمة السواق (صدر + راس) - للصورة الصغيرة في القائمة
void drawDriverBust(Canvas c, Offset o, double r, Driver d) {
  final p = Paint();
  p.color = d.shirt;
  c.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(o.dx, o.dy + r * 1.9), width: r * 3.4, height: r * 2.2),
      Radius.circular(r * 0.8),
    ),
    p,
  );
  p.color = d.skin;
  c.drawCircle(o, r, p);
  c.drawCircle(Offset(o.dx - r, o.dy + r * 0.1), r * 0.2, p);
  c.drawCircle(Offset(o.dx + r, o.dy + r * 0.1), r * 0.2, p);
  p.color = d.hat;
  c.drawArc(Rect.fromCircle(center: o, radius: r * 1.08), math.pi * 0.95, math.pi * 1.1, true, p);
  p.color = const Color(0xFF3E2723);
  c.drawCircle(Offset(o.dx - r * 0.3, o.dy + r * 0.12), r * 0.09, p);
  c.drawCircle(Offset(o.dx + r * 0.3, o.dy + r * 0.12), r * 0.09, p);
  p
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.07;
  c.drawArc(
    Rect.fromCenter(center: Offset(o.dx, o.dy + r * 0.36), width: r * 0.6, height: r * 0.35),
    0,
    math.pi,
    false,
    p,
  );
}

class DriverAvatarPainter extends CustomPainter {
  final Driver driver;
  DriverAvatarPainter(this.driver);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, size.width / 2, Paint()..color = const Color(0x33FFFFFF));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: size.width / 2)));
    drawDriverBust(canvas, Offset(size.width / 2, size.height * 0.42), size.width * 0.19, driver);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DriverAvatarPainter old) => old.driver != driver;
}

/// معاينة التوكتوك 3D في القائمة (بتلف يمين وشمال)
class TukPreviewPainter extends CustomPainter {
  final Driver driver;
  final Color color;
  final String sprite;
  final double widthK;
  final ValueNotifier<double> yaw;
  final Set<String> acc;
  final int paxCount;
  TukPreviewPainter(this.driver, this.color, this.yaw, this.sprite, [this.widthK = 1.0, this.acc = const <String>{}, this.paxCount = 0])
      : super(repaint: yaw);

  @override
  void paint(Canvas canvas, Size size) {
    final by = size.height * 0.80;
    final spec = Sprites.get(sprite)?.spec;
    final aspect = spec == null ? 1.45 : spec.h / spec.vw;
    final tw = math.min(size.width * 0.40 * math.max(0.8, widthK), size.height * 0.80 / aspect);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width / 2, by + 4), width: tw * 2.1, height: tw * 0.42),
      Paint()..color = const Color(0x22FFFFFF),
    );
    final a = yaw.value.clamp(-27.0, 27.0).toDouble();
    final frame = (a / 9).round() + 3;
    final rem = a - (frame - 3) * 9.0;
    drawVehicle(canvas, sprite, frame, size.width / 2, by, tw, color,
        driver: driver,
        tilt: rem * math.pi / 180 * 0.35,
        acc: acc,
        pax: [for (int i = 0; i < paxCount; i++) _paxLook(i, const Color(0xFFE53935), false)],
        clock: DateTime.now().millisecondsSinceEpoch / 1000.0,
        night: 0.3);
  }

  @override
  bool shouldRepaint(covariant TukPreviewPainter old) =>
      old.driver != driver || old.color != color || old.sprite != sprite || old.widthK != widthK || old.acc != acc || old.paxCount != paxCount;
}

class _Seg {
  double x1 = 0, y1 = 0, w1 = 0, x2 = 0, y2 = 0, w2 = 0, sc1 = 0, sc2 = 0;
  bool ok = false;
  int idx = 0;
}

class _Glow {
  final double cx, by, tw;
  _Glow(this.cx, this.by, this.tw);
}

class _SkyB {
  final double x, bw, bh;
  final bool minaret;
  _SkyB(this.x, this.bw, this.bh, this.minaret);
}

Color _groundA(District d) {
  switch (d) {
    case District.downtown:
      return const Color(0xFF8F8B83);
    case District.market:
      return const Color(0xFFB58E5C);
    case District.old:
      return const Color(0xFFC9A26C);
    case District.corniche:
      return const Color(0xFF6FA24A);
    case District.suburb:
      return const Color(0xFFD8B26E);
    case District.farm:
      return const Color(0xFF7CB342);
  }
}

Color _groundB(District d) {
  switch (d) {
    case District.downtown:
      return const Color(0xFF86827A);
    case District.market:
      return const Color(0xFFAA8452);
    case District.old:
      return const Color(0xFFBE9660);
    case District.corniche:
      return const Color(0xFF659843);
    case District.suburb:
      return const Color(0xFFCDA663);
    case District.farm:
      return const Color(0xFF689F38);
  }
}

const List<Color> _paxShirtAlt = [Color(0xFF43A047), Color(0xFFFB8C00), Color(0xFF8E24AA), Color(0xFF00897B)];
const List<Color> _paxHair = [Color(0xFF2B1B12), Color(0xFF1C1C1C), Color(0xFF5D4037), Color(0xFF3A2A20)];

/// شكل الراكب رقم i (الأول بلون زبونه، والباقي ألوان مختلفة)
PaxLook _paxLook(int i, Color first, bool female) =>
    PaxLook(i == 0 ? first : _paxShirtAlt[i % _paxShirtAlt.length], _paxHair[i % _paxHair.length], i == 0 && female);

const List<Color> _awnings = [Color(0xFFC62828), Color(0xFF1565C0), Color(0xFF2E7D32), Color(0xFFEF6C00)];

class GamePainter extends CustomPainter {
  final Game g;
  GamePainter(this.g);

  static List<_SkyB>? _skyFar;
  static List<_SkyB>? _skyNear;
  static double _skyPeriod = 0;

  @override
  bool shouldRepaint(covariant GamePainter old) => true;

  double _zOf(Object o) {
    if (o is Prop) return o.z;
    if (o is Car) return o.z;
    if (o is Ped) return o.z;
    if (o is PaxFig) return o.z;
    if (o is Aircraft) return o.z;
    return (o as SpotView).z;
  }

  void _quad(Canvas c, Paint p, double x1, double y1, double w1, double x2, double y2, double w2) {
    final path = Path()
      ..moveTo(x1 - w1, y1)
      ..lineTo(x2 - w2, y2)
      ..lineTo(x2 + w2, y2)
      ..lineTo(x1 + w1, y1)
      ..close();
    c.drawPath(path, p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final horizon = h * 0.40;
    final night = g.night;
    canvas.save();
    if (g.shake > 0) {
      canvas.translate(math.sin(g.clock * 60) * g.shake * 12, math.cos(g.clock * 47) * g.shake * 9);
    }

    _sky(canvas, w, horizon, night);

    final base = (g.pos / segLen).floor();
    final basePercent = (g.pos % segLen) / segLen;
    canvas.drawRect(Rect.fromLTWH(-30, horizon, w + 60, h - horizon + 30),
        Paint()..color = _dim(_groundA(g.districtSeg(base + drawDist ~/ 2)), night));

    final roadA = _dim(const Color(0xFF4A4A4A), night, 0.6);
    final roadB = _dim(const Color(0xFF454545), night, 0.6);
    final curbA = _dim(const Color(0xFF222222), night, 0.5);
    final curbB = _dim(const Color(0xFFE8B923), night, 0.5);
    final laneC = _dim(const Color(0xCCFFFFFF), night, 0.5);
    final walkC = _dim(const Color(0xFFB9B4A8), night, 0.6);

    // حساب القطع
    final segs = <_Seg>[];
    double x = 0;
    double dx = -(g.curveSeg(base) + g.yawBend) * basePercent;
    for (int n = 0; n < drawDist; n++) {
      final idx = base + n;
      final s = _Seg()..idx = idx;
      final z1 = idx * segLen - g.pos;
      final z2 = z1 + segLen;
      if (z1 > camDepth) {
        final s1 = camDepth / z1;
        final s2 = camDepth / z2;
        s.sc1 = s1;
        s.sc2 = s2;
        s.x1 = w / 2 + s1 * (x - g.playerX * roadW) * w / 2;
        s.x2 = w / 2 + s2 * (x + dx - g.playerX * roadW) * w / 2;
        s.y1 = horizon + s1 * camH * h / 2;
        s.y2 = horizon + s2 * camH * h / 2;
        s.w1 = s1 * roadW * w / 2;
        s.w2 = s2 * roadW * w / 2;
        s.ok = true;
      }
      segs.add(s);
      x += dx;
      dx += g.curveSeg(idx) + g.yawBend;
    }

    // مناطق تقاطع الشوارع: الشارع الجانبي بيعدّي عرض الطريق + زيبرا وخط الوقوف
    final zoneK = <int, int>{};
    final zoneArms = <int, int>{};
    final crossN = <int>{};
    final stopN = <int>{};
    for (final j in g.junctions) {
      final J = (j.zJ / segLen).round();
      if (J - base < -60 || J - base > drawDist + 5) continue;
      int arms = 0;
      if (j.avail.contains(-1)) arms |= 1;
      if (j.avail.contains(1)) arms |= 2;
      if (arms != 0) {
        for (int k = -2; k <= 1; k++) {
          final n = J + k - base;
          if (n >= 1 && n < drawDist) {
            zoneK[n] = k;
            zoneArms[n] = arms;
          }
        }
      }
      final cn = J - 4 - base;
      if (cn >= 1 && cn < drawDist) crossN.add(cn);
      final sn = J - 5 - base;
      if (sn >= 1 && sn < drawDist) stopN.add(sn);
    }

    // توزيع العناصر على القطع
    final buckets = <int, List<Object>>{};
    void add(double z, Object o) {
      final n = (z / segLen).floor() - base;
      if (n >= 1 && n < drawDist) {
        (buckets[n] ??= <Object>[]).add(o);
      }
    }

    for (final pr in g.props) {
      add(pr.z, pr);
    }
    for (final c in g.cars) {
      add(c.z, c);
    }
    for (final pd in g.peds) {
      add(pd.z, pd);
    }
    final tv = g.targetView;
    if (tv != null) add(tv.z, tv);
    final pf = g.paxFig;
    if (pf != null) add(pf.z, pf);
    for (final ac in g.aircraft) {
      add(ac.z, ac);
    }

    final glows = <_Glow>[];
    final lamps = <Offset>[];
    final p = Paint()..isAntiAlias = false;
    for (int n = drawDist - 1; n >= 1; n--) {
      final s = segs[n];
      if (!s.ok) continue;
      final d = g.districtSeg(s.idx);

      // الأرض
      p.color = _dim((s.idx ~/ 4) % 2 == 0 ? _groundA(d) : _groundB(d), night);
      canvas.drawRect(Rect.fromLTRB(-30, s.y2, w + 30, s.y1 + 1), p);

      // النيل
      final ws = g.waterSideSeg(s.idx);
      if (ws != 0) {
        p.color = _dim((s.idx ~/ 3) % 2 == 0 ? const Color(0xFF2F8FC8) : const Color(0xFF3A9AD3), night, 0.75);
        final sgn = ws.toDouble();
        final path = Path()
          ..moveTo(s.x1 + sgn * s.w1 * 1.62, s.y1 + 1)
          ..lineTo(s.x2 + sgn * s.w2 * 1.62, s.y2)
          ..lineTo(sgn > 0 ? w + 40 : -40, s.y2)
          ..lineTo(sgn > 0 ? w + 40 : -40, s.y1 + 1)
          ..close();
        canvas.drawPath(path, p);
      }

      // الرصيف + البردورة (أسود وأصفر)
      if (d != District.suburb && d != District.farm) {
        p.color = walkC;
        final ww = ws != 0 ? 1.5 : 2.2;
        _quad(canvas, p, s.x1, s.y1, s.w1 * ww, s.x2, s.y2, s.w2 * ww);
      }
      final surf = g.surfaceSeg(s.idx);
      if (surf == Surface.dirt) {
        p.color = _dim(const Color(0xFF86694A), night, 0.5);
      } else if (surf == Surface.tile) {
        p.color = (s.idx ~/ 2) % 2 == 0 ? _dim(const Color(0xFF8A8178), night, 0.5) : _dim(const Color(0xFF9A9186), night, 0.5);
      } else {
        p.color = (s.idx ~/ 2) % 2 == 0 ? curbA : curbB;
      }
      _quad(canvas, p, s.x1, s.y1, s.w1 * 1.06, s.x2, s.y2, s.w2 * 1.06);

      // الشارع الجانبي (بيعدّي عرض الطريق لحد حرف الشاشة)
      final zk = zoneK[n];
      if (zk != null) {
        final arms = zoneArms[n] ?? 0;
        for (int side = -1; side <= 1; side += 2) {
          if ((side < 0 && (arms & 1) == 0) || (side > 0 && (arms & 2) == 0)) continue;
          final sg = side.toDouble();
          final e1 = s.x1 + sg * s.w1 * 0.8;
          final e2 = s.x2 + sg * s.w2 * 0.8;
          final far = side > 0 ? w + 40 : -40.0;
          p.color = (s.idx ~/ 4) % 2 == 0 ? roadA : roadB;
          final path = Path()
            ..moveTo(e1, s.y1 + 1)
            ..lineTo(far, s.y1 + 1)
            ..lineTo(far, s.y2)
            ..lineTo(e2, s.y2)
            ..close();
          canvas.drawPath(path, p);
          p.color = walkC;
          if (zk == -2) {
            canvas.drawRect(Rect.fromLTRB(math.min(e1, far), s.y1 - 1.5, math.max(e1, far), s.y1 + 1.5), p);
          }
          if (zk == 1) {
            canvas.drawRect(Rect.fromLTRB(math.min(e2, far), s.y2 - 1.5, math.max(e2, far), s.y2 + 1.5), p);
          }
          if (zk == -1) {
            p.color = laneC;
            final th = math.max(0.8, (s.y1 - s.y2) * 0.05);
            for (double u = 1.15; u < 7.0; u += 0.7) {
              final a1 = s.x2 + sg * u * s.w2;
              final a2 = s.x2 + sg * (u + 0.38) * s.w2;
              canvas.drawRect(Rect.fromLTRB(math.min(a1, a2), s.y2 - th / 2, math.max(a1, a2), s.y2 + th / 2), p);
            }
          }
        }
      }

      // الطريق الأساسي
      final alt = (s.idx ~/ 4) % 2 == 0;
      if (surf == Surface.dirt) {
        p.color = _dim(alt ? const Color(0xFF9B7B53) : const Color(0xFF93734C), night, 0.6);
      } else if (surf == Surface.tile) {
        p.color = _dim(alt ? const Color(0xFFA39A8E) : const Color(0xFF9C9387), night, 0.6);
      } else {
        p.color = alt ? roadA : roadB;
      }
      _quad(canvas, p, s.x1, s.y1, s.w1, s.x2, s.y2, s.w2);
      if (surf == Surface.asphalt) {
        p.color = const Color(0x14000000);
        for (final o in const [-0.52, 0.52]) {
          _quad(canvas, p, s.x1 + o * s.w1, s.y1, s.w1 * 0.10, s.x2 + o * s.w2, s.y2, s.w2 * 0.10);
        }
        p.color = laneC;
        if (zk == null) {
          for (final o in const [-0.93, 0.93]) {
            _quad(canvas, p, s.x1 + o * s.w1, s.y1, s.w1 * 0.018, s.x2 + o * s.w2, s.y2, s.w2 * 0.018);
          }
          // خط الفاصل في النص
          for (final o in const [-0.03, 0.03]) {
            _quad(canvas, p, s.x1 + o * s.w1, s.y1, s.w1 * 0.012, s.x2 + o * s.w2, s.y2, s.w2 * 0.012);
          }
        }
        if ((s.idx ~/ 3) % 2 == 0) {
          for (final o in const [-0.6667, -0.3333, 0.3333, 0.6667]) {
            _quad(canvas, p, s.x1 + o * s.w1, s.y1, s.w1 * 0.014, s.x2 + o * s.w2, s.y2, s.w2 * 0.014);
          }
        }
      } else if (surf == Surface.dirt) {
        // آثار العجل (ruts) وحفر خفيفة
        p.color = const Color(0x26000000);
        for (final o in const [-0.45, 0.45]) {
          _quad(canvas, p, s.x1 + o * s.w1, s.y1, s.w1 * 0.16, s.x2 + o * s.w2, s.y2, s.w2 * 0.16);
        }
        p.color = const Color(0x1AFFFFFF);
        _quad(canvas, p, s.x1, s.y1, s.w1 * 0.22, s.x2, s.y2, s.w2 * 0.22);
      } else {
        // بلاط: فواصل البلاط طولي وعرضي
        p.color = const Color(0x30000000);
        for (int k = -9; k <= 9; k += 2) {
          final o = k / 10.0;
          _quad(canvas, p, s.x1 + o * s.w1, s.y1, s.w1 * 0.006, s.x2 + o * s.w2, s.y2, s.w2 * 0.006);
        }
        final jh = math.max(0.8, (s.y1 - s.y2) * 0.10);
        canvas.drawRect(Rect.fromLTRB(s.x1 - s.w1, s.y1 - jh, s.x1 + s.w1, s.y1), p);
      }
      if (surf != Surface.dirt && crossN.contains(n)) {
        p.color = _dim(const Color(0xE6FFFFFF), night, 0.5);
        for (int i = 0; i < 24; i++) {
          final t = -0.92 + i * 0.08;
          _quad(canvas, p, s.x1 + t * s.w1, s.y1, s.w1 * 0.028, s.x2 + t * s.w2, s.y2, s.w2 * 0.028);
        }
      }
      if (stopN.contains(n)) {
        p.color = _dim(const Color(0xEBFFFFFF), night, 0.5);
        final xb = s.x1 + (s.x2 - s.x1) * 0.16;
        final yb = s.y1 + (s.y2 - s.y1) * 0.16;
        final wb = s.w1 + (s.w2 - s.w1) * 0.16;
        _quad(canvas, p, s.x1, s.y1, s.w1 * 0.96, xb, yb, wb * 0.96);
      }

      final items = buckets[n];
      if (items != null) {
        for (final o in items) {
          final pct = ((_zOf(o) - s.idx * segLen) / segLen).clamp(0.0, 1.0).toDouble();
          final cx = s.x1 + (s.x2 - s.x1) * pct;
          final cy = s.y1 + (s.y2 - s.y1) * pct;
          final cw = s.w1 + (s.w2 - s.w1) * pct;
          if (o is Prop) {
            _drawProp(canvas, o, cx, cy, cw, night, lamps, segs, n);
          } else if (o is Car) {
            final tw = o.width * cw;
            final sx = cx + o.x * cw;
            final rider = kindHasRider(o.kind);
            drawVehicle(canvas, kindSprite[o.kind], rider ? 3 : 0, sx, cy, tw, o.color,
                driver: rider ? drivers[o.driverIdx] : null);
            if (night > 0.12 && tw > 6) glows.add(_Glow(sx, cy, tw));
          } else if (o is Ped) {
            _drawPed(canvas, o, cx, cy, cw, night);
          } else if (o is PaxFig) {
            _drawPax(canvas, o, cx, cy, cw, night);
          } else if (o is SpotView) {
            _drawSpot(canvas, o, cx, cy, cw);
          } else if (o is Aircraft) {
            _drawAircraft(canvas, o, cx, cy, cw, night, g.clock);
          }
        }
      }
    }

    // الليل
    if (night > 0.01) {
      canvas.drawRect(
        Rect.fromLTWH(-30, -30, w + 60, h + 60),
        Paint()..color = const Color(0xFF070B24).withAlpha((night * 130).round()),
      );
      // نور أعمدة الإنارة
      for (final lp in lamps) {
        final r = 14.0;
        canvas.drawCircle(
          lp,
          r,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.radial(
              lp,
              r,
              [const Color(0xFFFFD27A).withAlpha((night * 200).round()), const Color(0x00FFD27A)],
            ),
        );
      }
    }

    // التوكتوك بتاعنا
    final sp = (g.speed / g.maxSpeed).clamp(0.0, 1.0).toDouble();
    final curve = g.curveSeg((g.playerZ / segLen).floor());
    double yaw = g.steer * 20 * (0.35 + 0.65 * sp) + curve * 3.0 * sp;
    yaw = yaw.clamp(-27.0, 27.0).toDouble();
    final frame = (yaw / 9).round() + 3;
    final rem = yaw - (frame - 3) * 9.0;
    final tw = w * 0.25 * g.widthK;
    final gy = h * 0.87;

    if (night > 0.12) {
      final a = (night * 0.85).clamp(0.0, 1.0).toDouble();
      final topY = horizon + (gy - horizon) * 0.35;
      final cone = Path()
        ..moveTo(w / 2 - tw * 0.3, gy - tw * 0.55)
        ..lineTo(w / 2 + tw * 0.3, gy - tw * 0.55)
        ..lineTo(w / 2 + tw * 1.5, topY)
        ..lineTo(w / 2 - tw * 1.5, topY)
        ..close();
      canvas.drawPath(
        cone,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(w / 2, gy - tw * 0.55),
            Offset(w / 2, topY),
            [const Color(0xFFFFF3C4).withAlpha((a * 215).round()), const Color(0x00FFF3C4)],
          ),
      );
    }

    final isAir = g.tukSprite == 'airliner' || g.tukSprite == 'heli';
    // عادم وتراب
    if (!isAir) _puffs(canvas, w / 2, gy, tw, sp);

    final blink = g.invuln > 0 && (g.clock * 14).floor() % 2 == 0;
    if (!blink && isAir) {
      _drawPlayerAircraft(canvas, g, w / 2, gy, tw, night);
    } else if (!blink) {
      final bounce = (math.sin(g.clock * 38) * 2.2 * sp).abs();
      canvas.save();
      canvas.translate(0, -bounce);
      drawVehicle(canvas, g.tukSprite, frame, w / 2, gy, tw, g.tukColor,
          acc: g.accessories,
          pax: g.hasPassenger ? [for (int i = 0; i < g.tripGroup; i++) _paxLook(i, g.paxShirt, g.paxFemale)] : const <PaxLook>[],
          clock: g.clock,
          night: night,
          driver: g.driver, tilt: rem * math.pi / 180 * 0.4);
      canvas.restore();
    }
    if (night > 0.12) glows.add(_Glow(w / 2, gy, tw));

    if (night > 0.12) {
      for (final gl in glows) {
        for (final sgn in const [-1.0, 1.0]) {
          final c = Offset(gl.cx + sgn * gl.tw * 0.30, gl.by - gl.tw * 0.45);
          final r = gl.tw * 0.22;
          canvas.drawCircle(
            c,
            r,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = ui.Gradient.radial(
                c,
                r,
                [const Color(0xFFFF3A2A).withAlpha((night * 230).round()), const Color(0x00FF3A2A)],
              ),
          );
        }
      }
    }

    // خطوط السرعة
    if (sp > 0.62) {
      final a = ((sp - 0.62) * 1.6).clamp(0.0, 0.5).toDouble();
      final lp = Paint()
        ..color = Colors.white.withAlpha((a * 255).round())
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 16; i++) {
        final t = ((g.clock * 2.4 + i * 0.137) % 1.0);
        final side = i.isEven ? -1.0 : 1.0;
        final bx = w / 2 + side * (w * 0.18 + (i % 5) * w * 0.06);
        final by = h * 0.50 + (i % 4) * h * 0.04;
        final dxn = side * (0.25 + t * 0.9) * w * 0.5;
        final dyn = (0.25 + t * 0.9) * h * 0.5;
        canvas.drawLine(Offset(bx + dxn * 0.55, by + dyn * 0.55), Offset(bx + dxn, by + dyn), lp);
      }
    }

    // فينييت خفيف
    canvas.drawRect(
      Rect.fromLTWH(-30, -30, w + 60, h + 60),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(w / 2, h * 0.55),
          h * 0.75,
          const [Color(0x00000000), Color(0x2A000000)],
          const [0.6, 1.0],
        ),
    );
    canvas.restore();
  }

  /// دخان العادم، وتراب لما تنزل من الطريق
  void _puffs(Canvas canvas, double cx, double gy, double tw, double sp) {
    final off = g.playerX.abs() > 1.05 || (g.surface == Surface.dirt && sp > 0.08);
    final amount = ((g.rpm - 0.12) * 0.55 + (off ? 0.35 * sp : 0.0)).clamp(0.0, 0.6).toDouble();
    if (amount < 0.03) return;
    final col = off ? const Color(0xFFC9A26C) : const Color(0xFFB0B0B0);
    final paint = Paint();
    for (int i = 0; i < 7; i++) {
      final t = (g.clock * 1.1 + i / 7.0) % 1.0;
      final ox = cx + tw * (off ? (i.isEven ? -0.34 : 0.34) : 0.26) + math.sin(i * 3.1 + g.clock * 2) * tw * 0.04;
      final oy = gy - tw * 0.10 - t * tw * 0.42;
      final r = tw * (0.025 + t * 0.07);
      paint.color = col.withAlpha(((1 - t) * amount * 255).round());
      canvas.drawCircle(Offset(ox + t * tw * 0.12, oy), r, paint);
    }
  }

  List<_SkyB> _skyline(double period, bool far) {
    final cached = far ? _skyFar : _skyNear;
    if (cached != null && _skyPeriod == period) return cached;
    final rnd = math.Random(far ? 5 : 9);
    final out = <_SkyB>[];
    double x = 0;
    while (x < period) {
      final bw = 16 + rnd.nextDouble() * 34;
      final bh = (far ? 22 : 10) + rnd.nextDouble() * (far ? 50 : 40);
      out.add(_SkyB(x, bw, bh, rnd.nextInt(8) == 0));
      x += bw + rnd.nextDouble() * 4;
    }
    if (far) {
      _skyFar = out;
    } else {
      _skyNear = out;
    }
    _skyPeriod = period;
    return out;
  }

  void _sky(Canvas canvas, double w, double horizon, double night) {
    final top = _l(const Color(0xFF2F8FE0), const Color(0xFF070B2A), night);
    final mid = _l(const Color(0xFF8EC9F5), const Color(0xFF2A2050), night);
    final bot = _l(const Color(0xFFFFE6C4), const Color(0xFF3A2A5A), night);
    canvas.drawRect(
      Rect.fromLTWH(-30, -30, w + 60, horizon + 30),
      Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, horizon), [top, mid, bot], [0.0, 0.7, 1.0]),
    );
    final period = w * 2.2;
    final off = ((g.skyShift % period) + period) % period;
    if (night > 0.2) {
      final rs = math.Random(11);
      final sp = Paint()..color = Colors.white.withAlpha((night * 255).round());
      for (int i = 0; i < 40; i++) {
        final sx = (rs.nextDouble() * period - off * 0.3 + period) % period;
        if (sx < w) {
          canvas.drawCircle(Offset(sx, rs.nextDouble() * horizon * 0.8), 0.7 + rs.nextDouble(), sp);
        } else {
          rs.nextDouble();
        }
      }
    }
    // الشمس بهالة
    final sunX = ((w * 0.72 - off * 0.3) % w + w) % w;
    final sunC = Offset(sunX, horizon * 0.55);
    final day = 1 - night;
    canvas.drawCircle(
      sunC,
      110,
      Paint()
        ..shader = ui.Gradient.radial(
          sunC,
          110,
          [
            const Color(0xFFFFF4C8).withAlpha((day * 240).round()),
            const Color(0xFFFFE296).withAlpha((day * 120).round()),
            const Color(0x00FFDC96),
          ],
          [0.0, 0.25, 1.0],
        ),
    );
    if (night > 0.2) {
      canvas.drawCircle(Offset(((w * 0.25 - off * 0.3) % w + w) % w, horizon * 0.35), 20,
          Paint()..color = const Color(0xFFF3F0DC).withAlpha((night * 255).round()));
    }
    // سحاب
    final cp = Paint()..color = Colors.white.withAlpha((190 * (1 - night * 0.8)).round());
    const clouds = [
      [60.0, 50.0, 46.0],
      [200.0, 80.0, 60.0],
      [330.0, 40.0, 40.0],
      [140.0, 120.0, 34.0],
      [380.0, 110.0, 50.0],
    ];
    final cloudPeriod = w + 200;
    for (final c in clouds) {
      final cx = (((c[0] * w / 412) - off * 0.12) % cloudPeriod + cloudPeriod) % cloudPeriod - 100;
      final cy = c[1] * horizon / 320;
      final sz = c[2] * w / 412;
      for (final b in const [
        [0.0, 0.0, 1.0],
        [0.6, 0.15, 0.75],
        [-0.6, 0.18, 0.7],
        [0.2, -0.3, 0.7],
      ]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx + b[0] * sz, cy + b[1] * sz * 0.5),
            width: sz * b[2] * 1.8,
            height: sz * b[2] * 0.9,
          ),
          cp,
        );
      }
    }
    // خط سما: طبقتين
    for (int layer = 0; layer < 2; layer++) {
      final sk = Paint()
        ..color = layer == 0
            ? _l(const Color(0xFFB9B1A8), const Color(0xFF241E3A), night)
            : _l(const Color(0xFFA58E70), const Color(0xFF191528), night);
      final list = _skyline(period, layer == 0);
      final sh = off * (layer == 0 ? 0.8 : 1.0);
      for (int m = 0; m < 2; m++) {
        for (final b in list) {
          final px = b.x - sh + m * period;
          if (px > w + 10 || px + b.bw < -10) continue;
          canvas.drawRect(Rect.fromLTWH(px, horizon - b.bh, b.bw, b.bh + 2), sk);
          if (b.minaret) {
            canvas.drawRect(Rect.fromLTWH(px + b.bw / 2 - 2, horizon - b.bh - 24, 4, 26), sk);
            canvas.drawCircle(Offset(px + b.bw / 2, horizon - b.bh - 26), 4, sk);
          }
        }
      }
    }
  }

  /// الطيارة / الهليكوبتر لما تكون هي المركبة اللي اخترتها: بتطير فوق الطريق وليها ضل على الأرض
  void _drawPlayerAircraft(Canvas canvas, Game g, double cx, double gy, double tw, double night) {
    final heli = g.tukSprite == 'heli';
    final hover = tw * (heli ? 0.30 : 0.22) + math.sin(g.clock * 2.4) * tw * 0.012;
    final sp = (g.speed / g.maxSpeed).clamp(0.0, 1.0).toDouble();
    final sx = cx + g.steer * tw * 0.04;
    // ضل على الطريق
    final shW = tw * (heli ? 0.9 : 1.05);
    canvas.drawOval(Rect.fromCenter(center: Offset(sx, gy + 2), width: shW, height: shW * 0.16), Paint()..color = const Color(0x66000000));
    final y = gy - hover;
    drawVehicle(canvas, g.tukSprite, 0, sx, y, tw, g.tukColor, shadow: 0, tilt: g.steer * 0.16 * (0.4 + 0.6 * sp), acc: g.accessories, clock: g.clock, night: night);
    final m1 = <double>[];
    final hub = spriteAnchorPoint(g.tukSprite, 0, 'roof', sx, y, tw, m1);
    if (hub == null || m1.isEmpty) return;
    final mpx = m1.first;
    final p = Paint()..isAntiAlias = true;
    if (heli) {
      final R = 4.6 * mpx;
      p
        ..style = PaintingStyle.fill
        ..color = const Color(0x2E28282C);
      canvas.drawOval(Rect.fromCenter(center: hub, width: R * 2, height: R * 0.36), p);
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, mpx * 0.10)
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x961E1E22);
      for (int b = 0; b < 2; b++) {
        final ang = g.clock * 38 + b * math.pi / 2;
        final e = Offset(math.cos(ang) * R, math.sin(ang) * R * 0.18);
        canvas.drawLine(hub - e, hub + e, p);
      }
    }
    // أنوار الملاحة
    p.style = PaintingStyle.fill;
    final lr = math.max(1.4, mpx * (heli ? 0.18 : 0.5));
    void lamp(Offset? at, Color c) {
      if (at == null) return;
      p
        ..blendMode = BlendMode.plus
        ..color = c.withAlpha(night > 0.1 ? 230 : 150);
      canvas.drawCircle(at, lr, p);
      p.blendMode = BlendMode.srcOver;
    }
    lamp(spriteAnchorPoint(g.tukSprite, 0, 'roofL', sx, y, tw, null), const Color(0xFFFF1744));
    lamp(spriteAnchorPoint(g.tukSprite, 0, 'roofR', sx, y, tw, null), const Color(0xFF00E676));
  }

  void _drawAircraft(Canvas canvas, Aircraft a, double cx, double cy, double cw, double night, double clock) {
    final ppu = cw / roadW; // px لكل وحدة عالم
    final sx = cx + a.x * cw;
    final isPlane = a.kind == 0;
    final tw = (isPlane ? 29.6 : 2.4) * 275 * ppu;
    if (tw < 1.5) return;
    final lift = a.alt * ppu;
    // ضل على الأرض
    final shW = (isPlane ? 24.0 : 7.0) * 275 * ppu * (1 + a.alt * 0.00003);
    final sa = (120 * (1 - (a.alt / 9000).clamp(0.0, 1.0))).round().clamp(0, 255).toInt();
    if (sa > 4) {
      canvas.drawOval(Rect.fromCenter(center: Offset(sx, cy), width: shW, height: shW * 0.16), Paint()..color = Color.fromARGB(sa, 0, 0, 0));
    }
    final sprite = isPlane ? 'airliner' : 'heli';
    drawVehicle(canvas, sprite, 0, sx, cy - lift, tw, const Color(0xFFFFFFFF), shadow: 0);
    final m1 = <double>[];
    final m2 = <double>[];
    final m3 = <double>[];
    final hub = spriteAnchorPoint(sprite, 0, 'roof', sx, cy - lift, tw, m1);
    final tipL = spriteAnchorPoint(sprite, 0, 'roofL', sx, cy - lift, tw, m2);
    final tipR = spriteAnchorPoint(sprite, 0, 'roofR', sx, cy - lift, tw, m3);
    if (hub == null || m1.isEmpty) return;
    final mpx = m1.first;
    final p = Paint()..isAntiAlias = true;
    if (!isPlane) {
      // ريشة الهليكوبتر (دورانها يهدى لما تقف)
      final R = 4.6 * mpx;
      final fast = a.rotorSpeed > 8;
      p
        ..style = PaintingStyle.fill
        ..color = Color.fromARGB(fast ? 46 : 20, 40, 40, 44);
      canvas.drawOval(Rect.fromCenter(center: hub, width: R * 2, height: R * 0.36), p);
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, mpx * 0.10)
        ..strokeCap = StrokeCap.round
        ..color = Color.fromARGB(fast ? 150 : 230, 30, 30, 34);
      for (int b = 0; b < 2; b++) {
        final ang = a.rotor + b * math.pi / 2;
        final e = Offset(math.cos(ang) * R, math.sin(ang) * R * 0.18);
        canvas.drawLine(hub - e, hub + e, p);
      }
      final tail = spriteAnchorPoint(sprite, 0, 'win', sx, cy - lift, tw, null);
      if (tail != null) {
        final tr = 0.55 * mpx;
        final ang = a.rotor * 1.8;
        p.strokeWidth = math.max(1.0, mpx * 0.06);
        canvas.drawLine(tail + Offset(math.cos(ang) * tr * 0.2, math.sin(ang) * tr), tail - Offset(math.cos(ang) * tr * 0.2, math.sin(ang) * tr), p);
      }
    }
    // أنوار الملاحة (أحمر يسار / أخضر يمين / وميض أبيض)
    p.style = PaintingStyle.fill;
    final lr = math.max(1.4, mpx * (isPlane ? 0.5 : 0.18));
    void lamp(Offset? at, Color c) {
      if (at == null) return;
      p
        ..blendMode = BlendMode.plus
        ..color = c.withAlpha(night > 0.1 ? 230 : 150);
      canvas.drawCircle(at, lr, p);
      if (night > 0.1) {
        p.color = c.withAlpha(60);
        canvas.drawCircle(at, lr * 3.2, p);
      }
      p.blendMode = BlendMode.srcOver;
    }
    lamp(tipL, const Color(0xFFFF1744));
    lamp(tipR, const Color(0xFF00E676));
    if ((clock * 1.3) % 1.0 < 0.16) lamp(spriteAnchorPoint(sprite, 0, 'back', sx, cy - lift, tw, null), const Color(0xFFFFFFFF));
  }

  void _drawProp(Canvas canvas, Prop p, double cx, double by, double cw, double night, List<Offset> lamps,
      List<_Seg> segs, int n) {
    final sx = cx + p.x * cw;
    final pw = p.w * cw;
    final ph = p.h * cw;
    if (pw < 1.2) return;
    final side = p.x > 0 ? 1.0 : -1.0;
    final paint = Paint();
    switch (p.kind) {
      case PropKind.building:
      case PropKind.house:
        final bc = _dim(p.color, night, 0.6);
        final isB = p.kind == PropKind.building;
        // الحيطة الجانبية اللي في وش الشارع (بتدّي عمق)
        final m = math.max(1, (p.bd / segLen).round());
        final fs = segs[math.min(n + m, drawDist - 1)];
        final rows = isB ? math.min(9, math.max(2, (p.h * 1.3).floor())) : 2;
        if (fs.ok && p.bd > 0) {
          final xin1 = sx - side * pw / 2;
          final xin2 = fs.x1 + (p.x - side * p.w / 2) * fs.w1;
          final by2 = fs.y1;
          final ph2 = p.h * fs.w1;
          paint
            ..style = PaintingStyle.fill
            ..color = shade(bc, -0.16);
          canvas.drawPath(
            Path()
              ..moveTo(xin1, by - ph)
              ..lineTo(xin1, by)
              ..lineTo(xin2, by2)
              ..lineTo(xin2, by2 - ph2)
              ..close(),
            paint,
          );
          for (int r = 0; r < rows; r++) {
            final t0 = 0.10 + r * (0.8 / rows);
            final t1 = t0 + 0.8 / rows * 0.55;
            final a0 = 1 - t0, a1 = 1 - t1;
            final lit = ((r * 7 + p.seed) % 100) < night * 80;
            paint.color = lit ? const Color(0xFFFFE27A) : _dim(const Color(0xFF47606B), night, 0.4);
            canvas.drawPath(
              Path()
                ..moveTo(xin1, by - ph * a0)
                ..lineTo(xin1, by - ph * a1)
                ..lineTo(xin2, by2 - ph2 * a1)
                ..lineTo(xin2, by2 - ph2 * a0)
                ..close(),
              paint,
            );
          }
        }
        // الواجهة
        paint.color = bc;
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph, pw, ph), paint);
        paint.color = shade(bc, -0.16);
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph, pw, ph * 0.05), paint);
        if (isB) {
          paint.color = shade(bc, 0.06);
          canvas.drawRect(Rect.fromLTWH(sx - pw / 2 - pw * 0.02, by - ph * 0.30, pw * 1.04, ph * 0.03), paint);
          if (pw > 10) {
            const cols = 3;
            final cellW = pw / cols;
            final cellH = (ph * 0.74) / rows;
            for (int r = 0; r < rows; r++) {
              for (int c = 0; c < cols; c++) {
                final lit = ((r * 7 + c * 13 + p.seed) % 100) < (12 + night * 75);
                final wx = sx - pw / 2 + c * cellW + cellW * 0.2;
                final wy = by - ph * 0.92 + r * cellH + cellH * 0.15;
                paint.color = shade(bc, -0.25);
                canvas.drawRect(Rect.fromLTWH(wx - 1, wy - 1, cellW * 0.6 + 2, cellH * 0.62 + 2), paint);
                paint.color = lit ? const Color(0xFFFFE27A) : const Color(0xFF41565F);
                canvas.drawRect(Rect.fromLTWH(wx, wy, cellW * 0.6, cellH * 0.62), paint);
                if ((r + c + p.seed) % 4 == 0) {
                  paint.color = shade(bc, -0.30);
                  canvas.drawRect(Rect.fromLTWH(wx - cellW * 0.08, wy + cellH * 0.64, cellW * 0.76, cellH * 0.1), paint);
                }
              }
            }
            // مظلة المحل وبابه
            final aw = _awnings[p.seed % 4];
            final ay = by - ph * 0.24;
            paint.color = _dim(aw, night, 0.5);
            canvas.drawRect(Rect.fromLTWH(sx - pw / 2, ay, pw, ph * 0.05), paint);
            for (int i = 0; i < 6; i++) {
              paint.color = i.isOdd ? _dim(Colors.white, night, 0.5) : _dim(aw, night, 0.5);
              canvas.drawRect(Rect.fromLTWH(sx - pw / 2 + i * pw / 6, ay + ph * 0.05, pw / 6, ph * 0.03), paint);
            }
            paint.color = const Color(0xFF3B2A22);
            canvas.drawRect(Rect.fromLTWH(sx - pw * 0.14, by - ph * 0.18, pw * 0.28, ph * 0.18), paint);
          }
        } else {
          paint.color = _dim(const Color(0xFF8D6E63), night, 0.6);
          canvas.drawRect(Rect.fromLTWH(sx - pw / 2 - pw * 0.04, by - ph - ph * 0.07, pw * 1.08, ph * 0.1), paint);
          paint.color = p.color2;
          canvas.drawRect(Rect.fromLTWH(sx - pw * 0.12, by - ph * 0.55, pw * 0.24, ph * 0.55), paint);
          paint.color = night > 0.3 ? const Color(0xFFFFE27A) : const Color(0xFF455A64);
          canvas.drawRect(Rect.fromLTWH(sx + pw * 0.2, by - ph * 0.75, pw * 0.2, ph * 0.25), paint);
          canvas.drawRect(Rect.fromLTWH(sx - pw * 0.4, by - ph * 0.75, pw * 0.2, ph * 0.25), paint);
        }
        break;
      case PropKind.minaret:
        paint.color = _dim(p.color, night, 0.6);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.35, by - ph * 0.75, pw * 0.7, ph * 0.75), paint);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.6, by - ph * 0.76, pw * 1.2, ph * 0.03), paint);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.25, by - ph * 0.95, pw * 0.5, ph * 0.2), paint);
        paint.color = p.color2;
        final cap = Path()
          ..moveTo(sx - pw * 0.32, by - ph * 0.95)
          ..lineTo(sx, by - ph * 1.08)
          ..lineTo(sx + pw * 0.32, by - ph * 0.95)
          ..close();
        canvas.drawPath(cap, paint);
        paint.color = const Color(0xFFFFD54F);
        canvas.drawCircle(Offset(sx, by - ph * 1.1), math.max(1.0, pw * 0.08), paint);
        break;
      case PropKind.lamp:
        paint
          ..color = _dim(const Color(0xFF37474F), night, 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, pw * 0.5)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(sx, by), Offset(sx, by - ph), paint);
        final dirx = p.x > 0 ? -1.0 : 1.0;
        final head = Offset(sx + dirx * ph * 0.32, by - ph * 1.0);
        canvas.drawLine(Offset(sx, by - ph), head, paint);
        paint
          ..style = PaintingStyle.fill
          ..color = night > 0.25 ? const Color(0xFFFFE9A8) : const Color(0xFFCFD8DC);
        canvas.drawCircle(head, math.max(1.2, pw * 0.5), paint);
        if (night > 0.25 && pw > 2) lamps.add(head);
        break;
      case PropKind.palm:
        paint.color = const Color(0xFF8D6E63);
        final trunkW = math.max(2.0, pw * 0.18);
        canvas.drawRect(Rect.fromLTWH(sx - trunkW / 2, by - ph * 0.85, trunkW, ph * 0.85), paint);
        paint
          ..color = _dim(const Color(0xFF2E7D32), night, 0.7)
          ..strokeWidth = math.max(1.5, pw * 0.09)
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        final top = Offset(sx, by - ph * 0.85);
        for (final a in const [-2.8, -2.3, -1.9, -1.57, -1.25, -0.85, -0.35]) {
          final path = Path()
            ..moveTo(top.dx, top.dy)
            ..quadraticBezierTo(top.dx + math.cos(a) * pw * 0.4, top.dy + math.sin(a) * pw * 0.5,
                top.dx + math.cos(a) * pw * 0.62, top.dy + math.sin(a) * pw * 0.2 + pw * 0.28);
          canvas.drawPath(path, paint);
        }
        break;
      case PropKind.tree:
        paint.color = const Color(0xFF6D4C41);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.08, by - ph * 0.5, pw * 0.16, ph * 0.5), paint);
        const blobs = [
          [0.0, 0.68, 0.5, 0xFF2E7D32],
          [-0.22, 0.58, 0.36, 0xFF388E3C],
          [0.24, 0.6, 0.34, 0xFF43A047],
          [0.0, 0.82, 0.34, 0xFF4CAF50],
        ];
        for (final b in blobs) {
          paint.color = _dim(Color(b[3].toInt()), night, 0.7);
          canvas.drawCircle(Offset(sx + b[0] * pw, by - ph * b[1]), pw * b[2], paint);
        }
        break;
      case PropKind.stall:
        paint.color = p.color;
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph, pw, ph), paint);
        const stripes = 5;
        final sw = pw / stripes;
        for (int i = 0; i < stripes; i++) {
          paint.color = i.isEven ? p.color2 : Colors.white;
          canvas.drawRect(Rect.fromLTWH(sx - pw / 2 + i * sw, by - ph, sw, ph * 0.28), paint);
        }
        paint.color = const Color(0xFF5D4037);
        canvas.drawRect(Rect.fromLTWH(sx - pw / 2, by - ph * 0.3, pw, ph * 0.3), paint);
        break;
      case PropKind.gas:
        // محطة بنزين: مظلة حمرا وبيضا + طرمبتين + لافتة منورة بالليل
        final red = _dim(const Color(0xFFD32F2F), night, 0.7);
        final white = _dim(const Color(0xFFF5F5F5), night, 0.7);
        paint.color = _dim(const Color(0xFFB0A99A), night, 0.6);
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.62, by - ph * 0.04, pw * 1.24, ph * 0.04), paint); // أرضية الخرسانة
        // المبنى الصغير (الكشك)
        paint.color = _dim(const Color(0xFFE8E2D4), night, 0.6);
        canvas.drawRect(Rect.fromLTWH(sx - side * pw * 0.05 - pw * 0.18, by - ph * 0.55, pw * 0.36, ph * 0.55), paint);
        paint.color = _dim(const Color(0xFF455A64), night, 0.5);
        canvas.drawRect(Rect.fromLTWH(sx - side * pw * 0.05 - pw * 0.12, by - ph * 0.42, pw * 0.24, ph * 0.22), paint);
        // أعمدة المظلة
        paint.color = _dim(const Color(0xFFCFD8DC), night, 0.6);
        for (final cxo in const [-0.46, 0.46]) {
          canvas.drawRect(Rect.fromLTWH(sx + cxo * pw - pw * 0.015, by - ph * 0.78, pw * 0.03, ph * 0.78), paint);
        }
        // الطرمبات
        for (final px in const [-0.22, 0.22]) {
          paint.color = _dim(const Color(0xFFE53935), night, 0.7);
          canvas.drawRect(Rect.fromLTWH(sx + px * pw - pw * 0.04, by - ph * 0.36, pw * 0.08, ph * 0.36), paint);
          paint.color = _dim(const Color(0xFF263238), night, 0.5);
          canvas.drawRect(Rect.fromLTWH(sx + px * pw - pw * 0.03, by - ph * 0.31, pw * 0.06, ph * 0.1), paint);
        }
        // المظلة
        paint.color = white;
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.55, by - ph * 0.86, pw * 1.1, ph * 0.12), paint);
        paint.color = red;
        canvas.drawRect(Rect.fromLTWH(sx - pw * 0.55, by - ph * 0.86, pw * 1.1, ph * 0.045), paint);
        // لافتة على عمود طويل
        final poleX = sx + side * pw * 0.66;
        paint.color = _dim(const Color(0xFF90A4AE), night, 0.5);
        canvas.drawRect(Rect.fromLTWH(poleX - pw * 0.012, by - ph * 1.55, pw * 0.024, ph * 1.55), paint);
        final signR = Rect.fromCenter(center: Offset(poleX, by - ph * 1.62), width: pw * 0.34, height: ph * 0.34);
        paint.color = night > 0.2 ? const Color(0xFFFFEB3B) : const Color(0xFFFFF176);
        canvas.drawRRect(RRect.fromRectAndRadius(signR, Radius.circular(pw * 0.03)), paint);
        if (pw > 26) _label(canvas, '⛽', signR.center, math.min(30, pw * 0.2), const Color(0xFFD32F2F), bold: true);
        if (night > 0.2 && pw > 4) {
          paint
            ..color = const Color(0x33FFEB3B)
            ..blendMode = BlendMode.plus;
          canvas.drawCircle(signR.center, pw * 0.34, paint);
          paint.blendMode = BlendMode.srcOver;
        }
        break;
      case PropKind.crop:
        // زرع (ذرة / قمح): صفوف سيقان خضرا وفوقها لون دهبي
        final stalks = math.max(3, (pw / math.max(3.0, ph * 0.22)).floor().clamp(3, 14).toInt());
        for (int i = 0; i < stalks; i++) {
          final u = stalks == 1 ? 0.0 : (i / (stalks - 1) - 0.5);
          final hx = sx + u * pw;
          final hh = ph * (0.75 + 0.25 * math.sin(i * 2.3 + p.seed));
          paint
            ..color = _dim(p.color, night, 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.2, pw * 0.05)
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(hx, by), Offset(hx, by - hh), paint);
          canvas.drawLine(Offset(hx, by - hh * 0.55), Offset(hx + pw * 0.06, by - hh * 0.85), paint);
          canvas.drawLine(Offset(hx, by - hh * 0.4), Offset(hx - pw * 0.06, by - hh * 0.7), paint);
          paint
            ..color = _dim(p.color2, night, 0.7)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(Offset(hx, by - hh), math.max(1.0, pw * 0.035), paint);
        }
        break;
      case PropKind.hay:
        // كومة قش + بالة مدورة
        paint
          ..style = PaintingStyle.fill
          ..color = _dim(p.color, night, 0.7);
        canvas.drawOval(Rect.fromLTWH(sx - pw * 0.5, by - ph * 0.9, pw, ph * 0.9), paint);
        paint.color = _dim(p.color2, night, 0.7);
        canvas.drawOval(Rect.fromLTWH(sx - pw * 0.34, by - ph * 0.62, pw * 0.5, ph * 0.5), paint);
        paint
          ..color = _dim(const Color(0xFF8D6E63), night, 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, pw * 0.02);
        canvas.drawOval(Rect.fromLTWH(sx - pw * 0.34, by - ph * 0.62, pw * 0.5, ph * 0.5), paint);
        paint.style = PaintingStyle.fill;
        break;
      case PropKind.airstrip:
        {
          // مهبط طيارات: شريط أسفلت طويل موازي للطريق + خطوط ونور حواف بالليل
          final m = math.max(2, (p.bd / segLen).round());
          final fi = math.min(n + m, segs.length - 1);
          final fs = segs[fi];
          final nsg = segs[n];
          if (!fs.ok || !nsg.ok) break;
          final hw = p.w;
          final nearC = sx;
          final farC = fs.x1 + p.x * fs.w1;
          final path = Path()
            ..moveTo(nearC - hw * cw, by)
            ..lineTo(nearC + hw * cw, by)
            ..lineTo(farC + hw * fs.w1, fs.y1)
            ..lineTo(farC - hw * fs.w1, fs.y1)
            ..close();
          paint
            ..style = PaintingStyle.fill
            ..color = _dim(const Color(0xFF50555A), night, 0.6);
          canvas.drawPath(path, paint);
          paint.color = _dim(const Color(0xF2FFFFFF), night, 0.5);
          for (int i = n; i < fi - 1; i += 4) {
            final s2 = segs[i];
            if (!s2.ok) continue;
            _quad(canvas, paint, s2.x1 + p.x * s2.w1, s2.y1, s2.w1 * hw * 0.04, s2.x2 + p.x * s2.w2, s2.y2, s2.w2 * hw * 0.04);
          }
          // خطوط العتبة
          for (int t = -3; t <= 3; t++) {
            final cxT = nearC + t * hw * 0.26 * cw;
            _quad(canvas, paint, cxT, by, cw * hw * 0.06, farC + t * hw * 0.26 * fs.w1, by - (by - fs.y1) * 0.05, cw * hw * 0.06 * 0.9);
          }
          if (night > 0.15) {
            paint
              ..blendMode = BlendMode.plus
              ..color = const Color(0xCCFFD54F);
            for (int i = n; i < fi; i += 3) {
              final s2 = segs[i];
              if (!s2.ok) continue;
              for (final e in const [-1.0, 1.0]) {
                canvas.drawCircle(Offset(s2.x1 + p.x * s2.w1 + e * hw * s2.w1, s2.y1), math.max(1.0, s2.w1 * 0.02), paint);
              }
            }
            paint.blendMode = BlendMode.srcOver;
          }
          // برج صغير
          paint.color = _dim(const Color(0xFFCFD8DC), night, 0.6);
          canvas.drawRect(Rect.fromLTWH(nearC - side * hw * cw * 1.5 - pw * 0.22, by - ph * 2.6, pw * 0.44, ph * 2.6), paint);
          paint.color = _dim(const Color(0xFF455A64), night, 0.5);
          canvas.drawRect(Rect.fromLTWH(nearC - side * hw * cw * 1.5 - pw * 0.28, by - ph * 3.1, pw * 0.56, ph * 0.5), paint);
        }
        break;
      case PropKind.helipad:
        {
          final rw = pw * 1.2;
          paint
            ..style = PaintingStyle.fill
            ..color = _dim(const Color(0xFF5E6368), night, 0.6);
          canvas.drawOval(Rect.fromCenter(center: Offset(sx, by), width: rw, height: rw * 0.30), paint);
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, rw * 0.025)
            ..color = _dim(const Color(0xFFFFEB3B), night, 0.6);
          canvas.drawOval(Rect.fromCenter(center: Offset(sx, by), width: rw * 0.84, height: rw * 0.25), paint);
          paint.style = PaintingStyle.fill;
          if (rw > 24) _label(canvas, 'H', Offset(sx, by), math.min(40.0, rw * 0.22), _dim(const Color(0xFFFFEB3B), night, 0.6), bold: true);
          if (night > 0.15) {
            paint
              ..blendMode = BlendMode.plus
              ..color = const Color(0xFFFFB300);
            for (int i = 0; i < 12; i++) {
              final a = i / 12 * math.pi * 2;
              canvas.drawCircle(Offset(sx + math.cos(a) * rw * 0.5, by + math.sin(a) * rw * 0.15), math.max(1.0, rw * 0.012), paint);
            }
            paint.blendMode = BlendMode.srcOver;
          }
          // كم الهواء (windsock)
          paint.color = _dim(const Color(0xFF90A4AE), night, 0.5);
          canvas.drawRect(Rect.fromLTWH(sx + side * rw * 0.62, by - ph * 1.8, rw * 0.012 + 1, ph * 1.8), paint);
          paint.color = _dim(const Color(0xFFFF7043), night, 0.6);
          canvas.drawRect(Rect.fromLTWH(sx + side * rw * 0.62, by - ph * 1.8, side * rw * 0.12 + 1, ph * 0.3), paint);
        }
        break;
      case PropKind.pole:
        paint
          ..color = _dim(p.color, night, 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, pw * 0.8)
          ..strokeCap = StrokeCap.butt;
        canvas.drawLine(Offset(sx, by), Offset(sx, by - ph), paint);
        paint.strokeWidth = math.max(1.0, pw * 0.5);
        canvas.drawLine(Offset(sx - ph * 0.14, by - ph * 0.93), Offset(sx + ph * 0.14, by - ph * 0.93), paint);
        canvas.drawLine(Offset(sx - ph * 0.10, by - ph * 0.82), Offset(sx + ph * 0.10, by - ph * 0.82), paint);
        paint.style = PaintingStyle.fill;
        break;
    }
  }

  /// شخص ماشي (بيتحرك دراعاته ورجليه)
  void _drawPerson(Canvas canvas, double sx, double by, double cw, Color shirt, Color pants, Color hair,
      bool female, double phase, double amp, double night) {
    final fh = 0.5 * cw * worldK;
    final fw = 0.14 * cw * worldK;
    if (fw < 1.2) return;
    final sw = math.sin(phase) * amp;
    final paint = Paint();
    paint.color = const Color(0x40000000);
    canvas.drawOval(Rect.fromCenter(center: Offset(sx, by), width: fw * 1.2, height: fw * 0.36), paint);
    final lw = math.max(1.2, fw * 0.2);
    paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = lw
      ..color = _dim(pants, night, 0.5);
    canvas.drawLine(Offset(sx - fw * 0.12, by - fh * 0.42), Offset(sx - fw * 0.12 + sw * fw * 0.28, by), paint);
    canvas.drawLine(Offset(sx + fw * 0.12, by - fh * 0.42), Offset(sx + fw * 0.12 - sw * fw * 0.28, by), paint);
    paint
      ..style = PaintingStyle.fill
      ..color = _dim(shirt, night, 0.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(sx - fw * 0.38, by - fh * 0.88, fw * 0.76, fh * 0.5), Radius.circular(fw * 0.2)),
      paint,
    );
    if (female) {
      canvas.drawPath(
        Path()
          ..moveTo(sx - fw * 0.38, by - fh * 0.5)
          ..lineTo(sx + fw * 0.38, by - fh * 0.5)
          ..lineTo(sx + fw * 0.5, by - fh * 0.26)
          ..lineTo(sx - fw * 0.5, by - fh * 0.26)
          ..close(),
        paint,
      );
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, fw * 0.16);
    canvas.drawLine(Offset(sx - fw * 0.38, by - fh * 0.8), Offset(sx - fw * 0.46 - sw * fw * 0.18, by - fh * 0.52), paint);
    canvas.drawLine(Offset(sx + fw * 0.38, by - fh * 0.8), Offset(sx + fw * 0.46 + sw * fw * 0.18, by - fh * 0.52), paint);
    paint
      ..style = PaintingStyle.fill
      ..color = _dim(const Color(0xFFE0AC69), night, 0.4);
    canvas.drawCircle(Offset(sx, by - fh * 0.97), fw * 0.3, paint);
    paint.color = _dim(female ? const Color(0xFFEEEEEE) : hair, night, 0.4);
    canvas.drawArc(Rect.fromCircle(center: Offset(sx, by - fh * 1.0), radius: fw * 0.31), math.pi, math.pi, true, paint);
  }

  void _drawPed(Canvas canvas, Ped p, double cx, double by, double cw, double night) {
    final sx = cx + p.x * cw;
    final amp = p.waiting ? 0.0 : (p.crossing || p.exiting ? 1.0 : 0.7);
    if (p.hit) {
      final ang = math.min(1.4, p.fall * 4.0) * (p.vx >= 0 ? 1.0 : -1.0);
      canvas.save();
      canvas.translate(sx, by);
      canvas.rotate(ang);
      _drawPerson(canvas, 0, 0, cw, p.shirt, p.pants, p.hair, p.female, 0, 0, night);
      canvas.restore();
      return;
    }
    _drawPerson(canvas, sx, by, cw, p.shirt, p.pants, p.hair, p.female, p.phase, amp, night);
  }

  void _drawPax(Canvas canvas, PaxFig f, double cx, double by, double cw, double night) {
    final big = cw * 1.8; // أكبر من المشاة العاديين عشان يبان
    final waiting = f.walk < 0.02;
    for (int i = 0; i < f.group; i++) {
      final off = (i - (f.group - 1) / 2.0) * 0.16;
      final sx = cx + (f.x + off) * cw;
      final moving = f.walk > 0.02 && f.walk < 0.9;
      final shirt = i == 0 ? f.shirt : _kids[i % _kids.length];
      _drawPerson(canvas, sx, by, big, shirt, const Color(0xFF37474F), const Color(0xFF2B1B12),
          f.female && i == 0, g.clock * 9 + i, moving ? 1.0 : 0.0, night);
      if (waiting) {
        // بيشاور بإيده فوق راسه
        final fh = 0.5 * big * worldK;
        final fw = 0.14 * big * worldK;
        final wave = math.sin(g.clock * 9 + i * 1.7);
        final dir = f.x > 0 ? -1.0 : 1.0;
        final lp = Paint()
          ..color = shirt
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.6, fw * 0.2)
          ..strokeCap = StrokeCap.round;
        final shoulder = Offset(sx + dir * fw * 0.38, by - fh * 0.8);
        final hand = Offset(sx + dir * fw * (0.7 + wave * 0.35), by - fh * 1.35);
        canvas.drawLine(shoulder, hand, lp);
        canvas.drawCircle(hand, math.max(1.5, fw * 0.14), Paint()..color = const Color(0xFFE0AC69));
      }
    }
    if (waiting) {
      // سهم أخضر بيتنطط فوق الزبون - باين من بعيد
      final bob = math.sin(g.clock * 6) * 4;
      final ay = by - 0.5 * big * worldK * 1.75 - 8 + bob;
      final r = math.max(5.0, 0.09 * big * worldK);
      final ax = cx + f.x * cw;
      final path = Path()
        ..moveTo(ax, ay + r * 1.6)
        ..lineTo(ax - r, ay)
        ..lineTo(ax + r, ay)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xFF00E676));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white,
      );
    }
  }

  void _drawSpot(Canvas canvas, SpotView t, double cx, double by, double cw) {
    final pulse = 0.5 + 0.5 * math.sin(g.clock * 5);
    final rx = math.max(4.0, 0.42 * cw * worldK);
    final ry = rx * 0.3;
    final sx = cx + t.x * cw;
    final col = t.color;

    final beamH = math.max(50.0, cw * worldK * 3.2);
    final beam = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, by),
        Offset(0, by - beamH),
        [col.withAlpha(140), col.withAlpha(0)],
      );
    canvas.drawRect(Rect.fromLTWH(sx - rx * 0.85, by - beamH, rx * 1.7, beamH), beam);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(sx, by), width: rx * 2, height: ry * 2),
      Paint()..color = col.withAlpha((64 + 50 * pulse).round()),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(sx, by), width: rx * 2, height: ry * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, rx * 0.12)
        ..color = col,
    );

    if (!t.pickup) {
      final sx2 = cx + t.figX * cw;
      final fh = 0.5 * cw * worldK;
      final fw = 0.14 * cw * worldK;
      final paint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, fw * 0.15);
      canvas.drawLine(Offset(sx2, by), Offset(sx2, by - fh * 1.6), paint);
      paint
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFFF5252);
      final path = Path()
        ..moveTo(sx2, by - fh * 1.6)
        ..lineTo(sx2 + fw * 1.4, by - fh * 1.4)
        ..lineTo(sx2, by - fh * 1.2)
        ..close();
      canvas.drawPath(path, paint);
    }
  }
}

const List<Color> _kids = [
  Color(0xFFE53935),
  Color(0xFFFDD835),
  Color(0xFF8E24AA),
  Color(0xFF00897B),
];

void _label(Canvas c, String text, Offset center, double size, Color color,
    {double rotate = 0, bool bold = false, Color? halo}) {
  final style = TextStyle(
    color: color,
    fontSize: size,
    fontWeight: bold ? FontWeight.bold : FontWeight.normal,
    shadows: halo == null ? null : [Shadow(color: halo, blurRadius: 3), Shadow(color: halo, blurRadius: 3)],
  );
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
  )..layout();
  c.save();
  c.translate(center.dx, center.dy);
  if (rotate != 0) c.rotate(rotate);
  tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
  c.restore();
}

Color _districtTint(District d) {
  switch (d) {
    case District.downtown:
      return const Color(0xFF90A4AE);
    case District.market:
      return const Color(0xFFFFB74D);
    case District.old:
      return const Color(0xFFBCAAA4);
    case District.corniche:
      return const Color(0xFF4FC3F7);
    case District.suburb:
      return const Color(0xFFAED581);
    case District.farm:
      return const Color(0xFF7CB342);
  }
}

/// خريطة صغيرة للمدينة (GPS)
class MiniMapPainter extends CustomPainter {
  final Game g;
  MiniMapPainter(this.g);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      Paint()..color = const Color(0xC0101820),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0x66FFFFFF),
    );
    const pad = 14.0;
    final cell = (size.width - 2 * pad) / (CityMap.cols - 1);
    Offset pt(double c, double r) => Offset(pad + c * cell, pad + r * cell);
    Offset nodePt(int n) => pt(CityMap.nodeCol(n).toDouble(), CityMap.nodeRow(n).toDouble());

    // الخريطة بتدور حواليك: اتجاهك دايماً لفوق (زي الـ GPS)
    final heading = g.headingAngle;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)));
    final mc = Offset(size.width / 2, size.height / 2);
    canvas.translate(mc.dx, mc.dy);
    canvas.rotate(-heading);
    canvas.translate(-mc.dx, -mc.dy);

    // ألوان الأحياء
    for (int r = 0; r < CityMap.rows - 1; r++) {
      for (int c = 0; c < CityMap.cols - 1; c++) {
        final d = CityMap.districtFor(c + 0.5, r + 0.5);
        canvas.drawRect(
          Rect.fromPoints(pt(c.toDouble(), r.toDouble()), pt(c + 1.0, r + 1.0)),
          Paint()..color = _districtTint(d).withAlpha(34),
        );
      }
    }
    final road = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final e in g.map.edges) {
      canvas.drawLine(nodePt(e.a), nodePt(e.b), road);
    }
    // خط الـ GPS
    final gp = g.guidePath;
    if (gp.length >= 2) {
      final path = Path()..moveTo(pt(gp[0].dx, gp[0].dy).dx, pt(gp[0].dx, gp[0].dy).dy);
      for (int i = 1; i < gp.length; i++) {
        final q = pt(gp[i].dx, gp[i].dy);
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF29B6F6),
      );
    }

    final t = g.target;
    if (t != null) {
      final m = g.spotMapPos(t);
      final c = pt(m.dx, m.dy);
      final pulse = 0.5 + 0.5 * math.sin(g.clock * 6);
      canvas.drawCircle(c, 7 + 3 * pulse, Paint()..color = t.color.withAlpha(90));
      canvas.drawCircle(c, 4.5, Paint()..color = t.color);
    }

    final pm = g.mapPos;
    final pc = pt(pm.dx, pm.dy);
    canvas.save();
    canvas.translate(pc.dx, pc.dy);
    canvas.rotate(heading + g.steer * 0.45);
    final arrow = Path()
      ..moveTo(0, -7)
      ..lineTo(5, 6)
      ..lineTo(0, 3)
      ..lineTo(-5, 6)
      ..close();
    canvas.drawPath(arrow, Paint()..color = Colors.white);
    canvas.drawPath(
      arrow,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF0288D1),
    );
    canvas.restore();
    // علامة الشمال (N) بتدور مع الخريطة
    _label(canvas, 'N', Offset(size.width / 2, 7), 9, const Color(0xFFFF5252), bold: true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MiniMapPainter old) => true;
}

/// الخريطة الكبيرة: أحياء + أسماء شوارع + معالم + خط الـ GPS
class FullMapPainter extends CustomPainter {
  final Game g;
  FullMapPainter(this.g);

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 38.0;
    final cell = math.min((size.width - 2 * pad) / (CityMap.cols - 1), (size.height - 2 * pad) / (CityMap.rows - 1));
    final ox = (size.width - cell * (CityMap.cols - 1)) / 2;
    final oy = (size.height - cell * (CityMap.rows - 1)) / 2;
    Offset pt(double c, double r) => Offset(ox + c * cell, oy + r * cell);
    Offset nodePt(int n) => pt(CityMap.nodeCol(n).toDouble(), CityMap.nodeRow(n).toDouble());

    // الأحياء
    for (int r = 0; r < CityMap.rows - 1; r++) {
      for (int c = 0; c < CityMap.cols - 1; c++) {
        final d = CityMap.districtFor(c + 0.5, r + 0.5);
        canvas.drawRect(
          Rect.fromPoints(pt(c.toDouble(), r.toDouble()), pt(c + 1.0, r + 1.0)),
          Paint()..color = _districtTint(d).withAlpha(46),
        );
      }
    }
    // النيل
    canvas.drawRect(
      Rect.fromLTRB(pt(CityMap.cols - 1.0, 0).dx + cell * 0.22, oy - cell * 0.3, size.width, oy + cell * (CityMap.rows - 1) + cell * 0.3),
      Paint()..color = const Color(0x552F8FC8),
    );
    _label(canvas, 'النيل', Offset(size.width - 20, size.height / 2), 14, const Color(0xFF81D4FA), rotate: math.pi / 2, bold: true);

    // الشوارع
    final outline = Paint()
      ..color = const Color(0xFF0B1220)
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    final road = Paint()
      ..color = const Color(0xFF8A94A0)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    for (final e in g.map.edges) {
      canvas.drawLine(nodePt(e.a), nodePt(e.b), outline);
    }
    for (final e in g.map.edges) {
      canvas.drawLine(nodePt(e.a), nodePt(e.b), road);
    }
    // أسماء الشوارع (مرة واحدة لكل خط)
    final seenCol = <int>{};
    final seenRow = <int>{};
    for (final e in g.map.edges) {
      final a = nodePt(e.a), b = nodePt(e.b);
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      if (e.dir == 2) {
        if (!seenCol.add(CityMap.nodeCol(e.a))) continue;
        _label(canvas, e.name, mid, 9.5, Colors.white, rotate: -math.pi / 2, halo: const Color(0xFF0B1220));
      } else {
        if (!seenRow.add(CityMap.nodeRow(e.a))) continue;
        _label(canvas, e.name, mid, 9.5, Colors.white, halo: const Color(0xFF0B1220));
      }
    }
    // المعالم
    for (final l in landmarks) {
      final c = pt(l.c, l.r);
      _label(canvas, l.icon, c, 20, Colors.white);
      _label(canvas, l.name, c + const Offset(0, 17), 9, const Color(0xFFFFE082), bold: true, halo: const Color(0xFF0B1220));
    }
    // أسماء الأحياء
    _label(canvas, 'القاهرة القديمة', pt(0.1, -0.28), 11, _districtTint(District.old), bold: true);
    _label(canvas, 'وسط البلد', pt(2.5, -0.28), 11, _districtTint(District.downtown), bold: true);
    _label(canvas, 'الكورنيش', pt(4.7, -0.28), 11, _districtTint(District.corniche), bold: true);
    _label(canvas, 'السوق', pt(2.5, 5.3), 11, _districtTint(District.market), bold: true);

    // خط الـ GPS
    final gp = g.guidePath;
    if (gp.length >= 2) {
      final path = Path();
      final f = pt(gp[0].dx, gp[0].dy);
      path.moveTo(f.dx, f.dy);
      for (int i = 1; i < gp.length; i++) {
        final q = pt(gp[i].dx, gp[i].dy);
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0x5529B6F6),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF29B6F6),
      );
    }

    // الهدف
    final t = g.target;
    if (t != null) {
      final m = g.spotMapPos(t);
      final c = pt(m.dx, m.dy);
      final pulse = 0.5 + 0.5 * math.sin(g.clock * 6);
      canvas.drawCircle(c, 14 + 5 * pulse, Paint()..color = t.color.withAlpha(80));
      canvas.drawCircle(c, 8, Paint()..color = t.color);
      canvas.drawCircle(
        c,
        8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
      _label(canvas, t.pickup ? 'الزبون' : 'الوجهة', c + const Offset(0, -20), 11, t.color, bold: true, halo: const Color(0xFF0B1220));
    }

    // إحنا
    final pm = g.mapPos;
    final pc = pt(pm.dx, pm.dy);
    canvas.save();
    canvas.translate(pc.dx, pc.dy);
    canvas.rotate(g.mapHeading * math.pi / 2);
    final arrow = Path()
      ..moveTo(0, -13)
      ..lineTo(9, 11)
      ..lineTo(0, 6)
      ..lineTo(-9, 11)
      ..close();
    canvas.drawPath(arrow, Paint()..color = Colors.white);
    canvas.drawPath(
      arrow,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF0288D1),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FullMapPainter old) => true;
}

/// عداد السرعة
class SpeedoPainter extends CustomPainter {
  final double frac; // 0..1
  final String label;
  SpeedoPainter(this.frac, this.label);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 5;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r + 4, Paint()..color = const Color(0x99000000));
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x33FFFFFF);
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;
    canvas.drawArc(rect, start, sweep, false, track);
    final f = frac.clamp(0.0, 1.0).toDouble();
    final fill = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(const Color(0xFF69F0AE), const Color(0xFFFF5252), f) ?? Colors.green;
    if (f > 0.005) canvas.drawArc(rect, start, sweep * f, false, fill);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2 + 3));
    final tp2 = TextPainter(
      text: const TextSpan(text: 'كم/س', style: TextStyle(color: Colors.white70, fontSize: 10)),
      textDirection: TextDirection.rtl,
    )..layout();
    tp2.paint(canvas, c + Offset(-tp2.width / 2, 10));
  }

  @override
  bool shouldRepaint(covariant SpeedoPainter old) => old.frac != frac || old.label != label;
}
