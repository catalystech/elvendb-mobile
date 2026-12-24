// The vaults as a deck of cards seen from the front: one whole card,
// the next few standing out from behind it, and a swipe that sends the
// front card to the back of the deck or brings the last one out again.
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

/// Where the cards of the deck lie. A card's depth is how many cards
/// are in front of it: 0 for the front card, and a fraction while a
/// swipe is moving the deck along.
class VaultPile {
  VaultPile._();

  /// A whole card.
  static const tall = 200.0;

  /// How many cards show behind the front one, at most.
  static const most = 3;

  /// How far the first card behind stands above the front one. Each
  /// one further back shows [fall] of what the one before it shows,
  /// as things further off look closer together.
  static const peek = 12.0;
  static const fall = .8;

  /// How much smaller each card is than the one in front of it.
  static const shrink = .93;

  /// How much mist lies over a card, for each card in front of it:
  /// the deck goes faint toward the back, but every card keeps most
  /// of its own colour.
  static const haze = .12;

  /// How far gone the card in the hand must be before it shows again
  /// at the back of a deck small enough to show every card: by then
  /// it is off the screen, and no card is seen in two places.
  static const clear = .9;

  /// A swipe let go this far across the card's width goes through.
  static const far = .3;

  /// And so does one thrown at this speed, a second.
  static const fling = 700.0;

  /// The most the card in the hand tilts, at the end of its way.
  static const tilt = .12;

  /// How many cards show behind the front one of [n].
  static int behind(int n) => (n - 1).clamp(0, most);

  /// How far above the front card's top a card at [depth] stands.
  static double rise(double depth) => depth <= 0
      ? 0
      : peek * (1 - math.pow(fall, depth).toDouble()) / (1 - fall);

  /// The room a deck of [n] takes, whichever card is in front and
  /// however far a swipe has got.
  static double room(int n) => tall + rise(behind(n).toDouble());

  /// The top of a card at [depth] in a deck of [n]. One on its way in
  /// past the last that shows stays where the last one is.
  static double top(double depth, int n) {
    final last = behind(n).toDouble();
    return rise(last) - rise(depth.clamp(0, last).toDouble());
  }

  static double scale(double depth) =>
      depth <= 0 ? 1 : math.pow(shrink, depth).toDouble();

  static double veil(double depth) => (haze * depth).clamp(0.0, 1.0);

  /// How much of a card at [depth] is seen: all of those the deck
  /// shows, and the next one back comes in as it moves up.
  static double seen(double depth, int n) =>
      (behind(n) + 1 - depth).clamp(0.0, 1.0);

  /// How much the back card of a small deck is seen when it is also
  /// the card in the hand, [gone] of its way off the screen.
  static double again(double gone) =>
      ((gone.abs() - clear) / (1 - clear)).clamp(0.0, 1.0);

  /// The depth of the card [k] back from the front while the deck is
  /// dragged [x] across a way of [travel]: to the left the cards come
  /// forward, to the right they go back to let the last one in.
  static double depth(int k, double x, double travel) =>
      k + (travel <= 0 ? 0 : (x / travel).clamp(-1.0, 1.0));

  /// The deck goes round: after the last card comes the first.
  static int wrap(int i, int n) => n <= 0 ? 0 : (i % n + n) % n;

  /// What letting go does, with the card [x] from its place and moving
  /// at [speed] a second: 1 for the next card, -1 for the one before,
  /// 0 to stay. A card thrown back toward its place stays.
  static int decide(double x, double speed, double width) {
    if (speed.abs() >= fling) {
      if (x != 0 && speed.sign != x.sign) return 0;
      return speed < 0 ? 1 : -1;
    }
    if (width > 0 && x.abs() >= width * far) return x < 0 ? 1 : -1;
    return 0;
  }
}

class VaultDeck extends StatefulWidget {
  const VaultDeck({
    super.key,
    required this.vaults,
    required this.onOpen,
    this.onAll,
  });

  final List<Vault> vaults;

  /// The front card has been tapped.
  final void Function(Vault vault, int tone) onOpen;

  /// The way to every vault at once; not offered where null.
  final VoidCallback? onAll;

  @override
  State<VaultDeck> createState() => _VaultDeckState();
}

class _VaultDeckState extends State<VaultDeck>
    with SingleTickerProviderStateMixin {
  // Quick, and all but without a bounce as the deck settles.
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 260,
    damping: 29,
  );

  /// How far the deck is from rest. Below 0 the front card is on its
  /// way out to the left; above, the last card is on its way in from
  /// there. A change of card moves this by a whole way and the front
  /// along by one, which is the same picture, so it always comes to
  /// rest at 0.
  late final _x = AnimationController.unbounded(vsync: this, value: 0);

  /// Which vault is in front, and its id, to find it again when the
  /// vaults are read anew.
  int _front = 0;
  String? _id;

  /// The way a card goes to be clear of the screen.
  double _travel = 1;
  double _width = 1;

  /// The deck is still settling after a change of card.
  bool _turned = false;
  bool _down = false;

  int get _n => widget.vaults.length;

  @override
  void initState() {
    super.initState();
    _keep();
  }

  @override
  void didUpdateWidget(VaultDeck old) {
    super.didUpdateWidget(old);
    _keep();
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  /// The same vault stays in front when the list changes under it.
  void _keep() {
    final at = widget.vaults.indexWhere((v) => v.id == _id);
    if (at < 0) {
      _front = 0;
      _x.value = 0;
    } else {
      _front = at;
    }
    // One card has no swipe to end or settle: a deck that becomes one
    // under a finger is put to rest here, or it could not be tapped.
    if (widget.vaults.length < 2) {
      _x.value = 0;
      _turned = false;
      _down = false;
    }
    _id = widget.vaults.isEmpty ? null : widget.vaults[_front].id;
  }

  void _settle(double speed) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _x.value = 0;
      _turned = false;
      return;
    }
    _x.animateWith(SpringSimulation(_spring, _x.value, 0, speed)).whenComplete(
      () {
        if (!_x.isAnimating) _turned = false;
      },
    );
  }

  /// Moves the deck on by [step] cards, from wherever it is.
  void _turn(int step, {double speed = 0}) {
    if (step != 0 && _n > 1) {
      HapticFeedback.selectionClick();
      setState(() {
        _front = VaultPile.wrap(_front + step, _n);
        _id = widget.vaults[_front].id;
      });
      // The same picture, said from the new front card.
      _x.value = (_x.value + step * _travel).clamp(-_travel, _travel);
      _turned = true;
    }
    _settle(speed);
  }

  void _start(DragStartDetails _) {
    _x.stop();
    // A card sent away, or one still on its way in, is not caught:
    // the finger is on the new front card, in its place. Left where
    // it was, a second quick swipe would read as the first thrown back.
    if (_turned) _x.value = 0;
    _turned = false;
    _press(false);
  }

  void _drag(DragUpdateDetails details) {
    _x.value = (_x.value + (details.primaryDelta ?? 0)).clamp(
      -_travel,
      _travel,
    );
  }

  void _end(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    _turn(VaultPile.decide(_x.value, speed, _width), speed: speed);
  }

  void _press(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  void _open() {
    // A tap while the deck is still moving was for the card before.
    if (_x.value.abs() > _travel * .1) return;
    final vault = widget.vaults[_front];
    widget.onOpen(vault, vaultTones(widget.vaults)[vault.id] ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final vaults = widget.vaults;
    final n = _n;
    if (n == 0) return const SizedBox();
    final tones = vaultTones(vaults);
    // Made here, once, and not at each step of a swipe.
    final words = [for (final v in vaults) _Words(vault: v)];
    final front = vaults[_front];
    final active = front.activeLoans;

    // In the dark the page's own colour would swallow the back cards.
    final mist = d.isDark ? d.sunk : d.ground;
    Widget card(int i, {required double depth, double at = 0, double? seen}) =>
        _Layer(
          tone: tones[vaults[i].id] ?? 0,
          depth: depth,
          n: n,
          at: at,
          travel: _travel,
          seen: seen ?? VaultPile.seen(depth, n),
          mist: mist,
          still: MediaQuery.disableAnimationsOf(context),
          pressed: _down && depth == 0 && at == 0,
          child: words[i],
        );

    final deck = LayoutBuilder(
      builder: (context, box) {
        _width = box.maxWidth;
        // Past the page's own margin, and the corner a tilt swings out.
        _travel = _width + 64;
        if (n == 1) return Stack(children: [card(0, depth: 0)]);
        return AnimatedBuilder(
          animation: _x,
          builder: (context, _) {
            final x = _x.value;
            final back = VaultPile.behind(n);
            // A deck that shows all its cards would show the one in
            // the hand a second time, at the back, as it goes or
            // comes: that one waits until the hand's is off screen.
            final twice = n <= back + 1;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (x <= 0) ...[
                  // The cards behind come forward as the front one goes.
                  for (var k = back + 1; k >= 1; k--)
                    card(
                      VaultPile.wrap(_front + k, n),
                      depth: VaultPile.depth(k, x, _travel),
                      seen: twice && k == back + 1
                          ? VaultPile.again(x / _travel)
                          : null,
                    ),
                  card(_front, depth: 0, at: x),
                ] else ...[
                  // And go back as the last one comes in over them.
                  for (var k = back; k >= 0; k--)
                    card(
                      VaultPile.wrap(_front + k, n),
                      depth: VaultPile.depth(k, x, _travel),
                      seen: twice && k == back
                          ? VaultPile.again(1 - x / _travel)
                          : null,
                    ),
                  card(
                    VaultPile.wrap(_front - 1, n),
                    depth: 0,
                    at: x - _travel,
                  ),
                ],
              ],
            );
          },
        );
      },
    );

    // Very large type would not fit the card; a little larger does.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            button: true,
            label: front.name,
            // What the card says, and its place, as the value a screen
            // reader steps through as it would a slider's: up for the
            // next card, down for the one before.
            value: [
              fxMoney(front.balance),
              if (n > 1) s.finCardOf(_front + 1, n),
              vaultWhere(front),
              if (front.outstanding != null)
                '${s.finOutstanding} ${fxMoney(front.outstanding)}',
              if (active != null) s.finActiveLoans(active),
            ].where((x) => x.isNotEmpty).join(', '),
            increasedValue: n > 1
                ? vaults[VaultPile.wrap(_front + 1, n)].name
                : null,
            decreasedValue: n > 1
                ? vaults[VaultPile.wrap(_front - 1, n)].name
                : null,
            onIncrease: n > 1 ? () => _turn(1) : null,
            onDecrease: n > 1 ? () => _turn(-1) : null,
            onTap: _open,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _open,
              onTapDown: (_) => _press(true),
              onTapUp: (_) => _press(false),
              onTapCancel: () => _press(false),
              // Only swipes across: one up or down is the page's.
              onHorizontalDragStart: n > 1 ? _start : null,
              onHorizontalDragUpdate: n > 1 ? _drag : null,
              onHorizontalDragEnd: n > 1 ? _end : null,
              onHorizontalDragCancel: n > 1 ? () => _settle(0) : null,
              child: SizedBox(height: VaultPile.room(n), child: deck),
            ),
          ),
          if (n > 1)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 6),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: _Place(at: _front, n: n),
                  ),
                  const Spacer(),
                  if (widget.onAll != null) _All(n: n, onTap: widget.onAll!),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One card where the deck has it: at its depth behind the front, or
/// in the hand, [at] from its place.
class _Layer extends StatelessWidget {
  const _Layer({
    required this.tone,
    required this.depth,
    required this.n,
    required this.at,
    required this.travel,
    required this.seen,
    required this.mist,
    required this.still,
    required this.pressed,
    required this.child,
  });

  final int tone;
  final double depth;
  final int n;
  final double at;
  final double travel;

  /// How much of it is seen, 0 to 1.
  final double seen;

  /// What lies over the cards behind, more the further back.
  final Color mist;

  /// The person has asked for less motion: no tilt, no growing.
  final bool still;
  final bool pressed;
  final Widget child;

  /// What a finger lays over the card it is on.
  static const _shade = Color(0x260B1020);

  @override
  Widget build(BuildContext context) {
    if (seen <= 0) return const SizedBox();
    final veil = VaultPile.veil(depth);
    final gone = travel <= 0 ? 0.0 : (at / travel).clamp(-1.0, 1.0);
    Widget card = VaultFace(
      tone: tone,
      // The front card stands off the page; the rest lie under it.
      lift: 1 - depth,
      under: n > 1 ? 1 : 0,
      tall: VaultPile.tall,
      lit: n > 1,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          // Laid over the card, not the card made thin: one let
          // through would show the cards behind it.
          color: pressed ? _shade : mist.withValues(alpha: veil),
        ),
        child: child,
      ),
    );
    if (seen < 1) card = Opacity(opacity: seen, child: card);
    if (at != 0) {
      // Picked up, it grows a little; it leans the way it is going,
      // about a point under it, as a card held by its foot would.
      if (!still) {
        card = Transform.rotate(
          angle: gone * VaultPile.tilt,
          alignment: const Alignment(0, 1.5),
          child: Transform.scale(
            scale: 1 + .02 * math.min(1, gone.abs() * 6),
            child: card,
          ),
        );
      }
      card = Transform.translate(offset: Offset(at, 0), child: card);
    } else if (depth > 0) {
      card = Transform.scale(
        scale: VaultPile.scale(depth),
        alignment: Alignment.topCenter,
        child: card,
      );
    }
    return Positioned(
      top: VaultPile.top(depth, n),
      left: 0,
      right: 0,
      height: VaultPile.tall,
      child: card,
    );
  }
}

/// What a card says: the vault's name and currency, where its money
/// is kept, the sum, and how much of the vault's money is out on loan.
class _Words extends StatelessWidget {
  const _Words({required this.vault});

  final Vault vault;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final where = vaultWhere(vault);
    final quiet = _white.withValues(alpha: .72);
    final held = vault.balance ?? 0, lent = vault.outstanding ?? 0;
    final active = vault.activeLoans;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // As tall as the pill, whether or not there is one, so the
          // name stands at the same height on every card.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 26),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    vault.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.2,
                      color: _white,
                    ),
                  ),
                ),
                if (vault.code.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  DeckPill(
                    vault.code,
                    color: _white.withValues(alpha: .16),
                    onColor: _white,
                  ),
                ],
              ],
            ),
          ),
          if (where.isNotEmpty) ...[
            const SizedBox(height: 1),
            Text(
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
          ],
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
      ),
    );
  }
}

/// Which card of the deck is in front: a dot for each while they can
/// be told apart at a glance, and past that the count.
class _Place extends StatelessWidget {
  const _Place({required this.at, required this.n});

  final int at;
  final int n;

  /// More dots than this are not counted by eye.
  static const dots = 6;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    if (n > dots) {
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${at + 1}',
              style: TextStyle(color: d.ink),
            ),
            TextSpan(text: ' / $n'),
          ],
        ),
        style: DeckText.label(
          d,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < n; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.only(right: 5),
            width: i == at ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == at ? d.ink : d.muted.withValues(alpha: .32),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

/// The way to every vault at once.
class _All extends StatelessWidget {
  const _All({required this.n, required this.onTap});

  final int n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.finSeeAllVaults(n),
                  style: DeckText.strong(
                    d,
                  ).copyWith(fontSize: 14, color: d.accent),
                ),
                const SizedBox(width: 4),
                Icon(Iconsax.arrow_right_3_outline, size: 16, color: d.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
