// The vaults as a stack of cards, as in a wallet: each shows a strip
// with its name and what it holds, and the one tapped comes out whole.
import 'dart:math' as math;

import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

const _white = Color(0xFFFFFFFF);

/// Where the cards of the stack lie. Each card is given how far out it
/// is, from 0 (a strip) to 1 (whole). The cards come in order, each
/// lying on the one before, and a card that is out pushes those after
/// it down clear of itself. As long as the cards' shares add up to one
/// (one is out, or one is on its way out as another goes back) the
/// stack is the same height throughout, so nothing under it moves.
class VaultPile {
  VaultPile._();

  /// What shows of a card that is not out: room for a thumb.
  static const strip = 58.0;

  /// A whole card.
  static const tall = 200.0;

  /// The air under the card that is out.
  static const gap = 10.0;

  /// How far a card runs on under the next, so that card's round
  /// corners have something to lie on.
  static const lap = 24.0;

  /// What more the last card shows than a strip while it is not out.
  /// Nothing lies on it, so a bare strip of it would be a lozenge with
  /// round ends: a button under the stack, not the card on top of it.
  static const foot = 20.0;

  /// What shows of each card past those the stack has room for.
  static const edge = 13.0;

  /// A stack on a page with other things on it shows this many cards.
  static const most = 5;

  /// How many of [n] vaults a short stack shows. One more than fits is
  /// shown too, rather than sent to a page of its own.
  static int shown(int n) => n <= most + 1 ? n : most;

  /// The top of each card, and last where a card after them would be.
  static List<double> tops(List<double> out) {
    final tops = <double>[0];
    for (final t in out) {
      tops.add(tops.last + strip + (tall - strip + gap) * t);
    }
    return tops;
  }

  /// How tall a card is drawn. While it is not out that is its strip
  /// and the part that runs under the next card, or for the [last],
  /// which has none over it, its foot.
  static double drawn(double out, {required bool last}) =>
      strip + (tall - strip) * out + (last ? foot : lap) * (1 - out);

  /// The room a stack of [n] takes, whichever of them is out. One
  /// that [ends] in its own last card, with no edges of more under
  /// it, keeps room for that card's foot.
  static double room(int n, {required bool ends}) =>
      n <= 1 ? tall : (n - 1) * strip + tall + gap + (ends ? foot : 0);
}

class VaultStack extends StatefulWidget {
  const VaultStack({
    super.key,
    required this.vaults,
    required this.onOpen,
    this.most,
    this.open,
    this.onLift,
    this.onAll,
  });

  final List<Vault> vaults;

  /// The card that is out has been tapped.
  final void Function(Vault vault, int tone) onOpen;

  /// How many cards to stack; the rest show as edges under them, with
  /// the way to all of them. Null stacks every one.
  final int? most;

  /// The id of the vault to begin with out; the first where null.
  final String? open;

  /// A card has been brought out.
  final ValueChanged<String>? onLift;
  final VoidCallback? onAll;

  @override
  State<VaultStack> createState() => _VaultStackState();
}

class _VaultStackState extends State<VaultStack>
    with SingleTickerProviderStateMixin {
  // Quick, with the least of a bounce as the card arrives.
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 250,
    damping: 25,
  );

  /// 0 as a card is tapped, coming to rest at 1.
  late final _move = AnimationController.unbounded(vsync: this, value: 1);

  /// The vault whose card is out.
  String? _open;

  /// How far out each card was when the last one was tapped.
  Map<String, double> _from = const {};

  List<Vault> get _shown =>
      widget.vaults.take(widget.most ?? widget.vaults.length).toList();

  @override
  void initState() {
    super.initState();
    _open = widget.open;
    _keep();
  }

  @override
  void didUpdateWidget(VaultStack old) {
    super.didUpdateWidget(old);
    _keep();
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  /// A card is always out: the first, when the one that was has gone.
  void _keep() {
    final shown = _shown;
    if (shown.isEmpty || shown.any((v) => v.id == _open)) return;
    _open = shown.first.id;
    _from = const {};
    _move.value = 1;
  }

  double _at(String id) {
    final to = id == _open ? 1.0 : 0.0;
    final from = _from[id] ?? to;
    return from + (to - from) * _move.value;
  }

  void _lift(Vault vault) {
    HapticFeedback.selectionClick();
    // From wherever each card is now, if they are still moving.
    final from = {for (final v in _shown) v.id: _at(v.id)};
    setState(() {
      _from = from;
      _open = vault.id;
    });
    widget.onLift?.call(vault.id);
    if (MediaQuery.disableAnimationsOf(context)) {
      _move.value = 1;
      return;
    }
    _move.value = 0;
    _move.animateWith(SpringSimulation(_spring, 0, 1, 0));
  }

  @override
  Widget build(BuildContext context) {
    final tones = vaultTones(widget.vaults);
    final shown = _shown;
    final n = shown.length;
    final rest = widget.vaults.skip(n).take(3).toList();
    final cards = [
      for (final (i, v) in shown.indexed)
        _Card(
          key: ValueKey(v.id),
          vault: v,
          tone: tones[v.id] ?? 0,
          open: v.id == _open,
          alone: n == 1,
          move: _move,
          out: () => _at(v.id),
          // A card lies on the one before unless that one is out.
          under: i == 0 ? null : () => 1 - _at(shown[i - 1].id),
          last: n > 1 && i == n - 1 && rest.isEmpty,
          onTap: () {
            if (v.id != _open) return _lift(v);
            // A card on its way out has run under a finger that was
            // going for a strip beneath it: only once it is there
            // does a tap mean the vault is to be opened.
            if (_at(v.id) > .9) widget.onOpen(v, tones[v.id] ?? 0);
          },
        ),
    ];
    // Very large type would not fit a strip; a little larger does.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedBuilder(
            animation: _move,
            builder: (context, _) {
              final out = [for (final v in shown) _at(v.id)];
              final tops = VaultPile.tops(out);
              return SizedBox(
                height: VaultPile.room(n, ends: rest.isEmpty),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = 0; i < n; i++)
                      Positioned(
                        top: tops[i],
                        left: 0,
                        right: 0,
                        height: VaultPile.drawn(
                          out[i],
                          last: i == n - 1 && rest.isEmpty,
                        ),
                        child: cards[i],
                      ),
                  ],
                ),
              );
            },
          ),
          if (rest.isNotEmpty)
            _Rest(
              rest: rest,
              tones: tones,
              count: widget.vaults.length,
              move: _move,
              under: () => 1 - _at(shown.last.id),
              onTap: widget.onAll,
            ),
        ],
      ),
    );
  }
}

/// One card of the stack: a strip with the vault's name and what it
/// holds, and under that, seen once it is out, the rest of what the
/// card says.
class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.vault,
    required this.tone,
    required this.open,
    required this.alone,
    required this.move,
    required this.out,
    required this.under,
    required this.last,
    required this.onTap,
  });

  final Vault vault;
  final int tone;
  final bool open;

  /// The only card: not one chosen among others.
  final bool alone;
  final Listenable move;

  /// How far out it is just now, and how much it lies on the card
  /// before it.
  final double Function() out;
  final double Function()? under;

  /// The last of several, with no card lying on it.
  final bool last;
  final VoidCallback onTap;

  static const _name = TextStyle(
    fontSize: 17,
    height: 1.25,
    fontWeight: FontWeight.w600,
    letterSpacing: -.2,
    color: _white,
  );
  static const _sum = TextStyle(
    fontSize: 17,
    height: 1.25,
    fontWeight: FontWeight.w600,
    letterSpacing: -.4,
    color: _white,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  // As DeckPill sets its words, to know how wide one will be.
  static const _code = TextStyle(
    fontSize: 12,
    height: 1.2,
    fontWeight: FontWeight.w600,
  );

  /// What a finger lays over the card it is on.
  static const _shade = Color(0x260B1020);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final dir = Directionality.of(context);
    Size size(String text, TextStyle style) {
      final p = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        maxLines: 1,
        textScaler: scaler,
        textDirection: dir,
      )..layout();
      final size = p.size;
      p.dispose();
      return Size(size.width.ceilToDouble() + 1, size.height);
    }

    final sum = fxMoney(vault.balance);
    final where = vaultWhere(vault);
    final active = vault.activeLoans;
    // Measured here, once, and not at each step of the cards' moving.
    final sumWide = size(sum, _sum).width;
    final pill = vault.code.isEmpty
        ? Size.zero
        : size(vault.code, _code) + const Offset(22, 12);

    // The name's line, as tall as the type is set: at 22 it would
    // cut the feet off larger type.
    final line = math.max(22.0, scaler.scale(_name.fontSize!) * _name.height!);
    // And still in the middle of the strip, however tall it is.
    final top = 18 - (line - 22) / 2;
    // The last card's name has a line under it, or stands in the
    // middle of the card while there is nothing else to see on it.
    final sink = last && where.isEmpty ? VaultPile.foot / 2 : 0.0;

    return Semantics(
      button: true,
      selected: alone ? null : open,
      label: [
        vault.name,
        sum,
        if (open) ...[
          where,
          if (vault.outstanding != null)
            '${s.finOutstanding} ${fxMoney(vault.outstanding)}',
          if (active != null) s.finActiveLoans(active),
        ],
      ].where((x) => x.isNotEmpty).join(', '),
      // What is under this is left out, and the tap with it.
      onTap: onTap,
      excludeSemantics: true,
      child: _Press(
        onTap: onTap,
        builder: (context, down) => AnimatedBuilder(
          animation: move,
          builder: (context, _) {
            final t = out();
            return VaultFace(
              tone: tone,
              lift: t,
              under: under?.call() ?? 0,
              tall: VaultPile.tall,
              lit: !alone,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // The card is laid out whole and seen through however
                  // much of it shows, so nothing on it shifts as it
                  // moves.
                  OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: VaultPile.tall,
                    maxHeight: VaultPile.tall,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, top, 18, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(height: sink * (1 - t.clamp(0.0, 1.0))),
                          SizedBox(
                            height: line,
                            child: _head(sum, sumWide, pill, line, t),
                          ),
                          Expanded(child: _body(s, where, t)),
                        ],
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: down ? 1 : 0,
                      duration: Duration(milliseconds: down ? 40 : 180),
                      child: const ColoredBox(color: _shade),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// The line every card shows: the name, and against the right edge
  /// what the vault holds; out, the sum is said large below, and the
  /// currency has the corner. The currency is not said on a strip:
  /// beside sums of every width it would stand somewhere else on each.
  Widget _head(String sum, double sumWide, Size pill, double line, double t) {
    final c = t.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, box) {
        // The name keeps at least a good third of the line.
        final held = math.min(sumWide, box.maxWidth * .58);
        final right = held + (pill.width - held) * c;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              right: right > 0 ? right + 12 : 0,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  vault.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _name,
                ),
              ),
            ),
            if (c < .5)
              Positioned(
                // Leaves by the edge as the card comes out.
                right: -(held + 8) * c,
                top: 0,
                bottom: 0,
                width: held,
                child: Opacity(
                  opacity: 1 - c * 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(sum, maxLines: 1, style: _sum),
                  ),
                ),
              ),
            if (pill.width > 0 && c > .4)
              Positioned(
                // Comes up where the sum was, level with it, and
                // settles in the corner level with the name's top.
                right: 0,
                top: (line - pill.height) / 2 * (1 - c),
                child: Opacity(
                  opacity: (c - .4) / .6,
                  child: DeckPill(
                    vault.code,
                    color: _white.withValues(alpha: .16),
                    onColor: _white,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// What a card says under its strip: where the money is kept, the
  /// sum, and how much of the vault's money is out on loan.
  Widget _body(S s, String where, double t) {
    // Comes up once the card is most of the way out. Where the money
    // is kept is on the last card all along: its foot has the room.
    final show = ((t - .35) / .65).clamp(0.0, 1.0);
    final kept = last && where.isNotEmpty;
    if (show == 0 && !kept) return const SizedBox();
    final quiet = _white.withValues(alpha: .72);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (where.isNotEmpty) ...[
          const SizedBox(height: 3),
          Opacity(
            opacity: kept ? 1 : show,
            child: Text(
              where,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.3,
                color: quiet,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
        Expanded(
          child: Opacity(opacity: show, child: _sums(s, quiet)),
        ),
      ],
    );
  }

  /// The sum, and how much of the vault's money is out on loan.
  Widget _sums(S s, Color quiet) {
    final held = vault.balance ?? 0, lent = vault.outstanding ?? 0;
    final active = vault.activeLoans;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Figure(fxMoney(vault.balance), size: 34, color: _white),
        const SizedBox(height: 14),
        // How much of the vault's money is out on loan. Where that
        // is not shown its room is kept, so the balance stands at
        // the same height on every card.
        if (vault.outstanding != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: DeckBar(
              value: held + lent <= 0 ? 0 : lent / (held + lent),
              minHeight: 4,
              backgroundColor: _white.withValues(alpha: .2),
              color: _white,
            ),
          )
        else
          const SizedBox(height: 4),
        const SizedBox(height: 10),
        // The line is one piece: where the sums are too long for
        // it, all of it is shrunk together, not one half.
        LayoutBuilder(
          builder: (context, box) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: DefaultTextStyle.merge(
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: quiet,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (vault.outstanding != null)
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: '${s.finOutstanding}  '),
                            TextSpan(
                              text: fxMoney(vault.outstanding),
                              style: const TextStyle(
                                color: _white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const Text(''),
                    if (active != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 14),
                        child: Text(s.finActiveLoans(active)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Takes a tap, and says while a finger is down. What is pressed here
/// lies on a card, so it cannot go faint all through as [Tap] has
/// things do: the card beneath would show through it.
class _Press extends StatefulWidget {
  const _Press({required this.onTap, required this.builder});

  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool down) builder;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.builder(context, false);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: widget.builder(context, _down),
    );
  }
}

/// The cards the stack has no room for: the top edges of the next few
/// standing out of a pocket, as the cards not in use do in a wallet,
/// and on the pocket the way to all of them.
class _Rest extends StatelessWidget {
  const _Rest({
    required this.rest,
    required this.tones,
    required this.count,
    required this.move,
    required this.under,
    required this.onTap,
  });

  final List<Vault> rest;
  final Map<String, int> tones;

  /// How many vaults there are in all.
  final int count;
  final Listenable move;
  final double Function() under;
  final VoidCallback? onTap;

  /// Room over the edges for the shade the first throws on the stack.
  static const _over = 14.0;

  /// The pocket's front: room for a thumb.
  static const _pocket = 48.0;

  /// How far the cards go down behind it before they are cut off, so
  /// its round corners have card behind them.
  static const _tuck = 20.0;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final edges = rest.length * VaultPile.edge;
    return Semantics(
      button: true,
      label: s.finSeeAllVaults(count),
      // What is under this is left out, and the tap with it.
      onTap: onTap,
      excludeSemantics: true,
      child: _Press(
        onTap: onTap,
        builder: (context, down) => SizedBox(
          height: edges + _pocket,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: -_over,
                left: 0,
                right: 0,
                height: _over + edges + _tuck,
                // Cut straight across behind the pocket: with an end
                // of their own the edges were one striped lozenge.
                child: Stack(
                  children: [
                    for (final (i, v) in rest.indexed)
                      Positioned(
                        top: _over + i * VaultPile.edge,
                        left: 0,
                        right: 0,
                        bottom: -VaultPile.lap,
                        child: i > 0
                            ? _edge(v, 1)
                            : AnimatedBuilder(
                                animation: move,
                                builder: (context, _) => _edge(v, under()),
                              ),
                      ),
                  ],
                ),
              ),
              Positioned(
                top: edges,
                left: 0,
                right: 0,
                height: _pocket,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: d.card,
                    border: Border.all(color: d.faint),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(_tuck - 2),
                      bottom: Radius.circular(24),
                    ),
                    boxShadow: [
                      // The shade its lip throws up on the cards in it.
                      BoxShadow(
                        color: const Color(
                          0xFF0B1020,
                        ).withValues(alpha: d.isDark ? .42 : .2),
                        blurRadius: 10,
                        spreadRadius: -5,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  // A finger dims the words: the pocket lies on cards,
                  // which would show through it.
                  child: AnimatedOpacity(
                    opacity: down ? .55 : 1,
                    duration: Duration(milliseconds: down ? 40 : 180),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          s.finSeeAllVaults(count),
                          style: DeckText.strong(
                            d,
                          ).copyWith(fontSize: 14, color: d.accent),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Iconsax.arrow_right_3_outline,
                          size: 16,
                          color: d.accent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _edge(Vault vault, double under) => VaultFace(
    tone: tones[vault.id] ?? 0,
    under: under,
    tall: VaultPile.tall,
    lit: true,
    child: const SizedBox.expand(),
  );
}
