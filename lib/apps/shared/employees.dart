// The employees table, which the apps share: where an employee's ElvenDB
// user id is kept, and who may link the two. Ported from the desktop app
// without its buttons (only admins link people, and they do it there).
import 'package:elvendb_mobile/apis/core.dart';

class Employees {
  Employees._();

  /// The app's key for the table, the same in every app.
  static const tableKey = 'employees';

  /// The client's column that holds an employee's ElvenDB user id.
  ///
  /// Apps that define a `user` column use it. Finaxt on its own has none
  /// and keeps the id in `employeeNumber`, as it always has.
  static String? userColumn(String tableId) {
    String? legacy;
    for (final install in Core.instance.central.container.apps) {
      final binding = install.tableBindings[tableKey];
      if (binding is! Map || binding['tableId'] != tableId) continue;
      if (binding['user'] case final String column) return column;
      if (binding['employeeNumber'] case final String column) legacy = column;
    }
    return legacy;
  }

  /// The client's column an app key is bound to, in whichever installed
  /// app binds it.
  static String? column(String tableId, String appColumn) {
    for (final install in Core.instance.central.container.apps) {
      final binding = install.tableBindings[tableKey];
      if (binding is! Map || binding['tableId'] != tableId) continue;
      if (binding[appColumn] case final String column) return column;
    }
    return null;
  }

  /// Only the client's admins link an employee to an ElvenDB user.
  static bool get canLink => Core.instance.current?.isAdmin ?? false;
}
