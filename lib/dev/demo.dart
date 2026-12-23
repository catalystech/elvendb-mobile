// A build with made-up data and no server, for looking at the screens:
//   flutter run --dart-define=ELVEN_DEMO=true
// Nothing here is reachable in a normal build.
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/apps/hr/leave_repo.dart';
import 'package:elvendb_mobile/apps/projects/tasks_repo.dart';
import 'package:elvendb_mobile/home/feed.dart';
import 'package:elvendb_mobile/models/clients.dart';
import 'package:elvendb_mobile/models/db.dart';

const kDemo = bool.fromEnvironment('ELVEN_DEMO');

class Demo {
  Demo._();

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
      ClientDB(total: 0, tables: []),
    );
  }

  static HomeFeed feed() => HomeFeed(
    asks: [
      LeaveAsk(
        id: 'a',
        person: '陈伟',
        days: 3,
        type: 'Annual leave',
        from: DateTime(2026, 12, 29),
        to: DateTime(2026, 12, 31),
        reason: 'Family visit in Suzhou.',
      ),
      LeaveAsk(
        id: 'b',
        person: '李娜',
        days: 1,
        type: 'Sick leave',
        from: DateTime(2026, 12, 23),
        to: DateTime(2026, 12, 23),
      ),
    ],
    due: [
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
      ),
    ],
  );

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
                body: 'Landlord says bay 3 is blocked until Friday. Use the bay 2 photos for now.',
              ),
            ],
          ),
  );

  static List<LeaveKind> leaveKinds() => [
    LeaveKind(id: 'annual', name: 'Annual leave', allowance: 12, used: 4.5),
    LeaveKind(id: 'sick', name: 'Sick leave', allowance: 10, used: 0),
    LeaveKind(id: 'personal', name: 'Personal leave', allowance: 2, used: 0),
  ];
}
