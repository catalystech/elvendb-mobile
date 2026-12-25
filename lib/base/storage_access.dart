// Who may see what in Storage, as the desktop decides it.
//
// Storage holds every file of the workspace, the ones attached to
// records among them. Left open, it shows a contract's PDF to someone
// who may not see contracts. So:
//
//   - Storage itself is opened by administrators and by those whose
//     role allows it.
//   - A folder that a file column files into follows that column: it is
//     shown only to those who may see the column, in every record.
//   - A folder can be kept to some roles; what is inside follows it.
//   - Files at the top level, which is where a file column with no
//     folder puts them, are shown to whoever uploaded them.
//
// Administrators see everything.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart';
import 'package:elvendb/models/storage.dart';

/// The rules, worked out from what is given: nothing here asks anyone.
class StorageRules {
  const StorageRules({
    required this.admin,
    this.me,
    this.myRoles = const {},
    this.parents = const {},
    this.kept = const {},
    this.bound = const {},
    this.root,
  });

  /// Whether the reader is an administrator.
  final bool admin;

  /// The reader's account.
  final String? me;

  /// The roles the reader holds.
  final Set<String> myRoles;

  /// Each folder's parent.
  final Map<String, String?> parents;

  /// The roles a folder is kept to.
  final Map<String, Set<String>> kept;

  /// For a folder some file column files into: whether the reader may
  /// see one of those columns.
  final Map<String, bool> bound;

  /// The top level, which some folders name as their parent.
  final String? root;

  /// Whether the reader may open the folder [id]. A folder is closed
  /// when it, or any folder it is in, is closed to them.
  bool folder(String? id) {
    if (admin) return true;
    var at = id;
    // A folder inside itself would go round for ever.
    for (var steps = 0; at != null && at != root && steps < 64; steps++) {
      final roles = kept[at];
      if (roles != null && roles.isNotEmpty && !roles.any(myRoles.contains)) {
        return false;
      }
      if (bound[at] == false) return false;
      at = parents[at];
    }
    return true;
  }

  /// Whether the reader may see a file in [parent], uploaded by
  /// [createdBy].
  bool file({String? parent, String? createdBy}) {
    if (admin) return true;
    if (parent == null || parent == root) {
      return me != null && createdBy == me;
    }
    return folder(parent);
  }
}

class StorageAccess {
  StorageAccess._();

  /// The name of the permission that opens Storage.
  static const api = 'storage';

  /// Whether the signed-in person may open Storage at all.
  static bool get canOpen =>
      kDemo ||
      Core.instance.current?.isAdmin == true ||
      AppAccessHelper.instance.canCallApi(api, Action.view);

  /// The rules for the signed-in person, over [folders].
  static StorageRules rules(List<Bucket> folders) {
    final admin = kDemo || Core.instance.current?.isAdmin == true;
    if (admin) return const StorageRules(admin: true);
    final access = AppAccessHelper.instance;
    final resolver = PermissionResolver.instance;
    final bound = <String, bool>{};
    try {
      for (final table in Core.instance.central.db.tables) {
        final shown = access.showTable(table.$id) && access.canView(table.$id);
        for (final column in table.columns) {
          final folder = _folderOf(column);
          if (folder == null) continue;
          // Open unless a role denies it, as column rules are read.
          final seen =
              shown &&
              !resolver.columnDenied(table.$id, column.key, Action.view);
          bound[folder] = (bound[folder] ?? false) || seen;
        }
      }
    } catch (_) {
      // With no tables read, no folder is tied to a column.
    }
    return StorageRules(
      admin: false,
      me: Core.instance.current?.$id,
      myRoles: resolver.heldRoles,
      parents: {for (final f in folders) f.$id: f.parent},
      kept: {
        for (final f in folders)
          if (f.roles.isNotEmpty) f.$id: f.roles.toSet(),
      },
      bound: bound,
      root: Core.instance.bucket,
    );
  }

  /// The folder a file column files into.
  static String? _folderOf(DBColumn column) {
    if (column.isFile != true) return null;
    final folder = column.bucket;
    return folder == null || folder.isEmpty ? null : folder;
  }
}
