// Home's search: who borrows, the loans, the directory, the tasks, the
// files and every table the person may open, each asked by itself and
// handed over as it answers. What is asked is what was read from the
// words typed (search_parse.dart); how the answers are ordered is in
// search_rank.dart. Also keeps what was searched for and opened lately.
import 'dart:convert';

import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/work_page.dart' show workToday;
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/storage_access.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_search.dart';
import 'package:elvendb/home/needs.dart';
import 'package:elvendb/home/search_parse.dart';
import 'package:elvendb/home/search_rank.dart';
import 'package:elvendb/home/search_rules.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/paged.dart';

/// A record of some table among the results.
class RecordHit {
  const RecordHit(this.table, this.row);

  final DBTable table;
  final aw.Row row;
}

/// What one place answered.
class Answer {
  const Answer(this.hits, {this.more = const {}, this.tables = const []});

  final List<Hit> hits;

  /// The kinds this place holds more of than it gave.
  final Set<SearchScope> more;

  /// The tables that hold more than they gave: each has a page of its
  /// own where the rest is.
  final List<DBTable> tables;
}

/// Everything the search reads through. The demo answers inside the
/// repos these go to; the tests put a desk of their own in.
class SearchDesk {
  const SearchDesk();

  static const size = 20;

  DateTime get today => workToday();
  DateTime get now => fxNow();

  bool get _everyone => MoneyRepo.access.everyone;

  /// How many minor units make one of the currency loans are in.
  int? get perMajor => MoneyRepo.coin?.minorUnitsPerMajor;

  SearchAccess access() {
    bool ask(bool Function() rule) {
      try {
        return rule();
      } catch (_) {
        return false;
      }
    }

    final fx = ask(
      () =>
          hasApp(Fx.appId) && MoneyRepo.access.enter && MoneyRepo.access.loans,
    );
    final hr = ask(() => hasApp(Hr.appId));
    final pm = ask(() => hasApp(Pm.appId));
    final people = PeopleRepo.latest.value;
    final clock = people?.clock;
    return SearchAccess(
      loans: fx,
      loanStatus: fx && ask(() => kDemo || FxData.l('status') != null),
      loanDue: fx && ask(() => MoneyRepo.asksByDue),
      loanSum: fx && ask(() => MoneyRepo.asksBySum),
      newLoan: fx && ask(() => LoanForms.canAdd),
      pay:
          fx &&
          ask(() => kDemo || Fx.shows(Fx.loans) && Fx.adds(Fx.transactions)),
      approvals: ask(() => NeedKind.values.any(NeedsRepo.offers)),
      money: ask(() => hasApp(Fx.appId) && MoneyRepo.access.enter),
      people: hr && ask(() => PeopleRepo.searchable),
      leave: hr,
      clock: hr && clock != null ? clock.cameIn != null : null,
      remote:
          hr && people != null && people.linked && ask(() => CheckIn.canAsk),
      profile: hr,
      payslips: hr && ask(() => SelfRepo.access.payslips),
      tasks: pm,
      files: ask(() => StorageAccess.canOpen),
      tables: ask(() => tables().isNotEmpty),
      ai: ask(() => ChatUsage.offered),
    );
  }

  Future<List<Holder>> holders(String text) => LoanForms.holders(text);

  Future<PageOf<Loan>> loans(String text) => MoneyRepo.loans(
    PageAsk(search: text, size: size),
    list: null,
    everyone: _everyone,
    total: false,
  );

  Future<PageOf<Loan>> loansIn(LoanWindow window, PageAsk ask, {int? sum}) =>
      MoneyRepo.loansIn(window, ask, everyone: _everyone, sum: sum);

  Future<List<Loan>> loansOf(List<String> accounts) =>
      MoneyRepo.loansOf(accounts, everyone: _everyone);

  Future<PageOf<Person>> employees(String text, int page) =>
      PeopleRepo.directory(
        PageAsk(search: text, size: size, page: page),
        total: false,
      );

  /// The people as some page already read them; null when none has.
  People? get peopleNow => PeopleRepo.latest.value;

  Future<People> people() => PeopleRepo.ready();

  Future<Work> work() => WorkRepo.load();

  Future<List<ElvenFile>> files(String text) => FilesRepo.find(text);

  Future<ElvenFile?> file(String id) => FilesRepo.byId(id);

  /// The tables searched as plain records: those on the general list
  /// with something to search by. Loans, accounts and who holds them
  /// have results of their own, so their tables are left out.
  List<DBTable> tables() {
    final own = <String>{};
    if (!kDemo) {
      try {
        final can = MoneyRepo.access;
        if (hasApp(Fx.appId) && can.enter && can.loans) {
          for (final key in const [
            Fx.loans,
            Fx.accounts,
            Fx.individuals,
            Fx.entities,
          ]) {
            if (Fx.tableOrNull(key)?.$id case final id?) own.add(id);
          }
        }
      } catch (_) {}
    }
    return [
      for (final t in TablesRepo.visible())
        if (!own.contains(t.$id) && TablesRepo.finds(t)) t,
    ];
  }

  Future<PageOf<aw.Row>> records(DBTable table, String text) =>
      TablesRepo.find(table, text, limit: SearchRules.perRequest);

  Future<aw.Row> record(DBTable table, String id) => TablesRepo.get(table, id);
}

class HomeSearch {
  HomeSearch._();

  /// What the search reads through; the tests put their own in.
  static SearchDesk desk = const SearchDesk();

  /// What was typed, read for this person: the parts their workspace
  /// cannot answer are left as plain text.
  static SearchAsk read(String typed, {Set<String> plain = const {}}) {
    final can = desk.access();
    return SearchParse.fit(
      kDemo ? DemoSearch.text(typed) : typed,
      today: desk.today,
      plain: plain,
      allows: (part) =>
          can.allows(part) &&
          (part.kind != PartKind.amount || _sum(part.milli) != null),
    );
  }

  /// A sum in the minor units loans are kept in; null when it does not
  /// come out whole, or the currency is not known.
  static int? _sum(int? milli) {
    final per = desk.perMajor;
    if (per == null || milli == null) return null;
    final scaled = milli * per;
    return scaled % 1000 == 0 ? scaled ~/ 1000 : null;
  }

  /// Text the server can be asked for: long enough, or a number.
  static String asked(String text) {
    final q = SearchRules.query(text);
    if (q.isNotEmpty) return q;
    return SearchParse.digits(text) == null ? '' : text.trim();
  }

  /// Whether there is anything to ask with [ask] at all.
  static bool worth(SearchAsk ask) =>
      ask.parts.any((p) => !p.kept) || asked(ask.text).isNotEmpty;

  /// The loans [ask] names by status, lateness and due date.
  static LoanWindow window(SearchAsk ask, DateTime now) {
    final span = ask.span;
    final from = span?.from;
    final to = span == null
        ? null
        : DateTime(span.to.year, span.to.month, span.to.day, 23, 59, 59, 999);
    final late = ask.lateDays;
    LoanWindow of(List<String> statuses) =>
        LoanWindow(statuses: statuses, from: from, to: to);
    return switch (ask.status) {
      LoanAsk.dueToday => LoanWindow.of(LoanList.due, now),
      LoanAsk.overdue || null when late != null => LoanWindow(
        statuses: const ['overdue'],
        // Whole days late are counted in 24 hours.
        upTo: now.subtract(Duration(days: late)),
      ),
      LoanAsk.overdue => of(const ['overdue']),
      LoanAsk.pending => LoanWindow.of(LoanList.pending, now),
      LoanAsk.approved => LoanWindow.of(LoanList.approved, now),
      LoanAsk.drafts => LoanWindow.of(LoanList.drafts, now),
      LoanAsk.ongoing => of(const ['ongoing']),
      LoanAsk.cleared => of(const ['cleared']),
      LoanAsk.rejected => of(const ['rejected']),
      LoanAsk.terminated => of(const ['terminated']),
      null => span == null ? const LoanWindow() : of(Fx.active),
    };
  }

  // ── turning what was read into results ─────────────────────────

  static Hit holderHit(Holder h, String text) {
    final (tier, why) = Rank.score(text, h.name, [
      if (h.mobile.isNotEmpty) Why(h.mobile, field: WhyField.mobile),
      for (final a in h.accounts) ...[
        if (a.number.isNotEmpty)
          Why(LoanForms.grouped(a.number), field: WhyField.account),
        if (a.name.isNotEmpty && a.name != h.name)
          Why(a.name, field: WhyField.account),
      ],
    ]);
    return Hit(
      kind: HitKind.borrower,
      id: h.key,
      title: h.name,
      item: h,
      tier: tier,
      why: why,
    );
  }

  static Hit loanHit(Loan l, String text, {bool filtered = false}) {
    final (tier, why) = Rank.score(text, l.borrower, [
      if (l.account.isNotEmpty) Why(l.account, field: WhyField.account),
      if ((l.mobile ?? '').isNotEmpty) Why(l.mobile!, field: WhyField.mobile),
    ]);
    return Hit(
      kind: HitKind.loan,
      id: l.id,
      title: l.borrower,
      item: l,
      tier: tier,
      // The account is on the row's own line.
      why: why?.field == WhyField.account ? null : why,
      filtered: filtered,
    );
  }

  static Hit personHit(Person p, String text, {bool filtered = false}) {
    final (tier, why) = Rank.score(text, p.name, [
      if (p.mobile.isNotEmpty) Why(p.mobile, field: WhyField.mobile),
      if (p.email.isNotEmpty) Why(p.email, field: WhyField.email),
      if (p.role.isNotEmpty) Why(p.role, field: WhyField.post),
      if (p.department.isNotEmpty)
        Why(p.department, field: WhyField.department),
    ]);
    return Hit(
      kind: HitKind.employee,
      id: p.id,
      title: p.name,
      item: p,
      tier: tier,
      // What the row's own line says already is not said twice.
      why: why?.field == WhyField.post || why?.field == WhyField.department
          ? null
          : why,
      filtered: filtered,
    );
  }

  static Hit recordHit(DBTable table, aw.Row row, String text) {
    final title = Cells.title(table, row.data, row.$id);
    final named = {...?table.displayName};
    final (tier, why) = Rank.score(text, title, [
      for (final c in TablesRepo.readable(table))
        if (!named.contains(c.key) &&
            !Cells.isFile(c) &&
            c is! ColumnBoolean &&
            row.data[c.key] != null)
          if (Cells.text(c, row.data[c.key]) case final value
              when value.isNotEmpty)
            Why(value, label: Cells.sentence(c.label ?? c.key)),
    ]);
    return Hit(
      kind: HitKind.record,
      id: '${table.$id}/${row.$id}',
      title: title,
      item: RecordHit(table, row),
      tier: tier,
      why: why,
    );
  }

  /// The people of the directory already on the phone that [text] is
  /// found in, by name or by how they are reached: whatever the letters'
  /// case or width, with or without spaces.
  static List<Hit> known(People? people, String text) {
    if (people == null || Rank.bare(text).length < 2) return const [];
    return [
      for (final p in people.everyone)
        if (personHit(p, text) case final hit when hit.tier != Tier.unseen) hit,
    ];
  }

  /// The tasks and projects of [work] that [ask] finds.
  static List<Hit> workHits(Work work, SearchAsk ask) {
    final text = ask.text;
    final span = ask.span;
    final narrowed = ask.myTasks || span != null;
    if (text.isEmpty && !narrowed) return const [];
    final out = <Hit>[];
    for (final t in work.tasks) {
      if (span != null && !span.holds(t.due)) continue;
      final (tier, _) = Rank.score(text, t.title, [
        if (t.project.isNotEmpty) Why(t.project, field: WhyField.project),
      ]);
      if (text.isNotEmpty && tier == Tier.unseen) continue;
      out.add(
        Hit(
          kind: HitKind.task,
          id: t.id,
          title: t.title,
          item: t,
          tier: tier,
          filtered: narrowed,
        ),
      );
    }
    if (text.isNotEmpty && !narrowed) {
      for (final p in work.projects) {
        final at = Rank.near(p.name, text);
        if (at == null) continue;
        out.add(
          Hit(
            kind: HitKind.project,
            id: p.id,
            title: p.name,
            item: p,
            tier: at,
          ),
        );
      }
    }
    return out;
  }

  /// Searches every place [ask] reaches. What each holds is handed to
  /// [found] as it arrives; [wanted] turns false when the person has
  /// typed something else, and the rest is then not asked. [label]
  /// names the actions and pages in the person's language. Answers how
  /// many places were asked and how many failed.
  static Future<({int asked, int failed})> run(
    SearchAsk ask, {
    required void Function(Answer answer) found,
    required bool Function() wanted,
    required String Function(DoId id) label,
    String typed = '',
  }) async {
    final can = desk.access();
    final text = ask.text;
    final q = asked(text);
    final scopes = ask.scopes;
    bool wants(SearchScope scope) =>
        can.sees(scope) && (scopes.isEmpty || scopes.contains(scope));

    if (text.isNotEmpty && wants(SearchScope.actions)) {
      final hits = DoRules.match(text, can, label);
      if (hits.isNotEmpty) found(Answer(hits));
    }

    final jobs = <Future<Answer> Function()>[];
    final places = <String>[];
    void add(String place, Future<Answer> Function() job) {
      places.add(place);
      jobs.add(job);
    }

    // Who borrows.
    if (can.loans &&
        wants(SearchScope.people) &&
        q.isNotEmpty &&
        !ask.onLeave) {
      add('borrowers', () async {
        final got = await desk.holders(q);
        return Answer([
          for (final h in got)
            if (h.known && h.accounts.isNotEmpty) holderHit(h, q),
        ]);
      });
    }

    // The loans: by what the words name, else by the text.
    if (can.loans && wants(SearchScope.loans)) {
      final sum = _sum(ask.amountMilli);
      final kept = ask.parts.any((p) => p.kind == PartKind.amount && p.kept);
      final narrowed = ask.loanFilter || ask.span != null || sum != null;
      if (narrowed) {
        add('loans', () async {
          final page = await desk.loansIn(
            window(ask, desk.now),
            // A bare number asked for as a sum is not also its text.
            PageAsk(search: kept ? '' : q, size: SearchDesk.size),
            sum: sum,
          );
          return Answer(
            [
              for (final l in page.rows)
                loanHit(l, kept ? '' : text, filtered: true),
            ],
            more: {
              if (page.rows.length >= SearchDesk.size && !page.unpaged)
                SearchScope.loans,
            },
          );
        });
      }
      if (q.isNotEmpty && (!narrowed || kept)) {
        add('loans', () async {
          final page = await desk.loans(q);
          return Answer([for (final l in page.rows) loanHit(l, text)]);
        });
      }
    }

    // The directory.
    if (can.people && wants(SearchScope.people)) {
      if (ask.onLeave) {
        add('people', () async {
          final people = await desk.people();
          return Answer([
            for (final p in people.away)
              if (text.isEmpty || Rank.near(p.name, text) != null)
                personHit(p, text, filtered: true),
          ]);
        });
      } else if (text.isNotEmpty) {
        final local = known(desk.peopleNow, text);
        if (local.isNotEmpty) found(Answer(local));
        if (q.isNotEmpty) {
          add('people', () async {
            final page = await desk.employees(q, 0);
            return Answer(
              [for (final p in page.rows) personHit(_today(p), text)],
              more: {
                if (page.rows.length >= SearchDesk.size) SearchScope.people,
              },
            );
          });
        }
      }
    }

    // Tasks and projects, among those the Work tab reads.
    if (can.tasks &&
        wants(SearchScope.tasks) &&
        (text.isNotEmpty || ask.myTasks || ask.span != null)) {
      add('tasks', () async => Answer(workHits(await desk.work(), ask)));
    }

    if (can.files && wants(SearchScope.files) && q.isNotEmpty) {
      add('files', () async {
        final got = await desk.files(q);
        return Answer([
          for (final f in got)
            Hit(
              kind: HitKind.file,
              id: f.$id,
              title: f.name,
              item: f,
              tier: Rank.near(f.name, text) ?? Tier.unseen,
            ),
        ]);
      });
    }

    if (can.tables && wants(SearchScope.records) && q.isNotEmpty) {
      for (final table in desk.tables()) {
        add(table.$id, () async {
          final page = await desk.records(table, q);
          final shown = SearchRules.cap(page.rows, capped: page.capped);
          return Answer(
            [for (final r in shown.shown) recordHit(table, r, text)],
            tables: [if (shown.more) table],
          );
        });
      }
    }

    var failed = 0;
    await SearchRules.pooled([
      for (final (i, job) in jobs.indexed)
        () async {
          if (!wanted()) return;
          try {
            if (kDemo) DemoSearch.reach(typed, places[i]);
            final answer = await job();
            if (wanted() &&
                (answer.hits.isNotEmpty ||
                    answer.more.isNotEmpty ||
                    answer.tables.isNotEmpty)) {
              found(answer);
            }
          } catch (_) {
            failed++;
          }
        },
    ], atOnce: 6);
    return (asked: jobs.length, failed: failed);
  }

  /// A colleague as the directory lists them, with whether they are
  /// away today where some page has read that.
  static Person _today(Person p) {
    for (final known in desk.peopleNow?.everyone ?? const <Person>[]) {
      if (known.id == p.id) return known;
    }
    return p;
  }

  /// The next page of one kind, for a list narrowed to it. Only the
  /// directory and the loans named by a status are read in pages.
  static Future<Answer> more(SearchAsk ask, SearchScope scope, int page) async {
    final q = asked(ask.text);
    switch (scope) {
      case SearchScope.people:
        final got = await desk.employees(q, page);
        return Answer(
          [for (final p in got.rows) personHit(_today(p), ask.text)],
          more: {if (got.rows.length >= SearchDesk.size) SearchScope.people},
        );
      case SearchScope.loans:
        final got = await desk.loansIn(
          window(ask, desk.now),
          PageAsk(search: q, size: SearchDesk.size, page: page),
          sum: _sum(ask.amountMilli),
        );
        return Answer(
          [for (final l in got.rows) loanHit(l, ask.text, filtered: true)],
          more: {if (got.rows.length >= SearchDesk.size) SearchScope.loans},
        );
      default:
        return const Answer([]);
    }
  }

  // ── what was searched for and opened lately ────────────────────

  /// Kept for this person in this workspace, so two people sharing a
  /// phone, or one person in two workspaces, do not see each other's.
  static String _key(String what) =>
      'search.$what.${Core.instance.container.$id}.'
      '${Core.instance.current?.$id ?? ''}';

  /// Where nothing can be stored (the demo), they last for the session.
  static final _held = <String, List<String>>{};

  static List<String> _get(String what, List<String> Function() demo) {
    final key = _key(what);
    final prefs = Core.instance.prefs;
    if (prefs != null) return prefs.getStringList(key) ?? const [];
    return _held[key] ??= kDemo ? demo() : const [];
  }

  static void _keep(String what, List<String> list) {
    final key = _key(what);
    final prefs = Core.instance.prefs;
    if (prefs == null) {
      _held[key] = list;
    } else if (list.isEmpty) {
      prefs.remove(key);
    } else {
      prefs.setStringList(key, list);
    }
  }

  /// The tests start from what the demo starts with.
  static void reset() => _held.clear();

  static List<String> recent() => _get('recent', () => DemoSearch.recent);

  static void remember(String text) =>
      _keep('recent', Recent.add(recent(), text));

  static void forgetSearch(String text) => _keep('recent', [
    for (final r in recent())
      if (r != text) r,
  ]);

  /// What was opened from the search lately, newest first.
  static List<Opened> opened() => [
    for (final line in _get('opened', () => DemoSearch.opened))
      ?Opened.read(line),
  ];

  static void open(Opened item) {
    _keep('opened', Opened.add(opened(), item).map((o) => o.write()).toList());
    final used = uses();
    used[item.kind.name] = (used[item.kind.name] ?? 0) + 1;
    _keep('used', [for (final e in used.entries) '${e.key}:${e.value}']);
  }

  static void forgetOpened(Opened item) => _keep('opened', [
    for (final o in opened())
      if (o.key != item.key) o.write(),
  ]);

  /// Forgets the searches and what was opened. How often each kind is
  /// opened stays: it is not shown, only ranked by.
  static void forget() {
    _keep('recent', const []);
    _keep('opened', const []);
  }

  /// How many results of each kind this person has opened.
  static Map<String, int> uses() {
    final out = <String, int>{};
    for (final line in _get('used', () => const [])) {
      final at = line.lastIndexOf(':');
      final n = at < 0 ? null : int.tryParse(line.substring(at + 1));
      if (n != null) out[line.substring(0, at)] = n;
    }
    return out;
  }
}

/// Something opened from the search, kept so it can be opened again.
class Opened {
  const Opened({
    required this.kind,
    required this.id,
    required this.title,
    this.line = '',
    this.data = const {},
  });

  static const max = 4;

  final HitKind kind;
  final String id;
  final String title;

  /// A second line, as the result had it.
  final String line;

  /// What opening it again needs.
  final Map<String, dynamic> data;

  String get key => '${kind.name}:$id';

  String write() => jsonEncode({
    'k': kind.name,
    'i': id,
    't': title,
    if (line.isNotEmpty) 'l': line,
    if (data.isNotEmpty) 'd': data,
  });

  /// Null for a line that cannot be read: it is passed over.
  static Opened? read(String line) {
    try {
      final map = jsonDecode(line);
      if (map is! Map) return null;
      final kind = HitKind.values.where((k) => k.name == map['k']).firstOrNull;
      final id = map['i'], title = map['t'];
      if (kind == null || id is! String || title is! String) return null;
      return Opened(
        kind: kind,
        id: id,
        title: title,
        line: map['l'] is String ? map['l'] as String : '',
        data: map['d'] is Map
            ? Map<String, dynamic>.from(map['d'] as Map)
            : const {},
      );
    } catch (_) {
      return null;
    }
  }

  /// [had] with [item] put first, once.
  static List<Opened> add(List<Opened> had, Opened item) => [
    item,
    for (final o in had)
      if (o.key != item.key) o,
  ].take(max).toList();

  /// A borrower as kept, and read back.
  static Map<String, dynamic> ofHolder(Holder h) => {
    'id': h.id,
    'company': h.company,
    'mobile': h.mobile,
    'owner': h.owner,
    'face': ?h.face,
    'accounts': [
      for (final a in h.accounts)
        {'id': a.id, 'name': a.name, 'number': a.number},
    ],
  };

  Holder? get holder {
    if (kind != HitKind.borrower || data['id'] is! String) return null;
    final accounts = data['accounts'];
    return Holder(
      id: data['id'] as String,
      name: title,
      company: data['company'] == true,
      mobile: '${data['mobile'] ?? ''}',
      owner: '${data['owner'] ?? ''}',
      face: data['face'] is String ? data['face'] as String : null,
      accounts: [
        for (final a in accounts is List ? accounts : const [])
          if (a is Map && a['id'] is String)
            HolderAccount(
              id: a['id'] as String,
              name: '${a['name'] ?? ''}',
              number: '${a['number'] ?? ''}',
            ),
      ],
    );
  }
}
