import 'dart:async';

// Home: the things that need this person, one card at a time with the
// action on the card, then what is due today.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/base/base_board.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/apps/hr/leave_actions.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/people_page.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/projects/work_page.dart' show workToday;
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/home/inbox.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/tide.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.onTab});

  /// Moves the app to another of its pages, by key.
  final ValueChanged<String>? onTab;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _board = GlobalKey<BaseBoardState>();
  HomeFeed? _feed;
  People? _people;
  Work? _work;
  String? _busyId;
  bool _clocking = false;
  int _at = 0;
  String? _deciding;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final feed = kDemo
        ? (Demo.base ? HomeFeed() : Demo.feed())
        : await HomeFeed.load();
    People? people;
    if (hasApp(Hr.appId)) {
      try {
        people = await PeopleRepo.load();
      } catch (_) {}
    }
    Work? work;
    if (hasApp(Pm.appId)) {
      try {
        work = await WorkRepo.load();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _feed = feed;
      _people = people;
      _work = work;
      _at = _at.clamp(0, feed.asks.isEmpty ? 0 : feed.asks.length - 1);
    });
  }

  void _drop(LeaveAsk ask) {
    final feed = _feed!;
    final left = [
      for (final a in feed.asks)
        if (a.id != ask.id) a,
    ];
    setState(() {
      _feed = HomeFeed(asks: left, due: feed.due, failed: feed.failed);
      _at = _at.clamp(0, left.isEmpty ? 0 : left.length - 1);
      _deciding = null;
    });
  }

  Future<void> _decide(LeaveAsk ask, bool approve) async {
    final s = S.of(context);
    if (_deciding != null) return;
    _busyId = ask.id;
    final row = ask.row;
    if (row != null && approve && !ask.remote) {
      setState(() => _deciding = 'approve');
      final over = await LeaveActions.overBalance(row);
      if (!mounted) return;
      if (over != null) {
        final go = await _confirm(
          s.leaveOverBalance(HrData.days(over.$1), HrData.days(over.$2)),
        );
        if (!mounted) return;
        if (!go) return setState(() => _deciding = null);
      }
    }
    setState(() => _deciding = approve ? 'approve' : 'decline');
    final outcome = row == null
        ? LeaveOutcome.done
        : await LeaveActions.decide(
            row,
            approve ? 'approved' : 'rejected',
            table: ask.remote ? Geofence.remoteRequests : LeaveActions.key,
          );
    if (!mounted) return;
    switch (outcome) {
      case LeaveOutcome.done:
        _drop(ask);
        deckToast(context, approve ? s.leaveApproved : s.leaveDeclined);
      case LeaveOutcome.ownRequest:
        setState(() => _deciding = null);
        deckToast(context, s.ownLeaveMsg);
      case LeaveOutcome.failed:
        setState(() => _deciding = null);
        deckToast(context, s.errorMsg);
    }
  }

  Future<bool> _confirm(String msg) async {
    final d = Deck.of(context);
    final s = S.of(context);
    final go = await deckSheet<bool>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(msg, style: DeckText.body(d).copyWith(fontSize: 17)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: DeckButton(
                    label: s.cancel,
                    kind: DeckButtonKind.quiet,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DeckButton(
                    label: s.approve,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return go == true;
  }

  Future<void> _clock() async {
    setState(() => _clocking = true);
    await clockNow(context, _people!.clock!);
    if (!mounted) return;
    _clocking = false;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final me = Core.instance.current;
    final feed = _feed;
    final people = _people;
    final work = _work;
    final lang = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    final base = !hasApp(Hr.appId) && !hasApp(Pm.appId);
    final today = DateFormat(
      lang == 'zh' ? 'M月d日 EEEE' : 'EEEE, d MMM',
      lang,
    ).format(now);
    // Family name first for CJK, so the whole name; else the first name.
    final full = me?.displayName ?? '';
    final latin = RegExp(r'^[\x00-\u024F]+$').hasMatch(full);
    final first = (me?.firstname ?? '').trim();
    final name = latin && first.isNotEmpty ? first : full;
    final hello = now.hour < 12
        ? s.goodMorning(name)
        : now.hour < 18
        ? s.goodAfternoon(name)
        : s.goodEvening(name);
    final kinds = people?.kinds.where((k) => k.limited).toList() ?? const [];
    final late =
        work?.tasks.where((t) => t.bucket(workToday()) == 'late').length ?? 0;

    return Stack(
      children: [
        SafeArea(
          bottom: false,
          child: DeckRefresh(
            color: d.accent,
            onRefresh: () async {
              if (base) {
                await TablesRepo.refresh();
                await _board.currentState?.load();
              }
              await _load();
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${Core.instance.container.name} · $today',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.small(d).copyWith(fontSize: 14),
                          ),
                          const SizedBox(height: 2),
                          Semantics(
                            header: true,
                            child: Text(
                              hello,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DeckText.title(
                                d,
                              ).copyWith(fontSize: 26, letterSpacing: -.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (feed != null)
                      Stack(
                        children: [
                          RoundButton(
                            icon: Iconsax.notification_outline,
                            label: s.notifications,
                            size: 48,
                            onPressed: () => Navigator.of(context).push(
                              deckRoute(builder: (_) => InboxPage(feed: feed)),
                            ),
                          ),
                          if (feed.asks.isNotEmpty || feed.due.isNotEmpty)
                            Positioned(
                              top: 12,
                              right: 13,
                              child: Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: d.card, width: 1.5),
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (feed == null)
                  const Padding(
                    padding: EdgeInsets.only(top: 140),
                    child: DeckLoading(),
                  )
                else ...[
                  if (people != null && people.everyone.isNotEmpty) ...[
                    _Today(people: people, busy: _clocking, onClock: _clock),
                    const SizedBox(height: 12),
                  ],
                  if (work != null || kinds.isNotEmpty) ...[
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (work != null)
                            Expanded(
                              child: _Stat(
                                icon: Iconsax.task_square_outline,
                                hue: Deck.appHue(
                                  Pm.appId,
                                  Deck.brightnessOf(context),
                                ),
                                figure: '${work.tasks.length}',
                                label: s.openTasksLabel,
                                note: late > 0 ? s.overdueCount(late) : null,
                              ),
                            ),
                          if (work != null && kinds.isNotEmpty)
                            const SizedBox(width: 12),
                          if (kinds.isNotEmpty)
                            Expanded(
                              child: _Stat(
                                icon: Iconsax.airplane_outline,
                                hue: Deck.appHue(
                                  Hr.appId,
                                  Deck.brightnessOf(context),
                                ),
                                figure: HrData.days(kinds.first.left),
                                label: s.leaveLeftLabel,
                                of: kinds.first.allowance > 0
                                    ? HrData.days(kinds.first.allowance)
                                    : null,
                                onTap: () => openRequestLeave(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (feed.asks.isNotEmpty) ...[
                    Tray(
                      padding: const EdgeInsets.fromLTRB(20, 18, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  s.needsYou,
                                  style: DeckText.title(
                                    d,
                                  ).copyWith(fontSize: 20),
                                ),
                              ),
                              Container(
                                width: 26,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: d.ink,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${feed.asks.length}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: d.ground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: Column(
                              children: [
                                for (final a in feed.asks)
                                  _AskRow(
                                    key: ValueKey(a.id),
                                    ask: a,
                                    deciding: _busyId == a.id
                                        ? _deciding
                                        : null,
                                    locked: _deciding != null,
                                    onDecide: (ok) => _decide(a, ok),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else if (base)
                    BaseBoard(
                      key: _board,
                      onTables: () => widget.onTab?.call('tables'),
                      onFiles: () => widget.onTab?.call('files'),
                    )
                  else if (feed.due.isEmpty &&
                      people == null &&
                      work == null) ...[
                    Text(s.allClear, style: DeckText.headline(d)),
                    const SizedBox(height: 8),
                    Text(
                      s.allClearSub,
                      style: DeckText.body(d).copyWith(color: d.muted),
                    ),
                  ],
                  if (feed.due.isNotEmpty) ...[
                    DeckSection(s.dueToday, trailing: '${feed.due.length}'),
                    for (var i = 0; i < feed.due.length; i += 2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: _DueTile(task: feed.due[i])),
                              const SizedBox(width: 10),
                              Expanded(
                                child: i + 1 < feed.due.length
                                    ? _DueTile(task: feed.due[i + 1])
                                    : const SizedBox(),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  if (!base) ...[
                    if (feed.due.isEmpty && work != null)
                      _UpNext(
                        tasks: work.tasks,
                        skip: {for (final t in feed.due) t.id},
                        onAll: () => widget.onTab?.call('tasks'),
                      ),
                    if (people != null) _AwayRow(people: people),
                  ],
                  if (feed.failed) ...[
                    const SizedBox(height: 16),
                    Text(s.couldNotLoad, style: DeckText.small(d)),
                  ],
                  if (!feed.failed &&
                      feed.asks.isEmpty &&
                      feed.due.isEmpty &&
                      (base ||
                          ((work == null || !work.tasks.any((t) => t.open)) &&
                              (people == null ||
                                  !people.everyone.any(
                                    (e) => e.awayUntil != null,
                                  ))))) ...[
                    const SizedBox(height: 28),
                    Text(s.allClear, style: DeckText.headline(d)),
                    const SizedBox(height: 8),
                    Text(
                      s.allClearSub,
                      style: DeckText.body(d).copyWith(color: d.muted),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The next few open tasks that are not due yet, so Home says what is
/// coming and not only what is late.
class _UpNext extends StatelessWidget {
  const _UpNext({required this.tasks, required this.skip, required this.onAll});

  final List<WorkTask> tasks;
  final Set<String> skip;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final next =
        [
          for (final t in tasks)
            if (t.open && !skip.contains(t.id)) t,
        ]..sort((a, b) {
          if (a.due == null || b.due == null) {
            return a.due == null ? (b.due == null ? 0 : 1) : -1;
          }
          return a.due!.compareTo(b.due!);
        });
    if (next.isEmpty) return const SizedBox.shrink();
    final shown = next.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeckSection(
          s.upNext,
          trailing: next.length > shown.length ? '${next.length}' : null,
        ),
        for (var i = 0; i < shown.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _DueTile(task: shown[i])),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < shown.length
                        ? _DueTile(task: shown[i + 1])
                        : const SizedBox(),
                  ),
                ],
              ),
            ),
          ),
        if (next.length > shown.length)
          Align(
            alignment: Alignment.centerRight,
            child: Tap(
              onTap: onAll,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 4, 2),
                child: Text(
                  s.seeAll,
                  style: DeckText.small(Deck.of(context)).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Deck.of(context).accent,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Who is away today, and until when.
class _AwayRow extends StatelessWidget {
  const _AwayRow({required this.people});

  final People people;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final away = [
      for (final e in people.everyone)
        if (e.awayUntil != null) e,
    ];
    if (away.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeckSection(s.awayToday, trailing: '${away.length}'),
        SizedBox(
          height: 86,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: away.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              final e = away[i];
              return SizedBox(
                width: 62,
                child: Column(
                  children: [
                    PersonDisc(name: e.name, size: 48),
                    const SizedBox(height: 6),
                    Text(
                      e.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: DeckText.strong(d).copyWith(fontSize: 12.5),
                    ),
                    Text(
                      s.untilDay(DateFormat('EEE', lang).format(e.awayUntil!)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: DeckText.small(d).copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
