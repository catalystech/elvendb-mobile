// The sea of light from the desktop's sign-in: flying low over rows of
// points that swell into crests and fade into a horizon. The same sums as
// the desktop's TidePainter, centred for a phone. Each frame is a function
// of time alone; with reduced motion on, it holds one still frame.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/scheduler.dart';

class Tide extends StatefulWidget {
  const Tide({super.key, required this.dark});

  final bool dark;

  @override
  State<Tide> createState() => _TideState();
}

class _TideState extends State<Tide> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(2);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _time.value = 2 + elapsed.inMicroseconds / 1e6;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.of(context).disableAnimations;
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: TidePainter(time: _time, dark: widget.dark),
      child: const SizedBox.expand(),
    ),
  );
}

/// A colour along cool → violet → warm, for [v] from 0 to 1.
Color _spectrum(double v, bool dark) {
  final stops = dark
      ? const [
          Color(0xFF22D3EE),
          Color(0xFF818CF8),
          Color(0xFFF472B6),
          Color(0xFFFDE68A),
        ]
      : const [
          Color(0xFF0891B2),
          Color(0xFF4F46E5),
          Color(0xFFDB2777),
          Color(0xFFD97706),
        ];
  final x = v.clamp(0.0, 1.0) * (stops.length - 1);
  final i = x.floor().clamp(0, stops.length - 2);
  return Color.lerp(stops[i], stops[i + 1], x - i)!;
}

class TidePainter extends CustomPainter {
  TidePainter({required this.time, required this.dark}) : super(repaint: time);

  final ValueListenable<double> time;
  final bool dark;

  static const _rows = 56, _cols = 64;
  static const _near = 0.9, _far = 7.0, _spread = 6.0;
  static const _speed = 0.55;

  /// The height of the sea at a place, -1 to 1.
  static double height(double x, double z, double t) {
    final wx = x + 0.6 * math.sin(z * 0.45 + t * 0.20);
    return 0.50 * math.sin(wx * 0.85 + z * 0.55 + t * 0.55) +
        0.30 * math.sin(wx * 1.9 - z * 0.9 - t * 0.40) +
        0.20 * math.sin(z * 2.3 + wx * 0.4 + t * 0.85);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final horizon = size.height * .16;
    final focal = size.height * .62;
    final cx = size.width * .5;
    final paint = Paint()
      ..blendMode = dark ? BlendMode.plus : BlendMode.srcOver;

    // The rows slide towards the viewer and wrap, so the flight never ends.
    final gap = (_far - _near) / _rows;
    final slide = (t * _speed) % gap;
    for (var r = _rows - 1; r >= 0; r--) {
      final z = _near + r * gap - slide + gap;
      final worldZ = z + t * _speed;
      final depth = 1 - (z - _near) / (_far - _near);
      final persp = focal / z;
      final mist = depth * depth * (3 - 2 * depth);
      for (var c = 0; c < _cols; c++) {
        final x = (c / (_cols - 1) - 0.5) * 2 * _spread;
        final h = height(x, worldZ, t);
        final sx = cx + x * persp;
        if (sx < -4 || sx > size.width + 4) continue;
        final sy = horizon + (0.80 - h * 0.52) * persp;
        if (sy > size.height + 4) continue;
        final crest = (h + 1) / 2;
        paint.color = _spectrum(crest * crest, dark).withValues(
          alpha: (0.22 + 0.78 * crest * crest) * (0.10 + 0.90 * mist),
        );
        canvas.drawCircle(
          Offset(sx, sy),
          (0.45 + 1.3 * depth) * (0.7 + 0.7 * crest),
          paint,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TidePainter old) => old.dark != dark || old.time != time;
}
