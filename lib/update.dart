import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// رقم البناء ومكان المشروع بيتحطوا تلقائي من GitHub Actions (--dart-define)
const int kBuild = int.fromEnvironment('BUILD_NUMBER', defaultValue: 0);
const String kBuildDate = String.fromEnvironment('BUILD_DATE', defaultValue: '');
const String kRepo = String.fromEnvironment('GITHUB_REPO', defaultValue: '');
const String kVersion = '4.0';

enum UpdateStatus { idle, checking, upToDate, available, downloading, ready, error }

/// تحديث اللعبة من GitHub Releases: فحص + تنزيل + تثبيت من جوه اللعبة
class UpdateService extends ChangeNotifier {
  UpdateService._();
  static final UpdateService i = UpdateService._();
  static const MethodChannel _ch = MethodChannel('tuktuk/update');

  UpdateStatus status = UpdateStatus.idle;
  String message = '';
  int latestBuild = 0;
  String apkUrl = '';
  int apkSize = 0;
  double progress = 0;
  String _apkPath = '';
  bool _busy = false;
  bool _autoChecked = false;

  bool get configured => kRepo.isNotEmpty;
  bool get hasUpdate => status == UpdateStatus.available || status == UpdateStatus.ready;
  String get sizeText => apkSize > 0 ? '${(apkSize / 1048576).toStringAsFixed(1)} ميجا' : '';

  void _set(UpdateStatus s, [String m = '']) {
    status = s;
    message = m;
    notifyListeners();
  }

  /// فحص تلقائي مرة واحدة أول ما القائمة تفتح
  Future<void> autoCheck() async {
    if (_autoChecked || !configured) return;
    _autoChecked = true;
    await check();
  }

  Future<void> check() async {
    if (_busy) return;
    if (!configured) {
      _set(UpdateStatus.error, 'التحديث شغال بس في النسخة اللي بتتبني من GitHub Actions');
      return;
    }
    _busy = true;
    _set(UpdateStatus.checking, 'بندوّر على تحديث...');
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse('https://api.github.com/repos/$kRepo/releases/tags/latest'));
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'tuktuk-game');
      final res = await req.close().timeout(const Duration(seconds: 15));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode == 404) {
        _set(UpdateStatus.error, 'مفيش نسخة منشورة لسه (أو الريبو Private - لازم يبقى Public)');
        return;
      }
      if (res.statusCode != 200) {
        _set(UpdateStatus.error, 'GitHub رد برقم ${res.statusCode}');
        return;
      }
      final Map<String, dynamic> data = jsonDecode(body) as Map<String, dynamic>;
      final notes = (data['body'] ?? '').toString();
      final m = RegExp(r'build=(\d+)').firstMatch(notes);
      latestBuild = m == null ? 0 : int.parse(m.group(1)!);
      apkUrl = '';
      apkSize = 0;
      final List<dynamic> assets = (data['assets'] as List<dynamic>?) ?? <dynamic>[];
      for (final a in assets) {
        final Map<String, dynamic> am = a as Map<String, dynamic>;
        final name = (am['name'] ?? '').toString();
        if (name.endsWith('.apk')) {
          apkUrl = (am['browser_download_url'] ?? '').toString();
          apkSize = (am['size'] as num?)?.toInt() ?? 0;
          break;
        }
      }
      if (latestBuild > kBuild && apkUrl.isNotEmpty) {
        _set(UpdateStatus.available, 'في نسخة جديدة جاهزة');
      } else {
        _set(UpdateStatus.upToDate, 'إنت على آخر نسخة ✔');
      }
    } catch (e) {
      _set(UpdateStatus.error, 'مقدرتش أوصل لـ GitHub.. اتأكد من النت');
    } finally {
      client.close(force: true);
      _busy = false;
    }
  }

  Future<void> downloadAndInstall() async {
    if (_busy) return;
    if (status == UpdateStatus.ready && _apkPath.isNotEmpty) {
      await _install(_apkPath);
      return;
    }
    if (apkUrl.isEmpty) return;
    _busy = true;
    progress = 0;
    _set(UpdateStatus.downloading, 'بينزّل التحديث...');
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      String dir;
      try {
        dir = (await _ch.invokeMethod<String>('cacheDir')) ?? Directory.systemTemp.path;
      } catch (_) {
        dir = Directory.systemTemp.path;
      }
      final file = File('$dir/tuktuk_update.apk');
      if (await file.exists()) await file.delete();
      final req = await client.getUrl(Uri.parse(apkUrl));
      req.headers.set('User-Agent', 'tuktuk-game');
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('status ${res.statusCode}');
      }
      final int total = res.contentLength > 0 ? res.contentLength : apkSize;
      int got = 0;
      final sink = file.openWrite();
      DateTime last = DateTime.now();
      await for (final chunk in res) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          final now = DateTime.now();
          if (now.difference(last).inMilliseconds > 120) {
            last = now;
            progress = (got / total).clamp(0.0, 1.0).toDouble();
            notifyListeners();
          }
        }
      }
      await sink.flush();
      await sink.close();
      progress = 1;
      _apkPath = file.path;
      _busy = false;
      await _install(file.path);
    } catch (e) {
      _set(UpdateStatus.error, 'فشل التنزيل.. جرّب تاني');
    } finally {
      client.close(force: true);
      _busy = false;
    }
  }

  Future<void> _install(String path) async {
    try {
      final r = await _ch.invokeMethod<String>('install', <String, dynamic>{'path': path});
      if (r == 'ok') {
        _set(UpdateStatus.ready, 'اضغط "تثبيت" في الشاشة اللي ظهرت');
      } else if (r == 'need_permission') {
        _set(UpdateStatus.ready, 'فعّل "السماح بالتثبيت" للعبة، وارجع اضغط تثبيت');
      } else {
        _set(UpdateStatus.error, 'تعذر التثبيت ($r)');
      }
    } on MissingPluginException {
      _set(UpdateStatus.error, 'النسخة دي مش مجهزة للتحديث.. نزّل الـ APK من GitHub Releases');
    } catch (e) {
      _set(UpdateStatus.error, 'تعذر التثبيت');
    }
  }
}
