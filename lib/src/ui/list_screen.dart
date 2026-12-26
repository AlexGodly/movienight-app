import 'dart:convert';

import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'movie_widgets.dart';
import 'queue_view.dart';
import 'sheets.dart';
import 'widgets.dart';

/* ---------- sort & filters (same options as the website) ---------- */
const lfDefault = {'sort': 'default', 'by': '', 'seen': '', 'inv': '', 'rated': '', 'place': ''};
Map<String, String> get lf {
  final raw = S.prefs?.getString('set.lf');
  final out = Map<String, String>.from(lfDefault);
  if (raw != null) {
    try {
      (jsonDecode(raw) as Map).forEach((k, v) => out['$k'] = '$v');
    } catch (_) {}
  }
  return out;
}

Future<void> setLf(Map<String, String> v) => S.setPref('set.lf', jsonEncode(v));
int lfActive() => ['by', 'seen', 'inv', 'rated', 'place'].where((k) => (lf[k] ?? '').isNotEmpty).length;

bool movieFilter(Item m, Map<String, String> f) {
  final me = S.me?.id;
  final by = f['by']!;
  if (by.isNotEmpty && (by == 'none' ? (m.recommendedBy != null && S.user(m.recommendedBy) != null) : m.recommendedBy != by)) return false;
  final seen = S.seenIds(m);
  switch (f['seen']) {
    case 'me':
      if (!seen.contains(me)) return false;
    case 'notme':
      if (seen.contains(me)) return false;
    case 'nobody':
      if (seen.isNotEmpty) return false;
    case 'someone':
      if (seen.isEmpty) return false;
  }
  final inv = S.inviteIds(m);
  switch (f['inv']) {
    case 'me':
      if (!inv.contains(me)) return false;
    case 'notme':
      if (inv.contains(me)) return false;
    case 'any':
      if (inv.isEmpty) return false;
  }
  switch (f['rated']) {
    case 'me':
      if (S.myRating(m) == 0) return false;
    case 'notme':
      if (S.myRating(m) > 0) return false;
    case 'any':
      if (S.ratingCount(m) == 0) return false;
    case 'none':
      if (S.ratingCount(m) > 0) return false;
  }
  final place = f['place']!;
  if (place.isNotEmpty) {
    final key = m.collectionId != null ? 'c:${m.collectionId}' : m.id;
    final isNext = m.collectionId == null || S.nextOf(m.collectionId!)?.id == m.id;
    if (place == 'col' && m.collectionId == null) return false;
    if (place == 'single' && m.collectionId != null) return false;
    if (place == 'wheel' && !(S.isOnWheel(key) && isNext)) return false;
    if (place == 'queue' && !(S.queueNo(key) > 0 && isNext)) return false;
  }
  return true;
}

int _byTitle(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

List<Item> sortMovies(List<Item> list, String sort) {
  double num(double? v) => v == null || v == 0 ? double.negativeInfinity : v;
  final out = [...list];
  switch (sort) {
    case 'az':
      out.sort((a, b) => _byTitle(a.title, b.title));
    case 'za':
      out.sort((a, b) => _byTitle(b.title, a.title));
    case 'avg':
      out.sort((a, b) {
        final c = num(S.avgOf(b)).compareTo(num(S.avgOf(a)));
        if (c != 0) return c;
        final d = S.ratingCount(b) - S.ratingCount(a);
        return d != 0 ? d : _byTitle(a.title, b.title);
      });
    case 'mine':
      out.sort((a, b) {
        final c = num(S.myRating(b)).compareTo(num(S.myRating(a)));
        return c != 0 ? c : _byTitle(a.title, b.title);
      });
    case 'new':
      out.sort((a, b) => ts(b.addedAt) - ts(a.addedAt));
    case 'old':
      out.sort((a, b) => ts(a.addedAt) - ts(b.addedAt));
    case 'year':
      out.sort((a, b) {
        final c = (int.tryParse(b.year) ?? -1) - (int.tryParse(a.year) ?? -1);
        return c != 0 ? c : _byTitle(a.title, b.title);
      });
    case 'seen':
      out.sort((a, b) {
        final c = S.seenIds(b).length - S.seenIds(a).length;
        return c != 0 ? c : _byTitle(a.title, b.title);
      });
    case 'invites':
      out.sort((a, b) {
        final c = S.inviteIds(b).length - S.inviteIds(a).length;
        return c != 0 ? c : _byTitle(a.title, b.title);
      });
  }
  return out;
}

class ListScreen extends StatefulWidget {
  const ListScreen({super.key, required this.tab});
  final ValueNotifier<String> tab;
  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  String q = '';
  final selMovies = <String>{}, selCols = <String>{};
  final _search = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: widget.tab,
      builder: (context, tab, _) => Live(builder: (context) {
        final all = S.items.where((m) => m.isPool).toList();
        final f = lf;
        final query = q.toLowerCase();
        bool match(Item m) => (query.isEmpty || m.title.toLowerCase().contains(query) || S.uname(m.recommendedBy).toLowerCase().contains(query)) && movieFilter(m, f);
        final movies = sortMovies(all.where(match).toList(), f['sort']!);
        final fb = f['by']!;
        var cols = S.collections
            .where((c) => (query.isEmpty || c.name.toLowerCase().contains(query) || S.colItems(c.id).any((m) => m.title.toLowerCase().contains(query))) && (fb.isEmpty || (fb == 'none' ? S.user(c.recommendedBy) == null : c.recommendedBy == fb)))
            .toList();
        switch (f['sort']) {
          case 'az':
            cols.sort((a, b) => _byTitle(a.name, b.name));
          case 'za':
            cols.sort((a, b) => _byTitle(b.name, a.name));
          case 'new':
            cols.sort((a, b) => ts(b.addedAt) - ts(a.addedAt));
          case 'old':
            cols.sort((a, b) => ts(a.addedAt) - ts(b.addedAt));
        }
        selMovies.removeWhere((id) => S.itemById(id)?.isPool != true);
        selCols.removeWhere((id) => S.col(id) == null);
        final sel = tab == 'movies' ? selMovies : tab == 'collections' ? selCols : null;
        final selecting = sel != null && sel.isNotEmpty;
        return Stack(children: [
          CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverList.list(children: [
                Seg<String>(
                  value: tab,
                  expand: true,
                  items: [('movies', 'Movies', Lu.film, all.length), ('collections', 'Collections', Lu.libraryBig, S.collections.length), ('queue', 'Queue', Lu.listOrdered, null)],
                  onChanged: (v) => widget.tab.value = v,
                ),
                const SizedBox(height: 12),
                if (tab != 'queue') ...[
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: (v) => setState(() => q = v.trim()),
                        decoration: InputDecoration(
                          hintText: tab == 'movies' ? 'Search movies or people…' : 'Search collections…',
                          prefixIcon: const Icon(Lu.search, size: 18),
                          suffixIcon: q.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Lu.x, size: 16),
                                  onPressed: () {
                                    _search.clear();
                                    setState(() => q = '');
                                  }),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _FilterButton(movies: tab == 'movies'),
                    const SizedBox(width: 8),
                    const ViewToggle(),
                  ]),
                  const SizedBox(height: 10),
                  if (!S.isViewer)
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (tab == 'movies') Btn('Add a movie', icon: Lu.plus, kind: BtnKind.gold, small: true, onTap: () => openAddMovie(context)),
                      if (tab == 'movies') Btn('Paste a list', icon: Lu.clipboardList, small: true, onTap: () => openImport(context)),
                      if (tab == 'collections') Btn('New collection', icon: Lu.plus, kind: BtnKind.gold, small: true, onTap: () => openColEditor(context)),
                      Btn('Select', icon: Lu.circleCheck, small: true, kind: BtnKind.ghost, onTap: () => _toast(context)),
                    ]),
                  const SizedBox(height: 12),
                ],
              ]),
            ),
            if (tab == 'queue')
              const SliverToBoxAdapter(child: QueueView())
            else if (tab == 'movies')
              ..._movies(movies, all.isEmpty, selecting)
            else
              ..._cols(cols, selecting),
            const SliverToBoxAdapter(child: SizedBox(height: 140)),
          ]),
          if (selecting) Positioned(left: 12, right: 12, bottom: 12, child: SafeArea(top: false, child: _batchBar(context, tab, sel, movies, cols))),
        ]);
      }),
    );
  }

  void _toast(BuildContext context) => S.toast('Long-press a ${widget.tab.value == 'movies' ? 'movie' : 'collection'} to start selecting');

  List<Widget> _movies(List<Item> movies, bool none, bool selecting) {
    if (none) return [const SliverToBoxAdapter(child: EmptyState('No movies yet', 'Add one, or paste a whole list.'))];
    if (movies.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState('No matches', 'Try another search${lfActive() > 0 ? ' or clear the filters' : ''}.', icon: Lu.search,
              action: lfActive() > 0 ? Btn('Clear filters', small: true, onTap: () => setLf({'sort': lf['sort']!})) : null),
        ),
      ];
    }
    void toggle(Item m) => setState(() => selMovies.contains(m.id) ? selMovies.remove(m.id) : selMovies.add(m.id));
    if (S.grid) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(child: MovieGrid(movies, selected: selecting ? selMovies : null, onSelect: toggle)),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.separated(
          itemCount: movies.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) => MovieRow(movies[i], selected: selecting ? selMovies.contains(movies[i].id) : null, onSelect: () => toggle(movies[i])),
        ),
      ),
    ];
  }

  List<Widget> _cols(List<Collection> cols, bool selecting) {
    if (S.collections.isEmpty) return [const SliverToBoxAdapter(child: EmptyState('No collections yet', 'Group a series so it takes one spot on the wheel and plays in order.', icon: Lu.libraryBig))];
    if (cols.isEmpty) return [const SliverToBoxAdapter(child: EmptyState('No matches', 'Try another search or clear the filter.', icon: Lu.search))];
    void toggle(Collection c) => setState(() => selCols.contains(c.id) ? selCols.remove(c.id) : selCols.add(c.id));
    if (S.grid) {
      final w = MediaQuery.sizeOf(context).width;
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: (w / 150).floor().clamp(2, 8), mainAxisSpacing: 16, crossAxisSpacing: 12, childAspectRatio: 0.53),
            itemCount: cols.length,
            itemBuilder: (_, i) => CollectionCard(cols[i], tile: true, selected: selecting ? selCols.contains(cols[i].id) : null, onSelect: () => toggle(cols[i])),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.separated(
          itemCount: cols.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) => CollectionCard(cols[i], selected: selecting ? selCols.contains(cols[i].id) : null, onSelect: () => toggle(cols[i])),
        ),
      ),
    ];
  }

  Widget _batchBar(BuildContext context, String tab, Set<String> sel, List<Item> visibleMovies, List<Collection> visibleCols) {
    final n = sel.length, viewer = S.isViewer, admin = S.isAdmin;
    final movies = tab == 'movies';
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(color: const Color(0xF51D1D25), borderRadius: BorderRadius.circular(20), border: Border.all(color: C.line2), boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 30, offset: Offset(0, 10))]),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('$n selected', style: T.s(15, w: FontWeight.w600)),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() => movies ? selMovies.addAll(visibleMovies.map((m) => m.id)) : selCols.addAll(visibleCols.map((c) => c.id))),
              child: Text('Select all ${movies ? visibleMovies.length : visibleCols.length}', style: T.s(13, c: C.gold)),
            ),
            IconBtn(Lu.x, size: 34, onTap: () => setState(sel.clear)),
          ]),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              if (movies) ...[
                Btn('Invite me', icon: Lu.bell, small: true, onTap: () => _run('invite')),
                const SizedBox(width: 6),
                Btn('I’ve seen them', icon: Lu.eye, small: true, onTap: () => _run('seen')),
                if (!viewer) ...[
                  const SizedBox(width: 6),
                  Btn('To collection', icon: Lu.libraryBig, small: true, onTap: () async {
                    final id = await openSheet<String>(context, (ctx) => _PickList(title: 'Add to collection', options: colOptions().where((o) => o.id.isNotEmpty).toList()), full: true);
                    if (id != null) _run('tocol', id);
                  }),
                  const SizedBox(width: 6),
                  Btn('Recommender', icon: Lu.user, small: true, onTap: () async {
                    final id = await openSheet<String>(context, (ctx) => _PickList(title: 'Recommended by', options: crewOptions(none: false)), full: true);
                    if (id != null) _run('by', id);
                  }),
                ],
              ] else if (!viewer) ...[
                Btn('On wheel', icon: Lu.ferrisWheel, small: true, onTap: () => _run('on')),
                const SizedBox(width: 6),
                Btn('Off wheel', small: true, onTap: () => _run('off')),
              ],
              if (admin && S.hasQueue) ...[
                const SizedBox(width: 6),
                Btn('To wheel', icon: Lu.ferrisWheel, small: true, onTap: () => _run('towheel')),
                const SizedBox(width: 6),
                Btn('To queue', icon: Lu.hourglass, small: true, onTap: () => _run('toqueue')),
              ],
              if (!viewer) ...[
                const SizedBox(width: 6),
                Btn(movies ? 'Remove' : 'Delete', icon: Lu.trash2, small: true, kind: BtnKind.danger, onTap: () => _run('remove')),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _run(String kind, [String? arg]) async {
    final tab = widget.tab.value;
    List<Map<String, dynamic>> ops = [];
    var label = '';
    if (tab == 'movies') {
      final movies = selMovies.map(S.itemById).whereType<Item>().toList();
      final mine = movies.where(S.canEditItem).toList();
      switch (kind) {
        case 'invite':
          ops = [for (final m in movies.where((m) => !S.meIn(S.inviteIds(m)))) {'op': 'item.invite', 'payload': {'id': m.id, 'want': true}}];
          label = 'wants to be invited to ${plural(movies.length, 'movie')}';
        case 'seen':
          ops = [for (final m in movies.where((m) => !S.meIn(S.seenIds(m)))) {'op': 'item.seen', 'payload': {'id': m.id, 'seen': true}}];
          label = 'has seen ${plural(movies.length, 'movie')} before';
        case 'tocol':
          ops = [for (final m in mine.where((m) => m.collectionId != arg)) {'op': 'item.update', 'payload': {'id': m.id, 'fields': {'collection_id': arg}}}];
          label = 'added ${plural(ops.length, 'movie')} to “${S.col(arg)?.name}”';
        case 'by':
          ops = [for (final m in mine) {'op': 'item.update', 'payload': {'id': m.id, 'fields': {'recommended_by': arg}}}];
          label = 'set ${S.uname(arg)} as the recommender of ${plural(ops.length, 'movie')}';
        case 'remove':
          if (!await confirmBox(context, 'Remove ${plural(mine.length, 'movie')}?', 'They disappear from the list for everyone. You can undo this from the Log.', 'Remove')) return;
          ops = [for (final m in mine) {'op': 'item.delete', 'payload': {'id': m.id}}];
          label = 'removed ${plural(mine.length, 'movie')}';
      }
    } else {
      final cols = selCols.map(S.col).whereType<Collection>().toList();
      final mine = cols.where(S.canEditCol).toList();
      switch (kind) {
        case 'on':
        case 'off':
          ops = [for (final c in mine.where((c) => c.onWheel != (kind == 'on'))) {'op': 'collection.toggle', 'payload': {'id': c.id, 'on_wheel': kind == 'on'}}];
          label = '${kind == 'on' ? 'put' : 'took'} ${plural(mine.length, 'collection')} ${kind == 'on' ? 'on' : 'off'} the wheel';
        case 'remove':
          if (!await confirmBox(context, 'Delete ${plural(mine.length, 'collection')}?', 'Their movies stay on the list as single movies. You can undo this from the Log.', 'Delete')) return;
          ops = [for (final c in mine) {'op': 'collection.delete', 'payload': {'id': c.id}}];
          label = 'deleted ${plural(mine.length, 'collection')}';
      }
    }
    if (kind == 'towheel' || kind == 'toqueue') {
      final keys = tab == 'movies' ? selMovies.toList() : selCols.map((id) => 'c:$id').toList();
      final plan = S.planMove(keys, kind == 'towheel' ? 'wheel' : 'queue');
      if (plan == null) {
        S.toast('Those aren’t in the wheel/queue (collection movies follow their collection)', 'err');
        return;
      }
      if (plan.blocked) {
        S.toast(roomMsg, 'err');
        return;
      }
      final k = S.queueEntries().where((e) => keys.contains(e.id)).length;
      ops = [{'op': 'queue.set', 'payload': plan.payload()}];
      label = kind == 'towheel' ? 'put $k on the wheel' : 'sent $k to the queue';
    }
    if (ops.isEmpty) {
      S.toast(S.isViewer ? 'Nothing to change' : 'Nothing to change — already done, or not yours to edit');
      return;
    }
    if (await S.tryAct('batch', {'ops': ops, 'label': label})) {
      S.toast('Done: $label');
      setState(() {
        selMovies.clear();
        selCols.clear();
      });
    }
  }
}

class _PickList extends StatelessWidget {
  const _PickList({required this.title, required this.options});
  final String title;
  final List<PickOption> options;
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Align(alignment: Alignment.centerLeft, child: Text(title, style: T.serifS(26)))),
        Expanded(
          child: ListView(children: [
            for (final o in options) ListTile(leading: o.leading, title: Text(o.label, style: T.s(15)), subtitle: o.sub == null ? null : Text(o.sub!, style: T.tiny), onTap: () => Navigator.pop(context, o.id)),
          ]),
        ),
      ]);
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.movies});
  final bool movies;
  @override
  Widget build(BuildContext context) {
    final n = movies ? lfActive() : ((lf['by'] ?? '').isNotEmpty ? 1 : 0);
    final sorted = lf['sort'] != 'default';
    return Stack(clipBehavior: Clip.none, children: [
      IconBtn(Lu.slidersHorizontal, size: 44, color: n > 0 || sorted ? C.gold : null, onTap: () => openSheet(context, (ctx) => _FilterSheet(movies: movies))),
      if (n > 0) Positioned(right: -3, top: -3, child: CountPill(n)),
    ]);
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.movies});
  final bool movies;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late Map<String, String> f = lf;
  void put(String k, String v) {
    setState(() => f[k] = v);
    setLf(f);
  }

  Widget _chips(String k, List<(String, String)> opts) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (v, label) in opts)
          ChoiceChip(
            label: Text(label),
            selected: f[k] == v,
            onSelected: (_) => put(k, v),
            labelStyle: T.s(13.5, c: f[k] == v ? C.ink : C.text, w: FontWeight.w500),
            selectedColor: C.gold,
            backgroundColor: C.panel,
            side: BorderSide(color: f[k] == v ? C.gold : C.line2),
            showCheckmark: false,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final movies = widget.movies;
    final sorts = movies
        ? const [('default', 'List order'), ('az', 'Title A → Z'), ('za', 'Title Z → A'), ('avg', 'Best average'), ('mine', 'My rating'), ('new', 'Newest added'), ('old', 'Oldest added'), ('year', 'Release year'), ('seen', 'Most seen before'), ('invites', 'Most invites')]
        : const [('default', 'List order'), ('az', 'Name A → Z'), ('za', 'Name Z → A'), ('new', 'Newest added'), ('old', 'Oldest added')];
    return SheetBody(
      title: 'Sort & filter',
      actions: [
        Btn('Clear filters', kind: BtnKind.ghost, onTap: () {
          setState(() => f = {...lfDefault, 'sort': f['sort']!});
          setLf(f);
        }),
        Btn('Done', kind: BtnKind.gold, onTap: () => Navigator.pop(context)),
      ],
      children: [
        Text('Sort by', style: T.s(13, c: C.muted, w: FontWeight.w600)),
        const SizedBox(height: 8),
        _chips('sort', sorts),
        const SizedBox(height: 18),
        Text('Recommended by', style: T.s(13, c: C.muted, w: FontWeight.w600)),
        const SizedBox(height: 8),
        PickerField(
          title: 'Recommended by',
          value: f['by']!,
          options: [
            PickOption('', 'Anyone', leading: const Icon(Lu.users, size: 18, color: C.muted)),
            for (final u in S.users) PickOption(u.id, '${u.name}${u.id == S.me?.id ? ' (me)' : ''}', leading: Avatar(u.id, size: 26)),
            PickOption('none', 'No recommender', leading: const Icon(Lu.user, size: 18, color: C.muted)),
          ],
          onChanged: (v) => put('by', v),
        ),
        if (movies) ...[
          const SizedBox(height: 18),
          Text('Seen before', style: T.s(13, c: C.muted, w: FontWeight.w600)),
          const SizedBox(height: 8),
          _chips('seen', const [('', 'Any'), ('notme', 'I haven’t seen it'), ('me', 'I’ve seen it'), ('nobody', 'Nobody has'), ('someone', 'Someone has')]),
          const SizedBox(height: 18),
          Text('Invites', style: T.s(13, c: C.muted, w: FontWeight.w600)),
          const SizedBox(height: 8),
          _chips('inv', const [('', 'Any'), ('me', 'I asked'), ('notme', 'I didn’t ask'), ('any', 'Someone asked')]),
          const SizedBox(height: 18),
          Text('Ratings', style: T.s(13, c: C.muted, w: FontWeight.w600)),
          const SizedBox(height: 8),
          _chips('rated', const [('', 'Any'), ('notme', 'I haven’t rated'), ('me', 'I rated it'), ('any', 'Has ratings'), ('none', 'No ratings yet')]),
          const SizedBox(height: 18),
          Text('Where', style: T.s(13, c: C.muted, w: FontWeight.w600)),
          const SizedBox(height: 8),
          _chips('place', const [('', 'Anywhere'), ('wheel', 'On the wheel'), ('queue', 'In the queue'), ('col', 'In a collection'), ('single', 'Not in a collection')]),
        ],
      ],
    );
  }
}
