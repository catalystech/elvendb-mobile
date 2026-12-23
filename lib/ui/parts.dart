// The few building blocks every page shares.
import 'package:elvendb_mobile/apps/shared/person_name.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A white card with the app's large corners.
class DeckCard extends StatelessWidget {
  const DeckCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 28,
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

enum DeckButtonKind { primary, quiet, ink }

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
    };
    final off = onPressed == null || busy;
    return Semantics(
      button: true,
      enabled: !off,
      child: Material(
        color: bg.withValues(alpha: onPressed == null ? .45 : 1),
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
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
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: fg,
                      ),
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
      child: Material(
        color: d.card,
        shape: CircleBorder(side: BorderSide(color: d.faint)),
        child: InkWell(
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

/// A person's initials on a disc.
class PersonDisc extends StatelessWidget {
  const PersonDisc({super.key, required this.name, this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: d.ink, shape: BoxShape.circle),
      child: Text(
        PersonName.initials(name),
        style: TextStyle(
          fontSize: size * .36,
          fontWeight: FontWeight.w700,
          color: d.ground,
          height: 1,
        ),
      ),
    );
  }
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
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: TextStyle(color: d.ground, fontWeight: FontWeight.w600),
        ),
        backgroundColor: d.ink,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 100),
        duration: const Duration(seconds: 3),
      ),
    );
}
