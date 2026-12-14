import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// أسماء بيكتبها اللاعب (بتتحفظ في الموبايل). المفتاح: 'd:الاسم الأصلي' للسواق و 't:id' للتوكتوك
final Map<String, String> customNames = {};

String driverName(Driver d) => customNames['d:${d.name}'] ?? d.name;
String tukName(TukModel m) => customNames['t:${m.id}'] ?? m.name;

Future<void> loadCustomNames() async {
  try {
    final sp = await SharedPreferences.getInstance();
    customNames.clear();
    for (final e in sp.getStringList('custom_names') ?? const <String>[]) {
      final i = e.indexOf('=');
      if (i > 0) customNames[e.substring(0, i)] = e.substring(i + 1);
    }
  } catch (_) {}
}

/// اسم جديد (أو null / فاضي = رجّع الاسم الأصلي)
Future<void> setCustomName(String key, String? name) async {
  final n = (name ?? '').trim();
  if (n.isEmpty) {
    customNames.remove(key);
  } else {
    customNames[key] = n;
  }
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setStringList('custom_names', [for (final e in customNames.entries) '${e.key}=${e.value}']);
  } catch (_) {}
}

/// سواق: كل واحد له مميزات مختلفة (المضاعفات بالنسبة للسواق العادي = 1.0)
class Driver {
  final String name;
  final String desc;
  final double topSpeed; // أقصى سرعة
  final double accel; // التسارع
  final double handling; // التحكم في الدركسيون
  final double tips; // مضاعف البقشيش
  final double extraTime; // ثواني زيادة (في البداية وفي كل مشوار)
  final int skinV; // لون البشرة (ARGB int)
  final int shirtV; // لون الهدوم
  final int hatV; // لون الطاقية / الإيشارب
  final bool female; // صوت السواق (أنثى؟)

  const Driver({
    required this.name,
    required this.desc,
    required this.topSpeed,
    required this.accel,
    required this.handling,
    required this.tips,
    required this.extraTime,
    required this.skinV,
    required this.shirtV,
    required this.hatV,
    this.female = false,
  });

  Color get skin => Color(skinV);
  Color get shirt => Color(shirtV);
  Color get hat => Color(hatV);
}

const List<Driver> drivers = [
  Driver(
    name: 'عم سيد',
    desc: 'سواق قديم ومتوازن في كل حاجة.. اختيار آمن',
    topSpeed: 1.0,
    accel: 1.0,
    handling: 1.0,
    tips: 1.0,
    extraTime: 0,
    skinV: 0xFFC68642,
    shirtV: 0xFF546E7A,
    hatV: 0xFFFFFFFF,
  ),
  Driver(
    name: 'أبو حميد',
    desc: 'سريع زي الصاروخ.. بس الدركسيون تقيل شوية',
    topSpeed: 1.2,
    accel: 1.1,
    handling: 0.8,
    tips: 1.0,
    extraTime: 0,
    skinV: 0xFFB07D54,
    shirtV: 0xFFB71C1C,
    hatV: 0xFF212121,
  ),
  Driver(
    name: 'ريم',
    desc: 'شاطرة في التحكم وبتاخد بقشيش أكتر من الزباين',
    topSpeed: 1.0,
    accel: 1.05,
    handling: 1.2,
    tips: 1.5,
    extraTime: 0,
    skinV: 0xFFFFCC9B,
    shirtV: 0xFF7B1FA2,
    hatV: 0xFFEC407A,
    female: true,
  ),
  Driver(
    name: 'كابتن توتو',
    desc: 'بياخد وقت زيادة في أول اللعبة وفي كل مشوار',
    topSpeed: 0.95,
    accel: 1.0,
    handling: 1.0,
    tips: 1.0,
    extraTime: 4,
    skinV: 0xFFE0AC69,
    shirtV: 0xFFF9A825,
    hatV: 0xFF1565C0,
  ),
  Driver(
    name: 'الأسطى كيشو',
    desc: 'بيطلع من الصفر للسرعة في ثواني',
    topSpeed: 0.9,
    accel: 1.3,
    handling: 1.1,
    tips: 1.1,
    extraTime: 0,
    skinV: 0xFFA1887F,
    shirtV: 0xFF2E7D32,
    hatV: 0xFFFF6F00,
  ),
];

class TukColor {
  final String name;
  final Color color;
  const TukColor(this.name, this.color);
}

const List<TukColor> tukColors = [
  TukColor('أصفر', Color(0xFFFFC107)),
  TukColor('أحمر', Color(0xFFE53935)),
  TukColor('أزرق', Color(0xFF1E88E5)),
  TukColor('أخضر', Color(0xFF43A047)),
  TukColor('برتقالي', Color(0xFFFB8C00)),
  TukColor('بنفسجي', Color(0xFF8E24AA)),
  TukColor('وردي', Color(0xFFEC407A)),
  TukColor('تركواز', Color(0xFF00ACC1)),
  TukColor('أسود', Color(0xFF37474F)),
];

/// شكل التوكتوك (موديل 3D)
class TukModel {
  final String id;
  final String name;
  final String sprite; // اسم الصور في assets/sprites
  final String desc; // وصف قصير
  final double speed; // مضاعف السرعة القصوى
  final double accel; // مضاعف التسارع
  final double handling; // مضاعف التحكم
  final double width; // الحجم على الشاشة (والتصادم) بالنسبة للتوكتوك
  final double tank; // سعة التانك باللتر (0 = من غير موتور)
  final int fullCost; // ثمن تعبئة التانك كله بالجنيه
  const TukModel(this.id, this.name, this.sprite,
      {this.desc = '',
      this.speed = 1.0,
      this.accel = 1.0,
      this.handling = 1.0,
      this.width = 1.0,
      this.tank = 8,
      this.fullCost = 90});
}

const List<TukModel> tukModels = [
  TukModel('ape', 'أبي (أسود وأصفر)', 'ape', desc: 'التوكتوك الأصلي', tank: 8, fullCost: 90),
  TukModel('classic', 'كلاسيك', 'tuk', desc: 'التوكتوك الأصلي', tank: 8, fullCost: 90),
  TukModel('koko', 'توكتوك كوكو', 'koko', desc: 'توكتوك مبتسم 🐻', handling: 1.05, tank: 8, fullCost: 90),
  TukModel('bike', 'عجلة عيش 🚲', 'bike',
      desc: 'خفيفة جداً وسهلة في اللف.. بس بطيئة', speed: 0.55, accel: 1.3, handling: 1.4, width: 0.6, tank: 0, fullCost: 0),
  TukModel('moto', 'موتوسيكل 🏍️', 'moto',
      desc: 'سريع وخفيف.. بس أي خبطة وجعاها', speed: 1.3, accel: 1.35, handling: 1.25, width: 0.62, tank: 12, fullCost: 80),
  TukModel('scooter', 'اسكوتر 🛵', 'scooter',
      desc: 'رشيق وبيلف في الزحمة', speed: 1.05, accel: 1.2, handling: 1.3, width: 0.55, tank: 6, fullCost: 60),
  TukModel('hatch', 'هاتشباك 🚗', 'hatch', desc: 'عربية صغيرة سريعة', speed: 1.1, width: 1.1, tank: 35, fullCost: 150),
  TukModel('fiat', 'فيات 128 القديمة', 'fiat', desc: 'عربية زمان.. شكلها حكاية', speed: 0.9, accel: 0.9, handling: 1.1, width: 1.05, tank: 30, fullCost: 140),
  TukModel('sedan', 'ملاكي', 'sedan', desc: 'عربية ملاكي مريحة', speed: 1.15, accel: 1.0, handling: 0.95, width: 1.15, tank: 45, fullCost: 170),
  TukModel('taxi', 'تاكسي أبيض', 'taxi', desc: 'التاكسي الأبيض المعروف', speed: 1.15, accel: 1.0, handling: 0.95, width: 1.15, tank: 45, fullCost: 170),
  TukModel('suv', 'جيب 4×4', 'suv', desc: 'قوي وتقيل شوية', speed: 1.1, accel: 0.95, handling: 0.9, width: 1.2, tank: 60, fullCost: 230),
  TukModel('pickup', 'ربع نقل', 'pickup', desc: 'شغّال ومحمّل', speed: 0.95, accel: 0.85, handling: 0.9, width: 1.2, tank: 55, fullCost: 210),
  TukModel('microbus', 'ميكروباص', 'microbus', desc: 'كبير وتقيل في اللف', speed: 1.0, accel: 0.8, handling: 0.85, width: 1.2, tank: 60, fullCost: 250),
  TukModel('tractor', 'جرار 🚜', 'tractor', desc: 'بطيء بس جامد', speed: 0.65, accel: 0.7, handling: 0.85, width: 1.3, tank: 60, fullCost: 260),
  TukModel('trailer', 'تريلة 🚛', 'trailer', desc: 'عملاقة.. تقيلة في التسارع واللف', speed: 0.95, accel: 0.5, handling: 0.6, width: 1.1, tank: 120, fullCost: 420),
  TukModel('airliner', 'طيارة ركاب ✈️', 'airliner',
      desc: 'بتطير فوق الطريق وبتمشي بسرعة.. اتحكم فيها بالدريكسيون', speed: 1.35, accel: 0.9, handling: 0.9, width: 1.5, tank: 200, fullCost: 600),
  TukModel('heli', 'هليكوبتر 🚁', 'heli',
      desc: 'خفيفة وسريعة في اللف وبتطير فوق الطريق', speed: 1.2, accel: 1.1, handling: 1.2, width: 1.0, tank: 90, fullCost: 380),
  TukModel('bus', 'أتوبيس 🚌', 'bus', desc: 'أكبر واحد في الشارع', speed: 0.85, accel: 0.6, handling: 0.65, width: 1.25, tank: 100, fullCost: 380),
];
