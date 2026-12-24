// What waits on this person, read a page at a time: leave requests,
// requests to work away from the site, and loans to approve. Home asks
// for the first of each with the server's count; the Needs you page
// asks for the rest by the same questions.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_inbox.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/paged.dart';

/// The kinds of thing that wait on a person, in the order they are
/// listed.
enum NeedKind { leave, remote, loan }

/// One thing waiting: a request to answer, or a loan to open.
class Need {
  Need.ask(LeaveAsk this.ask) : loan = null;
  Need.loan(Loan this.loan) : ask = null;

  final LeaveAsk? ask;
  final Loan? loan;

  NeedKind get kind => ask?.kind ?? NeedKind.loan;
  String get id => ask?.id ?? loan!.id;
}

/// Part of one kind's list: [limit] rows from [offset] on.
typedef NeedSlice = ({NeedKind kind, int offset, int limit});

/// The sums behind the list of everything waiting.
class Needs {
  Needs._();

  static int total(Map<NeedKind, int> counts) =>
      counts.values.fold(0, (n, c) => n + c);

  /// [counts] with one fewer of [kind]: one was answered.
  static Map<NeedKind, int> less(Map<NeedKind, int> counts, NeedKind kind) => {
    for (final e in counts.entries)
      e.key: e.key == kind && e.value > 0 ? e.value - 1 : e.value,
  };

  /// Where a page of every kind together falls in each kind's own
  /// list. The kinds follow one another, so a page is the end of one
  /// kind and the start of the next at most; a kind the page does not
  /// reach is not asked for.
  static List<NeedSlice> slices(
    int offset,
    int limit,
    Map<NeedKind, int> counts,
  ) {
    final out = <NeedSlice>[];
    var before = 0;
    for (final kind in NeedKind.values) {
      final count = counts[kind] ?? 0;
      final from = offset > before ? offset - before : 0;
      final room = limit - out.fold<int>(0, (n, s) => n + s.limit);
      if (room <= 0) break;
      if (from < count) {
        final take = count - from < room ? count - from : room;
        out.add((kind: kind, offset: from, limit: take));
      }
      before += count;
    }
    return out;
  }
}

class NeedsRepo {
  NeedsRepo._();

  /// Whether this person is offered [kind] at all: its app is
  /// installed and their role may answer it.
  static bool offers(NeedKind kind) {
    if (kDemo) {
      return !Demo.base && (kind != NeedKind.loan || !Demo.solo);
    }
    final central = Core.instance.central;
    switch (kind) {
      case NeedKind.leave:
      case NeedKind.remote:
        return central.appInstalled(Hr.appId) &&
            AppAccessHelper.instance.canExecuteAction(Hr.approveLeave);
      case NeedKind.loan:
        return central.appInstalled(Fx.appId) &&
            MoneyRepo.access.loans &&
            Fx.may(Fx.approve) &&
            Fx.shows(Fx.loans);
    }
  }

  /// [limit] of [kind] from [offset] on, and how many wait in all when
  /// [total] asks. A kind this person is not offered is empty.
  static Future<PageOf<Need>> read(
    NeedKind kind, {
    int offset = 0,
    int limit = Paged.size,
    bool total = true,
  }) async {
    if (!offers(kind)) return const PageOf([], total: 0);
    if (kDemo) return Demo.read(() => DemoInbox.read(kind, offset, limit));
    switch (kind) {
      case NeedKind.leave:
        return _leave(offset, limit, total);
      case NeedKind.remote:
        return _remote(offset, limit, total);
      case NeedKind.loan:
        final page = await MoneyRepo.pendingPage(
          offset: offset,
          limit: limit,
          total: total,
        );
        return PageOf([
          for (final l in page.rows) Need.loan(l),
        ], total: page.total);
    }
  }

  /// How many of each kind wait, for the kinds this person is offered.
  /// A kind that could not be counted is left out.
  static Future<Map<NeedKind, int>> counts() async {
    final kinds = [
      for (final k in NeedKind.values)
        if (offers(k)) k,
    ];
    final got = await Future.wait([
      for (final k in kinds)
        read(k, limit: 1).then<int?>((p) => p.total, onError: (_) => null),
    ]);
    return {for (final (i, k) in kinds.indexed) k: ?got[i]};
  }

  /// One page of [kind], or of every kind one after another when it is
  /// null. [counts] is each kind's count as last read: a later page of
  /// them all is placed by it.
  static Future<(PageOf<Need>, Map<NeedKind, int>)> page(
    PageAsk ask,
    NeedKind? kind, {
    required bool total,
    Map<NeedKind, int> counts = const {},
  }) async {
    if (kind != null) {
      final page = await read(
        kind,
        offset: ask.offset,
        limit: ask.size,
        total: total,
      );
      return (page, {...counts, kind: ?page.total});
    }
    if (ask.page == 0) {
      // The first page of them all is the first of each kind, as far
      // as the page goes; each read brings its kind's count.
      final pages = await Future.wait([
        for (final k in NeedKind.values) read(k, limit: ask.size),
      ]);
      final fresh = {
        for (final (i, k) in NeedKind.values.indexed)
          if (offers(k)) k: pages[i].total ?? pages[i].rows.length,
      };
      final rows = [for (final p in pages) ...p.rows];
      return (
        PageOf(rows.take(ask.size).toList(), total: Needs.total(fresh)),
        fresh,
      );
    }
    final known = total || counts.isEmpty ? await NeedsRepo.counts() : counts;
    final parts = await Future.wait([
      for (final s in Needs.slices(ask.offset, ask.size, known))
        read(s.kind, offset: s.offset, limit: s.limit, total: false),
    ]);
    return (
      PageOf([for (final p in parts) ...p.rows], total: Needs.total(known)),
      known,
    );
  }

  // ── the server's side ────────────────────────────────────────────────

  /// Nobody decides their own request, except the workspace's admin:
  /// the employee whose requests are left out, or null for none.
  static Future<String?> _notOf() async {
    if (Core.instance.current?.isAdmin == true) return null;
    return Hr.myEmployeeId();
  }

  /// The server is asked to leave a person's own requests out, so its
  /// count is of what they may answer. Off once a server has refused
  /// the question; their own are then only dropped from the rows.
  static bool _ownAsked = true;

  static Future<aw.RowList> _rows(
    DBTable table, {
    required List<String> where,
    required String? employee,
    required String? notOf,
    required List<String> rest,
    required bool total,
  }) async {
    Future<aw.RowList> ask(bool own) => Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: table.$id,
      queries: [...where, if (own) Query.notEqual(employee!, notOf!), ...rest],
      total: total,
    );
    final own = _ownAsked && employee != null && notOf != null;
    if (!own) return ask(false);
    try {
      return await ask(true);
    } on AppwriteException {
      _ownAsked = false;
      return ask(false);
    }
  }

  static Future<PageOf<Need>> _leave(int offset, int limit, bool total) async {
    const key = 'leaveRequests';
    final table = Hr.tableOrNull(key);
    final status = Hr.col(key, 'status');
    if (table == null || status == null) return const PageOf([], total: 0);
    final start = Hr.col(key, 'startDate');
    final employee = Hr.col(key, 'employee');
    final type = Hr.col(key, 'leaveType');
    final reason = Hr.col(key, 'reason');
    final me = await _notOf();
    final res = await _rows(
      table,
      where: [Query.equal(status, 'pending')],
      employee: employee,
      notOf: me,
      rest: [
        Query.select([
          '*',
          if (employee != null) '$employee.*',
          if (type != null) '$type.*',
        ]),
        // The soonest to begin first, as HR lists them.
        if (start != null) Query.orderAsc(start),
        Query.orderAsc(r'$id'),
        Query.limit(limit),
        if (offset > 0) Query.offset(offset),
      ],
      total: total,
    );
    return PageOf([
      for (final r in res.rows)
        if (me == null || HrData.leaveEmployee(r) != me)
          Need.ask(
            LeaveAsk(
              id: r.$id,
              person: HrData.nameOf(r.data[employee]),
              days: HrData.leaveDays(r),
              type: HrData.leaveTypeName(r),
              from: HrData.leaveFrom(r),
              to: HrData.leaveTo(r),
              reason: reason == null ? '' : '${r.data[reason] ?? ''}'.trim(),
              row: r,
              asked: DateTime.tryParse(r.$createdAt)?.toLocal(),
            ),
          ),
    ], total: total ? res.total : null);
  }

  static Future<PageOf<Need>> _remote(int offset, int limit, bool total) async {
    const key = Geofence.remoteRequests;
    final table = Hr.tableOrNull(key);
    final status = Hr.col(key, 'status');
    if (table == null || status == null) return const PageOf([], total: 0);
    final employee = Hr.col(key, 'employee');
    final me = await _notOf();
    final res = await _rows(
      table,
      where: [Query.equal(status, 'pending')],
      employee: employee,
      notOf: me,
      rest: [
        if (employee != null) Query.select(['*', '$employee.*']),
        Query.orderDesc(r'$createdAt'),
        Query.orderAsc(r'$id'),
        Query.limit(limit),
        if (offset > 0) Query.offset(offset),
      ],
      total: total,
    );
    return PageOf([
      for (final r in res.rows)
        if (RemoteAsk.fromRow(r) case final ask?)
          if (me == null || Hr.idOf(r.data[employee]) != me)
            Need.ask(
              LeaveAsk(
                id: r.$id,
                person: HrData.nameOf(r.data[employee]),
                days: RemoteAsk.span(ask.from, ask.to).toDouble(),
                type: '',
                from: ask.from,
                to: ask.to,
                reason: ask.reason,
                row: r,
                remote: true,
                asked: DateTime.tryParse(r.$createdAt)?.toLocal(),
              ),
            ),
    ], total: total ? res.total : null);
  }
}
