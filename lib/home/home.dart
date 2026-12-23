// Home: the things that need this person, one card at a time with the
// action on the card, then what is due today.
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/apps/hr/keys.dart';
import 'package:elvendb_mobile/apps/hr/leave_actions.dart';
import 'package:elvendb_mobile/apps/hr/pages/data.dart';
import 'package:elvendb_mobile/apps/hr/people_page.dart';
import 'package:elvendb_mobile/apps/hr/people_repo.dart';
import 'package:elvendb_mobile/home/inbox.dart';
import 'package:elvendb_mobile/ui/iconsax.dart';
import 'package:elvendb_mobile/ui/tide.dart';
import 'package:elvendb_mobile/apps/projects/keys.dart';
import 'package:elvendb_mobile/apps/projects/task_page.dart';
import 'package:elvendb_mobile/dev/demo.dart';
import 'package:elvendb_mobile/home/feed.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  HomeFeed? _feed;
  People? _people;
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
    if (!mounted) return;
    setState(() {
      _feed = feed;
      _people = people;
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
    final go = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: d.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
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
      ),
    );
    return go == true;
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final me = Core.instance.current;
    final feed = _feed;
    final lang = Localizations.localeOf(context).languageCode;
    final today = DateFormat(
      lang == 'zh' ? 'M月d日 EEE' : 'EEE d MMM',
      lang,
    ).format(DateTime.now());

    final people = _people;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        // The desktop's sea of light, low on the page.
        if (_feed != null && _feed!.asks.isEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 260,
            child: IgnorePointer(
              child: Opacity(
                opacity: dark ? .5 : .55,
                child: Tide(dark: dark),
              ),
            ),
          ),
        SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: d.accent,
            backgroundColor: d.card,
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
              children: [
                Row(
                  children: [
                    PersonDisc(name: me?.displayName ?? ''),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me?.displayName ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.strong(d),
                          ),
                          Text(
                            '${Core.instance.container.name} · $today',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.small(d).copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (feed != null)
                      Stack(
                        children: [
                          RoundButton(
                            icon: Iconsax.notification_outline,
                            label: s.notifications,
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => InboxPage(feed: feed),
                              ),
                            ),
                          ),
                          if (feed.asks.isNotEmpty || feed.due.isNotEmpty)
                            Positioned(
                              top: 10,
                              right: 11,
                              child: Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: d.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: d.card, width: 1.5),
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                if (feed == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 120),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: d.muted,
                        ),
                      ),
                    ),
                  )
                else ...[
                  Semantics(
                    header: true,
                    child: Text(
                      feed.asks.isEmpty
                          ? s.allClear
                          : s.thingsNeedYou(feed.asks.length),
                      style: DeckText.headline(d),
                    ),
                  ),
                  if (feed.asks.isEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      s.allClearSub,
                      style: DeckText.body(d).copyWith(color: d.muted),
                    ),
                  ] else ...[
                    const SizedBox(height: 14),
                    _Stack(
                      behind: feed.asks.length - 1 - _at,
                      onSwipe: (forward) => setState(() {
                        _at = (_at + (forward ? 1 : -1)).clamp(
                          0,
                          feed.asks.length - 1,
                        );
                      }),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 320),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0, .06),
                              end: Offset.zero,
                            ).animate(a),
                            child: child,
                          ),
                        ),
                        child: _AskCard(
                          key: ValueKey(feed.asks[_at].id),
                          ask: feed.asks[_at],
                          index: _at + 1,
                          count: feed.asks.length,
                          deciding: _deciding,
                          onDecide: (ok) => _decide(feed.asks[_at], ok),
                        ),
                      ),
                    ),
                  ],
                  if (feed.due.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(s.dueToday, style: DeckText.label(d)),
                    const SizedBox(height: 10),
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
                  if (people?.clock != null) ...[
                    const SizedBox(height: 12),
                    ClockCard(
                      day: people!.clock!,
                      onPressed: () async {
                        await clockNow(context, people.clock!);
                        _load();
                      },
                    ),
                  ],
                  if (people != null && people.away.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(s.awayToday, style: DeckText.label(d)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final a in people.away.take(4))
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: PersonDisc(name: a.name, size: 36),
                          ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            people.away
                                .map((a) => a.name)
                                .join(lang == 'zh' ? '、' : ', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.body(d).copyWith(color: d.muted),
                          ),
                        ),
                      ],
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

/// The card on top with the edges of the ones waiting behind it. A swipe
/// left or right moves through them.
class _Stack extends StatelessWidget {
  const _Stack({
    required this.child,
    required this.behind,
    required this.onSwipe,
  });

  final Widget child;
  final int behind;
  final ValueChanged<bool> onSwipe;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget edge(double inset, double top, double alpha) => Positioned(
      top: top,
      left: inset,
      right: inset,
      height: 40,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.lerp(d.ground, dark ? d.card : d.muted, alpha),
          borderRadius: BorderRadius.circular(26),
        ),
      ),
    );
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v.abs() > 200) onSwipe(v < 0);
      },
      child: Stack(
        children: [
          if (behind > 1) edge(28, 0, dark ? .45 : .16),
          if (behind > 0) edge(14, 8, dark ? .7 : .09),
          Padding(padding: const EdgeInsets.only(top: 16), child: child),
        ],
      ),
    );
  }
}

class _AskCard extends StatelessWidget {
  const _AskCard({
    super.key,
    required this.ask,
    required this.index,
    required this.count,
    required this.deciding,
    required this.onDecide,
  });

  final LeaveAsk ask;
  final int index, count;
  final String? deciding;
  final ValueChanged<bool> onDecide;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final fmt = DateFormat(lang == 'zh' ? 'M月d日 EEE' : 'EEE d MMM', lang);
    final from = ask.from, to = ask.to;
    final dates = from == null
        ? ''
        : to == null || DateUtils.isSameDay(from, to)
        ? fmt.format(from)
        : '${fmt.format(from)} – ${fmt.format(to)}';
    final whole = ask.days == ask.days.roundToDouble();
    return DeckCard(
      raised: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: Deck.appHue(Hr.appId, Theme.of(context).brightness),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.leaveRequest,
                  style: DeckText.label(d).copyWith(fontSize: 12),
                ),
              ),
              if (count > 1)
                Text(
                  s.positionOf(index, count),
                  style: DeckText.small(d).copyWith(
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            whole
                ? s.asksForDaysOff(ask.person, ask.days.toInt())
                : s.asksForTimeOff(ask.person, HrData.days(ask.days)),
            style: DeckText.title(d),
          ),
          const SizedBox(height: 10),
          Text(
            [ask.type, dates].where((x) => x.isNotEmpty).join(' · '),
            style: DeckText.small(d).copyWith(fontSize: 14),
          ),
          if (ask.reason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: d.sunk,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                ask.reason,
                style: DeckText.body(d).copyWith(fontSize: 14),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 10,
                child: DeckButton(
                  label: s.decline,
                  kind: DeckButtonKind.quiet,
                  busy: deciding == 'decline',
                  onPressed: deciding == 'approve'
                      ? null
                      : () => onDecide(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 14,
                child: DeckButton(
                  label: s.approve,
                  busy: deciding == 'approve',
                  onPressed: deciding == 'decline'
                      ? null
                      : () => onDecide(true),
                ),
              ),
            ],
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
    final hue = Deck.appHue(Pm.appId, Theme.of(context).brightness);
    final late = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFFCA5A5)
        : const Color(0xFFB91C1C);
    return Material(
      color: d.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: d.faint),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => TaskPage(taskId: task.id))),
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
                        child: LinearProgressIndicator(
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
