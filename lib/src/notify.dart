// Spin notifications on this device.
//  * App open: an in-app banner (Store.spinAlerts) — plus a system notification when the app is in the background.
//  * Android, app closed: a Workmanager job checks the server about every 15 minutes (no Firebase).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'config.dart';

class Notify {
  Notify._();
  static final Notify i = Notify._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  int _id = 100;

  bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> init() async {
    if (_ready || !supported) return;
    try {
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_movienight'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ));
      _ready = true;
    } catch (_) {}
  }

  Future<bool> requestPermission() async {
    await init();
    try {
      if (Platform.isAndroid) {
        return await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ?? true;
      }
      if (Platform.isIOS) {
        return await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true, badge: false) ?? false;
      }
    } catch (_) {}
    return true;
  }

  Future<void> showSpin(String title, String body) => _show('spins', 'Spins', title, body);
  Future<void> showUpdate(String title, String body) => _show('updates', 'App updates', title, body);

  Future<void> _show(String channel, String name, String title, String body) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    try {
      await _plugin.show(
        _id++,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(channel, name, channelDescription: name, importance: Importance.high, priority: Priority.high, styleInformation: BigTextStyleInformation(body)),
          iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
        ),
      );
    } catch (_) {}
  }
}

const _task = 'movienight-spin-check';

/// Android background job: runs in its own isolate with nothing loaded.
@pragma('vm:entry-point')
void backgroundDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      DartPluginRegistrant.ensureInitialized();
      await checkSpinsInBackground();
    } catch (e) {
      debugPrint('Background spin check failed: $e');
    }
    return true;
  });
}

/// Fetches the latest activity and notifies about spins this device hasn't seen yet.
Future<void> checkSpinsInBackground() async {
  final p = await SharedPreferences.getInstance();
  await p.reload();
  final token = p.getString('mn.token');
  if (token == null) return;
  final r = await http.get(Uri.parse('$kApiBase/state'), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 25));
  if (r.statusCode != 200) return;
  final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  final me = (d['me'] as Map?)?['id'];
  final users = {for (final u in (d['users'] as List? ?? const [])) '${(u as Map)['id']}': '${u['display_name'] ?? u['username'] ?? '?'}'};
  final items = {for (final m in (d['items'] as List? ?? const [])) '${(m as Map)['id']}': m};
  final settings = (d['settings'] as Map?) ?? const {};
  final modeMap = settings['notify:$me'];
  final mode = modeMap is Map && modeMap['mode'] is String ? modeMap['mode'] as String : 'all';
  final spins = (d['log'] as List? ?? const []).whereType<Map>().where((l) => l['kind'] == 'spin').toList();
  final top = spins.isEmpty ? 0 : (spins.first['id'] as num).toInt();
  final seen = p.getInt('spin.seen');
  await p.setInt('spin.seen', seen == null ? top : (top > seen ? top : seen));
  if (seen == null || mode == 'off') return;
  final fresh = spins.where((l) => (l['id'] as num).toInt() > seen && l['user_id'] != me).toList().reversed.take(3);
  await Notify.i.init();
  for (final l in fresh) {
    final m = l['ref'] == null ? null : items['${l['ref']}'] as Map?;
    final invites = m?['invites'] is Map ? (m!['invites'] as Map).keys.map((k) => '$k').toSet() : <String>{};
    if (m != null && m['notify'] == true && m['recommended_by'] != null) invites.add('${m['recommended_by']}');
    final invited = invites.contains(me);
    if (mode == 'invited' && !invited) continue;
    final who = users['${l['user_id']}'] ?? 'Someone';
    final year = m != null && '${m['year'] ?? ''}'.isNotEmpty ? ' (${m['year']})' : '';
    final summary = '${l['summary'] ?? ''}';
    final title = summary.startsWith('re-rolled') ? '$who re-rolled the wheel' : '$who spun the wheel';
    final movie = RegExp(r'“(.+)”').firstMatch(summary)?.group(1) ?? summary;
    await Notify.i.showSpin(title, '$movie$year${invited ? '\nYou asked for an invite to this one!' : ''}');
  }
}

/// Starts the Android background job (once per launch is fine: it keeps the existing schedule).
Future<void> setupBackground() async {
  if (kIsWeb || !Platform.isAndroid) return;
  try {
    await Workmanager().initialize(backgroundDispatcher);
    await Workmanager().registerPeriodicTask(_task, _task,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected));
  } catch (e) {
    debugPrint('Background checks unavailable: $e');
  }
}
