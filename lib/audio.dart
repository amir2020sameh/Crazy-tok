import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مشغّل صوت بيتكرر (موتور، سرينة، موسيقى...)
class _Loop {
  final String file;
  AudioPlayer? p;
  bool _starting = false;
  double vol = -1;
  double rate = 1.0;
  bool paused = false;

  _Loop(this.file);

  Future<void> ensure() async {
    if (p != null || _starting) return;
    _starting = true;
    try {
      final pl = AudioPlayer();
      await pl.setReleaseMode(ReleaseMode.loop);
      await pl.setVolume(0);
      await pl.play(AssetSource('audio/$file'));
      p = pl;
      vol = 0;
      rate = 1.0;
      paused = false;
    } catch (_) {}
    _starting = false;
  }

  void setVol(double v) {
    final pl = p;
    if (pl == null) return;
    v = v.clamp(0.0, 1.0).toDouble();
    if ((v - vol).abs() < 0.02 && !(v == 0 && vol != 0)) return;
    vol = v;
    try {
      pl.setVolume(v);
    } catch (_) {}
  }

  void setRate(double r) {
    final pl = p;
    if (pl == null) return;
    if ((r - rate).abs() < 0.02) return;
    rate = r;
    try {
      pl.setPlaybackRate(r);
    } catch (_) {}
  }

  void pause() {
    final pl = p;
    if (pl == null || paused) return;
    paused = true;
    try {
      pl.pause();
    } catch (_) {}
  }

  void resume() {
    final pl = p;
    if (pl == null || !paused) return;
    paused = false;
    try {
      pl.resume();
    } catch (_) {}
  }

  void dispose() {
    final pl = p;
    p = null;
    vol = -1;
    if (pl == null) return;
    try {
      pl.stop();
      pl.dispose();
    } catch (_) {}
  }
}

/// محطات الراديو
const List<String> stationNames = [
  'الراديو مقفول',
  '🎈 أغاني أطفال مصريين - يلا نلعب',
  '🌙 نام يا قمر (تهويدة)',
  '🛺 يلا يا سواق (أطفال)',
  '🎉 زفّة الأطفال - فرحة',
  '🎻 إذاعة الطرب',
  '🔥 مزيكا شعبي',
  '🌙 نغمة هادية',
];
const List<String> _stationFiles = [
  '',
  'music_eg_baladi.ogg',
  'music_eg_nay.ogg',
  'music_eg_yalla.ogg',
  'music_eg_zaffa.ogg',
  'music_loop.ogg',
  'music_shaabi.ogg',
  'music_calm.ogg',
];

class Sfx {
  Sfx._();
  static final Sfx i = Sfx._();

  bool soundOn = true;
  bool musicOn = true;
  int station = 1;
  bool _suspended = false;
  bool _inGame = false;

  _Loop? _music;
  final _Loop _engine = _Loop('engine_loop.wav');
  final _Loop _road = _Loop('road_loop.wav');
  final _Loop _siren = _Loop('siren_loop.wav');
  final _Loop _skid = _Loop('skid_loop.wav');
  final _Loop _beep = _Loop('reverse_loop.wav');

  final Map<String, List<AudioPlayer>> _pool = {};
  final Map<String, int> _next = {};
  int _lastEngineMs = 0;

  Future<void> init() async {
    try {
      final sp = await SharedPreferences.getInstance();
      soundOn = sp.getBool('sound') ?? true;
      musicOn = sp.getBool('music') ?? true;
      station = (sp.getInt('station') ?? 1).clamp(0, _stationFiles.length - 1).toInt();
    } catch (_) {}
    try {
      // نخلي الأصوات تشتغل مع بعض من غير ما تسرق الـ audio focus من بعض
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          android: AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
        ),
      );
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('sound', soundOn);
      await sp.setBool('music', musicOn);
      await sp.setInt('station', station);
    } catch (_) {}
  }

  // ---------------------------------------------------------------- music
  Future<void> startMusic() async {
    await _applyMusic();
  }

  Future<void> _applyMusic() async {
    final want = musicOn && station > 0 && !_suspended;
    final file = _stationFiles[station];
    if (!want) {
      _music?.setVol(0);
      _music?.pause();
      return;
    }
    if (_music == null || _music!.file != file) {
      _music?.dispose();
      _music = _Loop(file);
    }
    final m = _music!;
    await m.ensure();
    m.resume();
    m.setVol(_inGame ? 0.30 : 0.5);
  }

  /// بيغيّر المحطة (0 = مقفول) ويرجّع اسمها
  String nextStation() {
    station = (station + 1) % _stationFiles.length;
    if (station > 0) musicOn = true;
    _applyMusic();
    _save();
    return stationNames[station];
  }

  void toggleSound() {
    soundOn = !soundOn;
    if (!soundOn) _silenceLoops();
    _save();
  }

  void toggleMusic() {
    musicOn = !musicOn;
    _applyMusic();
    _save();
  }

  // ----------------------------------------------------------- game loops
  Future<void> beginGame() async {
    _inGame = true;
    _applyMusic();
    await Future.wait([_engine.ensure(), _road.ensure(), _siren.ensure(), _skid.ensure(), _beep.ensure()]);
  }

  void endGame() {
    _inGame = false;
    _engine.dispose();
    _road.dispose();
    _siren.dispose();
    _skid.dispose();
    _beep.dispose();
    _applyMusic();
  }

  void _silenceLoops() {
    _engine.setVol(0);
    _road.setVol(0);
    _siren.setVol(0);
    _skid.setVol(0);
    _beep.setVol(0);
  }

  /// بيتنادى كل فريم: نغمة الموتور حسب اللفّات (rpm)، وصوت الطريق حسب السرعة
  void update({
    required double rpm,
    required double speed,
    required bool gas,
    required bool braking,
    required bool siren,
    required bool reversing,
    required bool active,
  }) {
    if (!_inGame) return;
    if (!soundOn || _suspended || !active) {
      _silenceLoops();
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastEngineMs >= 70) {
      _lastEngineMs = now;
      final r = rpm.clamp(0.0, 1.0).toDouble();
      final sp = speed.clamp(0.0, 1.0).toDouble();
      _engine.setRate(0.72 + 1.3 * r);
      _engine.setVol(0.28 + 0.34 * r + (gas ? 0.06 : 0.0));
      _road.setVol(sp * 0.35);
      _skid.setVol(braking ? 0.45 : 0.0);
      _siren.setVol(siren ? 0.35 : 0.0);
      _beep.setVol(reversing ? 0.4 : 0.0);
    }
  }

  // ------------------------------------------------------------- one-shots
  void _play(String file, double volume) {
    if (!soundOn || _suspended) return;
    try {
      final list = _pool.putIfAbsent(file, () {
        return List.generate(3, (_) => AudioPlayer());
      });
      final idx = (_next[file] ?? 0) % list.length;
      _next[file] = idx + 1;
      list[idx].play(AssetSource('audio/$file'), volume: volume);
    } catch (_) {}
  }

  void horn() => _play('horn.wav', 0.9);
  void trafficHorn(int kind) => _play(kind == 2 ? 'horn_bus.wav' : 'horn_car.wav', kind == 2 ? 0.45 : 0.35);
  void crash() => _play('crash.wav', 1.0);
  void pickup() => _play('pickup.wav', 0.9);
  void cash() => _play('cash.wav', 0.9);
  void tick() => _play('tick.wav', 0.6);
  void click() => _play('click.wav', 0.7);
  void gameOver() => _play('gameover.wav', 0.9);

  // ------------------------------------------------------------ lifecycle
  void suspend() {
    _suspended = true;
    _music?.pause();
    _engine.pause();
    _road.pause();
    _siren.pause();
    _skid.pause();
    _beep.pause();
  }

  void resumeAudio() {
    _suspended = false;
    _engine.resume();
    _road.resume();
    _siren.resume();
    _skid.resume();
    _beep.resume();
    _applyMusic();
  }
}
