// Search from Home. Before anything is typed: what was opened and
// searched for lately, searches worth one tap, and things to do. Once
// something is typed: one list of everything found, the nearest first,
// each result drawn for what it is, with the best match on a card and
// the words that were understood as filters shown as chips.
import 'dart:async';

import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/loan_form_page.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/loans_page.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/payslips_page.dart';
import 'package:elvendb/apps/hr/people_page.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/person_page.dart';
import 'package:elvendb/apps/hr/remote_page.dart';
import 'package:elvendb/apps/projects/project_page.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/file_view.dart';
import 'package:elvendb/base/files_page.dart';
import 'package:elvendb/base/flat.dart';
import 'package:elvendb/base/pick.dart';
import 'package:elvendb/base/row_page.dart';
import 'package:elvendb/base/table_page.dart';
import 'package:elvendb/base/tables_page.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/chat/chat_page.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/home/needs_page.dart';
import 'package:elvendb/home/search_parse.dart';
import 'package:elvendb/home/search_parts.dart';
import 'package:elvendb/home/search_rank.dart';
import 'package:elvendb/home/search_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/me/about_page.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.feed, this.onTab});

  /// What Home had read, for the counts beside the searches worth one
  /// tap; nothing is read for them here.
  final HomeFeed? feed;

  /// Goes to one of the app's tabs.
  final ValueChanged<String>? onTab;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  Timer? _rest;

  late SearchAccess _can = HomeSearch.desk.access();

  /// The words the person took out of the filters, read as plain text.
  Set<String> _plain = const {};

  /// What the results on screen answer.
  SearchAsk _ask = const SearchAsk();
  String _sign = '';
  Listed _list = const Listed();

  /// The list was scrolled or pressed: nothing on it moves any more.
  bool _frozen = false;

  /// The kind the list is narrowed to.
  SearchScope? _chip;
  final _more = <SearchScope>{};
  final _pages = <SearchScope, int>{};
  final _tables = <DBTable>[];
  bool _paging = false;

  /// Typing is resting before the server is asked.
  bool _waiting = false;
  bool _running = false;
  int _asked = 0;
  int _failed = 0;

  /// Counts the searches, so an answer to an older one is dropped.
  int _gen = 0;

  late List<String> _recent = HomeSearch.recent();
  late List<Opened> _opened = HomeSearch.opened();
  late final _order = Rank.order(HomeSearch.uses());

  @override
  void initState() {
    super.initState();
    // Once the page has slid in, so the keyboard does not fight it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
    PeopleRepo.latest.addListener(_peopleRead);
  }

  @override
  void dispose() {
    PeopleRepo.latest.removeListener(_peopleRead);
    _rest?.cancel();
    _field.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Clocking in or out changes which of the two is offered.
  void _peopleRead() {
    if (mounted) setState(() => _can = HomeSearch.desk.access());
  }

  String _label(DoId id) => doLabel(S.of(context), id);

  String _signOf(SearchAsk ask) => [
    ask.text,
    for (final p in ask.parts) '${p.kind.name}=${p.raw}',
  ].join('\u0001');

  void _typed(String text) {
    _rest?.cancel();
    if (text.trim().isEmpty) _plain = const {};
    final ask = HomeSearch.read(text, plain: _plain);
    if (!HomeSearch.worth(ask)) {
      _gen++;
      setState(() {
        _ask = const SearchAsk();
        _sign = '';
        _list = const Listed();
        _waiting = _running = false;
        _asked = _failed = 0;
        _chip = null;
      });
      return;
    }
    if (_signOf(ask) == _sign) {
      // Already asked for, or already on screen.
      setState(() => _waiting = false);
      return;
    }
    setState(() => _waiting = true);
    _rest = Timer(Paged.debounce, () => _run(ask));
  }

  Future<void> _run(SearchAsk ask) async {
    final gen = ++_gen;
    final typed = _field.text;
    setState(() {
      _ask = ask;
      _sign = _signOf(ask);
      _list = const Listed();
      _frozen = false;
      _chip = null;
      _more.clear();
      _pages.clear();
      _tables.clear();
      _waiting = false;
      _running = true;
      _asked = _failed = 0;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    bool wanted() => mounted && gen == _gen;
    ({int asked, int failed}) tally;
    try {
      tally = await HomeSearch.run(
        ask,
        typed: typed,
        wanted: wanted,
        label: _label,
        found: (answer) => setState(() {
          _list = Rank.place(
            _list,
            [
              for (final h in answer.hits)
                if (h.item is! DoId || _reachable(h.item as DoId)) h,
            ],
            frozen: _frozen,
            order: _order,
          );
          _more.addAll(answer.more);
          _tables.addAll(answer.tables);
        }),
      );
    } catch (_) {
      tally = (asked: 1, failed: 1);
    }
    if (!wanted()) return;
    setState(() {
      _running = false;
      _asked = tally.asked;
      _failed = tally.failed;
    });
  }

  /// Puts [text] in the field and searches for it at once.
  void _again(String text) {
    _rest?.cancel();
    _field.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _plain = const {};
    final ask = HomeSearch.read(text);
    if (!HomeSearch.worth(ask)) return _typed(text);
    _run(ask);
  }

  /// Takes one understood part away: its words are plain text now.
  void _drop(AskPart part) {
    HapticFeedback.selectionClick();
    _rest?.cancel();
    _plain = {..._plain, part.raw};
    final ask = HomeSearch.read(_field.text, plain: _plain);
    if (!HomeSearch.worth(ask)) return _typed(_field.text);
    _run(ask);
  }

  void _clear() {
    _field.clear();
    _typed('');
    _focus.requestFocus();
  }

  /// A search that led somewhere is worth keeping.
  void _remember() {
    final text = _field.text.trim();
    if (text.isEmpty || _sign.isEmpty) return;
    HomeSearch.remember(text);
    setState(() => _recent = HomeSearch.recent());
  }

  Future<void> _push(Widget page) {
    _focus.unfocus();
    return Navigator.of(context).push(deckRoute(builder: (_) => page));
  }

  void _open(Hit hit) {
    _frozen = true;
    final item = hit.item;
    if (item is DoId) {
      _do(item);
      return;
    }
    _remember();
    HomeSearch.open(openedOf(hit));
    setState(() => _opened = HomeSearch.opened());
    _focus.unfocus();
    switch (item) {
      case final Holder h:
        openBorrower(context, h, access: _can);
      case final Loan l:
        _push(LoanPage(loanId: l.id, loan: l));
      case final Person p:
        _push(PersonPage(id: p.id, listed: p));
      case final WorkTask t:
        _push(TaskPage(taskId: t.id));
      case final WorkProject p:
        _push(ProjectPage(project: p));
      case final ElvenFile f:
        openFile(context, f);
      case RecordHit(:final table, :final row):
        _push(RowPage(table: table, row: row));
    }
  }

  Future<void> _reopen(Opened o) async {
    _focus.unfocus();
    final s = S.of(context);
    switch (o.kind) {
      case HitKind.borrower:
        final h = o.holder;
        if (h != null && _can.loans) {
          await openBorrower(context, h, access: _can);
          return;
        }
      case HitKind.loan when _can.loans:
        await _push(LoanPage(loanId: o.id));
        return;
      case HitKind.employee when _can.people:
        await _push(PersonPage(id: o.id));
        return;
      case HitKind.task when _can.tasks:
        await _push(TaskPage(taskId: o.id));
        return;
      case HitKind.project when _can.tasks:
        final progress = o.data['progress'];
        await _push(
          ProjectPage(
            project: WorkProject(
              id: o.id,
              name: o.title,
              progress: progress is int ? progress : 0,
            ),
          ),
        );
        return;
      case HitKind.file when _can.files:
        ElvenFile? file;
        try {
          file = await HomeSearch.desk.file(o.id);
        } catch (_) {}
        if (!mounted) return;
        if (file != null) {
          await openFile(context, file);
          return;
        }
      case HitKind.record:
        final table = Cells.table('${o.data['table'] ?? ''}');
        final row = o.data['row'];
        if (table != null && row is String && TablesRepo.canOpen(table.$id)) {
          await _push(RowPage(table: table, rowId: row));
          return;
        }
      default:
    }
    if (mounted) deckToast(context, s.sxGone);
  }

  Future<void> _do(DoId id) async {
    _focus.unfocus();
    switch (id) {
      case DoId.newLoan:
        await openNewLoan(context);
      case DoId.recordPayment || DoId.goLoans:
        // The loans due first: the one being paid is chosen there.
        await _push(
          LoansPage(list: LoanList.due, everyone: MoneyRepo.access.everyone),
        );
      case DoId.requestLeave:
        openRequestLeave(context);
      case DoId.clockIn || DoId.clockOut:
        final day = PeopleRepo.latest.value?.clock;
        if (day == null) return;
        final now = await clockNow(context, day);
        if (now != null) {
          await PeopleRepo.load().then((_) {}, onError: (_) {});
        }
      case DoId.remoteWork:
        await openRemote(context);
      case DoId.upload:
        await pickAndUpload(context);
      case DoId.askAi:
        await openElvenAI(context, ask: _field.text);
      case DoId.goNeeds:
        await _push(NeedsPage(counts: widget.feed?.counts ?? const {}));
      case DoId.goMoney || DoId.goWork || DoId.goPeople:
        final tab = switch (id) {
          DoId.goMoney => 'money',
          DoId.goWork => 'work',
          _ => 'people',
        };
        Navigator.of(context).pop();
        widget.onTab?.call(tab);
      case DoId.goTables:
        await _push(const TablesPage(pushed: true));
      case DoId.goFiles:
        await _push(const FilesPage(pushed: true));
      case DoId.goProfile:
        await openMyProfile(context);
      case DoId.goPayslips:
        await openMyPayslips(context);
      case DoId.goLanguage:
        await _language();
      case DoId.goDark:
        _dark(!Deck.of(context).isDark);
      case DoId.goAbout:
        await AboutPage.open(context);
    }
    if (mounted) setState(() => _can = HomeSearch.desk.access());
  }

  void _dark(bool on) =>
      Core.instance.changeMode(on ? ThemeMode.dark : ThemeMode.light);

  Future<void> _language() async {
    final lang = Core.instance.locale.languageCode == 'zh' ? 'zh' : 'en';
    final got = await deckSheet<String>(
      context,
      title: S.of(context).language,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (value, label) in const [('en', 'English'), ('zh', '中文')])
            SheetOption(
              title: label,
              selected: value == lang,
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    );
    if (got != null) Core.instance.changeLanguage(got);
  }

  /// A tab can only be gone to from where the tabs are.
  bool _reachable(DoId id) =>
      widget.onTab != null ||
      !(id == DoId.goMoney || id == DoId.goWork || id == DoId.goPeople);

  Future<void> _showMore(SearchScope scope) async {
    if (_paging) return;
    final gen = _gen;
    final page = (_pages[scope] ?? 0) + 1;
    setState(() => _paging = true);
    try {
      final answer = await HomeSearch.more(_ask, scope, page);
      if (!mounted || gen != _gen) return;
      setState(() {
        _pages[scope] = page;
        _list = Rank.extend(_list, answer.hits);
        if (!answer.more.contains(scope)) _more.remove(scope);
      });
    } catch (_) {
      if (mounted) deckToast(context, S.of(context).errorMsg);
    } finally {
      if (mounted) setState(() => _paging = false);
    }
  }

  String _partLabel(S s, AskPart part) => switch (part.kind) {
    PartKind.status =>
      '${s.finLoans} · ${switch (part.status!) {
        LoanAsk.overdue => s.overdue,
        LoanAsk.dueToday => s.dueToday,
        LoanAsk.pending => s.statusPending,
        LoanAsk.approved => s.statusApproved,
        LoanAsk.ongoing => s.finStatusOngoing,
        LoanAsk.cleared => s.finStatusCleared,
        LoanAsk.drafts => s.finDrafts,
        LoanAsk.rejected => s.finStatusRejected,
        LoanAsk.terminated => s.finStatusTerminated,
      }}',
    PartKind.lateDays => s.sxLateDays(part.days!),
    PartKind.date => switch (part.span!.word) {
      'today' => s.dueToday,
      'tomorrow' => s.sxDueTomorrow,
      'week' => s.sxDueThisWeek,
      'nextWeek' => s.sxDueNextWeek,
      _ => s.finDueOn(chipDay(context, part.span!.from)),
    },
    PartKind.amount => s.sxAmount(
      fxMoney(_ask.amountMinor(HomeSearch.desk.perMajor ?? 100)),
    ),
    PartKind.scope => scopeWord(s, part.scope!),
    PartKind.onLeave => s.sxOnLeave,
    PartKind.myTasks => s.sxMyTasks,
  };

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final typed = _field.text;
    final nothing = typed.trim().isEmpty;
    final short = !nothing && _sign.isEmpty && !_waiting && !_running;
    final busy = _running || _waiting;

    final counts = Rank.counts(_list.all);
    if (_chip != null && !counts.containsKey(_chip)) _chip = null;
    final chip = _chip;
    bool shown(Hit h) => chip == null || h.kind.scope == chip;
    final top = _list.top.where(shown).toList();
    final late = _list.late.where(shown).toList();
    final best = chip == null ? Rank.best(_list.top) : null;
    final query = _ask.text;

    final List<Widget> body;
    if (nothing) {
      body = _idle(d, s);
    } else if (_sign.isEmpty) {
      body = busy ? const [_Waiting()] : const [];
    } else if (_list.isEmpty && busy) {
      body = const [_Waiting()];
    } else if (_list.isEmpty && _asked > 0 && _failed == _asked) {
      body = [
        DeckEmpty(
          icon: Iconsax.info_circle_outline,
          title: s.pgSearchFailed,
          top: 72,
        ),
        Center(
          child: SizedBox(
            width: 168,
            child: DeckButton(
              label: s.tryAgain,
              kind: DeckButtonKind.quiet,
              height: 46,
              radius: 16,
              onPressed: () => _run(_ask),
            ),
          ),
        ),
      ];
    } else if (_list.isEmpty) {
      final filtered = _ask.parts.any((p) => !p.kept);
      body = [
        DeckEmpty(
          icon: Iconsax.search_normal_1_outline,
          title: filtered && query.isEmpty
              ? s.sxNothingFiltered
              : s.sxNothing(query.isEmpty ? typed.trim() : query),
          sub: filtered ? s.sxNothingFilteredSub : s.sxNothingSub,
          top: 56,
        ),
        if (_can.ai) _AskAi(query: typed.trim(), onTap: () => _do(DoId.askAi)),
      ];
    } else {
      final rest = best == null ? top : top.skip(1).toList();
      body = [
        if (best != null) ...[
          _Head(s.sxBest),
          BestCard(
            key: const ValueKey('best'),
            hit: best,
            query: query,
            access: _can,
            onOpen: () => _open(best),
          ),
          const SizedBox(height: 10),
        ] else
          const SizedBox(height: 8),
        for (final (i, h) in rest.indexed) _row(h, query, rule: i > 0),
        if (late.isNotEmpty) ...[
          _Head(s.sxMore),
          for (final (i, h) in late.indexed) _row(h, query, rule: i > 0),
        ],
        if (_running && !_frozen)
          const Shimmer(child: BoneRows(count: 2))
        else ...[
          if (chip != null && _more.contains(chip))
            _Link(
              label: s.sxShowMore,
              busy: _paging,
              onTap: () => _showMore(chip),
            ),
          if (chip == SearchScope.records)
            for (final t in _tables)
              _Link(
                label: s.searchSeeAllIn(t.name.trim()),
                chevron: true,
                onTap: () => _push(TablePage(table: t, search: query)),
              ),
          if (_can.ai && query.isNotEmpty)
            _AskAi(query: typed.trim(), onTap: () => _do(DoId.askAi)),
        ],
      ];
    }

    final parts = _sign.isEmpty ? const <AskPart>[] : _ask.parts;
    final kinds = [
      for (final scope in SearchScope.values)
        if (counts[scope] case final n?) (scope, n),
    ];
    final chips = !nothing && (parts.isNotEmpty || kinds.length > 1);

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: Row(
                children: [
                  RoundButton(
                    icon: Iconsax.arrow_left_2_outline,
                    label: s.back,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DeckSearch(
                      hint: s.sxHint,
                      controller: _field,
                      focusNode: _focus,
                      onChanged: _typed,
                      onSubmitted: (_) => _remember(),
                      busy: busy,
                      note: short ? s.pgKeepTyping : null,
                      onClear: typed.isEmpty ? null : _clear,
                    ),
                  ),
                ],
              ),
            ),
            if (chips)
              SizedBox(
                height: 50,
                child: ListView(
                  key: const ValueKey('search.chips'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 3, 20, 3),
                  children: [
                    for (final part in parts)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _FilterChip(
                          label: _partLabel(s, part),
                          remove: s.sxRemove(_partLabel(s, part)),
                          onRemove: () => _drop(part),
                        ),
                      ),
                    if (kinds.length > 1) ...[
                      DeckChip(
                        label: s.sxAll,
                        count: countText(_list.all.length),
                        on: chip == null,
                        onTap: () => setState(() => _chip = null),
                      ),
                      for (final (scope, n) in kinds)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: DeckChip(
                            label: scopeWord(s, scope),
                            count: countText(n, plus: _more.contains(scope)),
                            on: chip == scope,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              // Choosing is touching: nothing moves now.
                              _frozen = true;
                              setState(() => _chip = scope);
                              if (_scroll.hasClients) _scroll.jumpTo(0);
                            },
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            Expanded(
              // A finger on the list, or a scroll, and what is shown
              // stays where it is: late answers go underneath.
              child: Listener(
                onPointerDown: (_) => _frozen = true,
                child: ListView(
                  controller: _scroll,
                  // Dragging the results puts the keyboard away.
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    32 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: body,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(Hit h, String query, {required bool rule}) => HitRow(
    key: ValueKey(h.key),
    hit: h,
    query: query,
    rule: rule,
    onTap: () => _open(h),
    dark: Deck.of(context).isDark,
    onDark: _dark,
  );

  /// How many [id] would find, where Home has already counted it.
  String? _count(TryId id) {
    final feed = widget.feed;
    final money = feed?.money;
    final book = money?.book;
    // Home's book is of the same loans the search looks through only
    // when both are everyone's, or both this person's own.
    final same = book != null && money!.everyone == _everyone;
    final n = switch (id) {
      TryId.dueToday => same ? book.count(LoanList.due) : null,
      TryId.overdue =>
        same
            ? book.count(LoanList.overdue) +
                  book.count(LoanList.highRisk) +
                  book.count(LoanList.defaulted) +
                  book.count(LoanList.delinquent)
            : null,
      TryId.approvals => feed?.waitingCount,
      TryId.onLeave => PeopleRepo.latest.value?.away.length,
      TryId.myWeek => null,
    };
    return n == null ? null : countText(n);
  }

  bool get _everyone {
    try {
      return MoneyRepo.access.everyone;
    } catch (_) {
      return false;
    }
  }

  void _try(TryId id) {
    HapticFeedback.selectionClick();
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    switch (id) {
      case TryId.approvals:
        _do(DoId.goNeeds);
      case TryId.dueToday:
        _again(zh ? '今天到期' : 'due today');
      case TryId.overdue:
        _again(zh ? '逾期' : 'overdue');
      case TryId.onLeave:
        _again(zh ? '今天请假' : 'on leave today');
      case TryId.myWeek:
        _again(zh ? '我的任务 本周' : 'my tasks this week');
    }
  }

  List<Widget> _idle(Deck d, S s) {
    final tries = DoRules.tries(_can);
    final dos = DoRules.offered(_can);
    final recent = _opened.isNotEmpty || _recent.isNotEmpty;
    if (!recent && tries.isEmpty && dos.isEmpty) {
      return [
        DeckEmpty(
          icon: Iconsax.search_normal_1_outline,
          title: s.searchHomeHint,
          sub: s.searchHomeSub,
          top: 72,
        ),
      ];
    }
    String tryLabel(TryId id) => switch (id) {
      TryId.dueToday => s.sxTryDueToday,
      TryId.overdue => s.sxTryOverdue,
      TryId.approvals => s.sxTryApprovals,
      TryId.onLeave => s.sxTryOnLeave,
      TryId.myWeek => s.sxTryMyWeek,
    };
    return [
      if (recent) ...[
        _Head(
          s.sxRecent,
          action: s.sxClearAll,
          onAction: () {
            HomeSearch.forget();
            setState(() {
              _recent = const [];
              _opened = const [];
            });
          },
        ),
        for (final (i, o) in _opened.indexed)
          OpenedRow(
            key: ValueKey('opened/${o.key}'),
            item: o,
            rule: i > 0,
            onTap: () => _reopen(o),
            onRemove: () {
              HomeSearch.forgetOpened(o);
              setState(() => _opened = HomeSearch.opened());
            },
          ),
        for (final (i, text) in _recent.take(4).indexed)
          FlatRow(
            key: ValueKey('recent/$text'),
            rule: i > 0 || _opened.isNotEmpty,
            onTap: () => _again(text),
            leading: SizedBox(
              width: FlatRow.tile,
              child: Icon(Iconsax.clock_outline, size: 20, color: d.muted),
            ),
            action: RemoveButton(
              label: s.sxRemove(text),
              onTap: () {
                HomeSearch.forgetSearch(text);
                setState(() => _recent = HomeSearch.recent());
              },
            ),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FlatText.title(d).copyWith(fontWeight: FontWeight.w500),
            ),
          ),
      ],
      if (tries.isNotEmpty) ...[
        _Head(s.sxTry),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in tries)
                _TryPill(
                  label: tryLabel(id),
                  count: _count(id),
                  onTap: () => _try(id),
                ),
            ],
          ),
        ),
      ],
      if (dos.isNotEmpty) ...[
        _Head(s.sxDo),
        for (final (i, id) in dos.indexed)
          HitRow(
            key: ValueKey('do/${id.name}'),
            hit: Hit(
              kind: HitKind.action,
              id: id.name,
              title: doLabel(s, id),
              item: id,
            ),
            query: '',
            rule: i > 0,
            plain: true,
            onTap: () => _do(id),
          ),
      ],
    ];
  }
}

/// A heading over part of the page, with a word to tap at its end.
class _Head extends StatelessWidget {
  const _Head(this.text, {this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.small(d).copyWith(fontSize: 14),
                ),
              ),
            ),
            if (action != null)
              Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAction,
                  // Tall enough for a thumb, though it reads as a word.
                  child: SizedBox(
                    height: 40,
                    child: Center(
                      child: Text(
                        action!,
                        style: DeckText.small(d).copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: d.accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What the page shows while the first answers are on their way.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 8),
    child: Shimmer(child: BoneRows(count: 6)),
  );
}

/// A part of what was typed that was understood, with a cross that
/// takes it back to plain words.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.remove,
    required this.onRemove,
  });

  final String label;
  final String remove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: remove,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRemove,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Container(
            height: 38,
            padding: const EdgeInsets.only(left: 14, right: 12),
            decoration: BoxDecoration(
              color: d.accentSoft,
              borderRadius: BorderRadius.circular(19),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: d.onAccentSoft,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                MarkIcon(
                  Mark.cross,
                  size: 11,
                  color: d.onAccentSoft.withValues(alpha: .75),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A search worth one tap.
class _TryPill extends StatelessWidget {
  const _TryPill({required this.label, required this.onTap, this.count});

  final String label;
  final String? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Tap(
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.only(left: 12, right: 14),
          decoration: BoxDecoration(
            color: d.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: d.ink.withValues(alpha: d.isDark ? .14 : .1),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Iconsax.search_normal_1_outline, size: 15, color: d.muted),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  semanticsLabel: '',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: d.ink,
                  ),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 8),
                Text(
                  count!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: d.accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A line at the foot of the results that leads to more of them.
class _Link extends StatelessWidget {
  const _Link({
    required this.label,
    required this.onTap,
    this.busy = false,
    this.chevron = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool busy;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return FlatRow(
      onTap: onTap,
      trailing: busy
          ? SizedBox(
              width: 16,
              height: 16,
              child: DeckRing(strokeWidth: 2, color: d.accent),
            )
          : chevron
          ? const FlatChevron()
          : null,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: FlatText.title(d).copyWith(fontSize: 15, color: d.accent),
      ),
    );
  }
}

/// Hands what was typed to ElvenAI.
class _AskAi extends StatelessWidget {
  const _AskAi({required this.query, required this.onTap});

  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Semantics(
        button: true,
        child: Tap(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: d.accentSoft.withValues(alpha: d.isDark ? .55 : .6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Iconsax.magic_star_outline, size: 20, color: d.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.sxAskAiAbout(query),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.strong(
                          d,
                        ).copyWith(fontSize: 15, color: d.onAccentSoft),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        s.sxAskAiSub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d).copyWith(
                          fontSize: 13,
                          color: d.onAccentSoft.withValues(alpha: .75),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Iconsax.arrow_right_3_outline,
                  size: 16,
                  color: d.onAccentSoft.withValues(alpha: .7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
