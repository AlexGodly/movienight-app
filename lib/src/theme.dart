import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The website's look: near-black, warm gold, Outfit + Instrument Serif.
abstract final class C {
  static const bg = Color(0xFF09090D);
  static const bg2 = Color(0xFF111118);
  static const sheet = Color(0xFF15151C);
  static const panel = Color(0x09FFFFFF); // rgba(255,255,255,0.035)
  static const panel2 = Color(0x0FFFFFFF); // 0.06
  static const line = Color(0x14FFFFFF); // 0.08
  static const line2 = Color(0x24FFFFFF); // 0.14
  static const text = Color(0xFFF4F1EA);
  static const muted = Color(0xFF9A96A3);
  static const gold = Color(0xFFF2C46D);
  static const gold2 = Color(0xFFE09A3E);
  static const red = Color(0xFFFF5D6C);
  static const green = Color(0xFF5FD49A);
  static const blue = Color(0xFF7CC7FF);
  static const ink = Color(0xFF1A1205);

  static const goldGradient = LinearGradient(colors: [gold, gold2], begin: Alignment.topLeft, end: Alignment.bottomRight);

  static const userColors = [
    Color(0xFFF2C46D), Color(0xFFFF7A8A), Color(0xFF7CC7FF), Color(0xFFA98BFF), Color(0xFF5FD49A), Color(0xFFFF9F5A),
    Color(0xFFF78FE0), Color(0xFF6EE7E0), Color(0xFFD4E157), Color(0xFFFFB3A7), Color(0xFF9FB4FF), Color(0xFFC7A17A),
  ];
  static const userColorHex = ['#f2c46d', '#ff7a8a', '#7cc7ff', '#a98bff', '#5fd49a', '#ff9f5a', '#f78fe0', '#6ee7e0', '#d4e157', '#ffb3a7', '#9fb4ff', '#c7a17a'];
  static const wheel = [
    Color(0xFFF2C46D), Color(0xFFE0675F), Color(0xFF3F7FD9), Color(0xFF8A5CF6), Color(0xFF2FB67C), Color(0xFFE88A3A),
    Color(0xFFD65DB1), Color(0xFF2BB3AD), Color(0xFFB8C23A), Color(0xFFC9506B), Color(0xFF5A6EE0), Color(0xFFB68654),
  ];

  static Color hex(String? s, [Color fallback = const Color(0xFF55535C)]) {
    if (s == null) return fallback;
    var h = s.trim().replaceFirst('#', '');
    if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
    final v = int.tryParse(h, radix: 16);
    if (v == null || h.length != 6) return fallback;
    return Color(0xFF000000 | v);
  }
}

abstract final class T {
  static const sans = 'Outfit';
  static const serif = 'Instrument Serif';
  static TextStyle s(double size, {FontWeight w = FontWeight.w400, Color c = C.text, double? h, double ls = 0}) =>
      TextStyle(fontFamily: sans, fontSize: size, fontWeight: w, color: c, height: h, letterSpacing: ls);
  static TextStyle serifS(double size, {Color c = C.text, bool italic = false}) =>
      TextStyle(fontFamily: serif, fontSize: size, color: c, fontStyle: italic ? FontStyle.italic : FontStyle.normal, height: 1.1);
  static final title = serifS(30);
  static final h2 = serifS(24);
  static final body = s(15);
  static final small = s(13, c: C.muted);
  static final tiny = s(11.5, c: C.muted);
  static final kicker = s(11, w: FontWeight.w600, c: C.gold, ls: 1.6);
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: C.gold,
    onPrimary: C.ink,
    secondary: C.gold2,
    surface: C.bg,
    onSurface: C.text,
    error: C.red,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: Brightness.dark, fontFamily: T.sans);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    splashFactory: InkSparkle.splashFactory,
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text, fontFamily: T.sans),
    appBarTheme: const AppBarTheme(
      backgroundColor: C.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    dividerColor: C.line,
    sliderTheme: const SliderThemeData(
      activeTrackColor: C.gold,
      inactiveTrackColor: C.line2,
      thumbColor: C.gold,
      overlayColor: Color(0x33F2C46D),
      trackHeight: 5,
      valueIndicatorColor: C.gold,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.ink : C.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.gold : C.panel2),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.transparent : C.line2),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.gold : Colors.transparent),
      checkColor: const WidgetStatePropertyAll(C.ink),
      side: const BorderSide(color: C.line2, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.panel,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: T.s(14.5, c: C.muted),
      labelStyle: T.s(14, c: C.muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.gold, width: 1.2)),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: C.gold, selectionColor: Color(0x55F2C46D), selectionHandleColor: C.gold),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: C.sheet, surfaceTintColor: Colors.transparent, showDragHandle: true, dragHandleColor: C.line2),
    dialogTheme: const DialogThemeData(backgroundColor: C.sheet, surfaceTintColor: Colors.transparent),
    popupMenuTheme: PopupMenuThemeData(color: C.sheet, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: C.line2))),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: C.gold),
  );
}
