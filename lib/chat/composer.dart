// Where the next question is typed: one field that grows with what is
// written, Send (or Stop) at its end, and to its left the button that
// opens how it is to be answered. A way of answering that is on shows
// as a chip in the field, so it is never out of sight.
import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

String _modeName(ChatMode m, S s) => switch (m) {
  ChatMode.reasoning => s.aiReasoning,
  ChatMode.deepDive => s.aiDeepDive,
  ChatMode.genius => s.aiGenius,
};

class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.box,
    required this.focus,
    required this.working,
    required this.ready,
    required this.modes,
    required this.onFlip,
    required this.onOptions,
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
  final VoidCallback onOptions;
  final VoidCallback onSend;
  final VoidCallback onStop;

  /// One line of the field, and the buttons that stand beside it.
  static const _line = 52.0;
  static const _button = 40.0;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final on = [
      for (final m in ChatMode.values)
        if (modes.has(m)) m,
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Level with the field's one line, however tall it grows.
        Padding(
          padding: const EdgeInsets.only(bottom: (_line - 44) / 2),
          child: RoundAction(
            label: s.aiOptions,
            onPressed: onOptions,
            child: Icon(Iconsax.setting_4_outline, size: 20, color: d.ink),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: d.card,
              borderRadius: BorderRadius.circular(_line / 2),
              border: Border.all(color: d.faint),
              boxShadow: d.lift,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (on.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(11, 7, 11, 0),
                    child: Wrap(
                      spacing: 6,
                      children: [
                        for (final m in on)
                          _ModeChip(mode: m, onRemove: () => onFlip(m)),
                      ],
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Padding(
                        // With the chips over it the text sits closer
                        // to them than to the field's own edge.
                        padding: EdgeInsets.fromLTRB(
                          18,
                          on.isEmpty ? 15 : 5,
                          8,
                          15,
                        ),
                        child: DeckField(
                          controller: box,
                          focusNode: focus,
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
                      padding: const EdgeInsets.only(
                        right: (_line - _button) / 2,
                        bottom: (_line - _button) / 2,
                      ),
                      child: working
                          ? RoundAction(
                              label: s.stop,
                              filled: true,
                              size: _button,
                              // In the dark the slab is the card's own
                              // colour, so the disc is drawn in the ink.
                              color: d.isDark ? d.ink : d.slab,
                              onPressed: onStop,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: d.isDark
                                      ? d.ground
                                      : const Color(0xFFFFFFFF),
                                  borderRadius: BorderRadius.circular(3.5),
                                ),
                              ),
                            )
                          // Only this button cares whether anything is
                          // typed.
                          : ValueListenableBuilder(
                              valueListenable: box,
                              builder: (context, typed, _) => RoundAction(
                                label: s.send,
                                filled: true,
                                size: _button,
                                onPressed: ready && typed.text.trim().isNotEmpty
                                    ? onSend
                                    : null,
                                child: Icon(
                                  Iconsax.arrow_up_3_outline,
                                  size: 20,
                                  color: d.onAccent,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A way of answering that is on, in the field. A tap takes it off.
/// Genius is the costly one, so it is the warm one.
class _ModeChip extends StatelessWidget {
  const _ModeChip({required this.mode, required this.onRemove});

  final ChatMode mode;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final warm = mode == ChatMode.genius;
    final ink = warm ? d.onWarmSoft : d.onAccentSoft;
    final name = _modeName(mode, s);
    return Semantics(
      button: true,
      label: s.aiModeOff(name),
      excludeSemantics: true,
      child: Tap(
        onTap: () {
          HapticFeedback.selectionClick();
          onRemove();
        },
        // A finger gets more than the pill that is drawn.
        child: Container(
          height: 38,
          color: const Color(0x00000000),
          // No wider than the pill: the next chip stands beside it.
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 28,
              padding: const EdgeInsets.only(left: 11, right: 9),
              decoration: BoxDecoration(
                color: warm ? d.warmSoft : d.accentSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (warm) ...[
                    Icon(Iconsax.lamp_charge_bold, size: 13, color: ink),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    name,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  const SizedBox(width: 7),
                  MarkIcon(Mark.cross, color: ink, size: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The three ways of answering, each with its switch. [onFlip] presses
/// one and gives back how they all stand after, so the sheet shows
/// Reasoning go off as Analyst Mode goes on.
Future<void> chatOptions(
  BuildContext context, {
  required ChatModes modes,
  required ChatModes Function(ChatMode) onFlip,
}) => deckSheet<void>(context, (context) => _Options(modes, onFlip));

class _Options extends StatefulWidget {
  const _Options(this.modes, this.onFlip);

  final ChatModes modes;
  final ChatModes Function(ChatMode) onFlip;

  @override
  State<_Options> createState() => _OptionsState();
}

class _OptionsState extends State<_Options> {
  late ChatModes _modes = widget.modes;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    Widget row(ChatMode m, String sub) => _ModeRow(
      title: _modeName(m, s),
      sub: sub,
      on: _modes.has(m),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _modes = widget.onFlip(m));
      },
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Text(
            s.aiOptions,
            style: DeckText.title(d).copyWith(fontSize: 20),
          ),
        ),
        row(ChatMode.reasoning, s.aiReasoningSub),
        row(ChatMode.deepDive, s.aiDeepDiveSub),
        // Apart from the two that exclude each other: it goes with
        // either, and it is the one that costs.
        Container(
          height: 1,
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: d.faint,
        ),
        row(ChatMode.genius, s.aiGeniusSub),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _ModeRow extends StatelessWidget {
  const _ModeRow({
    required this.title,
    required this.sub,
    required this.on,
    required this.onTap,
  });

  final String title;
  final String sub;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      toggled: on,
      child: Tap(
        onTap: onTap,
        child: Container(
          // The whole row is the switch, not only its thumb.
          color: const Color(0x00000000),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: DeckText.body(
                        d,
                      ).copyWith(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(sub, style: DeckText.small(d)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              // Drawn only: the row takes the tap.
              IgnorePointer(
                child: DeckSwitch(value: on, onChanged: (_) {}),
              ),
            ],
          ),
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
