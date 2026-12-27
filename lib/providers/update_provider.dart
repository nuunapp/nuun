import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Quiet, zero-popup GitHub Releases updater for Android.
/// Checks at most once every 24h in the background (or on manual tap in Settings).
class UpdateProvider extends ChangeNotifier {
  static const String _latestReleaseUrl =
      'https://api.github.com/repos/nuunapp/nuun/releases/latest';
  static const _updaterChannel = MethodChannel('nuun/updater');
  static const String _lastCheckKey = 'nuun_update_last_check_ms';

  final GetStorage _box = GetStorage('FabrikodQuran');

  String _currentVersion = '1.0.0';
  String? _latestVersion;
  String? _apkDownloadUrl;
  bool _checking = false;
  bool _downloading = false;
  bool _cancelled = false;
  double _progress = 0.0;
  String? _statusMessage;
  http.Client? _downloadClient;

  String get currentVersion => _currentVersion;
  String? get latestVersion => _latestVersion;
  bool get hasUpdate =>
      !kIsWeb &&
      _latestVersion != null &&
      _apkDownloadUrl != null &&
      isNewerVersion(_latestVersion!, _currentVersion);
  bool get isChecking => _checking;
  bool get isDownloading => _downloading;
  double get progress => _progress;
  String? get statusMessage => _statusMessage;

  UpdateProvider() {
    _init();
  }

  Future<void> _init() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) {
        _currentVersion = info.version;
        notifyListeners();
      }
    } catch (_) {}

    if (kIsWeb) return;
    // Passive check at most once every 24h, delayed 4s so startup stays instant
    final lastMs = (_box.read(_lastCheckKey) as num?)?.toInt() ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - lastMs >= const Duration(hours: 24).inMilliseconds) {
      Future.delayed(const Duration(seconds: 4), () => checkForUpdate(silent: true));
    }
  }

  /// Pure semantic version comparison (strips leading 'v' and '+build' suffixes).
  static bool isNewerVersion(String remote, String local) {
    List<int> parse(String v) {
      final cleaned = v.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('-').first;
      return cleaned
          .split('.')
          .map((p) => int.tryParse(p) ?? 0)
          .toList();
    }

    final r = parse(remote);
    final l = parse(local);
    final len = r.length > l.length ? r.length : l.length;
    for (int i = 0; i < len; i++) {
      final rv = i < r.length ? r[i] : 0;
      final lv = i < l.length ? l[i] : 0;
      if (rv > lv) return true;
      if (rv < lv) return false;
    }
    return false;
  }

  Future<void> checkForUpdate({bool silent = false}) async {
    if (kIsWeb || _checking || _downloading) return;
    _checking = true;
    if (!silent) _statusMessage = null;
    notifyListeners();

    try {
      final res = await http.get(
        Uri.parse(_latestReleaseUrl),
        headers: const {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 8));

      _box.write(_lastCheckKey, DateTime.now().millisecondsSinceEpoch);

      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        final tag = (data['tag_name'] as String?)?.trim() ?? '';
        final assets = (data['assets'] as List?) ?? const [];

        String? apkUrl;
        for (final a in assets) {
          if (a is! Map) continue;
          final name = (a['name'] as String?)?.toLowerCase() ?? '';
          final url = a['browser_download_url'] as String?;
          if (name.endsWith('.apk') && url != null) {
            if (name.contains('arm64')) {
              apkUrl = url;
              break;
            }
            apkUrl ??= url;
          }
        }

        if (tag.isNotEmpty && apkUrl != null && isNewerVersion(tag, _currentVersion)) {
          _latestVersion = tag.replaceFirst(RegExp(r'^[vV]'), '');
          _apkDownloadUrl = apkUrl;
          _statusMessage = null;
        } else {
          _latestVersion = null;
          _apkDownloadUrl = null;
          if (!silent) _statusMessage = 'Up to date (v$_currentVersion)';
        }
      } else if (!silent) {
        _statusMessage = 'Could not check for updates';
      }
    } catch (_) {
      if (!silent) _statusMessage = 'Could not check for updates';
    } finally {
      _checking = false;
      notifyListeners();
    }
  }

  Future<void> downloadAndInstall() async {
    final url = _apkDownloadUrl;
    if (kIsWeb || url == null || _downloading) return;

    _downloading = true;
    _cancelled = false;
    _progress = 0.0;
    _statusMessage = null;
    notifyListeners();

    final client = http.Client();
    _downloadClient = client;
    try {
      final cacheDir = await getTemporaryDirectory();
      final updatesDir = Directory('${cacheDir.path}/updates');
      await updatesDir.create(recursive: true);
      final apkFile = File('${updatesDir.path}/nuun_update.apk');
      final partFile = File('${apkFile.path}.part');

      final req = http.Request('GET', Uri.parse(url));
      final res = await client.send(req);
      if (res.statusCode != 200) {
        throw Exception('HTTP ${res.statusCode}');
      }
      final total = res.contentLength ?? (56 * 1024 * 1024);
      final sink = partFile.openWrite();
      int received = 0;

      await for (final chunk in res.stream) {
        if (_cancelled) {
          await sink.close();
          if (await partFile.exists()) await partFile.delete();
          _downloading = false;
          _progress = 0.0;
          notifyListeners();
          return;
        }
        sink.add(chunk);
        received += chunk.length;
        final nextP = (received / total).clamp(0.0, 1.0);
        if ((nextP - _progress).abs() >= 0.01) {
          _progress = nextP;
          notifyListeners();
        }
      }
      await sink.flush();
      await sink.close();
      if (await apkFile.exists()) await apkFile.delete();
      await partFile.rename(apkFile.path);

      _downloading = false;
      _progress = 1.0;
      notifyListeners();

      await _updaterChannel.invokeMethod('installApk', {'path': apkFile.path});
    } catch (_) {
      _downloading = false;
      _progress = 0.0;
      _statusMessage = 'Download failed. Try again.';
      notifyListeners();
    } finally {
      client.close();
      _downloadClient = null;
    }
  }

  void cancelDownload() {
    _cancelled = true;
    _downloadClient?.close();
  }
}
