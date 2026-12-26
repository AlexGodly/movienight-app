import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../icons.dart';
import '../notify.dart';
import '../store.dart';
import '../theme.dart';
import '../updater.dart';
import 'nav.dart';
import 'profile_screen.dart';
import 'widgets.dart';

class CrewScreen extends StatefulWidget {
  const CrewScreen({super.key});
  @override
  State<CrewScreen> createState() => _CrewScreenState();
}

class _CrewScreenState extends State<CrewScreen> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    return Live(builder: (context) {
      final counts = S.trophyCounts;
      final query = q.toLowerCase();
      final shown = S.users.where((u) => query.isEmpty || u.name.toLowerCase().contains(query) || (u.username ?? '').contains(query) || u.bio.toLowerCase().contains(query)).toList();
      final w = MediaQuery.sizeOf(context).width;
      return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
        Row(children: [
          Expanded(child: TextField(onChanged: (v) => setState(() => q = v.trim()), decoration: const InputDecoration(hintText: 'Find someone…', prefixIcon: Icon(Lu.search, size: 18)))),
          if (S.isAdmin) ...[const SizedBox(width: 8), Btn('Add', icon: Lu.userPlus, kind: BtnKind.gold, onTap: () => openSheet(context, (ctx) => const _NewUser(), full: true))],
        ]),
        const SizedBox(height: 14),
        if (shown.isEmpty)
          EmptyState('Nobody matches “$q”', 'Try another name.', icon: Lu.users)
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: (w / 175).floor().clamp(2, 6), mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.78),
            itemCount: shown.length,
            itemBuilder: (_, i) {
              final u = shown[i];
              final idx = S.users.indexOf(u);
              final st = S.statsFor(u.id);
              final recs = S.items.where((m) => m.recommendedBy == u.id).length;
              final c = counts[u.id];
              return Panel(
                padding: const EdgeInsets.all(12),
                border: u.id == S.me?.id ? const Color(0x55F2C46D) : null,
                onTap: () => openProfile(context, u.id),
                child: Opacity(
                  opacity: u.blocked ? 0.55 : 1,
                  child: Column(children: [
                    const Spacer(),
                    Avatar(u.id, size: 64),
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(child: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(15.5, w: FontWeight.w600))),
                      if (u.hasPassword) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Lu.lock, size: 12, color: C.muted)),
                    ]),
                    if (u.username != null) Text('@${u.username}', style: T.tiny),
                    const SizedBox(height: 6),
                    Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
                      if (u.role != 'member') Pill(roleLabel(u.role), fg: u.role == 'admin' ? C.gold : C.muted),
                      if (u.blocked) Pill('Blocked', fg: C.red),
                    ]),
                    const SizedBox(height: 6),
                    Text('$recs picks · ${st.avg == null ? '—' : fmt(st.avg!)} avg', style: T.tiny),
                    if (c != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          for (final k in ['year', 'month', 'week'])
                            if ((c[k] ?? 0) > 0) ...[Icon(cups[k], size: 13, color: cupColors[k]), Text(' ${c[k]}  ', style: T.tiny)],
                        ]),
                      ),
                    const Spacer(),
                    if (S.isAdmin && q.isEmpty)
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        _move(Lu.chevronLeft, idx > 0 ? () => _reorder(idx, -1) : null),
                        const SizedBox(width: 12),
                        _move(Lu.chevronRight, idx < S.users.length - 1 ? () => _reorder(idx, 1) : null),
                      ]),
                  ]),
                ),
              );
            },
          ),
        const SizedBox(height: 22),
        const SettingsPanel(),
      ]);
    });
  }

  Widget _move(IconData ic, VoidCallback? onTap) => IconBtn(ic, size: 30, onTap: onTap);

  void _reorder(int i, int d) {
    final ids = S.users.map((u) => u.id).toList();
    final j = i + d;
    final t = ids[i];
    ids[i] = ids[j];
    ids[j] = t;
    S.tryAct('users.reorder', {'ids': ids});
  }
}

/// Settings: spin notifications (synced), this device's options, app updates, sign out.
class SettingsPanel extends StatelessWidget {
  const SettingsPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final mode = S.notifyMode;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Kicker('Settings', icon: Lu.settings),
      const SizedBox(height: 10),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Lu.bellRing, size: 18, color: C.gold), const SizedBox(width: 8), Text('Spin notifications', style: T.s(15.5, w: FontWeight.w600))]),
          const SizedBox(height: 4),
          Text('Get a heads-up when someone spins the wheel and what it landed on.', style: T.small),
          const SizedBox(height: 12),
          Seg<String>(
            value: mode,
            expand: true,
            items: const [('all', 'Every spin', null, null), ('invited', 'My invites', null, null), ('off', 'Off', null, null)],
            onChanged: (v) async {
              if (await S.tryAct('me.notify', {'mode': v})) {
                S.toast(const {'all': 'You’ll get a heads-up on every spin', 'invited': 'Only spins of movies you’re invited to', 'off': 'Spin alerts are off'}[v]!);
                if (v != 'off') await Notify.i.requestPermission();
              }
            },
          ),
          const SizedBox(height: 8),
          Text(const {'all': 'You’ll hear about every spin anyone makes.', 'invited': 'Only when the wheel lands on a movie you asked to be invited to.', 'off': 'No spin alerts.'}[mode]!, style: T.tiny),
          if (mode != 'off') ...[
            const SizedBox(height: 10),
            Text(
              Platform.isAndroid
                  ? 'With the app closed, Android checks for new spins in the background (about every 15 minutes). Keep battery saver from restricting Movie Night for best results.'
                  : 'The app tells you while it’s open or in the background. For alerts with the app fully closed, add the website to your Home Screen and turn on notifications there.',
              style: T.tiny,
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Btn('Test notification', icon: Lu.bell, small: true, onTap: () async {
                await Notify.i.requestPermission();
                await Notify.i.showSpin('Movie Night', 'Notifications work! You’ll get one like this when someone spins.');
              }),
              if (!Platform.isAndroid)
                Btn('Open the website', icon: Lu.externalLink, small: true, kind: BtnKind.ghost, onTap: () => launchUrl(Uri.parse(kWebsiteUrl), mode: LaunchMode.externalApplication)),
            ]),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      Panel(
        child: Column(children: [
          ToggleRow('Spin sound', S.sound, (v) => S.setPref('set.sound', v), icon: Lu.volume2),
          ToggleRow('Vibration', S.haptics, (v) => S.setPref('set.haptics', v), icon: Lu.vibrate, sub: 'Ticks while the wheel spins'),
          ToggleRow('Confetti', S.confetti, (v) => S.setPref('set.confetti', v), icon: Lu.partyPopper),
          ToggleRow('Leave out the recommender’s own rating', S.ignoreSelf, (v) => S.setPref('set.ignoreSelf', v), icon: Lu.eyeOff, sub: 'On the leaderboard, trophies and averages'),
        ]),
      ),
      const SizedBox(height: 12),
      const _UpdatesCard(),
      const SizedBox(height: 12),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar(S.me?.id, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(S.me?.name ?? '', style: T.s(15, w: FontWeight.w600)),
                Text('${roleLabel(S.me?.role ?? 'member')}${S.me?.username != null ? ' · @${S.me!.username}' : ''}', style: T.tiny),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            Btn('My profile', icon: Lu.user, small: true, onTap: () => openProfile(context, S.me!.id)),
            Btn('Activity log', icon: Lu.scrollText, small: true, onTap: () => openLog(context)),
            Btn('Sign out', icon: Lu.logOut, small: true, kind: BtnKind.danger, onTap: () async {
              if (await confirmBox(context, 'Sign out?', 'You can log back in with your username anytime.', 'Sign out')) await S.logout();
            }),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      Center(child: Text('Movie Night $kAppVersionLabel', style: T.tiny)),
    ]);
  }
}

class _UpdatesCard extends StatelessWidget {
  const _UpdatesCard();
  @override
  Widget build(BuildContext context) {
    final up = Updater.i;
    return ListenableBuilder(
      listenable: up,
      builder: (context, _) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Lu.download, size: 18, color: C.gold), const SizedBox(width: 8), Text('App updates', style: T.s(15.5, w: FontWeight.w600))]),
          const SizedBox(height: 6),
          Text(up.message ?? 'You’re on version $kAppVersionLabel.', style: T.small),
          if (up.progress != null) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(value: up.progress! / 100, minHeight: 6, borderRadius: BorderRadius.circular(99)),
            const SizedBox(height: 4),
            Text('Downloading… ${up.progress}%', style: T.tiny),
          ],
          if (up.installError.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(up.installError, style: T.s(12.5, c: C.red))),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (up.available) Btn(Platform.isAndroid ? 'Install ${up.latestName}' : 'Get ${up.latestName}', icon: Lu.download, small: true, kind: BtnKind.gold, onTap: () => up.install()),
            Btn('Check now', icon: Lu.refreshCw, small: true, busy: up.checking, onTap: () => up.check()),
            Btn('Release notes', icon: Lu.externalLink, small: true, kind: BtnKind.ghost, onTap: () => launchUrl(Uri.parse('$kRepoUrl/releases'), mode: LaunchMode.externalApplication)),
          ]),
          const SizedBox(height: 6),
          if (Platform.isAndroid) ToggleRow('Install updates by themselves', up.autoUpdate, (v) => up.setOptions(auto: v), sub: 'Downloads the new version and opens the installer'),
          ToggleRow('Show a popup when an update is out', up.popupOn, (v) => up.setOptions(popup: v)),
        ]),
      ),
    );
  }
}

class _NewUser extends StatefulWidget {
  const _NewUser();
  @override
  State<_NewUser> createState() => _NewUserState();
}

class _NewUserState extends State<_NewUser> {
  final user = TextEditingController(), name = TextEditingController(), avatar = TextEditingController(), pass = TextEditingController();
  String role = 'member';
  bool touched = false, busy = false;

  @override
  Widget build(BuildContext context) {
    return SheetBody(
      title: 'Add someone',
      sub: 'Members log in with just their username. Admins need a password.',
      actions: [
        Btn('Cancel', kind: BtnKind.ghost, onTap: () => Navigator.pop(context)),
        Btn('Add', kind: BtnKind.gold, busy: busy, onTap: _save),
      ],
      children: [
        Field('Username', child: TextField(controller: user, autofocus: true, autocorrect: false, onChanged: (v) {
          if (!touched) {
            final t = v.trim();
            name.text = t.isEmpty ? '' : t[0].toUpperCase() + t.substring(1);
          }
        }, decoration: const InputDecoration(hintText: 'e.g. sara'))),
        Field('Display name', child: TextField(controller: name, onChanged: (_) => touched = true, textCapitalization: TextCapitalization.words)),
        Field('Picture link', hint: '(optional)', child: TextField(controller: avatar, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://…'))),
        Field('Role',
            child: Seg<String>(
              value: role,
              expand: true,
              items: const [('member', 'Member', Lu.user, null), ('admin', 'Admin', Lu.crown, null), ('viewer', 'View only', Lu.eye, null)],
              onChanged: (v) => setState(() => role = v),
            )),
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(roleHelp[role]!, style: T.tiny)),
        Field('Password', hint: role == 'admin' ? '(required for admins — 6+ characters)' : '(optional — leave empty to log in with just the username)',
            child: TextField(controller: pass, obscureText: true, decoration: InputDecoration(hintText: role == 'admin' ? '6+ characters' : 'No password'))),
      ],
    );
  }

  Future<void> _save() async {
    final u = user.text.trim();
    if (u.isEmpty) return S.toast('Type a username', 'err');
    setState(() => busy = true);
    try {
      await S.act('user.create', {'username': u, 'display_name': name.text, 'avatar_url': avatar.text, 'role': role, if (pass.text.isNotEmpty) 'password': pass.text});
      S.toast('Added! They log in with “${u.toLowerCase()}”${pass.text.isNotEmpty ? ' + the password you set' : ''}${role == 'viewer' ? ' (view only)' : ''}');
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => busy = false);
    }
  }
}
