// Plain views over the JSON the Movie Night server sends (same data as the website).

double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int ts(String? d) => d == null ? 0 : (DateTime.tryParse(d)?.millisecondsSinceEpoch ?? 0);

class User {
  User(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String? get username => j['username'] as String?;
  String get name => (j['display_name'] as String?)?.trim().isNotEmpty == true ? j['display_name'] as String : (username ?? '?');
  String? get avatarUrl => (j['avatar_url'] as String?)?.trim().isEmpty == true ? null : j['avatar_url'] as String?;
  String? get color => j['color'] as String?;
  String get bio => (j['bio'] as String?) ?? '';
  String get role => (j['role'] as String?) ?? 'member';
  bool get blocked => j['blocked'] == true;
  bool get hasPassword => j['has_password'] == true;
  String? get createdAt => j['created_at'] as String?;
}

class Item {
  Item(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get title => (j['title'] as String?) ?? '';
  String get year => '${j['year'] ?? ''}';
  String? get posterUrl => (j['poster_url'] as String?)?.trim().isEmpty == true ? null : j['poster_url'] as String?;
  String get note => (j['note'] as String?) ?? '';
  String? get recommendedBy => j['recommended_by'] as String?;
  bool get recSeen => j['rec_seen'] == true;
  bool get notify => j['notify'] == true;
  bool get series => j['series'] == true;
  String get status => (j['status'] as String?) ?? 'pool';
  String? get collectionId => j['collection_id'] as String?;
  double get position => _num(j['position']) ?? 0;
  double? get queuePos => _num(j['queue_pos']);
  String? get addedBy => j['added_by'] as String?;
  String? get addedAt => j['added_at'] as String?;
  String? get watchedAt => j['watched_at'] as String?;
  Map<String, double> get ratings {
    final r = j['ratings'];
    if (r is! Map) return const {};
    final out = <String, double>{};
    r.forEach((k, v) {
      final d = _num(v);
      if (d != null) out['$k'] = d;
    });
    return out;
  }

  Map<String, dynamic> get invites => j['invites'] is Map ? Map<String, dynamic>.from(j['invites'] as Map) : const {};
  Map<String, dynamic> get seenBy => j['seen_by'] is Map ? Map<String, dynamic>.from(j['seen_by'] as Map) : const {};
  bool get isPool => status == 'pool';
  bool get isWatched => status == 'watched';
  bool get isSeenOnly => status == 'seen';
}

class Collection {
  Collection(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get name => (j['name'] as String?) ?? '';
  String? get posterUrl => (j['poster_url'] as String?)?.trim().isEmpty == true ? null : j['poster_url'] as String?;
  String get note => (j['note'] as String?) ?? '';
  String? get recommendedBy => j['recommended_by'] as String?;
  bool get recSeen => j['rec_seen'] == true;
  bool get notify => j['notify'] == true;
  bool get onWheel => j['on_wheel'] == true;
  double? get queuePos => _num(j['queue_pos']);
  String? get addedBy => j['added_by'] as String?;
  String? get addedAt => j['added_at'] as String?;
}

class LogEntry {
  LogEntry(this.j);
  final Map<String, dynamic> j;
  int get id => (j['id'] as num?)?.toInt() ?? 0;
  String? get at => j['at'] as String?;
  String? get userId => j['user_id'] as String?;
  String get kind => (j['kind'] as String?) ?? '';
  String get summary => (j['summary'] as String?) ?? '';
  bool get reverted => j['reverted'] == true;
  String? get revertedBy => j['reverted_by'] as String?;
  String? get revertedAt => j['reverted_at'] as String?;
  bool get undoable => j['undoable'] == true;
  String? get ref => j['ref'] as String?;
}

/// One slot on the wheel / in the queue: a standalone movie or a collection (whose next movie plays).
class Entry {
  Entry.item(this.item)
      : kind = 'item',
        table = 'items',
        col = null,
        id = item.id,
        rid = item.id,
        label = item.title,
        qp = item.queuePos,
        at = ts(item.addedAt);
  Entry.col(Collection c, this.item)
      : kind = 'col',
        table = 'collections',
        col = c,
        id = 'c:${c.id}',
        rid = c.id,
        label = c.name,
        qp = c.queuePos,
        at = ts(c.addedAt);
  final String kind, table, id, rid, label;
  final Item item;
  final Collection? col;
  final double? qp;
  final int at;
  bool get isCol => kind == 'col';
  String? get recommendedBy => isCol ? col!.recommendedBy : item.recommendedBy;
  String? get poster => item.posterUrl ?? col?.posterUrl;
  Map<String, String> get orderRef => {'t': table, 'id': rid};
}
