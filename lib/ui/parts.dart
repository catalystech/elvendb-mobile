// The few building blocks every page shares.
import 'package:elvendb/apps/shared/employee_photos.dart';
import 'package:elvendb/apps/shared/person_name.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/sheet.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:shadcn_ui/shadcn_ui.dart'
    show
        ShadBorder,
        ShadCalendar,
        ShadDecoration,
        ShadSwitch,
        ShadToast,
        ShadToaster;

export 'package:elvendb/ui/sheet.dart';

/// A white card with the app's large corners.
class DeckCard extends StatelessWidget {
  const DeckCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 20,
    this.raised = false,
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final bool raised;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? d.card,
        borderRadius: BorderRadius.circular(radius),
        border: color == null ? Border.all(color: d.faint) : null,
        boxShadow: raised
            ? [
                BoxShadow(
                  color: d.shadow,
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

enum DeckButtonKind { primary, quiet, ink, danger }

/// A button as tall as a thumb: filled with the accent, the ink, or quiet.
class DeckButton extends StatelessWidget {
  const DeckButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = DeckButtonKind.primary,
    this.busy = false,
    this.height = 52,
    this.radius = 18,
  });

  final String label;
  final VoidCallback? onPressed;
  final DeckButtonKind kind;
  final bool busy;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final (bg, fg) = switch (kind) {
      DeckButtonKind.primary => (d.accent, d.onAccent),
      DeckButtonKind.ink => (d.ink, d.ground),
      DeckButtonKind.quiet => (d.sunk, d.ink),
      DeckButtonKind.danger => (
        const Color(0xFFDC2626),
        const Color(0xFFFFFFFF),
      ),
    };
    final off = onPressed == null || busy;
    return Semantics(
      button: true,
      enabled: !off,
      child: Surface(
        color: bg.withValues(alpha: onPressed == null ? .45 : 1),
        borderRadius: BorderRadius.circular(radius),
        child: Tap(
          borderRadius: BorderRadius.circular(radius),
          onTap: off
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onPressed!();
                },
          child: SizedBox(
            height: height,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: DeckRing(strokeWidth: 2.4, color: fg),
                    )
                  : Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round button holding one icon, on the card colour.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 44,
  });

  final IconData icon;

  /// What a screen reader says.
  final String label;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Surface(
        color: d.card,
        shape: CircleBorder(side: BorderSide(color: d.faint)),
        child: Tap(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: 22, color: d.ink),
          ),
        ),
      ),
    );
  }
}

/// A person's initials on a soft disc; the tint follows the name, so
/// the same person is the same colour everywhere.
class PersonDisc extends StatelessWidget {
  const PersonDisc({
    super.key,
    required this.name,
    this.size = 40,
    this.solid = false,
    this.photo,
    this.plain = false,
  });

  final String name;
  final double size;

  /// The file id of the person's picture. Without one, the picture of
  /// the one employee of this name is used, if a page has read them.
  final String? photo;

  /// Initials only, whatever picture there is.
  final bool plain;

  /// Keep the light tint whatever the theme: for a disc on a dark block.
  final bool solid;

  static const _tints = [
    (Color(0xFFE8EAFF), Color(0xFF3730A3)),
    (Color(0xFFDDF3F7), Color(0xFF155E75)),
    (Color(0xFFFBEED5), Color(0xFF92400E)),
    (Color(0xFFFBE4EF), Color(0xFF9D174D)),
    (Color(0xFFDFF3E6), Color(0xFF166534)),
    (Color(0xFFE9ECF1), Color(0xFF334155)),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Deck.of(context).isDark;
    var sum = 0;
    for (final c in name.runes) {
      sum = (sum * 31 + c) & 0xFFFF;
    }
    final (soft, deep) = _tints[sum % _tints.length];
    final letters = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dark && !solid ? deep.withValues(alpha: .55) : soft,
        shape: BoxShape.circle,
      ),
      child: Text(
        PersonName.initials(name),
        style: TextStyle(
          fontSize: size * .36,
          fontWeight: FontWeight.w600,
          color: dark && !solid ? soft : deep,
          height: 1,
        ),
      ),
    );
    return DiscPhoto(
      photo: plain ? null : photo ?? EmployeePhotos.named(name),
      size: size,
      child: letters,
    );
  }
}

/// A round picture laid over [child], which stays underneath: it shows
/// while the picture loads, when there is none, and if it cannot be had.
class DiscPhoto extends StatelessWidget {
  const DiscPhoto({
    super.key,
    required this.photo,
    required this.size,
    required this.child,
  });

  /// The picture's file id.
  final String? photo;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final id = photo;
    if (id == null) return child;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          FutureBuilder<Uint8List?>(
            key: ValueKey('disc.photo.$id'),
            future: EmployeePhotos.bytes(id),
            builder: (context, snap) {
              final bytes = snap.data;
              if (bytes == null) return const SizedBox.shrink();
              return ClipOval(
                child: Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  cacheWidth: (size * 3).round(),
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A row to tap in a sheet or list: an icon, words, and what follows.
class DeckRow extends StatelessWidget {
  const DeckRow({
    super.key,
    required this.title,
    this.icon,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final String title;
  final IconData? icon;
  final Widget? leading;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: onTap != null,
      child: Tap(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 14)],
                if (icon != null) ...[
                  Icon(icon, size: 24, color: d.ink),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.body(
                          d,
                        ).copyWith(fontSize: 16, fontWeight: FontWeight.w600),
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
                if (trailing != null) ...[const SizedBox(width: 10), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The small heading over a group, with a rule running to the edge.
class DeckSection extends StatelessWidget {
  const DeckSection(this.text, {super.key, this.trailing, this.top = 24});

  final String text;
  final String? trailing;

  /// The room over it: less where it is the first thing under a head.
  final double top;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 10),
      child: Row(
        children: [
          Text(text, style: DeckText.small(d).copyWith(fontSize: 14)),
          const SizedBox(width: 14),
          Expanded(child: Container(height: 1, color: d.faint)),
          if (trailing != null) ...[
            const SizedBox(width: 14),
            Text(trailing!, style: DeckText.small(d).copyWith(fontSize: 14)),
          ],
        ],
      ),
    );
  }
}

/// The spinner a page shows while it reads.
class DeckLoading extends StatelessWidget {
  const DeckLoading({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 24,
      height: 24,
      child: DeckRing(strokeWidth: 2.4, color: Deck.of(context).muted),
    ),
  );
}

/// A choice of a few, where one is on.
class DeckSegments<T> extends StatelessWidget {
  const DeckSegments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: v == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(v);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: v == value ? d.card : d.card.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: v == value
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: v == value ? d.ink : d.muted,
                      ),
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

/// A short message that slides up from the bottom and leaves.
void deckToast(BuildContext context, String msg) {
  final d = Deck.of(context);
  ShadToaster.of(context).show(
    ShadToast(
      backgroundColor: d.ink,
      radius: BorderRadius.circular(16),
      alignment: Alignment.bottomCenter,
      offset: const Offset(0, 96),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      closeIcon: const SizedBox.shrink(),
      duration: const Duration(seconds: 3),
      description: Text(
        msg,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: d.ground,
          fontFamilyFallback: deckFallback,
        ),
      ),
    ),
  );
}

/// A filled shape: what a card, pill or disc is drawn on.
class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.color,
    this.borderRadius,
    this.shape,
    this.shadows,
  });

  final Widget child;
  final Color? color;
  final BorderRadius? borderRadius;
  final ShapeBorder? shape;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: color,
      shadows: shadows,
      shape:
          shape ??
          RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.zero,
          ),
    ),
    child: child,
  );
}

/// Something to tap: it dims while a finger is on it.
class Tap extends StatefulWidget {
  const Tap({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
    this.customBorder,
    this.radius,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Kept so call sites read the same; the dimming needs no shape.
  final BorderRadius? borderRadius;
  final ShapeBorder? customBorder;
  final double? radius;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool down = false;

  void _set(bool v) {
    if (mounted && down != v) setState(() => down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: AnimatedOpacity(
        opacity: down ? .55 : 1,
        duration: Duration(milliseconds: down ? 40 : 180),
        child: widget.child,
      ),
    );
  }
}

/// A page: the ground, its content kept clear of the keyboard, and
/// whatever sits along the bottom.
class DeckPage extends StatelessWidget {
  const DeckPage({super.key, required this.body, this.bottomBar});

  final Widget body;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return ColoredBox(
      color: d.ground,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: Column(
            children: [
              Expanded(child: body),
              if (keyboard == 0) ?bottomBar,
            ],
          ),
        ),
      ),
    );
  }
}

/// A ring: spinning while something loads, or filled to [value] (0 to 1).
class DeckRing extends StatelessWidget {
  const DeckRing({
    super.key,
    this.value,
    this.strokeWidth = 3,
    this.color,
    this.backgroundColor,
  });

  final double? value;
  final double strokeWidth;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return ProgressRing(
      value: value == null ? null : (value! * 100).clamp(0, 100),
      strokeWidth: strokeWidth,
      activeColor: color ?? d.muted,
      backgroundColor: backgroundColor ?? const Color(0x00000000),
    );
  }
}

/// A bar filled to [value] (0 to 1).
class DeckBar extends StatelessWidget {
  const DeckBar({
    super.key,
    required this.value,
    this.minHeight = 5,
    this.color,
    this.backgroundColor,
  });

  final double value;
  final double minHeight;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return SizedBox(
      height: minHeight,
      child: ColoredBox(
        color: backgroundColor ?? d.sunk,
        child: FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: value.clamp(0, 1).toDouble(),
          child: ColoredBox(color: color ?? d.accent),
        ),
      ),
    );
  }
}

/// A text field with no chrome of its own: the page draws what it sits in.
class DeckField extends StatelessWidget {
  const DeckField({
    super.key,
    this.controller,
    this.hint,
    this.style,
    this.obscureText = false,
    this.autocorrect = true,
    this.suggestions,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.minLines,
    this.maxLines = 1,
    this.maxLength,
    this.textAlign = TextAlign.start,
    this.inputFormatters,
    this.focusNode,
  });

  final TextEditingController? controller;

  /// Given when the page puts the cursor in the field itself.
  final FocusNode? focusNode;
  final String? hint;
  final TextStyle? style;
  final bool obscureText;
  final bool autocorrect;

  /// Whether the keyboard may suggest words; off for hidden text unless set.
  final bool? suggestions;
  final TextInputType? keyboardType;
  final List<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int? minLines;
  final int? maxLines;
  final int? maxLength;
  final TextAlign textAlign;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final text = TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: deckFallback,
      fontSize: 15,
      color: d.ink,
    ).merge(style);
    const none = Color(0x00000000);
    return TextBox(
      controller: controller,
      focusNode: focusNode,
      placeholder: hint,
      placeholderStyle: text.copyWith(color: d.muted),
      style: text,
      obscureText: obscureText,
      autocorrect: autocorrect,
      enableSuggestions: suggestions ?? !obscureText,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      textInputAction: textInputAction,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      minLines: minLines,
      maxLines: obscureText ? 1 : maxLines,
      maxLength: maxLength,
      textAlign: textAlign,
      inputFormatters: inputFormatters,
      cursorColor: d.accent,
      padding: EdgeInsets.zero,
      highlightColor: none,
      unfocusedColor: none,
      // The box draws its own outline unless it is given one to draw.
      decoration: const WidgetStatePropertyAll(
        BoxDecoration(color: none, border: Border()),
      ),
      foregroundDecoration: const WidgetStatePropertyAll(
        BoxDecoration(border: Border()),
      ),
    );
  }
}

class DeckSwitch extends StatelessWidget {
  const DeckSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return ShadSwitch(
      value: value,
      onChanged: onChanged,
      checkedTrackColor: d.accent,
      uncheckedTrackColor: d.faint,
      thumbColor: const Color(0xFFFFFFFF),
    );
  }
}

/// A calendar in a sheet; gives the day picked, from [first] to [last].
Future<DateTime?> pickDay(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
  String? title,
}) => deckSheet<DateTime>(
  context,
  title: title ?? S.of(context).date,
  close: true,
  (context) => Center(
    child: ShadCalendar(
      // The sheet is its frame: no box of its own inside it.
      // "No border" is read by the kit as "use your own", so the box is
      // drawn in nothing instead.
      decoration: ShadDecoration(
        border: ShadBorder.all(color: const Color(0x00000000), width: 0),
      ),
      selected: initial,
      initialMonth: initial,
      fromMonth: first,
      toMonth: last,
      selectableDayPredicate: (day) =>
          !day.isBefore(DateTime(first.year, first.month, first.day)) &&
          !day.isAfter(DateTime(last.year, last.month, last.day)),
      onChanged: (day) {
        if (day != null) Navigator.pop(context, day);
      },
    ),
  ),
);

bool sameDay(DateTime? a, DateTime? b) =>
    a != null &&
    b != null &&
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day;

/// A page that slides in from the right, or up from the bottom when it
/// is a task of its own ([fullscreenDialog]).
PageRoute<T> deckRoute<T>({
  required WidgetBuilder builder,
  bool fullscreenDialog = false,
}) => DeckRoute<T>(builder: builder, fullscreenDialog: fullscreenDialog);

class DeckRoute<T> extends PageRoute<T> {
  DeckRoute({required this.builder, super.fullscreenDialog});

  final WidgetBuilder builder;

  /// Set to try the back swipe where it is normally off.
  static bool swipeEverywhere = false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  /// A page that came up from the bottom leaves the one under it still.
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is DeckRoute && !nextRoute.fullscreenDialog;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> a,
    Animation<double> b,
  ) => builder(context);

  bool get _swipes =>
      !fullscreenDialog &&
      (swipeEverywhere || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Under a finger the page follows it exactly; let go, it eases.
    final held = navigator?.userGestureInProgress ?? false;
    Animation<double> eased(Animation<double> a) => held
        ? a
        : CurvedAnimation(
            parent: a,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
    return SlideTransition(
      position: Tween(
        begin: fullscreenDialog ? const Offset(0, 1) : const Offset(1, 0),
        end: Offset.zero,
      ).animate(eased(animation)),
      child: SlideTransition(
        position: Tween(
          begin: Offset.zero,
          end: const Offset(-.25, 0),
        ).animate(eased(secondaryAnimation)),
        child: _swipes ? _BackSwipe(route: this, child: child) : child,
      ),
    );
  }

  bool get _canSwipe =>
      !isFirst &&
      popDisposition == RoutePopDisposition.pop &&
      animation?.status == AnimationStatus.completed &&
      secondaryAnimation?.status == AnimationStatus.dismissed &&
      !(navigator?.userGestureInProgress ?? true);

  void _dragBy(double fraction) => controller!.value -= fraction;

  /// Finishes a swipe: back if it went far or fast enough, else stays.
  void _release(double velocity) {
    final nav = navigator!;
    final c = controller!;
    final back = velocity.abs() >= 1 ? velocity > 0 : c.value < .5;
    if (back) {
      nav.pop();
      if (c.isAnimating) {
        c.animateBack(
          0,
          duration: Duration(milliseconds: (60 + 240 * c.value).round()),
          curve: Curves.easeOutCubic,
        );
      }
    } else {
      c.animateTo(
        1,
        duration: Duration(milliseconds: (60 + 240 * (1 - c.value)).round()),
        curve: Curves.easeOutCubic,
      );
    }
    if (c.isAnimating) {
      late AnimationStatusListener done;
      done = (_) {
        nav.didStopUserGesture();
        c.removeStatusListener(done);
      };
      c.addStatusListener(done);
    } else {
      nav.didStopUserGesture();
    }
  }
}

/// The strip down the left edge that drags a page back.
class _BackSwipe extends StatefulWidget {
  const _BackSwipe({required this.route, required this.child});

  final DeckRoute<dynamic> route;
  final Widget child;

  @override
  State<_BackSwipe> createState() => _BackSwipeState();
}

class _BackSwipeState extends State<_BackSwipe> {
  bool dragging = false;

  void _end(double velocity) {
    if (!dragging) return;
    dragging = false;
    widget.route._release(velocity);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: 24 + MediaQuery.paddingOf(context).left,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) {
              if (!widget.route._canSwipe) return;
              dragging = true;
              widget.route.navigator!.didStartUserGesture();
            },
            onHorizontalDragUpdate: (d) {
              if (dragging) widget.route._dragBy(d.primaryDelta! / width);
            },
            onHorizontalDragEnd: (d) => _end(d.primaryVelocity! / width),
            onHorizontalDragCancel: () => _end(0),
          ),
        ),
      ],
    );
  }
}

/// Pull down to read again. A ring shows at the top while it does.
class DeckRefresh extends StatefulWidget {
  const DeckRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.color,
    this.backgroundColor,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final Color? color;
  final Color? backgroundColor;

  @override
  State<DeckRefresh> createState() => _DeckRefreshState();
}

class _DeckRefreshState extends State<DeckRefresh> {
  static const _far = 72.0;
  double pull = 0;
  bool busy = false;

  bool _on(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical || busy) return false;
    final over = -n.metrics.pixels;
    if (n is ScrollUpdateNotification &&
        n.dragDetails == null &&
        pull >= _far) {
      _go();
    } else if (n is ScrollUpdateNotification && n.dragDetails != null) {
      final to = over.clamp(0, _far * 1.5).toDouble();
      if (to != pull) setState(() => pull = to);
    } else if (n is ScrollEndNotification && pull != 0) {
      setState(() => pull = 0);
    }
    return false;
  }

  Future<void> _go() async {
    HapticFeedback.mediumImpact();
    setState(() => busy = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          pull = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final show = busy ? 1.0 : (pull / _far).clamp(0, 1).toDouble();
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _on,
          child: ScrollConfiguration(
            behavior: const _Bouncy(),
            child: widget.child,
          ),
        ),
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Opacity(
              opacity: show,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: DeckRing(
                    value: busy ? null : show * .9,
                    strokeWidth: 2.4,
                    color: widget.color,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Bouncy extends ScrollBehavior {
  const _Bouncy();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(context, child, details) => child;
}

/// A white panel that holds a group, lifted a little off the page.
class Tray extends StatelessWidget {
  const Tray({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.radius = 22,
  });

  final Widget child;
  final EdgeInsets padding;

  /// A tint instead of white: then it lies flat.
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? d.card,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: color == null ? d.lift : null,
      ),
      child: child,
    );
  }
}

/// Colour let into the top of a page, fading out before the content
/// needs the contrast.
class DeckWash extends StatelessWidget {
  const DeckWash({super.key});

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    Widget glow(Color c, double a) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            c.withValues(alpha: a),
            c.withValues(alpha: 0),
          ],
        ),
      ),
    );
    final k = d.isDark ? .5 : 1.0;
    return IgnorePointer(
      child: SizedBox(
        height: 420,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: -160,
              top: -220,
              width: 520,
              height: 520,
              child: glow(const Color(0xFF6366F1), .20 * k),
            ),
            Positioned(
              right: -200,
              top: -160,
              width: 460,
              height: 460,
              child: glow(const Color(0xFFFF8A73), .17 * k),
            ),
            Positioned(
              left: 40,
              top: 60,
              width: 380,
              height: 380,
              child: glow(const Color(0xFF22B8CF), .07 * k),
            ),
          ],
        ),
      ),
    );
  }
}

enum Mark { check, cross }

/// A tick or a cross, drawn so both have the same weight.
class MarkIcon extends StatelessWidget {
  const MarkIcon(this.mark, {super.key, required this.color, this.size = 18});

  final Mark mark;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _MarkPainter(mark, color));
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.mark, this.color);

  final Mark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    if (mark == Mark.check) {
      path
        ..moveTo(w * .2, w * .53)
        ..lineTo(w * .42, w * .74)
        ..lineTo(w * .8, w * .28);
    } else {
      path
        ..moveTo(w * .26, w * .26)
        ..lineTo(w * .74, w * .74)
        ..moveTo(w * .74, w * .26)
        ..lineTo(w * .26, w * .74);
    }
    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.mark != mark || old.color != color;
}

/// A person in a rounded square, in outline. The icon font carries only
/// the filled one (Iconsax.user_square_bold), so its pair is drawn here
/// on the same 24 grid and with the same 1.5 line as the font's outlines,
/// and takes the place of an [Icon] of the same size.
class UserSquareOutline extends StatelessWidget {
  const UserSquareOutline({super.key, required this.color, this.size = 24});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _UserSquarePainter(color));
}

class _UserSquarePainter extends CustomPainter {
  _UserSquarePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final frame = Path()
      ..moveTo(9, 22)
      ..lineTo(15, 22)
      ..cubicTo(20, 22, 22, 20, 22, 15)
      ..lineTo(22, 9)
      ..cubicTo(22, 4, 20, 2, 15, 2)
      ..lineTo(9, 2)
      ..cubicTo(4, 2, 2, 4, 2, 9)
      ..lineTo(2, 15)
      ..cubicTo(2, 20, 4, 22, 9, 22)
      ..close();
    // The head and shoulders are drawn inside the filled glyph's own,
    // edge on edge, so the person does not move or change size when
    // the tab is chosen. The shoulders run into the frame and are kept
    // inside it.
    final shoulders = Path()
      ..moveTo(6.62, 22)
      ..cubicTo(6.82, 19.62, 9.2, 17.72, 12, 17.72)
      ..cubicTo(14.8, 17.72, 17.18, 19.62, 17.38, 22);
    canvas
      ..drawPath(frame, pen)
      ..drawCircle(const Offset(12, 11.58), 2.83, pen)
      ..save()
      ..clipPath(frame)
      ..drawPath(shoulders, pen)
      ..restore();
  }

  @override
  bool shouldRepaint(_UserSquarePainter old) => old.color != color;
}

/// A round button that does one thing: filled when it is the main one.
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.label,
    required this.child,
    required this.onPressed,
    this.filled = false,
    this.busy = false,
    this.size = 44,
    this.color,
  });

  final String label;
  final Widget child;
  final VoidCallback? onPressed;
  final bool filled;
  final bool busy;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: label,
      enabled: onPressed != null,
      child: Tap(
        onTap: onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed!();
              },
        child: Opacity(
          opacity: onPressed == null && !busy ? .4 : 1,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: filled ? (color ?? d.accent) : d.card,
              shape: BoxShape.circle,
              border: filled ? null : Border.all(color: d.faint),
            ),
            child: busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: DeckRing(
                      strokeWidth: 2.2,
                      color: filled ? d.onAccent : d.muted,
                    ),
                  )
                : child,
          ),
        ),
      ),
    );
  }
}

/// A small pill of words: a date, a count, a state.
class DeckPill extends StatelessWidget {
  const DeckPill(this.text, {super.key, this.color, this.onColor});

  final String text;
  final Color? color;
  final Color? onColor;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color ?? d.sunk,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: 12,
          height: 1.2,
          fontWeight: FontWeight.w600,
          color: onColor ?? d.ink,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// The top of a page reached from another: the way back, what the page
/// is, and what can be done on it.
class DeckHead extends StatelessWidget {
  const DeckHead({
    super.key,
    this.title,
    this.actions = const [],
    this.close = false,
  });

  final String? title;
  final List<Widget> actions;

  /// A cross instead of an arrow: the page came up from below.
  final bool close;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: [
          if (close)
            RoundAction(
              label: s.close,
              onPressed: () => Navigator.of(context).maybePop(),
              child: MarkIcon(Mark.cross, color: d.ink, size: 16),
            )
          else
            RoundButton(
              icon: Iconsax.arrow_left_2_outline,
              label: s.back,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: title == null
                  ? const SizedBox()
                  : Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: DeckText.strong(d).copyWith(fontSize: 16),
                    ),
            ),
          ),
          if (actions.isEmpty)
            const SizedBox(width: 44)
          else
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              actions[i],
            ],
        ],
      ),
    );
  }
}

/// The app's search box: a soft field with a glass in it.
class DeckSearch extends StatelessWidget {
  const DeckSearch({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.focusNode,
    this.onSubmitted,
    this.busy = false,
    this.onClear,
    this.note,
  });

  final String hint;
  final FocusNode? focusNode;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final ValueChanged<String>? onSubmitted;
  final bool busy;

  /// A quiet word at the field's end about what was typed: how many
  /// were found, or that more is needed. Said inside the field so that
  /// nothing under it moves as it comes and goes.
  final String? note;

  /// Empties the field. Given only while there is something in it, and
  /// then a cross to tap stands at the field's end.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      height: 48,
      padding: const EdgeInsets.only(left: 16, right: 12),
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Iconsax.search_normal_1_outline, size: 19, color: d.muted),
          const SizedBox(width: 4),
          Expanded(
            child: DeckField(
              controller: controller,
              focusNode: focusNode,
              hint: hint,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
            ),
          ),
          if (busy)
            const SizedBox(
              width: 16,
              height: 16,
              child: DeckRing(strokeWidth: 2),
            )
          else if (note != null)
            Padding(
              padding: EdgeInsets.only(left: 8, right: onClear == null ? 4 : 0),
              child: Text(
                note!,
                maxLines: 1,
                style: DeckText.small(
                  d,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
          if (onClear != null)
            Semantics(
              button: true,
              label: S.of(context).pgClear,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClear,
                // A small disc, tapped through the field's full height.
                child: SizedBox(
                  width: 36,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: d.muted.withValues(alpha: .22),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: MarkIcon(Mark.cross, color: d.ink, size: 10),
                      ),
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

/// What a page says when it has nothing to list.
class DeckEmpty extends StatelessWidget {
  const DeckEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.sub,
    this.top = 96,
  });

  final IconData icon;
  final String title;
  final String? sub;
  final double top;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(24, top, 24, 24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: d.sunk, shape: BoxShape.circle),
            child: Icon(icon, size: 28, color: d.muted),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: DeckText.strong(d).copyWith(fontSize: 17),
          ),
          if (sub != null) ...[
            const SizedBox(height: 6),
            Text(
              sub!,
              textAlign: TextAlign.center,
              style: DeckText.small(d).copyWith(fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }
}

/// A round-cornered tile holding an icon or a letter, tinted by [hue].
class HueTile extends StatelessWidget {
  const HueTile({
    super.key,
    required this.hue,
    this.icon,
    this.letter,
    this.size = 44,
  });

  final Color hue;
  final IconData? icon;
  final String? letter;
  final double size;

  /// A steady colour for a name, from the app's small set.
  static Color of(String name, bool dark) {
    const light = [
      Color(0xFF4F46E5),
      Color(0xFF0891B2),
      Color(0xFFD97706),
      Color(0xFFDB2777),
      Color(0xFF15803D),
      Color(0xFF7C3AED),
    ];
    const lifted = [
      Color(0xFFA5B4FC),
      Color(0xFF22D3EE),
      Color(0xFFFDE68A),
      Color(0xFFF472B6),
      Color(0xFF86EFAC),
      Color(0xFFC4B5FD),
    ];
    var sum = 0;
    for (final c in name.runes) {
      sum = (sum * 31 + c) & 0xFFFF;
    }
    return (dark ? lifted : light)[sum % light.length];
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: hue.withValues(alpha: d.isDark ? .2 : .1),
        borderRadius: BorderRadius.circular(size * .3),
      ),
      child: icon != null
          ? Icon(icon, size: size * .48, color: hue)
          : Text(
              letter ?? '',
              style: TextStyle(
                fontSize: size * .4,
                height: 1,
                fontWeight: FontWeight.w600,
                color: hue,
              ),
            ),
    );
  }
}

/// Asks before something that cannot be taken back. True means go ahead.
Future<bool> deckConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final ok = await deckSheet<bool>(
    context,
    title: title,
    (context) => SheetText(message),
    footer: (context) => SheetActions(
      secondary: DeckButton(
        label: S.of(context).cancel,
        kind: DeckButtonKind.quiet,
        onPressed: () => Navigator.pop(context, false),
      ),
      primary: DeckButton(
        label: action,
        kind: DeckButtonKind.danger,
        onPressed: () => Navigator.pop(context, true),
      ),
    ),
  );
  return ok == true;
}
