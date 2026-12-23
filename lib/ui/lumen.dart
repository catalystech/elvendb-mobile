// The desktop's boot and sign-in animations, kept here as they are
// there (lib/core/elements/lumen_alternatives.dart) so the phone opens
// on the same picture. The splash uses the morph.
//
// - [TidePainter]: flying low over a sea made of points of light.
// - [OrbPainter]: a living sphere of particles that turns and breathes.
//
// - [MorphPainter]: the two as one. The sphere unrolls into the sea and
//   the sea gathers back into the sphere, over and over.
//
// Each frame is a function of time alone.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';

enum LumenDesign { tide, orb, morph }

class LumenAlternative extends StatefulWidget {
  const LumenAlternative({
    super.key,
    required this.brightness,
    required this.design,
  });
  final Brightness brightness;
  final LumenDesign design;

  @override
  State<LumenAlternative> createState() => _LumenAlternativeState();
}

class _LumenAlternativeState extends State<LumenAlternative>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _time.value = elapsed.inMicroseconds / 1e6;
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.brightness == Brightness.dark;
    final background = FluentTheme.of(context).scaffoldBackgroundColor;
    return RepaintBoundary(
      child: CustomPaint(
        painter: switch (widget.design) {
          LumenDesign.tide => TidePainter(
            time: _time,
            dark: dark,
            background: background,
          ),
          LumenDesign.orb => OrbPainter(
            time: _time,
            dark: dark,
            background: background,
          ),
          LumenDesign.morph => MorphPainter(
            time: _time,
            dark: dark,
            background: background,
          ),
        },
        child: const SizedBox.expand(),
      ),
    );
  }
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

/// How much of a particle at [x] shows: nothing at the panel's left
/// edge, rising smoothly to all of it, so the animation melts into the
/// page beside it. (Fading the particles themselves works on any
/// background, where painting the page colour over them does not.)
double _melt(double x, double width) {
  final v = (x / (width * 0.5)).clamp(0.0, 1.0);
  return v * v * (3 - 2 * v);
}

/// Flying low over a sea of points: rows of light roll towards the
/// viewer, swell into crests that glow warm, and fade into a horizon.
class TidePainter extends CustomPainter {
  TidePainter({
    required this.time,
    required this.dark,
    required this.background,
  }) : super(repaint: time);

  final ValueListenable<double> time;
  final bool dark;
  final Color background;

  static const _rows = 70, _cols = 80;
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
    final horizon = size.height * .26;
    final focal = size.height * .70;
    final cx = size.width * .66;
    final paint = Paint()
      ..blendMode = dark ? BlendMode.plus : BlendMode.srcOver;

    // The rows slide towards the viewer and wrap, so the flight never ends.
    final gap = (_far - _near) / _rows;
    final slide = (t * _speed) % gap;
    for (var r = _rows - 1; r >= 0; r--) {
      final z = _near + r * gap - slide + gap;
      final worldZ = z + t * _speed; // where on the sea this row is
      final depth = 1 - (z - _near) / (_far - _near); // 1 near, 0 far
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
          alpha:
              (0.22 + 0.78 * crest * crest) *
              (0.10 + 0.90 * mist) *
              _melt(sx, size.width),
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
  bool shouldRepaint(TidePainter old) =>
      old.dark != dark || old.background != background || old.time != time;
}

/// A sphere of particles that turns slowly while waves pass over its
/// surface, lifting and colouring the points they touch.
class OrbPainter extends CustomPainter {
  OrbPainter({required this.time, required this.dark, required this.background})
    : super(repaint: time);

  final ValueListenable<double> time;
  final bool dark;
  final Color background;

  static const _count = 1700;
  static final _golden = math.pi * (3 - math.sqrt(5));

  /// How far the surface is lifted at a direction, -1 to 1.
  static double lift(double x, double y, double z, double t) =>
      0.55 * math.sin(x * 3.1 + t * 0.70 + 1.3 * math.sin(y * 2.2 - t * 0.31)) +
      0.30 * math.sin(y * 4.3 - t * 0.52 + z * 2.0) +
      0.15 * math.sin(z * 6.1 + x * 2.4 + t * 0.95);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    final radius = math.min(size.width, size.height) * .31;
    final centre = Offset(size.width * .68, size.height * .5);
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // A soft light behind it.
    final halo = math.min(radius * 1.9, centre.dx);
    canvas.drawCircle(
      centre,
      halo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _spectrum(.35, dark).withValues(alpha: dark ? 0.20 : 0.12),
            _spectrum(.7, dark).withValues(alpha: dark ? 0.06 : 0.04),
            _spectrum(.7, dark).withValues(alpha: 0),
          ],
          stops: const [0, 0.5, 1],
        ).createShader(Rect.fromCircle(center: centre, radius: halo)),
    );

    final spin = t * 0.16, tip = 0.42 + 0.10 * math.sin(t * 0.21);
    final cs = math.cos(spin), sn = math.sin(spin);
    final ct = math.cos(tip), st = math.sin(tip);
    final breathe = 1 + 0.03 * math.sin(t * 0.9);
    final paint = Paint()
      ..blendMode = dark ? BlendMode.plus : BlendMode.srcOver;

    for (var i = 0; i < _count; i++) {
      // Evenly spread directions (a sunflower spiral on a sphere).
      final y0 = 1 - 2 * (i + 0.5) / _count;
      final ring = math.sqrt(1 - y0 * y0);
      final a = i * _golden;
      final x0 = ring * math.cos(a), z0 = ring * math.sin(a);

      final l = lift(x0, y0, z0, t);
      final r = radius * breathe * (1 + 0.17 * l);
      // Turn about the upright axis, then tip towards the viewer.
      final x1 = x0 * cs + z0 * sn, z1 = -x0 * sn + z0 * cs;
      final y2 = y0 * ct - z1 * st, z2 = y0 * st + z1 * ct;

      final near = (z2 + 1) / 2; // 1 facing the viewer
      final persp = 1 + 0.22 * z2;
      final high = (l + 1) / 2;
      final px = centre.dx + x1 * r * persp;
      paint.color = _spectrum(high, dark).withValues(
        alpha:
            (0.10 + 0.75 * near * near) *
            (0.45 + 0.55 * high) *
            _melt(px, size.width),
      );
      canvas.drawCircle(
        Offset(px, centre.dy - y2 * r * persp),
        (0.45 + 1.15 * near) * (0.75 + 0.6 * high),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OrbPainter old) =>
      old.dark != dark || old.background != background || old.time != time;
}

/// The sphere and the sea as one body of particles. Each particle has a
/// place on the sphere and a place on the sea; the sphere unrolls into
/// the sea (its latitudes become the sea's rows, top first) and later
/// the sea gathers back into the sphere.
/// The sphere-and-sea animation on a dark stage, for screens that place
/// it themselves and say how far the change has gone ([shift], 0 the
/// sphere to 1 the sea; null follows the clock).
class MorphStage extends StatefulWidget {
  const MorphStage({
    super.key,
    this.shift,
    this.orbAt = const Offset(.5, .36),
    this.orbSize = .27,
    this.seaAt = .5,
    this.horizonAt = .2,
    this.dark = true,
  });
  final ValueListenable<double>? shift;

  /// Which of the animation's two palettes to use; put [groundOf] the
  /// same behind it.
  final bool dark;
  final Offset orbAt;
  final double orbSize, seaAt, horizonAt;

  /// The dark stage's colour.
  static const ink = Color(0xFF07090E);

  /// The stage's colour in each theme, to put behind it.
  static Color groundOf(bool dark) => dark ? ink : const Color(0xFFF6F7F9);

  /// The colours for words and buttons on the stage, in each theme.
  static StageTones tonesOf(bool dark) => dark
      ? const StageTones(
          dark: true,
          text: Color(0xFFF4F5F7),
          soft: Color(0xFFB6BCC8),
          faint: Color(0xFF8E96A4),
          accent: Color(0xFFA5B4FC),
          card: Color(0xDB0D1017),
          edge: Color(0x1FFFFFFF),
        )
      : const StageTones(
          dark: false,
          text: Color(0xFF0B0D12),
          soft: Color(0xFF475569),
          faint: Color(0xFF64748B),
          accent: Color(0xFF4338CA),
          card: Color(0xE6FFFFFF),
          edge: Color(0x1F0F172A),
        );

  @override
  State<MorphStage> createState() => _MorphStageState();
}

/// What is drawn over a [MorphStage]: its words, cards and their edges.
class StageTones {
  const StageTones({
    required this.dark,
    required this.text,
    required this.soft,
    required this.faint,
    required this.accent,
    required this.card,
    required this.edge,
  });
  final bool dark;
  final Color text, soft, faint, accent, card, edge;

  /// The stage's own colour, for a glow behind words that sit on it.
  Color get ground => MorphStage.groundOf(dark);
}

class _MorphStageState extends State<MorphStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _time.value = elapsed.inMicroseconds / 1e6;
    })..start();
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
      painter: MorphPainter(
        time: _time,
        dark: widget.dark,
        background: MorphStage.groundOf(widget.dark),
        shift: widget.shift,
        orbAt: widget.orbAt,
        orbSize: widget.orbSize,
        seaAt: widget.seaAt,
        horizonAt: widget.horizonAt,
        melt: false,
      ),
      child: const SizedBox.expand(),
    ),
  );
}

class MorphPainter extends CustomPainter {
  MorphPainter({
    required this.time,
    required this.dark,
    required this.background,
    this.shift,
    this.orbAt = const Offset(.68, .5),
    this.orbSize = .31,
    this.seaAt = .66,
    this.horizonAt = .26,
    this.melt = true,
  }) : super(repaint: shift == null ? time : Listenable.merge([time, shift]));

  final ValueListenable<double> time;
  final bool dark;
  final Color background;

  /// How far along the change is, 0 the sphere to 1 the sea, when someone
  /// else decides (a reveal that unrolls on a press); null follows the
  /// clock.
  final ValueListenable<double>? shift;

  /// Where the sphere's centre sits, as parts of the width and height,
  /// and its radius as a part of the shorter side.
  final Offset orbAt;
  final double orbSize;

  /// Where the sea's middle and horizon sit, as parts of the width and
  /// the height.
  final double seaAt, horizonAt;

  /// Whether the left edge fades into the page beside it.
  final bool melt;

  static const _rows = 60, _cols = 64, _count = _rows * _cols;
  static const _near = 0.9, _far = 7.0, _spread = 6.0, _speed = 0.55;
  static final _golden = math.pi * (3 - math.sqrt(5));

  /// Seconds as the sphere, changing, as the sea, changing back.
  static const holdOrb = 7.0, change = 6.0, holdSea = 7.0;
  static const period = holdOrb + change + holdSea + change;

  /// How far along the change is at [t]: 0 the sphere, 1 the sea.
  static double progress(double t) {
    final c = t % period;
    if (c < holdOrb) return 0;
    if (c < holdOrb + change) return (c - holdOrb) / change;
    if (c < holdOrb + change + holdSea) return 1;
    return 1 - (c - holdOrb - change - holdSea) / change;
  }

  static double _smooth(double x) {
    x = x.clamp(0.0, 1.0);
    return x * x * x * (x * (x * 6 - 15) + 10);
  }

  /// For each particle: its column on the sea and when it leaves, 0 to 1.
  /// A latitude band of the sphere becomes a row, ordered by longitude,
  /// so the sphere unrolls instead of scattering.
  static final List<(int, double)> _plan = () {
    final random = math.Random(5);
    final plan = List<(int, double)>.filled(_count, (0, 0));
    for (var r = 0; r < _rows; r++) {
      final band = List.generate(_cols, (c) => r * _cols + c)
        ..sort(
          (a, b) => ((a * _golden) % (2 * math.pi)).compareTo(
            (b * _golden) % (2 * math.pi),
          ),
        );
      for (var c = 0; c < _cols; c++) {
        plan[band[c]] = (c, 0.7 * r / (_rows - 1) + 0.3 * random.nextDouble());
      }
    }
    return plan;
  }();

  // What never changes from frame to frame is worked out once: during
  // the change every particle is placed twice (sphere and sea), and the
  // frame has no time to spare.

  /// Each particle's place on a sphere of radius 1: x, y, z.
  static final Float32List _base = () {
    final out = Float32List(_count * 3);
    for (var i = 0; i < _count; i++) {
      final y = 1 - 2 * (i + 0.5) / _count;
      final ring = math.sqrt(1 - y * y);
      out[i * 3] = ring * math.cos(i * _golden);
      out[i * 3 + 1] = y;
      out[i * 3 + 2] = ring * math.sin(i * _golden);
    }
    return out;
  }();

  /// Each particle's sea column and when it leaves, from [_plan].
  static final Float32List _column = Float32List.fromList([
    for (final (c, _) in _plan) (c / (_cols - 1) - 0.5) * 2 * _spread,
  ]);
  static final Float32List _leaves = Float32List.fromList([
    for (final (_, l) in _plan) l,
  ]);

  /// The spectrum as 256 colours without alpha, for each theme.
  static final _tones = {
    for (final dark in [true, false])
      dark: Int32List.fromList([
        for (var i = 0; i < 256; i++)
          _spectrum(i / 255, dark).toARGB32() & 0x00FFFFFF,
      ]),
  };

  static const _dotSize = 16.0, _dotRadius = 7.0;

  /// One white dot. Every particle is this picture, tinted and scaled,
  /// so a frame is one drawing instead of thousands.
  static ui.Image? _dot;
  static bool _dotTried = false;
  static ui.Image? _dotImage() {
    if (_dotTried) return _dot;
    _dotTried = true;
    try {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawCircle(
        const Offset(_dotSize / 2, _dotSize / 2),
        _dotRadius,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      _dot = recorder.endRecording().toImageSync(
        _dotSize.toInt(),
        _dotSize.toInt(),
      );
    } catch (_) {
      _dot = null;
    }
    return _dot;
  }

  static final _transforms = Float32List(_count * 4);
  static final _colors = Int32List(_count);
  static final Float32List _rects = () {
    final out = Float32List(_count * 4);
    for (var i = 0; i < _count; i++) {
      out[i * 4 + 2] = _dotSize;
      out[i * 4 + 3] = _dotSize;
    }
    return out;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    final p = (shift?.value ?? progress(t)).clamp(0.0, 1.0);
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // The sphere.
    final radius = math.min(size.width, size.height) * orbSize;
    final centre = Offset(size.width * orbAt.dx, size.height * orbAt.dy);
    final spin = t * 0.16, tip = 0.42 + 0.10 * math.sin(t * 0.21);
    final cs = math.cos(spin), sn = math.sin(spin);
    final ct = math.cos(tip), st = math.sin(tip);
    final breathe = 1 + 0.03 * math.sin(t * 0.9);

    // The sea.
    final horizon = size.height * horizonAt;
    final focal = size.height * .70;
    final cx = size.width * seaAt;
    final gap = (_far - _near) / _rows;
    final slide = (t * _speed) % gap;

    // The sphere's light goes out as it opens.
    final glow = 1 - _smooth(p * 1.6);
    if (glow > 0) {
      final halo = melt ? math.min(radius * 1.9, centre.dx) : radius * 1.9;
      canvas.drawCircle(
        centre,
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [
              _spectrum(
                .35,
                dark,
              ).withValues(alpha: (dark ? 0.20 : 0.12) * glow),
              _spectrum(
                .7,
                dark,
              ).withValues(alpha: (dark ? 0.06 : 0.04) * glow),
              _spectrum(.7, dark).withValues(alpha: 0),
            ],
            stops: const [0, 0.5, 1],
          ).createShader(Rect.fromCircle(center: centre, radius: halo)),
      );
    }

    final paint = Paint()
      ..blendMode = dark ? BlendMode.plus : BlendMode.srcOver
      ..filterQuality = FilterQuality.medium;
    final dot = _dotImage();
    final tones = _tones[dark]!;
    const stagger = 0.65;
    final seaOnly = p >= 1, orbOnly = p <= 0;
    final width = size.width, height = size.height;
    final meltOver = width * 0.5;
    var shown = 0;

    for (var i = 0; i < _count; i++) {
      // This particle's own share of the change: each leaves in turn.
      final m = seaOnly
          ? 1.0
          : orbOnly
          ? 0.0
          : _smooth(p * (1 + stagger) - stagger * _leaves[i]);

      // On the sphere.
      var ox = 0.0, oy = 0.0, oAlpha = 0.0, oSize = 0.0, oHue = 0.0;
      if (m < 1) {
        final x0 = _base[i * 3], y0 = _base[i * 3 + 1], z0 = _base[i * 3 + 2];
        final l = OrbPainter.lift(x0, y0, z0, t);
        final r = radius * breathe * (1 + 0.17 * l);
        final x1 = x0 * cs + z0 * sn, z1 = -x0 * sn + z0 * cs;
        final y2 = y0 * ct - z1 * st, z2 = y0 * st + z1 * ct;
        final near = (z2 + 1) / 2;
        final persp = 1 + 0.22 * z2;
        oHue = (l + 1) / 2;
        ox = centre.dx + x1 * r * persp;
        oy = centre.dy - y2 * r * persp;
        oAlpha = (0.08 + 0.62 * near * near) * (0.45 + 0.55 * oHue);
        oSize = (0.40 + 0.85 * near) * (0.75 + 0.6 * oHue);
      }

      // On the sea. The sphere's top becomes the far rows.
      var sx = 0.0, sy = 0.0, sAlpha = 0.0, sSize = 0.0, sHue = 0.0;
      var edge = 1.0;
      if (m > 0) {
        final row = _rows - 1 - i ~/ _cols;
        final z = _near + row * gap - slide + gap;
        final x = _column[i];
        final h = TidePainter.height(x, z + t * _speed, t);
        final depth = 1 - (z - _near) / (_far - _near);
        final persp = focal / z;
        final mist = depth * depth * (3 - 2 * depth);
        final crest = (h + 1) / 2;
        // Rows come in at the horizon and leave at the viewer unseen.
        edge =
            ((z - _near) / gap).clamp(0.0, 1.0) *
            ((_far + gap - z) / gap).clamp(0.0, 1.0);
        sHue = crest * crest;
        sx = cx + x * persp;
        sy = horizon + (0.80 - h * 0.52) * persp;
        sAlpha = (0.22 + 0.78 * crest * crest) * (0.10 + 0.90 * mist);
        sSize = (0.45 + 1.3 * depth) * (0.7 + 0.7 * crest);
      }

      final x = ox + (sx - ox) * m, y = oy + (sy - oy) * m;
      if (x < -4 || x > width + 4 || y < -4 || y > height + 4) continue;
      // A particle whose sea row is wrapping round stays unseen once it
      // has begun to leave the sphere, so it never jumps in view.
      final hide = 1 + (edge - 1) * (m * 8).clamp(0.0, 1.0);
      var alpha = (oAlpha + (sAlpha - oAlpha) * m) * hide;
      if (melt) {
        final v = (x / meltOver).clamp(0.0, 1.0);
        alpha *= v * v * (3 - 2 * v);
      }
      if (alpha < 0.012) continue;
      final tone =
          tones[((oHue + (sHue - oHue) * m).clamp(0.0, 1.0) * 255).round()];
      final color = ((alpha.clamp(0.0, 1.0) * 255).round() << 24) | tone;
      final r = oSize + (sSize - oSize) * m;
      if (dot == null) {
        paint.color = Color(color);
        canvas.drawCircle(Offset(x, y), r, paint);
        continue;
      }
      final scale = r / _dotRadius;
      _transforms[shown * 4] = scale;
      _transforms[shown * 4 + 1] = 0;
      _transforms[shown * 4 + 2] = x - scale * _dotSize / 2;
      _transforms[shown * 4 + 3] = y - scale * _dotSize / 2;
      _colors[shown] = color;
      shown++;
    }
    if (dot != null && shown > 0) {
      canvas.drawRawAtlas(
        dot,
        Float32List.sublistView(_transforms, 0, shown * 4),
        Float32List.sublistView(_rects, 0, shown * 4),
        Int32List.sublistView(_colors, 0, shown),
        BlendMode.modulate,
        null,
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MorphPainter old) =>
      old.dark != dark ||
      old.background != background ||
      old.time != time ||
      old.shift != shift ||
      old.orbAt != orbAt ||
      old.orbSize != orbSize ||
      old.seaAt != seaAt ||
      old.horizonAt != horizonAt ||
      old.melt != melt;
}
