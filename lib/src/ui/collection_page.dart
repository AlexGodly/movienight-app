import 'package:flutter/material.dart';

import '../icons.dart';
import '../store.dart';
import '../theme.dart';
import 'charts.dart';
import 'movie_widgets.dart';
import 'nav.dart';
import 'sheets.dart';
import 'widgets.dart';

/// A plain back-button page used for profiles, collections and the log.
class SubPage extends StatelessWidget {
  const SubPage({super.key, required this.title, required this.body, this.actions});
  final String title;
  final Widget body;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Lu.chevronLeft), onPressed: () => Navigator.pop(context)),
          title: Text(title, style: T.serifS(24)),
          actions: actions,
        ),
        body: body,
      );
}

class CollectionPage extends StatefulWidget {
  const CollectionPage({super.key, required this.cid});
  final String cid;
  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  String tab = 'all';
  @override
  Widget build(BuildContext context) {
    return Live(builder: (context) {
      final c = S.col(widget.cid);
      if (c == null) return const SubPage(title: 'Collection', body: EmptyState('Collection not found', 'It may have been deleted.', icon: Lu.libraryBig));
      final list = S.colItems(c.id), done = list.where((m) => m.isWatched).toList(), next = S.nextOf(c.id), st = colStatus(c);
      final editable = S.canEditCol(c), admin = S.isAdmin;
      final purl = c.posterUrl ?? list.map((m) => m.posterUrl).whereType<String>().firstOrNull;
      final scored = [for (final m in done) if (S.avgOf(m) != null) (m: m, a: S.avgOf(m)!)];
      final avg = scored.isEmpty ? null : scored.map((x) => x.a).reduce((a, b) => a + b) / scored.length;
      final best = scored.isEmpty ? null : (scored.toList()..sort((a, b) => b.a.compareTo(a.a))).first;
      final shown = list.where((m) => tab == 'all' || (tab == 'watched' ? m.isWatched : !m.isWatched)).toList();
      final onWh = S.isOnWheel('c:${c.id}');
      return SubPage(
        title: c.name,
        actions: [if (editable) IconButton(icon: const Icon(Lu.pencil, size: 20), onPressed: () => openColEditor(context, edit: c))],
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 60), children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Poster(purl, width: 110, radius: 16, icon: Lu.libraryBig),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Kicker('Collection · ${plural(list.length, 'movie')}', icon: Lu.libraryBig),
                const SizedBox(height: 6),
                Text(c.name, style: T.serifS(30)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  UserLink(c.recommendedBy, onTap: () => openProfile(context, c.recommendedBy!)),
                  Pill(st.text, icon: st.icon, fg: st.color),
                ]),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(value: list.isEmpty ? 0 : done.length / list.length, minHeight: 7, backgroundColor: const Color(0x22FFFFFF)),
                ),
                const SizedBox(height: 6),
                Text('${done.length} of ${list.length} watched', style: T.small),
              ]),
            ),
          ]),
          if (c.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text('“${c.note}”', style: T.s(15, c: C.muted).copyWith(fontStyle: FontStyle.italic))),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (editable && next != null)
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('On the wheel', style: T.s(14)),
                  Switch(value: c.onWheel, onChanged: (v) => S.tryAct('collection.toggle', {'id': c.id, 'on_wheel': v})),
                ]),
              ),
            if (admin && c.onWheel && next != null && S.hasQueue)
              onWh
                  ? Btn('Send to queue', icon: Lu.hourglass, onTap: () => S.commitPlan(S.planMove(['c:${c.id}'], 'queue'), 'took “${c.name}” off the wheel'))
                  : Btn('Put on wheel', icon: Lu.ferrisWheel, kind: BtnKind.gold, onTap: () => S.commitPlan(S.planMove(['c:${c.id}'], 'wheel'), 'put “${c.name}” on the wheel')),
          ]),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.1,
            children: [
              _stat(avg == null ? '—' : fmt(avg), 'average score'),
              _stat(best?.m.title ?? '—', 'best part${best != null ? ' · ${fmt(best.a)}' : ''}', small: true),
              _stat('${list.length - done.length}', 'left to watch'),
              _stat(next?.title ?? (list.isNotEmpty ? 'All done' : '—'), 'next up', small: true),
            ],
          ),
          if (scored.length > 1) ...[
            const SizedBox(height: 14),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Score by part', style: T.s(15, w: FontWeight.w600)),
                const SizedBox(height: 12),
                BarChart([for (final x in scored) Bar(x.m.title, x.a, userColor(c.recommendedBy), tip: '${x.m.title}: ${fmt(x.a)} / 10')], max: 10),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: Seg<String>(
                value: tab,
                scroll: true,
                items: [('all', 'All', null, list.length), ('todo', 'To watch', Lu.play, list.length - done.length), ('watched', 'Watched', Lu.check, done.length)],
                onChanged: (v) => setState(() => tab = v),
              ),
            ),
            const SizedBox(width: 8),
            const ViewToggle(),
          ]),
          if (editable) ...[
            const SizedBox(height: 12),
            PickerField(
              title: 'Add a movie',
              value: '',
              placeholder: 'Add a movie from the list…',
              options: [for (final m in S.items.where((m) => m.isPool && m.collectionId == null)) PickOption(m.id, m.title, leading: Poster(m.posterUrl, width: 26, radius: 5), sub: S.uname(m.recommendedBy))],
              onChanged: (id) async {
                final m = S.itemById(id);
                if (m == null) return;
                if (await saveColMovies(c, [...list.map((x) => {'id': x.id, 'title': x.title}), {'id': m.id, 'title': m.title}], 'added a movie')) S.toast('Added “${m.title}” to ${c.name}');
              },
            ),
          ],
          const SizedBox(height: 12),
          if (shown.isEmpty)
            const EmptyState('Nothing here', 'No movies in this part of the collection.')
          else if (S.grid)
            MovieGrid(shown)
          else if (editable && tab == 'all')
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorder: (o, n) async {
                if (n > o) n--;
                final l = [...list];
                final m = l.removeAt(o);
                l.insert(n, m);
                if (await saveColMovies(c, [for (final x in l) {'id': x.id, 'title': x.title}], 'reordered')) S.toast('Order saved');
              },
              children: [
                for (var i = 0; i < shown.length; i++)
                  Padding(
                    key: ValueKey(shown[i].id),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      ReorderableDragStartListener(index: i, child: Padding(padding: const EdgeInsets.all(6), child: Column(children: [Text('${i + 1}', style: T.s(13, c: C.gold, w: FontWeight.w700)), const Icon(Lu.gripVertical, size: 18, color: C.muted)]))),
                      Expanded(child: MovieRow(shown[i])),
                    ]),
                  ),
              ],
            )
          else
            for (final m in shown) Padding(padding: const EdgeInsets.only(bottom: 10), child: MovieRow(m)),
        ]),
      );
    });
  }

  Widget _stat(String v, String label, {bool small = false}) => Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: small ? T.s(16, w: FontWeight.w600, c: C.gold) : T.serifS(28, c: C.gold)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.tiny),
        ]),
      );
}
