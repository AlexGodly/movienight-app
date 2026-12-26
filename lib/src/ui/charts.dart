import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';

class Bar {
  Bar(this.label, this.value, this.color, {this.tip});
  final String label;
  final double value;
  final Color color;
  final String? tip;
}

/// Rounded bar chart (the website uses Chart.js; this draws the same look natively).
/// Bars grow in when they appear; tap a bar to see its value.
class BarChart extends StatefulWidget {
  const BarChart(this.bars, {super.key, this.max, this.height = 220, this.format});
  final List<Bar> bars;
  final double? max;
  final double height;
  final String Function(double)? format;
  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..forward();
  int? _sel;

  @override
  void didUpdateWidget(BarChart old) {
    super.didUpdateWidget(old);
    if (old.bars.length != widget.bars.length) _a.forward(from: 0);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.bars.isEmpty) return SizedBox(height: 80, child: Center(child: Text('Nothing to show yet', style: T.small)));
    final bars = widget.bars;
    final minW = bars.length * 34.0;
    return LayoutBuilder(builder: (context, box) {
      final w = math.max(box.maxWidth, minW);
      final chart = GestureDetector(
        onTapDown: (d) {
          final step = w / bars.length;
          final i = (d.localPosition.dx / step).floor().clamp(0, bars.length - 1);
          setState(() => _sel = _sel == i ? null : i);
        },
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, __) => CustomPaint(
            size: Size(w, widget.height),
            painter: _BarPainter(bars, widget.max, Curves.easeOutCubic.transform(_a.value), _sel, widget.format ?? fmt),
          ),
        ),
      );
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        w > box.maxWidth ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: chart) : chart,
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: _sel == null || _sel! >= bars.length
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(bars[_sel!].tip ?? '${bars[_sel!].label}: ${(widget.format ?? fmt)(bars[_sel!].value)}', style: T.s(13, c: C.text)),
                ),
        ),
      ]);
    });
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.bars, this.max, this.t, this.sel, this.format);
  final List<Bar> bars;
  final double? max;
  final double t;
  final int? sel;
  final String Function(double) format;

  @override
  void paint(Canvas canvas, Size size) {
    const labelH = 34.0, top = 18.0;
    final chartH = size.height - labelH - top;
    final top0 = bars.map((b) => b.value).fold<double>(0, math.max);
    final mx = max ?? (top0 <= 0 ? 1 : top0 * 1.12);
    final grid = Paint()
      ..color = const Color(0x0DFFFFFF)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = top + chartH * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final step = size.width / bars.length;
    final bw = math.min(46.0, step * 0.62);
    for (var i = 0; i < bars.length; i++) {
      final b = bars[i];
      final h = (b.value / mx).clamp(0.0, 1.0) * chartH * t;
      final x = step * i + (step - bw) / 2;
      final r = RRect.fromRectAndCorners(Rect.fromLTWH(x, top + chartH - h, bw, h), topLeft: const Radius.circular(8), topRight: const Radius.circular(8));
      canvas.drawRRect(r, Paint()..color = sel == null || sel == i ? b.color : b.color.withValues(alpha: 0.35));
      if (t > 0.95 && (sel == i || bars.length <= 8)) {
        final vp = TextPainter(text: TextSpan(text: format(b.value), style: T.s(11, c: C.text, w: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
        vp.paint(canvas, Offset(x + bw / 2 - vp.width / 2, top + chartH - h - vp.height - 2));
      }
      final lp = TextPainter(
        text: TextSpan(text: b.label, style: T.s(10.5, c: C.muted)),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
        textAlign: TextAlign.center,
      )..layout(maxWidth: step - 4);
      lp.paint(canvas, Offset(step * i + (step - lp.width) / 2, top + chartH + 6));
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.t != t || old.sel != sel || old.bars != bars;
}
