import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'nav.dart';
import 'sheets.dart';
import 'widgets.dart';

/// "You 8 · Avg 7.5 (3)" — everyone can rate any movie, before or after it's watched.
class RatePills extends StatelessWidget {
  const RatePills(this.m, {super.key, this.big = false});
  final Item m;
  final bool big;
  @override
  Widget build(BuildContext context) {
    if (m.isSeenOnly) return const SizedBox.shrink();
    final mine = S.myRating(m), a = S.avgOf(m), n = S.ratingCount(m);
    final fs = big ? 14.5 : 12.0;
    final pad = big ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8) : const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5);
    return Wrap(spacing: 6, runSpacing: 6, children: [
      GestureDetector(
        onTap: () => openWatch(context, m, 'rate'),
        child: Container(
          padding: pad,
          decoration: BoxDecoration(
            color: mine > 0 ? const Color(0x1FF2C46D) : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: mine > 0 ? const Color(0x80F2C46D) : C.line2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Lu.star, size: fs + 1, color: mine > 0 ? C.gold : C.muted),
            const SizedBox(width: 5),
            Text.rich(TextSpan(children: [
              TextSpan(text: mine > 0 ? 'You ' : 'Rate'),
              if (mine > 0) TextSpan(text: fmt(mine), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]), style: T.s(fs, c: mine > 0 ? C.gold : C.muted, w: FontWeight.w500)),
          ]),
        ),
      ),
      Container(
        padding: pad,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: C.line2)),
        child: Text.rich(TextSpan(children: [
          const TextSpan(text: 'Avg '),
          TextSpan(text: a == null ? '—' : fmt(a), style: TextStyle(fontWeight: FontWeight.w700, color: a == null ? C.muted : C.text)),
          if (n > 0) TextSpan(text: '  $n', style: TextStyle(fontSize: fs - 2, color: C.muted)),
        ]), style: T.s(fs, c: C.muted, w: FontWeight.w500)),
      ),
    ]);
  }
}

/// "Invite me" / "I've seen it before" — personal, never removes the movie from the wheel.
class MineToggles extends StatelessWidget {
  const MineToggles(this.m, {super.key, this.big = false, this.seenOnly = false});
  final Item m;
  final bool big, seenOnly;
  @override
  Widget build(BuildContext context) {
    final inv = S.meIn(S.inviteIds(m)), seen = S.meIn(S.seenIds(m));
    Widget tog(bool on, IconData ic, String label, String kind, Color c) => GestureDetector(
          onTap: () {
            tapHaptic();
            S.toggleMine(m, kind);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: big ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8) : const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
            decoration: BoxDecoration(
              color: on ? c.withValues(alpha: 0.13) : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? c.withValues(alpha: 0.5) : C.line2),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(ic, size: big ? 15 : 13, color: on ? c : C.muted),
              const SizedBox(width: 5),
              Text(label, style: T.s(big ? 14.5 : 12, c: on ? c : C.muted, w: FontWeight.w500)),
            ]),
          ),
        );
    return Wrap(spacing: 6, runSpacing: 6, children: [
      if (!seenOnly) tog(inv, inv ? Lu.bell : Lu.bellOff, inv ? 'I’m in' : 'Invite me', 'invite', C.gold),
      tog(seen, seen ? Lu.check : Lu.eye, seen ? 'Seen before' : 'I’ve seen it before', 'seen', C.blue),
    ]);
  }
}

class PeopleLine extends StatelessWidget {
  const PeopleLine(this.m, {super.key});
  final Item m;
  @override
  Widget build(BuildContext context) {
    final inv = S.inviteIds(m), seen = S.seenIds(m);
    if (inv.isEmpty && seen.isEmpty) return const SizedBox.shrink();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (inv.isNotEmpty) ...[const Icon(Lu.bell, size: 12, color: C.gold), const SizedBox(width: 3), AvatarStack(inv, size: 18), const SizedBox(width: 8)],
      if (seen.isNotEmpty) ...[const Icon(Lu.eye, size: 12, color: C.blue), const SizedBox(width: 3), AvatarStack(seen, size: 18)],
    ]);
  }
}

String movieMode(Item m) => m.isWatched ? 'history' : m.isSeenOnly ? 'seen' : 'pool';

Widget queueBadge(Item m) {
  if (!m.isPool || m.collectionId != null || !S.hasQueue) return const SizedBox.shrink();
  final qn = S.queueNo(m.id);
  if (qn == 0) return const SizedBox.shrink();
  return Pill('Queue #$qn', icon: Lu.hourglass);
}

/// One movie in a list (pool, watched or someone's seen list).
class MovieRow extends StatelessWidget {
  const MovieRow(this.m, {super.key, this.selected, this.onSelect});
  final Item m;
  final bool? selected;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final mode = movieMode(m);
    final c = S.col(m.collectionId);
    final a = S.avgOf(m), n = S.ratingCount(m);
    final selecting = selected != null;
    final sub = <Widget>[
      if (mode != 'seen') UserLink(m.recommendedBy, onTap: () => openProfile(context, m.recommendedBy!)),
      if (mode == 'history') Text(dateStr(m.watchedAt), style: T.tiny),
      if (mode == 'seen') Pill('Seen before · not on the list', icon: Lu.eye),
      if (c != null)
        Pill(mode == 'pool' ? '${c.name} · part ${S.colItems(c.id).indexOf(m) + 1}' : c.name, icon: Lu.libraryBig, fg: C.gold, onTap: () => openCollection(context, c.id)),
      if (m.series && mode == 'pool') Pill('Series', icon: Lu.film),
      if (mode == 'pool') queueBadge(m),
      if (mode == 'pool' && S.skipped.contains(m.id)) Pill('skipped this round'),
      if (mode != 'seen') PeopleLine(m),
    ];
    return Panel(
      padding: const EdgeInsets.all(12),
      border: selected == true ? C.gold : null,
      color: selected == true ? const Color(0x14F2C46D) : null,
      onTap: selecting ? onSelect : () => _details(context),
      child: GestureDetector(
        onLongPress: onSelect,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (selecting) Padding(padding: const EdgeInsets.only(right: 8, top: 26), child: Icon(selected! ? Lu.circleCheck : Lu.plus, color: selected! ? C.gold : C.muted, size: 20)),
          Poster(m.posterUrl ?? c?.posterUrl, width: 58),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Flexible(child: Text(m.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.s(16, w: FontWeight.w600))),
                if (m.year.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 6), child: Text(m.year, style: T.s(13, c: C.muted))),
              ]),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: sub),
              if (m.note.isNotEmpty && mode == 'pool') Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${m.note}”', maxLines: 2, overflow: TextOverflow.ellipsis, style: T.s(13, c: C.muted).copyWith(fontStyle: FontStyle.italic))),
              if (mode == 'history' && n > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 5, runSpacing: 5, children: [
                    for (final e in m.ratings.entries.where((e) => e.value > 0))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: C.panel2, borderRadius: BorderRadius.circular(7)),
                        child: Text.rich(TextSpan(children: [TextSpan(text: '${S.uname(e.key)} '), TextSpan(text: fmt(e.value), style: const TextStyle(fontWeight: FontWeight.w700, color: C.text))]), style: T.s(11.5, c: C.muted)),
                      ),
                  ]),
                ),
              if (mode != 'seen') ...[
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [RatePills(m), MineToggles(m, seenOnly: mode == 'history')]),
              ],
            ]),
          ),
          if (mode == 'history')
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: ScoreBadge(a, n),
            ),
        ]),
      ),
    );
  }

  void _details(BuildContext context) => openMovieActions(context, m);
}

class ScoreBadge extends StatelessWidget {
  const ScoreBadge(this.a, this.n, {super.key, this.size = 52});
  final double? a;
  final int n;
  final double size;
  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: a == null ? null : C.goldGradient,
            color: a == null ? C.panel2 : null,
          ),
          child: Text(a == null ? '—' : fmt(a!), style: T.serifS(size * 0.46, c: a == null ? C.muted : C.ink)),
        ),
        const SizedBox(height: 4),
        Text(n > 0 ? plural(n, 'rating') : 'not rated', style: T.s(10.5, c: C.muted)),
      ]);
}

/// Poster tile for the grid view.
class GridCard extends StatelessWidget {
  const GridCard(this.m, {super.key, this.selected, this.onSelect});
  final Item m;
  final bool? selected;
  final VoidCallback? onSelect;
  @override
  Widget build(BuildContext context) {
    final mode = movieMode(m);
    final c = S.col(m.collectionId);
    final a = S.avgOf(m);
    final qn = mode == 'pool' && m.collectionId == null && S.hasQueue ? S.queueNo(m.id) : 0;
    return GestureDetector(
      onTap: selected != null ? onSelect : () => openMovieActions(context, m),
      onLongPress: onSelect,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 2 / 3,
          child: LayoutBuilder(
            builder: (_, box) => Stack(fit: StackFit.expand, children: [
              Poster(m.posterUrl ?? c?.posterUrl, width: box.maxWidth, height: box.maxHeight, radius: 14),
              if (selected != null)
                Positioned.fill(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: selected! ? C.gold : Colors.transparent, width: 2.5), color: selected! ? const Color(0x33F2C46D) : Colors.transparent),
                  ),
                ),
              if (selected != null) Positioned(top: 8, left: 8, child: Icon(selected! ? Lu.circleCheck : Lu.plus, color: selected! ? C.gold : Colors.white70, size: 22)),
              if (c != null) Positioned(top: 8, right: 8, child: Pill(mode == 'pool' ? 'Part ${S.colItems(c.id).indexOf(m) + 1}' : c.name, icon: Lu.libraryBig, color: const Color(0xCC09090D), fg: C.gold)),
              if (qn > 0) Positioned(top: 8, right: 8, child: Pill('$qn', icon: Lu.hourglass, color: const Color(0xCC09090D))),
              if (a != null || mode == 'history')
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(gradient: a == null ? null : C.goldGradient, color: a == null ? const Color(0xCC09090D) : null, borderRadius: BorderRadius.circular(10)),
                    child: Text(a == null ? '—' : fmt(a), style: T.serifS(19, c: a == null ? C.muted : C.ink)),
                  ),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 7),
        Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(14, w: FontWeight.w600)),
        Row(children: [
          if (m.year.isNotEmpty) Text('${m.year} · ', style: T.tiny),
          Expanded(child: Text(mode == 'seen' ? 'Seen before' : S.uname(m.recommendedBy), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(11.5, c: userColor(m.recommendedBy)))),
        ]),
        if (mode != 'seen') ...[
          const SizedBox(height: 5),
          _MiniRate(m),
        ],
      ]),
    );
  }
}

class _MiniRate extends StatelessWidget {
  const _MiniRate(this.m);
  final Item m;
  @override
  Widget build(BuildContext context) {
    final mine = S.myRating(m);
    return GestureDetector(
      onTap: () => openWatch(context, m, 'rate'),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Lu.star, size: 12.5, color: mine > 0 ? C.gold : C.muted),
        const SizedBox(width: 4),
        Text(mine > 0 ? 'You ${fmt(mine)}' : 'Rate', style: T.s(11.5, c: mine > 0 ? C.gold : C.muted, w: FontWeight.w500)),
      ]),
    );
  }
}

/// Grid of movies that fits the screen width.
class MovieGrid extends StatelessWidget {
  const MovieGrid(this.items, {super.key, this.selected, this.onSelect, this.extra = const []});
  final List<Item> items;
  final Set<String>? selected;
  final void Function(Item)? onSelect;
  final List<Widget> extra;
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = (w / 150).floor().clamp(2, 8);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 16, crossAxisSpacing: 12, childAspectRatio: 0.5),
      itemCount: items.length + extra.length,
      itemBuilder: (_, i) => i < items.length
          ? GridCard(items[i], selected: selected == null ? null : selected!.contains(items[i].id), onSelect: onSelect == null ? null : () => onSelect!(items[i]))
          : extra[i - items.length],
    );
  }
}

/* ---------- collections ---------- */
({String text, Color color, IconData icon}) colStatus(Collection c) {
  if (S.colItems(c.id).isEmpty) return (text: 'Empty', color: C.muted, icon: Lu.film);
  if (S.nextOf(c.id) == null) return (text: 'All watched', color: C.green, icon: Lu.check);
  if (!c.onWheel) return (text: 'Off the wheel', color: C.muted, icon: Lu.eyeOff);
  final qn = S.queueNo('c:${c.id}');
  return qn == 0 ? (text: 'On the wheel', color: C.gold, icon: Lu.ferrisWheel) : (text: 'Queue #$qn', color: C.blue, icon: Lu.hourglass);
}

class CollectionCard extends StatelessWidget {
  const CollectionCard(this.c, {super.key, this.selected, this.onSelect, this.tile = false});
  final Collection c;
  final bool? selected;
  final VoidCallback? onSelect;
  final bool tile;
  @override
  Widget build(BuildContext context) {
    final list = S.colItems(c.id), done = list.where((m) => m.isWatched).length, next = S.nextOf(c.id), st = colStatus(c);
    final purl = c.posterUrl ?? list.map((m) => m.posterUrl).whereType<String>().firstOrNull;
    final editable = S.canEditCol(c);
    void open() => selected != null ? onSelect?.call() : openCollection(context, c.id);
    if (tile) {
      return GestureDetector(
        onTap: open,
        onLongPress: onSelect,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: LayoutBuilder(
              builder: (_, box) => Stack(fit: StackFit.expand, children: [
                Poster(purl, width: box.maxWidth, height: box.maxHeight, radius: 14, icon: Lu.libraryBig),
                Positioned(top: 8, right: 8, child: Pill(st.text, icon: st.icon, color: const Color(0xCC09090D), fg: st.color)),
                if (selected != null)
                  Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: selected! ? C.gold : Colors.transparent, width: 2.5)))),
                Positioned(left: 8, right: 8, bottom: 8, child: _Progress(list.isEmpty ? 0 : done / list.length)),
              ]),
            ),
          ),
          const SizedBox(height: 7),
          Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(14, w: FontWeight.w600)),
          Text('$done of ${list.length} · ${S.uname(c.recommendedBy)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.tiny),
        ]),
      );
    }
    return Panel(
      padding: const EdgeInsets.all(12),
      border: selected == true ? C.gold : null,
      onTap: open,
      child: GestureDetector(
        onLongPress: onSelect,
        child: Row(children: [
          if (selected != null) Padding(padding: const EdgeInsets.only(right: 8), child: Icon(selected! ? Lu.circleCheck : Lu.plus, color: selected! ? C.gold : C.muted, size: 20)),
          Poster(purl, width: 58, icon: Lu.libraryBig),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Lu.libraryBig, size: 15, color: C.gold),
                const SizedBox(width: 6),
                Expanded(child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(16, w: FontWeight.w600))),
              ]),
              const SizedBox(height: 5),
              Wrap(spacing: 8, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
                UserLink(c.recommendedBy, onTap: () => openProfile(context, c.recommendedBy!)),
                Pill(st.text, icon: st.icon, fg: st.color),
              ]),
              const SizedBox(height: 8),
              _Progress(list.isEmpty ? 0 : done / list.length),
              const SizedBox(height: 5),
              Text(next == null ? '$done of ${list.length} watched' : '$done of ${list.length} watched · next: ${next.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.tiny),
            ]),
          ),
          if (editable && next != null)
            Switch(
              value: c.onWheel,
              onChanged: (v) => S.tryAct('collection.toggle', {'id': c.id, 'on_wheel': v}),
            ),
        ]),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.v);
  final double v;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: Stack(children: [
          Container(height: 5, color: const Color(0x33FFFFFF)),
          FractionallySizedBox(widthFactor: v.clamp(0, 1), child: Container(height: 5, decoration: const BoxDecoration(gradient: C.goldGradient))),
        ]),
      );
}

/// Bottom sheet with everything you can do with one movie (the website's row buttons).
Future<void> openMovieActions(BuildContext context, Item m) {
  return openSheet(context, (ctx) => Live(builder: (ctx) {
        final cur = S.itemById(m.id);
        if (cur == null) return const SizedBox(height: 160, child: EmptyState('Gone', 'Someone removed this movie.'));
        return _MovieSheet(cur);
      }));
}

class _MovieSheet extends StatelessWidget {
  const _MovieSheet(this.m);
  final Item m;
  @override
  Widget build(BuildContext context) {
    final mode = movieMode(m);
    final c = S.col(m.collectionId);
    final editable = S.canEditItem(m);
    final inv = S.inviteIds(m), seen = S.seenIds(m);
    final nav = Navigator.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Poster(m.posterUrl ?? c?.posterUrl, width: 92, radius: 14),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.title, style: T.serifS(28)),
                if (m.year.isNotEmpty) Text(m.year, style: T.small),
                const SizedBox(height: 8),
                if (mode != 'seen') UserLink(m.recommendedBy, onTap: () {
                  nav.pop();
                  openProfile(context, m.recommendedBy!);
                }),
                if (c != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Pill('${c.name} · part ${S.colItems(c.id).indexOf(m) + 1} of ${S.colItems(c.id).length}', icon: Lu.libraryBig, fg: C.gold, onTap: () {
                      nav.pop();
                      openCollection(context, c.id);
                    }),
                  ),
                if (mode == 'history') Padding(padding: const EdgeInsets.only(top: 8), child: Text('Watched ${dateStr(m.watchedAt)}', style: T.small)),
              ]),
            ),
          ]),
          if (m.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text('“${m.note}”', style: T.s(15, c: C.muted).copyWith(fontStyle: FontStyle.italic))),
          if (mode != 'seen') ...[
            const SizedBox(height: 16),
            _peopleBlock(Lu.bell, inv.isEmpty ? 'Nobody asked for an invite yet' : 'Invite: ${inv.map(S.uname).join(', ')}', inv, C.gold),
            const SizedBox(height: 8),
            _peopleBlock(Lu.eye, seen.isEmpty ? 'Nobody has seen it before' : 'Seen it before: ${seen.map(S.uname).join(', ')}', seen, C.blue),
            const SizedBox(height: 14),
            RatePills(m, big: true),
            const SizedBox(height: 8),
            MineToggles(m, big: true, seenOnly: mode == 'history'),
          ],
          const SizedBox(height: 20),
          Wrap(spacing: 10, runSpacing: 10, children: [
            if (mode == 'pool' && !S.isViewer) Btn('Watch it', icon: Lu.popcorn, kind: BtnKind.gold, onTap: () {
              nav.pop();
              openWatch(context, m, 'watch');
            }),
            if (mode == 'history' && S.isAdmin) Btn(S.ratingCount(m) > 0 ? 'Edit ratings' : 'Rate', icon: Lu.star, onTap: () => openWatch(context, m, 'rate')),
            if (mode == 'history' && editable)
              Btn('Back on the wheel', icon: Lu.rotateCcw, onTap: () async {
                nav.pop();
                if (await S.tryAct('item.unwatch', {'id': m.id})) S.toast('“${m.title}” is back on the wheel');
              }),
            if (mode != 'seen') Btn(editable ? 'Edit' : 'Details', icon: editable ? Lu.pencil : Lu.info, onTap: () {
              nav.pop();
              openAddMovie(context, edit: m);
            }),
            if (mode == 'seen' && !S.isViewer && !S.items.any((x) => !x.isSeenOnly && x.title.trim().toLowerCase() == m.title.trim().toLowerCase()))
              Btn('Recommend it', icon: Lu.plus, onTap: () {
                nav.pop();
                openAddMovie(context, prefill: {'title': m.title, 'year': m.year, 'poster_url': m.posterUrl ?? '', 'rec_seen': true});
              }),
            if (mode == 'seen' && (m.addedBy == S.me?.id || S.isAdmin))
              Btn('Remove from seen list', icon: Lu.trash2, kind: BtnKind.danger, onTap: () async {
                nav.pop();
                if (await S.tryAct('seen.remove', {'id': m.id})) S.toast('Removed “${m.title}” from the seen list');
              }),
          ]),
        ]),
      ),
    );
  }

  Widget _peopleBlock(IconData ic, String text, List<String> ids, Color c) => Row(children: [
        Icon(ic, size: 16, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: T.s(13.5, c: ids.isEmpty ? C.muted : C.text))),
        if (ids.isNotEmpty) AvatarStack(ids, max: 6),
      ]);
}
