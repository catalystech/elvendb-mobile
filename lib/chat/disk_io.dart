// Conversations as files in the app's own folder (iOS and Android).
// The folder is part of the phone's ordinary backup, like the rest of
// the app's data.
import 'dart:io';

import 'package:elvendb/chat/disk.dart';
import 'package:path_provider/path_provider.dart';

ChatDisk deviceDisk() => _FileDisk();

class _FileDisk implements ChatDisk {
  Directory? _dir;

  Future<File> _file(String name) async {
    final dir = _dir ??= await Directory(
      '${(await getApplicationSupportDirectory()).path}/elvenai',
    ).create(recursive: true);
    // Names are made of ids; anything else is kept out of the path.
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return File('${dir.path}/$safe.json');
  }

  @override
  Future<String?> read(String name) async {
    final file = await _file(name);
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String name, String text) async {
    final file = await _file(name);
    // Written beside and moved over, so a half-written file is never
    // what is read back.
    final next = File('${file.path}.new');
    await next.writeAsString(text, flush: true);
    await next.rename(file.path);
  }

  @override
  Future<void> remove(String name) async {
    final file = await _file(name);
    if (await file.exists()) await file.delete();
  }
}
