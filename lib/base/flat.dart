// Rows that lie straight on the page: no card under them, a hairline
// between them, and a press that washes the whole width of the screen.
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

/// The type the flat lists share, so tables, records and files read as
/// one family.
class FlatText {
  FlatText._();

  static TextStyle title(Deck d) => DeckText.strong(
    d,
  ).copyWith(fontSize: 16, height: 1.3, letterSpacing: -.2);

  /// The quiet second line; figures keep one width so sizes, counts and
  /// dates line up down the list.
  static TextStyle sub(Deck d) => DeckText.small(d).copyWith(
    fontSize: 13,
    height: 1.4,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// One flat row. [child] is what the tap covers; [action] sits after it
/// with a tap of its own (a "more" button), so pressing it does not
/// light the row.
class FlatRow extends StatefulWidget {
  const FlatRow({
    super.key,
    required this.child,
    this.leading,
    this.trailing,
    this.action,
    this.onTap,
    this.rule = true,
    this.top = false,
    this.label,
  });

  /// The page margin the press runs out through, to the screen's edge.
  static const bleed = 20.0;

  /// A leading tile and the space after it: where the text, and so the
  /// rule between rows, begins.
  static const tile = 44.0;
  static const lead = 14.0;

  final Widget child;
  final Widget? leading;
  final Widget? trailing;
  final Widget? action;
  final VoidCallback? onTap;

  /// The hairline over the row; off for the first of a group.
  final bool rule;

  /// Leading and trailing keep to the first line instead of the middle,
  /// for rows whose text may run to several lines.
  final bool top;
  final String? label;

  @override
  State<FlatRow> createState() => _FlatRowState();
}

class _FlatRowState extends State<FlatRow> {
  bool _down = false;

  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final w = widget;
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: ConstrainedBox(
        // With the padding, never under a 44pt target.
        constraints: const BoxConstraints(minHeight: FlatRow.tile),
        child: Row(
          crossAxisAlignment: w.top
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            if (w.leading != null) ...[
              w.leading!,
              const SizedBox(width: FlatRow.lead),
            ],
            Expanded(child: w.child),
            if (w.trailing != null) ...[const SizedBox(width: 12), w.trailing!],
          ],
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The press: past the margins, so it reads as the row and not
        // as a box inside the page.
        Positioned(
          left: -FlatRow.bleed,
          right: -FlatRow.bleed,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _down ? 1 : 0,
              duration: Duration(milliseconds: _down ? 40 : 220),
              // A veil of ink rather than a fill, so it also sits well
              // on a tab's tinted ground.
              child: ColoredBox(
                color: d.ink.withValues(alpha: d.isDark ? .07 : .045),
              ),
            ),
          ),
        ),
        if (w.rule)
          Positioned(
            top: 0,
            // Under the text, not under the tile.
            left: w.leading == null ? 0 : FlatRow.tile + FlatRow.lead,
            right: 0,
            // Ink thinned to the weight of the faint line, not the faint
            // colour itself: that one vanishes on a tab's tinted ground.
            child: Container(
              height: 1,
              color: d.ink.withValues(alpha: d.isDark ? .12 : .08),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: w.onTap != null,
                label: w.label,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: w.onTap,
                  onTapDown: (_) => _set(true),
                  onTapUp: (_) => _set(false),
                  onTapCancel: () => _set(false),
                  child: body,
                ),
              ),
            ),
            ?w.action,
          ],
        ),
      ],
    );
  }
}

/// The light arrow that ends a row leading somewhere.
class FlatChevron extends StatelessWidget {
  const FlatChevron({super.key});

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    // Nudged out by the glyph's own side bearing, so its point ends on
    // the page margin where the rules end.
    return Transform.translate(
      offset: const Offset(4, 0),
      child: Icon(
        Iconsax.arrow_right_3_outline,
        size: 16,
        color: d.muted.withValues(alpha: .6),
      ),
    );
  }
}
