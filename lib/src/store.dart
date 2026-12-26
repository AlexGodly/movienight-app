import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

/* ---------- formatting (same rules as the website) ---------- */
String fmt(num n) {
  final s = ((n * 10).round() / 10).toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

String fmt2(num n) => ((n * 100).round() / 100).toStringAsFixed(2);
String plural(int n, String w) => '$n $w${n == 1 ? '' : 's'}';

String initials(String n) {
  final parts = n.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return parts.take(2).map((w) => String.fromCharCode(w.runes.first)).join().toUpperCase();
}

String ago(String? d) {
  var s = math.max(1, (DateTime.now().millisecondsSinceEpoch - ts(d)) / 1000);
  if (s < 60) return 'just now';
  const units = [(60.0, ' min'), (24.0, 'h'), (7.0, 'd'), (4.35, 'w'), (12.0, 'mo'), (double.infinity, 'y')];
  var v = s / 60;
  for (final (k, u) in units) {
    if (v < k) return '${v.floor()}$u ago';
    v /= k;
  }
  return '';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsLong = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String dateStr(String? d) {
  if (d == null) return '';
  final t = DateTime.fromMillisecondsSinceEpoch(ts(d));
  return '${t.day} ${_months[t.month - 1]} ${t.year}';
}

String dayLabel(String? d) {
  final t = DateTime.fromMillisecondsSinceEpoch(ts(d));
  return '${_days[t.weekday - 1]}, ${t.day} ${_monthsLong[t.month - 1]}';
}

String timeLabel(String? d) {
  final t = DateTime.fromMillisecondsSinceEpoch(ts(d));
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// "Rocky" -> "Rocky 2", "Part II" -> "Part III", "Saw 3" -> "Saw 4".
String nextTitle(String t) {
  const romans = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'];
  var m = RegExp(r'^(.*\s)(I{1,3}|IV|V|VI{0,3}|IX|X|XI{0,2})\s*$').firstMatch(t);
  if (m != null) {
    final i = romans.indexOf(m.group(2)!);
    if (i >= 0 && i < romans.length - 1) return '${m.group(1)}${romans[i + 1]}';
  }
  m = RegExp(r'^(.*?)(\d+)\s*$').firstMatch(t);
  if (m != null && int.parse(m.group(2)!) < 100) return '${m.group(1)}${int.parse(m.group(2)!) + 1}';
  return RegExp(r'\d').hasMatch(t) ? '$t Part 2' : '$t 2';
}

class PeriodRange {
  PeriodRange(this.type, this.start, this.end, this.label);
  final String type, label;
  final int start;
  final double end; // infinity for "all time"
  bool contains(int t) => t >= start && t < end;
}

PeriodRange periodRange(String type, [int offset = 0]) {
  if (type == 'all') return PeriodRange(type, 0, double.infinity, 'All time');
  final ref = DateTime.now();
  DateTime start, end;
  if (type == 'week') {
    final d = DateTime(ref.year, ref.month, ref.day);
    start = DateTime(d.year, d.month, d.day - (d.weekday - 1) + offset * 7);
    end = DateTime(start.year, start.month, start.day + 7);
  } else if (type == 'month') {
    start = DateTime(ref.year, ref.month + offset, 1);
    end = DateTime(start.year, start.month + 1, 1);
  } else {
    start = DateTime(ref.year + offset, 1, 1);
    end = DateTime(start.year + 1, 1, 1);
  }
  final last = end.subtract(const Duration(milliseconds: 1));
  String label;
  if (type == 'week') {
    final same = start.month == last.month;
    label = '${_months[start.month - 1]} ${start.day} – ${same ? '' : '${_months[last.month - 1]} '}${last.day}, ${last.year}';
  } else if (type == 'month') {
    label = '${_monthsLong[start.month - 1]} ${start.year}';
  } else {
    label = '${start.year}';
  }
  return PeriodRange(type, start.millisecondsSinceEpoch, end.millisecondsSinceEpoch.toDouble(), label);
}

class Stats {
  Stats(this.id, this.count, this.rated, this.ratings, this.total, this.avg, this.taste, this.best, this.movies);
  final String id;
  final int count, rated, ratings;
  final double total;
  final double? avg, taste;
  final ({Item m, double a})? best;
  final List<Item> movies;
}

class Trophy {
  Trophy(this.type, this.range, this.w);
  final String type;
  final PeriodRange range;
  final Stats w;
}

class Toast {
  Toast(this.text, {this.kind = 'ok'});
  final String text, kind;
}

class Plan {
  Plan({this.order, this.wheelKeys, this.blocked = false});
  final List<Map<String, String>>? order;
  final List<String>? wheelKeys;
  final bool blocked;
  Map<String, dynamic> payload() => {
        if (order != null) 'order': order,
        if (wheelKeys != null) 'wheel_keys': wheelKeys,
      };
}

const roomMsg = 'There’s room on the wheel, so auto-fill would put it right back — turn off “Auto-fill wheel” to keep spots empty';

/// Everything the app knows, kept in sync with the server (poll every 4 s while open).
class Store extends ChangeNotifier with WidgetsBindingObserver {
  Store._();
  static final Store i = Store._();

  SharedPreferences? prefs;
  final api = Api(null);
  String? get token => api.token;

  // server state
  int version = 0;
  List<User> users = [];
  List<Item> items = [];
  List<Collection> collections = [];
  List<LogEntry> log = [];
  Map<String, dynamic> settings = {};
  User? me;
  bool loaded = false;

  /// 'ok' | 'busy' | 'off'
  String sync = 'ok';
  int _busy = 0;
  final toasts = StreamController<Toast>.broadcast();
  final spinAlerts = StreamController<String>.broadcast();
  Timer? _poll;
  bool _polling = false;
  bool foreground = true;

  // device-only settings (like the website's local settings)
  bool get sound => prefs?.getBool('set.sound') ?? true;
  bool get haptics => prefs?.getBool('set.haptics') ?? true;
  bool get confetti => prefs?.getBool('set.confetti') ?? true;
  bool get ignoreSelf => prefs?.getBool('set.ignoreSelf') ?? false;
  bool get grid => (prefs?.getString('set.listView') ?? 'list') == 'grid';
  String get spinMode => prefs?.getString('set.spinMode') ?? 'wheel';
  Future<void> setPref(String key, Object v) async {
    if (v is bool) await prefs?.setBool(key, v);
    if (v is String) await prefs?.setString(key, v);
    if (v is int) await prefs?.setInt(key, v);
    _rev++;
    notifyListeners();
  }

  /// Entries skipped this round (re-roll), by entry id.
  final Set<String> skipped = {};

  void toast(String text, [String kind = 'ok']) => toasts.add(Toast(text, kind: kind));

  /* ---------- lifecycle ---------- */
  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    api.token = prefs!.getString('mn.token');
    WidgetsBinding.instance.addObserver(this);
    // show the last known data instantly, then refresh
    final cached = prefs!.getString('mn.cache');
    if (api.token != null && cached != null) {
      try {
        _apply(jsonDecode(cached) as Map<String, dynamic>, fromCache: true);
      } catch (_) {}
    }
  }

  DateTime? _bgSince;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    _bgSince = foreground ? null : (_bgSince ?? DateTime.now());
    if (foreground && me != null) poll();
  }

  /// null = signed in; otherwise 'login' | 'setup' | an error message for the login screen.
  Future<String?> boot() async {
    if (api.token != null) {
      try {
        final d = await api.call('/state');
        _apply(d);
        _startPolling();
        return null;
      } on ApiError catch (e) {
        if (e.status != 401) {
          if (me != null) {
            _startPolling();
            sync = 'off';
            return null; // offline: keep the cached data
          }
          return e.message;
        }
        await _clearSession();
      }
    }
    try {
      final st = await api.call('/status');
      return st['needs_setup'] == true ? 'setup' : 'login';
    } on ApiError catch (e) {
      return e.message;
    }
  }

  /// Returns 'password' (admin), 'protected' when a password is needed, or null when signed in.
  Future<String?> login(String username, String? password) async {
    final d = await api.call('/login', {'username': username, if (password != null) 'password': password});
    if (d['needs_password'] == true) return d['admin'] == true ? 'password' : 'protected';
    api.token = '${d['token']}';
    await prefs!.setString('mn.token', api.token!);
    final s = await api.call('/state');
    _apply(s);
    _startPolling();
    return null;
  }

  Future<void> logout() async {
    try {
      await api.call('/logout', {});
    } catch (_) {}
    await _clearSession();
    notifyListeners();
  }

  Future<void> _clearSession() async {
    _poll?.cancel();
    api.token = null;
    me = null;
    users = [];
    items = [];
    collections = [];
    log = [];
    settings = {};
    version = 0;
    loaded = false;
    _lastSpinSeen = null;
    await prefs?.remove('mn.token');
    await prefs?.remove('mn.cache');
  }

  void _startPolling() {
    _poll?.cancel();
    var tick = 0;
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      tick++;
      if (foreground) {
        poll();
      } else if (_bgSince != null && DateTime.now().difference(_bgSince!) < const Duration(minutes: 15) && tick % 5 == 0) {
        poll(); // for a while after leaving the app, keep an ear out for spins (system notifications)
      }
    });
  }

  Future<void> poll() async {
    if (api.token == null || _polling || _busy > 0) return;
    _polling = true;
    try {
      final d = await api.call('/state?v=$version');
      if (sync == 'off') {
        sync = 'ok';
        notifyListeners();
      }
      _apply(d);
    } on ApiError catch (e) {
      if (e.signedOut) {
        await _clearSession();
        toast('You were signed out', 'err');
        notifyListeners();
      } else if (sync != 'off') {
        sync = 'off';
        notifyListeners();
      }
    } finally {
      _polling = false;
    }
  }

  /// Runs one action on the server; the reply is the new state.
  Future<Map<String, dynamic>> act(String op, [Map<String, dynamic> payload = const {}, bool quiet = false]) async {
    _busy++;
    sync = 'busy';
    notifyListeners();
    try {
      final d = await api.call('/act', {'op': op, 'payload': payload});
      sync = 'ok';
      _apply(d);
      return d;
    } on ApiError catch (e) {
      if (e.signedOut) {
        await _clearSession();
        notifyListeners();
      } else {
        if (e.status == 0) sync = 'off';
        if (!quiet) toast(e.message, 'err');
      }
      rethrow;
    } finally {
      _busy--;
      if (_busy == 0 && sync == 'busy') sync = 'ok';
      notifyListeners();
    }
  }

  /// Same as [act] but swallows the error (it was already shown as a toast).
  Future<bool> tryAct(String op, [Map<String, dynamic> payload = const {}]) async {
    try {
      await act(op, payload);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _apply(Map<String, dynamic> d, {bool fromCache = false}) {
    if (d['me'] is Map) me = User(Map<String, dynamic>.from(d['me'] as Map));
    if (d['unchanged'] == true) return;
    if (d['users'] is! List) return; // an action reply without state
    version = (d['version'] as num?)?.toInt() ?? version;
    users = [for (final u in d['users'] as List) User(Map<String, dynamic>.from(u as Map))];
    items = [for (final u in (d['items'] as List? ?? const [])) Item(Map<String, dynamic>.from(u as Map))];
    collections = [for (final u in (d['collections'] as List? ?? const [])) Collection(Map<String, dynamic>.from(u as Map))];
    log = [for (final u in (d['log'] as List? ?? const [])) LogEntry(Map<String, dynamic>.from(u as Map))];
    settings = d['settings'] is Map ? Map<String, dynamic>.from(d['settings'] as Map) : {};
    loaded = true;
    _rev++;
    _index();
    if (!fromCache) {
      _checkSpins();
      final copy = Map<String, dynamic>.from(d)..remove('unchanged');
      prefs?.setString('mn.cache', jsonEncode(copy));
    }
    notifyListeners();
  }

  /* ---------- spin alerts (in the app; the background job covers a closed app on Android) ---------- */
  int? _lastSpinSeen;
  String get notifyMode {
    final v = settings['notify:${me?.id}'];
    return v is Map && v['mode'] is String ? v['mode'] as String : 'all';
  }

  void _checkSpins() {
    if (me == null) return;
    final spins = log.where((l) => l.kind == 'spin').toList();
    final top = spins.isEmpty ? 0 : spins.first.id;
    final saved = prefs?.getInt('spin.seen');
    _lastSpinSeen ??= saved ?? top;
    final fresh = spins.where((l) => l.id > _lastSpinSeen! && l.userId != me!.id).toList().reversed.toList();
    _lastSpinSeen = math.max(_lastSpinSeen!, top);
    prefs?.setInt('spin.seen', _lastSpinSeen!);
    final mode = notifyMode;
    if (mode == 'off') return;
    for (final l in fresh) {
      final m = l.ref == null ? null : itemById(l.ref!);
      final invited = m != null && inviteIds(m).contains(me!.id);
      if (mode == 'invited' && !invited) continue;
      spinAlerts.add('${uname(l.userId)} ${l.summary}${invited ? ' — you asked for an invite!' : ''}');
    }
  }

  /* ---------- lookups ---------- */
  int _rev = 0;
  int get rev => _rev;
  Map<String, User> _users = {};
  Map<String, Item> _items = {};
  Map<String, Collection> _cols = {};
  Map<String, List<Item>> _colItems = {};
  Map<String, Set<String>> _personalSeen = {};
  final Map<String, Object?> _memo = {};

  void _index() {
    _memo.clear();
    _users = {for (final u in users) u.id: u};
    _items = {for (final m in items) m.id: m};
    _cols = {for (final c in collections) c.id: c};
    _colItems = {};
    for (final m in items) {
      if (m.collectionId != null) (_colItems[m.collectionId!] ??= []).add(m);
    }
    for (final l in _colItems.values) {
      l.sort((a, b) => a.position.compareTo(b.position));
    }
    _personalSeen = {};
    for (final m in items) {
      if (m.isSeenOnly && m.addedBy != null) (_personalSeen[m.title.trim().toLowerCase()] ??= {}).add(m.addedBy!);
    }
  }

  T _m<T>(String key, T Function() f) {
    final k = '$key@$_rev';
    if (_memo.containsKey(k)) return _memo[k] as T;
    final v = f();
    _memo[k] = v;
    return v;
  }

  User? user(String? id) => id == null ? null : _users[id];
  Item? itemById(String id) => _items[id];
  Collection? col(String? id) => id == null ? null : _cols[id];
  String uname(String? id) => user(id)?.name ?? 'Nobody';
  bool get isAdmin => me?.role == 'admin';
  bool get isViewer => me?.role == 'viewer';
  bool canEdit({String? addedBy, String? recommendedBy}) =>
      !isViewer && (isAdmin || addedBy == me?.id || recommendedBy == me?.id);
  bool canEditItem(Item m) => canEdit(addedBy: m.addedBy, recommendedBy: m.recommendedBy);
  bool canEditCol(Collection c) => canEdit(addedBy: c.addedBy, recommendedBy: c.recommendedBy);

  List<Item> get pool => _m('pool', () => items.where((m) => m.isPool && m.collectionId == null).toList());
  List<Item> get watched => _m('watched', () => items.where((m) => m.isWatched).toList()..sort((a, b) => ts(b.watchedAt) - ts(a.watchedAt)));
  List<Item> colItems(String cid) => _colItems[cid] ?? const [];
  Item? nextOf(String cid) {
    for (final m in colItems(cid)) {
      if (m.isPool) return m;
    }
    return null;
  }

  double? avgOf(Item m, [String? exclude]) {
    final vals = m.ratings.entries.where((e) => e.value > 0 && e.key != exclude).map((e) => e.value).toList();
    return vals.isEmpty ? null : vals.reduce((a, b) => a + b) / vals.length;
  }

  double myRating(Item m) => m.ratings[me?.id] ?? 0;
  int ratingCount(Item m) => m.ratings.values.where((v) => v > 0).length;

  List<String> inviteIds(Item m) {
    final out = <String>[if (m.notify && m.recommendedBy != null) m.recommendedBy!];
    for (final k in m.invites.keys) {
      if (k != m.recommendedBy && user(k) != null) out.add(k);
    }
    return out;
  }

  List<String> seenIds(Item m) {
    if (m.isSeenOnly) return user(m.addedBy) != null ? [m.addedBy!] : [];
    final out = <String>[if (m.recSeen && m.recommendedBy != null) m.recommendedBy!];
    for (final k in m.seenBy.keys) {
      if (k != m.recommendedBy && user(k) != null) out.add(k);
    }
    for (final k in _personalSeen[m.title.trim().toLowerCase()] ?? const <String>{}) {
      if (!out.contains(k) && user(k) != null) out.add(k);
    }
    return out;
  }

  bool meIn(List<String> ids) => ids.contains(me?.id);

  /* ---------- wheel & queue ---------- */
  int get wheelCap {
    final w = settings['wheel'];
    final c = w is Map ? w['wheel_cap'] : null;
    return c is num ? c.toInt() : 20;
  }

  bool get autoFill {
    final w = settings['wheel'];
    return !(w is Map && w['auto_fill'] == false);
  }

  bool get hasQueue => wheelCap > 0 || !autoFill;

  Map<String, dynamic> get tasteRules {
    final t = settings['taste'];
    return {'strength': 3, 'min_week': 1, 'min_month': 2, 'min_year': 4, if (t is Map) ...Map<String, dynamic>.from(t)};
  }

  int rule(String k) => (tasteRules[k] as num?)?.toInt() ?? 1;

  List<Entry> queueEntries() => _m('queue', () {
        final out = <Entry>[for (final m in pool) Entry.item(m)];
        for (final c in collections) {
          if (!c.onWheel) continue;
          final n = nextOf(c.id);
          if (n != null) out.add(Entry.col(c, n));
        }
        out.sort((a, b) {
          final x = a.qp ?? double.infinity, y = b.qp ?? double.infinity;
          final c = x.compareTo(y);
          return c != 0 ? c : a.at - b.at;
        });
        return out;
      });

  ({List<Entry> wheel, List<Entry> queue}) wheelSplit() => _m('split', () {
        final q = queueEntries(), cap = wheelCap;
        if (autoFill) {
          return cap > 0 ? (wheel: q.take(cap).toList(), queue: q.skip(cap).toList()) : (wheel: q, queue: <Entry>[]);
        }
        final w = settings['wheel'];
        final keys = <String>{if (w is Map && w['wheel_keys'] is List) ...(w['wheel_keys'] as List).map((e) => '$e')};
        var wheel = q.where((e) => keys.contains(e.id)).toList();
        if (cap > 0) wheel = wheel.take(cap).toList();
        final ids = wheel.map((e) => e.id).toSet();
        return (wheel: wheel, queue: q.where((e) => !ids.contains(e.id)).toList());
      });

  List<Entry> get onWheelAll => wheelSplit().wheel;
  List<Entry> get queuedAll => wheelSplit().queue;
  List<Entry> get displayList => [...wheelSplit().wheel, ...wheelSplit().queue];
  int queueNo(String id) => queuedAll.indexWhere((e) => e.id == id) + 1;
  bool isOnWheel(String id) => onWheelAll.any((e) => e.id == id);
  List<Entry> get wheelEntries => onWheelAll.where((e) => !skipped.contains(e.id)).toList();

  /// Moving entries to the wheel or the queue, optionally at a spot in the list without them.
  Plan? planMove(List<String> ids, String dest, [int? at]) {
    final idSet = ids.toSet(), cap = wheelCap, split = wheelSplit();
    final all = [...split.wheel, ...split.queue];
    final moved = all.where((e) => idSet.contains(e.id)).toList();
    if (moved.isEmpty) return null;
    final l = all.where((e) => !idSet.contains(e.id)).toList();
    List<Map<String, String>> order(List<Entry> x) => [for (final e in x) e.orderRef];
    if (autoFill) {
      at ??= dest == 'wheel' ? math.max(0, math.min(l.length, (cap > 0 ? cap : l.length) - moved.length)) : math.min(l.length, cap > 0 ? cap : l.length);
      l.insertAll(math.max(0, math.min(l.length, at)), moved);
      if (dest == 'queue' && cap > 0 && l.indexWhere((e) => idSet.contains(e.id)) < cap) return Plan(blocked: true);
      return Plan(order: order(l));
    }
    final w = split.wheel.where((e) => !idSet.contains(e.id)).map((e) => e.id).toSet();
    final wn = w.length;
    at ??= dest == 'wheel' ? wn : l.length;
    at = dest == 'wheel' ? math.min(at, wn) : math.max(at, wn);
    l.insertAll(math.min(at, l.length), moved);
    if (dest == 'wheel') w.addAll(moved.map((e) => e.id));
    if (cap > 0 && w.length > cap) {
      var extra = w.length - cap;
      for (var i = l.length - 1; i >= 0 && extra > 0; i--) {
        if (w.contains(l[i].id) && !idSet.contains(l[i].id)) {
          w.remove(l[i].id);
          extra--;
        }
      }
      for (var i = l.length - 1; i >= 0 && extra > 0; i--) {
        if (w.contains(l[i].id)) {
          w.remove(l[i].id);
          extra--;
        }
      }
    }
    final out = [...l.where((e) => w.contains(e.id)), ...l.where((e) => !w.contains(e.id))];
    return Plan(order: order(out), wheelKeys: out.where((e) => w.contains(e.id)).map((e) => e.id).toList());
  }

  /// Runs a queue plan (or explains why it can't).
  Future<void> commitPlan(Plan? plan, String label) async {
    if (plan == null) return;
    if (plan.blocked) {
      toast(roomMsg, 'err');
      return;
    }
    await tryAct('queue.set', {...plan.payload(), 'label': label});
  }

  /* ---------- live entries text (the website's "edit as text") ---------- */
  String entryLine(Item m) => m.recommendedBy != null && user(m.recommendedBy) != null ? '${m.title} - ${uname(m.recommendedBy)}' : m.title;
  String get entriesText => pool.map(entryLine).join('\n');
  User? userByName(String n) {
    n = n.trim().toLowerCase();
    for (final u in users) {
      if (u.name.toLowerCase() == n || (u.username != null && u.username == n.replaceAll(RegExp(r'\s+'), ''))) return u;
    }
    return null;
  }

  Map<String, dynamic> parseEntry(String line) {
    final m = RegExp(r'^(.+?)\s+[-–—]\s+([^-–—]{1,40})$').firstMatch(line);
    if (m != null) {
      final u = userByName(m.group(2)!);
      if (u != null) return {'title': m.group(1)!.trim(), 'recommended_by': u.id};
    }
    return {'title': line.trim()};
  }

  Future<bool> savePoolText(String text) async {
    final lines = text.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).map(parseEntry).toList();
    final old = pool, used = <String>{};
    final match = List<Item?>.filled(lines.length, null);
    for (var i = 0; i < lines.length; i++) {
      for (final m in old) {
        if (!used.contains(m.id) && m.title.toLowerCase() == '${lines[i]['title']}'.toLowerCase()) {
          match[i] = m;
          used.add(m.id);
          break;
        }
      }
    }
    for (var i = 0; i < lines.length; i++) {
      if (match[i] != null) continue;
      if (i < old.length && !used.contains(old[i].id)) {
        match[i] = old[i];
        used.add(old[i].id);
      }
    }
    final entries = [for (var i = 0; i < lines.length; i++) {if (match[i] != null) 'id': match[i]!.id, ...lines[i]}];
    return tryAct('pool.set', {'entries': entries});
  }

  /* ---------- leaderboard & trophies ---------- */
  double get crewMean => _m('crewMean', () {
        final avgs = watched.map((m) => avgOf(m, ignoreSelf ? m.recommendedBy : null)).whereType<double>().toList();
        return avgs.isEmpty ? 7.0 : avgs.reduce((a, b) => a + b) / avgs.length;
      });

  Stats statsFor(String uid, [PeriodRange? range]) {
    final movies = watched.where((m) => m.recommendedBy == uid && (range == null || range.contains(ts(m.watchedAt)))).toList();
    final movieAvgs = movies.map((m) => avgOf(m, ignoreSelf ? uid : null)).whereType<double>().toList();
    final k = (tasteRules['strength'] as num?)?.toDouble() ?? 3;
    final taste = movieAvgs.isEmpty ? null : (k * crewMean + movieAvgs.reduce((a, b) => a + b)) / (k + movieAvgs.length);
    final vals = <double>[];
    for (final m in movies) {
      m.ratings.forEach((who, v) {
        if (v > 0 && !(ignoreSelf && who == uid)) vals.add(v);
      });
    }
    final total = vals.fold<double>(0, (a, b) => a + b);
    ({Item m, double a})? best;
    for (final m in movies) {
      final a = avgOf(m, ignoreSelf ? uid : null);
      if (a != null && (best == null || a > best.a)) best = (m: m, a: a);
    }
    return Stats(uid, movies.length, movieAvgs.length, vals.length, total, vals.isEmpty ? null : total / vals.length, taste, best, movies);
  }

  List<Stats> computeBoard(PeriodRange range) => [for (final u in users) statsFor(u.id, range)].where((r) => r.count > 0).toList();

  Stats? winnerOf(PeriodRange range, String? type) {
    final min = type == null ? 1 : rule('min_$type');
    final rows = computeBoard(range).where((r) => r.taste != null && r.rated >= min).toList();
    rows.sort((a, b) {
      final c = b.taste!.compareTo(a.taste!);
      if (c != 0) return c;
      if (b.rated != a.rated) return b.rated - a.rated;
      return (b.avg ?? 0).compareTo(a.avg ?? 0);
    });
    return rows.isEmpty ? null : rows.first;
  }

  List<Trophy> get allTrophies => _m('trophies', () {
        final rated = watched.where((m) => avgOf(m) != null && m.watchedAt != null).toList();
        if (rated.isEmpty) return <Trophy>[];
        final first = rated.map((m) => ts(m.watchedAt)).reduce(math.min);
        final now = DateTime.now().millisecondsSinceEpoch;
        final out = <Trophy>[];
        for (final type in ['week', 'month', 'year']) {
          for (var off = 0; off > -600; off--) {
            final r = periodRange(type, off);
            if (r.end <= first) break;
            if (r.end > now) continue;
            final w = winnerOf(r, type);
            if (w != null) out.add(Trophy(type, r, w));
          }
        }
        const order = ['year', 'month', 'week'];
        out.sort((a, b) {
          final c = b.range.end.compareTo(a.range.end);
          return c != 0 ? c : order.indexOf(a.type) - order.indexOf(b.type);
        });
        return out;
      });

  Map<String, Map<String, int>> get trophyCounts => _m('trophyCounts', () {
        final counts = <String, Map<String, int>>{};
        for (final t in allTrophies) {
          final c = counts[t.w.id] ??= {'week': 0, 'month': 0, 'year': 0};
          c[t.type] = (c[t.type] ?? 0) + 1;
        }
        return counts;
      });

  /* ---------- undo / redo ---------- */
  bool canUndo(LogEntry l) => !isViewer && l.undoable && (isAdmin || l.userId == me?.id);
  LogEntry? get myUndo {
    for (final l in log) {
      if (l.userId == me?.id && l.undoable && !l.reverted) return l;
    }
    return null;
  }

  LogEntry? get myRedo {
    final list = log.where((l) => l.reverted && l.revertedBy == me?.id && canUndo(l)).toList()
      ..sort((a, b) => ts(b.revertedAt) - ts(a.revertedAt));
    return list.isEmpty ? null : list.first;
  }

  /* ---------- personal toggles ---------- */
  Future<void> toggleMine(Item m, String kind) async {
    if (kind == 'invite') {
      final on = !meIn(inviteIds(m));
      if (await tryAct('item.invite', {'id': m.id, 'want': on})) toast(on ? 'You’ll be invited to “${m.title}”' : 'No invite for “${m.title}”');
    } else {
      final on = !meIn(seenIds(m));
      if (await tryAct('item.seen', {'id': m.id, 'seen': on})) {
        toast(on ? 'Noted: you’ve seen “${m.title}” before (it stays on the wheel)' : 'Unmarked “${m.title}”');
      }
    }
  }

  String inviteText(Item m) {
    final who = m.recommendedBy != null ? uname(m.recommendedBy) : '';
    final c = col(m.collectionId);
    var txt = 'Movie night! We’re watching ${m.title}${m.year.isNotEmpty ? ' (${m.year})' : ''}';
    if (c != null) txt += ' from the ${c.name} collection';
    if (who.isNotEmpty) txt += ' — recommended by $who';
    txt += '.';
    final inv = inviteIds(m).map(uname).toList();
    if (inv.isNotEmpty) txt += ' ${inv.join(', ')} — you’re invited!';
    return txt;
  }
}
