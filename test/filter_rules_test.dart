// The filter's rules, pinned to the desktop's: which comparisons each
// kind of column offers, when a rule is complete, what each one sends
// to the server, which columns a role is offered, and that the quick
// chips and the rules are one mechanism.
import 'package:appwrite/appwrite.dart' show Query;
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/filter_rules.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/models/db.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final db = DemoBase.schema();
  DBTable table(String id) => db.tables.firstWhere((t) => t.$id == id);
  final orders = table('orders');
  final customers = table('customers');
  FilterColumn col(DBTable t, String key) =>
      FilterColumn.of(t.columns.firstWhere((c) => c.key == key))!;

  final number = col(orders, 'number');
  final customer = col(orders, 'customer');
  final amount = col(orders, 'amount');
  final status = col(orders, 'status');
  final due = col(orders, 'due');
  final paid = col(orders, 'paid');
  final rating = col(table('suppliers'), 'rating');
  final stock = col(table('products'), 'stock');

  test('each kind of column is told apart', () {
    expect((number.type, number.editor), (FilterType.text, FilterEditor.text));
    expect(
      (status.type, status.editor),
      (FilterType.text, FilterEditor.choice),
    );
    expect(
      (amount.type, amount.editor),
      (FilterType.number, FilterEditor.money),
    );
    expect((stock.type, stock.editor), (FilterType.number, FilterEditor.whole));
    expect(
      (rating.type, rating.editor),
      (FilterType.number, FilterEditor.decimal),
    );
    expect((due.type, due.editor), (FilterType.date, FilterEditor.date));
    expect((paid.type, paid.editor), (FilterType.tick, FilterEditor.tick));
    expect(
      (customer.type, customer.editor),
      (FilterType.link, FilterEditor.link),
    );
    expect(customer.related, 'customers');
  });

  test('operators per type are the desktop\'s', () {
    const empty = [FilterOp.isNull, FilterOp.isNotNull];
    // Text and choices: no ordering, and "contains" is kept.
    for (final c in [number, status]) {
      expect(c.ops.toSet(), {
        FilterOp.equal,
        FilterOp.notEqual,
        FilterOp.contains,
        FilterOp.startsWith,
        FilterOp.endsWith,
        ...empty,
      });
    }
    // Numbers and money: ordering, and no "contains".
    for (final c in [amount, stock, rating]) {
      expect(c.ops.toSet(), {
        FilterOp.equal,
        FilterOp.notEqual,
        FilterOp.greaterThan,
        FilterOp.greaterThanEqual,
        FilterOp.lessThan,
        FilterOp.lessThanEqual,
        ...empty,
      });
    }
    // Dates: ordering only, no "equal".
    for (final c in [due, FilterColumn.created, FilterColumn.updated]) {
      expect(c.ops.toSet(), {
        FilterOp.greaterThan,
        FilterOp.greaterThanEqual,
        FilterOp.lessThan,
        FilterOp.lessThanEqual,
        ...empty,
      });
    }
    for (final c in [paid, customer]) {
      expect(c.ops.toSet(), {FilterOp.equal, FilterOp.notEqual, ...empty});
    }
    // Every kind can be asked whether it is empty.
    for (final c in [number, status, amount, due, paid, customer]) {
      expect(c.ops, containsAll(empty));
    }
  });

  test('several values only where the desktop takes them', () {
    for (final op in FilterOp.values) {
      final several =
          op == FilterOp.equal ||
          op == FilterOp.notEqual ||
          op == FilterOp.contains ||
          op == FilterOp.notContains;
      expect(number.several(op), several, reason: '$op');
      expect(status.several(op), several, reason: '$op');
      // A number, a day, a tick and a record are one value each.
      for (final c in [amount, due, paid, customer]) {
        expect(c.several(op), false, reason: '${c.key} $op');
      }
    }
  });

  test('completeness', () {
    // Nothing to give for "is empty".
    expect(
      const FilterRule(FilterColumn.created, FilterOp.isNull).isComplete,
      true,
    );
    expect(FilterRule(amount, FilterOp.isNotNull).isComplete, true);
    // A value is needed otherwise, and of the right kind.
    expect(FilterRule(number, FilterOp.equal).isComplete, false);
    expect(FilterRule(number, FilterOp.equal, const ['']).isComplete, false);
    expect(FilterRule(number, FilterOp.equal, const ['SO']).isComplete, true);
    expect(
      FilterRule(amount, FilterOp.greaterThan, const ['12']).isComplete,
      false,
    );
    expect(
      FilterRule(amount, FilterOp.greaterThan, const [12.5]).isComplete,
      false,
    );
    expect(
      FilterRule(amount, FilterOp.greaterThan, const [1250]).isComplete,
      true,
    );
    expect(FilterRule(rating, FilterOp.lessThan, const [4.5]).isComplete, true);
    expect(
      FilterRule(due, FilterOp.lessThan, const ['2026-12-01']).isComplete,
      false,
    );
    expect(
      FilterRule(due, FilterOp.lessThan, [DateTime(2026, 12)]).isComplete,
      true,
    );
    expect(FilterRule(paid, FilterOp.equal, const ['yes']).isComplete, false);
    expect(FilterRule(paid, FilterOp.equal, const [false]).isComplete, true);
    expect(FilterRule(customer, FilterOp.equal, const ['c1']).isComplete, true);
    // Several only where several are taken.
    expect(
      FilterRule(status, FilterOp.equal, const ['draft', 'paid']).isComplete,
      true,
    );
    expect(
      FilterRule(status, FilterOp.startsWith, const ['dr', 'pa']).isComplete,
      false,
    );
    expect(FilterRule(amount, FilterOp.equal, const [1, 2]).isComplete, false);
    expect(
      FilterRule(customer, FilterOp.equal, const ['c1', 'c2']).isComplete,
      false,
    );
    // An operator the column does not offer.
    expect(
      FilterRule(due, FilterOp.equal, [DateTime(2026, 12)]).isComplete,
      false,
    );
    expect(FilterRule(amount, FilterOp.contains, const [1]).isComplete, false);
    expect(
      FilterRule(paid, FilterOp.greaterThan, const [true]).isComplete,
      false,
    );
    // What is not complete sends nothing.
    expect(FilterRule(number, FilterOp.equal).toQueries(), isEmpty);
  });

  test('toQueries, the desktop\'s mapping', () {
    String one(FilterRule r) => r.toQueries().single;
    // Text: one value, then several as one query holding a list.
    expect(
      one(FilterRule(number, FilterOp.equal, const ['SO-1'])),
      Query.equal('number', 'SO-1'),
    );
    expect(
      one(FilterRule(number, FilterOp.equal, const ['SO-1', 'SO-2'])),
      Query.equal('number', ['SO-1', 'SO-2']),
    );
    expect(
      one(FilterRule(number, FilterOp.contains, const ['11'])),
      Query.contains('number', '11'),
    );
    expect(
      one(FilterRule(number, FilterOp.contains, const ['11', '12'])),
      Query.contains('number', ['11', '12']),
    );
    expect(
      one(FilterRule(number, FilterOp.startsWith, const ['SO'])),
      Query.startsWith('number', 'SO'),
    );
    expect(
      one(FilterRule(number, FilterOp.endsWith, const ['84'])),
      Query.endsWith('number', '84'),
    );
    // The negatives: one query a value, all of which must hold.
    expect(
      one(FilterRule(number, FilterOp.notEqual, const ['SO-1'])),
      Query.notEqual('number', 'SO-1'),
    );
    expect(
      one(FilterRule(status, FilterOp.notEqual, const ['draft', 'paid'])),
      Query.and([
        Query.notEqual('status', 'draft'),
        Query.notEqual('status', 'paid'),
      ]),
    );
    expect(
      one(FilterRule(number, FilterOp.notContains, const ['x'])),
      Query.notContains('number', 'x'),
    );
    expect(
      one(FilterRule(number, FilterOp.notContains, const ['x', 'y'])),
      Query.and([
        Query.notContains('number', 'x'),
        Query.notContains('number', 'y'),
      ]),
    );
    // A choice goes as its stored value, never its label.
    expect(
      one(
        FilterRule(col(customers, 'tier'), FilterOp.equal, const [
          'key',
          'regular',
        ]),
      ),
      Query.equal('tier', ['key', 'regular']),
    );
    // Numbers; money in whole minor units.
    final yuan = Cells.minor('10,000', 100)!;
    expect(yuan, 1000000);
    expect(
      one(FilterRule(amount, FilterOp.equal, [yuan])),
      Query.equal('amount', 1000000),
    );
    expect(
      one(FilterRule(amount, FilterOp.notEqual, [yuan])),
      Query.notEqual('amount', 1000000),
    );
    expect(
      one(FilterRule(amount, FilterOp.greaterThan, [yuan])),
      Query.greaterThan('amount', 1000000),
    );
    expect(
      one(FilterRule(amount, FilterOp.greaterThanEqual, [yuan])),
      Query.greaterThanEqual('amount', 1000000),
    );
    expect(
      one(FilterRule(stock, FilterOp.lessThan, const [20])),
      Query.lessThan('stock', 20),
    );
    expect(
      one(FilterRule(rating, FilterOp.lessThanEqual, const [4.5])),
      Query.lessThanEqual('rating', 4.5),
    );
    // A day goes as ISO-8601 on the wall, and is the whole of the day.
    final day = DateTime(2026, 12, 1);
    expect(
      one(FilterRule(due, FilterOp.greaterThanEqual, [day])),
      Query.greaterThanEqual('due', '2026-12-01T00:00:00.000'),
    );
    expect(
      one(FilterRule(due, FilterOp.lessThan, [day])),
      Query.lessThan('due', '2026-12-01T00:00:00.000'),
    );
    expect(
      one(FilterRule(due, FilterOp.greaterThan, [day])),
      Query.greaterThan('due', '2026-12-01T23:59:59.999'),
    );
    expect(
      one(FilterRule(due, FilterOp.lessThanEqual, [day])),
      Query.lessThanEqual('due', '2026-12-01T23:59:59.999'),
    );
    expect(
      one(FilterRule(FilterColumn.created, FilterOp.greaterThanEqual, [day])),
      Query.greaterThanEqual(r'$createdAt', '2026-12-01T00:00:00.000'),
    );
    // A tick, and a link by the linked record's id.
    expect(
      one(FilterRule(paid, FilterOp.equal, const [true])),
      Query.equal('paid', true),
    );
    expect(
      one(FilterRule(paid, FilterOp.notEqual, const [true])),
      Query.notEqual('paid', true),
    );
    expect(
      one(
        FilterRule(
          customer,
          FilterOp.equal,
          const ['c1'],
          const {'c1': '上海明远电器有限公司'},
        ),
      ),
      Query.equal('customer', 'c1'),
    );
    expect(
      one(FilterRule(customer, FilterOp.notEqual, const ['c1'])),
      Query.notEqual('customer', 'c1'),
    );
    // Empty or not, of any kind.
    expect(
      one(FilterRule(customer, FilterOp.isNull)),
      Query.isNull('customer'),
    );
    expect(one(FilterRule(due, FilterOp.isNotNull)), Query.isNotNull('due'));
    // Rules are only ever "and": one query each, side by side.
    expect(
      FilterRules.queries([
        FilterRule(status, FilterOp.equal, const ['paid']),
        FilterRule(number, FilterOp.equal),
        FilterRule(amount, FilterOp.greaterThan, [yuan]),
      ]),
      [Query.equal('status', 'paid'), Query.greaterThan('amount', 1000000)],
    );
  });

  test('only viewable, filterable columns are offered', () {
    List<String> keys(DBTable t, [Set<String> denied = const {}]) => [
      for (final c in FilterRules.columns(t, hidden: denied.contains)) c.key,
    ];
    // Files (the contract) are left out; created and updated close.
    expect(keys(orders), [
      'number',
      'customer',
      'amount',
      'status',
      'due',
      'paid',
      'remarks',
      r'$createdAt',
      r'$updatedAt',
    ]);
    // What the role may not view cannot be asked about either.
    expect(keys(orders, {'amount', 'customer'}), [
      'number',
      'status',
      'due',
      'paid',
      'remarks',
      r'$createdAt',
      r'$updatedAt',
    ]);
    // Lists, columns not ready, times of day and links to many are out.
    final at = DateTime(2026);
    DBColumn text(
      String key, {
      bool array = false,
      ColumnStatus status = ColumnStatus.available,
    }) => ColumnString(
      key: key,
      array: array,
      required: false,
      status: status,
      createdAt: at,
      updatedAt: at,
      size: 100,
      encrypt: false,
    );
    expect(FilterColumn.of(text('a')), isNotNull);
    expect(FilterColumn.of(text('a', array: true)), isNull);
    expect(FilterColumn.of(text('a', status: ColumnStatus.processing)), isNull);
    expect(
      FilterColumn.of(
        ColumnDateTime(
          key: 't',
          array: false,
          required: false,
          status: ColumnStatus.available,
          createdAt: at,
          updatedAt: at,
          mode: DateTimeMode.time,
        ),
      ),
      isNull,
    );
    ColumnRelationship link(RelationType type, Side side) => ColumnRelationship(
      key: 'l',
      side: side,
      twoWay: false,
      array: false,
      onDelete: OnDelete.setNull,
      status: ColumnStatus.available,
      createdAt: at,
      updatedAt: at,
      relatedTable: 'customers',
      relationType: type,
    );
    expect(
      FilterColumn.of(link(RelationType.manyToOne, Side.parent)),
      isNotNull,
    );
    expect(
      FilterColumn.of(link(RelationType.oneToOne, Side.parent)),
      isNotNull,
    );
    expect(FilterColumn.of(link(RelationType.manyToMany, Side.parent)), isNull);
    expect(FilterColumn.of(link(RelationType.oneToMany, Side.parent)), isNull);
  });

  test('the quick chips and the rules are one mechanism', () {
    final big = FilterRule(amount, FilterOp.greaterThan, const [1000000]);
    // No rule on the state: "All".
    expect(FilterRules.chipValue([big], 'status'), isNull);
    // A chip writes "status is this", after the rules already there.
    var rules = FilterRules.withChip([big], status, 'paid');
    expect(rules, [
      big,
      FilterRule(status, FilterOp.equal, const ['paid']),
    ]);
    expect(FilterRules.chipValue(rules, 'status'), 'paid');
    // The lit chip is that rule, so the row beside it does not repeat it.
    expect(FilterRules.beside(rules, 'status'), [big]);
    // Another chip takes its place, where it stood.
    rules = FilterRules.withChip(
      [
        FilterRule(status, FilterOp.equal, const ['paid']),
        big,
      ],
      status,
      'draft',
    );
    expect(rules, [
      FilterRule(status, FilterOp.equal, const ['draft']),
      big,
    ]);
    // "All" takes every rule on the state away, and no other.
    expect(FilterRules.withChip(rules, status, null), [big]);
    // A rule from the builder that says the same lights the chip.
    expect(
      FilterRules.chipValue([
        FilterRule(status, FilterOp.equal, const ['shipped']),
      ], 'status'),
      'shipped',
    );
    // A rule no chip can say lights none, and shows among the rules.
    final either = FilterRule(status, FilterOp.equal, const ['draft', 'paid']);
    final not = FilterRule(status, FilterOp.notEqual, const ['draft']);
    for (final odd in [either, not, FilterRule(status, FilterOp.isNull)]) {
      expect(
        identical(FilterRules.chipValue([odd], 'status'), FilterRules.other),
        true,
      );
      expect(FilterRules.beside([odd, big], 'status'), [odd, big]);
    }
    expect(
      identical(
        FilterRules.chipValue([not, either], 'status'),
        FilterRules.other,
      ),
      true,
    );
    // A chip then replaces all of them with its one rule: no two rules
    // on the state can contradict each other.
    expect(FilterRules.withChip([not, big, either], status, 'paid'), [
      FilterRule(status, FilterOp.equal, const ['paid']),
      big,
    ]);
    // Two sets of the same rules are the same question to the list.
    expect(
      FilterSet([big, not]),
      FilterSet([
        big,
        FilterRule(status, FilterOp.notEqual, const ['draft']),
      ]),
    );
    expect(FilterSet([big, not]) == FilterSet([not, big]), false);
  });

  test('the demo judges its records by the same rules', () {
    final row = {
      'number': 'SO-2026-1184',
      'customer': 'c1',
      'amount': 12860000,
      'status': 'confirmed',
      'due': '2027-01-08T00:00:00.000+00:00',
      'paid': false,
    };
    bool passes(FilterColumn c, FilterOp op, [List<Object> v = const []]) =>
        DemoBase.passes(FilterRule(c, op, v), row);
    expect(passes(number, FilterOp.startsWith, ['so-2026']), true);
    expect(passes(number, FilterOp.endsWith, ['85']), false);
    expect(passes(number, FilterOp.contains, ['999', '118']), true);
    expect(passes(status, FilterOp.equal, ['draft', 'confirmed']), true);
    expect(passes(status, FilterOp.notEqual, ['draft', 'confirmed']), false);
    expect(passes(status, FilterOp.notEqual, ['draft', 'paid']), true);
    expect(passes(amount, FilterOp.greaterThan, [12860000]), false);
    expect(passes(amount, FilterOp.greaterThanEqual, [12860000]), true);
    expect(passes(amount, FilterOp.lessThan, [20000000]), true);
    final day = DateTime(2027, 1, 8);
    expect(passes(due, FilterOp.greaterThan, [day]), false);
    expect(passes(due, FilterOp.greaterThanEqual, [day]), true);
    expect(passes(due, FilterOp.lessThanEqual, [day]), true);
    expect(passes(due, FilterOp.lessThan, [day]), false);
    expect(passes(paid, FilterOp.equal, [false]), true);
    expect(passes(customer, FilterOp.equal, ['c1']), true);
    expect(passes(customer, FilterOp.notEqual, ['c1']), false);
    expect(passes(col(orders, 'remarks'), FilterOp.isNull), true);
    expect(passes(due, FilterOp.isNotNull), true);
  });
}
