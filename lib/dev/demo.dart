import 'dart:async';

import 'package:flutter/foundation.dart' show ValueNotifier;
// A build with made-up data and no server, for looking at the screens:
//   flutter run --dart-define=ELVEN_DEMO=true
// Nothing here is reachable in a normal build.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/config/apps.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/apps/projects/tasks_repo.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/models/clients.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/dev/demo_inbox.dart';

const kDemo = bool.fromEnvironment('ELVEN_DEMO');

/// With the demo: a workspace that has no apps installed, only its
/// tables and files.
///   flutter run --dart-define=ELVEN_DEMO=true --dart-define=ELVEN_BASE=true
const kDemoBase = bool.fromEnvironment('ELVEN_BASE');

/// Whether the workspace has the app [id]; the demo has them all unless
/// it was built without.
bool hasApp(String id) => kDemo
    ? !Demo.base && (!Demo.solo || id == ElvenApps.HR_APP)
    : Core.instance.central.appInstalled(id);

class Demo {
  Demo._();

  /// The demo workspace has no apps installed. Switched from Me, so one
  /// build shows the app both ways.
  static bool base = kDemoBase;

  /// Counts the demo's switches being flipped; the app's frame listens
  /// and draws itself again.
  static final flips = ValueNotifier<int>(0);

  static void setBase(bool on) {
    base = on;
    flips.value++;
  }

  /// The demo workspace has Human Resources and nothing else: the bar
  /// with three tabs, and Home with one app to speak for. Switched
  /// from Me.
  static bool solo = false;

  static void setSolo(bool on) {
    solo = on;
    flips.value++;
  }

  /// Every read takes a while, so what a page shows while it waits
  /// can be looked at. Switched from Me.
  static bool slow = false;

  static void setSlow(bool on) {
    slow = on;
    flips.value++;
  }

  static DateTime? _waited;

  /// A demo read, made to wait while the demo is switched to slow.
  /// Only the demo's branches call this; a normal build never does.
  static Future<T> read<T>(FutureOr<T> Function() get) async {
    // A page's reads one after another wait once between them, not
    // once each.
    final chained =
        _waited != null &&
        DateTime.now().difference(_waited!) < const Duration(milliseconds: 300);
    if (kDemo && slow && !chained) {
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    if (kDemo && slow) _waited = DateTime.now();
    return get();
  }

  static void setAway(bool on) {
    away = on;
    flips.value++;
  }

  static void signIn() {
    final now = DateTime(2026, 12, 23);
    Core.instance
      ..ready = true
      ..authed = true
      ..current = CloudAccount(
        $id: 'demo',
        email: 'wang.li@lanting.cn',
        firstname: '丽',
        lastname: '王',
        container: 'demo',
        createdAt: now,
        updatedAt: now,
        team: 'clients',
      );
    Core.instance.central.adopt(
      EClient(
        $id: 'demo',
        name: '兰亭贸易',
        apps: [],
        storage: 0,
        bucket: 'demo',
        database: 'demo',
        isEnabled: true,
        licenses: 1,
        createdAt: now,
        updatedAt: now,
        isNotificationsEnabled: false,
      ),
      DemoBase.schema(),
    );
  }

  static HomeFeed feed() {
    final (asks, approvals, counts) = DemoInbox.waiting();
    return HomeFeed(
      money: solo ? null : DemoFinaxt.money(false),
      loans: solo
          ? const []
          : [
              ...HomeFeed.notes(
                DemoFinaxt.money(false),
                DateTime(2026, 12, 23, 12),
              ),
              ...DemoInbox.loans(),
              // One of them may be the person's own, said already.
            ].fold<List<LoanNote>>([], (seen, l) {
              if (!seen.any((x) => x.id == l.id)) seen.add(l);
              return seen;
            }),
      approvals: approvals,
      counts: counts,
      payslip: DemoHr.fresh(),
      asks: asks,
      due: [
        if (!solo) ...[
          DueTask(
            id: '1',
            title: 'Site survey report',
            project: 'Pudong Warehouse',
            late: false,
            stepsDone: 3,
            steps: 5,
          ),
          DueTask(
            id: '2',
            title: 'Compare supplier quotes',
            project: 'Office Move',
            late: true,
            steps: 3,
            dueOn: DateTime(2026, 12, 22),
          ),
          ...DemoInbox.due(),
        ],
      ],
    );
  }

  static final _tasks = <String, TaskDetail>{};

  /// The same task each time it is opened, so ticks and comments stay.
  static TaskDetail task(String id) => _tasks.putIfAbsent(
    id,
    () => id == '2'
        ? TaskDetail(
            id: '2',
            title: 'Compare supplier quotes',
            project: 'Office Move',
            status: 'todo',
            due: DateTime(2026, 12, 22),
            steps: [
              TaskStep(id: 's1', title: 'Collect three quotes', done: false),
              TaskStep(id: 's2', title: 'Check delivery dates', done: false),
              TaskStep(id: 's3', title: 'Recommend one to 陈伟', done: false),
            ],
            comments: [],
          )
        : id != '1'
        ? () {
            final t = _board.firstWhere((t) => t.id == id);
            return TaskDetail(
              id: id,
              title: t.title,
              project: t.project,
              status: t.status,
              due: t.due,
              steps: [],
              comments: [],
            );
          }()
        : TaskDetail(
            id: '1',
            title: 'Site survey report',
            project: 'Pudong Warehouse Fit-out',
            status: 'inProgress',
            due: DateTime(2026, 12, 23),
            logged: 2.5,
            steps: [
              TaskStep(
                id: 's1',
                title: 'Walk the site with the landlord',
                done: true,
              ),
              TaskStep(
                id: 's2',
                title: 'Photograph the loading bays',
                done: true,
              ),
              TaskStep(
                id: 's3',
                title: 'Measure mezzanine clearances',
                done: true,
              ),
              TaskStep(
                id: 's4',
                title: 'Mark fire exits on the plan',
                done: false,
              ),
              TaskStep(id: 's5', title: 'Send the report to 陈伟', done: false),
            ],
            comments: [
              TaskComment(
                who: '陈伟',
                at: DateTime(2026, 12, 23, 10, 14),
                body:
                    'Landlord says bay 3 is blocked until Friday. Use the bay 2 photos for now.',
              ),
            ],
          ),
  );

  static List<LeaveKind> leaveKinds() => [
    LeaveKind(id: 'annual', name: 'Annual leave', allowance: 12, used: 4.5),
    LeaveKind(id: 'sick', name: 'Sick leave', allowance: 10, used: 0),
    LeaveKind(id: 'personal', name: 'Personal leave', allowance: 2, used: 0),
    // The demo's person is a woman, so of these two only the first is
    // offered: the rule that keeps a type to women or to men.
    for (final (id, name, days, whom) in const [
      ('maternity', 'Maternity leave', 98.0, 'female'),
      ('paternity', 'Paternity leave', 15.0, 'male'),
    ])
      if (LeaveRepo.applies(whom, 'female'))
        LeaveKind(id: id, name: name, allowance: days, used: 0),
  ];

  static final _board = <WorkTask>[
    WorkTask(
      id: '1',
      title: 'Site survey report',
      project: 'Pudong Warehouse Fit-out',
      status: 'inProgress',
      due: DateTime(2026, 12, 23),
      assignee: '王丽',
      stepsDone: 3,
      steps: 5,
    ),
    WorkTask(
      id: '2',
      title: 'Compare supplier quotes',
      project: 'Office Move',
      status: 'todo',
      due: DateTime(2026, 12, 22),
      assignee: '王丽',
      steps: 3,
    ),
    WorkTask(
      id: '3',
      title: 'Book the electrician',
      project: 'Pudong Warehouse Fit-out',
      status: 'todo',
      due: DateTime(2026, 12, 25),
      assignee: '王丽',
    ),
    WorkTask(
      id: '4',
      title: 'Racking layout sign-off',
      project: 'Pudong Warehouse Fit-out',
      status: 'review',
      due: DateTime(2026, 12, 28),
      assignee: '陈伟',
    ),
    WorkTask(
      id: '5',
      title: 'Order safety signage',
      project: 'Pudong Warehouse Fit-out',
      status: 'todo',
      due: DateTime(2026, 12, 30),
      assignee: '李娜',
    ),
    WorkTask(
      id: '6',
      title: 'Lease handover checklist',
      project: 'Pudong Warehouse Fit-out',
      status: 'done',
      due: DateTime(2026, 12, 18),
      assignee: '王丽',
    ),
    WorkTask(
      id: '7',
      title: 'Floor loading survey',
      project: 'Pudong Warehouse Fit-out',
      status: 'done',
      due: DateTime(2026, 12, 15),
      assignee: '赵敏',
    ),
    WorkTask(
      id: '8',
      title: 'Draft the seating plan',
      project: 'Office Move',
      status: 'inProgress',
      due: DateTime(2027, 1, 6),
      assignee: '王丽',
    ),
    WorkTask(
      id: '9',
      title: 'Pack the server room',
      project: 'Office Move',
      status: 'todo',
      due: DateTime(2027, 1, 12),
      assignee: '赵敏',
    ),
    WorkTask(
      id: '10',
      title: 'Send 张伟 the revised lease terms',
      project: 'Office Move',
      status: 'todo',
      due: DateTime(2026, 12, 29),
      assignee: '王丽',
    ),
  ];

  static final _projects = [
    WorkProject(
      id: 'p1',
      name: 'Pudong Warehouse Fit-out',
      progress: 33,
      due: DateTime(2027, 1, 20),
      open: 4,
    ),
    WorkProject(
      id: 'p2',
      name: 'Office Move',
      progress: 25,
      due: DateTime(2027, 2, 14),
      open: 3,
    ),
    WorkProject(
      id: 'p3',
      name: 'Spring Catalogue',
      progress: 88,
      due: DateTime(2026, 12, 31),
      open: 1,
    ),
  ];

  static Work work() => Work(
    projects: _projects,
    tasks: [
      for (final t in _board)
        if (t.assignee == '王丽' && t.open) t,
    ],
  );

  static List<WorkTask> board(String projectId) {
    final name = _projects.firstWhere((p) => p.id == projectId).name;
    return [
      for (final t in _board)
        if (t.project == name) t,
    ];
  }

  static ClockDay clockDay = ClockDay();

  // Fenced check-in: the office, and whether the demo phone is there.
  static const office = GeoSpot(29.8683, 121.5440);
  static const sites = [
    WorkSite(id: 'hq', name: '总部 Head office', spot: office),
  ];

  /// The demo phone is some way from the office. Switched from Me.
  static bool away = false;

  static final remoteAsks = <RemoteAsk>[
    RemoteAsk(
      id: 'r0',
      from: DateTime(2026, 12, 9),
      to: DateTime(2026, 12, 10),
      status: 'approved',
      reason: 'Supplier visit in Hangzhou',
    ),
  ];

  /// An approved request covers the demo's today.
  static bool get remoteApproved => remoteAsks.any(
    (a) =>
        a.status == 'approved' &&
        !DateTime.now().isBefore(a.from) &&
        DateTime.now().isBefore(a.to.add(const Duration(days: 1))),
  );

  static People people() => People(
    kinds: leaveKinds(),
    clock: clockDay,
    everyone: [
      Person(
        id: 'e1',
        cameIn: true,
        name: '陈伟',
        role: 'Operations Manager',
        department: 'Operations',
        email: 'chen.wei@lanting.cn',
        mobile: '138 0013 8000',
      ),
      Person(
        id: 'e2',
        name: '李娜',
        role: 'Buyer',
        department: 'Purchasing',
        email: 'li.na@lanting.cn',
        awayUntil: DateTime(2026, 12, 23),
      ),
      Person(
        id: 'e3',
        name: '刘洋',
        role: 'Accountant',
        department: 'Finance',
        email: 'liu.yang@lanting.cn',
        awayUntil: DateTime(2026, 12, 26),
      ),
      Person(
        id: 'e4',
        cameIn: clockDay.cameIn != null,
        name: '王丽',
        role: 'Project Lead',
        department: 'Operations',
        email: 'wang.li@lanting.cn',
      ),
      Person(
        id: 'e5',
        cameIn: true,
        name: '赵敏',
        role: 'Warehouse Supervisor',
        department: 'Operations',
        email: 'zhao.min@lanting.cn',
        mobile: '139 0013 9000',
      ),
      Person(
        id: 'e6',
        cameIn: true,
        name: 'Marco Bianchi',
        role: 'Sales, Europe',
        department: 'Sales',
        email: 'marco@lanting.cn',
      ),
      Person(
        id: 'e7',
        cameIn: true,
        name: '孙悦',
        role: 'HR Officer',
        department: 'People',
        email: 'sun.yue@lanting.cn',
      ),
    ],
  );
}
