import 'package:flutter/material.dart';

import '../icons.dart';
import '../store.dart';
import '../theme.dart';
import 'movie_widgets.dart';
import 'widgets.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    return Live(builder: (context) {
      final all = S.watched;
      final query = q.toLowerCase();
      final list = all.where((m) => query.isEmpty || m.title.toLowerCase().contains(query) || S.uname(m.recommendedBy).toLowerCase().contains(query)).toList();
      final rated = all.where((m) => S.avgOf(m) != null).toList();
      final avg = rated.isEmpty ? null : rated.map((m) => S.avgOf(m)!).reduce((a, b) => a + b) / rated.length;
      return CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          sliver: SliverList.list(children: [
            Row(children: [
              Expanded(child: _stat('${all.length}', 'movies watched')),
              const SizedBox(width: 10),
              Expanded(child: _stat(avg == null ? '—' : fmt(avg), 'average score')),
              const SizedBox(width: 10),
              Expanded(child: _stat('${all.length - rated.length}', 'not rated yet')),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => q = v.trim()),
                  decoration: const InputDecoration(hintText: 'Search watched movies…', prefixIcon: Icon(Lu.search, size: 18)),
                ),
              ),
              const SizedBox(width: 8),
              const ViewToggle(),
            ]),
          ]),
        ),
        if (all.isEmpty)
          const SliverToBoxAdapter(child: EmptyState('Nothing watched yet', 'Spin the wheel and mark tonight’s pick as watched.', icon: Lu.history))
        else if (list.isEmpty)
          const SliverToBoxAdapter(child: EmptyState('No matches', 'Try another search.', icon: Lu.search))
        else if (S.grid)
          SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: SliverToBoxAdapter(child: MovieGrid(list)))
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => MovieRow(list[i]),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 120)),
      ]);
    });
  }

  Widget _stat(String v, String label) => Panel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v, style: T.serifS(28, c: C.gold)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.tiny),
        ]),
      );
}
