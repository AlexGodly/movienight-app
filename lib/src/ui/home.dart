import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../icons.dart';
import '../store.dart';
import '../theme.dart';
import '../updater.dart';
import 'board_screen.dart';
import 'crew_screen.dart';
import 'history_screen.dart';
import 'list_screen.dart';
import 'log_screen.dart';
import 'nav.dart';
import 'wheel_screen.dart';
import 'widgets.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int index = 0;
  final listTab = ValueNotifier<String>('movies');
  late final _pages = <Widget>[
    WheelScreen(openQueue: () => _go(1, tab: 'queue')),
    ListScreen(tab: listTab),
    const HistoryScreen(),
    const BoardScreen(),
    const CrewScreen(),
  ];
  static const _titles = ['Movie Night', 'The list', 'Watched', 'Leaderboard', 'Crew'];

  @override
  void initState() {
    super.initState();
    listTab.value = S.prefs?.getString('set.listTab') ?? 'movies';
    listTab.addListener(() => S.prefs?.setString('set.listTab', listTab.value));
    Updater.i.addListener(_maybeUpdatePopup);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeUpdatePopup());
  }

  @override
  void dispose() {
    Updater.i.removeListener(_maybeUpdatePopup);
    super.dispose();
  }

  void _go(int i, {String? tab}) {
    if (tab != null) listTab.value = tab;
    if (i != index && S.haptics) HapticFeedback.selectionClick();
    setState(() => index = i);
  }

  void _maybeUpdatePopup() {
    final up = Updater.i;
    if (!mounted || !up.popupWanted) return;
    up.popupShown = true;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: C.line2)),
        title: Row(children: [const Icon(Lu.rocket, color: C.gold), const SizedBox(width: 10), Expanded(child: Text('Update available', style: T.serifS(26)))]),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('${up.latestName} is out (you have $kAppVersionLabel).', style: T.s(14.5)),
            if (up.notes.trim().isNotEmpty) ...[const SizedBox(height: 10), Text(up.notes.trim(), style: T.s(13, c: C.muted), maxLines: 14, overflow: TextOverflow.ellipsis)],
          ]),
        ),
        actions: [
          Btn('Later', kind: BtnKind.ghost, onTap: () => Navigator.pop(ctx)),
          Btn('Update now', icon: Lu.download, kind: BtnKind.gold, onTap: () {
            Navigator.pop(ctx);
            up.install();
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        titleSpacing: 16,
        title: index == 0
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Lu.clapperboard, color: C.gold, size: 22),
                const SizedBox(width: 8),
                Text('Movie ', style: T.serifS(28)),
                Text('Night', style: T.serifS(28, c: C.gold, italic: true)),
              ])
            : Text(_titles[index], style: T.serifS(28)),
        actions: [
          Live(builder: (context) {
            final dot = S.sync == 'off' ? C.red : S.sync == 'busy' ? C.gold : C.green;
            return Row(children: [
              Tooltip(
                message: S.sync == 'off' ? 'Offline — showing the last saved data' : S.sync == 'busy' ? 'Saving…' : 'Synced',
                child: AnimatedContainer(duration: const Duration(milliseconds: 250), width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: dot, boxShadow: [BoxShadow(color: dot.withValues(alpha: 0.6), blurRadius: 8)])),
              ),
              const SizedBox(width: 10),
              if (!S.isViewer) ...[
                IconBtn(Lu.undo2, size: 36, tooltip: S.myUndo == null ? 'Nothing to undo' : 'Undo: ${S.myUndo!.summary}', onTap: S.myUndo == null ? null : () => undo(context)),
                const SizedBox(width: 6),
                IconBtn(Lu.redo2, size: 36, tooltip: S.myRedo == null ? 'Nothing to redo' : 'Redo: ${S.myRedo!.summary}', onTap: S.myRedo == null ? null : () => redo(context)),
                const SizedBox(width: 8),
              ],
              GestureDetector(onTap: () => _menu(context), child: Avatar(S.me?.id, size: 36)),
              const SizedBox(width: 14),
            ]);
          }),
        ],
      ),
      body: IndexedStack(index: index, children: _pages),
      bottomNavigationBar: Live(builder: (context) => _nav()),
    );
  }

  Widget _nav() {
    final items = [
      (Lu.ferrisWheel, 'Wheel', null),
      (Lu.list, 'List', S.onWheelAll.length + S.queuedAll.length),
      (Lu.history, 'Watched', null),
      (Lu.trophy, 'Board', null),
      (Lu.users, 'Crew', null),
    ];
    return Container(
      decoration: const BoxDecoration(color: Color(0xF20D0D12), border: Border(top: BorderSide(color: C.line))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => _go(i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Stack(clipBehavior: Clip.none, children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                        decoration: BoxDecoration(color: i == index ? const Color(0x24F2C46D) : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                        child: Icon(items[i].$1, size: 21, color: i == index ? C.gold : C.muted),
                      ),
                      if (items[i].$3 != null && items[i].$3! > 0)
                        Positioned(
                          right: 4,
                          top: -3,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(99)),
                            child: Text('${items[i].$3}', style: T.s(9.5, w: FontWeight.w700, c: C.ink)),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 3),
                    Text(items[i].$2, style: T.s(11, c: i == index ? C.text : C.muted, w: i == index ? FontWeight.w600 : FontWeight.w400)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  void _menu(BuildContext context) {
    openSheet(context, (ctx) {
      void go(void Function() f) {
        Navigator.pop(ctx);
        f();
      }

      return SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Avatar(S.me?.id, size: 40),
            title: Text(S.me?.name ?? '', style: T.s(16, w: FontWeight.w600)),
            subtitle: Text('${roleLabel(S.me?.role ?? 'member')}${S.me?.username != null ? ' · @${S.me!.username}' : ''}', style: T.tiny),
          ),
          const Divider(),
          ListTile(leading: const Icon(Lu.user, color: C.muted), title: const Text('My profile'), onTap: () => go(() => openProfile(context, S.me!.id))),
          ListTile(leading: const Icon(Lu.scrollText, color: C.muted), title: const Text('Activity log'), onTap: () => go(() => openLog(context))),
          ListTile(leading: const Icon(Lu.settings, color: C.muted), title: const Text('Settings'), onTap: () => go(() => _go(4))),
          ListTile(
            leading: const Icon(Lu.logOut, color: C.red),
            title: const Text('Sign out', style: TextStyle(color: C.red)),
            onTap: () => go(() async {
              if (await confirmBox(context, 'Sign out?', 'You can log back in with your username anytime.', 'Sign out')) await S.logout();
            }),
          ),
          const SizedBox(height: 8),
        ]),
      );
    });
  }
}
