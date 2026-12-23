// The workspace's files. Folders and each file's details are rows in two
// tables; the bytes are in the workspace's one bucket. Every read of
// bytes goes through the signed-in session.
import 'dart:io';
import 'dart:typed_data';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_base.dart';
import 'package:elvendb/models/storage.dart';
import 'package:path_provider/path_provider.dart';

class Listing {
  const Listing({this.folders = const [], this.files = const []});

  final List<Bucket> folders;
  final List<ElvenFile> files;

  bool get isEmpty => folders.isEmpty && files.isEmpty;
}

class FilesRepo {
  FilesRepo._();

  static Future<List<aw.Row>> _all(String table, List<String> where) async {
    const page = 500;
    final out = <aw.Row>[];
    while (true) {
      final res = await Core.instance.tablesDB.listRows(
        databaseId: Core.instance.db,
        tableId: table,
        queries: [
          ...where,
          Query.select(['*']),
          Query.orderDesc(r'$createdAt'),
          Query.offset(out.length),
          Query.limit(page),
        ],
      );
      out.addAll(res.rows);
      if (res.rows.length < page) return out;
    }
  }

  /// What is in [folder], or at the top with none. Files put at the top
  /// through a table carry the bucket's id as their folder, so the top
  /// takes those in too.
  static Future<Listing> list(String? folder) async {
    if (kDemo) return DemoBase.list(folder);
    final bucket = Core.instance.bucket;
    final results = await Future.wait([
      _all(Environment.buckets, [
        folder == null ? Query.isNull('parent') : Query.equal('parent', folder),
      ]),
      _all(Environment.files, [
        folder == null
            ? Query.or([Query.isNull('parent'), Query.equal('parent', bucket)])
            : Query.equal('parent', folder),
      ]),
    ]);
    return Listing(
      folders: [for (final r in results[0]) Bucket.fromRow(r)],
      files: [for (final r in results[1]) ElvenFile.fromRow(r)],
    );
  }

  /// The newest files anywhere in the workspace.
  static Future<List<ElvenFile>> recent([int count = 5]) async {
    if (kDemo) return DemoBase.recent(count);
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: Environment.files,
      queries: [Query.orderDesc(r'$createdAt'), Query.limit(count)],
    );
    return [for (final r in res.rows) ElvenFile.fromRow(r)];
  }

  static final _known = <String, ElvenFile>{};

  /// The details of the file [id], as a table cell names it.
  static Future<ElvenFile?> byId(String id) async {
    if (kDemo) return DemoBase.file(id);
    final known = _known[id];
    if (known != null) return known;
    try {
      final row = await Core.instance.tablesDB.getRow(
        databaseId: Core.instance.db,
        tableId: Environment.files,
        rowId: id,
      );
      return _known[id] = ElvenFile.fromRow(row);
    } catch (_) {
      return null;
    }
  }

  static String _ext(String name) {
    final i = name.lastIndexOf('.');
    return i <= 0 || i == name.length - 1 ? '' : name.substring(i + 1);
  }

  /// Sends a file up and records it in [folder]. The bytes go first; if
  /// recording them fails they are taken back, so nothing is left that
  /// no list shows.
  static Future<ElvenFile> upload({
    String? path,
    Uint8List? bytes,
    required String name,
    String? folder,
    void Function(double done)? onProgress,
  }) async {
    if (kDemo) return DemoBase.upload(name, folder, bytes?.length ?? 0);
    final input = path != null
        ? InputFile.fromPath(path: path, filename: name)
        : InputFile.fromBytes(bytes: bytes!, filename: name);
    final sent = await Core.instance.storage.createFile(
      bucketId: Core.instance.bucket,
      fileId: ID.unique(),
      file: input,
      onProgress: (p) => onProgress?.call(p.progress / 100),
    );
    try {
      final row = await Core.instance.tablesDB.createRow(
        databaseId: Core.instance.db,
        tableId: Environment.files,
        rowId: sent.$id,
        data: {
          'ext': _ext(name),
          'fuid': sent.$id,
          'size': sent.sizeOriginal,
          'name': name,
          'mime': sent.mimeType,
          'parent': folder,
          'createdBy': Core.instance.current?.$id,
        },
      );
      return ElvenFile.fromRow(row);
    } catch (_) {
      try {
        await Core.instance.storage.deleteFile(
          bucketId: sent.bucketId,
          fileId: sent.$id,
        );
      } catch (_) {}
      rethrow;
    }
  }

  static Future<void> rename(ElvenFile file, String name) async {
    if (!kDemo) {
      await Core.instance.tablesDB.updateRow(
        databaseId: Core.instance.db,
        tableId: Environment.files,
        rowId: file.$id,
        data: {'name': name},
      );
    }
    file.name = name;
    _known.remove(file.$id);
  }

  /// Removes the file's record, which is all the desktop does too; the
  /// server clears the bytes behind it.
  static Future<void> delete(ElvenFile file) async {
    if (kDemo) return DemoBase.deleteFile(file.$id);
    await Core.instance.tablesDB.deleteRow(
      databaseId: Core.instance.db,
      tableId: Environment.files,
      rowId: file.$id,
    );
    _known.remove(file.$id);
    _thumbs.remove(file.$id);
  }

  static final _thumbs = <String, Uint8List>{};

  /// A small picture of an image file, [px] pixels a side.
  static Future<Uint8List?> thumb(ElvenFile file, {int px = 240}) async {
    if (kDemo || !file.isImage) return null;
    final hit = _thumbs.remove(file.$id);
    if (hit != null) return _thumbs[file.$id] = hit;
    try {
      final bytes = await Core.instance.storage.getFilePreview(
        bucketId: Core.instance.bucket,
        fileId: file.fuid,
        width: px,
        height: px,
      );
      _thumbs[file.$id] = bytes;
      while (_thumbs.length > 120) {
        _thumbs.remove(_thumbs.keys.first);
      }
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// The whole file, for showing in the app.
  static Future<Uint8List> bytes(ElvenFile file) {
    if (kDemo) return Future.value(DemoBase.bytes(file));
    return Core.instance.storage.getFileView(
      bucketId: Core.instance.bucket,
      fileId: file.fuid,
    );
  }

  /// Brings the file down to the phone and gives back where it is, for
  /// handing to another app.
  static Future<String> fetch(ElvenFile file) async {
    final data = await Core.instance.storage.getFileDownload(
      bucketId: Core.instance.bucket,
      fileId: file.fuid,
    );
    final dir = await getTemporaryDirectory();
    final dotted = file.ext.isEmpty ? '' : '.${file.ext}';
    final name =
        dotted.isEmpty || file.name.toLowerCase().endsWith(dotted.toLowerCase())
        ? file.name
        : '${file.name}$dotted';
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final out = File('${dir.path}/${file.fuid}_$safe');
    await out.writeAsBytes(data, flush: true);
    return out.path;
  }
}
