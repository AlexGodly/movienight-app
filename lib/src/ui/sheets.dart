import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'widgets.dart';

/* ---------- watch / rate ---------- */
Future<void> openWatch(BuildContext context, Item m, String mode) =>
    openSheet(context, (ctx) => _WatchSheet(m: m, mode: mode));

class _WatchSheet extends StatefulWidget {
  const _WatchSheet({required this.m, required this.mode});
  final Item m;
  final String mode;
  @override
  State<_WatchSheet> createState() => _WatchSheetState();
}

class _WatchSheetState extends State<_WatchSheet> {
  late final Map<String, double> vals = {...widget.m.ratings};
  late bool series = widget.m.series;
  late final next = TextEditingController(text: nextTitle(widget.m.title));
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.m, watch = widget.mode == 'watch';
    final rows = [...S.users]..sort((a, b) => (b.id == S.me?.id ? 1 : 0) - (a.id == S.me?.id ? 1 : 0));
    final showSeries = watch && m.collectionId == null;
    return SheetBody(
      title: m.title,
      sub: watch
          ? 'Enjoy the movie! Recommended by ${S.uname(m.recommendedBy)}.'
          : 'Recommended by ${S.uname(m.recommendedBy)}. ${m.isPool ? 'Not watched yet — you can still rate it and change it later. ' : ''}Slide to 0 to remove ${S.isAdmin ? 'a' : 'your'} rating.',
      actions: [
        Btn('Cancel', kind: BtnKind.ghost, onTap: () => Navigator.pop(context)),
        Btn(watch ? 'Mark as watched' : 'Save ratings', kind: BtnKind.gold, busy: busy, onTap: _save),
      ],
      children: [
        for (final u in rows)
          if (S.isAdmin || u.id == S.me?.id || (vals[u.id] ?? 0) > 0) _rateRow(u),
        if (!S.isAdmin)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Row(children: [const Icon(Lu.lock, size: 13, color: C.muted), const SizedBox(width: 6), Expanded(child: Text('You can only set your own rating — admins can fix anyone’s.', style: T.tiny))]),
          ),
        if (showSeries) ...[
          const SizedBox(height: 8),
          ToggleRow('It’s part of a series', series, (v) => setState(() => series = v), sub: 'Put the next part on the wheel right away', icon: Lu.film),
          if (series) Field('Next part', child: TextField(controller: next, decoration: const InputDecoration(hintText: 'Title of the next part'))),
        ],
      ],
    );
  }

  Widget _rateRow(User u) {
    final v = vals[u.id] ?? 0, mine = u.id == S.me?.id, can = S.isAdmin || mine;
    return Opacity(
      opacity: can ? 1 : 0.55,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
        decoration: BoxDecoration(color: mine ? const Color(0x0FF2C46D) : Colors.transparent, borderRadius: BorderRadius.circular(14), border: Border.all(color: mine ? const Color(0x33F2C46D) : Colors.transparent)),
        child: Row(children: [
          Avatar(u.id, size: 28),
          const SizedBox(width: 8),
          SizedBox(width: 78, child: Text(mine ? '${u.name} (you)' : u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(13.5))),
          Expanded(
            child: Slider(
              value: v,
              min: 0,
              max: 10,
              divisions: 20,
              onChanged: can
                  ? (x) {
                      if (x != v && S.haptics) HapticFeedback.selectionClick();
                      setState(() => vals[u.id] = x);
                    }
                  : null,
            ),
          ),
          SizedBox(width: 36, child: Text(v > 0 ? fmt(v) : '—', textAlign: TextAlign.right, style: T.serifS(22, c: v > 0 ? C.gold : C.muted))),
        ]),
      ),
    );
  }

  Future<void> _save() async {
    final m = widget.m;
    final ratings = <String, double>{};
    vals.forEach((k, v) {
      if (v > 0 && (S.isAdmin || k == S.me?.id)) ratings[k] = v;
    });
    setState(() => busy = true);
    try {
      if (widget.mode == 'watch') {
        final n = series && m.collectionId == null ? next.text.trim() : '';
        await S.act('item.watch', {'id': m.id, 'ratings': ratings, 'next_title': n.isEmpty ? null : n});
        S.skipped.removeWhere((id) => id == m.id || id == 'c:${m.collectionId}');
        S.toast(n.isNotEmpty ? 'Watched! “$n” is on the wheel now' : 'Marked as watched');
      } else {
        await S.act('item.rate', {'id': m.id, 'ratings': ratings});
        final me = ratings[S.me?.id];
        S.toast(S.isAdmin ? 'Ratings saved' : me != null ? 'You rated it ${fmt(me)}' : 'Your rating was removed');
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => busy = false);
    }
  }
}

/* ---------- add / edit movie ---------- */
Future<void> openAddMovie(BuildContext context, {Item? edit, Map<String, dynamic>? prefill}) =>
    openSheet(context, (ctx) => _MovieForm(edit: edit, prefill: prefill ?? const {}));

class _MovieForm extends StatefulWidget {
  const _MovieForm({this.edit, required this.prefill});
  final Item? edit;
  final Map<String, dynamic> prefill;
  @override
  State<_MovieForm> createState() => _MovieFormState();
}

class _MovieFormState extends State<_MovieForm> {
  late final m = widget.edit;
  late final title = TextEditingController(text: m?.title ?? '${widget.prefill['title'] ?? ''}');
  late final year = TextEditingController(text: m?.year ?? '${widget.prefill['year'] ?? ''}');
  late final poster = TextEditingController(text: m?.posterUrl ?? '${widget.prefill['poster_url'] ?? ''}');
  late final note = TextEditingController(text: m?.note ?? '');
  late String by = m != null ? (m!.recommendedBy ?? '') : '${widget.prefill['recommended_by'] ?? S.me?.id ?? ''}';
  late String colId = m?.collectionId ?? '${widget.prefill['collection_id'] ?? ''}';
  late bool recSeen = m?.recSeen ?? widget.prefill['rec_seen'] == true;
  late bool notify = m?.notify ?? true;
  late bool series = m?.series ?? false;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    poster.addListener(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final editable = m == null || S.canEditItem(m!);
    return SheetBody(
      title: m == null ? 'Add a movie' : editable ? 'Edit movie' : 'Movie details',
      actions: [
        if (m != null && editable)
          Btn('Delete', icon: Lu.trash2, kind: BtnKind.danger, onTap: () async {
            final nav = Navigator.of(context);
            if (!await confirmBox(context, 'Remove “${m!.title}”?', 'It disappears from the list for everyone. You can undo this from the Log.', 'Remove')) return;
            if (await S.tryAct('item.delete', {'id': m!.id})) {
              nav.pop();
              S.toast('Removed');
            }
          }),
        if (editable) Btn(m == null ? 'Add' : 'Save', kind: BtnKind.gold, busy: busy, onTap: _save) else Btn('Close', onTap: () => Navigator.pop(context)),
      ],
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Poster(poster.text.trim().isEmpty ? null : poster.text.trim(), width: 72, icon: Lu.image),
          const SizedBox(width: 14),
          Expanded(
            child: Column(children: [
              Field('Title', child: TextField(controller: title, enabled: editable, autofocus: m == null, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Movie title'))),
              Field('Year', child: TextField(controller: year, enabled: editable, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'e.g. 2014'))),
            ]),
          ),
        ]),
        Field('Poster link', hint: '(optional)', child: TextField(controller: poster, enabled: editable, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://…'))),
        Field('Recommended by', child: PickerField(title: 'Recommended by', value: by, enabled: editable, options: crewOptions(), onChanged: (v) => setState(() => by = v))),
        Field('Collection', hint: '(optional)', child: PickerField(title: 'Collection', value: colId, enabled: editable, options: colOptions(), placeholder: 'No collection', onChanged: (v) => setState(() => colId = v))),
        Field('Note', hint: '(optional)', child: TextField(controller: note, enabled: editable, maxLines: 3, minLines: 1, decoration: const InputDecoration(hintText: 'Why should we watch it?'))),
        ToggleRow('The recommender has seen it before', recSeen, editable ? (v) => setState(() => recSeen = v) : null, icon: Lu.eye),
        ToggleRow('Invite the recommender to the watch party', notify, editable ? (v) => setState(() => notify = v) : null, icon: Lu.bell),
        if (colId.isEmpty) ToggleRow('Part of a series', series, editable ? (v) => setState(() => series = v) : null, sub: 'When it’s watched, the next part can go on the wheel', icon: Lu.film),
      ],
    );
  }

  Future<void> _save() async {
    if (title.text.trim().isEmpty) {
      S.toast('Type a title', 'err');
      return;
    }
    final fields = {
      'title': title.text,
      'year': year.text,
      'poster_url': poster.text,
      'note': note.text,
      'recommended_by': by.isEmpty ? null : by,
      'collection_id': colId.isEmpty ? null : colId,
      'rec_seen': recSeen,
      'notify': notify,
      'series': series,
    };
    setState(() => busy = true);
    try {
      if (m != null) {
        await S.act('item.update', {'id': m!.id, 'fields': fields});
        S.toast('Saved');
      } else {
        await S.act('item.add', fields);
        S.toast('Added “${title.text.trim()}”');
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => busy = false);
    }
  }
}

/* ---------- collections ---------- */
Future<void> openColEditor(BuildContext context, {Collection? edit}) => openSheet(context, (ctx) => _ColForm(edit: edit), full: true);

class _ColForm extends StatefulWidget {
  const _ColForm({this.edit});
  final Collection? edit;
  @override
  State<_ColForm> createState() => _ColFormState();
}

class _ColFormState extends State<_ColForm> {
  late final c = widget.edit;
  late final name = TextEditingController(text: c?.name ?? '');
  late final poster = TextEditingController(text: c?.posterUrl ?? '');
  late final note = TextEditingController(text: c?.note ?? '');
  late final movies = TextEditingController(text: c == null ? '' : S.colItems(c!.id).map((m) => m.title).join('\n'));
  late String by = c?.recommendedBy ?? S.me?.id ?? '';
  late bool onWheel = c?.onWheel ?? true, recSeen = c?.recSeen ?? false, notify = c?.notify ?? true;
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final editable = c == null || S.canEditCol(c!);
    final singles = S.items.where((m) => m.isPool && m.collectionId == null).toList();
    return SheetBody(
      title: c == null ? 'New collection' : editable ? 'Edit collection' : 'Collection',
      sub: 'A collection takes one spot on the wheel and plays its movies in order.',
      actions: [
        if (c != null && editable)
          Btn('Delete', icon: Lu.trash2, kind: BtnKind.danger, onTap: () async {
            final nav = Navigator.of(context);
            if (!await confirmBox(context, 'Delete “${c!.name}”?', 'The collection goes away. Its movies stay on the list as single movies. You can undo this from the Log.', 'Delete')) return;
            if (await S.tryAct('collection.delete', {'id': c!.id})) {
              nav.pop();
              S.toast('Collection deleted');
            }
          }),
        if (editable) Btn(c == null ? 'Create' : 'Save', kind: BtnKind.gold, busy: busy, onTap: _save) else Btn('Close', onTap: () => Navigator.pop(context)),
      ],
      children: [
        Field('Name', child: TextField(controller: name, enabled: editable, autofocus: c == null, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'e.g. The Lord of the Rings'))),
        Field('Movies, in order', hint: 'one per line', child: TextField(controller: movies, enabled: editable, maxLines: 9, minLines: 4, decoration: const InputDecoration(hintText: 'The Fellowship of the Ring\nThe Two Towers\nThe Return of the King'))),
        if (editable && singles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: PickerField(
              title: 'Add a movie from the list',
              value: '',
              placeholder: 'Add a movie already on the list…',
              options: [for (final m in singles) PickOption(m.id, m.title, leading: Poster(m.posterUrl, width: 26, radius: 5), sub: S.uname(m.recommendedBy))],
              onChanged: (id) {
                final m = S.itemById(id);
                if (m == null) return;
                final t = movies.text.trimRight();
                movies.text = t.isEmpty ? m.title : '$t\n${m.title}';
                setState(() {});
              },
            ),
          ),
        Field('Recommended by', child: PickerField(title: 'Recommended by', value: by, enabled: editable, options: crewOptions(none: false), onChanged: (v) => setState(() => by = v))),
        Field('Poster link', hint: '(optional)', child: TextField(controller: poster, enabled: editable, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://…'))),
        Field('Note', hint: '(optional)', child: TextField(controller: note, enabled: editable, maxLines: 3, minLines: 1)),
        ToggleRow('On the wheel', onWheel, editable ? (v) => setState(() => onWheel = v) : null, icon: Lu.ferrisWheel),
        ToggleRow('The recommender has seen them', recSeen, editable ? (v) => setState(() => recSeen = v) : null, icon: Lu.eye),
        ToggleRow('Invite the recommender', notify, editable ? (v) => setState(() => notify = v) : null, icon: Lu.bell),
      ],
    );
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty) {
      S.toast('Give it a name', 'err');
      return;
    }
    final titles = movies.text.split(RegExp(r'\r?\n')).map((l) => l.replaceFirst(RegExp(r'^\s*(?:[-*•]|\d+[.)])\s+'), '').trim()).where((l) => l.isNotEmpty).toList();
    final cur = c == null ? <Item>[] : S.colItems(c!.id);
    final used = <String>{};
    final list = <Map<String, dynamic>>[];
    for (var i = 0; i < titles.length; i++) {
      final t = titles[i];
      Item? hit;
      for (final m in cur) {
        if (!used.contains(m.id) && m.title.toLowerCase() == t.toLowerCase()) {
          hit = m;
          break;
        }
      }
      if (hit == null && i < cur.length && !used.contains(cur[i].id) && !titles.any((x) => x.toLowerCase() == cur[i].title.toLowerCase())) hit = cur[i];
      if (hit == null) {
        for (final m in S.items) {
          if (!used.contains(m.id) && m.isPool && m.collectionId == null && m.title.toLowerCase() == t.toLowerCase()) {
            hit = m;
            break;
          }
        }
      }
      if (hit != null) used.add(hit.id);
      list.add(hit != null ? {'id': hit.id, 'title': t} : {'title': t});
    }
    setState(() => busy = true);
    try {
      await S.act('collection.save', {
        'id': c?.id,
        'name': name.text,
        'poster_url': poster.text,
        'note': note.text,
        'recommended_by': by,
        'on_wheel': onWheel,
        'rec_seen': recSeen,
        'notify': notify,
        'movies': list,
      });
      S.toast(c == null ? 'Collection created' : 'Collection saved');
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => busy = false);
    }
  }
}

/// Saves a collection's movie list (used by the collection page).
Future<bool> saveColMovies(Collection c, List<Map<String, dynamic>> movies, String label) => S.tryAct('collection.save', {
      'id': c.id,
      'name': c.name,
      'poster_url': c.posterUrl,
      'note': c.note,
      'recommended_by': c.recommendedBy,
      'on_wheel': c.onWheel,
      'rec_seen': c.recSeen,
      'notify': c.notify,
      'movies': movies,
    });

/* ---------- paste a list ---------- */
Future<void> openImport(BuildContext context) => openSheet(context, (ctx) => const _ImportSheet(), full: true);

class _ImportSheet extends StatefulWidget {
  const _ImportSheet();
  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  final text = TextEditingController();
  String by = S.me?.id ?? '';
  bool recSeen = false, notify = true, busy = false;

  List<Map<String, dynamic>> _rows() {
    return text.text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.replaceFirst(RegExp(r'^\s*(?:[-*•]|\d+[.)])\s+'), '').trim())
        .where((l) => l.isNotEmpty)
        .map((l) {
      final p = S.parseEntry(l);
      return {'title': p['title'], 'recommended_by': p['recommended_by'] ?? (by.isEmpty ? null : by)};
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows();
    final names = rows.map((r) => S.uname(r['recommended_by'] as String?)).toSet().toList();
    return SheetBody(
      title: 'Paste a list',
      sub: 'One movie per line. Write “Title - Name” to set who recommended each one.',
      actions: [
        Btn('Cancel', kind: BtnKind.ghost, onTap: () => Navigator.pop(context)),
        Btn(rows.isEmpty ? 'Add' : 'Add ${rows.length}', kind: BtnKind.gold, busy: busy, onTap: rows.isEmpty ? null : _save),
      ],
      children: [
        TextField(controller: text, maxLines: 12, minLines: 6, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Inception - Alex\nParasite\nWhiplash - Sara')),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 14),
          child: Text(rows.isEmpty ? '' : '${plural(rows.length, 'movie')} · from ${names.take(4).join(', ')}${names.length > 4 ? '…' : ''}', style: T.small),
        ),
        Field('Everything else is recommended by', child: PickerField(title: 'Recommended by', value: by, options: crewOptions(), onChanged: (v) => setState(() => by = v))),
        ToggleRow('They’ve seen these before', recSeen, (v) => setState(() => recSeen = v), icon: Lu.eye),
        ToggleRow('Invite the recommenders', notify, (v) => setState(() => notify = v), icon: Lu.bell),
      ],
    );
  }

  Future<void> _save() async {
    final rows = _rows();
    final existing = S.pool.map((m) => m.title.toLowerCase()).toSet();
    final fresh = rows.where((r) => existing.add('${r['title']}'.toLowerCase())).toList();
    final dup = rows.length - fresh.length;
    if (fresh.isEmpty) {
      S.toast('All of those are already on the list', 'err');
      return;
    }
    setState(() => busy = true);
    try {
      await S.act('items.bulkAdd', {'lines': fresh, 'rec_seen': recSeen, 'notify': notify});
      S.toast('Added ${plural(fresh.length, 'movie')}${dup > 0 ? ' · skipped $dup already on the list' : ''}');
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => busy = false);
    }
  }
}

/* ---------- edit the whole list as text (the website's live list) ---------- */
Future<void> openEntriesEditor(BuildContext context) => openSheet(context, (ctx) => const _EntriesSheet(), full: true);

class _EntriesSheet extends StatefulWidget {
  const _EntriesSheet();
  @override
  State<_EntriesSheet> createState() => _EntriesSheetState();
}

class _EntriesSheetState extends State<_EntriesSheet> {
  late final text = TextEditingController(text: S.entriesText);
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    return SheetBody(
      title: 'Edit the list as text',
      sub: 'One movie per line, “Title - Name” for the recommender. Removing a line removes the movie; collections aren’t listed here.',
      actions: [
        Btn('Cancel', kind: BtnKind.ghost, onTap: () => Navigator.pop(context)),
        Btn('Save', kind: BtnKind.gold, busy: busy, onTap: () async {
          setState(() => busy = true);
          final ok = await S.savePoolText(text.text);
          if (!mounted) return;
          if (ok) {
            S.toast('List saved');
            Navigator.pop(context);
          } else {
            setState(() => busy = false);
          }
        }),
      ],
      children: [TextField(controller: text, maxLines: 22, minLines: 10, style: T.s(14.5, h: 1.5))],
    );
  }
}
