// Notifications. They are worked out from what is waiting and what is
// due, each time the page opens; nothing is stored or pushed. Gathered
// by what there is to do about them, with many about one subject said
// in one line and their age a quiet word on each row, and paged on the
// phone: the reads behind them each stop at a limit, so there
// is no longer list on the server to ask a page of.
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/payslip_page.dart';
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/hr/self_parts.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/base/flat.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/home/inbox_list.dart';
import 'package:elvendb/home/needs_page.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class InboxPage extends StatefulWidget {
  const InboxPage({super.key, required this.feed});

  /// What Home had read; the page starts from it and reads again
  /// after anything opened from it.
  final HomeFeed feed;

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  late HomeFeed _feed = widget.feed;
  late List<Note> _notes = InboxList.gather(_feed, fxNow());

  /// The folded lines opened in place, by their keys.
  final _open = <String>{};

  static const _key = 'topic';

  static NoteTopic? _of(PageAsk ask) {
    final name = ask.filters[_key];
    for (final t in NoteTopic.values) {
      if (t.name == name) return t;
    }
    return null;
  }

  NoteTopic? _topic;

  // The shared pager and chips, turning pages of a list that is
  // already here: each "read" is a cut of it.
  late final _paged = PagedController<InboxEntry>(
    load: (ask, {required total}) async =>
        InboxList.page(InboxList.entries(_notes, topic: _of(ask)), ask),
  );

  @override
  void initState() {
    super.initState();
    _paged.addListener(_drawn);
    _paged.start();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  void _drawn() {
    if (mounted) setState(() {});
  }

  /// Reads what waits and what is due again, and cuts the page anew.
  Future<void> _reload() async {
    final feed = kDemo
        ? await Demo.read(() => Demo.base ? HomeFeed() : Demo.feed())
        : await HomeFeed.load();
    if (!mounted) return;
    final notes = InboxList.gather(feed, fxNow());
    // A topic whose last notification has gone has no chip to stand on.
    final gone = _topic != null && !notes.any((n) => n.kind.topic == _topic);
    setState(() {
      _feed = feed;
      _notes = notes;
      if (gone) _topic = null;
    });
    if (gone) {
      await _paged.setFilter(_key, null);
    } else {
      await _paged.refresh();
    }
  }

  void _pick(NoteTopic? topic) {
    setState(() => _topic = topic);
    _paged.setFilter(_key, topic?.name);
  }

  /// Opens what a notification is about, and reads again on the way
  /// back: it may have been dealt with there.
  Future<void> _go(Widget page) async {
    await Navigator.of(context).push(deckRoute(builder: (_) => page));
    if (mounted) await _reload();
  }

  void _tap(Note n) => _go(switch (n.kind) {
    // A request is answered on the page of what waits.
    NoteKind.leave ||
    NoteKind.remote => NeedsPage(kind: n.kind.need, counts: _feed.counts),
    NoteKind.approval => LoanPage(
      loanId: (n.item as Loan).id,
      loan: n.item as Loan,
    ),
    NoteKind.payslip => PayslipPage(slip: n.item as Payslip),
    NoteKind.taskLate ||
    NoteKind.taskToday => TaskPage(taskId: (n.item as DueTask).id),
    NoteKind.loanLate ||
    NoteKind.loanDue => LoanPage(loanId: (n.item as LoanNote).id),
  });

  /// Many of a kind: those that wait on an answer open their page,
  /// where they can be answered; the rest open in place.
  void _tapBunch(InboxEntry e) {
    if (e.kind.need case final need?) {
      _go(NeedsPage(kind: need, counts: _feed.counts));
    } else {
      setState(() => _open.remove(e.key) || _open.add(e.key));
    }
  }

  (IconData, String) _mark(NoteKind kind) => switch (kind) {
    NoteKind.leave || NoteKind.remote => (Iconsax.calendar_1_outline, Hr.appId),
    NoteKind.payslip => (Iconsax.receipt_item_outline, Hr.appId),
    NoteKind.taskLate ||
    NoteKind.taskToday => (Iconsax.note_2_outline, Pm.appId),
    NoteKind.approval ||
    NoteKind.loanLate ||
    NoteKind.loanDue => (Iconsax.wallet_1_outline, Fx.appId),
  };

  /// Who or what a notification is about, in a word or two.
  String _who(Note n) => switch (n.item) {
    final LeaveAsk a => a.person,
    final Loan l => l.borrower,
    final LoanNote l => l.borrower,
    final DueTask t => t.title,
    _ => '',
  };

  (String, String) _words(BuildContext context, Note n) {
    final s = S.of(context);
    String join(Iterable<String> parts) =>
        parts.where((x) => x.isNotEmpty).join(' · ');
    switch (n.item) {
      case final LeaveAsk a:
        return (
          a.remote
              ? s.asksForRemote(a.person, a.days.round())
              : s.asksForLeave(a.person, HrData.days(a.days), a.days),
          join([a.type, a.reason]),
        );
      case final Loan l:
        return (
          s.finAsksApproval(l.borrower),
          join([
            if (l.principal ?? l.amount case final sum?) fxMoney(sum),
            l.account,
          ]),
        );
      case final Payslip slip:
        return (
          s.hrPayslipReady(payPeriod(context, slip)),
          payWhen(context, slip),
        );
      case final DueTask t:
        // Its section says whether it is late or due today.
        return (t.title, t.project);
      case final LoanNote l:
        return (
          l.late ? s.finLoanOverdue(l.borrower) : s.finRepayDue(l.borrower),
          join([if (l.amount != null) fxMoney(l.amount), l.account]),
        );
    }
    return ('', '');
  }

  String _foldTitle(S s, InboxEntry e) {
    final n = e.notes.length;
    return switch (e.kind) {
      NoteKind.leave => s.inboxLeaveFold(n),
      NoteKind.remote => s.inboxRemoteFold(n),
      NoteKind.approval => s.inboxApprovalFold(n),
      // Their section says whether they are late or due today.
      NoteKind.taskLate || NoteKind.taskToday => s.inboxTasksFold(n, e.project),
      NoteKind.loanLate => s.inboxLoansLateFold(n),
      NoteKind.loanDue => s.inboxLoansDueFold(n),
      NoteKind.payslip => s.hrPayslips,
    };
  }

  /// What a folded line holds: the tasks by name, the people by name
  /// with the first two said and the rest counted, and for repayments
  /// what they come to.
  String _foldSub(BuildContext context, InboxEntry e) {
    final s = S.of(context);
    final comma = Localizations.localeOf(context).languageCode == 'zh'
        ? '、'
        : ', ';
    if (e.kind.topic == NoteTopic.tasks) {
      return [for (final n in e.notes) _who(n)].join(comma);
    }
    // Someone with several is named once, with how many.
    final times = <String, int>{};
    for (final n in e.notes) {
      times[_who(n)] = (times[_who(n)] ?? 0) + 1;
    }
    final said = [
      for (final MapEntry(key: name, value: count) in times.entries.take(2))
        count > 1 ? '$name ×$count' : name,
    ].join(comma);
    final more = times.length - 2;
    final names = more > 0 ? s.inboxAndMore(said, more) : said;
    if (e.kind.need != null) return names;
    final sums = [
      for (final n in e.notes)
        if (n.item case LoanNote(:final amount?)) amount,
    ];
    return [
      if (sums.isNotEmpty) fxMoney(sums.reduce((a, b) => a + b)),
      names,
    ].join(' · ');
  }

  /// How long a notification has waited or been late, in a word or
  /// two. Nothing for what is due today, which its heading says, nor
  /// for a payslip, which says its own day.
  String _age(S s, Note n) {
    final days = InboxList.daysSince(n.at, fxNow());
    return switch (n.kind.section) {
      NoteSection.waiting => s.inboxAgo(days),
      NoteSection.overdue => s.pmDaysLate(days < 1 ? 1 : days),
      NoteSection.today || NoteSection.news => '',
    };
  }

  /// The same for a folded line: how far back its oldest goes.
  String _foldAge(S s, InboxEntry e) {
    final now = fxNow();
    final most = InboxList.daysSince(e.notes.first.at, now);
    final least = InboxList.daysSince(e.notes.last.at, now);
    return switch (e.section) {
      NoteSection.waiting => most == 0 ? s.inboxAgo(0) : s.inboxOldest(most),
      NoteSection.overdue =>
        most == least ? _age(s, e.notes.first) : s.inboxUpToLate(most),
      NoteSection.today || NoteSection.news => '',
    };
  }

  String _sectionName(S s, NoteSection section) => switch (section) {
    NoteSection.waiting => s.inboxWaiting,
    NoteSection.overdue => s.inboxOverdue,
    NoteSection.today => s.inboxDueToday,
    NoteSection.news => s.inboxForYou,
  };

  /// A row's mark. One [within] an opened fold is smaller, in the same
  /// place, so its rows read as the fold's own and not as its
  /// neighbours.
  Widget _disc(NoteKind kind, {Widget? child, bool within = false}) {
    final b = Deck.brightnessOf(context);
    final (icon, app) = _mark(kind);
    final hue = Deck.appHue(app, b);
    final size = within ? 30.0 : FlatRow.tile;
    return SizedBox(
      width: FlatRow.tile,
      height: FlatRow.tile,
      child: Center(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hue.withValues(alpha: .12),
            shape: BoxShape.circle,
          ),
          child: child ?? Icon(icon, size: within ? 16 : 22, color: hue),
        ),
      ),
    );
  }

  /// A row's words. [age] keeps to the right of the second line, so
  /// the ages run down the page as one quiet column and the title has
  /// the whole width.
  Widget _text(String title, String sub, {String age = '', bool late = false}) {
    final d = Deck.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: FlatText.title(d),
        ),
        if (sub.isNotEmpty || age.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlatText.sub(d),
                ),
              ),
              if (age.isNotEmpty) ...[
                const SizedBox(width: 12),
                Text(
                  age,
                  maxLines: 1,
                  // What is late is said in the warm note, like
                  // anything late elsewhere.
                  style: FlatText.sub(
                    d,
                  ).copyWith(color: late ? d.warm : d.muted),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _noteRow(Note n, {required bool rule, bool within = false}) {
    final (title, sub) = _words(context, n);
    return FlatRow(
      key: ValueKey('${n.kind.name} ${n.id}'),
      rule: rule,
      leading: _disc(n.kind, within: within),
      trailing: const FlatChevron(),
      onTap: () => _tap(n),
      child: _text(
        title,
        sub,
        age: _age(S.of(context), n),
        late: n.kind.section == NoteSection.overdue,
      ),
    );
  }

  Widget _entry(BuildContext context, InboxEntry e) {
    final d = Deck.of(context);
    final s = S.of(context);
    final rows = _paged.rows ?? const <InboxEntry>[];
    // A heading where the section changes, and at the top of each page.
    final head = InboxList.heads(rows, rows.indexOf(e));
    final open = e.folded && _open.contains(e.key);
    final hue = Deck.appHue(_mark(e.kind).$2, Deck.brightnessOf(context));
    return Column(
      key: ValueKey(e.key),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (head)
          // With how many it holds in all, on whichever page.
          DeckSection(
            _sectionName(s, e.section),
            trailing: countText(
              InboxList.sections(_notes, topic: _topic)[e.section] ?? 0,
            ),
          ),
        if (!e.folded)
          _noteRow(e.notes.single, rule: !head)
        else
          FlatRow(
            rule: !head,
            // How many, in the place of the kind's icon.
            leading: _disc(
              e.kind,
              child: Text(
                countText(e.notes.length),
                style: DeckText.strong(d).copyWith(
                  fontSize: 16,
                  color: hue,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            trailing: e.kind.need != null
                ? const FlatChevron()
                : Semantics(
                    label: open ? s.inboxHide : s.inboxShowAll,
                    child: AnimatedRotation(
                      turns: open ? .5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        Iconsax.arrow_down_1_outline,
                        size: 16,
                        color: d.muted,
                      ),
                    ),
                  ),
            onTap: () => _tapBunch(e),
            child: _text(
              _foldTitle(s, e),
              _foldSub(context, e),
              age: _foldAge(s, e),
              late: e.section == NoteSection.overdue,
            ),
          ),
        if (e.folded)
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final n in e.notes)
                        _noteRow(n, rule: true, within: true),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
      ],
    );
  }

  String _topicName(S s, NoteTopic t) => switch (t) {
    NoteTopic.leave => s.leave,
    NoteTopic.remote => s.remoteWork,
    NoteTopic.tasks => s.pmTasks,
    NoteTopic.loans => s.finLoans,
    NoteTopic.payslips => s.hrPayslips,
  };

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final counts = InboxList.counts(_notes);
    final topics = [
      for (final t in NoteTopic.values)
        if (counts.containsKey(t)) t,
    ];

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(),
            Expanded(
              child: PagedDock<InboxEntry>(
                controller: _paged,
                onRefresh: _reload,
                header: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                  child: Semantics(
                    header: true,
                    child: Text(s.notifications, style: DeckText.headline(d)),
                  ),
                ),
                section: PagedSection<InboxEntry>(
                  controller: _paged,
                  skeleton: const BoneRows(count: 8, disc: true),
                  // One kind of news needs no choosing between.
                  filters: topics.length < 2
                      ? null
                      : DeckChips<NoteTopic?>(
                          title: s.notifications,
                          value: _topic,
                          onChanged: _pick,
                          choices: [
                            // "All" has lines folded together, so a
                            // count of it would not match its pager.
                            ChipChoice(null, s.pgAll),
                            for (final t in topics)
                              ChipChoice(
                                t,
                                _topicName(s, t),
                                count: countText(counts[t]!),
                              ),
                          ],
                        ),
                  empty: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      s.nothingNew,
                      style: DeckText.body(d).copyWith(color: d.muted),
                    ),
                  ),
                  itemBuilder: _entry,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
