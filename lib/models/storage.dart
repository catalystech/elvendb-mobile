// Storage as the desktop keeps it: one bucket of files per workspace,
// with folders and each file's details held as rows in two tables.
import 'package:appwrite/models.dart';

/// A folder. The desktop calls it a bucket, so the name stays.
class Bucket {
  Bucket({
    this.parent,
    this.size = 0,
    this.roles = const [],
    required this.$id,
    required this.name,
    required this.$createdAt,
    required this.$updatedAt,
  });

  factory Bucket.fromRow(Row row) => Bucket(
    $id: row.$id,
    name: '${row.data['name'] ?? ''}',
    parent: row.data['parent'],
    size: (row.data['size'] as num?)?.toInt() ?? 0,
    roles: [
      for (final r in (row.data['roles'] as List?) ?? const [])
        if (r is String && r.isNotEmpty) r,
    ],
    $createdAt: DateTime.parse(row.$createdAt),
    $updatedAt: DateTime.parse(row.$updatedAt),
  );

  int size;

  /// The roles the folder is kept to; empty when it is open to all who
  /// may open Storage.
  List<String> roles;
  String $id;
  String name;
  String? parent;
  DateTime $createdAt;
  DateTime $updatedAt;
}

class ElvenFile {
  ElvenFile({
    this.mime,
    this.parent,
    this.createdBy,
    required this.$id,
    required this.ext,
    required this.fuid,
    required this.size,
    required this.name,
    required this.$createdAt,
    required this.$updatedAt,
  });

  factory ElvenFile.fromRow(Row row) => ElvenFile(
    $id: row.$id,
    ext: '${row.data['ext'] ?? ''}',
    fuid: '${row.data['fuid'] ?? row.$id}',
    size: (row.data['size'] as num?)?.toInt() ?? 0,
    name: '${row.data['name'] ?? ''}',
    mime: row.data['mime'],
    parent: row.data['parent'],
    createdBy: row.data['createdBy'],
    $createdAt: DateTime.parse(row.$createdAt),
    $updatedAt: DateTime.parse(row.$updatedAt),
  );

  int size;
  String ext;
  String $id;
  String name;
  String fuid;
  String? mime;
  String? parent;
  String? createdBy;
  DateTime $createdAt;
  DateTime $updatedAt;

  Map<String, dynamic> toJson() => {
    'ext': ext,
    'fuid': fuid,
    'size': size,
    'name': name,
    'mime': mime,
    'parent': parent,
    'createdBy': createdBy,
  };

  String get _kind => ext.toLowerCase();

  bool get isImage =>
      const {
        'image/jpeg',
        'image/png',
        'image/gif',
        'image/webp',
      }.contains(mime) ||
      const {'jpg', 'jpeg', 'png', 'gif', 'webp'}.contains(_kind);

  bool get isText =>
      size < 1024 * 1024 &&
      const {
        'txt',
        'md',
        'json',
        'dart',
        'js',
        'ts',
        'html',
        'css',
        'xml',
        'yaml',
        'log',
        'csv',
      }.contains(_kind);

  /// What sort of file it is, for the icon and its tint.
  String get family {
    final m = mime ?? '';
    if (isImage || m.startsWith('image/')) return 'image';
    if (m == 'application/pdf' || _kind == 'pdf') return 'pdf';
    if (m.contains('video')) return 'video';
    if (m.contains('audio')) return 'audio';
    if (const {'xls', 'xlsx', 'csv', 'xlsm'}.contains(_kind)) return 'sheet';
    if (const {'doc', 'docx', 'txt', 'md'}.contains(_kind)) return 'doc';
    if (const {'ppt', 'pptx', 'pps', 'ppsx'}.contains(_kind)) return 'slides';
    if (const {'zip', 'rar', '7z', 'gz', 'tar'}.contains(_kind)) return 'zip';
    return 'other';
  }
}
