import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/icons.dart';
import 'src/notify.dart';
import 'src/store.dart';
import 'src/theme.dart';
import 'src/ui/auth_screen.dart';
import 'src/ui/home.dart';
import 'src/ui/widgets.dart';
import 'src/updater.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0D0D12),
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await Store.i.init();
  runApp(const MovieNightApp());
  unawaited(Notify.i.init());
  unawaited(setupBackground());
  unawaited(Updater.i.startup());
  // Spins seen while the app is in the background become system notifications.
  Store.i.spinAlerts.stream.listen((text) {
    if (!Store.i.foreground) Notify.i.showSpin('Movie Night', text);
  });
}

class MovieNightApp extends StatelessWidget {
  const MovieNightApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Movie Night',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      builder: (context, child) => ToastHost(child: child ?? const SizedBox()),
      home: const Root(),
    );
  }
}

/// Splash → login or the app, and back to login when signed out.
class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  String? authMode; // null while booting; '' when signed in
  @override
  void initState() {
    super.initState();
    // Cached data shows instantly; the server check happens behind it.
    if (S.me != null && S.loaded) authMode = '';
    _boot();
    S.addListener(_onStore);
  }

  @override
  void dispose() {
    S.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (authMode == '' && S.token == null && mounted) setState(() => authMode = 'login');
  }

  Future<void> _boot() async {
    final r = await S.boot();
    if (!mounted) return;
    setState(() => authMode = r ?? '');
    if (r == null) unawaited(Notify.i.requestPermission());
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: authMode == null
          ? const _Splash()
          : authMode == ''
              ? const Home(key: ValueKey('home'))
              : AuthScreen(key: ValueKey('auth$authMode'), mode: authMode!, onSignedIn: () => setState(() => authMode = '')),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: Icon(Lu.clapperboard, color: C.gold, size: 48)),
      );
}
