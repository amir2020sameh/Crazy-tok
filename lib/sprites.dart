import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';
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
  canvas.drawImageRect(s.top[f], src, dst, p);
  canvas.restore();
}
