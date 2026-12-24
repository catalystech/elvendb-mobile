// The conversations already held on this phone, in the drawer that
// slides over the chat: a way to find one, the list by day, and how
// much of the month's asking is left.
import 'package:elvendb/chat/chat_parts.dart';
import 'package:elvendb/chat/history.dart';
import 'package:elvendb/chat/store.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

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

/// What the drawer holds. The page slides it in and puts it away; this
/// only draws, and says what was tapped.
class HistoryDrawer extends StatefulWidget {
  const HistoryDrawer({
    super.key,
    required this.chats,
    required this.current,
    required this.onPick,
    required this.onNew,
    required this.onMore,
  });

  /// Null until read from the phone.
  final List<Conversation>? chats;

  /// The conversation on the page behind, which is marked.
  final String? current;
  final ValueChanged<Conversation> onPick;
  final VoidCallback onNew;

  /// Rename or delete, for one of them.
  final ValueChanged<Conversation> onMore;

  /// How far the drawer's words stand in from its sides. Rows reach
  /// further out, so the mark behind the current one has room.
  static const edge = 20.0;
  static const _rowEdge = 8.0;

  @override
  State<HistoryDrawer> createState() => _HistoryDrawerState();
}

class _HistoryDrawerState extends State<HistoryDrawer> {
  final _box = TextEditingController();
  String _find = '';

  @override
  void dispose() {
    _box.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final all = widget.chats;
    final groups = ChatDays.groups(
      all ?? const [],
      DateTime.now(),
      find: _find,
    );
    String label(ChatAge a) => switch (a) {
      ChatAge.today => s.today,
      ChatAge.yesterday => s.aiYesterday,
      ChatAge.week => s.aiLastWeek,
      ChatAge.earlier => s.aiEarlier,
    };

    return SafeArea(
      right: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: DeckSearch(
              hint: s.aiSearch,
              controller: _box,
              onChanged: (v) => setState(() => _find = v),
              onClear: _find.isEmpty
                  ? null
                  : () {
                      _box.clear();
                      setState(() => _find = '');
                    },
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: HistoryDrawer._rowEdge,
            ),
            child: Semantics(
              button: true,
              child: Tap(
                onTap: widget.onNew,
                child: Container(
                  height: 48,
                  // The whole row answers a tap, not only its words.
                  color: const Color(0x00000000),
                  padding: const EdgeInsets.symmetric(
                    horizontal: HistoryDrawer.edge - HistoryDrawer._rowEdge,
                  ),
                  child: Row(
                    children: [
                      Icon(Iconsax.edit_outline, size: 20, color: d.ink),
                      const SizedBox(width: 12),
                      Text(
                        s.aiNewChat,
                        style: DeckText.strong(d).copyWith(fontSize: 15.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: all == null
                ? const Padding(
                    padding: EdgeInsets.fromLTRB(
                      HistoryDrawer.edge,
                      18,
                      HistoryDrawer.edge,
                      0,
                    ),
                    child: Shimmer(
                      child: SingleChildScrollView(
                        physics: NeverScrollableScrollPhysics(),
                        child: BoneRows(count: 5, leading: false),
                      ),
                    ),
                  )
                : all.isEmpty
                ? _Nothing(title: s.aiNoChats, sub: s.aiNoChatsSub)
                : groups.isEmpty
                ? _Nothing(title: s.noMatches)
                : ListView(
                    // Pulling the list puts the keyboard away.
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      HistoryDrawer._rowEdge,
                      0,
                      HistoryDrawer._rowEdge,
                      20,
                    ),
                    children: [
                      for (final (age, chats) in groups) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            HistoryDrawer.edge - HistoryDrawer._rowEdge,
                            18,
                            0,
                            6,
                          ),
                          child: Semantics(
                            header: true,
                            child: Text(
                              label(age),
                              style: DeckText.label(d).copyWith(fontSize: 12.5),
                            ),
                          ),
                        ),
                        for (final c in chats)
                          _ChatRow(
                            key: ValueKey(c.id),
                            chat: c,
                            current: c.id == widget.current,
                            onTap: () => widget.onPick(c),
                            onMore: () => widget.onMore(c),
                          ),
                      ],
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          HistoryDrawer.edge - HistoryDrawer._rowEdge,
                          22,
                          HistoryDrawer.edge - HistoryDrawer._rowEdge,
                          0,
                        ),
                        child: Text(
                          s.aiKeptHere(ChatStore.maxConversations),
                          style: DeckText.small(
                            d,
                          ).copyWith(fontSize: 12, height: 1.4),
                        ),
                      ),
                    ],
                  ),
          ),
          const _UsageFoot(),
        ],
      ),
    );
  }
}

/// The drawer with no conversation to list: said quietly, where the
/// list would start.
class _Nothing extends StatelessWidget {
  const _Nothing({required this.title, this.sub});

  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          HistoryDrawer.edge,
          22,
          HistoryDrawer.edge,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: DeckText.strong(d)),
            if (sub != null) ...[
              const SizedBox(height: 4),
              Text(sub!, style: DeckText.small(d).copyWith(height: 1.4)),
            ],
          ],
        ),
      ),
    );
  }
}

/// One conversation, flat on the drawer: its name and the last thing
/// said. A long press, or the dots, renames or deletes it.
class _ChatRow extends StatelessWidget {
  const _ChatRow({
    super.key,
    required this.chat,
    required this.current,
    required this.onTap,
    required this.onMore,
  });

  final Conversation chat;
  final bool current;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Semantics(
      button: true,
      selected: current,
      child: GestureDetector(
        onLongPress: onMore,
        child: Tap(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.only(
              left: HistoryDrawer.edge - HistoryDrawer._rowEdge,
            ),
            decoration: BoxDecoration(
              // Clear rather than absent, so the whole row answers a tap.
              color: current ? d.sunk : const Color(0x00000000),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          chat.title.isEmpty ? s.aiNewChat : chat.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DeckText.body(d).copyWith(
                            fontWeight: current
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                        if (chat.preview.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            chat.preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.small(d),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: s.edit,
                  child: Tap(
                    onTap: onMore,
                    child: Container(
                      width: 40,
                      height: 44,
                      color: const Color(0x00000000),
                      child: Icon(
                        Iconsax.more_outline,
                        size: 18,
                        color: d.muted,
                      ),
                    ),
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

/// How much of the month's free asking is used, at the drawer's foot;
/// or, when nothing can be asked, why. Nothing is drawn for a plan
/// with no count to show.
class _UsageFoot extends StatelessWidget {
  const _UsageFoot();

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final sum = ChatUsage.summary;
    final can = ChatUsage.canChat;
    final counted = sum != null && sum.freeCalls > 0;
    if (can && !counted) return const SizedBox(height: 8);
    final over = !can || ChatUsage.quotaHit(sum!);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: HistoryDrawer.edge),
      padding: const EdgeInsets.only(top: 14, bottom: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: d.faint)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (counted) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: DeckBar(
                value: over ? 1 : (sum.usedFreeCalls / sum.freeCalls),
                minHeight: 4,
                // Used up is said in the warm colour, not the accent.
                color: over ? d.warm : d.accent,
                backgroundColor: d.faint,
              ),
            ),
            const SizedBox(height: 9),
          ],
          Text(
            !can
                ? ChatWords.blocked(s)
                : over
                ? s.aiUsageOver
                : s.aiUsageFree(sum.usedFreeCalls, sum.freeCalls),
            style: DeckText.small(d).copyWith(
              fontSize: 12.5,
              height: 1.4,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
