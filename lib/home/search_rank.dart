// How what Home's search finds is put in one order: how near each
// thing is to what was typed, which kind leads on a tie, where a late
// answer goes once the list has been touched, which result stands out
// as the best, and what an action or a page is found by. No server.
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/home/search_parse.dart';

/// What a result is.
enum HitKind {
  borrower(SearchScope.people),
  loan(SearchScope.loans),
  employee(SearchScope.people),
  task(SearchScope.tasks),
  project(SearchScope.tasks),
  file(SearchScope.files),
  record(SearchScope.records),
  action(SearchScope.actions),
  page(SearchScope.actions);

  const HitKind(this.scope);

  /// The chip it is counted under.
  final SearchScope scope;
}

/// The fields a result can be found by besides its name, for those the
/// phone names itself. A record's field is named by its column.
enum WhyField { mobile, account, email, post, department, project, folder }

/// Why a result is there when its name does not say: the field that
/// holds what was typed.
class Why {
  const Why(this.text, {this.field, this.label});

  final String text;
  final WhyField? field;

  /// A record's column, by the name the workspace gives it.
  final String? label;
}

/// How near a result is to what was typed; lower is nearer.
class Tier {
  Tier._();

  static const exact = 0;
  static const starts = 1;
  static const holds = 2;
  static const fieldExact = 3;
  static const fieldStarts = 4;
  static const fieldHolds = 5;

  /// Found by the server in something the phone does not show.
  static const unseen = 6;
}

/// One result.
class Hit {
  const Hit({
    required this.kind,
    required this.id,
    required this.title,
    required this.item,
    this.tier = Tier.unseen,
    this.why,
    this.filtered = false,
  });

  final HitKind kind;
  final String id;
  final String title;

  /// What it stands for: a Holder, a Loan, a Person and so on.
  final Object item;
  final int tier;
  final Why? why;

  /// It passes the filters read from what was typed, and so goes before
  /// what only mentions the words.
  final bool filtered;

  String get key => '${kind.name}:$id';
}

/// The results as the page lists them.
class Listed {
  const Listed({this.top = const [], this.late = const []});

  /// In rank.
  final List<Hit> top;

  /// What arrived after the list was touched, under "More results".
  final List<Hit> late;

  List<Hit> get all => [...top, ...late];
  bool get isEmpty => top.isEmpty && late.isEmpty;
}

class Rank {
  Rank._();

  /// The order kinds stand in on a tie, before anyone has opened
  /// anything.
  static const kinds = [
    HitKind.borrower,
    HitKind.loan,
    HitKind.employee,
    HitKind.task,
    HitKind.project,
    HitKind.file,
    HitKind.record,
    HitKind.action,
    HitKind.page,
  ];

  /// [kinds] with those the person opens most first. [used] counts the
  /// results opened, by the kind's name.
  static List<HitKind> order(Map<String, int> used) {
    final out = [...kinds];
    int n(HitKind k) => used[k.name] ?? 0;
    // Kinds opened equally often keep the order above.
    final at = {for (final (i, k) in kinds.indexed) k: i};
    out.sort((a, b) => n(a) != n(b) ? n(b) - n(a) : at[a]! - at[b]!);
    return out;
  }

  /// [text] as it is compared: small letters, plain width, no spaces
  /// or dashes. "Li Wei", "liwei" and "ＬＩ ＷＥＩ" are one.
  static String bare(String text) =>
      SearchParse.fold(text).replaceAll(RegExp(r'[\s\-]'), '');

  /// How near [name] is to [query]: [Tier.exact], [Tier.starts] or
  /// [Tier.holds]; null when it is not there. Words typed in another
  /// order still hold.
  static int? near(String name, String query) {
    final q = bare(query);
    final n = bare(name);
    if (q.isEmpty || n.isEmpty) return null;
    if (n == q) return Tier.exact;
    if (n.startsWith(q)) return Tier.starts;
    if (n.contains(q)) return Tier.holds;
    final words = SearchParse.fold(query).split(' ');
    if (words.length > 1 && words.every((w) => n.contains(bare(w)))) {
      return Tier.holds;
    }
    return null;
  }

  /// Where a result named [title] with the other [fields] stands for
  /// [query], and the field to show when it was not found by its name.
  /// With nothing typed everything is as near as everything else.
  static (int, Why?) score(
    String query,
    String title, [
    List<Why> fields = const [],
  ]) {
    if (bare(query).isEmpty) return (Tier.unseen, null);
    final named = near(title, query);
    if (named != null) return (named, null);
    (int, Why)? best;
    for (final f in fields) {
      final at = near(f.text, query);
      if (at == null) continue;
      final tier = Tier.fieldExact + at;
      if (best == null || tier < best.$1) best = (tier, f);
    }
    return best ?? (Tier.unseen, null);
  }

  static int Function(Hit, Hit) _by(List<HitKind> order) {
    final at = {for (final (i, k) in order.indexed) k: i};
    return (a, b) {
      if (a.filtered != b.filtered) return a.filtered ? -1 : 1;
      if (a.tier != b.tier) return a.tier - b.tier;
      return at[a.kind]! - at[b.kind]!;
    };
  }

  /// [found] in rank; results that tie keep the order they came in.
  static List<Hit> sorted(List<Hit> found, {List<HitKind> order = kinds}) {
    final by = _by(order);
    final seen = <String>{};
    final rows = [
      for (final (i, h) in found.indexed)
        if (seen.add(h.key)) (i, h),
    ];
    rows.sort((a, b) {
      final c = by(a.$2, b.$2);
      return c != 0 ? c : a.$1 - b.$1;
    });
    return [for (final r in rows) r.$2];
  }

  /// [had] with [incoming] added, each result once. While the list has
  /// not been touched everything is ranked together; once it is
  /// [frozen] (scrolled, or pressed) nothing already shown moves, and
  /// the newcomers are ranked among themselves underneath.
  static Listed place(
    Listed had,
    List<Hit> incoming, {
    required bool frozen,
    List<HitKind> order = kinds,
  }) {
    final known = {for (final h in had.all) h.key};
    final fresh = <Hit>[];
    for (final h in incoming) {
      if (known.add(h.key)) fresh.add(h);
    }
    if (fresh.isEmpty) return had;
    if (!frozen) {
      return Listed(top: sorted([...had.top, ...fresh], order: order));
    }
    return Listed(
      top: had.top,
      late: sorted([...had.late, ...fresh], order: order),
    );
  }

  /// [had] with [more] of one kind put at its end as they came: the
  /// next page of a list the person asked more of.
  static Listed extend(Listed had, List<Hit> more) {
    final known = {for (final h in had.all) h.key};
    final fresh = [
      for (final h in more)
        if (known.add(h.key)) h,
    ];
    if (fresh.isEmpty) return had;
    return had.late.isEmpty
        ? Listed(top: [...had.top, ...fresh])
        : Listed(top: had.top, late: [...had.late, ...fresh]);
  }

  /// The result that is clearly the one meant: the first, when it is a
  /// borrower, a loan or an employee found by the whole or the start of
  /// its name (or by the whole of a number of its own), and no other of
  /// its kind is as near. Null when nothing stands out.
  static Hit? best(List<Hit> top) {
    if (top.isEmpty) return null;
    final first = top.first;
    const kinds = {HitKind.borrower, HitKind.loan, HitKind.employee};
    if (!kinds.contains(first.kind)) return null;
    final near =
        first.tier == Tier.exact ||
        first.tier == Tier.starts ||
        first.tier == Tier.fieldExact;
    if (!near) return null;
    for (final h in top.skip(1)) {
      if (h.tier > first.tier) break;
      if (h.kind == first.kind && h.filtered == first.filtered) return null;
    }
    return first;
  }

  /// How many results each chip stands for.
  static Map<SearchScope, int> counts(Iterable<Hit> hits) {
    final out = <SearchScope, int>{};
    for (final h in hits) {
      out[h.kind.scope] = (out[h.kind.scope] ?? 0) + 1;
    }
    return out;
  }

  /// The parts of [text] to light up for [query].
  static List<(int, int)> marks(String text, String query) =>
      query.trim().isEmpty ? const [] : Holders.marks(text, query);
}

/// What can be done or gone to from the search.
enum DoId {
  newLoan,
  recordPayment,
  requestLeave,
  clockIn,
  clockOut,
  remoteWork,
  upload,
  askAi,
  goNeeds,
  goLoans,
  goMoney,
  goWork,
  goPeople,
  goTables,
  goFiles,
  goProfile,
  goPayslips,
  goLanguage,
  goDark,
  goAbout;

  /// Somewhere to go, not something to do.
  bool get page => index >= goNeeds.index;
}

/// What this person's workspace and role offer, as the rest of the app
/// decides it. Everything the search shows is asked of this.
class SearchAccess {
  const SearchAccess({
    this.loans = false,
    this.loanStatus = false,
    this.loanDue = false,
    this.loanSum = false,
    this.newLoan = false,
    this.pay = false,
    this.approvals = false,
    this.money = false,
    this.people = false,
    this.leave = false,
    this.clock,
    this.remote = false,
    this.profile = false,
    this.payslips = false,
    this.tasks = false,
    this.files = false,
    this.tables = false,
    this.ai = false,
  });

  /// Everything, for the tests.
  static const all = SearchAccess(
    loans: true,
    loanStatus: true,
    loanDue: true,
    loanSum: true,
    newLoan: true,
    pay: true,
    approvals: true,
    money: true,
    people: true,
    leave: true,
    clock: false,
    remote: true,
    profile: true,
    payslips: true,
    tasks: true,
    files: true,
    tables: true,
    ai: true,
  );

  /// Sees loans and who borrows.
  final bool loans;

  /// The loans can be asked for by status, by due date, by amount.
  final bool loanStatus, loanDue, loanSum;
  final bool newLoan, pay;

  /// Has requests or loans to approve.
  final bool approvals;

  /// Has the Money tab.
  final bool money;

  /// Sees the directory.
  final bool people;
  final bool leave;

  /// Clocks in and out: true when in already, false when not, null
  /// where there is no clock for them.
  final bool? clock;
  final bool remote, profile, payslips;
  final bool tasks, files, tables, ai;

  /// Whether a part read from what was typed can be asked for here.
  bool allows(AskPart part) => switch (part.kind) {
    PartKind.status => loans && loanStatus,
    PartKind.lateDays => loans && loanStatus && loanDue,
    PartKind.date => (loans && loanDue) || tasks,
    PartKind.amount => loans && loanSum,
    PartKind.onLeave => people,
    PartKind.myTasks => tasks,
    PartKind.scope => sees(part.scope!),
  };

  /// Whether results of [scope] are ever shown to this person.
  bool sees(SearchScope scope) => switch (scope) {
    SearchScope.people => loans || people,
    SearchScope.loans => loans,
    SearchScope.tasks => tasks,
    SearchScope.files => files,
    SearchScope.records => tables,
    SearchScope.actions => true,
  };

  bool offers(DoId id) => switch (id) {
    DoId.newLoan => loans && newLoan,
    DoId.recordPayment => loans && pay,
    DoId.requestLeave => leave,
    DoId.clockIn => clock == false,
    DoId.clockOut => clock == true,
    DoId.remoteWork => remote,
    DoId.upload => files,
    DoId.askAi => ai,
    DoId.goNeeds => approvals,
    DoId.goLoans => loans,
    DoId.goMoney => money,
    DoId.goWork => tasks,
    DoId.goPeople => people,
    DoId.goTables => tables,
    DoId.goFiles => files,
    DoId.goProfile => profile,
    DoId.goPayslips => payslips,
    DoId.goLanguage || DoId.goDark || DoId.goAbout => true,
  };
}

/// A search worth one tap.
enum TryId { dueToday, overdue, approvals, onLeave, myWeek }

class DoRules {
  DoRules._();

  /// What each is also found by, in either language, beyond its label.
  static const words = <DoId, List<String>>{
    DoId.newLoan: ['add loan', 'create loan', 'lend', '新贷款', '新建贷款', '放贷'],
    DoId.recordPayment: ['pay', 'repay', 'repayment', 'collect', '还款', '收款'],
    DoId.requestLeave: ['time off', 'holiday', 'vacation', '请假', '休假'],
    DoId.clockIn: ['check in', 'punch in', 'attendance', '打卡', '上班', '签到'],
    DoId.clockOut: ['check out', 'punch out', 'attendance', '打卡', '下班', '签退'],
    DoId.remoteWork: ['work from home', 'wfh', 'away', '远程', '外勤', '在家办公'],
    DoId.upload: ['add file', 'photo', 'scan', '上传', '文件'],
    DoId.askAi: ['ai', 'assistant', 'chat', 'ask', '助手', '问'],
    DoId.goNeeds: ['approve', 'approval', 'approvals', 'waiting', '审批', '待办'],
    DoId.goLoans: ['lending', 'borrowers', '贷款', '借款'],
    DoId.goMoney: ['finance', 'vaults', 'lending', '资金', '金库'],
    DoId.goWork: ['tasks', 'projects', 'todo', '任务', '项目'],
    DoId.goPeople: ['directory', 'staff', 'colleagues', '员工', '同事', '通讯录'],
    DoId.goTables: ['records', 'data', 'database', '表格', '数据'],
    DoId.goFiles: ['files', 'documents', 'folders', '文件', '文档'],
    DoId.goProfile: ['me', 'account', 'my details', '个人资料', '我'],
    DoId.goPayslips: ['salary', 'pay', 'wages', '工资', '薪资'],
    DoId.goLanguage: ['english', 'chinese', '中文', '英文', '语言'],
    DoId.goDark: ['theme', 'night', 'appearance', 'light mode', '主题', '夜间'],
    DoId.goAbout: ['version', 'licences', 'licenses', '版本', '关于'],
  };

  /// What is offered with nothing typed: the things to do, in the order
  /// a day goes.
  static List<DoId> offered(SearchAccess access) => [
    for (final id in DoId.values)
      if (!id.page && id != DoId.askAi && access.offers(id)) id,
  ];

  /// The searches worth one tap for this person.
  static List<TryId> tries(SearchAccess access) => [
    if (access.loans && access.loanStatus && access.loanDue) TryId.dueToday,
    if (access.loans && access.loanStatus) TryId.overdue,
    if (access.approvals) TryId.approvals,
    if (access.people) TryId.onLeave,
    if (access.tasks) TryId.myWeek,
  ];

  /// The actions and pages [query] finds among those offered. [label]
  /// names each in the person's language.
  static List<Hit> match(
    String query,
    SearchAccess access,
    String Function(DoId id) label,
  ) {
    if (Rank.bare(query).length < 2) return const [];
    final out = <Hit>[];
    for (final id in DoId.values) {
      if (!access.offers(id)) continue;
      final name = label(id);
      var tier = Rank.near(name, query);
      if (tier == null) {
        for (final word in words[id] ?? const <String>[]) {
          final at = Rank.near(word, query);
          // A word it also goes by: never nearer than a name that
          // holds what was typed.
          if (at != null && at != Tier.holds) {
            tier = Tier.fieldExact + at;
            break;
          }
        }
      }
      if (tier == null) continue;
      out.add(
        Hit(
          kind: id.page ? HitKind.page : HitKind.action,
          id: id.name,
          title: name,
          item: id,
          tier: tier,
        ),
      );
    }
    return out;
  }
}
