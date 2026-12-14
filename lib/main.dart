import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio.dart';
import 'economy.dart';
import 'game_screen.dart';
import 'models.dart';
import 'painters.dart';
import 'sprites.dart';
import 'shop_screen.dart';
import 'update.dart';
import 'voice.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const TukTukApp());
}

class TukTukApp extends StatelessWidget {
  const TukTukApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'كريزي توكتوك',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFFFB300),
        brightness: Brightness.dark,
      ),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Splash(),
    );
  }
}

/// شاشة التحميل: بتحمّل الصور 3D والأصوات
class Splash extends StatefulWidget {
  const Splash({super.key});

  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  String? error;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      await Sfx.i.init();
      await Voice.i.init();
      await Sprites.load();
      Sfx.i.startMusic();
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MenuScreen()));
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A237E), Color(0xFF4A148C)],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🛺', style: TextStyle(fontSize: 72)),
              const SizedBox(height: 8),
              const Text('كريزي توكتوك',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: Colors.amber)),
              const SizedBox(height: 24),
              if (error == null)
                const CircularProgressIndicator()
              else
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('حصلت مشكلة في التحميل:\n$error', textAlign: TextAlign.center),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

const List<List<Object>> _durations = [
  [120, 'دقيقتين'],
  [300, '5 دقايق'],
  [900, '15 دقيقة'],
  [1200, '20 دقيقة'],
  [1800, '30 دقيقة'],
  [3600, 'ساعة'],
  [7200, 'ساعتين'],
  [0, 'مفتوح ∞'],
];

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with SingleTickerProviderStateMixin {
  int driverIdx = 0;
  int colorIdx = 0;
  int modelIdx = 0;
  int best = 0;
  int duration = 120;

  final ValueNotifier<double> yaw = ValueNotifier<double>(0);
  late final Ticker _ticker;
  bool _drag = false;
  DateTime _resumeAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _load();
    UpdateService.i.addListener(_onUpdate);
    UpdateService.i.autoCheck();
    _ticker = createTicker((elapsed) {
      if (_drag || DateTime.now().isBefore(_resumeAt)) return;
      yaw.value = 22 * math.sin(elapsed.inMilliseconds / 1000.0 * 0.9);
    })..start();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    UpdateService.i.removeListener(_onUpdate);
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _rename(String title, String key, String current) async {
    final ctl = TextEditingController(text: current);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctl,
          autofocus: true,
          maxLength: 18,
          textDirection: TextDirection.rtl,
          decoration: const InputDecoration(hintText: 'اكتب الاسم اللي تحبه'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('الاسم الأصلي')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('حفظ')),
        ],
      ),
    );
    if (res == null) return;
    await setCustomName(key, res);
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    await loadCustomNames();
    await Eco.i.load();
    try {
      final sp = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        driverIdx = (sp.getInt('driver') ?? 0).clamp(0, drivers.length - 1).toInt();
        colorIdx = (sp.getInt('color') ?? 0).clamp(0, tukColors.length - 1).toInt();
        modelIdx = (sp.getInt('model') ?? 0).clamp(0, tukModels.length - 1).toInt();
        best = sp.getInt('best') ?? 0;
        duration = sp.getInt('duration') ?? 120;
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setInt('driver', driverIdx);
      await sp.setInt('color', colorIdx);
      await sp.setInt('model', modelIdx);
      await sp.setInt('duration', duration);
    } catch (_) {}
  }

  Future<void> _play() async {
    Sfx.i.click();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          driver: drivers[driverIdx],
          tuk: tukColors[colorIdx],
          duration: duration,
          model: tukModels[modelIdx],
        ),
      ),
    );
    _load();
  }

  Widget _stat(String label, double v, Color c) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(width: 70, child: Text(label, style: const TextStyle(fontSize: 13))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: v.clamp(0.0, 1.0).toDouble(),
                minHeight: 8,
                color: c,
                backgroundColor: Colors.white12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggle(IconData on, IconData off, bool value, String label, VoidCallback tap) {
    return GestureDetector(
      onTap: () {
        tap();
        setState(() {});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: value ? Colors.amber.withAlpha(60) : Colors.white10,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: value ? Colors.amber : Colors.white24),
        ),
        child: Column(
          children: [
            Icon(value ? on : off, size: 22, color: value ? Colors.amber : Colors.white54),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _updateCard() {
    final u = UpdateService.i;
    final busy = u.status == UpdateStatus.checking || u.status == UpdateStatus.downloading;
    String btn;
    IconData icon;
    VoidCallback? action;
    switch (u.status) {
      case UpdateStatus.available:
        btn = 'حدّث دلوقتي ${u.sizeText}';
        icon = Icons.system_update;
        action = () => u.downloadAndInstall();
        break;
      case UpdateStatus.ready:
        btn = 'تثبيت التحديث';
        icon = Icons.install_mobile;
        action = () => u.downloadAndInstall();
        break;
      case UpdateStatus.downloading:
        btn = 'بينزّل ${(u.progress * 100).round()}%';
        icon = Icons.downloading;
        action = null;
        break;
      case UpdateStatus.checking:
        btn = 'بندوّر...';
        icon = Icons.sync;
        action = null;
        break;
      default:
        btn = 'دوّر على تحديث';
        icon = Icons.refresh;
        action = () => u.check();
    }
    final ver = kBuildDate.isEmpty ? 'النسخة $kVersion' : 'النسخة $kVersion • بناء $kBuildDate';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: u.hasUpdate ? const Color(0x3300E676) : Colors.black26,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: u.hasUpdate ? const Color(0xFF00E676) : Colors.white12),
      ),
      child: Column(
        children: [
          Text(ver, style: const TextStyle(fontSize: 12, color: Colors.white60)),
          if (u.message.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(u.message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
          ],
          if (u.status == UpdateStatus.downloading) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: u.progress.clamp(0.0, 1.0).toDouble(), minHeight: 6),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: busy ? null : (action == null ? null : () {
                Sfx.i.click();
                action!();
              }),
              icon: Icon(icon),
              label: Text(btn),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = drivers[driverIdx];
    final tc = tukColors[colorIdx];

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A237E), Color(0xFF4A148C)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('كريزي توكتوك',
                    style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.amber)),
                const SizedBox(height: 2),
                const Text('وصّل الزباين في شوارع المدينة!',
                    style: TextStyle(fontSize: 15, color: Colors.white70)),
                GestureDetector(
                  onHorizontalDragStart: (_) => _drag = true,
                  onHorizontalDragUpdate: (u) {
                    yaw.value = (yaw.value + u.delta.dx * 0.35).clamp(-27.0, 27.0).toDouble();
                  },
                  onHorizontalDragEnd: (_) {
                    _drag = false;
                    _resumeAt = DateTime.now().add(const Duration(seconds: 2));
                  },
                  child: SizedBox(
                    height: 200,
                    width: double.infinity,
                    child: CustomPaint(painter: TukPreviewPainter(d, tc.color, yaw, tukModels[modelIdx].sprite, tukModels[modelIdx].width,
                      Eco.i.on(tukModels[modelIdx].id).toSet(), 0)),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (int i = 0; i < tukModels.length; i++)
                      ChoiceChip(
                        label: Text(tukName(tukModels[i])),
                        selected: modelIdx == i,
                        onSelected: (_) {
                          Sfx.i.click();
                          setState(() => modelIdx = i);
                          _save();
                        },
                      ),
                  ],
                ),
                Text(tukModels[modelIdx].desc, style: const TextStyle(fontSize: 13, color: Colors.white70)),
                TextButton.icon(
                  onPressed: () => _rename('اسم التوكتوك', 't:${tukModels[modelIdx].id}', tukName(tukModels[modelIdx])),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('غيّر اسم التوكتوك'),
                ),
                const SizedBox(height: 4),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text('اختار السواق', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: drivers.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final sel = i == driverIdx;
                      return GestureDetector(
                        onTap: () {
                          Sfx.i.click();
                          setState(() => driverIdx = i);
                          _save();
                        },
                        child: Container(
                          width: 84,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: sel ? Colors.white24 : Colors.white10,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: sel ? Colors.amber : Colors.transparent, width: 2),
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                width: 54,
                                height: 54,
                                child: CustomPaint(painter: DriverAvatarPainter(drivers[i])),
                              ),
                              const SizedBox(height: 4),
                              Text(driverName(drivers[i]),
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(driverName(d),
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                          IconButton(
                            tooltip: 'غيّر اسم السواق',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _rename('اسم السواق', 'd:${d.name}', driverName(d)),
                            icon: const Icon(Icons.edit, size: 18, color: Colors.amberAccent),
                          ),
                        ],
                      ),
                      Text(d.desc, style: const TextStyle(fontSize: 14, color: Colors.amberAccent)),
                      const SizedBox(height: 8),
                      _stat('السرعة', (d.topSpeed - 0.6) / 0.7, Colors.redAccent),
                      _stat('التسارع', (d.accel - 0.6) / 0.8, Colors.orangeAccent),
                      _stat('التحكم', (d.handling - 0.5) / 0.8, Colors.lightBlueAccent),
                      _stat('البقشيش', (d.tips - 0.5) / 1.2, Colors.greenAccent),
                      _stat('الوقت', d.extraTime / 6, Colors.purpleAccent),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('لون التوكتوك: ${tc.name}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    for (int i = 0; i < tukColors.length; i++)
                      GestureDetector(
                        onTap: () {
                          Sfx.i.click();
                          setState(() => colorIdx = i);
                          _save();
                        },
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: tukColors[i].color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: i == colorIdx ? Colors.white : Colors.white24,
                              width: i == colorIdx ? 4 : 2,
                            ),
                          ),
                          child: i == colorIdx ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text('مدة اللعب', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final opt in _durations)
                      ChoiceChip(
                        label: Text(opt[1] as String),
                        selected: duration == (opt[0] as int),
                        onSelected: (_) {
                          Sfx.i.click();
                          setState(() => duration = opt[0] as int);
                          _save();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _toggle(Icons.volume_up, Icons.volume_off, Sfx.i.soundOn, 'الأصوات', Sfx.i.toggleSound),
                    _toggle(Icons.music_note, Icons.music_off, Sfx.i.musicOn && Sfx.i.station > 0, 'الموسيقى', () {
                      if (Sfx.i.station == 0) {
                        Sfx.i.nextStation();
                      } else {
                        Sfx.i.toggleMusic();
                      }
                    }),
                    _toggle(Icons.record_voice_over, Icons.voice_over_off, Voice.i.enabled, 'الكلام', () => Voice.i.toggle()),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () {
                    Sfx.i.nextStation();
                    setState(() {});
                  },
                  icon: const Icon(Icons.radio),
                  label: Text('الراديو: ${stationNames[Sfx.i.station]}  (اضغط للتغيير)'),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () async {
                    Sfx.i.click();
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ShopScreen(model: tukModels[modelIdx], driver: drivers[driverIdx], color: tukColors[colorIdx].color),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.build_circle),
                  label: Text('🔧 الورشة والإكسسوارات  •  💵 ${Eco.i.cash} جنيه'),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    onPressed: _play,
                    style: FilledButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                    child: const Text('ابدأ اللعب', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 10),
                Text('🏆 أحسن رقم: $best جنيه', style: const TextStyle(fontSize: 16, color: Colors.amberAccent)),
                const SizedBox(height: 14),
                _updateCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
