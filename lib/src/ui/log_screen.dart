import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'collection_page.dart';
import 'widgets.dart';

Future<void> revert(BuildContext context, LogEntry l, String mode) async {
  final op = mode == 'redo' ? 'log.redo' : 'log.revert';
  try {
    var d = await S.act(op, {'id': l.id});
    if (d['conflict'] == true) {
      if (!context.mounted) return;
      if (!await confirmBox(context, 'Things changed since then', 'Someone changed the same thing after “${l.summary}”. ${mode == 'redo' ? 'Redo' : 'Undo'} anyway? Their newer change will be overwritten.', mode == 'redo' ? 'Redo anyway' : 'Undo anyway')) return;
      d = await S.act(op, {'id': l.id, 'force': true});
    }
    S.toast('${mode == 'redo' ? 'Redone' : 'Undone'}: ${l.summary}');
  } catch (_) {}
}

void undo(BuildContext context) {
  final l = S.myUndo;
  if (l == null) return S.toast('Nothing of yours to undo');
  revert(context, l, 'undo');
}

void redo(BuildContext context) {
  final l = S.myRedo;
  if (l == null) return S.toast('Nothing to redo');
  revert(context, l, 'redo');
}

class LogScreen extends StatefulWidget {
  const LogScreen({super.key});
  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  String filter = 'all';
  @override
  Widget build(BuildContext context) {
    return Live(builder: (context) {
      final list = S.log.where((l) => filter == 'all' || (filter == 'me' ? l.userId == S.me?.id : l.userId == filter)).toList();
      final rows = <Widget>[];
      var lastDay = '';
      for (final l in list) {
        final day = dayLabel(l.at);
        if (day != lastDay) {
          rows.add(Padding(padding: const EdgeInsets.fromLTRB(4, 16, 4, 8), child: Text(day.toUpperCase(), style: T.kicker)));
          lastDay = day;
        }
        rows.add(_row(context, l));
      }
      return SubPage(
        title: 'Activity log',
        actions: [
          IconButton(tooltip: 'Undo', icon: const Icon(Lu.undo2, size: 20), onPressed: S.myUndo == null ? null : () => undo(context)),
          IconButton(tooltip: 'Redo', icon: const Icon(Lu.redo2, size: 20), onPressed: S.myRedo == null ? null : () => redo(context)),
        ],
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 60), children: [
          PickerField(
            title: 'Show',
            value: filter,
            options: [
              PickOption('all', 'Everyone', leading: const Icon(Lu.users, size: 18, color: C.muted)),
              PickOption('me', 'Only me', leading: Avatar(S.me?.id, size: 26)),
              for (final u in S.users) PickOption(u.id, u.name, leading: Avatar(u.id, size: 26)),
            ],
            onChanged: (v) => setState(() => filter = v),
          ),
          if (rows.isEmpty) const EmptyState('No activity yet', 'Changes show up here as people use Movie Night.', icon: Lu.scrollText) else ...rows,
        ]),
      );
    });
  }

  Widget _row(BuildContext context, LogEntry l) {
    final can = S.canUndo(l);
    return Opacity(
      opacity: l.reverted ? 0.55 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
        child: Row(children: [
          Avatar(l.userId, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [TextSpan(text: S.uname(l.userId), style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' ${l.summary}')]), style: T.s(14, c: C.text).copyWith(decoration: l.reverted ? TextDecoration.lineThrough : null)),
              const SizedBox(height: 2),
              Text('${timeLabel(l.at)} · ${ago(l.at)}${l.reverted ? ' · undone by ${S.uname(l.revertedBy)}' : ''}', style: T.tiny),
            ]),
          ),
          if (can) Btn(l.reverted ? 'Redo' : 'Undo', icon: l.reverted ? Lu.redo2 : Lu.undo2, small: true, kind: BtnKind.ghost, onTap: () => revert(context, l, l.reverted ? 'redo' : 'undo')),
        ]),
      ),
    );
  }
}
