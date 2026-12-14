import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'audio.dart';
import 'economy.dart';
import 'models.dart';
import 'painters.dart';

/// الورشة والمحل: قطع غيار + تصليح + إكسسوارات للمركبة اللي اخترتها
class ShopScreen extends StatefulWidget {
  final TukModel model;
  final Driver driver;
  final Color color;
  const ShopScreen({super.key, required this.model, required this.driver, required this.color});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> yaw = ValueNotifier(0);
  late final Ticker _ticker;
  String? _toast;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) {
      yaw.value = 18 * math.sin(e.inMilliseconds / 1000.0 * 0.8);
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _done(String msg) async {
    await Eco.i.save();
    if (!mounted) return;
    setState(() => _toast = msg);
  }

  String get _id => widget.model.id;
  bool get _hasEngine => widget.model.tank > 0;

  Widget _partCard(PartDef p) {
    final lv = Eco.i.level(_id, p.id);
    final maxed = lv >= p.maxLevel;
    final price = maxed ? 0 : p.prices[lv];
    final can = !maxed && Eco.i.cash >= price;
    return Card(
      color: const Color(0xFF263238),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Text(p.icon, style: const TextStyle(fontSize: 30)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(p.desc, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  const SizedBox(height: 4),
                  Row(children: [
                    for (int i = 0; i < p.maxLevel; i++)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(i < lv ? Icons.circle : Icons.circle_outlined, size: 12, color: Colors.amber),
                      ),
                  ]),
                ],
              ),
            ),
            FilledButton(
              onPressed: can
                  ? () {
                      Sfx.i.click();
                      Eco.i.buyPart(_id, p);
                      _done('تم تركيب ${p.name} ✔');
                    }
                  : null,
              child: Text(maxed ? 'أقصى مستوى' : '$price ج'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _partsTab() {
    final cond = Eco.i.cond(_id);
    final cost = Eco.i.repairCost(_id);
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        Card(
          color: const Color(0xFF263238),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                const Text('🛠️', style: TextStyle(fontSize: 30)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('حالة المركبة ${cond.round()}%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (cond / 100).clamp(0.0, 1.0).toDouble(),
                          minHeight: 8,
                          color: cond < 35 ? Colors.redAccent : (cond < 70 ? Colors.orangeAccent : Colors.lightGreenAccent),
                          backgroundColor: Colors.white12,
                        ),
                      ),
                      const Text('الخبطات بتقلل الحالة والسرعة والتحكم', style: TextStyle(fontSize: 12, color: Colors.white70)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: cost > 0 && Eco.i.cash >= cost
                      ? () {
                          Sfx.i.click();
                          Eco.i.repair(_id);
                          _done('تم التصليح ✔');
                        }
                      : null,
                  child: Text(cost <= 0 ? 'سليمة' : 'صلّح $cost ج'),
                ),
              ],
            ),
          ),
        ),
        for (final p in partDefs)
          if (_hasEngine || (p.id != 'engine' && p.id != 'tank')) _partCard(p),
      ],
    );
  }

  Widget _accTab() {
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        for (final a in accDefs)
          Card(
            color: const Color(0xFF263238),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Text(a.icon, style: const TextStyle(fontSize: 30)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(a.desc, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                      ],
                    ),
                  ),
                  if (!Eco.i.has(a.id))
                    FilledButton(
                      onPressed: Eco.i.cash >= a.price
                          ? () {
                              Sfx.i.click();
                              Eco.i.buyAcc(a);
                              Eco.i.toggleAcc(_id, a.id); // بيتركّب على طول
                              _done('اشتريت ${a.name} وركّبتها ✔');
                            }
                          : null,
                      child: Text('${a.price} ج'),
                    )
                  else
                    Switch(
                      value: Eco.i.isOn(_id, a.id),
                      onChanged: (_) {
                        Sfx.i.click();
                        Eco.i.toggleAcc(_id, a.id);
                        _done(Eco.i.isOn(_id, a.id) ? 'اتركّبت ✔' : 'اتشالت');
                      },
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFF12202B),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1B2D3B),
          title: Text('🔧 الورشة • ${tukName(widget.model)}'),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('💵 ${Eco.i.cash} ج', style: const TextStyle(fontSize: 18, color: Colors.amberAccent, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
          bottom: const TabBar(
            tabs: [Tab(text: 'قطع الغيار والتصليح'), Tab(text: 'الإكسسوارات')],
          ),
        ),
        body: Column(
          children: [
            SizedBox(
              height: 190,
              width: double.infinity,
              child: CustomPaint(
                painter: TukPreviewPainter(widget.driver, widget.color, yaw, widget.model.sprite, widget.model.width,
                    Eco.i.on(_id).toSet(), 0),
              ),
            ),
            if (_toast != null) Text(_toast!, style: const TextStyle(color: Colors.lightGreenAccent)),
            Expanded(child: TabBarView(children: [_partsTab(), _accTab()])),
          ],
        ),
      ),
    );
  }
}
