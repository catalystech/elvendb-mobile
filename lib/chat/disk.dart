// Where conversations are kept on the phone: text under a name. Files in
// the app's own folder on a phone; the browser's storage on the web.
import 'package:elvendb/chat/disk_web.dart'
    if (dart.library.io) 'package:elvendb/chat/disk_io.dart';

abstract class ChatDisk {
  Future<String?> read(String name);

  Future<void> write(String name, String text);

  Future<void> remove(String name);

  /// The phone's own storage.
  static ChatDisk device() => deviceDisk();
}

/// Kept only while the app is open: the demo, and tests.
class MemoryDisk implements ChatDisk {
  final held = <String, String>{};

  @override
  Future<String?> read(String name) async => held[name];

  @override
  Future<void> write(String name, String text) async => held[name] = text;

  @override
  Future<void> remove(String name) async => held.remove(name);
}
