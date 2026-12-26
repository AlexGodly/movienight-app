import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'movie_widgets.dart';
import 'nav.dart';
import 'sheets.dart';
import 'widgets.dart';

const _tau = math.pi * 2;

void _tick() {
  if (S.sound) SystemSound.play(SystemSoundType.click);
  if (S.haptics) HapticFeedback.selectionClick();
}

class WheelScreen extends StatefulWidget {
  const WheelScreen({super.key, required this.openQueue});
  final VoidCallback openQueue;
  @override
  State<WheelScreen> createState() => _WheelScreenState();
}

class _WheelScreenState extends State<WheelScreen> with TickerProviderStateMixin {
  late final AnimationController _wheel = AnimationController(vsync: this);
  late final AnimationController _reel = AnimationController(vsync: this);
  final _rotation = ValueNotifier<double>(0);
  final _reelX = ValueNotifier<double>(0);
  List<Entry>? _frozen; // entries drawn during a spin (sync updates must not change slices mid-spin)
  List<Entry> _strip = [];
  int _reelTarget = 7;
  bool spinning = false;
  bool _rerolling = false;
  final _confetti = GlobalKey<_ConfettiState>();

  @override
  void dispose() {
    _wheel.dispose();
    _reel.dispose();
    super.dispose();
  }

  Future<void> spin() async {
    final items = S.wheelEntries;
    if (spinning || items.isEmpty) return;
    if (S.spinMode == 'reel') return _spinReel(items);
    setState(() {
      spinning = true;
      _frozen = items;
    });
    final rnd = math.Random();
    final n = items.length, seg = _tau / n;
    final idx = rnd.nextInt(n);
    final jitter = (rnd.nextDouble() - 0.5) * seg * 0.7;
    final target = -math.pi / 2 - (idx + 0.5) * seg - jitter;
    final start = _rotation.value;
    final delta = (((target - start) % _tau) + _tau) % _tau;
    final end = start + delta + _tau * (5 + rnd.nextInt(3));
    final dur = Duration(milliseconds: 5200 + rnd.nextInt(1200));
    var lastSeg = ((((-math.pi / 2 - start) % _tau) + _tau) % _tau / seg).floor();
    void listener() {
      final t = Curves.easeOutQuart.transform(_wheel.value);
      _rotation.value = start + (end - start) * t;
      final s = ((((-math.pi / 2 - _rotation.value) % _tau) + _tau) % _tau / seg).floor();
      if (s != lastSeg) {
        lastSeg = s;
        _tick();
      }
    }

    _wheel.duration = dur;
    _wheel.addListener(listener);
    await _wheel.forward(from: 0);
    _wheel.removeListener(listener);
    _rotation.value = ((_rotation.value % _tau) + _tau) % _tau;
    if (!mounted) return;
    setState(() {
      spinning = false;
      _frozen = null;
    });
    _showResult(items[idx]);
  }

  Future<void> _spinReel(List<Entry> entries) async {
    final rnd = math.Random();
    final picked = entries[rnd.nextInt(entries.length)];
    const length = 72;
    _reelTarget = 7;
    final out = <Entry>[];
    var bag = <Entry>[];
    for (var i = 0; i < length; i++) {
      if (i == _reelTarget) {
        out.add(picked);
        continue;
      }
      if (bag.isEmpty) bag = [...entries]..shuffle(rnd);
      var e = bag.removeLast();
      if (out.isNotEmpty && identical(out.last, e) && entries.length > 1) {
        bag.insert(0, e);
        e = bag.removeLast();
      }
      out.add(e);
    }
    final width = MediaQuery.sizeOf(context).width - 32;
    const w = _ReelView.cardW, step = _ReelView.step;
    final half = width / 2;
    final startX = -((length - 4) * step + w / 2 - half);
    final jitter = (rnd.nextDouble() - 0.5) * w * 0.7;
    final endX = -(_reelTarget * step + w / 2 - half + jitter);
    setState(() {
      spinning = true;
      _strip = out;
    });
    _reelX.value = startX;
    var last = -1;
    void listener() {
      final t = 1 - math.pow(1 - _reel.value, 4.2).toDouble();
      _reelX.value = startX + (endX - startX) * t;
      final idx = ((half - _reelX.value) / step).floor();
      if (idx != last) {
        last = idx;
        _tick();
      }
    }

    _reel.duration = Duration(milliseconds: 6200 + rnd.nextInt(1200));
    _reel.addListener(listener);
    await _reel.forward(from: 0);
    _reel.removeListener(listener);
    if (S.haptics) HapticFeedback.heavyImpact();
    await Future.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    setState(() => spinning = false);
    _showResult(picked);
  }

  void _showResult(Entry e) {
    final m = S.itemById(e.item.id);
    if (m == null || !m.isPool) {
      S.toast('That one was just changed by someone — spin again', 'err');
      return;
    }
    S.act('spin.log', {'title': m.title, 'item_id': m.id, 'mode': S.spinMode == 'reel' ? 'reel' : 'wheel', 'reroll': _rerolling}, true).catchError((_) => <String, dynamic>{});
    _rerolling = false;
    if (S.haptics) HapticFeedback.heavyImpact();
    if (S.confetti) _confetti.currentState?.burst();
    openSheet(context, (ctx) => _ResultSheet(entry: e, onReroll: () {
          Navigator.pop(ctx);
          _rerolling = true;
          setState(() => S.skipped.add(e.id));
          Future.delayed(const Duration(milliseconds: 300), spin);
        }));
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Live(builder: (context) {
        final items = _frozen ?? S.wheelEntries;
        final reel = S.spinMode == 'reel';
        final onW = S.onWheelAll.length, inQ = S.queuedAll.length, cap = S.wheelCap;
        final wheelIds = S.onWheelAll.map((e) => e.id).toSet();
        final colsOn = S.collections.where((c) => c.onWheel && S.nextOf(c.id) != null && wheelIds.contains('c:${c.id}')).toList();
        final skippedLabels = [
          ...S.pool.where((m) => S.skipped.contains(m.id)).map((m) => m.title),
          ...S.collections.where((c) => S.skipped.contains('c:${c.id}')).map((c) => c.name),
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            Center(
              child: Seg<String>(
                value: S.spinMode,
                items: const [('wheel', 'Wheel', Lu.ferrisWheel, null), ('reel', 'Reel', Lu.film, null)],
                onChanged: (v) {
                  if (!spinning) S.setPref('set.spinMode', v);
                },
              ),
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              _emptyWheel(context)
            else if (reel)
              _ReelView(entries: items, strip: spinning ? _strip : null, x: _reelX, target: _reelTarget, onTap: spin)
            else
              GestureDetector(
                onTap: spin,
                child: RepaintBoundary(child: _WheelView(entries: items, rotation: _rotation)),
              ),
            const SizedBox(height: 18),
            Center(
              child: SizedBox(
                width: 260,
                child: Btn(spinning ? 'Spinning…' : reel ? 'Roll' : 'Spin the wheel', icon: reel ? Lu.dices : Lu.ferrisWheel, kind: BtnKind.gold, big: true, expand: true, onTap: spinning || items.isEmpty ? null : spin),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: GestureDetector(
                onTap: widget.openQueue,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: C.panel, borderRadius: BorderRadius.circular(99), border: Border.all(color: C.line)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Lu.ferrisWheel, size: 15, color: C.gold),
                    const SizedBox(width: 7),
                    Text.rich(TextSpan(children: [
                      TextSpan(text: '$onW', style: const TextStyle(fontWeight: FontWeight.w700, color: C.text)),
                      TextSpan(text: '${cap > 0 ? ' of $cap' : ''} on the wheel'),
                      if (inQ > 0) ...[const TextSpan(text: ' · '), TextSpan(text: '$inQ', style: const TextStyle(fontWeight: FontWeight.w700, color: C.text)), const TextSpan(text: ' in the queue')],
                    ]), style: T.s(13, c: C.muted)),
                    const SizedBox(width: 8),
                    const Icon(Lu.chevronRight, size: 15, color: C.muted),
                  ]),
                ),
              ),
            ),
            if (colsOn.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('Also on the wheel', style: T.small, textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                for (final c in colsOn) Pill('${c.name} · next: ${S.nextOf(c.id)!.title}', icon: Lu.libraryBig, fg: S.skipped.contains('c:${c.id}') ? C.muted : C.gold, onTap: () => openCollection(context, c.id)),
              ]),
            ],
            if (skippedLabels.isNotEmpty) ...[
              const SizedBox(height: 14),
              Panel(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('Skipped this round', style: T.s(13.5, w: FontWeight.w600))),
                    Btn('Bring them back', small: true, kind: BtnKind.ghost, icon: Lu.rotateCcw, onTap: () => setState(S.skipped.clear)),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final t in skippedLabels) Pill(t)]),
                ]),
              ),
            ],
            const SizedBox(height: 18),
            if (!S.isViewer) const _QuickAdd(),
            const SizedBox(height: 14),
            _LastWatched(),
            const SizedBox(height: 14),
            if (!S.isViewer)
              Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                Btn('Paste a list', icon: Lu.clipboardList, small: true, onTap: () => openImport(context)),
                Btn('Edit as text', icon: Lu.pencil, small: true, onTap: () => openEntriesEditor(context)),
                Btn('Shuffle', icon: Lu.shuffle, small: true, onTap: () async {
                  final ids = S.pool.map((m) => m.id).toList()..shuffle();
                  if (await S.tryAct('pool.reorder', {'ids': ids, 'label': 'shuffled the list'})) S.toast('Shuffled');
                }),
                Btn('A–Z', icon: Lu.arrowDownAZ, small: true, onTap: () async {
                  final p = [...S.pool]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
                  if (await S.tryAct('pool.reorder', {'ids': p.map((m) => m.id).toList(), 'label': 'sorted the list A–Z'})) S.toast('Sorted A–Z');
                }),
                Btn('New collection', icon: Lu.libraryBig, small: true, onTap: () => openColEditor(context)),
              ]),
          ],
        );
      }),
      Positioned.fill(child: IgnorePointer(child: _Confetti(key: _confetti))),
    ]);
  }

  Widget _emptyWheel(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF16161D)),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(S.skipped.isNotEmpty ? 'Everything was skipped' : 'The wheel is empty', textAlign: TextAlign.center, style: T.serifS(26)),
            const SizedBox(height: 8),
            Text(S.skipped.isNotEmpty ? 'Bring the skipped movies back to spin again.' : 'Recommend a movie below to get started.', textAlign: TextAlign.center, style: T.small),
          ]),
        ),
      );
}

/* ---------- the wheel ---------- */
class _WheelView extends StatelessWidget {
  const _WheelView({required this.entries, required this.rotation});
  final List<Entry> entries;
  final ValueNotifier<double> rotation;
  @override
  Widget build(BuildContext context) {
    final size = math.min(MediaQuery.sizeOf(context).width - 32, 520.0);
    return Center(
      child: SizedBox(
        width: size,
        height: size + 14,
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned(top: 14, child: CustomPaint(size: Size.square(size), painter: _WheelPainter(entries, rotation))),
          const Positioned(top: 0, child: _Pointer()),
        ]),
      ),
    );
  }
}

class _Pointer extends StatelessWidget {
  const _Pointer();
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(34, 40), painter: _PointerPainter());
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(s.width / 2, s.height)
      ..lineTo(0, 6)
      ..quadraticBezierTo(s.width / 2, -4, s.width, 6)
      ..close();
    canvas.drawShadow(p, Colors.black, 6, false);
    canvas.drawPath(p, Paint()..shader = const LinearGradient(colors: [Color(0xFFFFE2A3), C.gold, C.gold2], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(Offset.zero & s));
    canvas.drawCircle(Offset(s.width / 2, 12), 4, Paint()..color = const Color(0xFF3A2A10));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Draws slices once into a cached picture; each frame just rotates it (cheap at 120 Hz).
class _WheelPainter extends CustomPainter {
  _WheelPainter(this.entries, this.rotation) : super(repaint: rotation);
  final List<Entry> entries;
  final ValueNotifier<double> rotation;
  static final _cache = <String, ui.Picture>{};

  ui.Picture _picture(Size size) {
    final key = '${size.width.round()}:${entries.map((e) => '${e.id}${e.label}').join('|')}';
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 6) _cache.clear();
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final R = size.width / 2, r = R - 26, c = Offset.zero;
    final n = entries.length, seg = _tau / n;
    for (var i = 0; i < n; i++) {
      final a0 = i * seg;
      var ci = i % C.wheel.length;
      if (i == n - 1 && n > 1 && ci == 0) ci = 1 + (i % (C.wheel.length - 1));
      final col = C.wheel[ci];
      final path = Path()
        ..moveTo(0, 0)
        ..arcTo(Rect.fromCircle(center: c, radius: r), a0, seg, false)
        ..close();
      final dark = Color.lerp(col, Colors.black, 0.32)!;
      canvas.drawPath(path, Paint()..shader = RadialGradient(colors: [dark, col], stops: const [0.15, 1]).createShader(Rect.fromCircle(center: c, radius: r)));
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0x59000000));
      // label along the slice
      final fontSize = math.max(n > 40 ? 9.0 : 11.5, math.min(26.0, seg * r * 0.5));
      final light = col.computeLuminance() > 0.45;
      final tp = TextPainter(
        text: TextSpan(text: entries[i].label, style: TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w600, fontSize: fontSize, color: light ? C.ink : Colors.white, shadows: const [Shadow(color: Color(0x40000000), blurRadius: 4)])),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: r * 0.68);
      canvas.save();
      canvas.rotate(a0 + seg / 2);
      tp.paint(canvas, Offset(r - 20 - tp.width, -tp.height / 2));
      canvas.restore();
    }
    // pegs
    final pegs = math.min(n, 60);
    final peg = Paint()..color = C.gold;
    for (var i = 0; i < pegs; i++) {
      final a = i * (_tau / pegs);
      canvas.drawCircle(Offset(math.cos(a) * (R - 14), math.sin(a) * (R - 14)), 4.2, peg);
    }
    final pic = rec.endRecording();
    _cache[key] = pic;
    return pic;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final R = size.width / 2, r = R - 26;
    final c = Offset(R, R);
    // rim
    canvas.drawCircle(c, R - 2, Paint()..shader = const LinearGradient(colors: [Color(0xFF3A3020), Color(0xFF1B1712), Color(0xFF3A3020)], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(Offset.zero & size));
    canvas.save();
    canvas.translate(R, R);
    canvas.rotate(rotation.value);
    canvas.drawPicture(_picture(size));
    canvas.restore();
    // shine + hub
    canvas.drawCircle(c, r, Paint()..shader = RadialGradient(center: const Alignment(0, -0.4), colors: const [Color(0x1AFFFFFF), Color(0x00FFFFFF)]).createShader(Rect.fromCircle(center: c, radius: r)));
    canvas.drawCircle(c, R * 0.13, Paint()..shader = const RadialGradient(colors: [Color(0xFF2A2418), Color(0xFF0F0D0A)]).createShader(Rect.fromCircle(center: c, radius: R * 0.13)));
    canvas.drawCircle(c, R * 0.13, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = C.gold);
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.entries != entries;
}

/* ---------- the reel (case-opening style) ---------- */
class _ReelView extends StatelessWidget {
  const _ReelView({required this.entries, required this.strip, required this.x, required this.target, required this.onTap});
  static const cardW = 132.0, step = 144.0;
  final List<Entry> entries;
  final List<Entry>? strip;
  final ValueNotifier<double> x;
  final int target;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final idle = strip == null;
    final list = idle ? [for (var i = 0; i < 12; i++) entries[i % entries.length]] : strip!;
    return GestureDetector(
      onTap: idle ? onTap : null,
      child: Container(
        height: 250,
        decoration: BoxDecoration(color: const Color(0xFF0E0E14), borderRadius: BorderRadius.circular(22), border: Border.all(color: C.line)),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(builder: (context, box) {
          final half = box.maxWidth / 2;
          return Stack(children: [
            if (idle)
              Positioned.fill(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Row(children: [for (final e in list) _card(e)]),
                ),
              )
            else
              AnimatedBuilder(
                animation: x,
                builder: (_, child) => Transform.translate(offset: Offset(x.value, 0), child: child),
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  maxWidth: double.infinity,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [for (final e in list) _card(e)]),
                ),
              ),
            // fade edges
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: const [Color(0xFF0E0E14), Color(0x000E0E14), Color(0x000E0E14), Color(0xFF0E0E14)], stops: const [0, 0.18, 0.82, 1])),
                ),
              ),
            ),
            Positioned(left: half - 1, top: 0, bottom: 0, child: Container(width: 2, color: C.gold)),
            Positioned(left: half - 11, top: 0, child: CustomPaint(size: const Size(22, 14), painter: _TriPainter(down: true))),
            Positioned(left: half - 11, bottom: 0, child: CustomPaint(size: const Size(22, 14), painter: _TriPainter(down: false))),
            if (idle)
              Positioned(left: 0, right: 0, bottom: 14, child: Center(child: Pill('Tap to roll', icon: Lu.dices, color: const Color(0xCC09090D), fg: C.gold))),
          ]);
        }),
      ),
    );
  }

  Widget _card(Entry e) {
    final c = userColor(e.recommendedBy);
    return Container(
      width: cardW,
      height: 210,
      margin: const EdgeInsets.symmetric(horizontal: (step - cardW) / 2),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border(bottom: BorderSide(color: c, width: 4)), color: C.panel2),
      clipBehavior: Clip.antiAlias,
      child: Stack(fit: StackFit.expand, children: [
        Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [c.withValues(alpha: 0.35), const Color(0xFF15151C)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
          child: Text(e.label, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: T.serifS(20)),
        ),
        if (e.poster != null) Poster(e.poster, width: cardW, height: 210, radius: 0),
        if (e.isCol) const Positioned(top: 6, right: 6, child: Icon(Lu.libraryBig, size: 16, color: C.gold)),
      ]),
    );
  }
}

class _TriPainter extends CustomPainter {
  _TriPainter({required this.down});
  final bool down;
  @override
  void paint(Canvas canvas, Size s) {
    final p = down
        ? (Path()
          ..moveTo(0, 0)
          ..lineTo(s.width, 0)
          ..lineTo(s.width / 2, s.height)
          ..close())
        : (Path()
          ..moveTo(0, s.height)
          ..lineTo(s.width, s.height)
          ..lineTo(s.width / 2, 0)
          ..close());
    canvas.drawPath(p, Paint()..color = C.gold);
  }

  @override
  bool shouldRepaint(_TriPainter old) => false;
}

/* ---------- result ---------- */
class _ResultSheet extends StatelessWidget {
  const _ResultSheet({required this.entry, required this.onReroll});
  final Entry entry;
  final VoidCallback onReroll;
  @override
  Widget build(BuildContext context) {
    return Live(builder: (context) {
      final m = S.itemById(entry.item.id);
      if (m == null) return const SizedBox(height: 200, child: EmptyState('Gone', 'Someone just removed this movie.'));
      final c = entry.isCol ? S.col(entry.col!.id) : null;
      final purl = m.posterUrl ?? c?.posterUrl;
      final inv = S.inviteIds(m), seen = S.seenIds(m);
      final list = c == null ? const <Item>[] : S.colItems(c.id);
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
        child: Column(children: [
          Kicker(c != null ? 'Tonight’s pick · collection' : 'Tonight’s pick', icon: Lu.partyPopper),
          const SizedBox(height: 14),
          if (purl != null)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.85, end: 1),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x80F2C46D), blurRadius: 40, spreadRadius: -8)]),
                child: Poster(purl, width: 170, radius: 18),
              ),
            ),
          const SizedBox(height: 16),
          Text(m.title, textAlign: TextAlign.center, style: T.serifS(36)),
          const SizedBox(height: 6),
          if (c != null)
            Pill('${c.name} · part ${list.indexWhere((x) => x.id == m.id) + 1} of ${list.length}', icon: Lu.libraryBig, fg: C.gold, onTap: () {
              Navigator.pop(context);
              openCollection(context, c.id);
            })
          else if (m.year.isNotEmpty)
            Text(m.year, style: T.small),
          const SizedBox(height: 14),
          if (m.recommendedBy != null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Avatar(m.recommendedBy, size: 26),
              const SizedBox(width: 8),
              Text('Recommended by ', style: T.s(14, c: C.muted)),
              UserLink(m.recommendedBy, avatar: false, style: T.s(14, w: FontWeight.w600), onTap: () {
                Navigator.pop(context);
                openProfile(context, m.recommendedBy!);
              }),
            ])
          else
            Text('No one claimed this one', style: T.small),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              _line(Lu.bell, inv.isEmpty ? 'Nobody asked for an invite yet' : 'Invite: ${inv.map(S.uname).join(', ')}', inv, C.gold),
              const SizedBox(height: 8),
              _line(Lu.eye, seen.isEmpty ? 'Nobody has seen it before' : 'Seen it before: ${seen.map(S.uname).join(', ')}', seen, C.blue),
            ]),
          ),
          const SizedBox(height: 12),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [RatePills(m, big: true), MineToggles(m, big: true)]),
          if (m.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text('“${m.note}”', textAlign: TextAlign.center, style: T.s(15, c: C.muted).copyWith(fontStyle: FontStyle.italic))),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: Btn('Re-roll', icon: Lu.dices, onTap: S.wheelEntries.length < 2 ? null : onReroll)),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: Btn('Watch it', icon: Lu.popcorn, kind: BtnKind.gold, onTap: S.isViewer
                  ? null
                  : () {
                      Navigator.pop(context);
                      openWatch(context, m, 'watch');
                    }),
            ),
          ]),
          const SizedBox(height: 10),
          Btn('Copy the invite', icon: Lu.copy, kind: BtnKind.ghost, expand: true, onTap: () async {
            await Clipboard.setData(ClipboardData(text: S.inviteText(m)));
            S.toast('Invite copied — paste it in your group chat');
          }),
        ]),
      );
    });
  }

  Widget _line(IconData ic, String text, List<String> ids, Color c) => Row(children: [
        Icon(ic, size: 16, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: T.s(13.5, c: ids.isEmpty ? C.muted : C.text))),
        if (ids.isNotEmpty) AvatarStack(ids, max: 6),
      ]);
}

/* ---------- quick add ---------- */
class _QuickAdd extends StatefulWidget {
  const _QuickAdd();
  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  final title = TextEditingController();
  String by = S.me?.id ?? '';
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Kicker('Recommend a movie', icon: Lu.plus),
        const SizedBox(height: 12),
        TextField(
          controller: title,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _add(),
          decoration: const InputDecoration(hintText: 'Movie title'),
        ),
        const SizedBox(height: 10),
        PickerField(title: 'Recommended by', value: by, options: crewOptions(), onChanged: (v) => setState(() => by = v)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Btn('More details', icon: Lu.slidersHorizontal, kind: BtnKind.ghost, onTap: () {
              openAddMovie(context, prefill: {'title': title.text, 'recommended_by': by});
              title.clear();
            }),
          ),
          const SizedBox(width: 10),
          Expanded(child: Btn('Add', icon: Lu.plus, kind: BtnKind.gold, busy: busy, onTap: _add)),
        ]),
      ]),
    );
  }

  Future<void> _add() async {
    final t = title.text.trim();
    if (t.isEmpty) return;
    setState(() => busy = true);
    try {
      await S.act('item.add', {'title': t, 'recommended_by': by.isEmpty ? null : by, 'notify': true});
      title.clear();
      S.toast('Added “$t”');
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }
}

class _LastWatched extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final w = S.watched;
    final last = w.isEmpty ? null : w.first;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Kicker('Last watched', icon: Lu.history),
        const SizedBox(height: 12),
        if (last == null)
          Text('Nothing yet — spin it!', style: T.small)
        else
          GestureDetector(
            onTap: () => openMovieActions(context, last),
            child: Row(children: [
              Poster(last.posterUrl ?? S.col(last.collectionId)?.posterUrl, width: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(last.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(15, w: FontWeight.w600)),
                  Text('by ${S.uname(last.recommendedBy)} · ${ago(last.watchedAt)}', style: T.tiny),
                ]),
              ),
              if (S.avgOf(last) != null) ScoreBadge(S.avgOf(last), S.ratingCount(last), size: 42) else Btn('Rate it', small: true, kind: BtnKind.gold, onTap: () => openWatch(context, last, 'rate')),
            ]),
          ),
      ]),
    );
  }
}

/* ---------- confetti ---------- */
class _Confetti extends StatefulWidget {
  const _Confetti({super.key});
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _P {
  _P(this.x, this.y, this.vx, this.vy, this.c, this.r, this.vr, this.w, this.h);
  double x, y, vx, vy, r;
  final double vr, w, h;
  final Color c;
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  final _ps = <_P>[];
  Duration _last = Duration.zero;

  void burst() {
    final rnd = math.Random();
    final size = MediaQuery.sizeOf(context);
    const colors = [C.gold, Colors.white, Color(0xFFFF7A8A), Color(0xFF7CC7FF), C.gold2];
    _ps.clear();
    for (var i = 0; i < 140; i++) {
      final a = -math.pi / 2 + (rnd.nextDouble() - 0.5) * 1.6;
      final sp = 520 + rnd.nextDouble() * 720;
      _ps.add(_P(size.width / 2, size.height * 0.36, math.cos(a) * sp, math.sin(a) * sp, colors[rnd.nextInt(colors.length)], rnd.nextDouble() * math.pi, (rnd.nextDouble() - 0.5) * 12, 6 + rnd.nextDouble() * 5, 9 + rnd.nextDouble() * 6));
    }
    _last = Duration.zero;
    _c.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      final now = _c.lastElapsedDuration ?? Duration.zero;
      final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
      _last = now;
      for (final p in _ps) {
        p.vy += 1500 * dt;
        p.vx *= 0.985;
        p.vy *= 0.985;
        p.x += p.vx * dt;
        p.y += p.vy * dt;
        p.r += p.vr * dt;
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ConfettiPainter(_ps, _c), size: Size.infinite);
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.ps, this.anim) : super(repaint: anim);
  final List<_P> ps;
  final AnimationController anim;
  @override
  void paint(Canvas canvas, Size size) {
    if (!anim.isAnimating) return;
    final fade = anim.value < 0.75 ? 1.0 : (1 - anim.value) / 0.25;
    final paint = Paint();
    for (final p in ps) {
      paint.color = p.c.withValues(alpha: fade);
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.r);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.w, height: p.h * (0.4 + 0.6 * math.cos(p.r * 2).abs())), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => true;
}
