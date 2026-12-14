import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio.dart';
import 'economy.dart';
import 'game.dart';
import 'models.dart';
import 'painters.dart';
import 'voice.dart';

class GameScreen extends StatefulWidget {
  final Driver driver;
  final TukColor tuk;
  final int duration; // بالثواني، 0 = مفتوح من غير وقت
  final TukModel model;
  const GameScreen({super.key, required this.driver, required this.tuk, required this.duration, required this.model});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late Game game;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  bool left = false, right = false, gas = false, brake = false;
  double wheel = 0; // زاوية الدريكسيون (راديان، لحد ±2.2 زي دريكسيون حقيقي)
  bool wheelHeld = false;
  double _lastFingerAngle = 0;
  bool _lockClicked = false;
  static const double wheelLock = 2.2;
  bool horn = false, siren = false, clutch = false, reverse = false;
  bool refuelHeld = false;
  bool paused = false;
  bool showMap = false;
  bool saved = false;
  bool newRecord = false;
  bool _overSoundDone = false;
  int best = 0;
  int _lastSecond = 99;
  String? _radioToast;
  DateTime _radioUntil = DateTime.fromMillisecondsSinceEpoch(0);

  bool get open => widget.duration == 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _newGame();
    _ticker = createTicker(_onTick)..start();
    _loadBest();
    Sfx.i.beginGame();
  }

  void _newGame() {
    final g = Game(
      widget.driver,
      widget.tuk.color,
      startTime: widget.duration == 0 ? 120 : widget.duration.toDouble(),
      open: open,
      tukSprite: widget.model.sprite,
      speedK: widget.model.speed,
      accelK: widget.model.accel,
      handlingK: widget.model.handling,
      widthK: widget.model.width,
      modelId: widget.model.id,
      hasEngine: widget.model.tank > 0,
      tankLiters: widget.model.tank * (1 + 0.25 * Eco.i.level(widget.model.id, 'tank')),
      fuelMinutes: 8,
      condition: Eco.i.cond(widget.model.id),
      brakeK: 1 + 0.15 * Eco.i.level(widget.model.id, 'brakes'),
      armorK: 1 - 0.18 * Eco.i.level(widget.model.id, 'brakes'),
      tractionK: 1 + 0.06 * Eco.i.level(widget.model.id, 'tires'),
      suspK: 1 + 0.25 * Eco.i.level(widget.model.id, 'susp'),
      engineK: 1 + 0.08 * Eco.i.level(widget.model.id, 'engine'),
      cash: Eco.i.cash,
      fuelPrice: widget.model.tank > 0 ? widget.model.fullCost / widget.model.tank : 12,
      accessories: Eco.i.on(widget.model.id),
    );
    g.onWallet = _persistWallet;
    g.onCrash = () {
      HapticFeedback.heavyImpact();
      Sfx.i.crash();
    };
    g.onScore = () {
      HapticFeedback.lightImpact();
      Sfx.i.cash();
    };
    g.onPickup = () {
      HapticFeedback.lightImpact();
      Sfx.i.pickup();
    };
    g.onNearMiss = () {
      HapticFeedback.selectionClick();
    };
    g.onHorn = () {
      Sfx.i.horn();
    };
    g.onTurn = () {
      HapticFeedback.selectionClick();
    };
    g.onTrafficHorn = (int kind) {
      Sfx.i.trafficHorn(kind);
    };
    g.onSpeak = (String text, bool driver, bool female) {
      if (Sfx.i.soundOn) Voice.i.speak(text, driver: driver, female: female);
    };
    game = g;
    saved = false;
    newRecord = false;
    _overSoundDone = false;
    _lastSecond = 99;
  }

  DateTime _lastWalletSave = DateTime.fromMillisecondsSinceEpoch(0);

  void _persistWallet({bool force = false}) {
    Eco.i.cash = game.cash;
    Eco.i.condition[widget.model.id] = game.condition;
    final now = DateTime.now();
    if (force || now.difference(_lastWalletSave).inMilliseconds > 1500) {
      _lastWalletSave = now;
      Eco.i.save();
    }
  }

  Future<void> _loadBest() async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() => best = sp.getInt('best') ?? 0);
    } catch (_) {}
  }

  Future<void> _saveBest() async {
    newRecord = game.money > best;
    if (newRecord) best = game.money;
    try {
      final sp = await SharedPreferences.getInstance();
      final old = sp.getInt('best') ?? 0;
      if (game.money > old) await sp.setInt('best', game.money);
    } catch (_) {}
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1000000.0;
    _last = elapsed;
    if (!wheelHeld) {
      // رجوع الدريكسيون للنص بنعومة، وأسرع مع السرعة
      final spf = (game.speed.abs() / game.maxSpeed).clamp(0.0, 1.0).toDouble();
      wheel *= (1 - math.min(1.0, dt * (4.5 + 5.0 * spf)));
      if (wheel.abs() < 0.01) wheel = 0;
    }
    if (!paused && !showMap) {
      game.update(
        dt,
        steerAxis: _wheelAxis(),
        left: left,
        right: right,
        gas: gas,
        brake: brake,
        horn: horn,
        siren: siren,
        reverse: reverse,
        clutch: clutch,
      );
    }
    final sec = game.time.ceil();
    if (!open && !paused && !game.over && sec <= 10 && sec != _lastSecond) {
      Sfx.i.tick();
    }
    _lastSecond = sec;

    Sfx.i.update(
      rpm: game.rpm,
      speed: game.speed.abs() / game.maxSpeed,
      gas: gas,
      braking: brake && game.speed.abs() > game.maxSpeed * 0.45,
      siren: siren,
      reversing: game.reversing,
      active: !paused && !showMap && !game.over,
    );

    if (refuelHeld && !paused && !game.over) game.refuelStep(dt);
    if (game.over && !saved) {
      saved = true;
      _saveBest();
      _persistWallet(force: true);
    }
    if (game.over && !_overSoundDone) {
      _overSoundDone = true;
      Sfx.i.gameOver();
    }
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Sfx.i.resumeAudio();
    } else {
      paused = true;
      Sfx.i.suspend();
      Voice.i.stop();
    }
  }

  @override
  void dispose() {
    _persistWallet(force: true);
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    Sfx.i.endGame();
    Voice.i.stop();
    super.dispose();
  }

  void _restart() {
    Sfx.i.click();
    setState(() {
      _newGame();
      paused = false;
      showMap = false;
      left = right = gas = brake = horn = siren = clutch = reverse = refuelHeld = false;
      wheel = 0;
      wheelHeld = false;
    });
  }

  Future<void> _exitToMenu() async {
    Sfx.i.click();
    if (game.money > 0) await _saveBest();
    if (mounted) Navigator.pop(context);
  }

  /// زراير لفّ كبيرة بتظهر لما المفرق يقرّب
  List<Widget> _turnButtons() {
    final j = game.nextJunction;
    if (j == null) return const [];
    final dist = (j.zJ - game.playerZ) / 100;
    if (dist > 70 || dist < -5) return const [];
    final out = <Widget>[];
    final top = MediaQuery.of(context).size.height * 0.40;
    Widget btn(int side) {
      final on = game.pendingTurn == side;
      final hint = game.guideSide == side;
      return GestureDetector(
        onTap: () {
          Sfx.i.click();
          setState(() => game.requestTurn(on ? 0 : side));
        },
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? const Color(0xE600E676) : const Color(0xAA101820),
            border: Border.all(color: hint ? const Color(0xFF29B6F6) : Colors.white70, width: hint ? 4 : 2),
          ),
          child: Icon(side < 0 ? Icons.turn_left : Icons.turn_right, color: Colors.white, size: 46),
        ),
      );
    }
    if (j.avail.contains(-1) && j.plannedSide != -1) {
      out.add(Positioned(left: 14, top: top, child: btn(-1)));
    }
    if (j.avail.contains(1) && j.plannedSide != 1) {
      out.add(Positioned(right: 14, top: top, child: btn(1)));
    }
    return out;
  }

  /// دريكسيون: لفّه بإصبعك (الجزء الأصفر فوق بيتبع صباعك)
  /// الدريكسيون -> توجيه (-1..1): ناعم في النص وقوي في الآخر
  double _wheelAxis() {
    final v = (wheel / 2.0).clamp(-1.0, 1.0).toDouble();
    return v.sign * math.pow(v.abs(), 1.25).toDouble();
  }

  double _fingerAngle(Offset local, double size) {
    final p = local - Offset(size / 2, size / 2);
    return math.atan2(p.dx, -p.dy);
  }

  Widget _wheelWidget(double size) {
    return GestureDetector(
      onPanStart: (d) {
        wheelHeld = true;
        _lastFingerAngle = _fingerAngle(d.localPosition, size);
      },
      onPanEnd: (d) => wheelHeld = false,
      onPanCancel: () => wheelHeld = false,
      onPanUpdate: (d) {
        final p = d.localPosition - Offset(size / 2, size / 2);
        if (p.distance < 10) return;
        final a = _fingerAngle(d.localPosition, size);
        var delta = a - _lastFingerAngle;
        while (delta > math.pi) {
          delta -= 2 * math.pi;
        }
        while (delta < -math.pi) {
          delta += 2 * math.pi;
        }
        _lastFingerAngle = a;
        // لفّة نسبية: الدريكسيون بيمشي مع صباعك من غير ما يقفز
        wheel = (wheel + delta).clamp(-wheelLock, wheelLock).toDouble();
        if (wheel.abs() >= wheelLock - 0.01) {
          if (!_lockClicked) {
            _lockClicked = true;
            HapticFeedback.selectionClick();
          }
        } else if (wheel.abs() < wheelLock - 0.4) {
          _lockClicked = false;
        }
      },
      child: SizedBox(
        width: size,
        height: size,
        child: Transform.rotate(
          angle: wheel,
          child: CustomPaint(painter: _WheelPainter()),
        ),
      ),
    );
  }

  void _openMap() {
    Sfx.i.click();
    Voice.i.stop();
    setState(() {
      showMap = true;
      left = right = gas = brake = horn = siren = clutch = false;
    });
  }

  /// دايرة تقدّم ركوب / نزول الراكب
  Widget _boardRing() {
    final g = game;
    final t = g.target;
    final pickup = t == null ? true : t.pickup;
    final n = pickup ? (t?.group ?? 1) : g.tripGroup;
    final label = pickup
        ? (n > 1 ? '$n ركاب بيركبوا' : 'الزبون بيركب')
        : (n > 1 ? '$n ركاب بينزلوا' : 'الزبون بينزل');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xDD101820),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: pickup ? const Color(0xFF00E676) : const Color(0xFFFF5252), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: CircularProgressIndicator(
              value: g.boardP.clamp(0.0, 1.0).toDouble(),
              strokeWidth: 5,
              color: pickup ? const Color(0xFF00E676) : const Color(0xFFFF5252),
              backgroundColor: Colors.white24,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
              const Text('خليك واقف.. (الكلاكس بيستعجله)', style: TextStyle(color: Colors.white70, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text, {Color color = Colors.white}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
        ],
      ),
    );
  }

  /// زرار بيفضل شغال طول ما إصبعك عليه
  Widget _hold(IconData icon, String label, Color color, double size, ValueChanged<bool> set) {
    return Listener(
      onPointerDown: (_) => set(true),
      onPointerUp: (_) => set(false),
      onPointerCancel: (_) => set(false),
      child: _face(icon, label, color, size, false),
    );
  }

  Widget _face(IconData icon, String label, Color color, double size, bool active) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: active ? Colors.white.withAlpha(200) : color.withAlpha(150),
        shape: BoxShape.circle,
        border: Border.all(color: active ? color : Colors.white70, width: 3),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: size * 0.42, color: active ? color : Colors.white),
          if (label.isNotEmpty)
            Text(label,
                style: TextStyle(
                    fontSize: size * 0.17,
                    fontWeight: FontWeight.bold,
                    color: active ? Colors.black87 : Colors.white)),
        ],
      ),
    );
  }

  Widget _panel(String title, List<Widget> children) {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        alignment: Alignment.center,
        child: Container(
          width: 300,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF263238),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.amber, width: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.amber)),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  /// سهم الاتجاه (يمين / شمال / قدام)
  Widget _guide() {
    final g = game;
    if (g.target == null) return const SizedBox.shrink();
    IconData icon;
    String label;
    if (g.guideAhead) {
      icon = Icons.arrow_upward;
      label = g.hasPassenger ? 'الوجهة قدامك' : 'الزبون قدامك';
    } else if (g.guideSide < 0) {
      icon = Icons.turn_left;
      label = 'شمال';
    } else if (g.guideSide > 0) {
      icon = Icons.turn_right;
      label = 'يمين';
    } else {
      icon = Icons.arrow_upward;
      label = 'كمّل مستقيم';
    }
    final urgent = !g.guideAhead && g.guideDist < 130;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: urgent ? const Color(0xE6F9A825) : const Color(0xB0000000),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: urgent ? 40 : 30, color: urgent ? Colors.black : Colors.white),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      color: urgent ? Colors.black : Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
              Text(
                g.guideAhead ? '${g.guideDist.round()} م' : 'المفرق بعد ${g.guideDist.round()} م',
                style: TextStyle(color: urgent ? Colors.black87 : Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _speech() {
    final g = game;
    final t = g.speechText;
    if (t == null) return const SizedBox.shrink();
    final drv = g.speechDriver;
    final who = drv ? (widget.driver.female ? '👩 ${driverName(widget.driver)}' : '🧔 ${driverName(widget.driver)}') : (g.paxFemale ? '👩 الراكبة' : '🧍 الراكب');
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: drv ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 290),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: drv ? const Color(0xE6FFF3C4) : const Color(0xE6E3F2FD),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: drv ? Colors.amber : Colors.lightBlue, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(who, style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.bold)),
              Text(t, style: const TextStyle(fontSize: 18, color: Colors.black87, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final k = (width / 400).clamp(0.75, 1.1).toDouble();
    final g = game;
    final m = g.targetDistM.round();
    final radioShown = DateTime.now().isBefore(_radioUntil) && _radioToast != null;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: GamePainter(g))),

          // الشريط العلوي
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _chip(open ? Icons.all_inclusive : Icons.timer, open ? 'مفتوح' : '${g.time.ceil()}',
                          color: (!open && g.time < 10) ? Colors.redAccent : Colors.white),
                      const SizedBox(width: 8),
                      _chip(Icons.payments, '${g.money} جنيه', color: Colors.amberAccent),
                      const SizedBox(width: 8),
                      _chip(Icons.person, '${g.trips}'),
                      const Spacer(),
                      IconButton(
                        onPressed: () {
                          Sfx.i.click();
                          Voice.i.stop();
                          setState(() => paused = true);
                        },
                        icon: const Icon(Icons.pause_circle_filled, size: 38, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (g.hasEngine)
                        _chip(Icons.local_gas_station, '${(g.fuelFrac * 100).round()}%',
                            color: g.fuelFrac < 0.15 ? Colors.redAccent : (g.fuelFrac < 0.3 ? Colors.orangeAccent : Colors.lightGreenAccent)),
                      if (g.hasEngine) const SizedBox(width: 8),
                      _chip(Icons.build, '${g.condition.round()}%',
                          color: g.condition < 35 ? Colors.redAccent : (g.condition < 70 ? Colors.orangeAccent : Colors.white)),
                      const SizedBox(width: 8),
                      _chip(Icons.account_balance_wallet, '${g.cash}', color: Colors.lightBlueAccent),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: g.hasPassenger ? const Color(0xCCD32F2F) : const Color(0xCC2E7D32),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      g.hasPassenger
                          ? '🏁 وصّل ${g.tripGroup > 1 ? "الركاب" : "الزبون"} لـ ${g.target?.street ?? ""} — $m متر'
                          : '🧍 زبون ${(g.target?.group ?? 1) > 1 ? "(${g.target?.group} ركاب) " : ""}في ${g.target?.street ?? ""} — $m متر',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: _openMap,
                        child: SizedBox(
                          width: 104,
                          height: 104,
                          child: Stack(
                            children: [
                              Positioned.fill(child: CustomPaint(painter: MiniMapPainter(g))),
                              const Positioned(
                                right: 6,
                                bottom: 4,
                                child: Icon(Icons.open_in_full, size: 14, color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (g.guideOn) _guide(),
                      const Spacer(),
                      Column(
                        children: [
                          SizedBox(
                            width: 66,
                            height: 66,
                            child: CustomPaint(painter: SpeedoPainter(g.speed.abs() / g.maxSpeed, '${g.kmh.round()}')),
                          ),
                          if (g.reversing)
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                              child: const Text('رجوع', style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                        ],
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12)),
                        child: Text('📍 ${g.streetName} • ${districtName(g.currentDistrict)}',
                            style: const TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                    ),
                  ),
                  if (g.boardP > 0.001 || g.boardingNow)
                    Padding(padding: const EdgeInsets.only(top: 8), child: Center(child: _boardRing()))
                  else if (g.stopHint)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(color: const Color(0xE6F9A825), borderRadius: BorderRadius.circular(14)),
                          child: Text(
                            g.hasPassenger ? '🛑 فرمل! وقّف عند العلامة الحمرا' : '🛑 فرمل! وقّف جنب الزبون',
                            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                      ),
                    ),
                  if (radioShown)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(14)),
                          child: Text('📻 $_radioToast', style: const TextStyle(color: Colors.white, fontSize: 15)),
                        ),
                      ),
                    ),
                  _speech(),
                  if (g.message != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(16)),
                          child: Text(g.message!,
                              style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 20)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // أزرار التحكم
          Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                Positioned(
                  left: 10,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Sfx.i.click();
                              setState(() => reverse = !reverse);
                            },
                            child: _face(Icons.settings_backup_restore, 'رجوع', Colors.purple, 54 * k, reverse),
                          ),
                          SizedBox(width: 8 * k),
                          GestureDetector(
                            onTap: () {
                              final name = Sfx.i.nextStation();
                              setState(() {
                                _radioToast = name;
                                _radioUntil = DateTime.now().add(const Duration(seconds: 2));
                              });
                            },
                            child: _face(Icons.radio, 'راديو', Colors.teal, 54 * k, false),
                          ),
                          SizedBox(width: 8 * k),
                          _hold(Icons.compress, 'دبرياج', Colors.deepOrange, 60 * k, (v) => clutch = v),
                        ],
                      ),
                      SizedBox(height: 8 * k),
                      _wheelWidget(168 * k),
                    ],
                  ),
                ),
                Positioned(
                  right: 10,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        children: [
                          _hold(Icons.campaign, 'كلاكس', Colors.orange, 54 * k, (v) => horn = v),
                          SizedBox(width: 8 * k),
                          _hold(Icons.notifications_active, 'سرينة', Colors.redAccent, 54 * k, (v) => siren = v),
                        ],
                      ),
                      SizedBox(height: 8 * k),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _hold(Icons.stop, 'فرامل', Colors.red, 66 * k, (v) => brake = v),
                          SizedBox(width: 8 * k),
                          _hold(Icons.keyboard_double_arrow_up, 'بنزين', Colors.green, 88 * k, (v) => gas = v),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (!showMap && !paused && !game.over && game.guideOn && game.nextJunction != null && game.speed > 0) ..._turnButtons(),

          // محطة بنزين
          if (!showMap && !paused && !game.over && game.stationNear != null)
            Positioned(
              left: 12,
              bottom: 210 * k,
              child: game.canRefuel
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _chip(Icons.payments, '${game.fuelPrice.toStringAsFixed(1)} ج / لتر', color: Colors.amberAccent),
                        const SizedBox(height: 6),
                        _hold(Icons.local_gas_station, game.refueling ? 'بتعبّي...' : 'اضغط للتعبئة', Colors.amber, 84 * k, (v) => refuelHeld = v),
                      ],
                    )
                  : (game.fuel >= game.tankCap - 0.05
                      ? _chip(Icons.check_circle, 'التانك مليان', color: Colors.lightGreenAccent)
                      : _chip(Icons.local_gas_station, 'وقّف جنب المحطة عشان تعبّي', color: Colors.amberAccent)),
            ),
          if (!showMap && !paused && !game.over && game.engineDead)
            _panel('⛽ البنزين خلص!', [
              const Text('العربية وقفت في نص الطريق.', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () {
                  Sfx.i.click();
                  setState(() => game.emergencyFuel());
                },
                child: const Text('اطلب بنزين طوارئ (90 جنيه)'),
              ),
              const SizedBox(height: 8),
              Text('محفظتك: ${game.cash} جنيه', style: const TextStyle(color: Colors.lightBlueAccent)),
            ]),
          if (!showMap && !paused && !game.over && game.repairHint > 0)
            Positioned(
              top: 150,
              left: 0,
              right: 0,
              child: Center(child: _chip(Icons.build, 'المركبة محتاجة تصليح من الورشة', color: Colors.orangeAccent)),
            ),

          if (showMap)
            Positioned.fill(
              child: Container(
                color: const Color(0xF2080E1A),
                child: SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 8, 0),
                        child: Row(
                          children: [
                            const Text('🗺 خريطة المدينة',
                                style: TextStyle(color: Colors.amber, fontSize: 22, fontWeight: FontWeight.bold)),
                            const Spacer(),
                            IconButton(
                              onPressed: () {
                                Sfx.i.click();
                                Sfx.i.resumeAudio();
                                setState(() => showMap = false);
                              },
                              icon: const Icon(Icons.close, color: Colors.white, size: 30),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: CustomPaint(size: Size.infinite, painter: FullMapPainter(g)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          alignment: WrapAlignment.center,
                          children: const [
                            Text('⚪ إنت', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            Text('🟢 الزبون', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            Text('🔴 الوجهة', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            Text('🔵 طريق الـ GPS', style: TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (paused)
            _panel('إيقاف مؤقت', [
              FilledButton(
                onPressed: () {
                  Sfx.i.click();
                  Sfx.i.resumeAudio();
                  setState(() => paused = false);
                },
                child: const Text('كمّل'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Sfx.i.click();
                  setState(() => game.guideOn = !game.guideOn);
                },
                child: Text(game.guideOn ? '🧭 أسهم المساعدة: شغّالة' : '🚗 قيادة حرة (زي GTA): أسهم المساعدة مقفولة'),
              ),
              if (!open) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () {
                    Sfx.i.click();
                    setState(() => game.addTime(30));
                  },
                  child: const Text('⏱ زوّد الوقت +30 ثانية'),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Sfx.i.click();
                  setState(() {
                    paused = false;
                    showMap = true;
                  });
                },
                child: const Text('🗺 الخريطة'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: _restart, child: const Text('ابدأ من الأول')),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: _exitToMenu, child: Text(open ? 'إنهاء الجولة' : 'القائمة')),
            ]),

          if (g.over)
            _panel('خلص الوقت!', [
              Text('💰 ${g.money} جنيه', style: const TextStyle(fontSize: 24, color: Colors.white)),
              const SizedBox(height: 6),
              Text('🧍 ${g.trips} مشوار  •  🎯 ${g.nearMisses} قفلة  •  🚶 ${g.pedHits} دهس',
                  style: const TextStyle(fontSize: 16, color: Colors.white70)),
              const SizedBox(height: 6),
              Text(newRecord ? '🏆 رقم قياسي جديد!' : 'أحسن رقم: $best جنيه',
                  style: const TextStyle(fontSize: 16, color: Colors.amberAccent)),
              const SizedBox(height: 16),
              FilledButton(onPressed: _restart, child: const Text('العب تاني')),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: _exitToMenu, child: const Text('القائمة')),
            ]),
        ],
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 3;
    final rim = r * 0.17; // سمك الإطار

    // ظل وقاعدة شفافة
    canvas.drawCircle(c + Offset(0, r * 0.05), r, Paint()..color = const Color(0x55000000));
    canvas.drawCircle(c, r - 1, Paint()..color = const Color(0x2A000000));

    // الإطار المطاط (تدرّج 3D)
    final rimRect = Rect.fromCircle(center: c, radius: r - rim / 2);
    canvas.drawCircle(
      c,
      r - rim / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rim
        ..shader = const SweepGradient(
          colors: [Color(0xFF3A3F44), Color(0xFF14181B), Color(0xFF4A5056), Color(0xFF14181B), Color(0xFF3A3F44)],
          stops: [0.0, 0.25, 0.5, 0.75, 1.0],
        ).createShader(rimRect),
    );
    // لمعة برة وجوه
    canvas.drawCircle(
      c,
      r - 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0x66FFFFFF),
    );
    canvas.drawCircle(
      c,
      r - rim + 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0x44000000),
    );
    // خطوط مسكة (grip) حوالين الإطار
    final grip = Paint()
      ..color = const Color(0x40FFFFFF)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 36; i++) {
      final a = i * math.pi * 2 / 36;
      final p1 = c + Offset(math.sin(a), -math.cos(a)) * (r - rim * 0.78);
      final p2 = c + Offset(math.sin(a), -math.cos(a)) * (r - rim * 0.22);
      canvas.drawLine(p1, p2, grip);
    }

    // الدراعات التلاتة (معدن)
    final spokeShade = Paint()
      ..color = const Color(0xFF263238)
      ..strokeWidth = r * 0.17
      ..strokeCap = StrokeCap.round;
    final spokeLight = Paint()
      ..color = const Color(0xFF78909C)
      ..strokeWidth = r * 0.07
      ..strokeCap = StrokeCap.round;
    for (final ang in const [math.pi / 2, math.pi * 1.5 - 0.0, math.pi]) {
      // يمين (90°) وشمال (270°) وتحت (180°)
      final d = Offset(math.sin(ang), -math.cos(ang));
      final end = c + d * (r - rim * 0.9);
      canvas.drawLine(c, end, spokeShade);
      canvas.drawLine(c + d * r * 0.1, end - d * r * 0.04, spokeLight);
    }

    // المركز (الكلاكس)
    canvas.drawCircle(c, r * 0.27, Paint()..color = const Color(0xFF1C2226));
    canvas.drawCircle(
      c,
      r * 0.24,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFFFFE082), Color(0xFFFFA000), Color(0xFFB26A00)],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.24)),
    );
    canvas.drawCircle(
      c,
      r * 0.24,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0x66FFFFFF),
    );

    // علامة المنتصف (فوق) - شريط أحمر باين
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(c.dx, c.dy - r + rim / 2), width: r * 0.09, height: rim * 0.95),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFFF3D00),
    );
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => false;
}
