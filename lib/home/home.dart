// Home: the things that need this person, one card at a time with the
// action on the card, then what is due today.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/leave_actions.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/people_page.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/presence.dart';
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
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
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
    final feed = kDemo ? Demo.feed() : await HomeFeed.load();
    People? people;
    if (kDemo || Core.instance.central.appInstalled(Hr.appId)) {
      try {
        people = await PeopleRepo.load();
      } catch (_) {}
    }
    Work? work;
    if (kDemo || Core.instance.central.appInstalled(Pm.appId)) {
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
    if (row != null && approve) {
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
        : await LeaveActions.decide(row, approve ? 'approved' : 'rejected');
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
        // The desktop's sea of light, low on the page when little is on it.
        if (feed != null && feed.asks.isEmpty && feed.due.isEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 240,
            child: IgnorePointer(
              child: Opacity(opacity: .55, child: Tide(dark: d.isDark)),
            ),
          ),
        SafeArea(
          bottom: false,
          child: DeckRefresh(
            color: d.accent,
            onRefresh: _load,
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
                              style: DeckText.title(d).copyWith(fontSize: 26),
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
                    PresenceTray(
                      people: people,
                      busy: _clocking,
                      onClock: _clock,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (work != null || kinds.isNotEmpty) ...[
                    _Split(
                      open: work?.tasks.length,
                      late: late,
                      leave: kinds.isEmpty ? null : kinds.first.left,
                      onLeave: () => openRequestLeave(context),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (feed.asks.isNotEmpty) ...[
                    Tray(
                      padding: const EdgeInsets.fromLTRB(22, 20, 16, 10),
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
                                width: 30,
                                height: 30,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: d.ink,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${feed.asks.length}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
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
                  ] else if (feed.due.isEmpty &&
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
                  if (feed.failed) ...[
                    const SizedBox(height: 16),
                    Text(s.couldNotLoad, style: DeckText.small(d)),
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

/// Two numbers side by side: work on the accent, leave on white set
/// into it.
class _Split extends StatelessWidget {
  const _Split({this.open, this.late = 0, this.leave, required this.onLeave});

  final int? open;
  final int late;
  final double? leave;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    Widget chip(IconData icon, Color bg, Color fg) => Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: fg),
    );
    Widget figure(String n, String words, Color fg, Color sub) => Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          n,
          style: TextStyle(
            fontSize: 34,
            height: 1,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
            color: fg,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            words,
            style: TextStyle(fontSize: 12, height: 1.25, color: sub),
          ),
        ),
      ],
    );
    final onAccent = d.isDark ? d.ink : const Color(0xFFFFFFFF);
    final left = open == null
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    chip(
                      Iconsax.task_square_outline,
                      onAccent.withValues(alpha: .16),
                      onAccent,
                    ),
                    const Spacer(),
                    if (late > 0)
                      DeckPill(
                        s.overdueCount(late),
                        color: onAccent.withValues(alpha: .16),
                        onColor: onAccent,
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                figure(
                  '$open',
                  s.openTasks,
                  onAccent,
                  onAccent.withValues(alpha: .8),
                ),
              ],
            ),
          );
    final right = leave == null
        ? null
        : Tap(
            onTap: onLeave,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              decoration: BoxDecoration(
                color: d.card,
                borderRadius: BorderRadius.circular(left == null ? 28 : 24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      chip(
                        Iconsax.airplane_outline,
                        d.accentSoft,
                        d.onAccentSoft,
                      ),
                      const Spacer(),
                      Icon(
                        Iconsax.arrow_right_3_outline,
                        size: 18,
                        color: d.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  figure(HrData.days(leave!), s.leaveDaysLeft, d.ink, d.muted),
                ],
              ),
            ),
          );
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: d.isDark ? d.accent : const Color(0xFF4F46E5),
        borderRadius: BorderRadius.circular(30),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (left != null) Expanded(child: left),
            if (right != null) Expanded(child: right),
          ],
        ),
      ),
    );
  }
}

/// A request waiting on this person: who, what, and the two answers.
class _AskRow extends StatelessWidget {
  const _AskRow({
    super.key,
    required this.ask,
    required this.deciding,
    required this.locked,
    required this.onDecide,
  });

  final LeaveAsk ask;
  final String? deciding;
  final bool locked;
  final ValueChanged<bool> onDecide;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final fmt = DateFormat(lang == 'zh' ? 'M月d日' : 'd MMM', lang);
    final from = ask.from, to = ask.to;
    final dates = from == null
        ? ''
        : to == null || sameDay(from, to)
        ? fmt.format(from)
        : '${fmt.format(from)} – ${fmt.format(to)}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          PersonDisc(name: ask.person, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ask.person,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.strong(d).copyWith(fontSize: 16),
                ),
                Text(
                  [ask.type, dates].where((x) => x.isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.small(d),
                ),
                if (ask.reason.isNotEmpty)
                  Text(
                    ask.reason,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.small(d).copyWith(color: d.ink),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          RoundAction(
            label: s.decline,
            busy: deciding == 'decline',
            onPressed: locked ? null : () => onDecide(false),
            child: MarkIcon(Mark.cross, color: d.ink),
          ),
          const SizedBox(width: 8),
          RoundAction(
            label: s.approve,
            filled: true,
            busy: deciding == 'approve',
            onPressed: locked ? null : () => onDecide(true),
            child: MarkIcon(Mark.check, color: d.onAccent, size: 20),
          ),
        ],
      ),
    );
  }
}

class _DueTile extends StatelessWidget {
  const _DueTile({required this.task});

  final DueTask task;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final hue = Deck.appHue(Pm.appId, Deck.brightnessOf(context));
    final late = Deck.of(context).isDark
        ? const Color(0xFFFCA5A5)
        : const Color(0xFFB91C1C);
    return Surface(
      color: d.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: d.faint),
      ),
      child: Tap(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(
          context,
        ).push(deckRoute(builder: (_) => TaskPage(taskId: task.id))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                task.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: DeckText.strong(d).copyWith(height: 1.25),
              ),
              const SizedBox(height: 2),
              Text(
                task.late
                    ? [
                        s.overdue,
                        task.project,
                      ].where((x) => x.isNotEmpty).join(' · ')
                    : task.project,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DeckText.small(d).copyWith(
                  fontSize: 12,
                  color: task.late ? late : d.muted,
                  fontWeight: task.late ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              if (task.steps > 0) ...[
                const Spacer(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: DeckBar(
                          value: task.stepsDone / task.steps,
                          minHeight: 5,
                          backgroundColor: d.sunk,
                          color: hue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${task.stepsDone}/${task.steps}',
                      style: DeckText.small(d).copyWith(
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
