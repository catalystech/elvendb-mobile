// ElvenAI: where a question starts, and the conversations already held
// on this phone, newest first.
import 'package:appwrite/appwrite.dart' show ID;
import 'package:elvendb/chat/chat_page.dart';
import 'package:elvendb/chat/chat_parts.dart';
import 'package:elvendb/chat/store.dart';
import 'package:elvendb/chat/talk.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

/// Opens ElvenAI over whatever is showing.
Future<void> openElvenAI(BuildContext context) =>
    Navigator.of(context).push(deckRoute(builder: (_) => const ChatsPage()));

/// Asks for a conversation's name. Null when the sheet was put away.
Future<String?> askChatName(BuildContext context, String current) =>
    deckSheet<String>(context, (context) => _NameSheet(current));

class _NameSheet extends StatefulWidget {
  const _NameSheet(this.current);

  final String current;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  // Opens ready to type: the old name selected, so the first key
  // replaces it.
  late final _field = TextEditingController(text: widget.current)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.current.length,
    );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final d = Deck.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
            child: Text(
              s.aiRenameTitle,
              style: DeckText.title(d).copyWith(fontSize: 20),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: d.sunk,
              borderRadius: BorderRadius.circular(16),
            ),
            child: DeckField(
              controller: _field,
              focusNode: _focus,
              hint: s.name,
              maxLength: 80,
              onSubmitted: (v) => Navigator.pop(context, v),
            ),
          ),
          const SizedBox(height: 14),
          DeckButton(
            label: s.save,
            onPressed: () => Navigator.pop(context, _field.text),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// Rename or delete, for one conversation. Returns what was chosen.
Future<String?> chatActions(BuildContext context) {
  final s = S.of(context);
  final d = Deck.of(context);
  final red = d.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
  return deckSheet<String>(
    context,
    (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeckRow(
          icon: Iconsax.edit_2_outline,
          title: s.rename,
          onTap: () => Navigator.pop(context, 'rename'),
        ),
        DeckRow(
          // Set in as far as a row's own icon is.
          leading: Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Icon(Iconsax.trash_outline, size: 24, color: red),
          ),
          title: s.delete,
          onTap: () => Navigator.pop(context, 'delete'),
        ),
      ],
    ),
  );
}

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  ChatStore? _store;
  List<Conversation>? _list;
  bool _failed = false;
  String _find = '';

  /// From this many conversations a search box is worth its room.
  static const _searchFrom = 10;

  @override
  void initState() {
    super.initState();
    ChatUsage.changed.addListener(_redraw);
    _load();
    ChatUsage.load().catchError((_) {});
  }

  @override
  void dispose() {
    ChatUsage.changed.removeListener(_redraw);
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final store = _store ??= await ChatBook.open();
      if (kDemo) await Demo.read(() {});
      final list = [...await store.conversations()];
      if (mounted) {
        setState(() {
          _list = list;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = _list == null);
    }
  }

  Future<void> _open(Conversation c, {bool focus = false}) async {
    final store = _store;
    if (store == null) return;
    await Navigator.of(context).push(
      deckRoute(
        builder: (_) => ChatPage(store: store, conversation: c, focus: focus),
      ),
    );
    _load();
  }

  void _new() {
    final now = DateTime.now();
    _open(
      Conversation(id: ID.unique(), title: '', createdAt: now, updatedAt: now),
      focus: true,
    );
  }

  Future<void> _more(Conversation c) async {
    final s = S.of(context);
    final store = _store!;
    final what = await chatActions(context);
    if (!mounted) return;
    if (what == 'rename') {
      final name = (await askChatName(context, c.title))?.trim();
      if (name == null || name.isEmpty || name == c.title) return;
      await store.rename(c, name, DateTime.now());
      _load();
    } else if (what == 'delete') {
      final go = await deckConfirm(
        context,
        title: s.aiDeleteTitle,
        message: s.aiDeleteAsk,
        action: s.delete,
      );
      if (!go) return;
      await ChatBook.delete(store, c);
      if (!mounted) return;
      deckToast(context, s.deleted);
      _load();
    }
  }

  /// Today, yesterday, the week before that, and everything older.
  static int _age(DateTime at, DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    final then = at.toLocal();
    final days = day
        .difference(DateTime(then.year, then.month, then.day))
        .inDays;
    return days <= 0 ? 0 : (days == 1 ? 1 : (days <= 7 ? 2 : 3));
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    final all = _list;
    final find = _find.trim().toLowerCase();
    final shown = [
      for (final c in all ?? const <Conversation>[])
        if (find.isEmpty || c.title.toLowerCase().contains(find)) c,
    ];
    final labels = [s.today, s.aiYesterday, s.aiLastWeek, s.aiEarlier];

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              actions: [
                RoundAction(
                  label: s.aiNewChat,
                  filled: true,
                  color: d.slab,
                  // Off with the hero's field when nothing can be asked.
                  onPressed: _store == null || !ChatUsage.canChat ? null : _new,
                  child: const Icon(
                    Iconsax.add_outline,
                    size: 22,
                    color: Color(0xFFFFFFFF),
                  ),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                children: [
                  _Hero(onAsk: _store == null ? null : _new),
                  if (all == null)
                    _failed
                        ? DeckEmpty(
                            icon: Iconsax.info_circle_outline,
                            title: s.couldNotLoad,
                            top: 64,
                          )
                        : const Shimmer(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [BoneSection(), BoneChats()],
                            ),
                          )
                  else if (all.isEmpty)
                    DeckEmpty(
                      icon: Iconsax.message_outline,
                      title: s.aiNoChats,
                      sub: s.aiNoChatsSub,
                      top: 56,
                    )
                  else
                    ...arrive([
                      if (all.length >= _searchFrom) ...[
                        const SizedBox(height: 18),
                        DeckSearch(
                          hint: s.aiSearch,
                          onChanged: (v) => setState(() => _find = v),
                        ),
                      ],
                      if (shown.isEmpty)
                        DeckEmpty(
                          icon: Iconsax.search_normal_1_outline,
                          title: s.noMatches,
                          top: 48,
                        ),
                      for (var age = 0; age < 4; age++)
                        if (shown.any(
                          (c) => _age(c.updatedAt, now) == age,
                        )) ...[
                          DeckSection(labels[age]),
                          // A day's conversations share one card.
                          Tray(
                            radius: 20,
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                for (final (i, c)
                                    in shown
                                        .where(
                                          (c) => _age(c.updatedAt, now) == age,
                                        )
                                        .indexed) ...[
                                  if (i > 0)
                                    Container(
                                      height: 1,
                                      margin: const EdgeInsets.only(left: 18),
                                      color: d.sunk,
                                    ),
                                  _ChatTile(
                                    chat: c,
                                    when: age == 0
                                        ? DateFormat(
                                            'HH:mm',
                                          ).format(c.updatedAt.toLocal())
                                        : DateFormat(
                                            lang == 'zh' ? 'M月d日' : 'd MMM',
                                            lang,
                                          ).format(c.updatedAt.toLocal()),
                                    onTap: () => _open(c),
                                    onMore: () => _more(c),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      const SizedBox(height: 18),
                      Text(
                        s.aiKeptHere(ChatStore.maxConversations),
                        textAlign: TextAlign.center,
                        style: DeckText.small(d).copyWith(fontSize: 12.5),
                      ),
                    ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page's dark block: what ElvenAI is, the way into a new question,
/// and how much of the month's free asking is left.
class _Hero extends StatelessWidget {
  const _Hero({required this.onAsk});

  final VoidCallback? onAsk;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    const white = Color(0xFFFFFFFF);
    final sum = ChatUsage.summary;
    final can = ChatUsage.canChat;
    final over = sum != null && ChatUsage.quotaHit(sum);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: d.slab,
        borderRadius: BorderRadius.circular(22),
        border: d.isDark ? Border.all(color: d.faint) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Iconsax.magic_star_bold,
                  size: 22,
                  color: Deck.light.accent,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    s.elvenAi,
                    style: const TextStyle(
                      fontSize: 26,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.8,
                      color: white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            s.aiHeroLine,
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
              color: Color(0xFFCBD5E1),
            ),
          ),
          const SizedBox(height: 18),
          // Reads as the composer it leads to.
          Semantics(
            button: true,
            label: s.aiNewChat,
            child: Tap(
              onTap: can ? onAsk : null,
              child: Opacity(
                opacity: can ? 1 : .45,
                child: Container(
                  height: 54,
                  padding: const EdgeInsets.fromLTRB(18, 0, 7, 0),
                  decoration: BoxDecoration(
                    color: white.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(27),
                    border: Border.all(color: white.withValues(alpha: .14)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.aiAsk,
                          style: TextStyle(
                            fontSize: 16,
                            color: white.withValues(alpha: .72),
                          ),
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Iconsax.arrow_up_3_outline,
                          size: 20,
                          color: Deck.light.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!can) ...[
            const SizedBox(height: 14),
            Text(
              ChatWords.blocked(s),
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: Color(0xFFFFC4B8),
              ),
            ),
          ] else if (sum != null && sum.freeCalls > 0) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: DeckBar(
                value: (sum.usedFreeCalls / sum.freeCalls).clamp(0, 1),
                minHeight: 4,
                color: white,
                backgroundColor: white.withValues(alpha: .16),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              over
                  ? s.aiUsageOver
                  : s.aiUsageFree(sum.usedFreeCalls, sum.freeCalls),
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.3,
                color: Color(0xFF94A3B8),
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    required this.chat,
    required this.when,
    required this.onTap,
    required this.onMore,
  });

  final Conversation chat;
  final String when;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Tap(
      onTap: onTap,
      child: Container(
        // The whole row answers a tap, not only its words.
        color: const Color(0x00000000),
        padding: const EdgeInsets.fromLTRB(18, 14, 4, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          chat.title.isEmpty ? s.aiNewChat : chat.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DeckText.strong(d).copyWith(fontSize: 16),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        when,
                        style: DeckText.small(d).copyWith(
                          fontSize: 12.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  if (chat.preview.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      chat.preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.small(d).copyWith(fontSize: 14),
                    ),
                  ],
                ],
              ),
            ),
            Semantics(
              button: true,
              label: s.edit,
              child: Tap(
                onTap: onMore,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(Iconsax.more_outline, size: 20, color: d.muted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
