// Finaxt (lending): the client's tables and columns behind the app's
// keys. A table or column the client has not mapped reads as null, and
// whatever would have shown it is left out.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/config/apps.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart' as roles;

class Fx {
  Fx._();

  static String get appId => ElvenApps.FINAXT_APP;

  static const loans = 'loans';
  static const installments = 'installments';
  static const accounts = 'accounts';
  static const individuals = 'individuals';
  static const entities = 'entities';
  static const currencies = 'currencies';
  static const employees = 'employees';

  /// Money in and out. The server writes its rows; the phone only asks
  /// whether this person may add one, which is what recording a payment
  /// comes to.
  static const transactions = 'transactions';

  /// The vaults. The app calls the table funds.
  static const funds = 'funds';

  /// Month by month totals in and out of each vault. Not one of the
  /// app's mapped tables: the desktop reads it by this name.
  static const summaries = 'vaultSummaries';

  /// Role actions: seeing what the vaults earn and spend, approving
  /// loans, paying them out, letting a fee go, and ending a loan.
  static const analytics = 'analytics';
  static const approve = 'approve';
  static const disburse = 'disburse';
  static const waiveFees = 'waiveFees';
  static const terminate = 'terminate';

  /// Every role action of Finaxt's the phone asks about.
  static const actions = [analytics, approve, disburse, waiveFees, terminate];

  /// A loan that has been paid out and is still being repaid.
  static const active = ['ongoing', 'overdue'];

  /// Loans that are over, one way or another. The desktop's list of
  /// loans leaves them out (elements/loans.dart 27-38), and so do the
  /// phone's.
  static const hidden = ['cleared', 'rejected', 'terminated', 'archived'];

  static DBTable table(String key) =>
      AppAccessHelper.instance.getTable(key, appId);

  /// The table behind [key], or null when it is not mapped.
  static DBTable? tableOrNull(String key) {
    try {
      return table(key);
    } catch (_) {
      return null;
    }
  }

  /// The client's column for the app's [column] of table [key]; null when
  /// it is not bound, or the app is not installed.
  static String? col(String key, String column) {
    try {
      final binding = Core.instance.central.getApp(appId).tableBindings[key];
      if (binding is! Map) return null;
      final bound = binding[column];
      return bound is String ? bound : null;
    } catch (_) {
      return null;
    }
  }

  /// The client's column for [column] when this person's role may read
  /// it; null when it is not bound or the role is told not to.
  static String? seen(String key, String column) {
    final bound = col(key, column);
    final t = tableOrNull(key);
    if (bound == null || t == null) return null;
    final denied = PermissionResolver.instance.columnDenied(
      t.$id,
      bound,
      roles.Action.view,
    );
    return denied ? null : bound;
  }

  /// Whether this person's role lists the table behind [key].
  static bool shows(String key) {
    final t = tableOrNull(key);
    if (t == null) return false;
    try {
      return AppAccessHelper.instance.showTable(t.$id);
    } catch (_) {
      return false;
    }
  }

  /// Whether this person's role may add rows to the table behind [key].
  static bool adds(String key) {
    final t = tableOrNull(key);
    if (t == null) return false;
    try {
      return AppAccessHelper.instance.canCreate(t.$id);
    } catch (_) {
      return false;
    }
  }

  static bool may(String action) {
    try {
      return AppAccessHelper.instance.canExecuteAction(action);
    } catch (_) {
      return false;
    }
  }

  /// How every amount in Finaxt is written: the desktop takes the
  /// currency of the vaults' balance column for all of them.
  static ColumnCurrency? get currency =>
      _money(funds, 'balance') ??
      _money(loans, 'amount') ??
      _money(loans, 'principal');

  /// The currency the loans' installment is kept in.
  static ColumnCurrency? get installmentCurrency =>
      _money(loans, 'installment');

  static ColumnCurrency? _money(String key, String column) {
    final bound = col(key, column);
    final t = tableOrNull(key);
    if (bound == null || t == null) return null;
    for (final c in t.columns) {
      if (c.key == bound && c is ColumnCurrency) return c;
    }
    return null;
  }
}
