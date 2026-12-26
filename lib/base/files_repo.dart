// The workspace's files. Folders and each file's details are rows in two
// tables; the bytes are in the workspace's one bucket. Every read of
// bytes goes through the signed-in session.
import 'dart:io';
import 'dart:typed_data';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/storage_access.dart';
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

  // Who may see what follows the desktop's rules, which need every
  // folder: a folder is closed when any folder it sits in is. They are
  // read once and kept until the files are forgotten.
  static Future<StorageRules>? _rules;

  static Future<StorageRules> rules() {
    if (kDemo || Core.instance.current?.isAdmin == true) {
      return Future.value(const StorageRules(admin: true));
    }
    return _rules ??= _all(Environment.buckets, const [])
        .then(
          (rows) =>
              StorageAccess.rules([for (final r in rows) Bucket.fromRow(r)]),
        )
        .onError((Object e, StackTrace st) {
          _rules = null;
          Error.throwWithStackTrace(e, st);
        });
  }

  /// What is in [folder], or at the top with none. Files put at the top
  /// through a table carry the bucket's id as their folder, so the top
  /// takes those in too. Only what this person may see is given.
  static Future<Listing> list(String? folder) async {
    if (kDemo) return Demo.read(() => DemoBase.list(folder));
    // Opening Storage is one permission; a folder shown elsewhere (a
    // project's files) is read by these rules alone, as on the desktop.
    final bucket = Core.instance.bucket;
    final seen = await rules();
    if (folder != null && !seen.folder(folder)) return const Listing();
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
    final folders = [for (final r in results[0]) Bucket.fromRow(r)];
    final files = [for (final r in results[1]) ElvenFile.fromRow(r)];
    return Listing(
      folders: [
        for (final f in folders)
          if (seen.folder(f.$id)) f,
      ],
      files: [
        for (final f in files)
          if (seen.file(parent: f.parent, createdBy: f.createdBy)) f,
      ],
    );
  }

  /// The newest files anywhere in the workspace that this person may
  /// see.
  static Future<List<ElvenFile>> recent([int count = 5]) async {
    if (kDemo) return DemoBase.recent(count);
    if (!StorageAccess.canOpen) return const [];
    final seen = await rules();
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: Environment.files,
      // More than are wanted, since some may not be this person's to see.
      queries: [
        Query.orderDesc(r'$createdAt'),
        Query.limit(seen.admin ? count : count * 8),
      ],
    );
    return [for (final r in res.rows) ElvenFile.fromRow(r)]
        .where((f) => seen.file(parent: f.parent, createdBy: f.createdBy))
        .take(count)
        .toList();
  }

  /// The newest files whose name holds [text], among those this
  /// person may see: for Home's search.
  static Future<List<ElvenFile>> find(String text, {int limit = 20}) async {
    if (kDemo) return DemoBase.findFiles(text, limit);
    if (!StorageAccess.canOpen) return const [];
    final seen = await rules();
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: Environment.files,
      queries: [
        Query.contains('name', text),
        Query.orderDesc(r'$createdAt'),
        Query.limit(limit),
      ],
      total: false,
    );
    return [for (final r in res.rows) ElvenFile.fromRow(r)]
        .where((f) => seen.file(parent: f.parent, createdBy: f.createdBy))
        .toList();
  }

  static final _known = <String, ElvenFile>{};

  /// The details of the file [id], as a table cell names it.
  static Future<ElvenFile?> byId(String id) async {
    if (kDemo) return Demo.read(() => DemoBase.file(id));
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

  static final _thumbs = <String, Future<Uint8List?>>{};

  /// Removes the file [id] without waiting, and without complaint if it
  /// cannot be: used to clear away what no record holds any more.
  static void remove(String id) {
    _known.remove(id);
    _thumbs.remove(id);
    if (kDemo) {
      DemoBase.deleteFile(id);
      return;
    }
    Core.instance.tablesDB
        .deleteRow(
          databaseId: Core.instance.db,
          tableId: Environment.files,
          rowId: id,
        )
        .then<void>((_) {}, onError: (_) {});
  }

  /// Drops what was remembered, for a refresh or another person.
  static void forget() {
    _rules = null;
    _known.clear();
    _thumbs.clear();
  }

  /// A small picture of an image file, [px] pixels a side. Asked for once
  /// per file however often the page rebuilds; one that failed is not
  /// asked for again until a refresh.
  static Future<Uint8List?> thumb(ElvenFile file, {int px = 240}) {
    if (kDemo || !file.isImage) return Future.value();
    final hit = _thumbs.remove(file.$id);
    if (hit != null) return _thumbs[file.$id] = hit;
    while (_thumbs.length >= 160) {
      _thumbs.remove(_thumbs.keys.first);
    }
    return _thumbs[file.$id] = Core.instance.storage
        .getFilePreview(
          bucketId: Core.instance.bucket,
          fileId: file.fuid,
          width: px,
          height: px,
        )
        .then<Uint8List?>((b) => b, onError: (_) => null);
  }

  /// The most a file may weigh to be brought into memory whole.
  static const openLimit = 150 * 1024 * 1024;

  /// A picture of an image no wider than a phone needs, so a large photo
  /// is not held at full size.
  static Future<Uint8List> picture(ElvenFile file) {
    if (file.size < 6 * 1024 * 1024) return bytes(file);
    return Core.instance.storage.getFilePreview(
      bucketId: Core.instance.bucket,
      fileId: file.fuid,
      width: 2400,
      quality: 90,
    );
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
