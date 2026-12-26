// What was typed into Home's search, read for what it means: a status
// word is a list of loans, a number of days is how late, a date is a
// due date, a sum is an amount lent, "loan" or "task" narrows the kind.
// Whatever is not understood is the text that is searched for. English
// and Chinese; no server, no clock but the one handed in.

/// The kinds of thing a search can be narrowed to, and the chips of the
/// results.
enum SearchScope { people, loans, tasks, files, records, actions }

/// The loans a status word asks for.
enum LoanAsk {
  overdue,
  dueToday,
  pending,
  approved,
  ongoing,
  cleared,
  drafts,
  rejected,
  terminated,
}

enum PartKind { status, lateDays, date, amount, scope, onLeave, myTasks }

/// The day or days a date word names, both counted in.
class DaySpan {
  const DaySpan(this.from, this.to, this.word);

  final DateTime from, to;

  /// today, tomorrow, week or nextWeek for a word; empty for a date
  /// written out.
  final String word;

  bool get oneDay => from == to;

  bool holds(DateTime? day) {
    if (day == null) return false;
    final d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(from) && !d.isAfter(to);
  }

  @override
  bool operator ==(Object other) =>
      other is DaySpan && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

/// One understood part of what was typed.
class AskPart {
  const AskPart(
    this.kind,
    this.raw, {
    this.status,
    this.days,
    this.span,
    this.milli,
    this.scope,
    this.kept = false,
  });

  final PartKind kind;

  /// The words it was read from, in small letters and plain width:
  /// taking the part away means reading these as plain text.
  final String raw;

  final LoanAsk? status;
  final int? days;
  final DaySpan? span;

  /// An amount in thousandths of the currency's unit.
  final int? milli;
  final SearchScope? scope;

  /// The words stay in the text searched for too: a bare number is as
  /// likely an account's as a sum.
  final bool kept;
}

/// What a search asks for.
class SearchAsk {
  const SearchAsk({this.text = '', this.parts = const []});

  /// What is left to search for as plain text.
  final String text;
  final List<AskPart> parts;

  AskPart? _one(PartKind kind) {
    for (final p in parts) {
      if (p.kind == kind) return p;
    }
    return null;
  }

  LoanAsk? get status => _one(PartKind.status)?.status;
  int? get lateDays => _one(PartKind.lateDays)?.days;
  DaySpan? get span => _one(PartKind.date)?.span;
  int? get amountMilli => _one(PartKind.amount)?.milli;
  bool get onLeave => _one(PartKind.onLeave) != null;
  bool get myTasks => _one(PartKind.myTasks) != null;

  /// The kind asked for by name.
  SearchScope? get scope => _one(PartKind.scope)?.scope;

  /// The amount in minor units of a currency with [perMajor] to its
  /// unit; null when there is none, or it does not come out whole.
  int? amountMinor(int perMajor) {
    final m = amountMilli;
    if (m == null) return null;
    final scaled = m * perMajor;
    return scaled % 1000 == 0 ? scaled ~/ 1000 : null;
  }

  /// Something narrows the loans beyond the text.
  bool get loanFilter => status != null || lateDays != null;

  /// Whether there is anything to look for at all.
  bool get isEmpty => text.isEmpty && parts.isEmpty;

  /// The kinds the search keeps to; empty for every kind. A kind named
  /// by a word rules; else a filter that only one kind can answer does,
  /// while there is no text left for the others.
  Set<SearchScope> get scopes {
    final named = scope;
    if (named != null) return {named};
    if (text.isNotEmpty) return const {};
    final out = <SearchScope>{
      if (loanFilter) SearchScope.loans,
      if (onLeave) SearchScope.people,
      if (myTasks) SearchScope.tasks,
    };
    if (out.isEmpty && span != null) {
      return const {SearchScope.loans, SearchScope.tasks};
    }
    if (out.isEmpty && amountMilli != null) return const {SearchScope.loans};
    return out;
  }
}

class SearchParse {
  SearchParse._();

  /// [text] in small letters, wide forms made plain (１２３ as 123, the
  /// ideographic space as a space), runs of space made one.
  static String fold(String text) {
    final out = StringBuffer();
    for (final rune in text.runes) {
      if (rune == 0x3000) {
        out.write(' ');
      } else if (rune >= 0xFF01 && rune <= 0xFF5E) {
        out.writeCharCode(rune - 0xFEE0);
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static const _statuses = <(String, LoanAsk)>[
    (r"\bdue today\b|\btoday'?s dues?\b|今[天日]到期", LoanAsk.dueToday),
    (r'\boverdue\b|\bpast due\b|\bin arrears\b|逾期|过期', LoanAsk.overdue),
    (
      r'\bpending approval\b|\bwaiting (?:for )?approval\b|\bto approve\b'
          r'|\bpending\b|待审批|待批准|待审核|审批中',
      LoanAsk.pending,
    ),
    (r'\bapproved\b|\bto disburse\b|已批准|已审批|待放款', LoanAsk.approved),
    (r'\bongoing\b|\brepaying\b|还款中|进行中', LoanAsk.ongoing),
    (r'\bcleared\b|\bpaid off\b|\bsettled\b|已结清|结清', LoanAsk.cleared),
    (r'\bdrafts?\b|\bincomplete\b|草稿|未完成', LoanAsk.drafts),
    (r'\brejected\b|\bdeclined\b|已拒绝', LoanAsk.rejected),
    (r'\bterminated\b|已终止', LoanAsk.terminated),
  ];

  static final _late = RegExp(
    r'(?:\b(?:by|for|over|at least)\s+|>=?\s*|≥\s*|超过|满)?'
    r'(\d{1,4})\s*\+?\s*(?:days?\b|d\b|天)(?:\s*(?:late|overdue)\b|以上)?',
  );

  static final _leave = RegExp(
    r"\bwho(?:'s| is) (?:on leave|away|off|out)(?: today)?\b"
    r'|\bon leave(?: today)?\b|\baway today\b|\bout today\b'
    r'|今天谁请假|谁(?:今天)?请假|(?:今天)?请假(?:的人)?|休假|今天谁不在',
  );

  static final _mine = RegExp(
    r'\bmy tasks?\b|\btasks? assigned to me\b|\bassigned to me\b'
    r'|我的任务|我的待办',
  );

  static const _months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];
  static const _month =
      r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?';

  static const _scopes = <String, SearchScope>{
    'loan': SearchScope.loans,
    'loans': SearchScope.loans,
    '贷款': SearchScope.loans,
    '借款': SearchScope.loans,
    'people': SearchScope.people,
    'person': SearchScope.people,
    'employee': SearchScope.people,
    'employees': SearchScope.people,
    'staff': SearchScope.people,
    'borrower': SearchScope.people,
    'borrowers': SearchScope.people,
    '员工': SearchScope.people,
    '同事': SearchScope.people,
    '借款人': SearchScope.people,
    '客户': SearchScope.people,
    'task': SearchScope.tasks,
    'tasks': SearchScope.tasks,
    'project': SearchScope.tasks,
    'projects': SearchScope.tasks,
    '任务': SearchScope.tasks,
    '项目': SearchScope.tasks,
    'file': SearchScope.files,
    'files': SearchScope.files,
    'document': SearchScope.files,
    'documents': SearchScope.files,
    '文件': SearchScope.files,
    '文档': SearchScope.files,
    'record': SearchScope.records,
    'records': SearchScope.records,
    '记录': SearchScope.records,
  };

  /// Reads [typed] as of [today]. [plain] holds the words (as a part's
  /// [AskPart.raw] gives them) that are not to be understood: the parts
  /// the person took away, and those that cannot be asked for here.
  static SearchAsk parse(
    String typed, {
    required DateTime today,
    Set<String> plain = const {},
  }) {
    var rest = fold(typed);
    if (rest.isEmpty) return const SearchAsk();
    final day = DateTime(today.year, today.month, today.day);
    final parts = <AskPart>[];

    /// The first match of [pattern] that may be understood, cut out.
    RegExpMatch? take(RegExp pattern) {
      for (final m in pattern.allMatches(rest)) {
        final raw = m.group(0)!.trim();
        if (raw.isEmpty || plain.contains(raw)) continue;
        rest = '${rest.substring(0, m.start)} ${rest.substring(m.end)}';
        return m;
      }
      return null;
    }

    for (final (pattern, status) in _statuses) {
      final m = take(RegExp(pattern));
      if (m == null) continue;
      parts.add(AskPart(PartKind.status, m.group(0)!.trim(), status: status));
      break;
    }
    final status = parts.firstOrNull?.status;

    // Days late mean something only of the overdue; "3 days late" says
    // so by itself.
    for (final m in _late.allMatches(rest)) {
      final raw = m.group(0)!.trim();
      final says = RegExp(r'late|overdue').hasMatch(raw);
      if (plain.contains(raw)) continue;
      if (status != LoanAsk.overdue && !(status == null && says)) continue;
      final days = int.parse(m.group(1)!);
      if (days <= 0) continue;
      rest = '${rest.substring(0, m.start)} ${rest.substring(m.end)}';
      parts.add(AskPart(PartKind.lateDays, raw, days: days));
      break;
    }

    if (take(_leave) case final m?) {
      parts.add(AskPart(PartKind.onLeave, m.group(0)!.trim()));
    }
    if (take(_mine) case final m?) {
      parts.add(AskPart(PartKind.myTasks, m.group(0)!.trim()));
    }

    if (status != LoanAsk.dueToday) {
      final date = _date(rest, day, plain);
      if (date != null) {
        rest = '${rest.substring(0, date.$1)} ${rest.substring(date.$2)}';
        parts.add(date.$3);
      }
    }

    final sum = _amount(rest, plain);
    if (sum != null) {
      if (!sum.$3.kept) {
        rest = '${rest.substring(0, sum.$1)} ${rest.substring(sum.$2)}';
      }
      parts.add(sum.$3);
    }

    // A kind's word counts where it stands alone at either end.
    var words = rest.split(' ').where((w) => w.isNotEmpty).toList();
    // What joins Chinese words to the kind they describe says nothing.
    words = [
      for (final w in words)
        if (w != '的') w.replaceAll(RegExp(r'^的|的$'), ''),
    ].where((w) => w.isNotEmpty).toList();
    if (words.isNotEmpty) {
      for (final at in {0, words.length - 1}) {
        final scope = _scopes[words[at]];
        if (scope == null || plain.contains(words[at])) continue;
        // "loan" alone, with nothing else asked, is a word to search.
        if (words.length == 1 && parts.isEmpty) break;
        parts.add(AskPart(PartKind.scope, words[at], scope: scope));
        words.removeAt(at);
        break;
      }
    }
    return SearchAsk(text: words.join(' '), parts: parts);
  }

  /// [parse], then again with every part [allows] turns away read as
  /// plain text: a filter that cannot be applied here never stands in
  /// the way of a plain search.
  static SearchAsk fit(
    String typed, {
    required DateTime today,
    Set<String> plain = const {},
    required bool Function(AskPart part) allows,
  }) {
    var skip = plain;
    // Turning one part away can change how the rest reads.
    for (var round = 0; round < 4; round++) {
      final ask = parse(typed, today: today, plain: skip);
      final refused = {
        for (final p in ask.parts)
          if (!allows(p)) p.raw,
      };
      if (refused.isEmpty) return ask;
      skip = {...skip, ...refused};
    }
    return parse(typed, today: today, plain: skip);
  }

  static (int, int, AskPart)? _date(
    String rest,
    DateTime day,
    Set<String> plain,
  ) {
    DateTime plus(int days) => DateTime(day.year, day.month, day.day + days);
    final monday = plus(1 - day.weekday);
    (int, int, AskPart)? best;
    void offer(RegExp pattern, DaySpan? Function(RegExpMatch m) read) {
      if (best != null) return;
      for (final m in pattern.allMatches(rest)) {
        final raw = m.group(0)!.trim();
        if (plain.contains(raw)) continue;
        final span = read(m);
        if (span == null) continue;
        best = (m.start, m.end, AskPart(PartKind.date, raw, span: span));
        return;
      }
    }

    DaySpan? on(int? y, int m, int d) {
      if (m < 1 || m > 12 || d < 1 || d > 31) return null;
      final at = DateTime(y ?? day.year, m, d);
      if (at.month != m) return null;
      return DaySpan(at, at, '');
    }

    int? year(String? text) {
      if (text == null) return null;
      final y = int.parse(text);
      return y < 100 ? 2000 + y : y;
    }

    const due = r'(?:\bdue (?:on |by )?)?';
    const dueZh = r'(?:到期)?';
    offer(
      RegExp('$due\\btoday\\b|今[天日]$dueZh'),
      (_) => DaySpan(day, day, 'today'),
    );
    offer(
      RegExp('$due\\btomorrow\\b|明[天日]$dueZh'),
      (_) => DaySpan(plus(1), plus(1), 'tomorrow'),
    );
    offer(
      RegExp('$due\\bthis week\\b|(?:本周|这周|这个星期|本星期)$dueZh'),
      (_) => DaySpan(monday, monday.add(const Duration(days: 6)), 'week'),
    );
    offer(
      RegExp('$due\\bnext week\\b|(?:下周|下个星期|下星期)$dueZh'),
      (_) => DaySpan(
        DateTime(monday.year, monday.month, monday.day + 7),
        DateTime(monday.year, monday.month, monday.day + 13),
        'nextWeek',
      ),
    );
    offer(
      RegExp('$due\\b(\\d{4})[-/.](\\d{1,2})[-/.](\\d{1,2})\\b'),
      (m) => on(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      ),
    );
    offer(
      RegExp('(?:(\\d{4})年)?(\\d{1,2})月(\\d{1,2})[日号]?$dueZh'),
      (m) =>
          on(year(m.group(1)), int.parse(m.group(2)!), int.parse(m.group(3)!)),
    );
    offer(
      RegExp('$due\\b(\\d{1,2})(?:st|nd|rd|th)? $_month(?: (\\d{4}))?\\b'),
      (m) => on(
        year(m.group(3)),
        _months.indexOf(m.group(2)!) + 1,
        int.parse(m.group(1)!),
      ),
    );
    offer(
      RegExp(
        '$due\\b$_month (\\d{1,2})(?:st|nd|rd|th)?(?:,? (\\d{4}))?(?![\\d])',
      ),
      (m) => on(
        year(m.group(3)),
        _months.indexOf(m.group(1)!) + 1,
        int.parse(m.group(2)!),
      ),
    );
    return best;
  }

  static final _marked = RegExp(
    r'[¥￥]\s*(\d[\d,]*(?:\.\d+)?)\s*(万|w|k|千)?'
    r'|(\d[\d,]*(?:\.\d+)?)\s*(万|w\b|k\b|千)\s*(?:元|块)?'
    r'|(\d[\d,]*(?:\.\d+)?)\s*(?:元|块|rmb\b|yuan\b|cny\b)'
    r'|\b(\d{1,3}(?:,\d{3})+(?:\.\d+)?)\b',
  );
  static final _bare = RegExp(r'(?<![\d.])([1-9]\d{3,6})(?![\d.])');

  static (int, int, AskPart)? _amount(String rest, Set<String> plain) {
    int? milli(String digits, String? unit) {
      final n = num.tryParse(digits.replaceAll(',', ''));
      if (n == null || n <= 0) return null;
      final by = switch (unit) {
        '万' || 'w' => 10000,
        'k' || '千' => 1000,
        _ => 1,
      };
      final v = n * by * 1000;
      if (v > 9e15 || v != v.roundToDouble()) return null;
      return v.round();
    }

    for (final m in _marked.allMatches(rest)) {
      final raw = m.group(0)!.trim();
      if (plain.contains(raw)) continue;
      final value = m.group(1) != null
          ? milli(m.group(1)!, m.group(2))
          : m.group(3) != null
          ? milli(m.group(3)!, m.group(4))
          : milli(m.group(5) ?? m.group(6)!, null);
      if (value == null) continue;
      return (m.start, m.end, AskPart(PartKind.amount, raw, milli: value));
    }
    // A bare number of a few digits is as likely a sum as part of an
    // account's number: asked for as both.
    final words = rest.split(' ').where((w) => w.isNotEmpty).toList();
    if (words.length != 1) return null;
    final m = _bare.firstMatch(rest);
    if (m == null || m.group(0) != words.single) return null;
    final raw = m.group(0)!;
    if (plain.contains(raw)) return null;
    final value = milli(raw, null);
    if (value == null) return null;
    return (
      m.start,
      m.end,
      AskPart(PartKind.amount, raw, milli: value, kept: true),
    );
  }

  /// The digits of [text] when it is a number of three or more and
  /// nothing else: an account's number, a loan's, a mobile.
  static String? digits(String text) {
    final bare = text.replaceAll(RegExp(r'[\s-]'), '');
    return RegExp(r'^\d{3,}$').hasMatch(bare) ? bare : null;
  }
}
