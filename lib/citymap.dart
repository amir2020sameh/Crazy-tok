import 'dart:math';

/// أحياء المدينة (كل حي له شكل ومباني مختلفة)
enum District { downtown, market, old, corniche, suburb, farm }

/// نوع سطح الشارع: أسفلت / ترابي / بلاط
enum Surface { asphalt, dirt, tile }

// الاتجاهات: 0 شمال، 1 شرق، 2 جنوب، 3 غرب
const List<int> dirDc = [0, 1, 0, -1];
const List<int> dirDr = [-1, 0, 1, 0];

class Edge {
  final int id, a, b, dir; // الشارع بيروح من a لـ b في اتجاه dir
  final double len; // الطول
  final double amp, freq, phase; // انحناءة خفيفة للشارع
  final District district;
  final Surface surface;
  final String name; // اسم الشارع
  const Edge({
    required this.id,
    required this.a,
    required this.b,
    required this.dir,
    required this.len,
    required this.amp,
    required this.freq,
    required this.phase,
    required this.district,
    required this.surface,
    required this.name,
  });
}

/// اسم الحي بالعربي
String districtName(District d) {
  switch (d) {
    case District.downtown:
      return 'وسط البلد';
    case District.market:
      return 'السوق';
    case District.old:
      return 'القاهرة القديمة';
    case District.corniche:
      return 'الكورنيش';
    case District.suburb:
      return 'الأحياء الهادية';
    case District.farm:
      return 'الأراضي الزراعية';
  }
}

/// أسماء الشوارع الطولية (بتتحدد بالعمود) والعرضية (بتتحدد بالصف)
const List<String> colStreetNames = [
  'شارع المعز',
  'شارع الأزهر',
  'شارع التحرير',
  'شارع طلعت حرب',
  'شارع الجلاء',
  'كورنيش النيل',
];
const List<String> rowStreetNames = [
  'شارع الهرم',
  'شارع قصر النيل',
  'شارع رمسيس',
  'شارع 26 يوليو',
  'شارع الجمهورية',
  'شارع العتبة',
];

/// معالم على الخريطة الكبيرة
class Landmark {
  final double c, r; // مكانها على الشبكة
  final String icon, name;
  const Landmark(this.c, this.r, this.icon, this.name);
}

const List<Landmark> landmarks = [
  Landmark(2.5, 2.5, '🏛️', 'ميدان التحرير'),
  Landmark(0.5, 0.5, '🕌', 'مسجد الحسين'),
  Landmark(1.0, 3.5, '🏰', 'القلعة'),
  Landmark(4.5, 1.5, '🗼', 'برج القاهرة'),
  Landmark(4.5, 3.5, '🏥', 'المستشفى'),
  Landmark(3.5, 0.5, '🚉', 'محطة مصر'),
  Landmark(2.5, 4.5, '🛍️', 'سوق العتبة'),
  Landmark(0.5, 4.5, '⛽', 'محطة بنزين'),
];

/// شبكة شوارع: 6x6 تقاطع، بعض الشوارع محذوفة عشان الخريطة تبقى حقيقية
class CityMap {
  static const int cols = 6;
  static const int rows = 6;

  final List<Edge> edges = [];
  final List<List<int>> adj = List.generate(cols * rows, (_) => List<int>.filled(4, -1));

  CityMap() {
    _build();
  }

  static int nodeId(int c, int r) => r * cols + c;
  static int nodeCol(int n) => n % cols;
  static int nodeRow(int n) => n ~/ cols;

  int other(Edge e, int n) => e.a == n ? e.b : e.a;

  static District districtFor(double mc, double mr) {
    final dx = mc - 2.5, dy = mr - 2.5;
    if (dx * dx + dy * dy <= 2.6) return District.downtown;
    if (mc >= cols - 1.6) return District.corniche;
    if (mc <= 1.6) return District.old;
    if (mr >= rows - 1.6) return District.market;
    if (mr <= 1.15 && mc > 1.6 && mc < cols - 1.6) return District.farm;
    return District.suburb;
  }

  static Surface _surfaceFor(District d, double r) {
    switch (d) {
      case District.farm:
        return r < 0.7 ? Surface.dirt : Surface.asphalt;
      case District.old:
        return r < 0.55 ? Surface.tile : Surface.asphalt;
      case District.market:
        return r < 0.4 ? Surface.tile : Surface.asphalt;
      case District.suburb:
        return r < 0.2 ? Surface.dirt : Surface.asphalt;
      default:
        return Surface.asphalt;
    }
  }

  bool _connected(List<List<int>> es) {
    final nbr = List.generate(cols * rows, (_) => <int>[]);
    for (final e in es) {
      nbr[e[0]].add(e[1]);
      nbr[e[1]].add(e[0]);
    }
    final seen = List<bool>.filled(cols * rows, false);
    final stack = <int>[0];
    seen[0] = true;
    int count = 1;
    while (stack.isNotEmpty) {
      final n = stack.removeLast();
      for (final m in nbr[n]) {
        if (!seen[m]) {
          seen[m] = true;
          count++;
          stack.add(m);
        }
      }
    }
    return count == cols * rows;
  }

  void _build() {
    final rnd = Random(2024); // نفس المدينة كل مرة
    var raw = <List<int>>[];
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (c + 1 < cols) raw.add([nodeId(c, r), nodeId(c + 1, r), 1]);
        if (r + 1 < rows) raw.add([nodeId(c, r), nodeId(c, r + 1), 2]);
      }
    }
    final deg = List<int>.filled(cols * rows, 0);
    for (final e in raw) {
      deg[e[0]]++;
      deg[e[1]]++;
    }
    final order = List<List<int>>.from(raw)..shuffle(rnd);
    int removed = 0;
    for (final e in order) {
      if (removed >= 6) break;
      if (deg[e[0]] >= 4 && deg[e[1]] >= 4) {
        final rest = raw.where((x) => !identical(x, e)).toList();
        if (_connected(rest)) {
          raw = rest;
          deg[e[0]]--;
          deg[e[1]]--;
          removed++;
        }
      }
    }
    final srnd = Random(77); // نوع الأسفلت/الترابي/البلاط (منفصل عشان شكل المدينة ميتغيرش)
    for (final e in raw) {
      final id = edges.length;
      final a = e[0], b = e[1], dir = e[2];
      final mc = (nodeCol(a) + nodeCol(b)) / 2.0;
      final mr = (nodeRow(a) + nodeRow(b)) / 2.0;
      edges.add(Edge(
        id: id,
        a: a,
        b: b,
        dir: dir,
        len: 28000.0 + 4000.0 * rnd.nextInt(7),
        amp: 0.2 + rnd.nextDouble() * 0.8,
        freq: 0.025 + rnd.nextDouble() * 0.03,
        phase: rnd.nextDouble() * 6.28,
        district: districtFor(mc, mr),
        surface: _surfaceFor(districtFor(mc, mr), srnd.nextDouble()),
        name: dir == 2 ? colStreetNames[nodeCol(a)] : rowStreetNames[nodeRow(a)],
      ));
      adj[a][dir] = id;
      adj[b][(dir + 2) % 4] = id;
    }
  }
}

/// المدينة الوحيدة في اللعبة
final CityMap theCity = CityMap();
