// Deciding a leave request from the phone. The same rules as the desktop's
// HrLeave: nobody decides their own request except the workspace's admin,
// and an approval past the yearly allowance asks first.
import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/keys.dart';

enum LeaveOutcome { done, ownRequest, failed }

class LeaveActions {
  LeaveActions._();

  static const key = 'leaveRequests';

  /// (days asked, days left this year) when [request] asks for more than
  /// is left; null when it fits or the leave type has no yearly limit.
  static Future<(double, double)?> overBalance(aw.Row request) async {
    try {
      final data = request.data;
      final typeId = Hr.idOf(data[Hr.col(key, 'leaveType')]);
      final employeeId = Hr.idOf(data[Hr.col(key, 'employee')]);
      final from = Hr.dateOf(data[Hr.col(key, 'startDate')]);
      final allowanceCol = Hr.col('leaveTypes', 'daysPerYear');
      final daysCol = Hr.col(key, 'days');
      if (typeId == null ||
          employeeId == null ||
          from == null ||
          allowanceCol == null ||
          daysCol == null) {
        return null;
      }
      final db = Core.instance.tablesDB;
      final type = await db.getRow(
        databaseId: Core.instance.db,
        tableId: Hr.table('leaveTypes').$id,
        rowId: typeId,
      );
      final allowance = Hr.numberOf(type.data[allowanceCol]);
      if (allowance <= 0) return null;

      final taken = await db.listRows(
        databaseId: Core.instance.db,
        tableId: Hr.table(key).$id,
        queries: [
          Query.equal(Hr.col(key, 'employee')!, employeeId),
          Query.equal(Hr.col(key, 'leaveType')!, typeId),
          Query.equal(Hr.col(key, 'status')!, 'approved'),
          Query.greaterThanEqual(
            Hr.col(key, 'startDate')!,
            DateTime.utc(from.year).toIso8601String(),
          ),
          Query.lessThan(
            Hr.col(key, 'startDate')!,
            DateTime.utc(from.year + 1).toIso8601String(),
          ),
          Query.limit(500),
        ],
      );
      final used = taken.rows.fold<double>(
        0,
        (n, r) => n + Hr.numberOf(r.data[daysCol]),
      );
      final asked = Hr.numberOf(data[daysCol]);
      final left = allowance - used;
      return asked > left ? (asked, left < 0 ? 0.0 : left) : null;
    } catch (_) {
      return null;
    }
  }

  /// Sets [request] to 'approved' or 'rejected', with who decided and when.
  /// [table] is the app's key for the table the request is in: leave by
  /// default, or the requests to work remotely, decided the same way.
  static Future<LeaveOutcome> decide(
    aw.Row request,
    String status, {
    String table = key,
  }) async {
    final me = await Hr.myEmployeeId();
    if (me != null &&
        me == Hr.idOf(request.data[Hr.col(table, 'employee')]) &&
        Core.instance.current?.isAdmin != true) {
      return LeaveOutcome.ownRequest;
    }
    try {
      await Core.instance.tablesDB.updateRow(
        databaseId: Core.instance.db,
        tableId: Hr.table(table).$id,
        rowId: request.$id,
        data: {
          Hr.col(table, 'status')!: status,
          ?Hr.col(table, 'approver'): ?me,
          ?Hr.col(table, 'decidedAt'): DateTime.now().toUtc().toIso8601String(),
        },
      );
      return LeaveOutcome.done;
    } catch (_) {
      return LeaveOutcome.failed;
    }
  }
}
