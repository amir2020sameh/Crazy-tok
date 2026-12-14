import 'dart:math';
import 'package:flutter/material.dart';
import 'citymap.dart';
import 'models.dart';

export 'citymap.dart';

// ثوابت الطريق (Pseudo-3D)
const double segLen = 200; // طول القطعة
const double roadScale = 2.4; // الطريق أوسع 2.4 مرة من النسخة القديمة (6 حارات)
// المشاة والمباني والعلامات بتفضل بحجم الطريق 1.6 مش 2.4
const double worldK = 1.6 / roadScale;
const double roadW = 1000 * roadScale; // نص عرض الطريق
const double camH = 1000; // ارتفاع الكاميرا
const double camDepth = 0.84; // عمق الكاميرا
const int drawDist = 150; // عدد القطع المرسومة
const double playerOffsetZ = 1050; // مكان التوكتوك قدام الكاميرا
const double baseMax = 5000; // أقصى سرعة أساسية (أبطأ وأسهل في التحكم)

// المفارق: اللفة 90 درجة بتتعمل كمنحنى حاد
const int cornerSegs = 32;
const double cornerC0 = 4.0;

double cornerCurve(int k) {
  if (k < 0 || k >= cornerSegs) return 0;
  final up = min(1.0, (k + 1) / 3.0);
  final down = min(1.0, (cornerSegs - k) / 6.0);
  return cornerC0 * min(up, down);
}

// أنواع المواصلات
// 0 ملاكي، 1 ميكروباص، 2 أتوبيس، 3 ربع نقل، 4 تاكسي، 5 توكتوك، 6 هاتشباك، 7 جيب، 8 فيات، 9 موتوسيكل، 10 اسكوتر، 11 عجلة، 12 جرار، 13 تريلة
const List<String> kindSprite = ['sedan', 'microbus', 'bus', 'pickup', 'taxi', 'ape', 'hatch', 'suv', 'fiat', 'moto', 'scooter', 'bike', 'tractor', 'trailer'];
const List<double> kindWidth = [0.50, 0.56, 0.68, 0.54, 0.50, 0.42, 0.47, 0.54, 0.44, 0.24, 0.20, 0.22, 0.62, 0.68];
const List<double> _kindMinSp = [0.22, 0.30, 0.15, 0.20, 0.25, 0.14, 0.22, 0.22, 0.18, 0.35, 0.30, 0.10, 0.08, 0.14];
const List<double> _kindMaxSp = [0.48, 0.52, 0.27, 0.38, 0.48, 0.28, 0.48, 0.46, 0.38, 0.65, 0.50, 0.18, 0.16, 0.26];
// احتمال ظهور كل نوع في الشارع
const List<double> _kindWeights = [13, 10, 5, 8, 12, 10, 9, 7, 7, 7, 4, 4, 3, 5];
// الأنواع اللي عليها سواق/راكب (صورهم فيها طبقة السواق وبتتلوّن)
bool kindHasRider(int k) => k == 5 || k == 9 || k == 10 || k == 11 || k == 12;

enum PropKind { building, palm, tree, stall, minaret, lamp, house, gas, crop, hay, pole, airstrip, helipad }

/// طيارة ركاب أو هليكوبتر بتطير فوق الطريق وبتنزل في المحطات (مهبط / هليبورت)
class Aircraft {
  final int kind; // 0 طيارة ركاب، 1 هليكوبتر
  double z, x, alt;
  double speed;
  int phase; // 0 تقرّب وتنزل، 1 بتجري على المهبط، 2 واقفة، 3 بتقلّع، 4 عابرة فوق الطريق
  double timer = 0;
  double rotor = 0; // زاوية الريشة
  double rotorSpeed; // دورة/ثانية
  final double stationZ, stationX;
  final double z0, alt0;
  Aircraft({
    required this.kind,
    required this.z,
    required this.x,
    required this.alt,
    required this.speed,
    required this.phase,
    this.stationZ = 0,
    this.stationX = 0,
    this.rotorSpeed = 0,
  })  : z0 = z,
        alt0 = alt;
}

class Prop {
  final double z, x, w, h;
  final double bd; // عمق المبنى (للحيطة الجانبية)
  final PropKind kind;
  final Color color, color2;
  final int seed;
  Prop({
    required this.z,
    required this.x,
    required this.w,
    required this.h,
    required this.kind,
    required this.color,
    required this.color2,
    required this.seed,
    this.bd = 0,
  });
}

class Car {
  double z;
  double x;
  double targetX;
  final double speed;
  final int kind; // شوف kindSprite
  final Color color;
  final int driverIdx;
  double laneTimer;
  bool passed = false;

  Car({
    required this.z,
    required this.x,
    required this.speed,
    required this.kind,
    required this.color,
    required this.driverIdx,
    required this.laneTimer,
  }) : targetX = x;

  bool get weaves => kind == 1 || kind == 4 || kind == 5 || kind == 9 || kind == 10;
  double get width => kindWidth[kind] / roadScale; // نفس الحجم الحقيقي على طريق أوسع
}

/// مكان الزبون أو الوجهة على الخريطة
class Spot {
  final int edgeId;
  final double frac; // مكانه على الشارع (0..1)
  final double side; // +1 يمين، -1 شمال (بالنسبة لاتجاه الشارع الأصلي)
  final bool pickup;
  final Color color, shirt;
  final bool female;
  final String street;
  final int group; // عدد الركاب
  bool missed = false;
  Spot({
    required this.edgeId,
    required this.frac,
    required this.side,
    required this.pickup,
    required this.color,
    required this.shirt,
    this.female = false,
    this.street = '',
    this.group = 1,
  });
}

/// الراكب (أو الركاب) وهو ماشي ناحية التوكتوك
class PaxFig {
  final double z, x;
  final int group;
  final Color shirt;
  final bool female;
  final double walk; // 0..1 تقدّم المشي
  const PaxFig({
    required this.z,
    required this.x,
    required this.group,
    required this.shirt,
    required this.female,
    required this.walk,
  });
}

/// ماشي في الشارع
class Ped {
  double z, x;
  double vz; // سرعته على طول الشارع
  double vx = 0; // سرعته عرضياً (وهو بيعدّي)
  final Color shirt, pants, hair;
  final bool female;
  double phase;
  bool waiting = false; // واقف على الرصيف مستني يعدّي
  bool crossing = false;
  bool hurry = false;
  bool hit = false;
  bool isPax = false; // راكب نازل من التوكتوك
  double exitX = 0; // الرصيف اللي رايح له (للراكب النازل)
  bool exiting = false;
  double crossTo = 0;
  double fall = 0;
  Ped({
    required this.z,
    required this.x,
    required this.vz,
    required this.shirt,
    required this.pants,
    required this.hair,
    required this.female,
    required this.phase,
  });
}

/// الشكل اللي بيتحط على الشاشة (حسب اتجاه سواقتك)
class SpotView {
  final double z, x, figX;
  final bool pickup;
  final Color color, shirt;
  const SpotView({
    required this.z,
    required this.x,
    required this.figX,
    required this.pickup,
    required this.color,
    required this.shirt,
  });
}

/// جزء من الطريق = شارع واحد من الخريطة
class Piece {
  final double z0, z1;
  final Edge edge;
  final bool forward;
  final int heading;
  final int cornerSide; // اللفة اللي دخلنا بيها الشارع (-1 شمال، 0 مستقيم، 1 يمين)
  const Piece({
    required this.z0,
    required this.z1,
    required this.edge,
    required this.forward,
    required this.heading,
    required this.cornerSide,
  });
  int get startNode => forward ? edge.a : edge.b;
  int get endNode => forward ? edge.b : edge.a;
}

/// مفرق في آخر الشارع
class Junction {
  final double zJ;
  final int node;
  final int heading;
  final List<int> avail; // الاتجاهات المتاحة (-1 شمال، 0 مستقيم، 1 يمين)
  int plannedSide;
  Junction(this.zJ, this.node, this.heading, this.avail, this.plannedSide);
  List<int> get alts => avail.where((s) => s != plannedSide).toList();
}

const List<Color> _sedanColors = [
  Color(0xFFB71C1C),
  Color(0xFF1565C0),
  Color(0xFF9E9E9E),
  Color(0xFF2E7D32),
  Color(0xFFEEEEEE),
  Color(0xFF6D4C41),
  Color(0xFF263238),
];
const List<Color> _tractorColors = [Color(0xFFC62828), Color(0xFF1E5FB8), Color(0xFF2E7D32), Color(0xFFEF6C00)];
const List<Color> _containerColors = [Color(0xFF1E5FB8), Color(0xFFC62828), Color(0xFF2E7D32), Color(0xFFEF6C00), Color(0xFF546E7A), Color(0xFF6A1B9A)];
const List<Color> _busColors = [Color(0xFF1E5FB8), Color(0xFFC62828), Color(0xFF2E7D32), Color(0xFFEF6C00)];
const List<Color> _pickupColors = [
  Color(0xFFEEEEEE),
  Color(0xFF2E7D32),
  Color(0xFF1565C0),
  Color(0xFFC62828),
  Color(0xFFFFC107),
];
const List<Color> _shirts = [
  Color(0xFF1E88E5),
  Color(0xFFE53935),
  Color(0xFF8E24AA),
  Color(0xFF43A047),
  Color(0xFFFB8C00),
];
const List<Color> _pedShirts = [
  Color(0xFF1E88E5),
  Color(0xFFE53935),
  Color(0xFF8E24AA),
  Color(0xFF43A047),
  Color(0xFFFB8C00),
  Color(0xFFEEEEEE),
  Color(0xFF00897B),
  Color(0xFFFDD835),
  Color(0xFF6D4C41),
];
const List<Color> _pedPants = [
  Color(0xFF37474F),
  Color(0xFF263238),
  Color(0xFF1A237E),
  Color(0xFF4E342E),
  Color(0xFF212121),
];
const List<Color> _pedHair = [
  Color(0xFF2B1B12),
  Color(0xFF1C1C1C),
  Color(0xFF5D4037),
  Color(0xFFB0A090),
];
const List<Color> _palette = [
  Color(0xFFE0C9A6),
  Color(0xFFD7CCC8),
  Color(0xFFFFCC80),
  Color(0xFFB0BEC5),
  Color(0xFFF8BBD0),
  Color(0xFFC5E1A5),
  Color(0xFFFFF59D),
];

class _Line {
  double delay;
  final String text;
  final bool driver;
  final bool female;
  _Line(this.delay, this.text, this.driver, this.female);
}

const List<String> _driverBoard = [
  'اركب يا فندم',
  'اتفضل يا باشا',
  'اركب يا أستاذ',
  'نورتنا يا فندم',
  'اتفضل اركب يا بيه',
];
const List<String> _driverTrip = [
  'رحلة سعيدة يا فندم',
  'مشوار حلو إن شاء الله',
  'ربنا يسهلها يا باشا',
  'رحلة سعيدة، أنا معاك',
];
const List<String> _paxThanks = [
  'شكراً إنك وصلتني، خد الفلوس',
  'تسلم يا أسطى! اتفضل الأجرة',
  'متشكر أوي، خد الفلوس والباقي بقشيش',
  'الله يخليك، وصلتني بالسلامة. خد الفلوس',
];
const List<String> _driverBye = [
  'مع السلامة يا فندم',
  'في رعاية الله',
  'تشرف يا باشا',
];

// الحارات (6 حارات)
const List<double> _lanes = [-0.8333, -0.5, -0.1667, 0.1667, 0.5, 0.8333];

// عدد العربيات (قليل عشان الطريق فاضي وسهل)
const int maxCars = 3;

class Game {
  final Driver driver;
  final Color tukColor;
  final String tukSprite; // اسم موديل التوكتوك بتاعنا
  final Random rnd = Random();
  final CityMap map = theCity;

  final List<Piece> route = [];
  final List<Junction> junctions = [];

  double pos = 0; // مكان الكاميرا على الطريق
  double speed = 0;
  double playerX = 0.1667; // -1 يسار الطريق .. +1 يمين الطريق
  double steer = 0;
  double lean = 0;
  double clock = 0;
  double skyShift = 0;
  double time = 120;
  final bool open; // وضع مفتوح من غير وقت
  int money = 0;
  int trips = 0;
  int nearMisses = 0;
  bool over = false;
  bool hasPassenger = false;
  Color paxShirt = const Color(0xFF1E88E5); // لون هدوم الراكب اللي راكب
  Spot? target;
  SpotView? targetView;
  double tripDist = 0;
  double tripGrid = 0;
  double tipTime = 0;
  String? message;
  double messageTimer = 0;
  double invuln = 0;
  double shake = 0;
  double nextPropZ = 0;
  double nextStationZ = 9000;
  double nextAirZ = 38000;
  double nextFlyBy = 8; // ثواني لحد أول عبور في السما
  final List<Aircraft> aircraft = [];
  double lastStationZ = -99999;
  double rpm = 0.15;
  bool paxFemale = false;
  String? speechText;
  bool speechDriver = true;
  double speechTimer = 0;
  final List<_Line> _lines = [];
  double hornCd = 0, sirenCd = 0, nearCd = 0, trafficHornCd = 3, guideCd = 0;

  // التوجيه
  int guideSide = 0; // -1 شمال، 0 مستقيم، 1 يمين
  bool guideAhead = false; // الهدف قدامك على نفس الشارع
  double guideDist = 0; // متر

  final List<Prop> props = [];
  final List<Car> cars = [];
  final List<Ped> peds = [];
  final Set<int> _pedJunctions = <int>{};
  double nextPedZ = 0;

  // ركوب ونزول الزباين
  PaxFig? paxFig;
  double boardP = 0; // تقدّم الركوب / النزول (0..1)
  double figP = 0; // نفس التقدّم بس ناعم (للرسم)
  bool boardingNow = false;
  double boardNeed = 3.0; // الثواني اللازمة
  double boardMsgCd = 0;
  int tripGroup = 1;
  int tripCrashes = 0;
  int stars = 5;
  int pedHits = 0;
  double pedHitCd = 0;
  bool stopHint = false; // لازم تفرمل (الزبون قدامك)

  // خط الـ GPS على الخريطة
  List<Offset> guidePath = [];

  VoidCallback? onCrash;
  VoidCallback? onScore;
  VoidCallback? onPickup;
  VoidCallback? onNearMiss;
  VoidCallback? onHorn;
  VoidCallback? onTurn;
  void Function(String text, bool driver, bool female)? onSpeak;
  void Function(int kind)? onTrafficHorn;

  final double speedK, accelK, handlingK, widthK; // مميزات المركبة اللي اخترتها
  // ---- البنزين والحالة والمحفظة
  final String modelId;
  final bool hasEngine; // العجلة من غير موتور
  late double tankCap; // لتر
  late double fuel;
  final double fuelMinutes; // التانك الكامل بيكفي كام دقيقة سواقة
  double condition; // حالة المركبة % (بتقل مع الخبطات)
  final double brakeK, armorK, tractionK, suspK, engineK;
  int cash; // رصيد المحفظة (محفوظ)
  final Set<String> accessories;
  final double fuelPrice; // جنيه للتر (حسب المركبة)
  bool engineDead = false;
  bool refueling = false;
  double refuelSpent = 0;
  double repairHint = 0;
  double fuelWarnCd = 0;
  void Function()? onWallet;
  double get fuelFrac => hasEngine ? (fuel / tankCap).clamp(0.0, 1.0).toDouble() : 1.0;
  double get condK => 0.72 + 0.28 * (condition / 100).clamp(0.0, 1.0).toDouble();
  double get surfaceK => surface == Surface.dirt ? 0.80 : (surface == Surface.tile ? 0.92 : 1.0);

  /// واقف جنب محطة بنزين؟ (بنشوف أقرب محطة قدامك أو وراك على نفس الجنب)
  Prop? get stationNear {
    if (!hasEngine) return null;
    for (final p in props) {
      if (p.kind != PropKind.gas) continue;
      if ((p.z - playerZ).abs() < 900 && playerX * p.x > 0 && playerX.abs() > 0.6) return p;
    }
    return null;
  }

  bool get canRefuel =>
      hasEngine && stationNear != null && speed.abs() < baseMax * 0.06 && fuel < tankCap - 0.05;

  /// بيعبّي بنزين (بيتنده كل فريم والزرار مضغوط). بيرجع false لو الفلوس خلصت
  bool refuelStep(double dt) {
    if (!canRefuel) return false;
    final liters = min(tankCap - fuel, tankCap / 6.0 * dt);
    final cost = liters * fuelPrice;
    if (cash < cost.ceil()) {
      _say('معاكش فلوس كفاية للبنزين!', 1.6);
      return false;
    }
    fuel += liters;
    refuelSpent += cost;
    if (refuelSpent >= 1) {
      final whole = refuelSpent.floor();
      refuelSpent -= whole;
      cash -= whole;
      onWallet?.call();
    }
    if (fuel > 0.3) engineDead = false;
    refueling = true;
    return true;
  }

  /// بنزين طوارئ (لو خلص في نص الطريق): غالي بس بينقذك
  void emergencyFuel() {
    if (!engineDead || !hasEngine) return;
    final price = 90;
    if (cash < price) {
      over = true;
      _say('مفيش بنزين ولا فلوس.. المشوار خلص', 3);
      return;
    }
    cash -= price;
    fuel = tankCap * 0.25;
    engineDead = false;
    _say('جاب لك بنزين طوارئ -$price جنيه ⛽', 2.5);
    onWallet?.call();
  }

  void _damage(double amount) {
    condition = (condition - amount * armorK).clamp(0.0, 100.0).toDouble();
    if (condition < 35) repairHint = 4;
  }

  void _earn(int v) {
    money += v;
    cash += v;
    onWallet?.call();
  }
  Game(this.driver, this.tukColor,
      {double startTime = 120,
      this.open = false,
      this.tukSprite = 'ape',
      this.speedK = 1.0,
      this.accelK = 1.0,
      this.handlingK = 1.0,
      this.widthK = 1.0,
      this.modelId = 'ape',
      this.hasEngine = true,
      double tankLiters = 8,
      this.fuelMinutes = 8,
      this.condition = 100,
      this.brakeK = 1.0,
      this.armorK = 1.0,
      this.tractionK = 1.0,
      this.suspK = 1.0,
      this.engineK = 1.0,
      this.cash = 0,
      this.fuelPrice = 12,
      this.accessories = const <String>{}}) {
    tankCap = tankLiters;
    fuel = tankLiters * 0.85; // بنبدأ بتانك تقريباً مليان
    time = startTime + driver.extraTime * 2;
    _initRoute();
    _spawnProps();
    for (int i = 0; i < 12; i++) {
      if (cars.length < maxCars) _spawnCar(initial: true);
    }
    _spawnPeds();
    target = _newSpot(pickup: true, from: mapPos, minD: 1.0, maxD: 3.0);
    _refreshTarget();
    _updateGuide();
  }

  double get maxSpeed => baseMax * driver.topSpeed * speedK * engineK * condK * surfaceK;
  double get playerZ => pos + playerOffsetZ;
  double get kmh => speed.abs() / baseMax * 90;
  bool get reversing => speed < -60;

  void addTime(double s) {
    time += s;
  }

  String _pick(List<String> l) => l[rnd.nextInt(l.length)];

  void _speakLater(double delay, String text, bool driverSpeaks, bool female) {
    _lines.add(_Line(delay, text, driverSpeaks, female));
  }

  /// دورة 160 ثانية: نهار صافي -> غروب -> ليل -> شروق (من غير ضباب)
  static double _smooth(double t) {
    final x = t.clamp(0.0, 1.0).toDouble();
    return x * x * (3 - 2 * x);
  }

  double get night {
    final p = (clock % 160.0) / 160.0;
    double n;
    if (p < 0.40) {
      n = 0.0;
    } else if (p < 0.50) {
      n = _smooth((p - 0.40) / 0.10);
    } else if (p < 0.90) {
      n = 1.0;
    } else {
      n = 1.0 - _smooth((p - 0.90) / 0.10);
    }
    return 0.92 * n;
  }

  // ---- لفّة حقيقية: الطريق بيميل مع الدريكسيون، والخريطة بتدور معاك
  double yawBend = 0; // ميل الطريق المرسوم (شكل بس)

  static final List<double> _cornerCum = () {
    final out = List<double>.filled(cornerSegs + 1, 0);
    for (int k = 0; k < cornerSegs; k++) {
      out[k + 1] = out[k] + cornerCurve(k);
    }
    return out;
  }();

  /// زاوية اتجاهك بالراديان (بتلف بنعومة جوه المفرق)
  double get headingAngle {
    final p = pieceAtZ(playerZ);
    if (p.cornerSide == 0) return p.heading * pi / 2;
    final prev = (p.heading - p.cornerSide + 4) % 4;
    final kf = ((playerZ - p.z0) / segLen).clamp(0.0, cornerSegs.toDouble()).toDouble();
    final k = min(kf.floor(), cornerSegs - 1);
    final frac = (_cornerCum[k] + (kf - k) * cornerCurve(k)) / _cornerCum[cornerSegs];
    return prev * pi / 2 + p.cornerSide * (pi / 2) * frac.clamp(0.0, 1.0);
  }

  void _say(String m, double sec) {
    message = m;
    messageTimer = sec;
  }

  // ------------------------------------------------------------ الخريطة
  Piece _makePiece(double z0, int node, int heading, int side) {
    final nh = (heading + side + 4) % 4;
    final e = map.edges[map.adj[node][nh]];
    return Piece(
      z0: z0,
      z1: z0 + e.len,
      edge: e,
      forward: e.a == node,
      heading: nh,
      cornerSide: side,
    );
  }

  void _initRoute() {
    final node = CityMap.nodeId(2, 5);
    int heading = 0;
    if (map.adj[node][heading] < 0) {
      for (int d = 0; d < 4; d++) {
        if (map.adj[node][d] >= 0) {
          heading = d;
          break;
        }
      }
    }
    route.add(_makePiece(0, node, heading, 0));
    _extendRoute();
  }

  List<int> _availSides(int node, int heading) {
    final out = <int>[];
    for (final s in const [0, -1, 1]) {
      if (map.adj[node][(heading + s + 4) % 4] >= 0) out.add(s);
    }
    return out;
  }

  /// أقصر طريق للشارع الهدف: بيرجع أول لفة (-1 / 0 / 1)
  int? _bfsSide(int node, int heading, int targetEdge) {
    final seen = <int>{};
    final queue = <List<int>>[];
    for (final s in const [0, -1, 1]) {
      final eid = map.adj[node][(heading + s + 4) % 4];
      if (eid < 0) continue;
      if (eid == targetEdge) return s;
      final e = map.edges[eid];
      final nh = (heading + s + 4) % 4;
      final nn = map.other(e, node);
      if (seen.add(nn * 4 + nh)) queue.add([nn, nh, s]);
    }
    int i = 0;
    while (i < queue.length) {
      final q = queue[i++];
      for (final s in const [0, -1, 1]) {
        final nh = (q[1] + s + 4) % 4;
        final eid = map.adj[q[0]][nh];
        if (eid < 0) continue;
        if (eid == targetEdge) return q[2];
        final nn = map.other(map.edges[eid], q[0]);
        if (seen.add(nn * 4 + nh)) queue.add([nn, nh, q[2]]);
      }
    }
    return null;
  }

  /// أقصر طريق (قايمة تقاطعات) لحد الشارع الهدف - بيتستخدم لخط الـ GPS
  List<int>? _bfsPath(int node, int heading, int targetEdge) {
    final seen = <int>{};
    final qn = <int>[node];
    final qh = <int>[heading];
    final qp = <int>[-1];
    seen.add(node * 4 + heading);
    int i = 0;
    while (i < qn.length && i < 400) {
      final n = qn[i];
      final h = qh[i];
      for (final s in const [0, -1, 1]) {
        final nh = (h + s + 4) % 4;
        final eid = map.adj[n][nh];
        if (eid < 0) continue;
        if (eid == targetEdge) {
          final out = <int>[n];
          int k = i;
          while (qp[k] >= 0) {
            k = qp[k];
            out.add(qn[k]);
          }
          return out.reversed.toList();
        }
        final nn = map.other(map.edges[eid], n);
        if (seen.add(nn * 4 + nh)) {
          qn.add(nn);
          qh.add(nh);
          qp.add(i);
        }
      }
      i++;
    }
    return null;
  }

  Offset _nodeOffset(int n) => Offset(CityMap.nodeCol(n).toDouble(), CityMap.nodeRow(n).toDouble());

  void _extendRoute() {
    while (route.last.z1 < pos + (drawDist + 90) * segLen) {
      final last = route.last;
      final node = last.endNode;
      final heading = last.heading;
      final avail = _availSides(node, heading);
      int side;
      if (avail.contains(0)) {
        side = 0;
      } else {
        final t = target;
        int? rec;
        if (t != null) rec = _bfsSide(node, heading, t.edgeId);
        side = (rec != null && avail.contains(rec)) ? rec : avail[rnd.nextInt(avail.length)];
      }
      junctions.add(Junction(last.z1, node, heading, avail, side));
      route.add(_makePiece(last.z1, node, heading, side));
    }
    if (route.length > 2) route.removeWhere((p) => p.z1 < pos - 7000);
    junctions.removeWhere((j) => j.zJ < pos - 12000);
  }

  Piece pieceAtZ(double z) {
    for (final p in route) {
      if (z < p.z1) return p;
    }
    return route.last;
  }

  /// اسم الشارع اللي إنت فيه
  String get streetName => pieceAtZ(playerZ).edge.name;
  District get currentDistrict => pieceAtZ(playerZ).edge.district;

  double _curveLocal(Piece p, int k) {
    double c = 0;
    final total = ((p.z1 - p.z0) / segLen).round();
    if (p.cornerSide != 0 && k < cornerSegs) {
      c += p.cornerSide * cornerCurve(k);
    }
    if (p.cornerSide == 0 || k >= cornerSegs) {
      final e = min(k, total - k) / 12.0;
      final taper = e < 0 ? 0.0 : (e > 1 ? 1.0 : e);
      c += p.edge.amp * sin(p.edge.freq * k + p.edge.phase) * taper;
    }
    return c;
  }

  double curveSeg(int idx) {
    final p = pieceAtZ(idx * segLen + 1.0);
    return _curveLocal(p, idx - (p.z0 / segLen).round());
  }

  /// قوة الطرد المركزي (في اللفات بتبقى أضعف عشان متطيرش من الطريق)
  double pushSeg(int idx) {
    final p = pieceAtZ(idx * segLen + 1.0);
    final k = idx - (p.z0 / segLen).round();
    final c = _curveLocal(p, k);
    if (p.cornerSide != 0 && k < cornerSegs) return c * 0.12;
    return c;
  }

  District districtSeg(int idx) => pieceAtZ(idx * segLen + 1.0).edge.district;
  Surface surfaceSeg(int idx) => pieceAtZ(idx * segLen + 1.0).edge.surface;
  Surface get surface => pieceAtZ(playerZ).edge.surface;

  /// الميه على اليمين (+1) أو الشمال (-1) في الكورنيش
  int waterSideSeg(int idx) => _waterSide(pieceAtZ(idx * segLen + 1.0));

  int _waterSide(Piece p) {
    if (p.edge.district != District.corniche) return 0;
    if (p.heading == 0) return 1;
    if (p.heading == 2) return -1;
    return 0;
  }

  /// انحراف مسار بديل (يمين/شمال/مستقيم) عن الطريق الأساسي بعد المفرق
  List<List<double>> altOffsets(Junction j, int side, int count) {
    final J = (j.zJ / segLen).round();
    final rs = List<double>.filled(count, 0);
    final re = List<double>.filled(count, 0);
    double x = 0, dx = 0;
    for (int k = 0; k < count; k++) {
      rs[k] = x;
      re[k] = x + dx;
      x += dx;
      final alt = side == 0 ? 0.0 : side * cornerCurve(k);
      dx += alt - curveSeg(J + k);
    }
    return [rs, re];
  }

  // الموقع على الخريطة (للـ minimap)
  Offset get mapPos {
    final p = pieceAtZ(playerZ);
    final u = ((playerZ - p.z0) / (p.z1 - p.z0)).clamp(0.0, 1.0).toDouble();
    final a = Offset(CityMap.nodeCol(p.startNode).toDouble(), CityMap.nodeRow(p.startNode).toDouble());
    final b = Offset(CityMap.nodeCol(p.endNode).toDouble(), CityMap.nodeRow(p.endNode).toDouble());
    return Offset(a.dx + (b.dx - a.dx) * u, a.dy + (b.dy - a.dy) * u);
  }

  int get mapHeading => pieceAtZ(playerZ).heading;

  Offset spotMapPos(Spot s) {
    final e = map.edges[s.edgeId];
    final a = Offset(CityMap.nodeCol(e.a).toDouble(), CityMap.nodeRow(e.a).toDouble());
    final b = Offset(CityMap.nodeCol(e.b).toDouble(), CityMap.nodeRow(e.b).toDouble());
    return Offset(a.dx + (b.dx - a.dx) * s.frac, a.dy + (b.dy - a.dy) * s.frac);
  }

  double _gridDist(Offset a, Offset b) => (a.dx - b.dx).abs() + (a.dy - b.dy).abs();

  Spot _newSpot({required bool pickup, required Offset from, required double minD, required double maxD, int group = 1}) {
    final cur = pieceAtZ(playerZ).edge.id;
    final cands = <Edge>[];
    for (final e in map.edges) {
      if (e.id == cur) continue;
      final m = Offset(
        (CityMap.nodeCol(e.a) + CityMap.nodeCol(e.b)) / 2.0,
        (CityMap.nodeRow(e.a) + CityMap.nodeRow(e.b)) / 2.0,
      );
      final d = _gridDist(from, m);
      if (d >= minD && d <= maxD) cands.add(e);
    }
    final e = cands.isNotEmpty
        ? cands[rnd.nextInt(cands.length)]
        : map.edges[rnd.nextInt(map.edges.length)];
    int grp = group;
    if (pickup) {
      final r = rnd.nextDouble();
      grp = r < 0.58 ? 1 : (r < 0.88 ? 2 : 3);
    }
    return Spot(
      edgeId: e.id,
      frac: 0.32 + rnd.nextDouble() * 0.36,
      side: rnd.nextBool() ? 1.0 : -1.0,
      pickup: pickup,
      color: pickup ? const Color(0xFF00E676) : const Color(0xFFFF5252),
      shirt: pickup ? _shirts[rnd.nextInt(_shirts.length)] : Colors.white,
      female: pickup ? rnd.nextBool() : false,
      street: e.name,
      group: grp,
    );
  }

  void _refreshTarget() {
    final t = target;
    targetView = null;
    paxFig = null;
    if (t == null) return;
    for (final p in route) {
      if (p.edge.id != t.edgeId || p.z1 < playerZ - 1500) continue;
      final z = p.z0 + (p.forward ? t.frac : 1 - t.frac) * (p.z1 - p.z0);
      final sgn = p.forward ? 1.0 : -1.0;
      targetView = SpotView(
        z: z,
        x: t.side * sgn * 0.8333,
        figX: t.side * sgn * 1.2,
        pickup: t.pickup,
        color: t.color,
        shirt: t.shirt,
      );
      if (t.pickup && figP < 0.93) {
        final fx0 = t.side * sgn * 1.2;
        final fp = figP.clamp(0.0, 1.0).toDouble();
        paxFig = PaxFig(
          z: z + (playerZ - z) * fp,
          x: fx0 + (playerX - fx0) * fp,
          group: t.group,
          shirt: t.shirt,
          female: t.female,
          walk: fp,
        );
      }
      return;
    }
  }

  void _updateGuide() {
    guideSide = 0;
    guideAhead = false;
    guideDist = 0;
    final t = target;
    if (t == null) return;
    final v = targetView;
    if (v != null && v.z > playerZ - 300) {
      guideAhead = true;
      guideDist = max(0.0, (v.z - playerZ) / 100);
      guidePath = [mapPos, spotMapPos(t)];
      return;
    }
    Junction? nj;
    for (final j in junctions) {
      if (j.zJ > playerZ - 600) {
        nj = j;
        break;
      }
    }
    if (nj == null) return;
    guideDist = max(0.0, (nj.zJ - playerZ) / 100);
    final s = _bfsSide(nj.node, nj.heading, t.edgeId);
    guideSide = s ?? 0;
    final path = _bfsPath(nj.node, nj.heading, t.edgeId);
    final pts = <Offset>[mapPos];
    if (path != null) {
      for (final n in path) {
        pts.add(_nodeOffset(n));
      }
    } else {
      pts.add(_nodeOffset(nj.node));
    }
    pts.add(spotMapPos(t));
    guidePath = pts;
  }

  /// المفرق الجاي (لو في أقل من مسافة معينة) - بيستخدمه الـ HUD
  Junction? get nextJunction {
    for (final j in junctions) {
      if (j.zJ > playerZ - 600) return j;
    }
    return null;
  }

  double get targetDistM {
    final t = target;
    if (t == null) return 0;
    if (guideAhead) return guideDist;
    return _gridDist(mapPos, spotMapPos(t)) * 400;
  }

  // ------------------------------------------------------------- المرور
  bool _laneFree(double lane, double z, Car? self) {
    for (final o in cars) {
      if (identical(o, self)) continue;
      if ((o.targetX - lane).abs() < 0.16 && (o.z - z).abs() < 4200) return false;
    }
    return true;
  }

  void _spawnCar({bool initial = false, double? minZ}) {
    const lanes = _lanes;
    final z = initial
        ? (minZ ?? playerZ + 4000) + rnd.nextDouble() * 26000
        : playerZ + drawDist * segLen + 500 + rnd.nextDouble() * 6000;
    final x = lanes[rnd.nextInt(lanes.length)];
    if (!_laneFree(x, z, null)) return;
    double tot = 0;
    for (final w in _kindWeights) {
      tot += w;
    }
    double pick = rnd.nextDouble() * tot;
    int kind = 0;
    for (int i = 0; i < _kindWeights.length; i++) {
      pick -= _kindWeights[i];
      if (pick <= 0) {
        kind = i;
        break;
      }
    }
    Color color;
    switch (kind) {
      case 0:
        color = _sedanColors[rnd.nextInt(_sedanColors.length)];
        break;
      case 1:
        color = rnd.nextInt(5) == 0 ? const Color(0xFFE6DFC4) : const Color(0xFFF2F2F2);
        break;
      case 2:
        color = _busColors[rnd.nextInt(_busColors.length)];
        break;
      case 3:
        color = _pickupColors[rnd.nextInt(_pickupColors.length)];
        break;
      case 4:
        color = const Color(0xFFF5F5F5);
        break;
      case 6:
      case 7:
      case 8:
        color = _sedanColors[rnd.nextInt(_sedanColors.length)];
        break;
      case 12:
        color = _tractorColors[rnd.nextInt(_tractorColors.length)];
        break;
      case 13:
        color = _containerColors[rnd.nextInt(_containerColors.length)];
        break;
      default:
        color = tukColors[rnd.nextInt(tukColors.length)].color;
    }
    final sp = _kindMinSp[kind] + rnd.nextDouble() * (_kindMaxSp[kind] - _kindMinSp[kind]);
    cars.add(Car(
      z: z,
      x: x,
      speed: baseMax * sp,
      kind: kind,
      color: color,
      driverIdx: rnd.nextInt(drivers.length),
      laneTimer: 2 + rnd.nextDouble() * 5,
    ));
  }

  void _moveCar(Car c, {double? away}) {
    const lanes = _lanes;
    final options = <double>[];
    for (final l in lanes) {
      final d = (l - c.targetX).abs();
      if (d < 0.1 || d > 0.45) continue; // حارة جنبها بس
      if (_laneFree(l, c.z, c)) options.add(l);
    }
    if (options.isEmpty) return;
    if (away != null) {
      options.sort((a, b) => (b - away).abs().compareTo((a - away).abs()));
      c.targetX = options.first;
    } else {
      c.targetX = options[rnd.nextInt(options.length)];
    }
  }

  /// الكلاكس / السرينة بتخلي العربيات اللي قدامك تفتح
  void _pushAway(double range) {
    final pz = playerZ;
    for (final c in cars) {
      final dz = c.z - pz;
      if (dz > 0 && dz < range && (c.targetX - playerX).abs() < 0.22) {
        _moveCar(c, away: playerX);
      }
    }
  }

  // --------------------------------------------------------------- الدنيا
  /// منطقة تقاطع الشوارع: مفيش مباني هناك (الشارع الجانبي ماشي)
  bool _blockedByJunction(double z, double side) {
    final sd = side.toInt();
    for (final j in junctions) {
      if (z < j.zJ - 3.3 * segLen || z > j.zJ + 2.6 * segLen) continue;
      if (j.avail.contains(sd)) return true;
    }
    return false;
  }

  Prop? _makeProp(double z, double side, Piece p) {
    final r = _makePropRaw(z, side, p);
    if (r == null) return null;
    return Prop(z: r.z, x: r.x, w: r.w * worldK, h: r.h * worldK, kind: r.kind, color: r.color, color2: r.color2, seed: r.seed, bd: r.bd);
  }

  Prop? _makePropRaw(double z, double side, Piece p) {
    final d = p.edge.district;
    final water = _waterSide(p);
    final seed = rnd.nextInt(1000);
    final base = _palette[rnd.nextInt(_palette.length)];
    if (water != 0 && side == water.toDouble()) {
      // ناحية النيل: أعمدة إنارة بس
      if (rnd.nextDouble() < 0.4) {
        return Prop(z: z, x: side * 1.33, w: 0.12, h: 1.1, kind: PropKind.lamp, color: base, color2: base, seed: seed);
      }
      return null;
    }
    final r = rnd.nextDouble();
    PropKind kind = PropKind.building;
    switch (d) {
      case District.downtown:
        kind = r < 0.55 ? PropKind.building : (r < 0.76 ? PropKind.lamp : (r < 0.90 ? PropKind.palm : PropKind.tree));
        break;
      case District.market:
        kind = r < 0.30 ? PropKind.stall : (r < 0.58 ? PropKind.building : (r < 0.82 ? PropKind.lamp : (r < 0.92 ? PropKind.palm : PropKind.tree)));
        break;
      case District.old:
        kind = r < 0.42 ? PropKind.building : (r < 0.56 ? PropKind.minaret : (r < 0.78 ? PropKind.house : (r < 0.92 ? PropKind.palm : PropKind.lamp)));
        break;
      case District.corniche:
        kind = r < 0.42 ? PropKind.palm : (r < 0.70 ? PropKind.lamp : (r < 0.90 ? PropKind.building : PropKind.tree));
        break;
      case District.suburb:
        kind = r < 0.40 ? PropKind.house : (r < 0.65 ? PropKind.palm : (r < 0.90 ? PropKind.tree : (r < 0.95 ? PropKind.building : PropKind.stall)));
        break;
      case District.farm:
        kind = r < 0.40 ? PropKind.crop : (r < 0.56 ? PropKind.palm : (r < 0.68 ? PropKind.tree : (r < 0.76 ? PropKind.hay : (r < 0.88 ? PropKind.house : PropKind.pole))));
        break;
    }
    switch (kind) {
      case PropKind.building:
        {
        double hMin = 2.0, hVar = 2.0, wMin = 1.0, wVar = 0.8;
        if (d == District.downtown) {
          hMin = 3.0;
          hVar = 3.6;
          wMin = 1.2;
          wVar = 0.9;
        } else if (d == District.market) {
          hMin = 1.6;
          hVar = 1.6;
        } else if (d == District.suburb) {
          hMin = 1.2;
          hVar = 1.0;
        }
        final w = wMin + rnd.nextDouble() * wVar;
        return Prop(
          z: z,
          x: side * (2.5 + w / 2 + rnd.nextDouble() * 0.9),
          w: w,
          h: hMin + rnd.nextDouble() * hVar,
          kind: kind,
          color: base,
          color2: const Color(0xFF6D4C41),
          seed: seed,
          bd: 650 + rnd.nextDouble() * 600,
        );
        }
      case PropKind.palm:
        return Prop(z: z, x: side * (1.6 + rnd.nextDouble() * 0.7), w: 0.6, h: 1.5 + rnd.nextDouble() * 0.6, kind: kind, color: base, color2: base, seed: seed);
      case PropKind.tree:
        return Prop(z: z, x: side * (1.7 + rnd.nextDouble() * 0.8), w: 0.55, h: 0.75, kind: kind, color: base, color2: base, seed: seed);
      case PropKind.stall:
        return Prop(z: z, x: side * (1.75 + rnd.nextDouble() * 0.3), w: 0.7, h: 0.5, kind: kind, color: base, color2: _shirts[seed % _shirts.length], seed: seed);
      case PropKind.minaret:
        return Prop(z: z, x: side * (3.0 + rnd.nextDouble() * 0.8), w: 0.38, h: 3.8 + rnd.nextDouble() * 1.4, kind: kind, color: const Color(0xFFE8DCC0), color2: const Color(0xFF2E7D32), seed: seed);
      case PropKind.lamp:
        return Prop(z: z, x: side * 1.33, w: 0.12, h: 1.1, kind: kind, color: base, color2: base, seed: seed);
      case PropKind.crop:
        return Prop(z: z, x: side * (1.5 + rnd.nextDouble() * 1.6), w: 1.1 + rnd.nextDouble() * 0.8, h: 0.55 + rnd.nextDouble() * 0.4, kind: kind, color: const Color(0xFF558B2F), color2: const Color(0xFFF9A825), seed: seed);
      case PropKind.hay:
        return Prop(z: z, x: side * (1.8 + rnd.nextDouble() * 1.4), w: 0.8, h: 0.6, kind: kind, color: const Color(0xFFE0B341), color2: const Color(0xFFC49A2B), seed: seed);
      case PropKind.pole:
        return Prop(z: z, x: side * 1.45, w: 0.14, h: 2.2, kind: kind, color: const Color(0xFF6D4C41), color2: const Color(0xFF3E2723), seed: seed);
      case PropKind.airstrip:
      case PropKind.helipad:
        return Prop(z: z, x: side * 5.0, w: 1.0, h: 0.2, kind: kind, color: const Color(0xFF6B6F73), color2: const Color(0xFFFFFFFF), seed: seed);
      case PropKind.gas:
        return Prop(z: z, x: side * 2.0, w: 1.7, h: 1.05, kind: kind, color: const Color(0xFFD32F2F), color2: const Color(0xFFFFFFFF), seed: seed);
      case PropKind.house:
        {
          final w = 0.9 + rnd.nextDouble() * 0.5;
          return Prop(z: z, x: side * (2.5 + w / 2 + rnd.nextDouble() * 1.0), w: w, h: 0.8 + rnd.nextDouble() * 0.5, kind: kind, color: base, color2: const Color(0xFF6D4C41), seed: seed, bd: 500 + rnd.nextDouble() * 400);
        }
    }
    // ignore: dead_code
    return null;
  }

  void _spawnProps() {
    final limit = pos + (drawDist + 15) * segLen;
    while (nextPropZ < limit) {
      final p = pieceAtZ(nextPropZ);
      final d = p.edge.district;
      final density = d == District.downtown ? 0.95 : (d == District.suburb ? 0.65 : 0.85);
      for (final side in const [-1.0, 1.0]) {
        if (rnd.nextDouble() > density) continue;
        final z = nextPropZ + rnd.nextDouble() * 300;
        if (_blockedByJunction(z, side)) continue;
        final prop = _makeProp(z, side, p);
        if (prop != null) props.add(prop);
      }
      final gap = d == District.downtown ? 1000.0 : (d == District.suburb || d == District.farm ? 1700.0 : 1300.0);
      nextPropZ += gap + rnd.nextDouble() * 800;
    }
    // محطات البنزين (كل فترة على جنب الطريق)
    while (nextStationZ < limit) {
      final sz = nextStationZ;
      final sp = pieceAtZ(sz);
      final sSide = rnd.nextBool() ? 1.0 : -1.0;
      lastStationZ = sz;
      if (!_blockedByJunction(sz, sSide) && _waterSide(sp).toDouble() != sSide) {
        props.removeWhere((pr) => pr.x * sSide > 0 && (pr.z - sz).abs() < 900);
        props.add(Prop(z: sz, x: sSide * 2.0, w: 1.7 * worldK, h: 1.05 * worldK, kind: PropKind.gas, color: const Color(0xFFD32F2F), color2: const Color(0xFFFFFFFF), seed: rnd.nextInt(1000)));
      }
      nextStationZ += 15000 + rnd.nextDouble() * 9000;
    }
    // مهابط الطيارات والهليكوبتر (بعيد عن الشارع) + طيارة بتنزل عليها
    while (nextAirZ < limit) {
      final az = nextAirZ;
      final aSide = rnd.nextBool() ? 1.0 : -1.0;
      final isStrip = rnd.nextDouble() < 0.5;
      final clear = !_blockedByJunction(az, aSide) && !_blockedByJunction(az + 4500, aSide) && !_blockedByJunction(az + 9000, aSide) &&
          _waterSide(pieceAtZ(az)).toDouble() != aSide;
      if (clear && az > playerZ + 12000) {
        final sx = aSide * (isStrip ? 6.0 : 3.6);
        props.removeWhere((pr) => pr.x * aSide > 0 && pr.z > az - 600 && pr.z < az + (isStrip ? 10000 : 1500) && pr.x.abs() > 2.2);
        props.add(Prop(
            z: az,
            x: sx,
            w: isStrip ? 2.4 : 1.3,
            h: isStrip ? 0.4 : 0.3,
            bd: isStrip ? 9500 : 0,
            kind: isStrip ? PropKind.airstrip : PropKind.helipad,
            color: const Color(0xFF5C6166),
            color2: const Color(0xFFFFFFFF),
            seed: rnd.nextInt(1000)));
        // الطيارة بتبدأ من قدامك (مش من ورا الكاميرا) وبتنزل على المهبط
        final zs = max(az - (isStrip ? 24000.0 : 20000.0), playerZ + 5000);
        final run = az - zs;
        if (aircraft.length < 3 && run > 6000) {
          if (isStrip) {
            aircraft.add(Aircraft(kind: 0, z: zs, x: sx, alt: max(1400.0, 4200 * run / 24000), speed: 5000, phase: 0, stationZ: az, stationX: sx));
          } else {
            aircraft.add(Aircraft(kind: 1, z: zs, x: sx, alt: max(500.0, 1100 * run / 20000), speed: 3400, phase: 0, stationZ: az, stationX: sx, rotorSpeed: 14));
          }
        }
      }
      nextAirZ += 30000 + rnd.nextDouble() * 25000;
    }
    props.removeWhere((pr) => pr.z < pos - 6000);
  }

  // ------------------------------------------------------------- المشاة
  Ped _makePed(double z, double x, double vz) {
    return Ped(
      z: z,
      x: x,
      vz: vz,
      shirt: _pedShirts[rnd.nextInt(_pedShirts.length)],
      pants: _pedPants[rnd.nextInt(_pedPants.length)],
      hair: _pedHair[rnd.nextInt(_pedHair.length)],
      female: rnd.nextInt(3) == 0,
      phase: rnd.nextDouble() * 6.28,
    );
  }

  void _spawnPeds() {
    final limit = pos + (drawDist + 8) * segLen;
    if (nextPedZ < pos + 1200) nextPedZ = pos + 1200;
    while (nextPedZ < limit) {
      final p = pieceAtZ(nextPedZ);
      final d = p.edge.district;
      final density = d == District.market
          ? 1.0
          : (d == District.downtown ? 0.9 : (d == District.old ? 0.8 : (d == District.corniche ? 0.5 : 0.4)));
      if (rnd.nextDouble() < density) {
        final side = rnd.nextBool() ? 1.0 : -1.0;
        final dir = rnd.nextBool() ? 1.0 : -1.0;
        final ped = _makePed(nextPedZ + rnd.nextDouble() * 300, side * (1.14 + rnd.nextDouble() * 0.3),
            dir * (80 + rnd.nextDouble() * 110));
        peds.add(ped);
      }
      nextPedZ += 380 + rnd.nextDouble() * 650;
    }
    // ناس واقفة عند الزيبرا مستنية تعدّي
    for (final j in junctions) {
      final key = j.zJ.round();
      if (j.zJ > limit || j.zJ < pos + 6000) continue;
      if (_pedJunctions.contains(key)) continue;
      _pedJunctions.add(key);
      if (rnd.nextDouble() > 0.6) continue;
      final n = 1 + rnd.nextInt(2);
      final side = rnd.nextBool() ? 1.0 : -1.0;
      for (int i = 0; i < n; i++) {
        final ped = _makePed(j.zJ - 4 * segLen + i * 120, side * (1.2 + i * 0.07), 0);
        ped.waiting = true;
        ped.crossTo = -side * 1.22;
        peds.add(ped);
      }
    }
  }

  void _updateAircraft(double dt) {
    // عبور طيارة/هليكوبتر فوق الطريق كل فترة
    nextFlyBy -= dt;
    if (nextFlyBy <= 0) {
      nextFlyBy = 25 + rnd.nextDouble() * 25;
      if (aircraft.where((a) => a.phase == 4).isEmpty) {
        // بتظهر قدامك من بعيد وإنت بتلحقها وبتعدّي تحتها
        if (rnd.nextBool()) {
          aircraft.add(Aircraft(kind: 0, z: playerZ + 22000, x: 0, alt: 4200, speed: 3600, phase: 4));
          _say('✈️ بص! طيارة فوق الطريق', 3.5);
        } else {
          aircraft.add(Aircraft(kind: 1, z: playerZ + 15000, x: (rnd.nextDouble() - 0.5) * 0.8, alt: 650, speed: 2300, phase: 4, rotorSpeed: 16));
          _say('🚁 هليكوبتر فوقنا!', 3.5);
        }
      }
    }
    for (final a in aircraft) {
      a.rotor += a.rotorSpeed * dt * 2 * pi;
      switch (a.phase) {
        case 4: // عبور
          a.z += a.speed * dt;
          break;
        case 0: // تقرّب وتنزل بزاوية هبوط هادية
          {
            final zt = a.stationZ + (a.kind == 0 ? 1400 : 0);
            a.z += a.speed * dt;
            final f = ((zt - a.z) / (zt - a.z0)).clamp(0.0, 1.0).toDouble();
            a.alt = a.alt0 * f;
            if (a.kind == 1) a.x += (a.stationX - a.x) * min(1.0, dt * 0.6);
            if (a.kind == 1) a.speed = 800 + 3000 * f;
            if (a.z >= zt || f <= 0) {
              a.alt = 0;
              a.phase = a.kind == 0 ? 1 : 2;
              a.timer = a.kind == 0 ? 0 : 14;
              if (a.kind == 0) {
                a.speed = max(a.speed, 3600);
              } else {
                a.speed = 0;
                a.z = zt;
              }
            }
          }
          break;
        case 1: // جري على المهبط لحد ما توقف
          a.z += a.speed * dt;
          a.speed = max(0.0, a.speed - 760 * dt);
          if (a.speed <= 0) {
            a.phase = 2;
            a.timer = 16;
          }
          break;
        case 2: // واقفة (والريشة بتهدا)
          a.timer -= dt;
          if (a.kind == 1) a.rotorSpeed = max(2.0, a.rotorSpeed - 3 * dt);
          if (a.timer <= 0) {
            a.phase = 3;
            a.timer = 0;
            if (a.kind == 1) a.rotorSpeed = 16;
          }
          break;
        default: // بتقلّع
          a.timer += dt;
          if (a.kind == 0) {
            a.speed = min(7600.0, a.speed + 900 * dt);
            a.z += a.speed * dt;
            if (a.speed > 4200) a.alt += (a.speed - 4200) * 0.55 * dt;
          } else {
            a.alt += 380 * dt;
            if (a.alt > 450) a.z += min(5200.0, (a.alt - 450) * 12) * dt;
          }
      }
    }
    aircraft.removeWhere((a) => a.z < pos - 6000 || a.z > pos + 160000 || a.alt > 12000);
  }

  void _updatePeds(double dt, double pz) {
    if (pedHitCd > 0) pedHitCd -= dt;
    for (final p in peds) {
      p.phase += dt * (p.crossing || p.exiting ? 11.0 : 7.0);
      if (p.hit) {
        p.fall += dt;
        p.x += p.vx * dt;
        continue;
      }
      if (p.waiting) {
        final dz = p.z - pz;
        if (dz < 6800 && dz > 1800) {
          p.waiting = false;
          p.crossing = true;
          p.vx = p.x > 0 ? -0.5 : 0.5;
        }
        continue;
      }
      if (p.crossing) {
        p.x += p.vx * dt * (p.hurry ? 1.7 : 1.0);
        if ((p.x - p.crossTo) * p.vx >= 0) {
          p.x = p.crossTo;
          p.crossing = false;
          p.vz = (rnd.nextBool() ? 1.0 : -1.0) * 90;
        }
      } else {
        p.z += p.vz * dt;
        if (p.exiting) {
          final dx = p.exitX - p.x;
          if (dx.abs() < 0.02) {
            p.exiting = false;
          } else {
            p.x += dx.sign * min(dx.abs(), dt * 1.1);
          }
        }
      }
      // دهس
      if (!p.isPax && pedHitCd <= 0 && speed.abs() > 500) {
        if ((p.z - pz).abs() < 260 && (p.x - playerX).abs() < 0.2 / roadScale * widthK) {
          p.hit = true;
          p.vx = (p.x >= playerX ? 1.0 : -1.0) * 1.3;
          pedHitCd = 1.2;
          pedHits++;
          if (hasPassenger) tripCrashes += 2;
          speed *= 0.35;
          _damage(4);
          shake = 0.5;
          if (!open) time = max(0.5, time - 3);
          _say(open ? 'حاسب! مشاة' : 'حاسب! مشاة -3 ثواني', 1.4);
          onCrash?.call();
        }
      }
    }
    peds.removeWhere((p) => p.z < pos - 3500 || p.fall > 2.2 || (p.isPax && !p.exiting && p.z < pz - 6000));
  }

  /// الكلاكس بيخلّي اللي بيعدّي يستعجل
  void _hurryPeds(double range) {
    for (final p in peds) {
      final dz = p.z - playerZ;
      if (p.crossing && dz > -300 && dz < range && (p.x - playerX).abs() < 0.6) p.hurry = true;
    }
  }

  // ---------------------------------------------------------------- اللفّ
  int pendingTurn = 0; // لفّة مطلوبة من الزراير (-1 شمال، 1 يمين)
  bool guideOn = false; // أسهم المساعدة + زراير اللف (الوضع الحر = مقفولة، بتلف بالدريكسيون زي GTA)
  double turnHold = 0;

  /// زرار اللفّ: اللعبة بتلف عند أقرب مفرق فيه الاتجاه ده
  void requestTurn(int side) {
    pendingTurn = side;
  }

  void _junctionLogic(double dt) {
    final pz = playerZ;
    lean += ((steer * 0.8 + playerX * 0.5) - lean) * min(1.0, dt * 6);
    if (steer > 0.5) {
      turnHold = turnHold > 0 ? turnHold + dt : dt;
    } else if (steer < -0.5) {
      turnHold = turnHold < 0 ? turnHold - dt : -dt;
    } else {
      turnHold = 0;
    }
    if (speed <= 0) return;
    for (final j in List<Junction>.from(junctions)) {
      if (pz > j.zJ + 2600) continue;
      if (pz < j.zJ - 4800) break;
      int want = 0;
      final inWin = pz >= j.zJ - 2600 && pz <= j.zJ + 1400; // نافذة المفرق
      if (pendingTurn != 0) {
        want = pendingTurn;
      } else if (inWin && steer > 0.42 && turnHold > 0.10) {
        want = 1;
      } else if (inWin && steer < -0.42 && turnHold < -0.10) {
        want = -1;
      } else if (pz >= j.zJ - 1100 && lean < -0.35) {
        want = -1;
      } else if (pz >= j.zJ - 1100 && lean > 0.35) {
        want = 1;
      } else if (!j.avail.contains(0) && pz >= j.zJ - 1300 && j.avail.length == 2) {
        // مفرق على شكل T (مفيش مستقيم): بنلف على الجنب اللي إنت فيه
        final w = playerX >= 0 ? 1 : -1;
        if (j.avail.contains(w)) want = w;
      }
      if (want == 0) break;
      if (want != j.plannedSide && j.alts.contains(want)) {
        pendingTurn = 0;
        _say(want < 0 ? 'لفّيت شمال ⬅' : 'لفّيت يمين ➡', 1.2);
        _commit(j, want);
      } else if (pendingTurn != 0) {
        if (want == j.plannedSide) {
          _say('هتلف ${want < 0 ? "شمال" : "يمين"} في المفرق', 1.4);
        } else {
          _say('مفيش لفّة ${want < 0 ? "شمال" : "يمين"} هنا', 1.4);
        }
        pendingTurn = 0;
      }
      break;
    }
  }

  void _commit(Junction j, int side) {
    // مكان التوكتوك بالنسبة للطريق الجديد
    final k0 = ((playerZ - j.zJ) / segLen).floor();
    double rel = 0;
    if (k0 > 0) {
      final off = altOffsets(j, side, k0 + 2);
      final u = ((playerZ - j.zJ) / segLen - k0).clamp(0.0, 1.0).toDouble();
      rel = off[0][k0] + (off[1][k0] - off[0][k0]) * u;
    }
    // نبني الطريق الجديد من المفرق
    route.removeWhere((p) => p.z0 >= j.zJ - 1);
    junctions.removeWhere((x) => x.zJ > j.zJ + 1);
    j.plannedSide = side;
    route.add(_makePiece(j.zJ, j.node, j.heading, side));
    cars.removeWhere((c) => c.z > j.zJ);
    props.removeWhere((p) => p.z > j.zJ);
    peds.removeWhere((p) => p.z > j.zJ && !p.isPax);
    _pedJunctions.removeWhere((z) => z > j.zJ.round());
    nextPropZ = j.zJ;
    nextStationZ = max(lastStationZ + 12000, j.zJ + 4000) + rnd.nextDouble() * 8000;
    nextAirZ = min(nextAirZ, j.zJ + 16000 + rnd.nextDouble() * 10000);
    aircraft.removeWhere((a) => a.stationZ > j.zJ);
    nextPedZ = j.zJ;
    playerX -= rel / roadW;
    playerX = playerX.clamp(-1.5, 1.5).toDouble();
    _extendRoute();
    _spawnProps();
    _spawnPeds();
    for (int i = 0; i < 3; i++) {
      if (cars.length >= maxCars) break;
      _spawnCar(initial: true, minZ: max(j.zJ + 3000, playerZ + 3000));
    }
    // بنهدّي السرعة في اللفة زي أي عربية حقيقية، وكل ما السرعة أعلى بنتزحلق شوية
    final fast = (speed.abs() / maxSpeed).clamp(0.0, 1.0).toDouble();
    speed *= 1.0 - 0.22 * fast;
    if (fast > 0.7) shake = max(shake, 0.18);
    onTurn?.call();
    _refreshTarget();
    _updateGuide();
  }

  // ---------------------------------------------------------------- تحديث
  void update(
    double dt, {
    required bool left,
    required bool right,
    required bool gas,
    required bool brake,
    required bool horn,
    required bool siren,
    required bool reverse,
    required bool clutch,
    double? steerAxis, // الدريكسيون: -1 شمال .. 1 يمين
  }) {
    if (dt <= 0) return;
    dt = min(dt, 0.05);
    clock += dt;
    if (over) return;

    if (messageTimer > 0) {
      messageTimer -= dt;
      if (messageTimer <= 0) message = null;
    }
    if (invuln > 0) invuln -= dt;
    if (shake > 0) shake = max(0.0, shake - dt);
    if (nearCd > 0) nearCd -= dt;

    if (speechTimer > 0) {
      speechTimer -= dt;
      if (speechTimer <= 0) speechText = null;
    }
    for (final l in List<_Line>.from(_lines)) {
      l.delay -= dt;
      if (l.delay <= 0) {
        _lines.remove(l);
        speechText = l.text;
        speechDriver = l.driver;
        speechTimer = 2.8;
        onSpeak?.call(l.text, l.driver, l.female);
      }
    }

    if (!open) {
      time -= dt;
      if (time <= 0) {
        time = 0;
        over = true;
        return;
      }
    }
    if (hasPassenger) tipTime -= dt;

    final maxSp = maxSpeed;
    final sp = (speed.abs() / maxSp).clamp(0.0, 1.0).toDouble();
    final prevZ = playerZ;
    final seg = (playerZ / segLen).floor();

    // التوجيه
    final dir = steerAxis ?? ((left ? -1.0 : 0.0) + (right ? 1.0 : 0.0));
    steer += (dir - steer) * min(1.0, dt * 10);
    yawBend += ((-steer * sp * 0.7) - yawBend) * min(1.0, dt * 5);
    final dx = dt * 2.2 * 1.15 / roadScale * sp;
    playerX += steer * dx * driver.handling * handlingK * (0.85 + 0.15 * condK) * tractionK;
    playerX -= dx * sp * pushSeg(seg) * 0.4;
    skyShift += (curveSeg(seg) + yawBend * 1.5) * (speed / maxSp) * dt * 260;

    // السرعة (بنزين / فرامل / دبرياج / رجوع)
    final revMax = maxSp * 0.28;
    final acc = maxSp / (4.0 / (driver.accel * accelK * engineK));
    if (brake) {
      speed = speed > 0 ? max(0.0, speed - maxSp * 0.9 * brakeK * dt) : min(0.0, speed + maxSp * 0.9 * brakeK * dt);
    } else if (clutch) {
      // دبرياج: مفيش تسارع والعربية بتهدّى بالراحة
      speed = speed > 0 ? max(0.0, speed - maxSp / 3.2 * dt) : min(0.0, speed + maxSp / 3.2 * dt);
    } else if (gas && !engineDead) {
      speed += (reverse ? -0.6 : 1.0) * acc * dt;
    } else {
      speed = speed > 0 ? max(0.0, speed - maxSp / 6.0 * dt) : min(0.0, speed + maxSp / 6.0 * dt);
    }
    // برة الطريق
    if (playerX < -1.05 || playerX > 1.05) {
      if (speed > maxSp * 0.3) speed -= maxSp * 0.6 * dt;
      shake = max(shake, 0.08);
    }
    playerX = playerX.clamp(-1.5, 1.5).toDouble();
    speed = speed.clamp(-revMax, maxSp).toDouble();
    pos += speed * dt;
    final minPos = route.first.z0 - playerOffsetZ + 600;
    if (pos < minPos) {
      pos = minPos;
      if (speed < 0) speed = 0;
    }
    final aSp = (speed.abs() / maxSp).clamp(0.0, 1.0).toDouble();
    final targetRpm = clutch ? (gas ? 0.95 : 0.22) : (0.18 + 0.7 * aSp + (gas ? 0.12 : 0.0));
    rpm += (targetRpm - rpm) * min(1.0, dt * 7);
    rpm = rpm.clamp(0.0, 1.0).toDouble();

    // استهلاك البنزين (الموتور مفتوح حتى لو واقف، وأعلى مع السرعة والدوس)
    if (hasEngine && !engineDead) {
      final rate = tankCap / (fuelMinutes * 60) * (0.25 + 0.55 * aSp + (gas ? 0.25 : 0.0));
      fuel -= rate * dt;
      if (fuel <= 0) {
        fuel = 0;
        engineDead = true;
        _say('البنزين خلص! 🛢️', 3);
      } else if (fuel < tankCap * 0.15 && fuelWarnCd <= 0) {
        fuelWarnCd = 25;
        _say('⛽ البنزين على وشك الخلاص', 2.5);
      }
    }
    fuelWarnCd -= dt;
    // مطبات الطرق الترابية والبلاط (المساعدين بتخفّفها)
    if (speed.abs() > baseMax * 0.12 && surface != Surface.asphalt) {
      final rough = surface == Surface.dirt ? 0.07 : 0.03;
      shake = max(shake, rough * aSp / (1 + 0.35 * (suspK - 1) * 3));
    }
    if (repairHint > 0) repairHint -= dt;
    if (!(canRefuel)) refueling = false;

    _extendRoute();
    _junctionLogic(dt);
    _spawnProps();

    // كلاكس وسرينة
    hornCd -= dt;
    sirenCd -= dt;
    if (horn && hornCd <= 0) {
      hornCd = 0.5;
      onHorn?.call();
      _pushAway(9000);
      _hurryPeds(9000);
    }
    if (siren && sirenCd <= 0) {
      sirenCd = 0.25;
      _pushAway(15000);
      _hurryPeds(15000);
    }

    // العربيات
    for (final c in cars) {
      c.z += c.speed * dt;
      if (c.weaves) {
        c.laneTimer -= dt;
        if (c.laneTimer <= 0) {
          c.laneTimer = 3 + rnd.nextDouble() * 5;
          _moveCar(c);
        }
      }
      final dxl = c.targetX - c.x;
      if (dxl.abs() > 0.002) {
        c.x += dxl.sign * min(dxl.abs(), dt * 0.4);
      }
    }
    cars.removeWhere((c) => c.z < pos - 4000);
    _updateAircraft(dt);
    if (cars.length < maxCars) _spawnCar();
    _spawnPeds();
    _updatePeds(dt, playerZ);

    // تصادم + قفلة
    final pz = playerZ;
    for (final c in cars) {
      final dz = c.z - pz;
      final lim = c.width / 2 + 0.2 / roadScale * widthK;
      if (!c.passed && dz < 0) {
        c.passed = true;
        final gap = (c.x - playerX).abs() - lim;
        if (gap > 0 && gap < 0.07 && speed > maxSp * 0.5 && nearCd <= 0) {
          nearCd = 0.8;
          nearMisses++;
          if (!open) time += 1.0;
          _say(open ? 'قفلة!' : 'قفلة! +1 ثانية', 1.0);
          onNearMiss?.call();
        }
      }
      if (invuln <= 0 && dz.abs() < 500 && (c.x - playerX).abs() < lim) {
        speed = min(speed, c.speed * 0.6);
        invuln = 1.2;
        _damage(7 + 8 * (speed.abs() / maxSpeed).clamp(0.0, 1.0));
        shake = 0.5;
        if (!open) time = max(0.5, time - 2);
        playerX += (playerX >= c.x ? 1 : -1) * 0.3;
        c.z += 1200;
        if (hasPassenger) tripCrashes++;
        _say(open ? 'اصطدام!' : 'اصطدام! -2 ثانية', 1.2);
        onCrash?.call();
        break;
      }
    }

    // العربيات بتزمّر أحياناً
    trafficHornCd -= dt;
    if (trafficHornCd <= 0) {
      trafficHornCd = 2.5 + rnd.nextDouble() * 5;
      final nearCars = cars.where((c) => c.z > pz && c.z - pz < 9000).toList();
      if (nearCars.isNotEmpty) {
        onTrafficHorn?.call(nearCars[rnd.nextInt(nearCars.length)].kind);
      }
    }

    // الزبون / الوجهة: لازم تهدّي وتقف عشان الراكب يركب أو ينزل (ويأخد وقت)
    if (boardMsgCd > 0) boardMsgCd -= dt;
    figP += (boardP - figP) * min(1.0, dt * 7);
    _refreshTarget();
    final t = target;
    final v = targetView;
    stopHint = false;
    if (t != null && v != null) {
      final dz = pz - v.z;
      final lat = (playerX - v.x).abs();
      final nearSpot = dz.abs() < 800 && lat < 0.34;
      final spf = speed.abs() / maxSp;
      if (nearSpot) {
        if (spf < 0.13) {
          if (!boardingNow) _startBoard(t);
          boardP += dt * (horn ? 1.5 : 1.0) / boardNeed;
          if (boardP >= 1.0) {
            boardP = 1.0;
            figP = 1.0;
            boardingNow = false;
            _arrive(t);
            boardP = 0;
          }
        } else {
          if (boardingNow && t.pickup && spf > 0.30) {
            _cancelBoard(t);
          }
          if (boardMsgCd <= 0 && !boardingNow) {
            boardMsgCd = 2.6;
            _say(t.pickup ? 'هدّي.. الزبون عايز يركب' : 'وقّف عشان الزبون ينزل', 1.6);
          }
        }
      } else {
        if (boardingNow && t.pickup) _cancelBoard(t);
        if (!t.missed && dz > 1300) _missTarget(t);
        stopHint = dz < 0 && dz > -6500 && lat < 1.0 && spf > 0.2;
      }
    } else if (boardingNow) {
      boardingNow = false;
      boardP = 0;
    }

    guideCd -= dt;
    if (guideCd <= 0) {
      guideCd = 0.25;
      _updateGuide();
    }
  }

  void _startBoard(Spot t) {
    boardingNow = true;
    boardP = 0;
    if (t.pickup) {
      boardNeed = 2.2 + 0.9 * (t.group - 1) + rnd.nextDouble() * 1.3;
      _say(t.group > 1 ? '${t.group} ركاب بيركبوا..' : 'الزبون بيركب..', 2.2);
      _speakLater(0.15, _pick(_driverBoard), true, driver.female);
    } else {
      boardNeed = 1.5 + 0.6 * (tripGroup - 1) + rnd.nextDouble() * 0.8;
      _say('الزبون بينزل..', 2.0);
      // الراكب بينزل من التوكتوك ويمشي ناحية الرصيف
      final sd = t.side * (pieceAtZ(playerZ).forward ? 1.0 : -1.0);
      for (int i = 0; i < tripGroup; i++) {
        final ped = Ped(
          z: playerZ + i * 90.0,
          x: playerX + (i - (tripGroup - 1) / 2.0) * 0.08,
          vz: 60.0,
          shirt: _pedShirts[rnd.nextInt(_pedShirts.length)],
          pants: _pedPants[rnd.nextInt(_pedPants.length)],
          hair: _pedHair[rnd.nextInt(_pedHair.length)],
          female: paxFemale,
          phase: rnd.nextDouble() * 6.28,
        );
        ped.isPax = true;
        ped.exiting = true;
        ped.exitX = sd * (1.2 + i * 0.1);
        peds.add(ped);
      }
    }
  }

  void _cancelBoard(Spot t) {
    boardingNow = false;
    boardP = 0;
    if (boardMsgCd <= 0) {
      boardMsgCd = 2.6;
      _say('الزبون اتخض! وقّف كويس', 1.8);
    }
  }

  void _arrive(Spot t) {
    if (t.pickup) {
      hasPassenger = true;
      paxShirt = t.shirt;
      tripGroup = t.group;
      tripCrashes = 0;
      final dropSpot = _newSpot(pickup: false, from: spotMapPos(t), minD: 2.2, maxD: 5.5, group: t.group);
      tripGrid = _gridDist(spotMapPos(t), spotMapPos(dropSpot));
      tripDist = tripGrid * 400; // متر
      tipTime = (tripGrid * 40000) / (maxSpeed * 0.75);
      target = dropSpot;
      paxFemale = t.female;
      _say(t.group > 1 ? 'ركبوا! وصّلهم للعلامة الحمرا' : 'ركب الزبون! وصّله للعلامة الحمرا', 2.2);
      onPickup?.call();
      _speakLater(1.6, _pick(_driverTrip), true, driver.female);
    } else {
      stars = max(1, 5 - tripCrashes);
      final fare = ((20 + tripDist * 0.04) * tripGroup).round();
      final tip = (max(0.0, tipTime) * 3 * driver.tips * stars / 5.0).round();
      _earn(fare + tip);
      trips++;
      if (!open) time += (12 + tripGrid * 5 + driver.extraTime) * 1.7;
      hasPassenger = false;
      final starTxt = List<String>.filled(stars, '⭐').join();
      _say(tip > 0 ? '+${fare + tip} جنيه (بقشيش $tip) $starTxt' : '+$fare جنيه $starTxt', 2.4);
      target = _newSpot(pickup: true, from: mapPos, minD: 1.0, maxD: 3.5);
      tripGroup = 1;
      onScore?.call();
      _speakLater(0.1, _pick(_paxThanks), false, paxFemale);
      _speakLater(3.0, _pick(_driverBye), true, driver.female);
    }
    _refreshTarget();
    _updateGuide();
  }

  void _missTarget(Spot t) {
    t.missed = true;
    if (t.pickup) {
      _say('فاتك الزبون! لف وارجعله', 2.0);
    } else {
      if (!open) time = max(0.5, time - 2);
      _say(open ? 'فاتك المكان! لف وارجع' : 'فاتك المكان! -2 ثانية.. لف وارجع', 2.0);
    }
  }
}
