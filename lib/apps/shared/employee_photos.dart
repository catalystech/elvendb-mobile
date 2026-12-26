// Pictures of employees: where one is kept, and how a page that draws a
// person from their name finds the picture that goes with them. The
// desktop sets pictures; the phone only shows them.
import 'dart:typed_data';

import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/shared/employees.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/dev/demo.dart';

class EmployeePhotos {
  EmployeePhotos._();

  /// The column of [tableId] that keeps the picture's file id; null when
  /// the workspace's employees have none (an older Human Resources).
  static String? column(String tableId) => Employees.column(tableId, 'photo');

  /// The picture's file id on an employee [row] (a row, or its data).
  static String? of(Object? row) {
    final Map? data = switch (row) {
      aw.Row r => r.data,
      Map m => m,
      _ => null,
    };
    if (data == null) return null;
    final tableId = row is aw.Row ? row.$tableId : '${data[r'$tableId'] ?? ''}';
    final key = tableId.isEmpty ? null : column(tableId);
    if (key == null) return null;
    final value = data[key];
    final id = value is List ? value.firstOrNull : value;
    return id is String && id.isNotEmpty ? id : null;
  }

  // Most pages draw a person from a name alone. Each employee row a
  // page reads is noted here, so those discs find their picture too. A
  // name two people share finds none: initials are better than the
  // wrong face.
  static final _byName = <String, Set<String>>{};
  static final _photoOf = <String, String?>{};

  /// Notes that [name] is the employee [id], with [photo] or none.
  static void note(String? id, String name, String? photo) {
    final key = name.trim().toLowerCase();
    if (id == null || key.isEmpty) return;
    _byName.putIfAbsent(key, () => {}).add(id);
    _photoOf[id] = photo;
  }

  /// Notes the employee [row] under [name], when the row came with its
  /// picture column (a row read without it says nothing of a picture).
  static void noteRow(Object? row, String name) {
    final Map? data = switch (row) {
      aw.Row r => r.data,
      Map m => m,
      _ => null,
    };
    if (data == null) return;
    final id = row is aw.Row ? row.$id : data[r'$id'];
    final tableId = row is aw.Row ? row.$tableId : '${data[r'$tableId'] ?? ''}';
    final key = tableId.isEmpty ? null : column(tableId);
    if (id is! String || key == null || !data.containsKey(key)) return;
    note(id, name, of(row));
  }

  /// The picture of the one employee called [name], if there is just one.
  static String? named(String name) {
    final ids = _byName[name.trim().toLowerCase()];
    return ids != null && ids.length == 1 ? _photoOf[ids.first] : null;
  }

  // The pictures themselves: small square files, asked for once each
  // and kept while the app runs. One that could not be had is not asked
  // for again until the next sign-in.
  static final _bytes = <String, Future<Uint8List?>>{};

  /// How a picture is fetched; tests and the demo put their own here.
  static Future<Uint8List> Function(String fileId)? fetcher;

  static Future<Uint8List?> bytes(String fileId) {
    final hit = _bytes.remove(fileId);
    if (hit != null) return _bytes[fileId] = hit;
    while (_bytes.length >= 240) {
      _bytes.remove(_bytes.keys.first);
    }
    final fetch = fetcher;
    if (fetch == null && kDemo) return _bytes[fileId] = Future.value();
    final asked = fetch != null ? fetch(fileId) : _view(fileId);
    return _bytes[fileId] = asked.then<Uint8List?>(
      (b) => b.isEmpty ? null : b,
      onError: (_) => null,
    );
  }

  /// Keeps a picture this phone has just sent up, so that it shows at
  /// once and is not fetched back.
  static void keep(String fileId, Uint8List bytes) =>
      _bytes[fileId] = Future.value(bytes);

  /// The picture's bytes. A cell may name the stored file itself, or the
  /// row that describes it: when the first is not there, the second is
  /// tried.
  static Future<Uint8List> _view(String id) async {
    final storage = Core.instance.storage;
    final bucket = Core.instance.bucket;
    try {
      return await storage.getFileView(bucketId: bucket, fileId: id);
    } catch (_) {
      final file = await FilesRepo.byId(id);
      if (file == null || file.fuid == id) rethrow;
      return storage.getFileView(bucketId: bucket, fileId: file.fuid);
    }
  }

  static void forget() {
    _byName.clear();
    _photoOf.clear();
    _bytes.clear();
  }
}
