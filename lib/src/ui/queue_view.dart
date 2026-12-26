import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'movie_widgets.dart';
import 'nav.dart';
import 'widgets.dart';

/// Wheel & queue: one list split in two. Admins drag between the halves to move things on or off the wheel.
class QueueView extends StatefulWidget {
  const QueueView({super.key});
  @override
  State<QueueView> createState() => _QueueViewState();
}

class _QueueViewState extends State<QueueView> {
  final sel = <String>{};
  final capCtl = TextEditingController();
  final moveCtl = TextEditingController();
  String q = '';

  @override
  Widget build(BuildContext context) {
    return Live(builder: (context) {
      final admin = S.isAdmin, auto = S.autoFill, cap = S.wheelCap;
      final split = S.wheelSplit();
      final wheel = split.wheel, queue = split.queue;
      sel.removeWhere((id) => !wheel.any((e) => e.id == id) && !queue.any((e) => e.id == id));
      if (capCtl.text.isEmpty) capCtl.text = cap > 0 ? '$cap' : '';
      final query = q.toLowerCase();
      bool vis(Entry e) => query.isEmpty || e.label.toLowerCase().contains(query) || e.item.title.toLowerCase().contains(query);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Lu.ferrisWheel, size: 18, color: C.gold),
                const SizedBox(width: 8),
                Expanded(child: Text('Wheel cap', style: T.s(15, w: FontWeight.w600))),
                if (admin)
                  SizedBox(
                    width: 70,
                    child: TextField(controller: capCtl, keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: const InputDecoration(hintText: 'None')),
                  )
                else
                  Text(cap > 0 ? '$cap' : 'No cap', style: T.s(15, c: C.gold, w: FontWeight.w600)),
                if (admin) ...[const SizedBox(width: 8), Btn('Save', small: true, kind: BtnKind.gold, onTap: _saveCap)],
              ]),
              const SizedBox(height: 6),
              if (admin)
                ToggleRow('Auto-fill wheel', auto, (on) async {
                  final ok = await S.tryAct('settings.wheel', on
                      ? {'auto_fill': true, 'order': [for (final e in S.displayList) e.orderRef]}
                      : {'auto_fill': false, 'wheel_keys': [for (final e in S.onWheelAll) e.id]});
                  if (ok) S.toast(on ? 'Auto-fill on — the next in the queue takes any free spot' : 'Auto-fill off — free spots stay empty until you fill them');
                }, sub: 'When a movie gets watched or removed, the next one in the queue takes its spot')
              else
                Text('Auto-fill: ${auto ? 'on' : 'off'}', style: T.small),
              const SizedBox(height: 4),
              Text(
                'A collection counts as 1. ${auto ? 'The queue moves up when a movie gets watched.' : 'Auto-fill is off — when a movie gets watched its spot stays empty until you put one on.'}${!auto && cap > 0 && wheel.length < cap ? '  ${plural(cap - wheel.length, 'free spot')}.' : ''}',
                style: T.tiny,
              ),
              if (admin && queue.length > 1) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  Btn('Shuffle the queue', icon: Lu.shuffle, small: true, onTap: () => S.commitPlan(Plan(order: [for (final e in [...wheel, ...([...queue]..shuffle())]) e.orderRef]), 'shuffled the queue')),
                  Btn('Oldest first', icon: Lu.hourglass, small: true, onTap: () => S.commitPlan(Plan(order: [for (final e in [...wheel, ...([...queue]..sort((a, b) => a.at - b.at))]) e.orderRef]), 'sorted the queue oldest first')),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (v) => setState(() => q = v.trim()), decoration: const InputDecoration(hintText: 'Find in the wheel or queue…', prefixIcon: Icon(Lu.search, size: 18))),
          const SizedBox(height: 12),
          if (admin && sel.isNotEmpty) _selBar(wheel, queue),
          if (admin) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Hold the handle to drag. Drop on a full wheel and the last one there slides to the front of the queue.', style: T.tiny)),
          _list(wheel, queue, vis, admin),
        ]),
      );
    });
  }

  Future<void> _saveCap() async {
    final cap = int.tryParse(capCtl.text.trim()) ?? 0;
    final extra = S.autoFill ? <String, dynamic>{} : {'wheel_keys': S.onWheelAll.map((e) => e.id).take(cap > 0 ? cap : 1 << 20).toList()};
    if (await S.tryAct('settings.wheel', {'wheel_cap': cap, ...extra})) S.toast(cap > 0 ? 'Up to $cap on the wheel' : 'No cap — everything goes on the wheel');
  }

  Widget _selBar(List<Entry> wheel, List<Entry> queue) {
    final list = [...wheel, ...queue];
    final picked = list.where((e) => sel.contains(e.id)).toList();
    final ids = picked.map((e) => e.id).toList();
    Future<void> done(Plan? p, String label) async {
      await S.commitPlan(p, label);
      setState(sel.clear);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0x14F2C46D), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x55F2C46D))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${sel.length} selected', style: T.s(14.5, w: FontWeight.w600)),
          const Spacer(),
          IconBtn(Lu.x, size: 32, onTap: () => setState(sel.clear)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Btn('To wheel', icon: Lu.ferrisWheel, small: true, kind: BtnKind.gold, onTap: () => done(S.planMove(ids, 'wheel'), 'put ${sel.length} on the wheel')),
          Btn('To queue', icon: Lu.hourglass, small: true, onTap: () => done(S.planMove(ids, 'queue'), 'sent ${sel.length} to the queue')),
          if (sel.length == 2)
            Btn('Swap', icon: Lu.arrowUpDown, small: true, onTap: () {
              final l = [...list];
              final i = l.indexOf(picked[0]), j = l.indexOf(picked[1]);
              l[i] = picked[1];
              l[j] = picked[0];
              final order = [for (final e in l) e.orderRef];
              done(S.autoFill ? Plan(order: order) : Plan(order: order, wheelKeys: l.take(wheel.length).map((e) => e.id).toList()), 'swapped “${picked[0].label}” and “${picked[1].label}”');
            }),
          SizedBox(width: 64, child: TextField(controller: moveCtl, keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: const InputDecoration(hintText: '#'))),
          Btn('Move to #', small: true, onTap: () {
            final n = int.tryParse(moveCtl.text.trim());
            if (n == null) {
              S.toast('Type a position number', 'err');
              return;
            }
            final pos = n.clamp(1, list.length);
            final wnLeft = wheel.where((e) => !sel.contains(e.id)).length;
            final boundary = S.autoFill ? (S.wheelCap > 0 ? S.wheelCap : list.length) : wnLeft;
            done(S.planMove(ids, pos - 1 < boundary ? 'wheel' : 'queue', pos - 1), 'moved ${sel.length} to #$pos');
          }),
        ]),
      ]),
    );
  }

  Widget _list(List<Entry> wheel, List<Entry> queue, bool Function(Entry) vis, bool admin) {
    final showQ = S.hasQueue;
    final searching = q.isNotEmpty;
    // Rows: wheel header, wheel entries, queue header, queue entries.
    final rows = <Object>['wheel', ...wheel.where(vis), if (showQ) 'queue', if (showQ) ...queue.where(vis)];
    Widget header(String which) {
      final on = which == 'wheel';
      final n = on ? wheel.length : queue.length;
      return Container(
        key: ValueKey('h-$which'),
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Row(children: [
          Icon(on ? Lu.ferrisWheel : Lu.hourglass, size: 16, color: on ? C.gold : C.blue),
          const SizedBox(width: 8),
          Text(on ? 'On the wheel' : 'Waiting in the queue', style: T.s(15, w: FontWeight.w600)),
          CountPill(n),
          if (on && S.wheelCap > 0) Text('  of ${S.wheelCap}', style: T.tiny),
        ]),
      );
    }

    Widget emptyNote(String which) => Padding(
          key: ValueKey('e-$which'),
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(which == 'wheel' ? 'Nothing on the wheel' : S.autoFill ? 'The queue is empty — everything fits on the wheel' : 'The queue is empty', style: T.tiny),
        );

    final children = <Widget>[];
    var qi = 0;
    for (final r in rows) {
      if (r is String) {
        children.add(header(r));
        if ((r == 'wheel' ? wheel : queue).isEmpty) children.add(emptyNote(r));
      } else {
        final e = r as Entry;
        final inQueue = !wheel.contains(e);
        if (inQueue) qi = queue.indexOf(e) + 1;
        children.add(_QItem(
          key: ValueKey(e.id),
          e: e,
          index: children.length,
          number: inQueue ? qi : wheel.indexOf(e) + 1,
          inQueue: inQueue,
          admin: admin,
          draggable: admin && !searching,
          selected: sel.contains(e.id),
          onSelect: admin ? () => setState(() => sel.contains(e.id) ? sel.remove(e.id) : sel.add(e.id)) : null,
        ));
      }
    }
    if (!admin || searching) return Column(children: children);
    return ReorderableListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, anim) => Material(color: Colors.transparent, elevation: 10, shadowColor: Colors.black, borderRadius: BorderRadius.circular(16), child: child),
      onReorderStart: (_) {
        if (S.haptics) HapticFeedback.mediumImpact();
      },
      onReorder: (oldIndex, newIndex) => _reorder(children, rows, oldIndex, newIndex),
      children: children,
    );
  }

  void _reorder(List<Widget> children, List<Object> rows, int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final keys = children.map((w) => (w.key as ValueKey).value as String).toList();
    final moved = keys.removeAt(oldIndex);
    keys.insert(newIndex, moved);
    // Whatever sits under the "queue" header after the drop goes to the queue.
    final qh = keys.indexOf('h-queue');
    final dest = qh == -1 || keys.indexOf(moved) < qh ? 'wheel' : 'queue';
    // Position among the entries (headers and notes don't count).
    final entryKeys = keys.where((k) => !k.startsWith('h-') && !k.startsWith('e-')).toList();
    final at = entryKeys.indexOf(moved);
    final entry = S.displayList.where((e) => e.id == moved).firstOrNull;
    if (entry == null) return;
    final wasOn = S.isOnWheel(moved);
    final label = dest == 'wheel' && !wasOn
        ? 'put “${entry.label}” on the wheel'
        : dest == 'queue' && wasOn
            ? 'took “${entry.label}” off the wheel'
            : 'moved “${entry.label}” to #${at + 1}';
    S.commitPlan(S.planMove([moved], dest, at), label);
  }
}

class _QItem extends StatelessWidget {
  const _QItem({super.key, required this.e, required this.index, required this.number, required this.inQueue, required this.admin, required this.draggable, required this.selected, this.onSelect});
  final Entry e;
  final int index, number;
  final bool inQueue, admin, draggable, selected;
  final VoidCallback? onSelect;
  @override
  Widget build(BuildContext context) {
    final row = Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: selected ? const Color(0x1AF2C46D) : C.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? C.gold : C.line),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onSelect ?? () => e.isCol ? openCollection(context, e.col!.id) : openMovieActions(context, e.item),
          onLongPress: () => e.isCol ? openCollection(context, e.col!.id) : openMovieActions(context, e.item),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
            child: Row(children: [
              SizedBox(width: 28, child: Text(inQueue ? '#$number' : '$number', style: T.s(13, c: inQueue ? C.blue : C.gold, w: FontWeight.w700))),
              Poster(e.poster, width: 34, radius: 6, icon: e.isCol ? Lu.libraryBig : Lu.film),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (e.isCol) const Padding(padding: EdgeInsets.only(right: 5), child: Icon(Lu.libraryBig, size: 14, color: C.gold)),
                    Flexible(child: Text(e.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(14.5, w: FontWeight.w600))),
                  ]),
                  Text(e.isCol ? 'next: ${e.item.title} · ${S.uname(e.recommendedBy)}' : S.uname(e.recommendedBy), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(12, c: userColor(e.recommendedBy))),
                ]),
              ),
              if (admin)
                IconButton(
                  tooltip: inQueue ? 'Put on the wheel' : 'Send to the queue',
                  icon: Icon(inQueue ? Lu.chevronUp : Lu.chevronDown, size: 18, color: C.muted),
                  onPressed: () {
                    tapHaptic();
                    S.commitPlan(S.planMove([e.id], inQueue ? 'wheel' : 'queue'), inQueue ? 'put “${e.label}” on the wheel' : 'took “${e.label}” off the wheel');
                  },
                ),
              if (draggable)
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 10), child: Icon(Lu.gripVertical, size: 20, color: C.muted)),
                ),
            ]),
          ),
        ),
      ),
    );
    return row;
  }
}
