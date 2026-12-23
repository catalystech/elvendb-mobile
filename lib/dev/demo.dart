// A build with made-up data and no server, for looking at the screens:
//   flutter run --dart-define=ELVEN_DEMO=true
// Nothing here is reachable in a normal build.
import 'package:elvendb_mobile/apis/core.dart';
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
      DueTask(id: '1', title: 'Site survey report', project: 'Pudong Warehouse', late: false, stepsDone: 3, steps: 5),
      DueTask(id: '2', title: 'Compare supplier quotes', project: 'Office Move', late: true, steps: 3),
    ],
  );
}
