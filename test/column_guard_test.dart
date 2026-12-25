// A role's column rules hold wherever rows are read or written, not only
// in the lists and the record form.
import 'package:elvendb/apis/guarded_tables.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart' as roles;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final db = DemoBase.schema();
  DBTable table(String id) => db.tables.firstWhere((t) => t.$id == id);
  final orders = table('orders');

  void deny(Set<(String, String, roles.Action)> rules) {
    GuardedTablesDB.denies = (t, k, a) => rules.contains((t, k, a));
    GuardedTablesDB.tableOf = (id) =>
        db.tables.where((t) => t.$id == id).firstOrNull;
    addTearDown(() {
      GuardedTablesDB.denies = null;
      GuardedTablesDB.tableOf = null;
    });
  }

  test('a row comes back without what a role keeps from view', () {
    deny({
      ('orders', 'amount', roles.Action.view),
      ('customers', 'name', roles.Action.view),
    });
    final row = <String, dynamic>{
      r'$id': 'o1',
      'number': 'SO-1',
      'amount': 12000,
      'customer': {r'$id': 'c1', 'name': '上海明远', 'city': 'Shanghai'},
    };
    GuardedTablesDB.hide(orders, row);
    expect(row.containsKey('amount'), isFalse);
    // The rest of the row is whole.
    expect(row['number'], 'SO-1');
    // A related row obeys its own table's rules.
    final customer = row['customer'] as Map;
    expect(customer.containsKey('name'), isFalse);
    expect(customer[r'$id'], 'c1');
  });

  test('what cannot be seen or changed is not sent', () {
    deny({
      ('orders', 'amount', roles.Action.view),
      ('orders', 'status', roles.Action.update),
    });
    final sent = {'amount': null, 'status': 'Paid', 'number': 'SO-2', 'x': 1};
    // A new row: only the unseen column is held back, so a page that
    // could not show a value cannot blank it.
    expect(GuardedTablesDB.sendable(orders, sent, changing: false), {
      'status': 'Paid',
      'number': 'SO-2',
      'x': 1,
    });
    // A change: nor is the column the role may not change.
    expect(GuardedTablesDB.sendable(orders, sent, changing: true), {
      'number': 'SO-2',
      'x': 1,
    });
    // Nothing to hold back: the same map goes out.
    final free = {'number': 'SO-3'};
    expect(
      identical(GuardedTablesDB.sendable(orders, free, changing: true), free),
      isTrue,
    );
    // No table (an administrator, or the company's own tables): untouched.
    expect(
      identical(GuardedTablesDB.sendable(null, sent, changing: true), sent),
      isTrue,
    );
  });

  test('money is written with the decimals its currency has', () {
    final amount =
        orders.columns.firstWhere((c) => c.key == 'amount') as ColumnCurrency;
    final was = amount.minorUnitsPerMajor;
    addTearDown(() => amount.minorUnitsPerMajor = was);
    String digits(String s) => s.replaceAll(RegExp(r'[^0-9.,]'), '');
    amount.minorUnitsPerMajor = 100;
    expect(digits(Hr.money(orders, 'amount', 1234567)), '12,345.67');
    amount.minorUnitsPerMajor = 1;
    expect(digits(Hr.money(orders, 'amount', 1234567)), '1,234,567');
    amount.minorUnitsPerMajor = 1000;
    expect(digits(Hr.money(orders, 'amount', 1234567)), '1,234.567');
  });
}
