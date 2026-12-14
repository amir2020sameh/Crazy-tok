import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';
import 'dart:math' as math;
import 'sprite_anchors.dart';
import 'sprite_data.dart';

/// طبقات صورة مركبة مرندرة 3D: base (الثابت) + body (الهيكل بيتلوّن) + drv (السواق بيتلوّن) + top (زجاج ولمعان)
class VehicleSprite {
  final SpriteSpec spec;
  final List<ui.Image> base = [];
  final List<ui.Image> body = [];
  final List<ui.Image> top = [];
  final List<ui.Image> drv = [];
  VehicleSprite(this.spec);
}

class Sprites {
  static final Map<String, VehicleSprite> _map = {};
  static bool ready = false;

  static Future<ui.Image> _img(String file) async {
    final data = await rootBundle.load('assets/sprites/$file');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  static Future<void> load() async {
    if (ready) return;
    for (final s in spriteSpecs) {
      final v = VehicleSprite(s);
      for (int i = 0; i < s.frames; i++) {
        v.base.add(await _img('${s.name}_${i}_base.png'));
        v.body.add(await _img('${s.name}_${i}_body.png'));
        v.top.add(await _img('${s.name}_${i}_top.png'));
        if (s.hasDriver) v.drv.add(await _img('${s.name}_${i}_drv.png'));
      }
      _map[s.name] = v;
    }
    ready = true;
  }

  static VehicleSprite? get(String name) => _map[name];
}

final Map<String, ColorFilter> _drvCache = {};

/// بيحوّل قنوات R/G/B في صورة السواق لألوان (بشرة / هدوم / طاقية)
ColorFilter driverFilter(Driver d) {
  final key = '${d.skinV}_${d.shirtV}_${d.hatV}';
  final cached = _drvCache[key];
  if (cached != null) return cached;
  double ch(int v, int shift) => ((v >> shift) & 0xFF) / 255.0;
  final f = ColorFilter.matrix(<double>[
    ch(d.skinV, 16), ch(d.shirtV, 16), ch(d.hatV, 16), 0, 0,
    ch(d.skinV, 8), ch(d.shirtV, 8), ch(d.hatV, 8), 0, 0,
    ch(d.skinV, 0), ch(d.shirtV, 0), ch(d.hatV, 0), 0, 0,
    0, 0, 0, 1, 0,
  ]);
  _drvCache[key] = f;
  return f;
}

/// شكل راكب (من ورا): لون الهدوم + اللون العام للشعر
class PaxLook {
  final Color shirt;
  final Color hair;
  final bool female;
  const PaxLook(this.shirt, this.hair, this.female);
}

const Set<String> _openVehicles = {'bike', 'moto', 'scooter', 'tractor'};

/// أماكن الركاب: 1 راكب = الحتة اليمين، 2 = شمال ويمين، 3 = التلاتة
List<String> _paxKeys(String sprite, int n) {
  if (sprite == 'bike' || sprite == 'moto' || sprite == 'scooter') return const ['pax0'];
  if (sprite == 'tractor') return n >= 2 ? const ['pax0', 'pax1'] : const ['pax1'];
  if (sprite == 'trailer') return const [];
  if (n <= 1) return const ['pax2'];
  if (n == 2) return const ['pax0', 'pax2'];
  return const ['pax0', 'pax1', 'pax2'];
}

Offset? _anchor(String sprite, int frame, String key, double cx, double gy, double k, SpriteSpec spec, [List<double>? out]) {
  final fr = spriteAnchors[sprite];
  if (fr == null || fr.isEmpty) return null;
  final row = fr[frame < fr.length ? frame : fr.length - 1];
  final i = anchorNames.indexOf(key) * 3;
  if (i < 0 || i + 2 >= row.length) return null;
  if (out != null) out.add(row[i + 2] * k); // px لكل متر على الشاشة
  return Offset(cx + (row[i] - spec.ax) * k, gy + (row[i + 1] - spec.ay) * k);
}

/// نقطة ثابتة على صورة مركبة (زي صرّة الريشة أو جناح الطيارة) على الشاشة + px لكل متر
Offset? spriteAnchorPoint(String sprite, int frame, String key, double cx, double gy, double targetW, List<double>? mOut) {
  final s = Sprites.get(sprite);
  if (s == null || targetW < 1) return null;
  final k = targetW / s.spec.vw;
  return _anchor(sprite, frame, key, cx, gy, k, s.spec, mOut);
}

void _drawBust(Canvas canvas, Offset c, double m, PaxLook look) {
  final skin = const Color(0xFFD7A57A);
  final p = Paint()..isAntiAlias = true;
  // كتاف
  p.color = look.shirt;
  canvas.drawOval(Rect.fromCenter(center: c + Offset(0, m * 0.27), width: m * 0.52, height: m * 0.34), p);
  p.color = Color.lerp(look.shirt, const Color(0xFF000000), 0.18)!;
  canvas.drawOval(Rect.fromCenter(center: c + Offset(0, m * 0.34), width: m * 0.40, height: m * 0.20), p);
  // رقبة
  p.color = skin;
  canvas.drawRect(Rect.fromCenter(center: c + Offset(0, m * 0.13), width: m * 0.07, height: m * 0.10), p);
  // الراس من ورا = شعر
  p.color = look.hair;
  if (look.female) {
    canvas.drawOval(Rect.fromCenter(center: c + Offset(0, m * 0.07), width: m * 0.30, height: m * 0.40), p);
  }
  canvas.drawCircle(c, m * 0.115, p);
  p.color = skin;
  canvas.drawCircle(c + Offset(-m * 0.115, m * 0.01), m * 0.025, p);
  canvas.drawCircle(c + Offset(m * 0.115, m * 0.01), m * 0.025, p);
}

void _text(Canvas canvas, String t, Offset c, double size, Color color, {bool bold = false}) {
  final tp = TextPainter(
    text: TextSpan(text: t, style: TextStyle(color: color, fontSize: size, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
    textDirection: TextDirection.rtl,
  )..layout();
  tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
}

void _drawAccessory(Canvas canvas, String id, String sprite, int f, double cx, double gy, double k, SpriteSpec spec,
    double clock, double night, Color tint) {
  final mm = <double>[];
  final roof = _anchor(sprite, f, 'roof', cx, gy, k, spec, mm);
  final rl = _anchor(sprite, f, 'roofL', cx, gy, k, spec);
  final rr = _anchor(sprite, f, 'roofR', cx, gy, k, spec);
  final back = _anchor(sprite, f, 'back', cx, gy, k, spec);
  final win = _anchor(sprite, f, 'win', cx, gy, k, spec);
  final wing = _anchor(sprite, f, 'wing', cx, gy, k, spec);
  if (roof == null || mm.isEmpty) return;
  final m = mm.first; // px/m تقريبي
  final p = Paint()..isAntiAlias = true;
  switch (id) {
    case 'flag':
      // أنتينا + علم مصر بيرفرف
      final top = roof + Offset(0, -m * 0.75);
      p
        ..color = const Color(0xFF9E9E9E)
        ..strokeWidth = math.max(1.2, m * 0.018)
        ..style = PaintingStyle.stroke;
      canvas.drawLine(roof, top, p);
      p.style = PaintingStyle.fill;
      final fw = m * 0.34, fh = m * 0.22;
      const cols = [Color(0xFFCE1126), Color(0xFFFFFFFF), Color(0xFF000000)];
      for (int i = 0; i < 3; i++) {
        final path = Path()..moveTo(top.dx, top.dy + fh / 3 * i);
        for (int s = 1; s <= 6; s++) {
          final u = s / 6;
          path.lineTo(top.dx + fw * u, top.dy + fh / 3 * i + math.sin(clock * 7 + u * 4 + i * 0.6) * m * 0.02 * u);
        }
        for (int s = 6; s >= 0; s--) {
          final u = s / 6;
          path.lineTo(top.dx + fw * u, top.dy + fh / 3 * (i + 1) + math.sin(clock * 7 + u * 4 + i * 0.6) * m * 0.02 * u);
        }
        path.close();
        p.color = cols[i];
        canvas.drawPath(path, p);
      }
      break;
    case 'siren':
      final on = (clock * 4).floor().isEven;
      final c = roof + Offset(0, -m * 0.05);
      p.color = const Color(0xFF263238);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, m * 0.02), width: m * 0.30, height: m * 0.05), Radius.circular(m * 0.02)), p);
      for (final side in const [-1.0, 1.0]) {
        final lit = on == (side < 0);
        final col = side < 0 ? const Color(0xFFFF1744) : const Color(0xFF2979FF);
        p.color = lit ? col : Color.lerp(col, const Color(0xFF000000), 0.55)!;
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(side * m * 0.07, -m * 0.035), width: m * 0.12, height: m * 0.08), Radius.circular(m * 0.04)), p);
        if (lit) {
          p
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.radial(c + Offset(side * m * 0.07, -m * 0.035), m * 0.55,
                [col.withAlpha(150 + (night * 90).round()), col.withAlpha(0)]);
          canvas.drawCircle(c + Offset(side * m * 0.07, -m * 0.035), m * 0.55, p);
          p
            ..shader = null
            ..blendMode = BlendMode.srcOver;
        }
      }
      break;
    case 'eye':
      if (win == null) break;
      final sway = math.sin(clock * 2.2) * m * 0.015;
      final top = win + Offset(0, m * 0.0);
      final c = top + Offset(sway, m * 0.2);
      p
        ..color = const Color(0xFF222222)
        ..strokeWidth = math.max(1.0, m * 0.012)
        ..style = PaintingStyle.stroke;
      canvas.drawLine(top, c, p);
      p.style = PaintingStyle.fill;
      for (final e in [
        [0.085, 0xFF1565C0],
        [0.062, 0xFFFFFFFF],
        [0.044, 0xFF29B6F6],
        [0.022, 0xFF0B1A33],
      ]) {
        p.color = Color(e[1] as int);
        canvas.drawCircle(c + Offset(0, m * 0.09), m * (e[0] as double), p);
      }
      break;
    case 'sticker':
      if (back == null) break;
      final c = back + Offset(0, -m * 0.2);
      final w = m * 0.64, h = m * 0.16;
      p.color = const Color(0xFFFFEB3B);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w, height: h), Radius.circular(h * 0.25)), p);
      p
        ..color = const Color(0xFF212121)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, m * 0.01);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w - m * 0.02, height: h - m * 0.02), Radius.circular(h * 0.22)), p);
      p.style = PaintingStyle.fill;
      _text(canvas, 'ماشي بالبركة', c, math.max(5, m * 0.095), const Color(0xFF212121), bold: true);
      break;
    case 'lights':
      if (rl == null || rr == null) break;
      const bulbCols = [Color(0xFFFF1744), Color(0xFFFFEA00), Color(0xFF00E676), Color(0xFF2979FF), Color(0xFFD500F9)];
      const n = 11;
      final sag = (rr.dx - rl.dx).abs() * 0.10;
      for (int i = 0; i < n; i++) {
        final u = i / (n - 1);
        final pt = Offset(rl.dx + (rr.dx - rl.dx) * u, rl.dy + (rr.dy - rl.dy) * u + math.sin(u * math.pi) * sag);
        final on = ((clock * 2.5).floor() + i) % 3 != 0;
        final col = bulbCols[i % bulbCols.length];
        p.color = on ? col : Color.lerp(col, const Color(0xFF000000), 0.6)!;
        canvas.drawCircle(pt, math.max(1.5, m * 0.028), p);
        if (on && night > 0.1) {
          p
            ..blendMode = BlendMode.plus
            ..color = col.withAlpha((90 * night).round() + 20);
          canvas.drawCircle(pt, m * 0.09, p);
          p.blendMode = BlendMode.srcOver;
        }
      }
      break;
    case 'spoiler':
      if (wing == null || rl == null || rr == null) break;
      final w = (rr.dx - rl.dx).abs() * 0.86;
      final c = wing + Offset(0, -m * 0.02);
      p.color = const Color(0xFF212121);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w, height: m * 0.07), Radius.circular(m * 0.02)), p);
      p.color = tint;
      for (final side in const [-1.0, 1.0]) {
        canvas.drawRect(Rect.fromCenter(center: c + Offset(side * w / 2, m * 0.0), width: m * 0.03, height: m * 0.14), p);
      }
      p.color = const Color(0xFF424242);
      for (final side in const [-0.3, 0.3]) {
        canvas.drawRect(Rect.fromCenter(center: c + Offset(side * w, m * 0.07), width: m * 0.025, height: m * 0.08), p);
      }
      break;
  }
}

void _drawNeon(Canvas canvas, double cx, double gy, double tw, double clock, double night) {
  final hue = (clock * 0.25) % 1.0;
  final col = HSVColor.fromAHSV(1, hue * 360, 0.85, 1).toColor();
  canvas.save();
  canvas.translate(cx, gy - tw * 0.02);
  canvas.scale(1.0, 0.26);
  final r = tw * 0.95;
  final p = Paint()
    ..blendMode = BlendMode.plus
    ..shader = ui.Gradient.radial(Offset.zero, r, [col.withAlpha((120 + 100 * night).round().clamp(0, 255).toInt()), col.withAlpha(0)], [0.25, 1.0]);
  canvas.drawCircle(Offset.zero, r, p);
  canvas.restore();
}

/// ارسم مركبة: cx/groundY = نقطة الأرض تحت مركز المركبة، targetW = عرض المركبة بالبكسل
void drawVehicle(
  Canvas canvas,
  String name,
  int frame,
  double cx,
  double groundY,
  double targetW,
  Color tint, {
  Driver? driver,
  double tilt = 0,
  double shadow = 1.0,
  Set<String> acc = const <String>{},
  List<PaxLook> pax = const <PaxLook>[],
  double clock = 0,
  double night = 0,
}) {
  final s = Sprites.get(name);
  if (s == null || targetW < 3) return;
  final spec = s.spec;
  final f = frame < 0 ? 0 : (frame >= spec.frames ? spec.frames - 1 : frame);
  final k = targetW / spec.vw;
  final dst = Rect.fromLTWH(
      cx - spec.ax * k, groundY - spec.ay * k, spec.w * k, spec.h * k);
  final src = Rect.fromLTWH(0, 0, spec.w.toDouble(), spec.h.toDouble());

  if (shadow > 0) {
    canvas.save();
    canvas.translate(cx, groundY - targetW * 0.02);
    canvas.scale(1.0, 0.24);
    final r = targetW * 0.85;
    final sp = Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        r,
        [Color.fromARGB((170 * shadow).round(), 0, 0, 0), const Color(0x00000000)],
        [0.4, 1.0],
      );
    canvas.drawCircle(Offset.zero, r, sp);
    canvas.restore();
  }

  if (acc.contains('neon')) _drawNeon(canvas, cx, groundY, targetW, clock, night);

  canvas.save();
  if (tilt != 0) {
    canvas.translate(cx, groundY);
    canvas.rotate(tilt);
    canvas.translate(-cx, -groundY);
  }
  final p = Paint()..filterQuality = FilterQuality.medium;
  canvas.drawImageRect(s.base[f], src, dst, p);
  p.colorFilter = ColorFilter.mode(tint, BlendMode.modulate);
  canvas.drawImageRect(s.body[f], src, dst, p);
  if (driver != null && s.drv.isNotEmpty) {
    p.colorFilter = driverFilter(driver);
    canvas.drawImageRect(s.drv[f], src, dst, p);
  }
  p.colorFilter = null;
  // الركاب (قبل الزجاج عشان يبانوا من ورا الإزاز، وقدام السواق في الموتوسيكل)
  if (pax.isNotEmpty) {
    final keys = _paxKeys(name, pax.length);
    for (int i = 0; i < keys.length && i < pax.length; i++) {
      final mm = <double>[];
      final c = _anchor(name, f, keys[i], cx, groundY, k, spec, mm);
      if (c == null || mm.isEmpty) continue;
      canvas.save();
      if (!_openVehicles.contains(name)) {
        // الراكب بيبان من الشباك بس
        canvas.clipRect(Rect.fromLTRB(c.dx - mm.first * 0.45, c.dy - mm.first * 0.32, c.dx + mm.first * 0.45, c.dy + mm.first * 0.20));
      }
      _drawBust(canvas, c, mm.first, pax[i]);
      canvas.restore();
    }
  }
  canvas.drawImageRect(s.top[f], src, dst, p);
  for (final id in acc) {
    if (id == 'neon') continue;
    _drawAccessory(canvas, id, name, f, cx, groundY, k, spec, clock, night, tint);
  }
  canvas.restore();
}
