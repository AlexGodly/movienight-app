import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons.dart';
import '../store.dart';
import '../theme.dart';

Store get S => Store.i;

void tapHaptic() {
  if (S.haptics) HapticFeedback.selectionClick();
}

/* ---------- avatar & posters ---------- */
class Avatar extends StatelessWidget {
  const Avatar(this.uid, {super.key, this.size = 30, this.ring = false});
  final String? uid;
  final double size;
  final bool ring;
  @override
  Widget build(BuildContext context) {
    final u = S.user(uid);
    final color = C.hex(u?.color);
    final url = u?.avatarUrl;
    final letters = Text(initials(u?.name ?? '?'),
        style: T.s(size * 0.38, w: FontWeight.w700, c: const Color(0xFF15120C)), maxLines: 1, overflow: TextOverflow.clip);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: ring ? Border.all(color: C.bg, width: 2) : null,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: url == null || !url.startsWith('http')
          ? letters
          : Image.network(url, width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 3).round(),
              errorBuilder: (_, __, ___) => letters, gaplessPlayback: true),
    );
  }
}

class AvatarStack extends StatelessWidget {
  const AvatarStack(this.ids, {super.key, this.max = 4, this.size = 22});
  final List<String> ids;
  final int max;
  final double size;
  @override
  Widget build(BuildContext context) {
    final shown = ids.take(max).toList();
    final extra = ids.length - shown.length;
    return SizedBox(
      height: size,
      width: shown.length * size * 0.68 + size * 0.32 + (extra > 0 ? 26 : 0),
      child: Stack(children: [
        for (var i = 0; i < shown.length; i++) Positioned(left: i * size * 0.68, child: Avatar(shown[i], size: size, ring: true)),
        if (extra > 0) Positioned(left: shown.length * size * 0.68 + 4, top: 3, child: Text('+$extra', style: T.tiny)),
      ]),
    );
  }
}

class Poster extends StatelessWidget {
  const Poster(this.url, {super.key, this.width = 54, this.height, this.radius = 10, this.icon = Lu.film, this.label});
  final String? url;
  final double width;
  final double? height;
  final double radius;
  final IconData icon;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final h = height ?? width * 1.5;
    final fallback = Container(
      color: C.panel2,
      alignment: Alignment.center,
      child: Icon(icon, color: C.muted.withValues(alpha: 0.6), size: width * 0.36),
    );
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: h,
        child: url == null || !url!.startsWith('http')
            ? fallback
            : Image.network(url!, fit: BoxFit.cover, cacheWidth: (width * dpr).round(), gaplessPlayback: true,
                errorBuilder: (_, __, ___) => fallback,
                frameBuilder: (_, child, frame, sync) => sync
                    ? child
                    : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 220), child: frame == null ? fallback : child)),
      ),
    );
  }
}

/* ---------- buttons ---------- */
enum BtnKind { gold, normal, ghost, danger }

class Btn extends StatelessWidget {
  const Btn(this.label, {super.key, this.icon, this.onTap, this.kind = BtnKind.normal, this.small = false, this.big = false, this.expand = false, this.busy = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final BtnKind kind;
  final bool small, big, expand, busy;
  @override
  Widget build(BuildContext context) {
    final gold = kind == BtnKind.gold;
    final fg = switch (kind) { BtnKind.gold => C.ink, BtnKind.danger => C.red, _ => C.text };
    final pad = small ? const EdgeInsets.symmetric(horizontal: 11, vertical: 7) : big ? const EdgeInsets.symmetric(horizontal: 22, vertical: 15) : const EdgeInsets.symmetric(horizontal: 15, vertical: 11);
    final r = BorderRadius.circular(small ? 10 : big ? 15 : 12);
    final enabled = onTap != null && !busy;
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
        else if (icon != null)
          Icon(icon, size: small ? 15 : big ? 20 : 17, color: fg),
        if ((icon != null || busy) && label.isNotEmpty) SizedBox(width: small ? 6 : 8),
        if (label.isNotEmpty)
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(small ? 13 : big ? 16.5 : 14.5, w: gold ? FontWeight.w600 : FontWeight.w500, c: fg))),
      ],
    );
    return Opacity(
      opacity: enabled || busy ? 1 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: gold ? C.goldGradient : null,
            color: gold ? null : kind == BtnKind.danger ? const Color(0x1FFF5D6C) : kind == BtnKind.ghost ? Colors.transparent : C.panel2,
            borderRadius: r,
            border: gold ? null : Border.all(color: kind == BtnKind.danger ? const Color(0x4DFF5D6C) : C.line2),
          ),
          child: InkWell(
            borderRadius: r,
            onTap: enabled
                ? () {
                    tapHaptic();
                    onTap!();
                  }
                : null,
            child: Padding(padding: pad, child: child),
          ),
        ),
      ),
    );
  }
}

class IconBtn extends StatelessWidget {
  const IconBtn(this.icon, {super.key, this.onTap, this.tooltip, this.size = 40, this.color});
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final b = Material(
      color: Colors.transparent,
      shape: const CircleBorder(side: BorderSide(color: C.line2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                tapHaptic();
                onTap!();
              },
        child: SizedBox(width: size, height: size, child: Icon(icon, size: size * 0.45, color: onTap == null ? C.muted.withValues(alpha: 0.4) : (color ?? C.text))),
      ),
    );
    return tooltip == null ? b : Tooltip(message: tooltip!, child: b);
  }
}

/* ---------- little pieces ---------- */
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon, this.color, this.fg, this.border, this.onTap});
  final String text;
  final IconData? icon;
  final Color? color, fg, border;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final f = fg ?? C.muted;
    final p = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color ?? C.panel2, borderRadius: BorderRadius.circular(99), border: Border.all(color: border ?? C.line)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12.5, color: f), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(12, c: f, w: FontWeight.w500))),
      ]),
    );
    return onTap == null ? p : GestureDetector(onTap: onTap, child: p);
  }
}

class CountPill extends StatelessWidget {
  const CountPill(this.n, {super.key});
  final int n;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        constraints: const BoxConstraints(minWidth: 20),
        decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(99)),
        child: Text('$n', textAlign: TextAlign.center, style: T.s(11, w: FontWeight.w700, c: const Color(0xFF111111))),
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.border, this.radius = 18, this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final Color? color, border;
  final double radius;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(color: color ?? C.panel, borderRadius: r, border: Border.all(color: border ?? C.line)),
        child: onTap == null ? Padding(padding: padding, child: child) : InkWell(borderRadius: r, onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

class Kicker extends StatelessWidget {
  const Kicker(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: C.gold), const SizedBox(width: 6)],
        Text(text.toUpperCase(), style: T.kicker),
      ]);
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.title, this.text, {super.key, this.icon = Lu.popcorn, this.action});
  final String title, text;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 34, color: C.muted.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: T.serifS(24)),
          const SizedBox(height: 6),
          Text(text, textAlign: TextAlign.center, style: T.small),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

/// Segmented control like the website's.
class Seg<V> extends StatelessWidget {
  const Seg({super.key, required this.value, required this.items, required this.onChanged, this.expand = false, this.scroll = false});
  final V value;
  final List<(V, String, IconData?, int?)> items;
  final ValueChanged<V> onChanged;
  final bool expand, scroll;
  @override
  Widget build(BuildContext context) {
    final buttons = [
      for (final (v, label, icon, count) in items)
        _segBtn(v == value, label, icon, count, () {
          if (v != value) {
            tapHaptic();
            onChanged(v);
          }
        }),
    ];
    final row = Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [for (final b in buttons) expand ? Expanded(child: b) : b]);
    final box = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(13), border: Border.all(color: C.line)),
      child: scroll ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: row) : row,
    );
    return box;
  }

  Widget _segBtn(bool on, String label, IconData? icon, int? count, VoidCallback tap) => GestureDetector(
        onTap: tap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: on ? C.panel2 : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? C.line2 : Colors.transparent),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: 15, color: on ? C.text : C.muted), if (label.isNotEmpty) const SizedBox(width: 6)],
            if (label.isNotEmpty) Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(13.5, w: FontWeight.w500, c: on ? C.text : C.muted))),
            if (count != null) CountPill(count),
          ]),
        ),
      );
}

class ToggleRow extends StatelessWidget {
  const ToggleRow(this.label, this.value, this.onChanged, {super.key, this.sub, this.icon});
  final String label;
  final String? sub;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            if (icon != null) ...[Icon(icon, size: 18, color: C.muted), const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: T.s(14.5)),
                if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub!, style: T.tiny)),
              ]),
            ),
            Switch(value: value, onChanged: onChanged),
          ]),
        ),
      );
}

class UserLink extends StatelessWidget {
  const UserLink(this.uid, {super.key, this.avatar = true, this.style, this.onTap});
  final String? uid;
  final bool avatar;
  final TextStyle? style;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final u = S.user(uid);
    return GestureDetector(
      onTap: u == null ? null : onTap,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (avatar) ...[Avatar(uid, size: 20), const SizedBox(width: 6)],
        Flexible(child: Text(u?.name ?? 'Nobody', maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? T.s(13, c: u == null ? C.muted : C.text, w: FontWeight.w500))),
      ]),
    );
  }
}

/* ---------- sheets & dialogs ---------- */
Future<T?> openSheet<T>(BuildContext context, Widget Function(BuildContext) builder, {bool full = false}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: C.sheet,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: full ? SizedBox(height: MediaQuery.sizeOf(ctx).height * 0.9, child: builder(ctx)) : builder(ctx),
    ),
  );
}

/// A scrolling sheet body with a title.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.title, required this.children, this.sub, this.actions});
  final String title;
  final String? sub;
  final List<Widget> children;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          children: [
            Text(title, style: T.serifS(28)),
            if (sub != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(sub!, style: T.small)),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
      if (actions != null)
        Container(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
          child: Row(children: [for (var i = 0; i < actions!.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: actions![i])]]),
        ),
    ]);
  }
}

Future<bool> confirmBox(BuildContext context, String title, String text, String yes, {bool danger = true}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: C.line2)),
      title: Text(title, style: T.serifS(26)),
      content: Text(text, style: T.s(14.5, c: C.muted)),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Btn('Cancel', kind: BtnKind.ghost, onTap: () => Navigator.pop(ctx, false)),
        Btn(yes, kind: danger ? BtnKind.danger : BtnKind.gold, onTap: () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  return r == true;
}

class Field extends StatelessWidget {
  const Field(this.label, {super.key, required this.child, this.hint});
  final String label;
  final String? hint;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(label, style: T.s(13, c: C.muted, w: FontWeight.w500)),
            if (hint != null) ...[const SizedBox(width: 6), Flexible(child: Text(hint!, style: T.tiny, overflow: TextOverflow.ellipsis))],
          ]),
          const SizedBox(height: 6),
          child,
        ]),
      );
}

/// Searchable picker (people, collections, …) shown as a field that opens a search sheet.
class PickOption {
  PickOption(this.id, this.label, {this.leading, this.sub});
  final String id, label;
  final Widget? leading;
  final String? sub;
}

class PickerField extends StatelessWidget {
  const PickerField({super.key, required this.value, required this.options, required this.onChanged, this.placeholder = 'Choose…', this.title = 'Choose', this.enabled = true});
  final String value;
  final List<PickOption> options;
  final ValueChanged<String> onChanged;
  final String placeholder, title;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    PickOption? cur;
    for (final o in options) {
      if (o.id == value) cur = o;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: !enabled
          ? null
          : () async {
              final r = await openSheet<String>(context, (ctx) => _PickSheet(title: title, options: options, value: value), full: true);
              if (r != null) onChanged(r);
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
        child: Row(children: [
          if (cur?.leading != null) ...[cur!.leading!, const SizedBox(width: 10)],
          Expanded(child: Text(cur?.label ?? placeholder, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(14.5, c: cur == null || cur.id.isEmpty ? C.muted : C.text))),
          const Icon(Lu.search, size: 16, color: C.muted),
        ]),
      ),
    );
  }
}

class _PickSheet extends StatefulWidget {
  const _PickSheet({required this.title, required this.options, required this.value});
  final String title, value;
  final List<PickOption> options;
  @override
  State<_PickSheet> createState() => _PickSheetState();
}

class _PickSheetState extends State<_PickSheet> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final list = widget.options.where((o) => q.isEmpty || o.label.toLowerCase().contains(q) || (o.sub ?? '').toLowerCase().contains(q)).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: T.serifS(26)),
          const SizedBox(height: 12),
          TextField(
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Search…', prefixIcon: Icon(Lu.search, size: 18)),
            onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
          ),
        ]),
      ),
      Expanded(
        child: list.isEmpty
            ? const EmptyState('No matches', 'Try another search.', icon: Lu.search)
            : ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final o = list[i];
                  final on = o.id == widget.value;
                  return ListTile(
                    leading: o.leading,
                    title: Text(o.label, style: T.s(15, c: o.id.isEmpty ? C.muted : C.text)),
                    subtitle: o.sub == null ? null : Text(o.sub!, style: T.tiny),
                    trailing: on ? const Icon(Lu.check, color: C.gold, size: 18) : null,
                    onTap: () => Navigator.pop(context, o.id),
                  );
                },
              ),
      ),
    ]);
  }
}

List<PickOption> crewOptions({bool none = true}) => [
      if (none) PickOption('', 'Nobody', leading: const CircleAvatar(radius: 13, backgroundColor: C.panel2, child: Icon(Lu.user, size: 13, color: C.muted))),
      for (final u in S.users) PickOption(u.id, '${u.name}${u.id == S.me?.id ? ' (me)' : ''}', leading: Avatar(u.id, size: 26), sub: u.username == null ? null : '@${u.username}'),
    ];

List<PickOption> colOptions() => [
      PickOption('', 'No collection', leading: const Icon(Lu.film, size: 18, color: C.muted)),
      for (final c in S.collections) PickOption(c.id, c.name, leading: const Icon(Lu.libraryBig, size: 18, color: C.gold), sub: '${S.colItems(c.id).length} movies'),
    ];

/* ---------- toasts ---------- */
class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.child});
  final Widget child;
  @override
  State<ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<ToastHost> {
  final _items = <(int, Toast)>[];
  int _n = 0;
  @override
  void initState() {
    super.initState();
    S.toasts.stream.listen(_add);
    S.spinAlerts.stream.listen((t) => _add(Toast(t, kind: 'spin')));
  }

  void _add(Toast t) {
    if (!mounted) return;
    final id = ++_n;
    setState(() => _items.add((id, t)));
    if (t.kind == 'err' && S.haptics) HapticFeedback.mediumImpact();
    Future.delayed(Duration(milliseconds: t.kind == 'spin' ? 6500 : t.kind == 'err' ? 4200 : 2600), () {
      if (mounted) setState(() => _items.removeWhere((x) => x.$1 == id));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      Positioned(
        left: 16,
        right: 16,
        top: MediaQuery.paddingOf(context).top + 10,
        child: IgnorePointer(
          ignoring: _items.isEmpty,
          child: Column(children: [
            for (final (id, t) in _items.reversed.take(3))
              TweenAnimationBuilder<double>(
                key: ValueKey(id),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * -14), child: child)),
                child: GestureDetector(
                  onTap: () => setState(() => _items.removeWhere((x) => x.$1 == id)),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: t.kind == 'spin' ? C.goldGradient : null,
                      color: t.kind == 'spin' ? null : const Color(0xF21D1D25),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: t.kind == 'err' ? const Color(0x66FF5D6C) : C.line2),
                      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))],
                    ),
                    child: Row(children: [
                      Icon(t.kind == 'err' ? Lu.triangleAlert : t.kind == 'spin' ? Lu.ferrisWheel : Lu.circleCheck, size: 18, color: t.kind == 'err' ? C.red : t.kind == 'spin' ? C.ink : C.green),
                      const SizedBox(width: 10),
                      Expanded(child: Text(t.text, style: T.s(14, c: t.kind == 'spin' ? C.ink : C.text, w: t.kind == 'spin' ? FontWeight.w600 : FontWeight.w400))),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    ]);
  }
}

/// Rebuilds whenever the store changes.
class Live extends StatelessWidget {
  const Live({super.key, required this.builder});
  final WidgetBuilder builder;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: S, builder: (ctx, _) => builder(ctx));
}

String roleLabel(String r) => r == 'admin' ? 'Admin' : r == 'viewer' ? 'View only' : 'Member';
const roleHelp = {
  'member': 'Can add, edit and rate movies, spin and watch. Logs in with just the username (unless you set a password).',
  'admin': 'Can do everything, including managing the crew. Needs a password.',
  'viewer': 'Can look around, spin, rate, ask for invites and mark seen movies, but can’t change the list.',
};

/// The list/grid toggle used on several pages.
class ViewToggle extends StatelessWidget {
  const ViewToggle({super.key});
  @override
  Widget build(BuildContext context) => Seg<bool>(
        value: S.grid,
        items: const [(false, '', Lu.list, null), (true, '', Lu.layoutGrid, null)],
        onChanged: (g) => S.setPref('set.listView', g ? 'grid' : 'list'),
      );
}

Color userColor(String? id) => C.hex(S.user(id)?.color);
