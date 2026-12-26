import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'charts.dart';
import 'collection_page.dart';
import 'movie_widgets.dart';
import 'widgets.dart';

const cups = {'week': Lu.medal, 'month': Lu.trophy, 'year': Lu.crown};
const cupColors = {'week': Color(0xFFC9D1DC), 'month': C.gold, 'year': Color(0xFFFFD98A)};
const kinds = {'week': 'Best taste of the week', 'month': 'Best taste of the month', 'year': 'Best taste of the year'};

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.uid});
  final String uid;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String tab = 'wheel';
  final _seenTitle = TextEditingController(), _seenYear = TextEditingController(), _seenPoster = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Live(builder: (context) {
      final u = S.user(widget.uid);
      if (u == null) return const SubPage(title: 'Profile', body: EmptyState('Not found', 'This person isn’t in the crew anymore.', icon: Lu.user));
      final self = u.id == S.me?.id;
      final st = S.statsFor(u.id);
      final given = S.watched.map((m) => m.ratings[u.id]).whereType<double>().where((v) => v > 0).toList();
      final givenAvg = given.isEmpty ? null : given.reduce((a, b) => a + b) / given.length;
      final counts = S.trophyCounts[u.id] ?? const {'week': 0, 'month': 0, 'year': 0};
      final trophies = S.allTrophies.where((t) => t.w.id == u.id).toList();
      final onWheel = S.pool.where((m) => m.recommendedBy == u.id).toList();
      final cols = S.collections.where((c) => c.recommendedBy == u.id).toList();
      final watchedPicks = S.watched.where((m) => m.recommendedBy == u.id).toList();
      final listTitles = S.items.where((x) => !x.isSeenOnly).map((x) => x.title.trim().toLowerCase()).toSet();
      final seenBefore = S.items.where((m) => S.seenIds(m).contains(u.id) && !(m.isSeenOnly && listTitles.contains(m.title.trim().toLowerCase()))).toList()
        ..sort((a, b) => a.status == b.status ? a.title.toLowerCase().compareTo(b.title.toLowerCase()) : (a.isPool ? -1 : 1));
      final critic = givenAvg == null ? '' : givenAvg >= 8 ? 'Generous critic' : givenAvg >= 6.5 ? 'Fair critic' : 'Tough critic';
      final canEdit = S.isAdmin || self;
      final color = C.hex(u.color, C.gold);
      final rated = watchedPicks.reversed.where((m) => S.avgOf(m) != null).toList();

      return SubPage(
        title: u.name,
        actions: [if (canEdit) IconButton(icon: const Icon(Lu.pencil, size: 20), onPressed: () => openProfileEdit(context, u))],
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 60), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: C.line),
              gradient: LinearGradient(colors: [color.withValues(alpha: 0.18), C.panel], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Avatar(u.id, size: 76),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(u.name, style: T.serifS(32)),
                    const SizedBox(height: 4),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      Pill(roleLabel(u.role), icon: u.role == 'viewer' ? Lu.eye : u.role == 'admin' ? Lu.crown : Lu.user, fg: u.role == 'admin' ? C.gold : C.muted),
                      if (u.blocked) Pill('Blocked from logging in', icon: Lu.ban, fg: C.red),
                      if (u.username != null) Text('@${u.username}', style: T.small),
                      if (u.hasPassword) Pill('Password', icon: Lu.lock),
                    ]),
                    const SizedBox(height: 4),
                    Text('Joined ${dateStr(u.createdAt)}', style: T.tiny),
                  ]),
                ),
              ]),
              if (u.bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(u.bio, style: T.s(14.5, c: C.text))),
              if (trophies.isNotEmpty) ...[
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => setState(() => tab = 'trophies'),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                    decoration: BoxDecoration(color: const Color(0x14F2C46D), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x66F2C46D))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(cups[trophies.first.type], color: cupColors[trophies.first.type], size: 26),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('LATEST TROPHY', style: T.kicker.copyWith(fontSize: 10)),
                          Text('${kinds[trophies.first.type]} · ${trophies.first.range.label}', style: T.s(13.5, w: FontWeight.w500)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ],
              if ((counts['year'] ?? 0) + (counts['month'] ?? 0) + (counts['week'] ?? 0) > 0) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, children: [
                  for (final k in ['year', 'month', 'week'])
                    if ((counts[k] ?? 0) > 0) Pill('${counts[k]}', icon: cups[k], fg: cupColors[k]),
                ]),
              ],
              if (S.isAdmin && !self) ...[
                const SizedBox(height: 14),
                Btn(u.blocked ? 'Allow login' : 'Block login', icon: u.blocked ? Lu.circleCheck : Lu.ban, kind: u.blocked ? BtnKind.gold : BtnKind.danger, small: true, onTap: () async {
                  if (!u.blocked && !await confirmBox(context, 'Block ${u.name}?', 'They get signed out and can’t log in until you allow it again. Their picks, ratings and trophies stay.', 'Block login')) return;
                  if (await S.tryAct('user.setBlocked', {'id': u.id, 'blocked': !u.blocked})) S.toast(u.blocked ? '${u.name} can log in again' : '${u.name} is blocked from logging in');
                }),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.1,
            children: [
              _stat(st.avg == null ? '—' : fmt(st.avg!), 'avg rating of their picks'),
              _stat(st.taste == null ? '—' : fmt2(st.taste!), 'taste score'),
              _stat('${watchedPicks.length}', 'picks watched'),
              _stat('${onWheel.length + cols.length}', 'still to watch'),
              _stat(givenAvg == null ? '—' : fmt(givenAvg), 'avg score they give${critic.isNotEmpty ? ' · $critic' : ''}'),
            ],
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Their picks, rated', style: T.s(15, w: FontWeight.w600)),
              const SizedBox(height: 12),
              if (rated.isEmpty)
                Text('No rated picks yet.', style: T.small)
              else
                BarChart([for (final m in rated) Bar(m.title, S.avgOf(m)!, color, tip: '${m.title}: ${fmt(S.avgOf(m)!)} / 10 · ${dateStr(m.watchedAt)}')], max: 10),
            ]),
          ),
          const SizedBox(height: 16),
          Seg<String>(
            value: tab,
            scroll: true,
            items: [
              ('wheel', 'On the wheel', Lu.ferrisWheel, onWheel.length + cols.length),
              ('seen', 'Seen before', Lu.eye, seenBefore.length),
              ('watched', 'Watched picks', Lu.popcorn, watchedPicks.length),
              ('trophies', 'Trophies', Lu.trophy, trophies.length),
            ],
            onChanged: (v) => setState(() => tab = v),
          ),
          if (tab != 'trophies') ...[const SizedBox(height: 10), const Align(alignment: Alignment.centerLeft, child: ViewToggle())],
          const SizedBox(height: 12),
          ..._tabBody(u, self, onWheel, cols, seenBefore, watchedPicks, trophies),
        ]),
      );
    });
  }

  List<Widget> _tabBody(User u, bool self, List<Item> onWheel, List<Collection> cols, List<Item> seenBefore, List<Item> watchedPicks, List<Trophy> trophies) {
    Widget movies(List<Item> l) => S.grid ? MovieGrid(l) : Column(children: [for (final m in l) Padding(padding: const EdgeInsets.only(bottom: 10), child: MovieRow(m))]);
    switch (tab) {
      case 'trophies':
        if (trophies.isEmpty) return [EmptyState('No trophies yet', self ? 'Recommend something great!' : 'They’re still waiting for their first.', icon: Lu.trophy)];
        return [
          for (var i = 0; i < trophies.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                border: i == 0 ? const Color(0x80F2C46D) : null,
                color: i == 0 ? const Color(0x12F2C46D) : null,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(cups[trophies[i].type], size: 34, color: cupColors[trophies[i].type]),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: Text(kinds[trophies[i].type]!, style: T.s(15, w: FontWeight.w600))),
                        if (i == 0) const Padding(padding: EdgeInsets.only(left: 8), child: CountPillText('Latest')),
                      ]),
                      Text(trophies[i].range.label, style: T.small),
                      const SizedBox(height: 6),
                      Text.rich(TextSpan(children: [
                        TextSpan(text: fmt2(trophies[i].w.taste!), style: const TextStyle(color: C.text, fontWeight: FontWeight.w700)),
                        const TextSpan(text: ' taste   '),
                        TextSpan(text: trophies[i].w.avg == null ? '—' : fmt(trophies[i].w.avg!), style: const TextStyle(color: C.text, fontWeight: FontWeight.w700)),
                        const TextSpan(text: ' avg   '),
                        TextSpan(text: '${trophies[i].w.count}', style: const TextStyle(color: C.text, fontWeight: FontWeight.w700)),
                        TextSpan(text: trophies[i].w.count == 1 ? ' pick' : ' picks'),
                      ]), style: T.s(13, c: C.muted)),
                      if (trophies[i].w.best != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Best pick: ${trophies[i].w.best!.m.title} · ${fmt(trophies[i].w.best!.a)}', style: T.tiny)),
                    ]),
                  ),
                ]),
              ),
            ),
        ];
      case 'seen':
        return [
          if (self) _seenAdd(),
          if (seenBefore.isEmpty)
            EmptyState('Nothing marked yet', self ? 'Mark “I’ve seen it before” on any movie, or add movies that aren’t on the list above.' : 'Nothing marked yet.', icon: Lu.eye)
          else
            movies(seenBefore),
        ];
      case 'watched':
        return [if (watchedPicks.isEmpty) const EmptyState('None yet', 'Their watched picks show up here.') else movies(watchedPicks)];
      default:
        if (onWheel.isEmpty && cols.isEmpty) return [const EmptyState('Nothing right now', 'Their picks waiting to be watched show up here.', icon: Lu.ferrisWheel)];
        return [
          if (onWheel.isNotEmpty) movies(onWheel),
          for (final c in cols) Padding(padding: const EdgeInsets.only(top: 10), child: CollectionCard(c)),
        ];
    }
  }

  Widget _seenAdd() => Panel(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Seen a movie that isn’t on the list? Add it here', style: T.s(13.5, c: C.muted)),
          const SizedBox(height: 8),
          TextField(controller: _seenTitle, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Title')),
          const SizedBox(height: 8),
          Row(children: [
            SizedBox(width: 90, child: TextField(controller: _seenYear, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Year'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _seenPoster, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'Poster link (optional)'))),
          ]),
          const SizedBox(height: 10),
          Btn('Add to my seen list', icon: Lu.plus, kind: BtnKind.gold, small: true, onTap: () async {
            final t = _seenTitle.text.trim();
            if (t.isEmpty) return;
            if (await S.tryAct('seen.add', {'title': t, 'year': _seenYear.text, 'poster_url': _seenPoster.text})) {
              S.toast('Added “$t” to your seen list');
              _seenTitle.clear();
              _seenYear.clear();
              _seenPoster.clear();
            }
          }),
        ]),
      );

  Widget _stat(String v, String label) => Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.serifS(28, c: C.gold)),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.tiny),
        ]),
      );
}

class CountPillText extends StatelessWidget {
  const CountPillText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: T.s(10.5, w: FontWeight.w700, c: C.ink)),
      );
}

/* ---------- edit profile ---------- */
Future<void> openProfileEdit(BuildContext context, User u) => openSheet(context, (ctx) => _ProfileEdit(u: u), full: true);

class _ProfileEdit extends StatefulWidget {
  const _ProfileEdit({required this.u});
  final User u;
  @override
  State<_ProfileEdit> createState() => _ProfileEditState();
}

class _ProfileEditState extends State<_ProfileEdit> {
  late final u = widget.u;
  late final self = u.id == S.me?.id;
  late final name = TextEditingController(text: u.name);
  late final avatar = TextEditingController(text: u.avatarUrl ?? '');
  late final bio = TextEditingController(text: u.bio);
  late final username = TextEditingController(text: u.username ?? '');
  final pw1 = TextEditingController(), pw2 = TextEditingController();
  late String color = u.color ?? C.userColorHex.first;
  late String role = u.role;
  late bool pwOn = u.hasPassword || u.role == 'admin';
  late bool allowed = !u.blocked;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    name.addListener(() => setState(() {}));
    avatar.addListener(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final willBeAdmin = (S.isAdmin ? role : u.role) == 'admin';
    if (willBeAdmin) pwOn = true;
    final has = u.hasPassword;
    final help = willBeAdmin
        ? (has ? 'Admins always need a password. Type a new one to change it, or leave it empty to keep it.' : 'Admins always need a password — set one to make them admin.')
        : pwOn
            ? (has ? 'Logging in needs the username and this password. Turn it off to go back to username only.' : 'Once saved, logging in needs the username and this password. Other devices get signed out.')
            : (has ? 'Turning this off removes the password — the username alone will log in again.' : 'Right now just the username logs in. Turn this on to require a password too.');
    final avUrl = avatar.text.trim();
    return SheetBody(
      title: self ? 'Edit my profile' : 'Edit ${u.name}',
      actions: [
        if (S.isAdmin && !self)
          Btn('Remove', icon: Lu.trash2, kind: BtnKind.danger, onTap: () async {
            final nav = Navigator.of(context);
            if (!await confirmBox(context, 'Remove ${u.name}?', 'They can’t log in anymore. Their picks and ratings stay. You can undo this from the Log.', 'Remove')) return;
            if (await S.tryAct('user.delete', {'id': u.id})) {
              nav.pop();
              nav.pop();
              S.toast('Removed');
            }
          }),
        Btn('Save', kind: BtnKind.gold, busy: busy, onTap: _save),
      ],
      children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(shape: BoxShape.circle, color: C.hex(color)),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: avUrl.startsWith('http')
                ? Image.network(avUrl, fit: BoxFit.cover, width: 84, height: 84, errorBuilder: (_, __, ___) => Text(initials(name.text), style: T.s(30, w: FontWeight.w700, c: C.ink)))
                : Text(initials(name.text), style: T.s(30, w: FontWeight.w700, c: C.ink)),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          for (final c in C.userColorHex)
            GestureDetector(
              onTap: () => setState(() => color = c),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 30,
                height: 30,
                decoration: BoxDecoration(shape: BoxShape.circle, color: C.hex(c), border: Border.all(color: c == color ? Colors.white : Colors.transparent, width: 2.5)),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        Field('Name', child: TextField(controller: name, textCapitalization: TextCapitalization.words)),
        Field('Picture link', hint: '(optional)', child: TextField(controller: avatar, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://…'))),
        Field('Bio', hint: '(optional)', child: TextField(controller: bio, maxLines: 3, minLines: 1, decoration: const InputDecoration(hintText: 'Favorite genres, guilty pleasures…'))),
        if (S.isAdmin) ...[
          Field('Username', child: TextField(controller: username, autocorrect: false)),
          Field('Role',
              child: Seg<String>(
                value: role,
                expand: true,
                items: const [('member', 'Member', Lu.user, null), ('admin', 'Admin', Lu.crown, null), ('viewer', 'View only', Lu.eye, null)],
                onChanged: (v) => setState(() => role = v),
              )),
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(roleHelp[role] ?? '', style: T.tiny)),
          if (!self) ToggleRow('Allowed to log in', allowed, (v) => setState(() => allowed = v), icon: Lu.lockOpen),
        ],
        if (self || S.isAdmin) ...[
          const SizedBox(height: 8),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(self ? 'My password' : '${u.name}’s password', style: T.s(15, w: FontWeight.w600)),
              if (!willBeAdmin) ToggleRow(self ? 'Protect my profile with a password' : 'Protect this profile with a password', pwOn, (v) => setState(() => pwOn = v), icon: Lu.lock),
              if (pwOn) ...[
                const SizedBox(height: 8),
                TextField(controller: pw1, obscureText: true, decoration: InputDecoration(hintText: has ? 'New password — leave empty to keep the current one' : 'Password (6+ characters)')),
                const SizedBox(height: 8),
                TextField(controller: pw2, obscureText: true, decoration: const InputDecoration(hintText: 'Type it again')),
              ],
              const SizedBox(height: 8),
              Text(help, style: T.tiny),
            ]),
          ),
        ],
      ],
    );
  }

  Future<void> _save() async {
    final a = pw1.text, b = pw2.text;
    final willBeAdmin = (S.isAdmin ? role : u.role) == 'admin';
    if ((a.isNotEmpty || b.isNotEmpty) && a != b) return S.toast('The two passwords don’t match', 'err');
    if (pwOn && !u.hasPassword && a.isEmpty) return S.toast(willBeAdmin ? 'Admins need a password — type one in' : 'Type a password, or turn the switch off', 'err');
    if (a.isNotEmpty && a.length < 6) return S.toast('Passwords need at least 6 characters', 'err');
    setState(() => busy = true);
    final nav = Navigator.of(context);
    try {
      final fields = <String, dynamic>{'display_name': name.text, 'avatar_url': avatar.text, 'bio': bio.text, 'color': color};
      if (S.isAdmin && username.text.trim().isNotEmpty && username.text.trim().toLowerCase() != (u.username ?? '')) fields['username'] = username.text;
      await S.act('user.update', {'id': u.id, 'fields': fields});
      if (S.isAdmin && role != u.role) {
        if (self && role != 'admin' && mounted && !await confirmBox(context, 'Stop being an admin?', 'You’ll lose admin powers and log in with just your username from now on.', 'Yes, give up admin')) {
          nav.pop();
          return;
        }
        await S.act('user.setRole', {'id': u.id, 'role': role, if (a.isNotEmpty) 'password': a});
      } else if (pwOn && a.isNotEmpty) {
        await S.act('user.setPassword', {'id': u.id, 'password': a});
      }
      if (!pwOn && u.hasPassword && !willBeAdmin) await S.act('user.clearPassword', {'id': u.id});
      if (S.isAdmin && !self && allowed == u.blocked) await S.act('user.setBlocked', {'id': u.id, 'blocked': !allowed});
      S.toast('Profile saved');
      nav.pop();
    } catch (_) {
      if (mounted) setState(() => busy = false);
    }
  }
}
