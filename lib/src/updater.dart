import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'notify.dart';

/// Whether a release tag (`movienight-app-v1.2.0`) is newer than [current].
bool isNewerVersion(String tag, String current) {
  List<int> parts(String v) => RegExp(r'\d+').allMatches(v.replaceFirst(RegExp(r'^[^\d]*'), '')).map((m) => int.parse(m[0]!)).toList();
  final a = parts(tag), b = parts(current);
  if (a.isEmpty) return false;
  for (var i = 0; i < (a.length > b.length ? a.length : b.length); i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// Looks for a newer Movie Night release on GitHub (on launch, when the app comes back, and every 30 minutes).
/// Android downloads the APK and opens the installer right from the app; iPhone opens the download page.
class Updater extends ChangeNotifier with WidgetsBindingObserver {
  Updater._();
  static final Updater i = Updater._();

  String latestTag = '', latestName = '', url = '', notes = '', asset = '';
  String? message;
  bool checking = false;
  int? progress;
  String installError = '';
  bool popupShown = false;
  SharedPreferences? _p;
  Timer? _timer;
  bool _autoStarted = false;

  bool get popupOn => _p?.getBool('update.popup') ?? true;
  bool get autoUpdate => _p?.getBool('update.auto') ?? false;
  bool get available => latestTag.isNotEmpty && isNewerVersion(latestTag, kAppVersionLabel);
  bool get popupWanted => available && popupOn && !popupShown;

  Future<void> setOptions({bool? popup, bool? auto}) async {
    _p ??= await SharedPreferences.getInstance();
    if (popup != null) await _p!.setBool('update.popup', popup);
    if (auto != null) await _p!.setBool('update.auto', auto);
    if (auto == true) _maybeAuto();
    notifyListeners();
  }

  Future<void> startup() async {
    _p = await SharedPreferences.getInstance();
    latestTag = _p!.getString('update.tag') ?? '';
    latestName = _p!.getString('update.name') ?? '';
    url = _p!.getString('update.url') ?? '';
    notes = _p!.getString('update.notes') ?? '';
    asset = _p!.getString('update.asset') ?? '';
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 30), (_) => check(quiet: true));
    notifyListeners();
    await check(quiet: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final last = _p?.getInt('update.checked') ?? 0;
      if (DateTime.now().millisecondsSinceEpoch - last > 10 * 60 * 1000) check(quiet: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static String _assetFor(List assets) {
    if (kIsWeb || !Platform.isAndroid) return '';
    for (final a in assets.whereType<Map>()) {
      final n = '${a['name'] ?? ''}';
      if (n.endsWith('-Android.apk')) return '${a['browser_download_url'] ?? ''}';
    }
    return '';
  }

  Future<void> check({bool quiet = false}) async {
    _p ??= await SharedPreferences.getInstance();
    checking = true;
    if (!quiet) message = null;
    notifyListeners();
    try {
      final r = await http.get(Uri.parse('https://api.github.com/repos/$kRepo/releases/latest'), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      latestTag = '${j['tag_name'] ?? ''}';
      latestName = '${j['name'] ?? latestTag}';
      url = '${j['html_url'] ?? '$kRepoUrl/releases/latest'}';
      notes = '${j['body'] ?? ''}';
      asset = _assetFor(j['assets'] is List ? j['assets'] as List : const []);
      await _p!.setString('update.tag', latestTag);
      await _p!.setString('update.name', latestName);
      await _p!.setString('update.url', url);
      await _p!.setString('update.notes', notes);
      await _p!.setString('update.asset', asset);
      await _p!.setInt('update.checked', DateTime.now().millisecondsSinceEpoch);
      message = available ? 'New version available: $latestName' : 'You have the latest version ($kAppVersionLabel).';
      if (available) popupShown = false;
      if (available && _p!.getString('update.notified') != latestTag) {
        await _p!.setString('update.notified', latestTag);
        await Notify.i.showUpdate('Movie Night update available', '$latestName is out. Open Movie Night to get it.');
      }
      _maybeAuto();
    } catch (_) {
      message = 'Couldn’t check for updates (offline?).';
    }
    checking = false;
    notifyListeners();
  }

  void _maybeAuto() {
    if (!available || !autoUpdate || _autoStarted || asset.isEmpty) return;
    _autoStarted = true;
    install();
  }

  /// Android: downloads the APK and opens the system installer. iPhone: opens the release page.
  Future<void> install() async {
    if (kIsWeb) return;
    if (!Platform.isAndroid || asset.isEmpty) {
      await launchUrl(Uri.parse(url.isEmpty ? '$kRepoUrl/releases/latest' : url), mode: LaunchMode.externalApplication);
      return;
    }
    if (progress != null) return;
    progress = 0;
    installError = '';
    notifyListeners();
    try {
      OtaUpdate().execute(asset, destinationFilename: 'MovieNight-update.apk').listen((e) {
        switch (e.status) {
          case OtaStatus.DOWNLOADING:
            progress = int.tryParse('${e.value}') ?? progress;
          case OtaStatus.INSTALLING:
          case OtaStatus.INSTALLATION_DONE:
            progress = null;
          default:
            progress = null;
            installError = 'Update failed (${e.status.name}). Try the download page.';
        }
        notifyListeners();
      }, onError: (Object err) {
        progress = null;
        installError = 'Update failed: $err';
        notifyListeners();
      });
    } catch (err) {
      progress = null;
      installError = 'Update failed: $err';
      notifyListeners();
    }
  }
}
