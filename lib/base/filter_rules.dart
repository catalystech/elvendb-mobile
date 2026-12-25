// The rules a list of records can be narrowed by, as the desktop's
// filter has them: a column, a way to compare, and a value or several.
// Every rule must hold; each one is sent to the server as one query.
// Nothing here draws: filter_page.dart does.
import 'package:appwrite/appwrite.dart' show Query;
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/models/db.dart';
import 'package:flutter/foundation.dart' show listEquals;

/// The ways to compare, named as the server names them.
enum FilterOp {
  equal,
  notEqual,
  contains,
  notContains,
  startsWith,
  endsWith,
  greaterThan,
  greaterThanEqual,
  lessThan,
  lessThanEqual,
  isNull,
  isNotNull;

  /// Says something of the column alone, so there is no value to give.
  bool get valueless => this == isNull || this == isNotNull;

  /// May hold several values: any of them for the plain ones, none of
  /// them for the "not" ones.
  bool get several =>
      this == equal ||
      this == notEqual ||
      this == contains ||
      this == notContains;

  /// Holds for a record only when it holds for each value given.
  bool get negative => this == notEqual || this == notContains;
}

/// What kind of value a column holds, which decides the comparisons.
enum FilterType { text, number, date, tick, link }

/// How a value is put in on the phone.
enum FilterEditor { text, choice, whole, decimal, money, date, tick, link }

/// A column a list can be filtered by.
class FilterColumn {
  const FilterColumn({
    required this.key,
    required this.type,
    required this.editor,
    this.label,
    this.column,
    this.related,
  });

  /// When a record was added or last changed: every table has these.
  static const created = FilterColumn(
    key: r'$createdAt',
    type: FilterType.date,
    editor: FilterEditor.date,
  );
  static const updated = FilterColumn(
    key: r'$updatedAt',
    type: FilterType.date,
    editor: FilterEditor.date,
  );

  /// [c] as something to filter by, or null where it cannot be: lists,
  /// files, shapes on a map, times of day, and links to many records.
  static FilterColumn? of(DBColumn c) {
    if (c.status != ColumnStatus.available || c.array || Cells.isFile(c)) {
      return null;
    }
    FilterColumn as(FilterType type, FilterEditor editor, {String? related}) =>
        FilterColumn(
          key: c.key,
          label: c.label,
          column: c,
          type: type,
          // A column of choices is answered by choosing, whatever it
          // stores.
          editor: editor != FilterEditor.link && Cells.choices(c).isNotEmpty
              ? FilterEditor.choice
              : editor,
          related: related,
        );
    return switch (c) {
      ColumnRelationship() =>
        _many(c)
            ? null
            : as(FilterType.link, FilterEditor.link, related: c.relatedTable),
      // Text that keeps a record's id is a link in all but name.
      DBColumn(:final rowOf?) => as(
        FilterType.link,
        FilterEditor.link,
        related: rowOf,
      ),
      ColumnBoolean() => as(FilterType.tick, FilterEditor.tick),
      ColumnCurrency() => as(FilterType.number, FilterEditor.money),
      ColumnInteger() => as(FilterType.number, FilterEditor.whole),
      ColumnFloat() => as(FilterType.number, FilterEditor.decimal),
      ColumnDateTime(:final mode) =>
        mode == DateTimeMode.time
            ? null
            : as(FilterType.date, FilterEditor.date),
      ColumnPoint() || ColumnLine() || ColumnPolygon() => null,
      _ => as(FilterType.text, FilterEditor.text),
    };
  }

  static bool _many(ColumnRelationship c) =>
      c.relationType == RelationType.manyToMany ||
      (c.relationType == RelationType.oneToMany && c.side == Side.parent) ||
      (c.relationType == RelationType.manyToOne && c.side == Side.child);

  final String key;

  /// The column's own name; null for one that has none, and for the
  /// two every table has, which the page names.
  final String? label;
  final FilterType type;
  final FilterEditor editor;

  /// The table's column; null for created and updated.
  final DBColumn? column;

  /// For a link: the table the linked record is in.
  final String? related;

  /// The comparisons the desktop offers for this kind of column, the
  /// ones that take a value first.
  List<FilterOp> get ops => switch (type) {
    FilterType.text => const [
      FilterOp.equal,
      FilterOp.notEqual,
      FilterOp.contains,
      FilterOp.startsWith,
      FilterOp.endsWith,
      FilterOp.isNull,
      FilterOp.isNotNull,
    ],
    FilterType.number => const [
      FilterOp.equal,
      FilterOp.notEqual,
      FilterOp.greaterThan,
      FilterOp.greaterThanEqual,
      FilterOp.lessThan,
      FilterOp.lessThanEqual,
      FilterOp.isNull,
      FilterOp.isNotNull,
    ],
    FilterType.date => const [
      FilterOp.greaterThanEqual,
      FilterOp.greaterThan,
      FilterOp.lessThanEqual,
      FilterOp.lessThan,
      FilterOp.isNull,
      FilterOp.isNotNull,
    ],
    FilterType.tick || FilterType.link => const [
      FilterOp.equal,
      FilterOp.notEqual,
      FilterOp.isNull,
      FilterOp.isNotNull,
    ],
  };

  /// Whether [op] takes several values here: text and choices do, as
  /// on the desktop; a number, a date or a record is one.
  bool several(FilterOp op) =>
      op.several &&
      type == FilterType.text &&
      (editor == FilterEditor.text || editor == FilterEditor.choice);

  /// Whether [value] is the kind of thing this column is asked about.
  bool takes(Object value) => switch (editor) {
    FilterEditor.text || FilterEditor.link => value is String && value != '',
    FilterEditor.whole || FilterEditor.money => value is int,
    FilterEditor.decimal => value is num && value.isFinite,
    FilterEditor.date => value is DateTime,
    FilterEditor.tick => value is bool,
    FilterEditor.choice => true,
  };

  @override
  bool operator ==(Object other) =>
      other is FilterColumn &&
      other.key == key &&
      other.type == type &&
      other.editor == editor;

  @override
  int get hashCode => Object.hash(key, type, editor);
}

/// One rule: [column] compared by [op] with [values].
class FilterRule {
  const FilterRule(
    this.column,
    this.op, [
    this.values = const [],
    this.names = const {},
  ]);

  final FilterColumn column;
  final FilterOp op;

  /// What is compared with, as it is stored: text, a number, an amount
  /// in minor units, a day, a tick, a choice's stored value, or a
  /// linked record's id.
  final List<Object> values;

  /// For a link: what each chosen record is called, by its id. Only
  /// read on screen; the server is sent the id.
  final Map<String, String> names;

  String get key => column.key;

  /// Everything the rule needs is there, and it can be sent.
  bool get isComplete {
    if (!column.ops.contains(op) && op != FilterOp.notContains) return false;
    if (op.valueless) return true;
    if (values.isEmpty) return false;
    if (values.length > 1 && !column.several(op)) return false;
    return values.every(column.takes);
  }

  /// The day a date rule is measured from. A day is the whole of it:
  /// "after the 1st" starts on the 2nd, and "on or before the 1st"
  /// runs to its last moment.
  static DateTime dayBound(FilterOp op, DateTime day) =>
      op == FilterOp.greaterThan || op == FilterOp.lessThanEqual
      ? DateTime(day.year, day.month, day.day, 23, 59, 59, 999)
      : DateTime(day.year, day.month, day.day);

  /// A value as the server is sent it. A day goes as it reads on the
  /// wall, with no zone, the way the desktop sends and stores one.
  Object _sent(Object value) =>
      value is DateTime ? dayBound(op, value).toIso8601String() : value;

  /// The rule as the server's queries, the desktop's mapping name for
  /// name: one query, or none while the rule is not complete.
  List<String> toQueries() {
    if (!isComplete) return const [];
    final sent = [for (final v in values) _sent(v)];
    final one = sent.firstOrNull;
    return [
      switch (op) {
        FilterOp.isNull => Query.isNull(key),
        FilterOp.isNotNull => Query.isNotNull(key),
        // Any of the values.
        FilterOp.equal => Query.equal(key, sent.length > 1 ? sent : one),
        FilterOp.contains => Query.contains(key, sent.length > 1 ? sent : one),
        // None of the values: one query each, all of which must hold.
        FilterOp.notEqual => _each(sent, (v) => Query.notEqual(key, v)),
        FilterOp.notContains => _each(sent, (v) => Query.notContains(key, v)),
        FilterOp.startsWith => Query.startsWith(key, '$one'),
        FilterOp.endsWith => Query.endsWith(key, '$one'),
        FilterOp.greaterThan => Query.greaterThan(key, one),
        FilterOp.greaterThanEqual => Query.greaterThanEqual(key, one),
        FilterOp.lessThan => Query.lessThan(key, one),
        FilterOp.lessThanEqual => Query.lessThanEqual(key, one),
      },
    ];
  }

  static String _each(List<Object> values, String Function(Object) query) {
    final each = [for (final v in values) query(v)];
    return each.length == 1 ? each.single : Query.and(each);
  }

  @override
  bool operator ==(Object other) =>
      other is FilterRule &&
      other.column == column &&
      other.op == op &&
      listEquals(other.values, values);

  @override
  int get hashCode => Object.hash(column, op, Object.hashAll(values));
}

/// The rules a list is asked with, as one value: two sets of the same
/// rules in the same order are the same question.
class FilterSet {
  const FilterSet(this.rules);

  final List<FilterRule> rules;

  @override
  bool operator ==(Object other) =>
      other is FilterSet && listEquals(other.rules, rules);

  @override
  int get hashCode => Object.hashAll(rules);
}

class FilterRules {
  FilterRules._();

  /// The columns of [t] a person may filter by: those their role may
  /// view ([hidden] says which it may not) that hold something a rule
  /// can be made of, in the table's order, then created and updated.
  static List<FilterColumn> columns(
    DBTable t, {
    required bool Function(String key) hidden,
  }) => [
    for (final c in t.columns)
      if (!hidden(c.key)) ?FilterColumn.of(c),
    FilterColumn.created,
    FilterColumn.updated,
  ];

  /// Every complete rule as the server's queries. All of them must
  /// hold: there is no "or" between rules.
  static List<String> queries(Iterable<FilterRule> rules) => [
    for (final r in rules) ...r.toQueries(),
  ];

  /// Stands for a rule on a column that no single quick chip says.
  static const other = Object();

  /// What the quick chips of column [key] show as chosen: null with no
  /// rule on it ("All"), the value where the one rule on it is "is
  /// this value", and [other] for any rule a chip cannot say.
  static Object? chipValue(List<FilterRule> rules, String key) {
    final on = [
      for (final r in rules)
        if (r.key == key) r,
    ];
    if (on.isEmpty) return null;
    final only = on.length == 1 ? on.first : null;
    if (only != null && only.op == FilterOp.equal && only.values.length == 1) {
      return only.values.single;
    }
    return other;
  }

  /// The rules after a quick chip of [column] is tapped: every rule on
  /// that column gives way to "is [value]", put where the first of them
  /// stood, or to nothing when [value] is null ("All").
  static List<FilterRule> withChip(
    List<FilterRule> rules,
    FilterColumn column,
    Object? value,
  ) {
    final out = <FilterRule>[];
    var placed = value == null;
    for (final r in rules) {
      if (r.key != column.key) {
        out.add(r);
      } else if (!placed) {
        out.add(FilterRule(column, FilterOp.equal, [value!]));
        placed = true;
      }
    }
    if (!placed) out.add(FilterRule(column, FilterOp.equal, [value!]));
    return out;
  }

  /// The rules the quick chips of column [key] do not already show,
  /// for the row of rule chips beside them.
  static List<FilterRule> beside(List<FilterRule> rules, String? key) {
    if (key == null) return rules;
    final chip = chipValue(rules, key);
    if (chip == null || identical(chip, other)) return rules;
    return [
      for (final r in rules)
        if (r.key != key) r,
    ];
  }
}
