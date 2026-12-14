import 'package:shared_preferences/shared_preferences.dart';

/// قطعة غيار / تحسين للمركبة
class PartDef {
  final String id, name, desc, icon;
  final List<int> prices; // سعر كل مستوى
  const PartDef(this.id, this.name, this.icon, this.desc, this.prices);
  int get maxLevel => prices.length;
}

const List<PartDef> partDefs = [
  PartDef('engine', 'محرك أقوى', '🔩', '+8% سرعة قصوى وتسارع لكل مستوى', [400, 900, 1800]),
  PartDef('tires', 'كاوتش جديد', '🛞', 'تحكم وتماسك أحسن (خصوصاً في الترابي)', [250, 600, 1200]),
  PartDef('brakes', 'فرامل أقوى', '🛑', 'وقوف أسرع وضرر أقل في الخبطات', [250, 600, 1200]),
  PartDef('tank', 'تانك أكبر', '⛽', '+25% بنزين لكل مستوى', [300, 700, 1400]),
  PartDef('susp', 'مساعدين', '🔧', 'بتمتص مطبات الطرق الترابية والبلاط', [300, 700, 1300]),
];

/// إكسسوار بيتركّب على أي مركبة
class AccDef {
  final String id, name, icon, desc;
  final int price;
  const AccDef(this.id, this.name, this.icon, this.desc, this.price);
}

const List<AccDef> accDefs = [
  AccDef('eye', 'عين حسد وخرزة زرقا', '🧿', 'بتتعلّق قدام وتحميك من الحسد', 80),
  AccDef('flag', 'علم مصر', '🇪🇬', 'علم بيرفرف على أنتينا', 120),
  AccDef('sticker', 'ملصق "ماشي بالبركة"', '🏷️', 'ملصق على ضهر المركبة', 150),
  AccDef('lights', 'زينة لمبات ملونة', '✨', 'لمبات بتلمع حوالين المركبة', 300),
  AccDef('neon', 'نيون تحت المركبة', '💜', 'إضاءة نيون على الأرض', 350),
  AccDef('spoiler', 'جناح خلفي', '🏁', 'جناح رياضي فوق', 400),
  AccDef('siren', 'لمبة سقف دوّارة', '🚨', 'لمبة زرقا وحمرا', 450),
];

/// كل اللي اتحفظ للاعب: فلوسه وقطع الغيار والإكسسوارات وحالة كل مركبة
class Eco {
  static final Eco i = Eco._();
  Eco._();

  int cash = 0;
  final Set<String> owned = {}; // إكسسوارات مشتراة
  final Map<String, Set<String>> equipped = {}; // مركّب إيه على كل موديل
  final Map<String, Map<String, int>> parts = {}; // مستوى كل قطعة لكل موديل
  final Map<String, double> condition = {}; // حالة المركبة 0..100
  bool loaded = false;

  Future<void> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      cash = sp.getInt('cash') ?? 0;
      owned
        ..clear()
        ..addAll(sp.getStringList('owned') ?? const <String>[]);
      equipped.clear();
      parts.clear();
      condition.clear();
      for (final k in sp.getKeys()) {
        if (k.startsWith('eq_')) {
          equipped[k.substring(3)] = (sp.getStringList(k) ?? const <String>[]).toSet();
        } else if (k.startsWith('up_')) {
          final m = <String, int>{};
          for (final e in sp.getStringList(k) ?? const <String>[]) {
            final i = e.indexOf('=');
            if (i > 0) m[e.substring(0, i)] = int.tryParse(e.substring(i + 1)) ?? 0;
          }
          parts[k.substring(3)] = m;
        } else if (k.startsWith('cond_')) {
          condition[k.substring(5)] = (sp.getInt(k) ?? 100).toDouble();
        }
      }
    } catch (_) {}
    loaded = true;
  }

  Future<void> save() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setInt('cash', cash);
      await sp.setStringList('owned', owned.toList());
      for (final e in equipped.entries) {
        await sp.setStringList('eq_${e.key}', e.value.toList());
      }
      for (final e in parts.entries) {
        await sp.setStringList('up_${e.key}', [for (final p in e.value.entries) '${p.key}=${p.value}']);
      }
      for (final e in condition.entries) {
        await sp.setInt('cond_${e.key}', e.value.round());
      }
    } catch (_) {}
  }

  // ---- فلوس
  void add(int v) {
    cash += v;
    if (cash < 0) cash = 0;
  }

  bool spend(int v) {
    if (v > cash) return false;
    cash -= v;
    return true;
  }

  // ---- قطع الغيار
  int level(String model, String part) => parts[model]?[part] ?? 0;

  /// بيشتري المستوى الجاي. بيرجع true لو تم
  bool buyPart(String model, PartDef p) {
    final lv = level(model, p.id);
    if (lv >= p.maxLevel) return false;
    if (!spend(p.prices[lv])) return false;
    (parts[model] ??= {})[p.id] = lv + 1;
    return true;
  }

  // ---- الحالة والتصليح
  double cond(String model) => condition[model] ?? 100.0;

  void damage(String model, double amount) {
    condition[model] = (cond(model) - amount).clamp(0.0, 100.0).toDouble();
  }

  int repairCost(String model) => ((100 - cond(model)) * 2.2).round();

  bool repair(String model) {
    final c = repairCost(model);
    if (c <= 0) return false;
    if (!spend(c)) return false;
    condition[model] = 100.0;
    return true;
  }

  // ---- إكسسوارات
  bool has(String acc) => owned.contains(acc);
  bool isOn(String model, String acc) => equipped[model]?.contains(acc) ?? false;
  Set<String> on(String model) => equipped[model] ?? const <String>{};

  bool buyAcc(AccDef a) {
    if (owned.contains(a.id)) return false;
    if (!spend(a.price)) return false;
    owned.add(a.id);
    return true;
  }

  void toggleAcc(String model, String acc) {
    final s = equipped.putIfAbsent(model, () => <String>{});
    if (!s.remove(acc)) s.add(acc);
  }
}
