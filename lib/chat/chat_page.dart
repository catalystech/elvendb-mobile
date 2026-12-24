// One conversation with ElvenAI: what was asked, the answers as they
// are written, and the box to ask the next thing.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/chat/chat_parts.dart';
import 'package:elvendb/chat/chats_page.dart';
import 'package:elvendb/chat/markdown.dart';
import 'package:elvendb/chat/markdown_view.dart';
import 'package:elvendb/chat/modes.dart';
import 'package:elvendb/chat/reply.dart';
import 'package:elvendb/chat/store.dart';
import 'package:elvendb/chat/talk.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher_string.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.store,
    required this.conversation,
    this.focus = false,
  });

  final ChatStore store;
  final Conversation conversation;

  /// Opens with the keyboard up: a new conversation.
  final bool focus;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final Talk _talk = Talk(widget.store, widget.conversation);
  final _box = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  /// The page follows the reply down while the person is at its foot.
  bool _stick = true;
  bool _first = true;

  /// How the next question is asked. Reasoning and Deep dive are as
  /// they were left on this phone; Genius starts off on every visit.
  ChatModes _modes = ChatModes.remembered(Core.instance.prefs);

  /// The Genius cost notice was closed; it stays closed for the visit.
  bool _geniusTold = false;

  @override
  void initState() {
    super.initState();
    _talk.addListener(_changed);
    _talk.writing.addListener(_grew);
    ChatUsage.changed.addListener(_changed);
    _scroll.addListener(() {
      if (_scroll.hasClients) _stick = _scroll.position.extentAfter < 72;
    });
    _talk.open().then((_) {
      if (mounted && widget.focus && ChatUsage.canChat) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _talk.removeListener(_changed);
    _talk.writing.removeListener(_grew);
    ChatUsage.changed.removeListener(_changed);
    _talk.dispose();
    _box.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    if (_stick) _toFoot();
  }

  // The reply being written redraws itself; the page only keeps up.
  void _grew() {
    if (mounted && _stick) _toFoot();
  }

  // Messages are built as they come into view, so the page's length is
  // a guess until its foot is on screen: a few steps may be needed.
  void _toFoot([int more = 5]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final at = _scroll.position;
      if (at.extentAfter <= 0) return;
      _scroll.jumpTo(at.maxScrollExtent);
      if (more > 0) _toFoot(more - 1);
    });
  }

  void _send(String text) {
    if (text.trim().isEmpty || _talk.working || !ChatUsage.canChat) return;
    HapticFeedback.lightImpact();
    _box.clear();
    _stick = true;
    _talk.send(text, modes: _modes);
  }

  void _flip(ChatMode m) {
    setState(() => _modes = _modes.flip(m));
    if (m != ChatMode.genius) _modes.remember(Core.instance.prefs);
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) deckToast(context, S.of(context).copied);
  }

  Future<void> _link(String url) async {
    // Web pages only, whatever the reply says.
    if (!Md.web(url)) return;
    var ok = false;
    try {
      ok = await launchUrlString(url, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) deckToast(context, S.of(context).aiLinkFailed);
  }

  Future<void> _more() async {
    final s = S.of(context);
    final c = widget.conversation;
    final what = await chatActions(context);
    if (!mounted) return;
    if (what == 'rename') {
      final name = (await askChatName(context, c.title))?.trim();
      if (name == null || name.isEmpty || name == c.title) return;
      await widget.store.rename(c, name, DateTime.now());
      if (mounted) setState(() {});
    } else if (what == 'delete') {
      final go = await deckConfirm(
        context,
        title: s.aiDeleteTitle,
        message: s.aiDeleteAsk,
        action: s.delete,
      );
      if (!go || !mounted) return;
      // The reply being written is stopped on the server too.
      _talk.stop();
      await ChatBook.delete(widget.store, c);
      if (!mounted) return;
      deckToast(context, s.deleted);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final c = widget.conversation;
    final all = _talk.messages;
    final can = ChatUsage.canChat;
    final working = _talk.working;

    Widget body;
    if (all == null) {
      body = const Align(
        alignment: Alignment.topCenter,
        child: Shimmer(child: BoneTalk()),
      );
    } else if (all.isEmpty) {
      body = _Welcome(onAsk: can ? _send : null);
    } else {
      if (_first) {
        _first = false;
        _toFoot();
      }
      final wide = MediaQuery.sizeOf(context).width;
      Widget reply(ChatMessage m, bool last) => _Reply(
        view: _talk.view(m),
        retry: last && _talk.canRetry && can ? _talk.retry : null,
        onLink: _link,
        onCopy: () => _copy(m.text),
        // The filled thumb is the answer; nothing else is said.
        onRate: (r) => _talk.rate(m, r),
      );
      // Only what is on screen is built, and of that only the reply
      // being written is drawn again as it grows.
      body = ListView.builder(
        controller: _scroll,
        // Pulling the conversation puts the keyboard away.
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: 18, bottom: 24),
        itemCount: all.length,
        itemBuilder: (context, i) {
          final m = all[i];
          final last = i == all.length - 1;
          return Padding(
            key: ValueKey(m.id),
            padding: EdgeInsets.only(top: i == 0 ? 0 : (m.mine ? 26 : 18)),
            child: m.mine
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _edge),
                    child: _Mine(
                      text: m.text,
                      width: wide * .8,
                      onCopy: () => _copy(m.text),
                    ),
                  )
                : m.id == _talk.liveId
                ? ListenableBuilder(
                    listenable: _talk.writing,
                    builder: (context, _) => reply(m, last),
                  )
                : reply(m, last),
          );
        },
      );
    }

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              title: c.title.isEmpty ? s.aiNewChat : c.title,
              actions: [
                if (all != null && all.isNotEmpty)
                  RoundButton(
                    icon: Iconsax.more_outline,
                    label: s.edit,
                    onPressed: _more,
                  ),
              ],
            ),
            Expanded(
              // What was read fades in where the bones were.
              child: Arrive(key: ValueKey(all == null), child: body),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // With nothing to be asked, the reason stands where
                    // the box would. A reply still being written keeps
                    // its Stop.
                    if (!can && !working)
                      const UsageNotice()
                    else ...[
                      // The one notice above the box. With nothing to
                      // be asked the reason above takes its place, and
                      // what asking costs stays in the line below.
                      if (can && _modes.genius && !_geniusTold) ...[
                        _GeniusNotice(
                          onClose: () => setState(() => _geniusTold = true),
                        ),
                        const SizedBox(height: 8),
                      ],
                      _Composer(
                        box: _box,
                        focus: _focus,
                        enabled: can,
                        working: working,
                        ready: can && all != null,
                        modes: _modes,
                        onFlip: can ? _flip : null,
                        onSend: () => _send(_box.text),
                        onStop: _talk.stop,
                      ),
                      const SizedBox(height: 8),
                      // Once asking costs, that is the line worth the
                      // room under the box.
                      Text(
                        ChatUsage.billed ? ChatWords.billed(s) : s.aiDisclaimer,
                        textAlign: TextAlign.center,
                        style: DeckText.small(
                          d,
                        ).copyWith(fontSize: 11.5, height: 1.3),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How far a conversation's words stand in from the page's sides.
const _edge = 20.0;

/// The box a question is typed in. Under it, how it is to be answered
/// and Send; while a reply is being written the button stops it instead.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.box,
    required this.focus,
    required this.enabled,
    required this.working,
    required this.ready,
    required this.modes,
    required this.onFlip,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController box;
  final FocusNode focus;
  final bool enabled;
  final bool working;

  /// Send is on as soon as something is typed.
  final bool ready;
  final ChatModes modes;

  /// Null when nothing can be asked.
  final ValueChanged<ChatMode>? onFlip;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    void Function()? flip(ChatMode m) =>
        onFlip == null ? null : () => onFlip!(m);
    return Container(
      decoration: BoxDecoration(
        color: d.card,
        borderRadius: BorderRadius.circular(27),
        border: Border.all(color: d.faint),
        boxShadow: d.lift,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 13, 18, 3),
            child: IgnorePointer(
              ignoring: !enabled,
              child: Opacity(
                opacity: enabled ? 1 : .5,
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
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 5, 5),
            child: Row(
              children: [
                // The switches give way before Send does: with large
                // type they slide under a finger.
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _ModeChip(
                          label: s.aiReasoning,
                          on: modes.reasoning,
                          onTap: flip(ChatMode.reasoning),
                        ),
                        const SizedBox(width: 6),
                        _ModeChip(
                          label: s.aiDeepDive,
                          on: modes.deepDive,
                          onTap: flip(ChatMode.deepDive),
                        ),
                        const SizedBox(width: 2),
                        _GeniusSwitch(
                          label: s.aiGenius,
                          on: modes.genius,
                          onTap: flip(ChatMode.genius),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (working)
                  RoundAction(
                    label: s.stop,
                    filled: true,
                    // In the dark the slab is the card's own colour, so
                    // the disc is drawn in the ink there.
                    color: d.isDark ? d.ink : d.slab,
                    onPressed: onStop,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: d.isDark ? d.ground : const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(3.5),
                      ),
                    ),
                  )
                else
                  // Only this button cares whether anything is typed.
                  ValueListenableBuilder(
                    valueListenable: box,
                    builder: (context, typed, _) => RoundAction(
                      label: s.send,
                      filled: true,
                      onPressed: ready && typed.text.trim().isNotEmpty
                          ? onSend
                          : null,
                      child: Icon(
                        Iconsax.arrow_up_3_outline,
                        size: 21,
                        color: d.onAccent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One way of answering, named: filled when it is on. A finger gets the
/// full 44 points; the pill drawn inside is smaller.
class _ModeChip extends StatelessWidget {
  const _ModeChip({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      toggled: on,
      enabled: onTap != null,
      child: Tap(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: SizedBox(
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? d.accentSoft : d.card,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: on ? d.accentSoft : d.faint),
              ),
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.2,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                  color: on ? d.onAccentSoft : d.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Genius: the costly switch, so it is drawn apart from the other two,
/// and warm when it is on.
class _GeniusSwitch extends StatelessWidget {
  const _GeniusSwitch({
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: label,
      toggled: on,
      enabled: onTap != null,
      child: Tap(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: on ? d.warmSoft : d.card,
                shape: BoxShape.circle,
                border: Border.all(color: on ? d.warmSoft : d.faint),
              ),
              child: Icon(
                on ? Iconsax.lamp_charge_bold : Iconsax.lamp_charge_outline,
                size: 18,
                color: on ? d.onWarmSoft : d.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What Genius costs, said while it is on until it is closed.
class _GeniusNotice extends StatelessWidget {
  const _GeniusNotice({required this.onClose});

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

/// A conversation with nothing in it yet: a greeting, and a few things
/// worth asking that send at a tap. They are left out when nothing can
/// be asked.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.onAsk});

  final ValueChanged<String>? onAsk;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: d.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Iconsax.magic_star_bold, size: 26, color: d.accent),
          ),
        ),
        const SizedBox(height: 20),
        Semantics(
          header: true,
          child: Text(s.aiGreeting, style: DeckText.headline(d)),
        ),
        const SizedBox(height: 10),
        Text(s.aiGreetingSub, style: DeckText.body(d).copyWith(color: d.muted)),
        const SizedBox(height: 26),
        for (final q in [
          if (onAsk != null) ...[
            s.aiSuggestion1,
            s.aiSuggestion2,
            s.aiSuggestion3,
            s.aiSuggestion4,
          ],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              button: true,
              child: Tap(
                onTap: () => onAsk!(q),
                child: Tray(
                  radius: 18,
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          q,
                          style: DeckText.body(
                            d,
                          ).copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(
                        Iconsax.arrow_right_3_outline,
                        size: 18,
                        color: d.muted,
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

/// The person's own words, on the ink, to the right.
class _Mine extends StatelessWidget {
  const _Mine({required this.text, required this.width, required this.onCopy});

  final String text;
  final double width;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        onLongPress: onCopy,
        child: Container(
          constraints: BoxConstraints(maxWidth: width),
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
          decoration: BoxDecoration(
            color: d.slab,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(6),
            ),
            border: d.isDark ? Border.all(color: d.faint) : null,
          ),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15.5,
              height: 1.45,
              color: Color(0xFFFFFFFF),
            ),
          ),
        ),
      ),
    );
  }
}

/// One reply, straight on the page: the line saying what is being done,
/// the answer, what it rests on, and what can be done with it.
class _Reply extends StatelessWidget {
  const _Reply({
    required this.view,
    required this.retry,
    required this.onLink,
    required this.onCopy,
    required this.onRate,
  });

  final ReplyView view;

  /// Set when this reply may be asked for again.
  final VoidCallback? retry;
  final ValueChanged<String> onLink;
  final VoidCallback onCopy;
  final ValueChanged<String> onRate;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final v = view;
    final text = v.text;
    final refs = v.refs;
    final notes = v.finished ? deskNotes(v.progress, s) : const <Widget>[];
    final why = v.failed ? ChatWords.fault(v, s) : '';
    final rating = v.message.rating;

    // Each part with the room it already carries above and below what
    // it draws (a 44pt slot around something smaller), which comes off
    // the gap beside it so the page's rhythm stays even.
    final parts = <(Widget, double, double)>[
      if (v.working || v.progress.hasSteps)
        (ProgressLine(view: v), ProgressLine.slack, ProgressLine.slack),
      if (v.canceled)
        // Upright: a slant is not how Chinese is set apart.
        (
          Text(s.aiStopped, style: DeckText.small(d).copyWith(fontSize: 14)),
          0,
          0,
        ),
      if (v.failed)
        (
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: d.sunk,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.aiFailed, style: DeckText.body(d)),
                if (why.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(why, style: DeckText.small(d)),
                ],
                if (retry != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    button: true,
                    child: Tap(
                      onTap: retry,
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
                        decoration: BoxDecoration(
                          color: d.card,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: d.faint),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Iconsax.rotate_left_outline,
                              size: 17,
                              color: d.ink,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              s.tryAgain,
                              style: DeckText.strong(d).copyWith(fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          0,
          0,
        ),
      if (text.trim().isNotEmpty)
        // A reply cut short is read as leniently as one still arriving.
        (
          MarkdownView(text, open: v.working || v.canceled, onLink: onLink),
          0,
          0,
        ),
      for (final n in notes) (n, 0, 0),
      if (v.finished && refs.isNotEmpty)
        (SourceChips(refs: refs), 0, SourceChips.slack),
      if (v.answered)
        (
          Row(
            children: [
              _Act(icon: Iconsax.copy_outline, label: s.aiCopy, onTap: onCopy),
              _Act(
                icon: rating == 'up'
                    ? Iconsax.like_1_bold
                    : Iconsax.like_1_outline,
                label: s.aiGood,
                on: rating == 'up',
                onTap: () => onRate('up'),
              ),
              _Act(
                icon: rating == 'down'
                    ? Iconsax.dislike_bold
                    : Iconsax.dislike_outline,
                label: s.aiBad,
                on: rating == 'down',
                onTap: () => onRate('down'),
              ),
            ],
          ),
          _Act.slack,
          _Act.slack,
        ),
    ];

    Widget inset(Widget child, [double left = _edge]) => Padding(
      padding: EdgeInsets.only(left: left, right: _edge),
      child: child,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        inset(
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: d.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(Iconsax.magic_star_bold, size: 13, color: d.accent),
              ),
              const SizedBox(width: 8),
              Text(s.elvenAi, style: DeckText.label(d).copyWith(color: d.ink)),
            ],
          ),
        ),
        for (var i = 0; i < parts.length; i++) ...[
          SizedBox(
            height:
                ((i == 0 ? 10.0 : 14.0) -
                        parts[i].$2 -
                        (i == 0 ? 0 : parts[i - 1].$3))
                    .clamp(0.0, 14.0),
          ),
          // The buttons reach into the margin, so the first one's
          // drawing still starts where the words do.
          inset(
            parts[i].$1,
            i == parts.length - 1 && v.answered ? _Act.left : _edge,
          ),
        ],
      ],
    );
  }
}

/// A small thing to do with an answer: copy it, or say how it was.
class _Act extends StatelessWidget {
  const _Act({
    required this.icon,
    required this.label,
    required this.onTap,
    this.on = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool on;

  static const _size = 44.0;
  static const _glyph = 19.0;

  /// What the page already allowed around the drawing: the slot's
  /// extra height comes off the gaps beside it.
  static const slack = 4.0;

  /// Where the row starts for the first drawing to meet the text edge.
  static const left = _edge - (_size - _glyph) / 2;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: label,
      selected: on,
      child: Tap(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          width: _size,
          height: _size,
          child: Icon(icon, size: _glyph, color: on ? d.accent : d.muted),
        ),
      ),
    );
  }
}
