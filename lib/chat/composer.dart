// Where the next question is typed: one card. The words go in its top
// part; along its foot runs a slim row with how the question is to be
// answered at the left (the style, picked from a small menu that rises
// from its pill, and Genius, a pill of its own) and Send or Stop at the
// right.
import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// The one choice the two switches that exclude each other come to.
enum AnswerStyle {
  standard,
  reasoning,
  analyst;

  static AnswerStyle of(ChatModes m) => m.deepDive
      ? analyst
      : m.reasoning
      ? reasoning
      : standard;

  /// The switch to press to get here from [m]; none when already here.
  ChatMode? flipFrom(ChatModes m) {
    if (of(m) == this) return null;
    return switch (this) {
      // Whichever is on is pressed off.
      standard => m.deepDive ? ChatMode.deepDive : ChatMode.reasoning,
      reasoning => ChatMode.reasoning,
      analyst => ChatMode.deepDive,
    };
  }

  String name(S s) => switch (this) {
    standard => s.aiStandard,
    reasoning => s.aiReasoning,
    analyst => s.aiDeepDive,
  };

  String sub(S s) => switch (this) {
    standard => s.aiStandardSub,
    reasoning => s.aiReasoningSub,
    analyst => s.aiDeepDiveSub,
  };

  IconData get icon => switch (this) {
    standard => Iconsax.flash_1_outline,
    reasoning => Iconsax.routing_2_outline,
    analyst => Iconsax.chart_21_outline,
  };
}

class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.box,
    required this.focus,
    required this.working,
    required this.ready,
    required this.modes,
    required this.onFlip,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController box;
  final FocusNode focus;
  final bool working;

  /// Send is on as soon as something is typed.
  final bool ready;
  final ChatModes modes;
  final ValueChanged<ChatMode> onFlip;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer>
    with SingleTickerProviderStateMixin {
  /// The row along the card's foot: as tall as a finger needs, though
  /// what is drawn in it is smaller.
  static const _row = 44.0;
  static const _pill = 32.0;
  static const _send = 36.0;

  /// From the card's edge to the pills, and so to the words above them.
  static const _inset = 10.0;

  /// Around a pill, to make the finger's share of the row.
  static const _reach = 4.0;

  static const _label = TextStyle(
    fontSize: 13.5,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: -.1,
  );

  final _anchor = LayerLink();
  final _pillKey = GlobalKey();
  final _menu = OverlayPortalController();
  late final _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    reverseDuration: const Duration(milliseconds: 120),
  );
  bool _open = false;

  /// Where the menu may go, measured as it opens.
  Size _menuRoom = Size.zero;

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    HapticFeedback.selectionClick();
    _open ? _closeMenu() : _openMenu();
  }

  void _openMenu() {
    final box = _pillKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final media = MediaQuery.of(context);
    final at = box.localToGlobal(Offset.zero);
    _menuRoom = Size(
      // No wider than reads well, and never off the far edge.
      (media.size.width - at.dx - 16).clamp(180.0, 272.0),
      // Short of room above, the menu scrolls rather than leave the
      // screen.
      (at.dy - media.padding.top - 20).clamp(96.0, 480.0),
    );
    setState(() => _open = true);
    _menu.show();
    _rise.forward(from: 0);
  }

  Future<void> _closeMenu() async {
    if (!_open) return;
    setState(() => _open = false);
    await _rise.reverse();
    // Opened again while it was closing.
    if (mounted && !_open) _menu.hide();
  }

  void _pick(AnswerStyle style) {
    HapticFeedback.selectionClick();
    final flip = style.flipFrom(widget.modes);
    if (flip != null) widget.onFlip(flip);
    _closeMenu();
  }

  double _wide(BuildContext context, String text) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(_label),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final w = p.width;
    p.dispose();
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final modes = widget.modes;
    final style = AnswerStyle.of(modes);

    return PopScope(
      // Back puts the menu away before anything else.
      canPop: !_open,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _closeMenu();
      },
      child: Container(
        decoration: BoxDecoration(
          color: d.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: d.faint),
          boxShadow: d.lift,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The card's whole top part is the field to a finger.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.focus.requestFocus,
              child: Padding(
                // The words begin where the first pill's own do.
                padding: const EdgeInsets.fromLTRB(
                  _inset + 14,
                  15,
                  _inset + 8,
                  5,
                ),
                child: DeckField(
                  controller: widget.box,
                  focusNode: widget.focus,
                  hint: s.aiAsk,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 4000,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  style: const TextStyle(fontSize: 16, height: 1.35),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                _inset - _reach,
                0,
                _reach,
                _reach,
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  // What the row would take with everything said. Too
                  // tight, Genius keeps only its lamp; tighter still,
                  // the picker gives up its icon. It never wraps and
                  // Send is never squeezed.
                  final name = _wide(context, style.name(s));
                  final genius = _wide(context, s.aiGeniusShort);
                  const fixed = _reach * 4 + 6 + _row;
                  final full =
                      _StylePill.width(name, icon: true) +
                      _GeniusPill.width(genius);
                  final lampOnly =
                      _StylePill.width(name, icon: true) +
                      _GeniusPill.width(null);
                  final room = box.maxWidth - fixed;
                  final wordy = full <= room;
                  final icon = wordy || lampOnly <= room;
                  return SizedBox(
                    height: _row,
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: OverlayPortal(
                                  controller: _menu,
                                  overlayChildBuilder: (_) =>
                                      _overlay(d, s, style),
                                  child: _Reach(
                                    semantics: s.aiStyle,
                                    value: style.name(s),
                                    expanded: _open,
                                    onTap: _toggleMenu,
                                    child: CompositedTransformTarget(
                                      link: _anchor,
                                      child: _StylePill(
                                        key: _pillKey,
                                        style: style,
                                        label: _label,
                                        icon: icon,
                                        open: _open,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              _Reach(
                                semantics: s.aiGenius,
                                toggled: modes.genius,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  widget.onFlip(ChatMode.genius);
                                },
                                child: _GeniusPill(
                                  on: modes.genius,
                                  label: _label,
                                  wordy: wordy,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _sendOrStop(d, s),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sendOrStop(Deck d, S s) {
    if (widget.working) {
      return _Disc(
        label: s.stop,
        // In the dark the slab is the card's own colour, so the disc
        // is drawn in the ink.
        color: d.isDark ? d.ink : d.slab,
        onPressed: widget.onStop,
        child: Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: d.isDark ? d.ground : const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
    }
    // Only this button cares whether anything is typed.
    return ValueListenableBuilder(
      valueListenable: widget.box,
      builder: (context, typed, _) => _Disc(
        label: s.send,
        color: d.accent,
        onPressed: widget.ready && typed.text.trim().isNotEmpty
            ? widget.onSend
            : null,
        child: Icon(Iconsax.arrow_up_3_outline, size: 19, color: d.onAccent),
      ),
    );
  }

  /// The menu, over a soft veil that a tap anywhere lifts. It follows
  /// the pill, so it stays with the card as the keyboard comes and goes.
  Widget _overlay(Deck d, S s, AnswerStyle style) {
    final ease = CurvedAnimation(
      parent: _rise,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeIn,
    );
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _closeMenu,
            child: FadeTransition(
              opacity: ease,
              child: ColoredBox(
                color: d.isDark
                    ? const Color(0x59000000)
                    : const Color(0x1F0F172A),
              ),
            ),
          ),
        ),
        CompositedTransformFollower(
          link: _anchor,
          showWhenUnlinked: false,
          targetAnchor: Alignment.topLeft,
          followerAnchor: Alignment.bottomLeft,
          offset: const Offset(0, -10),
          child: FadeTransition(
            opacity: ease,
            child: ScaleTransition(
              scale: Tween(begin: .94, end: 1.0).animate(ease),
              alignment: Alignment.bottomLeft,
              child: _StyleMenu(room: _menuRoom, current: style, onPick: _pick),
            ),
          ),
        ),
      ],
    );
  }
}

/// A finger's share of the toolbar around something drawn smaller.
class _Reach extends StatelessWidget {
  const _Reach({
    required this.semantics,
    required this.onTap,
    required this.child,
    this.value,
    this.toggled,
    this.expanded,
  });

  final String semantics;
  final String? value;
  final bool? toggled;
  final bool? expanded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semantics,
    value: value,
    toggled: toggled,
    expanded: expanded,
    excludeSemantics: true,
    child: Tap(
      onTap: onTap,
      child: Container(
        height: _ComposerState._row,
        constraints: const BoxConstraints(minWidth: _ComposerState._row),
        color: const Color(0x00000000),
        padding: const EdgeInsets.symmetric(horizontal: _ComposerState._reach),
        // No wider than what is drawn: the next thing stands beside it.
        child: Center(widthFactor: 1, child: child),
      ),
    ),
  );
}

/// Which style is on, and the way to the others. At rest it is an
/// outline; a style other than the everyday one fills it.
class _StylePill extends StatelessWidget {
  const _StylePill({
    super.key,
    required this.style,
    required this.label,
    required this.icon,
    required this.open,
  });

  final AnswerStyle style;
  final TextStyle label;
  final bool icon;
  final bool open;

  static const _left = 11.0;
  static const _right = 8.0;
  static const _icon = 15.0;
  static const _chevron = 13.0;

  static double width(double text, {required bool icon}) =>
      _left + (icon ? _icon + 6 : 2) + text + 3 + _chevron + _right;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final picked = style != AnswerStyle.standard;
    final ink = picked ? d.onAccentSoft : d.ink;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: _ComposerState._pill,
      decoration: BoxDecoration(
        color: picked ? d.accentSoft : d.card,
        borderRadius: BorderRadius.circular(_ComposerState._pill / 2),
        border: Border.all(color: picked ? d.accentSoft : d.faint),
      ),
      // Only the colours ease; the shape is what it is at once.
      child: Padding(
        padding: EdgeInsets.only(left: icon ? _left : _left + 2, right: _right),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon) ...[
              Icon(style.icon, size: _icon, color: picked ? ink : d.muted),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                style.name(s),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: label.copyWith(color: ink),
              ),
            ),
            const SizedBox(width: 3),
            AnimatedRotation(
              turns: open ? .5 : 0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: Icon(
                Iconsax.arrow_down_1_outline,
                size: _chevron,
                color: picked ? ink : d.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Genius, on or off. It is the costly one, so on it is the warm one.
class _GeniusPill extends StatelessWidget {
  const _GeniusPill({
    required this.on,
    required this.label,
    required this.wordy,
  });

  final bool on;
  final TextStyle label;

  /// With no room for the word the lamp stands alone.
  final bool wordy;

  static const _left = 10.0;
  static const _right = 12.0;
  static const _icon = 15.0;

  static double width(double? text) => text == null
      ? _ComposerState._pill + 4
      : _left + _icon + 5 + text + _right;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final ink = on ? d.onWarmSoft : d.muted;
    final lamp = Icon(
      on ? Iconsax.lamp_charge_bold : Iconsax.lamp_charge_outline,
      size: _icon,
      color: ink,
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: _ComposerState._pill,
      decoration: BoxDecoration(
        color: on ? d.warmSoft : d.card,
        borderRadius: BorderRadius.circular(_ComposerState._pill / 2),
        border: Border.all(color: on ? d.warmSoft : d.faint),
      ),
      child: wordy
          ? Padding(
              padding: const EdgeInsets.only(left: _left, right: _right),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  lamp,
                  const SizedBox(width: 5),
                  Text(
                    s.aiGeniusShort,
                    maxLines: 1,
                    softWrap: false,
                    style: label.copyWith(color: on ? ink : d.ink),
                  ),
                ],
              ),
            )
          : SizedBox(width: _ComposerState._pill - 2, child: lamp),
    );
  }
}

/// Send, or Stop: a disc a little smaller than the finger's share of
/// the row it is centred in.
class _Disc extends StatelessWidget {
  const _Disc({
    required this.label,
    required this.color,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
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
      child: Container(
        width: _ComposerState._row,
        height: _ComposerState._row,
        color: const Color(0x00000000),
        alignment: Alignment.center,
        child: Opacity(
          opacity: onPressed == null ? .4 : 1,
          child: Container(
            width: _ComposerState._send,
            height: _ComposerState._send,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// The styles to pick from: each with a line on what it does, and a
/// tick on the one that is on.
class _StyleMenu extends StatelessWidget {
  const _StyleMenu({
    required this.room,
    required this.current,
    required this.onPick,
  });

  final Size room;
  final AnswerStyle current;
  final ValueChanged<AnswerStyle> onPick;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Container(
      width: room.width,
      constraints: BoxConstraints(maxHeight: room.height),
      decoration: BoxDecoration(
        color: d.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: d.faint),
        boxShadow: const [
          BoxShadow(
            color: Color(0x240F172A),
            blurRadius: 36,
            offset: Offset(0, 14),
          ),
          BoxShadow(
            color: Color(0x0F0F172A),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final style in AnswerStyle.values)
              Semantics(
                button: true,
                selected: style == current,
                child: Tap(
                  onTap: () => onPick(style),
                  child: Container(
                    color: const Color(0x00000000),
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
                    child: Row(
                      children: [
                        Icon(
                          style.icon,
                          size: 19,
                          color: style == current ? d.accent : d.muted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(style.name(s), style: DeckText.strong(d)),
                              const SizedBox(height: 1),
                              Text(
                                style.sub(s),
                                style: DeckText.small(
                                  d,
                                ).copyWith(fontSize: 12.5, height: 1.3),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 16,
                          child: style == current
                              ? MarkIcon(Mark.check, color: d.accent, size: 14)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What Genius costs, said while it is on until it is closed.
class GeniusNotice extends StatelessWidget {
  const GeniusNotice({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        color: d.warmSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Iconsax.lamp_charge_bold, size: 17, color: d.onWarmSoft),
          const SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                s.aiGeniusNotice,
                style: DeckText.small(
                  d,
                ).copyWith(fontSize: 13, height: 1.35, color: d.onWarmSoft),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: s.close,
            child: Tap(
              onTap: onClose,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Iconsax.close_circle_outline,
                  size: 19,
                  color: d.onWarmSoft,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
