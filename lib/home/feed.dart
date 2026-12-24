// What Home shows: the things waiting on the person, and what is due.
// Each installed app adds its own; a role that may not do something
// never sees it offered.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/apps/projects/data.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/home/needs.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

/// A leave request waiting for this person to approve or decline.
class LeaveAsk {
  LeaveAsk({
    required this.id,
    required this.person,
    required this.days,
    required this.type,
    this.from,
    this.to,
    this.reason = '',
    this.row,
    this.remote = false,
    this.asked,
  });

  final String id;
  final String person;
  final double days;
  final String type;
  final DateTime? from;
  final DateTime? to;
  final String reason;

  /// The request as read; null in the demo.
  final aw.Row? row;

  /// A request to check in away from the work site, not for leave.
  final bool remote;

  /// When it was asked; the notifications are grouped by its day.
  final DateTime? asked;

  NeedKind get kind => remote ? NeedKind.remote : NeedKind.leave;
}

/// A task of this person's that is due today or late.
class DueTask {
  DueTask({
    required this.id,
    required this.title,
    required this.project,
    required this.late,
    this.stepsDone = 0,
    this.steps = 0,
    this.dueOn,
  });

  final String id;
  final String title;
  final String project;
  final bool late;
  final int stepsDone;
  final int steps;

  /// The day it was due, for a late one: the day it went overdue on.
  final DateTime? dueOn;
}

/// A loan of this person's with money due today, or newly overdue.
class LoanNote {
  LoanNote({
    required this.id,
    required this.borrower,
    required this.late,
    this.account = '',
    this.amount,
    this.since,
  });

  final String id;
  final String borrower;
  final bool late;
  final String account;

  /// What is due, in minor units: the installment, or for a late loan
  /// all that is still owed.
  final int? amount;

  /// The day a late loan's money was due.
  final DateTime? since;
}

class HomeFeed {
  HomeFeed({
    this.asks = const [],
    this.due = const [],
    this.loans = const [],
    this.approvals = const [],
    this.money,
    this.payslip,
    this.failed = false,
    this.counts = const {},
  });

  /// Counts the requests answered away from Home; Home reads again
  /// when it moves.
  static final moved = ValueNotifier<int>(0);

  /// The most one read of things waiting brings back. Home lists the
  /// first few and the notifications are made from these; the Needs you
  /// page reads the rest a page at a time.
  static const most = 100;

  /// How many of each kind wait in all, as the server counted them;
  /// [asks] and [approvals] may hold fewer.
  final Map<NeedKind, int> counts;

  /// How many of [kind] wait: the server's count, and never fewer than
  /// are listed here.
  int count(NeedKind kind) {
    final listed = kind == NeedKind.loan
        ? approvals.length
        : asks.where((a) => a.kind == kind).length;
    final counted = counts[kind] ?? 0;
    return counted > listed ? counted : listed;
  }

  /// Everything waiting on this person, however little of it is listed.
  int get waitingCount => NeedKind.values.fold(0, (n, k) => n + count(k));

  /// The same, as a badge says it.
  String get waiting => countText(waitingCount);

  final List<LeaveAsk> asks;
  final List<DueTask> due;
  final List<LoanNote> loans;

  /// Loans waiting for this person to approve them. They are opened and
  /// read first; there is no approving one from a list.
  final List<Loan> approvals;

  /// The day's lending figures, for Home's tile; null when Finaxt is not
  /// installed or the person's role does not show them loans.
  final Money? money;

  /// The person's newest payslip, while they have not opened it yet.
  final Payslip? payslip;

  /// The feed with its payslip notice set to [slip]: gone once read.
  HomeFeed withPayslip(Payslip? slip) => HomeFeed(
    asks: asks,
    due: due,
    loans: loans,
    approvals: approvals,
    money: money,
    payslip: slip,
    failed: failed,
    counts: counts,
  );

  /// The feed with [ask] answered and gone.
  HomeFeed without(LeaveAsk ask) => HomeFeed(
    asks: [
      for (final a in asks)
        if (a.id != ask.id) a,
    ],
    due: due,
    loans: loans,
    approvals: approvals,
    money: money,
    payslip: payslip,
    failed: failed,
    // One fewer of its kind waits now.
    counts: Needs.less(counts, ask.kind),
  );

  /// The loans Home and the inbox speak up about: those due today and
  /// those that went overdue in the last few days. Only a person's own;
  /// someone looking at every officer's has the Money page for that.
  static List<LoanNote> notes(Money? money, DateTime now) {
    final book = money?.book;
    if (book == null || money!.everyone) return const [];
    return [
      for (final l in book.of(LoanList.due))
        LoanNote(
          id: l.id,
          borrower: l.borrower,
          late: false,
          account: l.account,
          amount: l.installment,
        ),
      for (final l in book.of(LoanList.overdue))
        if (l.daysLate(now) <= FxCalc.freshDays && !l.dueOn(now))
          LoanNote(
            id: l.id,
            borrower: l.borrower,
            late: true,
            account: l.account,
            amount: l.balance,
            since: l.due,
          ),
    ];
  }

  /// Something could not be read; what is here may not be everything.
  final bool failed;

  static Future<HomeFeed> load() async {
    var failed = false;
    final counts = <NeedKind, int>{};
    var asks = <LeaveAsk>[];
    var due = <DueTask>[];
    Money? money;
    var approvals = <Loan>[];
    Payslip? payslip;
    final central = Core.instance.central;
    // Asked for now and gathered at the end, so the rest does not wait
    // on it. Quiet: a payslip that cannot be read is no fault of the
    // feed.
    final news = central.appInstalled(Hr.appId) ? SelfRepo.fresh() : null;
    // What waits is read by the same questions the Needs you page asks,
    // so the first of them here are the first of them there, and the
    // server's count of each kind comes with them.
    for (final kind in NeedKind.values) {
      if (!NeedsRepo.offers(kind)) continue;
      try {
        final page = await NeedsRepo.read(kind, limit: most);
        counts[kind] = page.total ?? page.rows.length;
        for (final need in page.rows) {
          if (need.ask case final ask?) asks.add(ask);
          if (need.loan case final loan?) approvals.add(loan);
        }
      } catch (_) {
        failed = true;
      }
    }
    if (central.appInstalled(Pm.appId)) {
      try {
        due = await _dueTasks();
      } catch (_) {
        failed = true;
      }
    }
    if (central.appInstalled(Fx.appId) && MoneyRepo.access.loans) {
      try {
        money = await MoneyRepo.book();
        if (money.bookFailed) failed = true;
      } catch (_) {
        failed = true;
      }
    }
    payslip = await news;
    return HomeFeed(
      asks: asks,
      due: due,
      loans: notes(money, fxNow()),
      approvals: approvals,
      money: money,
      payslip: payslip,
      failed: failed,
      counts: counts,
    );
  }

  static Future<List<DueTask>> _dueTasks() async {
    final me = await Hr.myEmployeeId(Pm.appId);
    if (me == null) return const [];
    final mine = await PmData.tasks(assigneeId: me);
    final also = await PmData.tasksAlsoOn(me);
    final seen = <String>{};
    final today = DateTime.now();
    final open = [
      for (final t in PmData.whole([...mine, ...also]))
        if (seen.add(t.$id) && PmData.isOpen(t))
          if (const {'late', 'today'}.contains(PmData.bucket(t, today))) t,
    ];
    if (open.isEmpty) return const [];

    final names = <String, String>{
      for (final p in await PmData.projects()) p.$id: PmData.projectName(p),
    };

    // A task's steps are tasks whose parent it is.
    final done = <String, int>{}, all = <String, int>{};
    final parent = PmData.t('parent');
    if (parent != null) {
      try {
        final steps = await PmData.list(Pm.tableOrNull(Pm.tasks), [
          Query.equal(parent, [for (final t in open) t.$id]),
          Query.limit(500),
        ]);
        for (final s in steps) {
          final of = PmData.parentId(s);
          if (of == null || PmData.status(s) == 'cancelled') continue;
          all[of] = (all[of] ?? 0) + 1;
          if (PmData.status(s) == 'done') done[of] = (done[of] ?? 0) + 1;
        }
      } catch (_) {}
    }

    final out = [
      for (final t in open)
        DueTask(
          id: t.$id,
          title: PmData.title(t),
          project: names[PmData.projectId(t)] ?? '',
          late: PmData.isLate(t, today),
          dueOn: PmData.due(t),
          stepsDone: done[t.$id] ?? 0,
          steps: all[t.$id] ?? 0,
        ),
    ];
    out.sort((a, b) => (b.late ? 1 : 0) - (a.late ? 1 : 0));
    return out;
  }
}
