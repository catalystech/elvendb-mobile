// ElvenAI: one page. It opens on a new conversation, the box to ask in
// docked at its foot; the conversations already held slide in from the
// left and are swapped into the same page.
import 'dart:async';

import 'package:appwrite/appwrite.dart' show ID;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/chat/chat_parts.dart';
import 'package:elvendb/chat/composer.dart';
import 'package:elvendb/chat/history_drawer.dart';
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

/// Opens ElvenAI over whatever is showing, on a new conversation.
/// With [ask], that is the first thing asked.
Future<void> openElvenAI(BuildContext context, {String? ask}) =>
    Navigator.of(context).push(deckRoute(builder: (_) => ChatPage(ask: ask)));

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, this.ask});

  /// A question to open the new conversation with: Home's search hands
  /// over what it could not find.
  final String? ask;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with SingleTickerProviderStateMixin {
  ChatStore? _store;
  bool _failed = false;

  /// The conversation showing. Null only until the phone's store opens.
  Talk? _talk;

  /// What the drawer lists. Null until read.
  List<Conversation>? _chats;

  final _box = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  /// The drawer: 0 away, 1 fully in.
  late final _drawer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  /// The drawer is in or on its way in: Back puts it away first.
  bool _drawerOpen = false;

  /// The page follows the reply down while the person is at its foot.
  bool _stick = true;
  bool _first = true;

  /// Scrolled far enough up that the way back down is offered.
  final _away = ValueNotifier(false);

  /// How the next question is asked. Reasoning and Analyst Mode are as
  /// they were left on this phone; Genius starts off on every visit.
  ChatModes _modes = ChatModes.remembered(Core.instance.prefs);

  /// The Genius cost notice was closed; it stays closed for the visit.
  bool _geniusTold = false;

  @override
  void initState() {
    super.initState();
    ChatUsage.changed.addListener(_changed);
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final after = _scroll.position.extentAfter;
      _stick = after < 72;
      _away.value = after > 200;
    });
    _drawer.addStatusListener((_) {
      // Built only while it shows.
      if (mounted) setState(() {});
    });
    _begin();
  }

  Future<void> _begin() async {
    try {
      final store = await ChatBook.open();
      if (!mounted) return;
      _store = store;
      _new();
      _list();
      final ask = widget.ask?.trim() ?? '';
      if (ask.isNotEmpty) {
        final talk = _talk;
        if (talk != null && !talk.working && ChatUsage.canChat) {
          _send(ask);
        } else {
          // Not to be asked just now: left in the box, ready to send.
          _box.text = ask;
        }
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    ChatUsage.changed.removeListener(_changed);
    final talk = _talk;
    if (talk != null) {
      talk.removeListener(_changed);
      talk.writing.removeListener(_grew);
      talk.dispose();
    }
    _drawer.dispose();
    _away.dispose();
    _box.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Puts [c] on the page in place of what is there. A reply still
  /// being written for the old one goes on at the server, and is picked
  /// up when that conversation is next shown.
  void _show(Conversation c, {bool fresh = false}) {
    final store = _store;
    if (store == null) return;
    final old = _talk;
    if (old != null) {
      old.removeListener(_changed);
      old.writing.removeListener(_grew);
      // Its last reply may still be listening until this frame is drawn.
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    final talk = Talk(store, c)
      ..addListener(_changed)
      ..writing.addListener(_grew);
    if (fresh) {
      // Nothing to read for a conversation that starts now, so there
      // is no wait, and no bones. Fees the balance covers are still
      // paid on the way in.
      talk.messages = [];
      unawaited(
        ChatUsage.load().then((_) => ChatUsage.settle()).catchError((_) {}),
      );
    } else {
      talk.open();
    }
    _stick = true;
    _first = true;
    _away.value = false;
    setState(() => _talk = talk);
  }

  void _new() {
    final now = DateTime.now();
    _show(
      Conversation(id: ID.unique(), title: '', createdAt: now, updatedAt: now),
      fresh: true,
    );
  }

  /// A conversation with nothing asked in it yet: there is no newer one
  /// to start.
  bool get _blank => _talk == null || (_talk!.messages?.isEmpty ?? false);

  Future<void> _list() async {
    final store = _store;
    if (store == null) return;
    try {
      final list = [...await store.conversations()];
      if (mounted) setState(() => _chats = list);
    } catch (_) {
      // Nothing read is nothing kept.
      if (mounted) setState(() => _chats ??= []);
    }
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
      // Scrolled away since this was asked for: the person is reading
      // further up, and is not pulled back down.
      if (!mounted || !_stick || !_scroll.hasClients) return;
      final at = _scroll.position;
      if (at.extentAfter <= 0) return;
      _scroll.jumpTo(at.maxScrollExtent);
      if (more > 0) _toFoot(more - 1);
    });
  }

  /// Back down to the newest words, from wherever the page was left.
  Future<void> _latest() async {
    if (!_scroll.hasClients) return;
    _stick = true;
    await _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
    _toFoot();
  }

  void _send(String text) {
    final talk = _talk;
    if (talk == null || text.trim().isEmpty) return;
    if (talk.working || !ChatUsage.canChat) return;
    HapticFeedback.lightImpact();
    _box.clear();
    _stick = true;
    talk.send(text, modes: _modes);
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

  void _openDrawer() {
    // The keyboard would stand over the drawer's foot.
    _focus.unfocus();
    _list();
    setState(() => _drawerOpen = true);
    _drawer.animateTo(1, curve: Curves.easeOutCubic);
  }

  void _closeDrawer() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _drawerOpen = false);
    _drawer.animateBack(0, curve: Curves.easeOutCubic);
  }

  void _pick(Conversation c) {
    _closeDrawer();
    if (c.id != _talk?.conversation.id) _show(c);
  }

  void _startNew() {
    if (_drawerOpen) _closeDrawer();
    if (!_blank) _new();
  }

  /// Rename or delete, from the drawer.
  Future<void> _more(Conversation c) async {
    final s = S.of(context);
    final store = _store!;
    final what = await chatActions(context, title: c.title);
    if (!mounted) return;
    if (what == 'rename') {
      final name = (await askChatName(context, c.title))?.trim();
      if (name == null || name.isEmpty || name == c.title) return;
      await store.rename(c, name, DateTime.now());
      _list();
    } else if (what == 'delete') {
      final go = await deckConfirm(
        context,
        title: s.aiDeleteTitle,
        message: s.aiDeleteAsk,
        action: s.delete,
      );
      if (!go || !mounted) return;
      final here = c.id == _talk?.conversation.id;
      // The reply being written is stopped on the server too.
      if (here) _talk!.stop();
      await ChatBook.delete(store, c);
      if (!mounted) return;
      deckToast(context, s.deleted);
      // The page cannot go on showing what is gone.
      if (here) _new();
      _list();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final talk = _talk;
    final all = talk?.messages;
    final can = ChatUsage.canChat;
    final working = talk?.working ?? false;
    final blank = _blank;

    Widget body;
    if (_failed) {
      body = DeckEmpty(
        icon: Iconsax.info_circle_outline,
        title: s.couldNotLoad,
        top: 64,
      );
    } else if (talk == null || blank) {
      body = _Welcome(onAsk: can && talk != null ? _send : null);
    } else if (all == null) {
      body = const Align(
        alignment: Alignment.topCenter,
        child: Shimmer(child: BoneTalk()),
      );
    } else {
      if (_first) {
        _first = false;
        _toFoot();
      }
      final wide = MediaQuery.sizeOf(context).width;
      Widget reply(ChatMessage m, bool last) => _Reply(
        view: talk.view(m),
        retry: last && talk.canRetry && can ? talk.retry : null,
        onLink: _link,
        onCopy: () => _copy(m.text),
        // The filled thumb is the answer; nothing else is said.
        onRate: (r) => talk.rate(m, r),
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
            padding: EdgeInsets.only(top: i == 0 ? 0 : (m.mine ? 28 : 16)),
            child: m.mine
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _edge),
                    child: _Mine(
                      text: m.text,
                      width: wide * .8,
                      onCopy: () => _copy(m.text),
                    ),
                  )
                : m.id == talk.liveId
                ? ListenableBuilder(
                    listenable: talk.writing,
                    builder: (context, _) => reply(m, last),
                  )
                : reply(m, last),
          );
        },
      );
    }

    final page = SafeArea(
      bottom: false,
      child: Column(
        children: [
          _Head(
            title: blank ? '' : talk!.conversation.title,
            onHistory: _store == null ? null : _openDrawer,
            // Already on a conversation with nothing in it.
            onNew: blank ? null : _startNew,
          ),
          Expanded(
            child: Stack(
              children: [
                // What was read fades in where the bones were.
                Positioned.fill(
                  child: Arrive(
                    key: ValueKey((talk?.conversation.id, all == null)),
                    child: body,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 10,
                  child: Center(
                    child: ValueListenableBuilder(
                      valueListenable: _away,
                      builder: (context, away, _) =>
                          _Latest(shown: away && !blank, onTap: _latest),
                    ),
                  ),
                ),
              ],
            ),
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
                    // The one notice above the box. With nothing to be
                    // asked the reason above takes its place, and what
                    // asking costs stays in the line below.
                    if (can && _modes.genius && !_geniusTold) ...[
                      GeniusNotice(
                        onClose: () => setState(() => _geniusTold = true),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Composer(
                      box: _box,
                      focus: _focus,
                      working: working,
                      ready: can && all != null,
                      modes: _modes,
                      onFlip: _flip,
                      onSend: () => _send(_box.text),
                      onStop: () => talk?.stop(),
                    ),
                    const SizedBox(height: 10),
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
    );

    return PopScope(
      // Back, and the swipe from the left edge, put the drawer away
      // before they leave the page.
      canPop: !_drawerOpen,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _drawerOpen) _closeDrawer();
      },
      child: DeckPage(
        body: Stack(
          children: [
            Positioned.fill(child: page),
            if (!_drawer.isDismissed)
              Positioned.fill(
                child: _DrawerLayer(
                  slide: _drawer,
                  onClose: _closeDrawer,
                  child: HistoryDrawer(
                    chats: _chats,
                    current: blank ? null : talk?.conversation.id,
                    onPick: _pick,
                    onNew: _startNew,
                    onMore: _more,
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

/// The top of the page: the way back, the conversation's name once it
/// has one, and the ways to another conversation. The name is centred
/// on the page, not on the room the buttons leave, so it sits true.
class _Head extends StatelessWidget {
  const _Head({
    required this.title,
    required this.onHistory,
    required this.onNew,
  });

  final String title;
  final VoidCallback? onHistory;

  /// Null when there is no newer conversation to start.
  final VoidCallback? onNew;

  static const _gap = 8.0;

  /// What the two buttons on the right take, which the name keeps
  /// clear of on both sides.
  static const _side = 20 + 44 + _gap + 44 + 8.0;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                RoundButton(
                  icon: Iconsax.arrow_left_2_outline,
                  label: s.back,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const Spacer(),
                RoundAction(
                  label: s.aiHistory,
                  onPressed: onHistory,
                  child: Icon(Iconsax.clock_outline, size: 21, color: d.ink),
                ),
                const SizedBox(width: _gap),
                RoundAction(
                  label: s.aiNewChat,
                  onPressed: onNew,
                  child: Icon(Iconsax.edit_outline, size: 20, color: d.ink),
                ),
              ],
            ),
          ),
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _side),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  // Quiet: the page is the conversation, not its name.
                  style: DeckText.label(d).copyWith(fontSize: 14),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The drawer over the page: a scrim that puts it away at a tap, and
/// the panel, which follows a finger dragging it back to the left.
/// It is opened by its button only: a drag in from the left edge is
/// already the way back to the page before.
class _DrawerLayer extends StatelessWidget {
  const _DrawerLayer({
    required this.slide,
    required this.onClose,
    required this.child,
  });

  final AnimationController slide;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final wide = MediaQuery.sizeOf(context).width;
    // Enough of the page left showing to tap, and to say what is under.
    final width = (wide * .84).clamp(0.0, 340.0);
    return GestureDetector(
      onHorizontalDragUpdate: (e) => slide.value += e.primaryDelta! / width,
      onHorizontalDragEnd: (e) {
        final fast = e.primaryVelocity!.abs() > 300;
        final away = fast ? e.primaryVelocity! < 0 : slide.value < .5;
        if (away) {
          onClose();
        } else {
          slide.animateTo(1, curve: Curves.easeOutCubic);
        }
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              button: true,
              label: S.of(context).close,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: FadeTransition(
                  opacity: slide,
                  child: const ColoredBox(color: Color(0x660F172A)),
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: slide,
            builder: (context, child) => Positioned(
              left: -width * (1 - slide.value),
              top: 0,
              bottom: 0,
              width: width,
              child: child!,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: d.ground,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(26),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// The way back down to the newest words, offered once the page has
/// been scrolled well up from them.
class _Latest extends StatelessWidget {
  const _Latest({required this.shown, required this.onTap});

  final bool shown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return IgnorePointer(
      ignoring: !shown,
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: const Duration(milliseconds: 160),
        child: AnimatedScale(
          scale: shown ? 1 : .85,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: Semantics(
            button: true,
            label: S.of(context).aiLatest,
            child: Tap(
              onTap: onTap,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: d.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: d.faint),
                  boxShadow: d.lift,
                ),
                child: Icon(Iconsax.arrow_down_outline, size: 19, color: d.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A conversation with nothing in it yet: the mark, a greeting, and a
/// few things worth asking that send at a tap. They are left out when
/// nothing can be asked. Held a little above the middle of the room
/// there is, and scrolled when the keyboard leaves too little.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.onAsk});

  final ValueChanged<String>? onAsk;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final asks = [
      if (onAsk != null) ...[
        s.aiSuggestion1,
        s.aiSuggestion2,
        s.aiSuggestion3,
        s.aiSuggestion4,
      ],
    ];
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(_edge, 16, _edge, 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - 32),
          child: Align(
            alignment: const Alignment(0, -.3),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: d.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Iconsax.magic_star_bold,
                      size: 22,
                      color: d.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Semantics(
                  header: true,
                  child: Text(
                    s.aiHello,
                    textAlign: TextAlign.center,
                    style: DeckText.title(d).copyWith(fontSize: 22),
                  ),
                ),
                if (asks.isNotEmpty) const SizedBox(height: 30),
                for (final (i, q) in asks.indexed) ...[
                  // Light rows, parted by a hair: the page stays calm.
                  Container(height: 1, color: d.faint),
                  Semantics(
                    button: true,
                    child: Tap(
                      onTap: () => onAsk!(q),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        // The whole row answers a tap.
                        color: const Color(0x00000000),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(child: Text(q, style: DeckText.body(d))),
                            const SizedBox(width: 12),
                            Icon(
                              Iconsax.arrow_up_3_outline,
                              size: 16,
                              color: d.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (i == asks.length - 1)
                    Container(height: 1, color: d.faint),
                ],
              ],
            ),
          ),
        ),
      ),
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

/// One reply, straight on the page with no bubble and no name over it
/// (only the person's own words are boxed): what is being done,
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
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0)
            SizedBox(
              height: (14.0 - parts[i].$2 - parts[i - 1].$3).clamp(0.0, 14.0),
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
