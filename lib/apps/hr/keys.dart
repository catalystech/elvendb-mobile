// Human Resources: the client's tables and columns behind the app's keys,
// and reading the values a row page holds.
import 'package:elvendb/models/app.dart';
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/hr/settings.dart';
import 'package:elvendb/apps/shared/employees.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/config/apps.dart';
import 'package:elvendb/models/db.dart';
import 'package:intl/intl.dart';

class Hr {
  Hr._();

  static String get appId => ElvenApps.HR_APP;

  /// Role actions (permissions of type "action") the module asks about.
  /// The app as this workspace has it; null when it is not installed.
  static AppInstall? get install {
    try {
      return Core.instance.central.getApp(appId);
    } catch (_) {
      return null;
    }
  }

  static const approveLeave = 'hr.approveLeave';
  static const runPayroll = 'hr.runPayroll';

  static DBTable table(String key) =>
      AppAccessHelper.instance.getTable(key, appId);

  /// [table], or null when the app's table [key] is not bound (an older
  /// install, or a table the client chose not to map).
  static DBTable? tableOrNull(String key) {
    try {
      return table(key);
    } catch (_) {
      return null;
    }
  }

  /// The label of an option [value] of [column] in [table] ("On leave"
  /// for `leave`); the value itself when it has none.
  static String label(DBTable table, String? column, Object? value) {
    if (value == null || column == null) return '';
    try {
      return table.getColumnByKey(column).getValue(value);
    } catch (_) {
      return '$value';
    }
  }

  /// The choices of an option column, as the workspace has them.
  static List<String> options(DBTable table, String? column) {
    if (column == null) return const [];
    try {
      final col = table.getColumnByKey(column);
      return col is ColumnEnum ? col.elements : const [];
    } catch (_) {
      return const [];
    }
  }

  /// An amount of a currency column, which is kept in minor units.
  static String money(DBTable table, String? column, Object? value) {
    if (value == null || column == null) return '';
    final amount = numberOf(value);
    try {
      final col = table.getColumnByKey(column);
      if (col is ColumnCurrency) {
        // As many decimals as the currency has: none for one kept in
        // whole units, three for dinars.
        final per = col.minorUnitsPerMajor < 1 ? 1 : col.minorUnitsPerMajor;
        final places = Cells.decimals(per);
        final text = NumberFormat(
          places == 0 ? '#,##0' : '#,##0.${'0' * places}',
        ).format(amount / per);
        return '${HrSettings.current.lead(col.currencyCode)}$text';
      }
    } catch (_) {}
    return NumberFormat('#,##0.##').format(amount);
  }

  /// The client's column for the app's [column] of table [key]; null when
  /// it is not bound.
  static String? col(String key, String column) {
    final binding = Core.instance.central.getApp(appId).tableBindings[key];
    if (binding is! Map) return null;
    final bound = binding[column];
    return bound is String ? bound : null;
  }

  /// A relation's id, however the page holds it (a row, a map or the id).
  static String? idOf(Object? value) => switch (value) {
    aw.Row row => row.$id,
    Map map => map[r'$id'] as String?,
    String id => id,
    _ => null,
  };

  static DateTime? dateOf(Object? value) => switch (value) {
    DateTime date => date,
    String text => DateTime.tryParse(text),
    _ => null,
  };

  static double numberOf(Object? value) => switch (value) {
    num n => n.toDouble(),
    String text => double.tryParse(text) ?? 0,
    _ => 0,
  };

  /// The workspace's working days from [from] to [to], inclusive: its
  /// work week, less its public holidays.
  static int workingDays(DateTime from, DateTime to) =>
      HrSettings.current.workingDays(from, to);

  /// The employee row linked to the signed-in user; null when there is none.
  ///
  /// [app] is the app whose employees table to look in (it is shared, so
  /// usually the same table whichever app asks).
  static Future<String?> myEmployeeId([String? app]) async {
    final userId = Core.instance.current?.$id;
    if (userId == null) return null;
    final DBTable employees;
    final String? column;
    try {
      employees = AppAccessHelper.instance.getTable(
        Employees.tableKey,
        app ?? appId,
      );
      column = Employees.userColumn(employees.$id);
    } catch (_) {
      return null;
    }
    if (column == null) return null;
    return HrSelf.employee(
      byUser: () async {
        final res = await Core.instance.tablesDB.listRows(
          databaseId: Core.instance.db,
          tableId: employees.$id,
          queries: [Query.equal(column!, userId), Query.limit(1)],
        );
        return res.rows.isEmpty ? null : res.rows.first.$id;
      },
      // Finaxt's employees carry their user's own id as the row's id,
      // linked or not.
      byRowId: () async {
        final own = await Core.instance.tablesDB.getRow(
          databaseId: Core.instance.db,
          tableId: employees.$id,
          rowId: userId,
          queries: [
            Query.select([r'$id']),
          ],
        );
        return own.$id;
      },
    );
  }
}
