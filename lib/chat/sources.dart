// The records and files an answer rests on, and where each one opens:
// a task or a loan on its own page, any other record on the record
// page, a file in the viewer. What the person cannot open is named and
// left at that.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/base/file_view.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/row_page.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:fluent_ui/fluent_ui.dart';

class ChatSources {
  ChatSources._();

  static bool isFile(ChatRef r) => r.tableId == Environment.files;

  static DBTable? _table(String id) {
    try {
      for (final t in Core.instance.central.db.tables) {
        if (t.$id == id) return t;
      }
    } catch (_) {}
    return null;
  }

  /// What a table is called, for "Searched Orders".
  static String tableName(String id, S s) {
    if (id == Environment.files) return s.files;
    return _table(id)?.name ?? id;
  }

  /// The page a record opens on, or null when it opens nowhere here.
  static Widget? page(ChatRef r) {
    if (r.linked || isFile(r)) return null;
    try {
      if (kDemo) {
        // The demo's tasks and loans are not tables of its workspace.
        if (r.tableId == Pm.tasks) return TaskPage(taskId: r.rowId);
        if (r.tableId == Fx.loans) return LoanPage(loanId: r.rowId);
      } else {
        if (hasApp(Pm.appId) && Pm.tableOrNull(Pm.tasks)?.$id == r.tableId) {
          return TaskPage(taskId: r.rowId);
        }
        if (hasApp(Fx.appId) &&
            MoneyRepo.access.loans &&
            Fx.tableOrNull(Fx.loans)?.$id == r.tableId) {
          return LoanPage(loanId: r.rowId);
        }
      }
      final table = _table(r.tableId);
      if (table != null && TablesRepo.canOpen(table.$id)) {
        return RowPage(table: table, rowId: r.rowId);
      }
    } catch (_) {
      // Not something this person can open.
    }
    return null;
  }

  static bool opens(ChatRef r) => isFile(r) || page(r) != null;

  static Future<void> open(BuildContext context, ChatRef r) async {
    if (isFile(r)) {
      final file = await FilesRepo.byId(r.rowId);
      if (!context.mounted) return;
      if (file == null) return deckToast(context, S.of(context).fileGone);
      return openFile(context, file);
    }
    final to = page(r);
    if (to == null) return;
    await Navigator.of(context).push(deckRoute(builder: (_) => to));
  }
}
