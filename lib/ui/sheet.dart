// The app's sheet: a panel that comes up from the bottom with round
// shoulders, follows a finger down, and keeps clear of the keyboard and
// the home indicator. Every sheet is laid out the same way: a handle, a
// head, what it holds, and its buttons along the bottom.
import 'dart:math' as math;

import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// How round the sheet's top corners are.
const sheetRadius = 28.0;

/// How far a sheet's boxes and buttons stand in from its sides. Words
/// stand in [sheetInset] more, where a row's own would be.
const sheetEdge = 16.0;
const sheetInset = 8.0;

/// A sheet from the bottom. Gives back what it was popped with, or null
/// when it was put away.
///
/// With a [title] the sheet has a head that stays put while what
/// [builder] gives scrolls under it, and [footer] is pinned along the
/// bottom, above the keyboard. A sheet that keeps state of its own
/// passes [raw] and lays itself out with a [SheetLayout].
Future<T?> deckSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  String? title,
  String? subtitle,
  Widget? leading,
  Widget? action,
  bool close = false,
  WidgetBuilder? footer,
  bool raw = false,
}) {
  final d = Deck.of(context);
  return Navigator.of(context).push<T>(
    DeckSheetRoute<T>(
      scrim: d.isDark ? const Color(0x99020617) : const Color(0x570F172A),
      dismissLabel: S.of(context).close,
      still: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      name: title,
      builder: raw
          ? builder
          : (context) => SheetLayout(
              title: title,
              subtitle: subtitle,
              leading: leading,
              action: action,
              close: close,
              footer: footer?.call(context),
              child: builder(context),
            ),
    ),
  );
}

class DeckSheetRoute<T> extends PopupRoute<T> {
  DeckSheetRoute({
    required this.builder,
    required this.scrim,
    required this.dismissLabel,
    this.still = false,
    this.name,
  });

  final WidgetBuilder builder;
  final Color scrim;

  /// What a screen reader calls the dimmed page behind.
  final String dismissLabel;

  /// The phone asks for less motion: the sheet arrives almost at once.
  final bool still;

  /// What the sheet is called aloud.
  final String? name;

  /// The curve a sheet rises on: quick off the mark, a long settle.
  static const rise = Cubic(.32, .72, 0, 1);

  /// A finger has the sheet, or it is settling after one let go.
  bool _held = false;

  @override
  Color get barrierColor => scrim;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => dismissLabel;

  @override
  Curve get barrierCurve => Curves.easeOut;

  @override
  Duration get transitionDuration => Duration(milliseconds: still ? 120 : 420);

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: still ? 100 : 260);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> a,
    Animation<double> b,
  ) => _SheetFrame<T>(
    route: this,
    child: Builder(builder: builder),
  );

  /// How much of the sheet is up, from 0 to 1. Under a finger it is
  /// exactly where the finger put it.
  double get _shown {
    final a = animation!;
    if (_held) return a.value;
    return a.status == AnimationStatus.reverse
        ? Curves.easeInCubic.transform(a.value)
        : rise.transform(a.value);
  }

  bool get _canDrag =>
      isCurrent &&
      !_held &&
      animation?.status == AnimationStatus.completed &&
      !(navigator?.userGestureInProgress ?? true);

  void _take() {
    _held = true;
    navigator!.didStartUserGesture();
  }

  void _dragBy(double fraction) => controller!.value -= fraction;

  /// A finger let go at [velocity] sheets a second, downwards: away if
  /// it went far or fast enough, else back up.
  void _release(double velocity) {
    final nav = navigator!;
    final c = controller!;
    final away = velocity.abs() >= 1.2 ? velocity > 0 : c.value < .68;
    final may = popDisposition == RoutePopDisposition.pop;
    if (away && may) {
      nav.pop();
      if (c.isAnimating) {
        c.animateBack(
          0,
          duration: Duration(milliseconds: (80 + 200 * c.value).round()),
          curve: Curves.easeOut,
        );
      }
    } else {
      c.animateTo(
        1,
        duration: Duration(milliseconds: (120 + 260 * (1 - c.value)).round()),
        curve: Curves.easeOutCubic,
      );
    }
    void let() {
      _held = false;
      nav.didStopUserGesture();
    }

    if (c.isAnimating) {
      late AnimationStatusListener done;
      done = (status) {
        if (status != AnimationStatus.completed &&
            status != AnimationStatus.dismissed) {
          return;
        }
        c.removeStatusListener(done);
        let();
      };
      c.addStatusListener(done);
    } else {
      let();
    }
    // A sheet that may not be put away yet is told it was asked to.
    if (away && !may) nav.maybePop();
  }
}

class _SheetFrame<T> extends StatefulWidget {
  const _SheetFrame({required this.route, required this.child});

  final DeckSheetRoute<T> route;
  final Widget child;

  @override
  State<_SheetFrame<T>> createState() => _SheetFrameState<T>();
}

class _SheetFrameState<T> extends State<_SheetFrame<T>> {
  final _panel = GlobalKey();
  bool dragging = false;

  double get _height => math.max(_panel.currentContext?.size?.height ?? 1, 1);

  void _end(double velocity) {
    if (!dragging) return;
    dragging = false;
    widget.route._release(velocity / _height);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final route = widget.route;
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom;
    // The home indicator's room; none is needed on top of a keyboard.
    final foot = math.max(keyboard > 0 ? 0.0 : mq.padding.bottom, 12.0);
    final room = mq.size.height - keyboard - mq.padding.top - 8;
    final tallest = math.max(math.min(mq.size.height * .9, room), 120.0);
    const shape = BorderRadius.vertical(top: Radius.circular(sheetRadius));

    final panel = Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: route.name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (_) {
          if (!route._canDrag) return;
          dragging = true;
          route._take();
        },
        onVerticalDragUpdate: (e) {
          if (dragging) route._dragBy(e.primaryDelta! / _height);
        },
        onVerticalDragEnd: (e) => _end(e.primaryVelocity!),
        onVerticalDragCancel: () => _end(0),
        child: DecoratedBox(
          key: _panel,
          decoration: BoxDecoration(
            borderRadius: shape,
            boxShadow: [
              BoxShadow(
                color: d.isDark
                    ? const Color(0x66000000)
                    : const Color(0x1F0F172A),
                blurRadius: 36,
                offset: const Offset(0, -10),
              ),
              BoxShadow(
                color: d.isDark
                    ? const Color(0x33000000)
                    : const Color(0x0A0F172A),
                blurRadius: 4,
                offset: const Offset(0, -1),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: shape,
            child: CustomPaint(
              // In the dark the shadow does not show: a line of light
              // along the shoulders says where the sheet begins.
              foregroundPainter: d.isDark
                  ? const _Rim(Color(0x24FFFFFF))
                  : null,
              child: ColoredBox(
                color: d.card,
                child: Padding(
                  padding: EdgeInsets.only(bottom: foot),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      fontFamilyFallback: deckFallback,
                      color: d.ink,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SheetHandle(),
                        Flexible(child: widget.child),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: tallest, maxWidth: 640),
          // What is inside has already been moved clear of the keyboard
          // and the home indicator.
          child: MediaQuery.removeViewInsets(
            context: context,
            removeBottom: true,
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              child: FocusTraversalGroup(
                child: AnimatedBuilder(
                  animation: route.animation!,
                  builder: (context, child) => FractionalTranslation(
                    translation: Offset(0, 1 - route._shown),
                    child: child,
                  ),
                  child: panel,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A hairline along the sheet's top edge and round its corners, fading
/// out down the sides.
class _Rim extends CustomPainter {
  const _Rim(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const r = sheetRadius;
    final path = Path()
      ..moveTo(.5, r * 2)
      ..lineTo(.5, r)
      ..arcToPoint(const Offset(r, .5), radius: const Radius.circular(r - .5))
      ..lineTo(size.width - r, .5)
      ..arcToPoint(
        Offset(size.width - .5, r),
        radius: const Radius.circular(r - .5),
      )
      ..lineTo(size.width - .5, r * 2);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(const Rect.fromLTWH(0, 0, 1, r * 2)),
    );
  }

  @override
  bool shouldRepaint(_Rim old) => old.color != color;
}

/// The small bar that says the sheet can be pulled.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return SizedBox(
      height: 26,
      child: Center(
        child: Container(
          width: 38,
          height: 5,
          decoration: BoxDecoration(
            color: d.muted.withValues(alpha: d.isDark ? .42 : .26),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}

/// A sheet's inside: the head, which stays put; the body, which scrolls
/// when it is taller than the room it has; and the buttons, pinned.
class SheetLayout extends StatefulWidget {
  const SheetLayout({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.subtitleColor,
    this.leading,
    this.action,
    this.close = false,
    this.footer,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? leading;
  final Widget? action;
  final bool close;
  final Widget? footer;

  @override
  State<SheetLayout> createState() => _SheetLayoutState();
}

class _SheetLayoutState extends State<SheetLayout> {
  bool above = false;
  bool below = false;

  bool _on(ScrollMetrics m) {
    if (m.axis != Axis.vertical) return false;
    final a = m.extentBefore > .5, b = m.extentAfter > .5;
    if (a != above || b != below) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            above = a;
            below = b;
          });
        }
      });
      WidgetsBinding.instance.scheduleFrame();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final headed =
        widget.title != null ||
        widget.leading != null ||
        widget.action != null ||
        widget.close;
    Widget rule(bool on) => AnimatedOpacity(
      opacity: on ? 1 : 0,
      duration: const Duration(milliseconds: 140),
      child: Container(height: 1, color: d.faint),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The head and the buttons are said apart from each other and
        // from what is between them.
        if (headed)
          Semantics(
            container: true,
            explicitChildNodes: true,
            child: SheetHeader(
              title: widget.title,
              subtitle: widget.subtitle,
              subtitleColor: widget.subtitleColor,
              leading: widget.leading,
              action: widget.action,
              close: widget.close,
            ),
          ),
        rule(above),
        Flexible(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => n.depth == 0 && _on(n.metrics),
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) => n.depth == 0 && _on(n.metrics),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  sheetEdge,
                  headed ? 0 : 2,
                  sheetEdge,
                  widget.footer == null ? 0 : 4,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
        if (widget.footer != null) ...[
          rule(below),
          Padding(
            padding: const EdgeInsets.fromLTRB(sheetEdge, 12, sheetEdge, 0),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: widget.footer,
            ),
          ),
        ],
      ],
    );
  }
}

/// The head of a sheet: what it is, a line about it, and at the right a
/// way out or something to do.
class SheetHeader extends StatelessWidget {
  const SheetHeader({
    super.key,
    this.title,
    this.subtitle,
    this.subtitleColor,
    this.leading,
    this.action,
    this.close = false,
  });

  final String? title;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? leading;
  final Widget? action;
  final bool close;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final right =
        action ??
        (close
            ? Semantics(
                button: true,
                label: S.of(context).close,
                child: Tap(
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: d.sunk,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: MarkIcon(Mark.cross, color: d.muted, size: 14),
                    ),
                  ),
                ),
              )
            : null);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        sheetEdge + sheetInset,
        4,
        right == null ? sheetEdge + sheetInset : sheetEdge,
        14,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Semantics(
                      header: true,
                      child: Text(
                        title!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.title(
                          d,
                        ).copyWith(fontSize: 20, height: 1.25),
                      ),
                    ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d).copyWith(
                          fontSize: 14,
                          color: subtitleColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (right != null) ...[const SizedBox(width: 12), right],
          ],
        ),
      ),
    );
  }
}

/// One thing to choose in a sheet: an icon, what it is, a line about
/// it, and a tick where it is the one that stands now.
class SheetOption extends StatelessWidget {
  const SheetOption({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.leading,
    this.note,
    this.selected = false,
    this.danger = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;

  /// A quiet word at the row's end: a count.
  final String? note;
  final bool selected;

  /// It cannot be taken back: said in red.
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final ink = danger ? d.danger : d.ink;
    return Semantics(
      button: true,
      selected: selected ? true : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Tap(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.symmetric(
              horizontal: sheetInset,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: selected ? d.sunk : null,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 14)],
                if (icon != null) ...[
                  Icon(icon, size: 22, color: ink),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.body(d).copyWith(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DeckText.small(d),
                        ),
                    ],
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    note!,
                    style: DeckText.small(d).copyWith(
                      fontSize: 15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                // With counts, every row keeps the tick's room, so the
                // counts stand in one column.
                if (selected || note != null) ...[
                  const SizedBox(width: 12),
                  if (!selected) const SizedBox(width: 22),
                ],
                if (selected)
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: d.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: MarkIcon(Mark.check, color: d.onAccent, size: 14),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The buttons along a sheet's bottom: the one that does it at the
/// right, the way out beside it.
class SheetActions extends StatelessWidget {
  const SheetActions({
    super.key,
    required this.primary,
    this.secondary,
    this.primaryFlex = 1,
  });

  final Widget primary;
  final Widget? secondary;

  /// How much wider than the way out the main button is.
  final int primaryFlex;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (secondary != null) ...[
        Expanded(child: secondary!),
        const SizedBox(width: 10),
      ],
      Expanded(flex: primaryFlex, child: primary),
    ],
  );
}

/// The soft box a field in a sheet sits in.
class SheetBox extends StatelessWidget {
  const SheetBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 52),
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    decoration: BoxDecoration(
      color: Deck.of(context).sunk,
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
}

/// Words in a sheet's body, set in as far as its title is.
class SheetText extends StatelessWidget {
  const SheetText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(sheetInset, 0, sheetInset, 6),
      child: Text(
        text,
        style: DeckText.body(d).copyWith(color: d.muted, height: 1.45),
      ),
    );
  }
}
