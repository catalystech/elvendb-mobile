// How a value in a table reads on screen, and how a row gets its name.
// The rules follow the desktop's so the two never disagree.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart' as roles;

class Cells {
  Cells._();

  /// A column that holds files: the id of each, kept as text.
  static bool isFile(DBColumn c) =>
      c.isFile == true && (c is ColumnString || c is ColumnVarchar);

  static bool isLongText(DBColumn c) =>
      c is ColumnText ||
      c is ColumnMediumText ||
      c is ColumnLongText ||
      (c is ColumnString && (c.isTextField || (c.maxLines ?? 1) > 1)) ||
      (c is ColumnVarchar && (c.isTextField || (c.maxLines ?? 1) > 1));

  /// The choices a column offers, as (stored value, label).
  static List<(Object, String)> choices(DBColumn c) {
    final options = c.options ?? const [];
    if (options.isNotEmpty) {
      return [
        for (final o in options)
          if (o.element != null) (o.element as Object, o.label),
      ];
    }
    if (c is ColumnEnum) return [for (final e in c.elements) (e, sentence(e))];
    return const [];
  }

  /// The label of a stored [value] among the column's choices, or the
  /// value itself where it is not one of them.
  static String choiceLabel(DBColumn c, Object value) {
    for (final (stored, label) in choices(c)) {
      if ('$stored' == '$value') return label;
    }
    return '$value';
  }

  static String sentence(String text) {
    final t = text.replaceAll('_', ' ').trim();
    if (t.isEmpty) return t;
    return t[0].toUpperCase() + t.substring(1);
  }

  /// "1440000.5" as "1,440,000.5".
  static String grouped(String amount) {
    final m = RegExp(r'^(-?)(\d+)(\.\d+)?$').firstMatch(amount);
    if (m == null) return amount;
    final whole = m
        .group(2)!
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return '${m.group(1)}$whole${m.group(3) ?? ''}';
  }

  /// How many decimals an amount has when [perMajor] minor units make
  /// one: none for 1, two for 100, three for 1000.
  static int decimals(int perMajor) {
    var n = 0;
    for (var x = perMajor; x >= 10; x ~/= 10) {
      n++;
    }
    return n;
  }

  /// Minor units as the amount a person reads: 150050 with 100 to the
  /// unit is "1500.5".
  static String major(num? minor, int perMajor) {
    if (minor == null) return '';
    final per = perMajor < 1 ? 1 : perMajor;
    final text = (minor / per).toStringAsFixed(decimals(per));
    if (!text.contains('.')) return text;
    return text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }

  /// What a person typed as a number, or null. A comma is read as the
  /// decimal point where the phone's keypad gives one in its place, and
  /// as a thousands mark where it sits like one.
  static double? number(String typed) {
    var t = typed.trim().replaceAll(RegExp(r'[\s\u00A0]'), '');
    if (t.contains(',')) {
      if (t.contains('.') || RegExp(r'^-?\d{1,3}(,\d{3})+$').hasMatch(t)) {
        t = t.replaceAll(',', '');
      } else if (','.allMatches(t).length == 1) {
        t = t.replaceAll(',', '.');
      } else {
        return null;
      }
    }
    return double.tryParse(t);
  }

  /// What a person typed as the minor units to store, or null.
  static int? minor(String text, int perMajor) {
    final amount = number(text);
    if (amount == null || !amount.isFinite) return null;
    return (amount * (perMajor < 1 ? 1 : perMajor)).round();
  }

  static String money(ColumnCurrency c, num? minorUnits) => minorUnits == null
      ? ''
      : c.withSign(grouped(major(minorUnits, c.minorUnitsPerMajor)));

  /// A stored moment. The desktop keeps the time on the wall where it was
  /// entered and never shifts it by zone, so neither does this.
  static DateTime? moment(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    final t = DateTime.tryParse('$value');
    if (t == null) return null;
    return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }

  static String date(ColumnDateTime c, Object? value) {
    final t = moment(value);
    if (t == null) return value == null ? '' : '$value';
    return Core.instance.formatDate(
      t,
      dateOnly: c.mode == DateTimeMode.date,
      timeOnly: c.mode == DateTimeMode.time,
    );
  }

  /// A column the person's role is told not to read.
  static bool hidden(DBTable t, String key) =>
      PermissionResolver.instance.columnDenied(t.$id, key, roles.Action.view);

  static DBTable? table(String id) {
    for (final t in Core.instance.central.db.tables) {
      if (t.$id == id) return t;
    }
    return null;
  }

  static DBColumn? column(DBTable t, String key) {
    for (final c in t.columns) {
      if (c.key == key) return c;
    }
    return null;
  }

  /// One value of [c] as text. [yes] and [no] are the words for a tick.
  static String one(
    DBColumn c,
    Object? value, {
    String yes = 'Yes',
    String no = 'No',
    int depth = 0,
  }) {
    if (value == null) return '';
    if (c is ColumnRelationship) {
      if (value is Map) {
        final related = table(c.relatedTable);
        final id = '${value[r'$id'] ?? ''}';
        if (related == null || depth >= 2) return id;
        return title(
          related,
          Map<String, dynamic>.from(value),
          id,
          depth: depth + 1,
        );
      }
      return '$value';
    }
    if (choices(c).isNotEmpty) return choiceLabel(c, value);
    if (c is ColumnDateTime) return date(c, value);
    if (c is ColumnCurrency) {
      return value is num ? money(c, value) : '$value';
    }
    if (c is ColumnBoolean) return value == true ? yes : no;
    return '$value';
  }

  /// A cell as text: a list reads as its parts, a link as the linked
  /// row's name.
  static String text(
    DBColumn c,
    Object? value, {
    String yes = 'Yes',
    String no = 'No',
  }) {
    if (value == null) return '';
    if (value is List) {
      final parts = [
        for (final v in value) one(c, v, yes: yes, no: no),
      ].where((x) => x.isNotEmpty).toList();
      if (parts.length <= 3) return parts.join(', ');
      return '${parts.take(3).join(', ')} +${parts.length - 3}';
    }
    return one(c, value, yes: yes, no: no);
  }

  /// The name a row goes by: the columns its table names for that, joined,
  /// or its id where there are none.
  static String title(
    DBTable t,
    Map<String, dynamic> data,
    String id, {
    int depth = 0,
  }) {
    final parts = <String>[];
    for (final key in t.displayName ?? const <String>[]) {
      final c = column(t, key);
      final value = data[key];
      if (c == null || value == null || hidden(t, key)) continue;
      var text = value is List
          ? Cells.text(c, value)
          : one(c, value, depth: depth);
      if (key == 'status' && choices(c).isEmpty) text = sentence(text);
      if (text.trim().isNotEmpty) parts.add(text.trim());
    }
    if (parts.isEmpty) return fallbackTitle(t, data, id);
    return parts.join(t.separator ?? ' ');
  }

  /// With no naming columns, the first plain text the row has says more
  /// than its id does.
  static String fallbackTitle(DBTable t, Map<String, dynamic> data, String id) {
    for (final c in t.columns) {
      if (c is! ColumnString && c is! ColumnVarchar) continue;
      if (c.array || isFile(c) || c.rowOf != null) continue;
      if (hidden(t, c.key)) continue;
      final v = data[c.key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return id;
  }

  /// The columns whose text a row is found by.
  static List<DBColumn> nameColumns(DBTable t) {
    final named = [
      for (final key in t.displayName ?? const <String>[])
        if (column(t, key) case final c?)
          if ((c is ColumnString || c is ColumnVarchar) &&
              !c.array &&
              !hidden(t, key))
            c,
    ];
    if (named.isNotEmpty) return named;
    for (final c in t.columns) {
      if ((c is ColumnString || c is ColumnVarchar) &&
          !c.array &&
          !isFile(c) &&
          c.rowOf == null &&
          !hidden(t, c.key) &&
          choices(c).isEmpty) {
        return [c];
      }
    }
    return const [];
  }

  static String bytes(int size) {
    if (size < 1024) return '$size B';
    const units = ['KB', 'MB', 'GB', 'TB'];
    var n = size / 1024;
    var i = 0;
    while (n >= 1024 && i < units.length - 1) {
      n /= 1024;
      i++;
    }
    return '${n >= 100 || n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(1)} ${units[i]}';
  }
}
