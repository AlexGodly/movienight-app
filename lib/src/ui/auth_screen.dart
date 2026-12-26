import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../config.dart';
import '../icons.dart';
import '../theme.dart';
import 'widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.mode, required this.onSignedIn});

  /// 'login', 'setup', or an error message to show.
  final String mode;
  final VoidCallback onSignedIn;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final user = TextEditingController(), pass = TextEditingController();
  String? need; // 'password' (admin) | 'protected'
  String err = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.mode != 'login' && widget.mode != 'setup') err = widget.mode;
  }

  Future<void> _go() async {
    if (user.text.trim().isEmpty) return setState(() => err = 'Type your username');
    setState(() {
      busy = true;
      err = '';
    });
    try {
      final r = await S.login(user.text.trim(), need == null ? null : pass.text);
      if (r != null) {
        setState(() {
          need = r;
          busy = false;
        });
        return;
      }
      S.toast('Welcome, ${S.me?.name}!');
      widget.onSignedIn();
    } on ApiError catch (e) {
      setState(() {
        err = e.message;
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -0.7), radius: 1.2, colors: [Color(0xFF2A2215), C.bg]),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Icon(Lu.clapperboard, color: C.gold, size: 46),
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('Movie ', style: T.serifS(46)), Text('Night', style: T.serifS(46, c: C.gold, italic: true))]),
                  const SizedBox(height: 6),
                  Text('Spin, watch, rate — with the crew.', textAlign: TextAlign.center, style: T.small),
                  const SizedBox(height: 30),
                  if (widget.mode == 'setup') ...[
                    Text('Movie Night hasn’t been set up yet. Open the website once to create the first admin, then log in here.', textAlign: TextAlign.center, style: T.s(14.5, c: C.muted)),
                    const SizedBox(height: 16),
                    Btn('Open the website', icon: Lu.externalLink, kind: BtnKind.gold, onTap: () => launchUrl(Uri.parse(kWebsiteUrl), mode: LaunchMode.externalApplication)),
                  ] else
                    Panel(
                      padding: const EdgeInsets.all(20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('Log in', style: T.serifS(28)),
                        const SizedBox(height: 4),
                        Text('Use the username an admin gave you.', style: T.small),
                        const SizedBox(height: 16),
                        TextField(
                          controller: user,
                          autocorrect: false,
                          textInputAction: need == null ? TextInputAction.go : TextInputAction.next,
                          onChanged: (_) => setState(() {
                            need = null;
                            err = '';
                          }),
                          onSubmitted: (_) => _go(),
                          decoration: const InputDecoration(hintText: 'Username', prefixIcon: Icon(Lu.user, size: 18)),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          child: need == null
                              ? const SizedBox(width: double.infinity)
                              : Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(need == 'password' ? 'You’re an admin, so you need your password too.' : 'This profile is protected with a password.', style: T.small),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: pass,
                                      autofocus: true,
                                      obscureText: true,
                                      onSubmitted: (_) => _go(),
                                      decoration: const InputDecoration(hintText: 'Password', prefixIcon: Icon(Lu.lock, size: 18)),
                                    ),
                                  ]),
                                ),
                        ),
                        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err, style: T.s(13.5, c: C.red))),
                        const SizedBox(height: 18),
                        Btn('Log in', icon: Lu.arrowRight, kind: BtnKind.gold, big: true, expand: true, busy: busy, onTap: _go),
                        const SizedBox(height: 10),
                        Text('You stay signed in on this phone until you sign out.', textAlign: TextAlign.center, style: T.tiny),
                      ]),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
