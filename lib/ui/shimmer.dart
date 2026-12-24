// What a page shows while it reads: grey bones in the shape of what is
// coming, with one soft light passing over all of them together.
import 'dart:async';

import 'package:elvendb/base/flat.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/rendering.dart';

/// Stands over a page's bones and moves the light across them. One of
/// these per placeholder: every [Bone] beneath it follows the same
/// clock, and the light is laid out on the screen rather than on each
/// bone, so it crosses them all as one band.
class Shimmer extends StatefulWidget {
  const Shimmer({
    super.key,
    required this.child,
    this.delay = const Duration(milliseconds: 150),
  });

  final Widget child;

  /// How long a read may take before the bones are shown at all: a
  /// quick one goes straight to what it read, with no flash of grey.
  final Duration delay;

  /// One pass of the light.
  static const sweep = Duration(milliseconds: 1400);

  /// How many placeholders are on a page now; see [arrive].
  static int _shown = 0;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  // The ticker is muted by TickerMode, so a tab that is not in front
  // costs nothing while it waits.
  late final _light = AnimationController(vsync: this, duration: Shimmer.sweep);
  Timer? _wait;
  bool _seen = false;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _show();
    } else {
      _wait = Timer(widget.delay, () {
        if (mounted) setState(_show);
      });
    }
  }

  void _show() {
    _seen = true;
    Shimmer._shown++;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Someone who asked for less motion gets the bones standing still.
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _light.stop();
    } else if (!_light.isAnimating) {
      _light.repeat();
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    if (_seen) Shimmer._shown--;
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return _Light(
      light: still ? null : _light,
      // Laid out from the start and only then shown, so nothing under
      // the placeholder moves when it appears.
      // Read out as one thing that is loading, not bone by bone.
      child: Semantics(
        label: S.of(context).loading,
        child: ExcludeSemantics(
          child: AnimatedOpacity(
            opacity: _seen ? 1 : 0,
            duration: const Duration(milliseconds: 120),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Hands the clock down to the bones.
class _Light extends InheritedWidget {
  const _Light({required this.light, required super.child});

  /// Null when the bones stand still.
  final Animation<double>? light;

  @override
  bool updateShouldNotify(_Light old) => old.light != light;
}

/// One grey shape standing in for a word, a figure, a picture or a
/// whole block.
class Bone extends LeafRenderObjectWidget {
  const Bone({
    super.key,
    this.width,
    required this.height,
    this.radius = 6,
    this.onSlab = false,
  });

  /// A disc: someone's picture, a round button.
  const Bone.disc(double size, {super.key, this.onSlab = false})
    : width = size,
      height = size,
      radius = size / 2;

  /// Null fills the width it is given.
  final double? width;
  final double height;
  final double radius;

  /// Lies on the dark block a page leads with, so it is drawn in white.
  final bool onSlab;

  /// A line of text set at [size] with line height [leading]: as tall
  /// as the line it stands for, drawn as a bar the height of its
  /// letters, so what follows it sits where it will.
  static Widget line(
    double width, {
    double size = 15,
    double leading = 1.35,
    bool onSlab = false,
  }) {
    final line = size * leading;
    final bar = (size * .72).roundToDouble();
    return Padding(
      padding: EdgeInsets.symmetric(vertical: (line - bar) / 2),
      child: Bone(width: width, height: bar, radius: bar / 2, onSlab: onSlab),
    );
  }

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _BoneBox().._set(this, context);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _BoneBox)._set(this, context);
}

class _BoneBox extends RenderBox {
  double? _width;
  double _height = 0;
  double _radius = 0;
  Color _base = const Color(0x00000000);
  Color _glow = const Color(0x00000000);
  Animation<double>? _light;
  bool _listening = false;
  double _screen = 400;

  void _set(Bone bone, BuildContext context) {
    final d = Deck.of(context);
    // Ink thinned over whatever the bone lies on, so it reads the same
    // on the page, on a card and on a tab's tinted ground.
    final ink = bone.onSlab ? const Color(0xFFFFFFFF) : d.ink;
    final weak = bone.onSlab ? .13 : (d.isDark ? .12 : .085);
    _base = ink.withValues(alpha: weak);
    // The light thins the bone in light and lifts it in dark: towards
    // the page either way, never a flash.
    _glow = ink.withValues(
      alpha: bone.onSlab || d.isDark ? weak + .09 : weak * .5,
    );
    _screen = MediaQuery.sizeOf(context).width;
    final light = context.dependOnInheritedWidgetOfExactType<_Light>()?.light;
    if (light != _light) {
      _unhook();
      _light = light;
      _hook();
    }
    if (bone.width != _width || bone.height != _height) {
      _width = bone.width;
      _height = bone.height;
      markNeedsLayout();
    }
    _radius = bone.radius;
    markNeedsPaint();
  }

  void _hook() {
    if (attached && !_listening && _light != null) {
      _light!.addListener(markNeedsPaint);
      _listening = true;
    }
  }

  void _unhook() {
    if (_listening) _light?.removeListener(markNeedsPaint);
    _listening = false;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hook();
  }

  @override
  void detach() {
    _unhook();
    super.detach();
  }

  @override
  bool get isRepaintBoundary => false;

  @override
  void performLayout() {
    final wide = _width ?? (constraints.hasBoundedWidth ? double.infinity : 0);
    size = constraints.constrain(Size(wide, _height));
  }

  @override
  double computeMinIntrinsicWidth(double height) => _width ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _width ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;

  @override
  void paint(PaintingContext context, Offset offset) {
    final paint = Paint()..color = _base;
    final light = _light;
    if (light != null) {
      // Where this bone is on the screen: the band is laid out there,
      // so every bone meets it at the same moment.
      final at = localToGlobal(Offset.zero);
      final band = _screen * .7;
      // From wholly off one side to wholly off the other, then a rest.
      final t = Curves.easeInOut.transform((light.value / .8).clamp(0, 1));
      final left = -band + (_screen + band) * t;
      // A paint's own colour thins its shader, so it is made solid.
      paint.color = const Color(0xFF000000);
      paint.shader =
          LinearGradient(
            // Leaning a little, as light across a surface does.
            begin: const Alignment(-1, -.25),
            end: const Alignment(1, .25),
            colors: [_base, _glow, _base],
          ).createShader(
            Rect.fromLTWH(
              offset.dx - at.dx + left,
              offset.dy - at.dy,
              band,
              band,
            ),
          );
    }
    final r = _radius.clamp(0, size.shortestSide / 2).toDouble();
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(offset & size, Radius.circular(r)),
      paint,
    );
  }
}

/// What a page has read, shown in: a short fade when it takes the place
/// of bones, and no fade at all when nothing was waiting (rows scrolled
/// into sight, a page that read at once).
List<Widget> arrive(List<Widget> children) => [
  for (final c in children) Arrive(child: c),
];

class Arrive extends StatefulWidget {
  const Arrive({super.key, required this.child});

  final Widget child;

  @override
  State<Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<Arrive> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    // The bones it replaces are still counted while this is built.
    value: Shimmer._shown > 0 ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (_in.value < 1) _in.forward();
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: CurvedAnimation(parent: _in, curve: Curves.easeOut),
    child: widget.child,
  );
}

// ── Ready-made bones, in the shapes the app's pages are made of ──────

/// Rows lying straight on the page ([FlatRow]): a tile, a title and a
/// quiet second line, with the same hairlines between them.
class BoneRows extends StatelessWidget {
  const BoneRows({
    super.key,
    this.count = 6,
    this.leading = true,
    this.disc = false,
    this.sub = true,
    this.trailing = false,
  });

  final int count;

  /// A tile before the text; [disc] makes it round, for people.
  final bool leading;
  final bool disc;
  final bool sub;

  /// A short figure or pill at the row's end.
  final bool trailing;

  // Titles of different lengths, so the list does not read as a grid.
  static const _titles = [150.0, 112.0, 176.0, 128.0, 164.0, 96.0];
  static const _subs = [96.0, 132.0, 84.0, 148.0, 108.0, 120.0];

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0)
            Padding(
              padding: EdgeInsets.only(
                left: leading ? FlatRow.tile + FlatRow.lead : 0,
              ),
              child: Container(
                height: 1,
                color: d.ink.withValues(alpha: d.isDark ? .12 : .08),
              ),
            ),
          Padding(
            // A rule is drawn over a row, not between two: the same
            // height either way.
            padding: EdgeInsets.fromLTRB(0, i > 0 ? 11 : 12, 0, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: FlatRow.tile),
              child: Row(
                children: [
                  if (leading) ...[
                    disc
                        ? const Bone.disc(FlatRow.tile)
                        : const Bone(
                            width: FlatRow.tile,
                            height: FlatRow.tile,
                            radius: 14,
                          ),
                    const SizedBox(width: FlatRow.lead),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Bone.line(
                          _titles[i % _titles.length],
                          size: 16,
                          leading: 1.3,
                        ),
                        if (sub)
                          Bone.line(
                            _subs[i % _subs.length],
                            size: 13,
                            leading: 1.4,
                          ),
                      ],
                    ),
                  ),
                  if (trailing) ...[
                    const SizedBox(width: 12),
                    const Bone(width: 52, height: 22, radius: 11),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A white card as the lists of cards draw them, holding bones.
class BoneCard extends StatelessWidget {
  const BoneCard({
    super.key,
    required this.child,
    this.height,
    this.radius = 18,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 14, 14),
  });

  final Widget child;
  final double? height;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Tray(
    radius: radius,
    padding: padding,
    child: SizedBox(height: height, child: child),
  );
}

/// Cards one under another, each a mark, a title and a second line:
/// tasks, loans, records.
class BoneCards extends StatelessWidget {
  const BoneCards({
    super.key,
    this.count = 4,
    this.gap = 10,
    this.leading = false,
    this.trailing = true,
    this.tall = false,
  });

  final int count;
  final double gap;

  /// A round mark before the text (a task's ring).
  final bool leading;
  final bool trailing;

  /// The larger card a loan is listed on: a disc, a name with its
  /// figure, the account, then when it is due beside its state.
  final bool tall;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < count; i++)
        Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: tall
              ? BoneCard(
                  padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Bone.disc(44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Bone.line(
                                  BoneRows._titles[i % 6] - 40,
                                  size: 16,
                                  leading: 1.25,
                                ),
                                const Spacer(),
                                Bone.line(64, size: 16, leading: 1.25),
                              ],
                            ),
                            Bone.line(BoneRows._subs[i % 6] - 20, size: 13),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Bone.line(132, size: 13),
                                const Spacer(),
                                const Bone(width: 68, height: 26, radius: 13),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : BoneCard(
                  child: Row(
                    children: [
                      if (leading) ...[
                        const Bone.disc(26),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Bone.line(
                              BoneRows._titles[i % 6],
                              size: 16,
                              leading: 1.3,
                            ),
                            Bone.line(BoneRows._subs[i % 6], size: 13),
                          ],
                        ),
                      ),
                      if (trailing)
                        const Bone(width: 56, height: 24, radius: 12),
                    ],
                  ),
                ),
        ),
    ],
  );
}

/// The small cards that hold one figure each, side by side: a mark, the
/// figure, what it counts.
class BoneTiles extends StatelessWidget {
  const BoneTiles({
    super.key,
    this.count = 2,
    this.height = 142,
    this.gap = 12,
    this.mark = true,
  });

  final int count;
  final double height;
  final double gap;

  /// The tinted mark over the figure; without it, a label over a value.
  final bool mark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < count; i++) ...[
        if (i > 0) SizedBox(width: gap),
        Expanded(
          child: BoneCard(
            radius: 22,
            height: height - 32,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: mark
                  ? [
                      const Bone(width: 36, height: 36, radius: 12),
                      const Spacer(),
                      Bone.line(48, size: 30, leading: 1.1),
                      const SizedBox(height: 6),
                      Bone.line(88, size: 13),
                    ]
                  : [
                      Bone.line(56, size: 13),
                      const SizedBox(height: 4),
                      Bone.line(84, size: 17, leading: 1.25),
                    ],
            ),
          ),
        ),
      ],
    ],
  );
}

/// The dark block a page leads with: a label, the large figure, and a
/// line or two under it.
class BoneSlab extends StatelessWidget {
  const BoneSlab({super.key, this.height = 200, this.radius = 24});

  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      height: height,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: d.slab,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Bone.line(92, size: 14, onSlab: true),
          const SizedBox(height: 6),
          Bone.line(168, size: 40, leading: 1.1, onSlab: true),
          const Spacer(),
          Row(
            children: [
              Bone.line(104, size: 14, onSlab: true),
              const SizedBox(width: 40),
              Bone.line(64, size: 14, onSlab: true),
            ],
          ),
        ],
      ),
    );
  }
}

/// A small heading over a group, as [DeckSection] sets it.
class BoneSection extends StatelessWidget {
  const BoneSection({super.key, this.width = 84});

  final double width;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Row(
      children: [
        Bone.line(width, size: 14),
        const SizedBox(width: 12),
        // The heading's own rule, already where it will be.
        Expanded(child: Container(height: 1, color: Deck.of(context).faint)),
      ],
    ),
  );
}

/// A label over its value, one under another on a card: the facts of a
/// record.
class BoneFacts extends StatelessWidget {
  const BoneFacts({super.key, this.count = 5});

  final int count;

  static const _values = [168.0, 104.0, 212.0, 132.0, 88.0, 156.0];

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Tray(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) Container(height: 1, color: d.sunk),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone.line(72, size: 13),
                  const SizedBox(height: 2),
                  Bone.line(_values[i % _values.length]),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A page about one thing: what kind it is, its name, its state, then
/// its facts. With [slab] it leads with the dark block instead.
class BoneDetail extends StatelessWidget {
  const BoneDetail({
    super.key,
    this.slab = false,
    this.slabHeight = 200,
    this.facts = 5,
  });

  final bool slab;
  final double slabHeight;
  final int facts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (slab)
        BoneSlab(height: slabHeight)
      else ...[
        Align(alignment: Alignment.centerLeft, child: Bone.line(84, size: 14)),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: Bone.line(220, size: 26, leading: 1.15),
        ),
        const SizedBox(height: 12),
        const Align(
          alignment: Alignment.centerLeft,
          child: Bone(width: 72, height: 26, radius: 13),
        ),
      ],
      const SizedBox(height: 20),
      BoneFacts(count: facts),
      const BoneSection(),
      const BoneRows(count: 3, leading: false, trailing: true),
    ],
  );
}

/// Conversations on one card, as the list of chats keeps a day's: a
/// title with its time, and a line of what was last said.
class BoneChats extends StatelessWidget {
  const BoneChats({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Tray(
      radius: 20,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0)
              Container(
                height: 1,
                margin: const EdgeInsets.only(left: 18),
                color: d.sunk,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Bone.line(
                          BoneRows._titles[i % 6],
                          size: 16,
                          leading: 1.3,
                        ),
                        const Spacer(),
                        Bone.line(36, size: 12.5),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Bone.line(BoneRows._subs[i % 6] + 60, size: 14),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A whole pushed page of bones: set out with the margins of the list
/// it stands for, and held still.
class BonePage extends StatelessWidget {
  const BonePage({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 0),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Shimmer(
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      child: child,
    ),
  );
}

/// A conversation's turns: what was asked on the right, the answer's
/// lines on the left.
class BoneTalk extends StatelessWidget {
  const BoneTalk({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (ask, lines) in [
          (188.0, [280.0, 300.0, 236.0, 148.0]),
          (132.0, [296.0, 212.0]),
        ]) ...[
          Align(
            alignment: Alignment.centerRight,
            child: Bone(width: ask, height: 44, radius: 20),
          ),
          const SizedBox(height: 20),
          for (final w in lines) Bone.line(w, leading: 1.5),
          const SizedBox(height: 26),
        ],
      ],
    ),
  );
}
