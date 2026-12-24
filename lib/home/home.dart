import 'dart:async';

// Home: the things that need this person, one card at a time with the
// action on the card, then what is due today.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/base/base_board.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/chat/chats_page.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/apps/hr/leave_actions.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/apps/hr/people_page.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/projects/work_page.dart' show workToday;
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/home/inbox.dart';
import 'package:elvendb/home/search_page.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:elvendb/ui/tide.dart';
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

  // Needs you shows its first few; the rest open on request.
  static const _fewNeeds = 5;
  bool _allNeeds = false;
  bool _clocking = false;
  int _at = 0;
  String? _deciding;

  @override
  void initState() {
    super.initState();
    _load();
    // A payment or an approval made on another page moves what Home
    // says about loans.
    MoneyRepo.changes.addListener(_load);
    SelfRepo.changes.addListener(_payslipNews);
    PeopleRepo.latest.addListener(_adopt);
  }

  /// A read of the people made elsewhere (clocking in from Me) moves
  /// the day shown here too.
  void _adopt() {
    final got = PeopleRepo.latest.value;
    if (mounted && got != null && _feed != null && !identical(got, _people)) {
      setState(() => _people = got);
    }
  }

  /// A payslip that has been opened is no longer news: the bell and
  /// the notifications drop it without the whole feed being read again.
  Future<void> _payslipNews() async {
    final asked = _asked;
    final slip = await SelfRepo.fresh();
    final feed = _feed;
    if (!mounted || asked != _asked || feed == null) return;
    if (slip?.id == feed.payslip?.id) return;
    setState(() => _feed = feed.withPayslip(slip));
  }

  @override
  void dispose() {
    MoneyRepo.changes.removeListener(_load);
    SelfRepo.changes.removeListener(_payslipNews);
    PeopleRepo.latest.removeListener(_adopt);
    super.dispose();
  }

  /// A loan waiting to be approved is read first: it opens, and the
  /// approving is done there.
  Future<void> _openLoan(Loan loan) async {
    final before = MoneyRepo.changes.value;
    await Navigator.of(context).push(
      deckRoute(
        builder: (_) => LoanPage(loanId: loan.id, loan: loan),
      ),
    );
    // Something done to it has already had Home read again; coming
    // back from only looking reads once, as from any other page.
    if (mounted && MoneyRepo.changes.value == before) _load();
  }

  /// Counts the reads, so an answer to an older one is dropped.
  int _asked = 0;

  Future<void> _load() async {
    final asked = ++_asked;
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
    if (!mounted || asked != _asked) return;
    setState(() {
      _feed = feed;
      _people = people;
      _work = work;
      _at = _at.clamp(0, feed.asks.isEmpty ? 0 : feed.asks.length - 1);
    });
  }

  void _drop(LeaveAsk ask) {
    final feed = _feed!.without(ask);
    final left = feed.asks;
    setState(() {
      _feed = feed;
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
    final base =
        !hasApp(Hr.appId) &&
        !hasApp(Pm.appId) &&
        !(hasApp(Fx.appId) && MoneyRepo.access.enter);
    final today = DateFormat(
      lang == 'zh' ? 'M月d日 EEEE' : 'EEEE, d MMMM',
      lang,
    ).format(now);
    // Family name first for CJK, so the whole name; else the first name.
    final full = me?.displayName ?? '';
    final latin = RegExp(r'^[\x00-\u024F]+$').hasMatch(full);
    final first = (me?.firstname ?? '').trim();
    final name = latin && first.isNotEmpty ? first : full;
    // The greeting around the name, so the name can stand out from it.
    const slot = '\u0001';
    final hello =
        (now.hour < 12
                ? s.goodMorning(slot)
                : now.hour < 18
                ? s.goodAfternoon(slot)
                : s.goodEvening(slot))
            .split(slot);
    final kinds = people?.kinds.where((k) => k.limited).toList() ?? const [];
    final late =
        work?.tasks.where((t) => t.bucket(workToday()) == 'late').length ?? 0;
    // Lending: the day's dues lead the page when no clock does; beside
    // a clock they are one more tile.
    final book = feed?.money?.book;
    final slab = people != null && people.everyone.isNotEmpty;
    const lateLists = [
      LoanList.overdue,
      LoanList.highRisk,
      LoanList.defaulted,
      LoanList.delinquent,
    ];
    final lateLoans = book == null
        ? 0
        : lateLists.fold<int>(0, (n, l) => n + book.count(l));
    final stats = (work != null ? 1 : 0) + (kinds.isNotEmpty ? 1 : 0);
    void toMoney() => widget.onTab?.call('money');
    final fxHue = Deck.appHue(Fx.appId, Deck.brightnessOf(context));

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
                // Where this is, with what is waiting across from it.
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: d.accent.withValues(alpha: d.isDark ? .2 : .1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Iconsax.buildings_bold,
                        size: 18,
                        color: d.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        Core.instance.container.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.strong(
                          d,
                        ).copyWith(fontSize: 14, height: 1.25),
                      ),
                    ),
                    const SizedBox(width: 12),
                    RoundAction(
                      label: s.searchHome,
                      size: _Bell.size,
                      onPressed: () => Navigator.of(
                        context,
                      ).push(deckRoute(builder: (_) => const SearchPage())),
                      child: Icon(
                        Iconsax.search_normal_1_outline,
                        size: 21,
                        color: d.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // ElvenAI, for those whose plan and role include it.
                    if (ChatUsage.offered) ...[
                      RoundAction(
                        label: s.elvenAi,
                        size: _Bell.size,
                        onPressed: () => openElvenAI(context),
                        child: Icon(
                          Iconsax.magic_star_outline,
                          size: 22,
                          color: d.ink,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (feed != null)
                      _Bell(
                        label: s.notifications,
                        unread:
                            feed.asks.isNotEmpty ||
                            feed.due.isNotEmpty ||
                            feed.loans.isNotEmpty ||
                            feed.approvals.isNotEmpty ||
                            feed.payslip != null,
                        onPressed: () => Navigator.of(context).push(
                          deckRoute(builder: (_) => InboxPage(feed: feed)),
                        ),
                      )
                    else
                      const SizedBox(height: _Bell.size),
                  ],
                ),
                const SizedBox(height: 22),
                Text(today, style: DeckText.small(d).copyWith(fontSize: 14)),
                const SizedBox(height: 3),
                Semantics(
                  header: true,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: hello.first,
                          style: TextStyle(color: d.muted),
                        ),
                        TextSpan(text: name),
                        if (hello.length > 1)
                          TextSpan(
                            text: hello.last,
                            style: TextStyle(color: d.muted),
                          ),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.title(
                      d,
                    ).copyWith(fontSize: 28, letterSpacing: -.9),
                  ),
                ),
                const SizedBox(height: 20),
                if (feed == null)
                  const Padding(
                    padding: EdgeInsets.only(top: 140),
                    child: DeckLoading(),
                  )
                else ...[
                  if (slab) ...[
                    _Today(people: people, busy: _clocking, onClock: _clock),
                    const SizedBox(height: 12),
                  ] else if (book != null) ...[
                    MoneyHero(book: book, onTap: toMoney),
                    const SizedBox(height: 12),
                  ],
                  // Beside a clock, lending only joins this row to fill a
                  // gap in it; on its own it would leave the row empty.
                  if (work != null ||
                      kinds.isNotEmpty ||
                      (book != null && !slab)) ...[
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (work != null)
                            Expanded(
                              child: _Stat(
                                icon: Iconsax.note_2_outline,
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
                          // A tile of lending fills a row that would
                          // otherwise be one short, or empty.
                          if (book != null && slab && stats == 1) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: _Stat(
                                icon: Iconsax.wallet_1_outline,
                                hue: fxHue,
                                figure: fxMoney(book.amountDue),
                                label: s.finDueFromLoans,
                                note: lateLoans > 0
                                    ? s.overdueCount(lateLoans)
                                    : null,
                                onTap: toMoney,
                              ),
                            ),
                          ],
                          if (book != null && !slab && stats != 2) ...[
                            if (stats == 1) const SizedBox(width: 12),
                            Expanded(
                              child: _Stat(
                                icon: Iconsax.danger_outline,
                                hue: fxHue,
                                figure: book.said(lateLists),
                                label: s.finLateLoans,
                                onTap: toMoney,
                              ),
                            ),
                            if (stats == 0) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: _Stat(
                                  // The hourglass is for what waits,
                                  // here as on the Money page.
                                  icon: Iconsax.timer_outline,
                                  hue: fxHue,
                                  figure: book.said(const [
                                    LoanList.approved,
                                    LoanList.pending,
                                  ]),
                                  label: s.finWaiting,
                                  onTap: toMoney,
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (book != null && slab && stats != 1) ...[
                    _MoneyRow(
                      amount: fxMoney(book.amountDue),
                      late: lateLoans,
                      onTap: toMoney,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (feed.asks.isNotEmpty || feed.approvals.isNotEmpty) ...[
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
                                // A disc for a figure or two; "100+"
                                // draws it out into a pill.
                                constraints: const BoxConstraints(minWidth: 26),
                                height: 26,
                                padding: EdgeInsets.symmetric(
                                  horizontal: feed.waiting.length > 2 ? 9 : 0,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: d.ink,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Text(
                                  feed.waiting,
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
                                for (final a in feed.asks.take(
                                  _allNeeds ? feed.asks.length : _fewNeeds,
                                ))
                                  _AskRow(
                                    key: ValueKey(a.id),
                                    ask: a,
                                    deciding: _busyId == a.id
                                        ? _deciding
                                        : null,
                                    locked: _deciding != null,
                                    onDecide: (ok) => _decide(a, ok),
                                  ),
                                for (final l in feed.approvals.take(
                                  _allNeeds
                                      ? feed.approvals.length
                                      : (_fewNeeds - feed.asks.length).clamp(
                                          0,
                                          _fewNeeds,
                                        ),
                                ))
                                  _LoanAskRow(
                                    key: ValueKey('loan ${l.id}'),
                                    loan: l,
                                    onTap: () => _openLoan(l),
                                  ),
                                if (feed.asks.length + feed.approvals.length >
                                    _fewNeeds)
                                  Semantics(
                                    button: true,
                                    label: s.seeAll,
                                    child: Tap(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => setState(
                                        () => _allNeeds = !_allNeeds,
                                      ),
                                      child: SizedBox(
                                        height: 44,
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            if (!_allNeeds) ...[
                                              Text(
                                                s.seeAll,
                                                style: DeckText.small(d)
                                                    .copyWith(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: d.accent,
                                                    ),
                                              ),
                                              const SizedBox(width: 6),
                                            ],
                                            RotatedBox(
                                              quarterTurns: _allNeeds ? 2 : 0,
                                              child: Icon(
                                                Iconsax.arrow_down_1_outline,
                                                size: 16,
                                                color: d.accent,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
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
                      work == null &&
                      book == null) ...[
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
                    if (work != null)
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
                      feed.loans.isEmpty &&
                      feed.approvals.isEmpty &&
                      lateLoans == 0 &&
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

/// The way to the inbox. The icon carries a small ring at its corner;
/// it fills red when something is waiting.
class _Bell extends StatelessWidget {
  const _Bell({
    required this.label,
    required this.unread,
    required this.onPressed,
  });

  final String label;
  final bool unread;
  final VoidCallback onPressed;

  static const size = 44.0;
  static const _icon = 22.0;

  // The ring's place in the glyph, in the font's 1024 units.
  static const _left = 651 / 1024;
  static const _top = 53 / 1024;
  static const _wide = 320 / 1024;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Surface(
        color: d.card,
        shape: CircleBorder(side: BorderSide(color: d.faint)),
        child: Tap(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: SizedBox(
                width: _icon,
                height: _icon,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      Iconsax.notification_circle_outline,
                      size: _icon,
                      color: d.ink,
                    ),
                    if (unread)
                      Positioned(
                        left: _icon * _left,
                        top: _icon * _top,
                        child: Container(
                          width: _icon * _wide,
                          height: _icon * _wide,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEF4444),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The day so far on the app's dark slab, over the sea of light: the
/// clock, the person's own state, and who else is in.
class _Today extends StatefulWidget {
  const _Today({
    required this.people,
    required this.busy,
    required this.onClock,
  });

  final People people;
  final bool busy;
  final VoidCallback onClock;

  @override
  State<_Today> createState() => _TodayState();
}

class _TodayState extends State<_Today> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    const on = Color(0xFFFFFFFF);
    final quiet = on.withValues(alpha: .66);
    final people = widget.people;
    final clock = people.clock;
    final now = DateTime.now();
    final t = DateFormat('HH:mm');
    final inNow = people.present;

    const big = TextStyle(
      fontSize: 48,
      height: 1,
      fontWeight: FontWeight.w500,
      letterSpacing: -2.2,
      color: on,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    final unit = TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w500,
      letterSpacing: -.2,
      color: quiet,
    );
    Widget span(Duration worked) => Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '${worked.inHours}'),
          TextSpan(text: ' ${s.hUnit} ', style: unit),
          TextSpan(text: '${worked.inMinutes % 60}'.padLeft(2, '0')),
          TextSpan(text: ' ${s.mUnit}', style: unit),
        ],
      ),
      style: big,
    );

    final String label;
    final Widget figure;
    if (clock == null) {
      label = s.inToday;
      figure = Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '${inNow.length}'),
            TextSpan(text: ' / ${people.everyone.length}', style: unit),
          ],
        ),
        style: big,
      );
    } else if (clock.cameIn == null) {
      label = s.notClockedIn;
      figure = Text(t.format(now), style: big);
    } else if (clock.left == null) {
      label = s.inSince(t.format(clock.cameIn!));
      figure = span(now.difference(clock.cameIn!));
    } else {
      label = s.youLeft(t.format(clock.left!));
      figure = span(clock.left!.difference(clock.cameIn!));
    }

    final canClock = clock != null && clock.left == null;
    final coming = clock?.cameIn == null;
    final shown = inNow.take(4).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: d.slab,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 118,
              child: IgnorePointer(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00FFFFFF), Color(0xD9FFFFFF)],
                    stops: [0, .55],
                  ).createShader(r),
                  child: const Tide(dark: true),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: TextStyle(fontSize: 14, color: quiet),
                            ),
                            const SizedBox(height: 10),
                            figure,
                          ],
                        ),
                      ),
                      if (canClock)
                        Semantics(
                          button: true,
                          child: Tap(
                            onTap: widget.busy ? null : widget.onClock,
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: coming ? on : on.withValues(alpha: .14),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.busy)
                                    SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: DeckRing(
                                        strokeWidth: 2,
                                        color: coming ? d.slab : on,
                                      ),
                                    )
                                  else
                                    Icon(
                                      coming
                                          ? Iconsax.login_outline
                                          : Iconsax.logout_outline,
                                      size: 18,
                                      color: coming ? d.slab : on,
                                    ),
                                  const SizedBox(width: 8),
                                  Text(
                                    coming ? s.clockIn : s.clockOut,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: coming ? d.slab : on,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 56),
                  Row(
                    children: [
                      if (shown.isNotEmpty) ...[
                        SizedBox(
                          width: 32.0 + (shown.length - 1) * 25,
                          height: 32,
                          child: Stack(
                            children: [
                              for (var i = 0; i < shown.length; i++)
                                Positioned(
                                  left: i * 25.0,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: d.slab,
                                      shape: BoxShape.circle,
                                    ),
                                    child: PersonDisc(
                                      name: shown[i].name,
                                      size: 28,
                                      solid: true,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          [
                            s.peopleIn(inNow.length, people.everyone.length),
                            if (people.away.isNotEmpty)
                              s.awayCount(people.away.length),
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: on,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One number that matters, with what it counts.
class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.hue,
    required this.figure,
    required this.label,
    this.note,
    this.of,
    this.onTap,
  });

  final IconData icon;
  final Color hue;
  final String figure;
  final String label;

  /// Words that need a look, on the warm note.
  final String? note;

  /// The whole the figure is part of.
  final String? of;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Tap(
      onTap: onTap,
      child: Tray(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: hue.withValues(alpha: d.isDark ? .2 : .1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 19, color: hue),
                ),
                const Spacer(),
                if (note != null)
                  DeckPill(note!, color: d.warmSoft, onColor: d.onWarmSoft)
                else if (onTap != null)
                  Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
              ],
            ),
            const SizedBox(height: 18),
            // An amount of money can be wider than the tile.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: figure),
                    if (of != null)
                      TextSpan(
                        text: ' / $of',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -.2,
                          color: d.muted,
                        ),
                      ),
                  ],
                ),
                style: TextStyle(
                  fontSize: 34,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -1.4,
                  color: d.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(label, style: DeckText.small(d)),
          ],
        ),
      ),
    );
  }
}

/// Lending in one line, beside the other tiles: what falls due today
/// and how many loans are late. Opens Money.
class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    required this.amount,
    required this.late,
    required this.onTap,
  });

  final String amount;
  final int late;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Tray(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Row(
            children: [
              HueDisc(
                icon: Iconsax.wallet_1_outline,
                hue: Deck.appHue(Fx.appId, Deck.brightnessOf(context)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Figure(amount, size: 22),
                    const SizedBox(height: 3),
                    Text(s.finDueFromLoans, style: DeckText.small(d)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (late > 0)
                DeckPill(
                  s.overdueCount(late),
                  color: d.warmSoft,
                  onColor: d.onWarmSoft,
                ),
              const SizedBox(width: 6),
              Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
            ],
          ),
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
          PersonDisc(name: ask.person, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ask.person,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.strong(
                    d,
                  ).copyWith(fontSize: 16, height: 1.25),
                ),
                if (dates.isNotEmpty)
                  Text(
                    dates,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.small(d).copyWith(color: d.ink),
                  ),
                Text(
                  [
                    ask.remote ? S.of(context).remoteWork : ask.type,
                    ask.reason,
                  ].where((x) => x.isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.small(d),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          RoundAction(
            label: s.decline,
            busy: deciding == 'decline',
            size: 40,
            onPressed: locked ? null : () => onDecide(false),
            child: MarkIcon(Mark.cross, color: d.ink, size: 16),
          ),
          const SizedBox(width: 8),
          RoundAction(
            label: s.approve,
            filled: true,
            busy: deciding == 'approve',
            size: 40,
            color: d.slab,
            onPressed: locked ? null : () => onDecide(true),
            child: MarkIcon(
              Mark.check,
              color: const Color(0xFFFFFFFF),
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}

/// A loan waiting on this person's approval: who asks and for how much.
/// It opens the loan; nothing is approved from here.
class _LoanAskRow extends StatelessWidget {
  const _LoanAskRow({super.key, required this.loan, required this.onTap});

  final Loan loan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final sum = loan.principal ?? loan.amount;
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              BorrowerDisc(loan: loan),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loan.borrower,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.strong(
                        d,
                      ).copyWith(fontSize: 16, height: 1.25),
                    ),
                    Text(
                      [
                        if (sum != null) fxMoney(sum),
                        s.finLoanToApprove,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.small(d).copyWith(
                        color: d.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    // The account has the line to itself: its number
                    // is what tells two loans apart.
                    if (loan.account.isNotEmpty)
                      Text(
                        loan.account,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Level with the two round answers of the rows above.
              SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Iconsax.arrow_right_3_outline,
                  size: 18,
                  color: d.muted,
                ),
              ),
            ],
          ),
        ),
      ),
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
    final d = Deck.of(context);
    final s = S.of(context);
    final today = workToday();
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
                  Expanded(child: _tile(shown[i], today)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < shown.length
                        ? _tile(shown[i + 1], today)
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
                  style: DeckText.small(d).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: d.accent,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

Widget _tile(WorkTask t, DateTime today) => _DueTile(
  task: DueTask(
    id: t.id,
    title: t.title,
    project: t.project,
    late: t.bucket(today) == 'late',
    stepsDone: t.stepsDone,
    steps: t.steps,
  ),
  due: t.due,
);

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

class _DueTile extends StatelessWidget {
  const _DueTile({required this.task, this.due});

  final DueTask task;

  /// The day it is due, for a task that is not due yet.
  final DateTime? due;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final hue = Deck.appHue(Pm.appId, Deck.brightnessOf(context));
    final lang = Localizations.localeOf(context).languageCode;
    final late = Deck.of(context).isDark
        ? const Color(0xFFFCA5A5)
        : const Color(0xFFB91C1C);
    return Surface(
      color: d.card,
      shadows: d.lift,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Tap(
        borderRadius: BorderRadius.circular(18),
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
              if (due != null && !task.late) ...[
                const SizedBox(height: 8),
                Text(
                  DateFormat(
                    lang == 'zh' ? 'M月d日' : 'd MMM',
                    lang,
                  ).format(due!),
                  style: DeckText.small(d).copyWith(
                    fontSize: 12,
                    color: d.ink,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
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
