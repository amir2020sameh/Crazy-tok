import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// كلام السواق والراكب (بيستخدم صوت التليفون العربي - مصري لو متاح)
class Voice {
  Voice._();
  static final Voice i = Voice._();

  FlutterTts? _tts;
  bool ready = false;
  bool enabled = true;

  Future<void> init() async {
    try {
      final sp = await SharedPreferences.getInstance();
      enabled = sp.getBool('voice') ?? true;
    } catch (_) {}
    try {
      final t = FlutterTts();
      await t.setVolume(1.0);
      await t.setSpeechRate(0.46);
      dynamic ok = await t.isLanguageAvailable('ar-EG');
      if (ok == true || ok == 1) {
        await t.setLanguage('ar-EG');
      } else {
        await t.setLanguage('ar');
      }
      _tts = t;
      ready = true;
    } catch (_) {}
  }

  Future<void> toggle() async {
    enabled = !enabled;
    if (!enabled) stop();
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('voice', enabled);
    } catch (_) {}
  }

  Future<void> speak(String text, {required bool driver, required bool female}) async {
    if (!enabled || !ready) return;
    try {
      final t = _tts;
      if (t == null) return;
      await t.stop();
      await t.setPitch(female ? 1.35 : (driver ? 0.88 : 1.05));
      await t.speak(text);
    } catch (_) {}
  }

  void stop() {
    try {
      _tts?.stop();
    } catch (_) {}
  }
}
