import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'charts.dart';
import 'nav.dart';
import 'profile_screen.dart';
import 'widgets.dart';

/// Leaderboard and trophies, one tab each (two pages on the website).
class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key});
  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  String page = 'board', sort = 'taste', period = 'week';
  int offset = 0;

  @override
  Widget build(BuildContext context) {
    return Live(builder: (context) {
      return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
        Seg<String>(
          value: page,
          expand: true,
          items: const [('board', 'Leaderboard', Lu.chevronUp, null), ('trophies', 'Trophies', Lu.trophy, null)],
          onChanged: (v) => setState(() => page = v),
        ),
        const SizedBox(height: 14),
        ...(page == 'board' ? _board(context) : _trophies(context)),
      ]);
    });
  }

  String metric(Stats r) => switch (sort) {
        'taste' => r.taste == null ? '—' : fmt2(r.taste!),
        'avg' => r.avg == null ? '—' : fmt(r.avg!),
        'total' => fmt(r.total),
        _ => '${r.count}',
      };
  String get metricLabel => const {'taste': 'taste score', 'avg': 'avg rating', 'total': 'total points', 'count': 'movies watched'}[sort]!;

  List<Widget> _board(BuildContext context) {
    final range = periodRange(period, offset);
    double key(Stats r) => switch (sort) { 'taste' => r.taste ?? -1, 'avg' => r.avg ?? -1, 'total' => r.total, _ => r.count.toDouble() };
    final rows = S.computeBoard(range)
      ..sort((a, b) {
        final c = key(b).compareTo(key(a));
        if (c != 0) return c;
        final d = (b.taste ?? -1).compareTo(a.taste ?? -1);
        return d != 0 ? d : b.count - a.count;
      });
    final hist = S.watched.reversed.where((m) => S.avgOf(m) != null && range.contains(ts(m.watchedAt))).toList();
    return [
      Seg<String>(
        value: sort,
        scroll: true,
        items: const [('taste', 'Taste', null, null), ('avg', 'Average', null, null), ('total', 'Points', null, null), ('count', 'Movies', null, null)],
        onChanged: (v) => setState(() => sort = v),
      ),
      const SizedBox(height: 10),
      Seg<String>(
        value: period,
        expand: true,
        items: const [('week', 'Week', null, null), ('month', 'Month', null, null), ('year', 'Year', null, null), ('all', 'All time', null, null)],
        onChanged: (v) => setState(() {
          period = v;
          offset = 0;
        }),
      ),
      if (period != 'all')
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            IconBtn(Lu.chevronLeft, size: 36, onTap: () => setState(() => offset--)),
            Expanded(child: Text(offset == 0 ? '${range.label} · now' : range.label, textAlign: TextAlign.center, style: T.s(14.5, w: FontWeight.w500))),
            IconBtn(Lu.chevronRight, size: 36, onTap: offset < 0 ? () => setState(() => offset++) : null),
          ]),
        ),
      const SizedBox(height: 16),
      if (rows.isEmpty)
        EmptyState('No scores ${period == 'all' ? 'yet' : 'for this $period'}', period == 'all' ? 'Watch and rate a few movies to start the leaderboard.' : 'Nobody watched and rated a movie in this period.', icon: Lu.trophy)
      else ...[
        _podium(context, rows.take(3).toList()),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [for (var i = 0; i < rows.length; i++) _row(context, i, rows[i])]),
        ),
        const SizedBox(height: 14),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(const {'taste': 'Taste score by recommender', 'avg': 'Average rating by recommender', 'total': 'Total points by recommender', 'count': 'Movies watched by recommender'}[sort]!, style: T.s(15, w: FontWeight.w600)),
            const SizedBox(height: 12),
            BarChart(
              [for (final r in rows) Bar(S.uname(r.id), key(r) < 0 ? 0 : key(r), userColor(r.id), tip: '${S.uname(r.id)}: ${metric(r)} $metricLabel')],
              max: sort == 'avg' || sort == 'taste' ? 10 : null,
              format: sort == 'taste' ? fmt2 : fmt,
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Every movie, rated', style: T.s(15, w: FontWeight.w600)),
            const SizedBox(height: 12),
            BarChart([for (final m in hist) Bar(m.title, S.avgOf(m)!, userColor(m.recommendedBy), tip: '${m.title}: ${fmt(S.avgOf(m)!)} / 10 · by ${S.uname(m.recommendedBy)}')], max: 10),
          ]),
        ),
        const SizedBox(height: 10),
        Text('Taste score rewards a track record, not one lucky pick. Points = every rating their picks got, added up.', style: T.tiny),
      ],
    ];
  }

  Widget _podium(BuildContext context, List<Stats> top) {
    const medals = [Lu.crown, Lu.medal, Lu.medal];
    const mcol = [C.gold, Color(0xFFC9D1DC), Color(0xFFD8A27A)];
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final i in [1, 0, 2])
        if (i < top.length)
          Expanded(
            child: GestureDetector(
              onTap: () => openProfile(context, top[i].id),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: EdgeInsets.fromLTRB(8, 14, 8, i == 0 ? 22 : 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: i == 0 ? const Color(0x80F2C46D) : C.line),
                  gradient: LinearGradient(colors: [mcol[i].withValues(alpha: 0.16), C.panel], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                ),
                child: Column(children: [
                  Icon(medals[i], color: mcol[i], size: i == 0 ? 26 : 20),
                  const SizedBox(height: 8),
                  Avatar(top[i].id, size: i == 0 ? 60 : 46),
                  const SizedBox(height: 8),
                  Text(S.uname(top[i].id), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(14, w: FontWeight.w600)),
                  Text(metric(top[i]), style: T.serifS(i == 0 ? 30 : 24, c: C.gold)),
                  Text(metricLabel, style: T.s(10.5, c: C.muted)),
                ]),
              ),
            ),
          )
        else
          const Expanded(child: SizedBox()),
    ]);
  }

  Widget _row(BuildContext context, int i, Stats r) => InkWell(
        onTap: () => openProfile(context, r.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            SizedBox(width: 26, child: Text('${i + 1}', style: T.s(14, c: i < 3 ? C.gold : C.muted, w: FontWeight.w700))),
            Avatar(r.id, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(S.uname(r.id), style: T.s(14.5, w: FontWeight.w600)),
                Text(
                  '${r.avg == null ? '—' : fmt(r.avg!)} avg · ${fmt(r.total)} pts · ${plural(r.count, 'movie')} · ${plural(r.ratings, 'rating')}${r.best != null ? '\nBest: ${r.best!.m.title} (${fmt(r.best!.a)})' : ''}',
                  style: T.tiny,
                ),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(metric(r), style: T.serifS(24, c: C.gold)),
              Text(metricLabel, style: T.s(10, c: C.muted)),
            ]),
          ]),
        ),
      );

  List<Widget> _trophies(BuildContext context) {
    final all = S.allTrophies;
    final rules = S.tasteRules;
    final counts = S.trophyCounts;
    final ppl = S.users.where((u) => counts[u.id] != null).toList()
      ..sort((a, b) {
        final x = counts[a.id]!, y = counts[b.id]!;
        return (y['year']! - x['year']!) != 0 ? y['year']! - x['year']! : (y['month']! - x['month']!) != 0 ? y['month']! - x['month']! : y['week']! - x['week']!;
      });
    return [
      for (final type in ['week', 'month', 'year']) ...[_champ(context, type, all), const SizedBox(height: 10)],
      const SizedBox(height: 6),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Lu.trophy, color: C.gold, size: 18), const SizedBox(width: 8), Text('How winners are picked', style: T.s(15, w: FontWeight.w600))]),
          const SizedBox(height: 8),
          Text(
            'Winners have the best taste score: everyone starts with ${rules['strength']} imaginary movie${rules['strength'] == 1 ? '' : 's'} at the crew average (${fmt(S.crewMean)}), then each of their rated picks pulls the score up or down. More good picks = a stronger score, so one lucky movie can’t beat a solid track record. To win you need at least ${rules['min_week']} rated pick(s) in the week, ${rules['min_month']} in the month and ${rules['min_year']} in the year.',
            style: T.s(13.5, c: C.muted, h: 1.45),
          ),
          if (S.isAdmin) ...[const SizedBox(height: 12), const _RulesForm()],
        ]),
      ),
      const SizedBox(height: 14),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Trophy cabinet', style: T.s(15, w: FontWeight.w600)),
          const SizedBox(height: 10),
          if (ppl.isEmpty)
            Text('Empty for now. The first trophy is handed out when the first week with rated movies ends.', style: T.small)
          else
            for (final u in ppl)
              InkWell(
                onTap: () => openProfile(context, u.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [
                    Avatar(u.id, size: 30),
                    const SizedBox(width: 10),
                    Expanded(child: Text(u.name, style: T.s(14.5, w: FontWeight.w500))),
                    for (final k in ['year', 'month', 'week'])
                      if ((counts[u.id]![k] ?? 0) > 0) Padding(padding: const EdgeInsets.only(left: 6), child: Pill('${counts[u.id]![k]}', icon: cups[k], fg: cupColors[k])),
                  ]),
                ),
              ),
        ]),
      ),
      const SizedBox(height: 14),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Hall of fame', style: T.s(15, w: FontWeight.w600)),
          const SizedBox(height: 10),
          if (all.isEmpty)
            Text('No trophies yet.', style: T.small)
          else
            for (final t in all)
              InkWell(
                onTap: () => openProfile(context, t.w.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [
                    Icon(cups[t.type], color: cupColors[t.type], size: 20),
                    const SizedBox(width: 10),
                    Avatar(t.w.id, size: 26),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(S.uname(t.w.id), style: T.s(14, w: FontWeight.w500)),
                        Text('${kinds[t.type]!.replaceFirst('Best taste of the ', 'Best of the ')} · ${t.range.label}', style: T.tiny),
                      ]),
                    ),
                    Text(fmt2(t.w.taste!), style: T.serifS(20, c: C.gold)),
                  ]),
                ),
              ),
        ]),
      ),
    ];
  }

  Widget _champ(BuildContext context, String type, List<Trophy> all) {
    Trophy? found;
    for (final t in all) {
      if (t.type == type) {
        found = t;
        break;
      }
    }
    final last = found;
    final live = S.winnerOf(periodRange(type, 0), type);
    final when = const {'week': 'this week', 'month': 'this month', 'year': 'this year'}[type]!;
    final min = S.rule('min_$type');
    return Panel(
      onTap: last == null ? null : () => openProfile(context, last.w.id),
      border: last != null ? const Color(0x55F2C46D) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(cups[type], color: cupColors[type], size: 28),
          const SizedBox(width: 10),
          Expanded(child: Text(kinds[type]!.toUpperCase(), style: T.kicker)),
        ]),
        const SizedBox(height: 12),
        if (last == null) ...[
          Text('Not awarded yet', style: T.serifS(24, c: C.muted)),
          Text('Handed out when the $type ends', style: T.tiny),
        ] else
          Row(children: [
            Avatar(last.w.id, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(S.uname(last.w.id), style: T.serifS(26)),
                Text(last.range.label, style: T.small),
                Text('${fmt2(last.w.taste!)} taste · ${last.w.avg == null ? '—' : fmt(last.w.avg!)} avg · ${plural(last.w.count, 'movie')}${last.w.best != null ? ' · best: ${last.w.best!.m.title}' : ''}', style: T.tiny),
              ]),
            ),
          ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: C.panel2, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            if (live != null) ...[Avatar(live.id, size: 22), const SizedBox(width: 8)],
            Expanded(
              child: Text(
                live != null ? '${S.uname(live.id)} is leading $when · ${fmt2(live.taste!)}' : 'Nobody qualifies $when yet${min > 1 ? ' (needs $min+ rated picks)' : ''}',
                style: T.s(13, c: C.muted),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _RulesForm extends StatefulWidget {
  const _RulesForm();
  @override
  State<_RulesForm> createState() => _RulesFormState();
}

class _RulesFormState extends State<_RulesForm> {
  late final r = S.tasteRules;
  late final ctl = {for (final k in ['strength', 'min_week', 'min_month', 'min_year']) k: TextEditingController(text: '${r[k]}')};
  @override
  Widget build(BuildContext context) {
    const labels = {'strength': 'Strength', 'min_week': 'Min / week', 'min_month': 'Min / month', 'min_year': 'Min / year'};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (final k in labels.keys)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextField(controller: ctl[k], keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: InputDecoration(labelText: labels[k], isDense: true)),
            ),
          ),
      ]),
      const SizedBox(height: 10),
      Btn('Save rules', small: true, kind: BtnKind.gold, onTap: () async {
        if (await S.tryAct('settings.taste', {for (final e in ctl.entries) e.key: e.value.text})) S.toast('Trophy rules saved — trophies recalculated');
      }),
    ]);
  }
}
