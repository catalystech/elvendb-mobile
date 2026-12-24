// Conversations in the browser's own storage, for a build that runs on
// the web.
import 'package:elvendb/chat/disk.dart';
import 'package:shared_preferences/shared_preferences.dart';

ChatDisk deviceDisk() => _PrefsDisk();

class _PrefsDisk implements ChatDisk {
  @override
  Future<String?> read(String name) async =>
      (await SharedPreferences.getInstance()).getString('elvenai.$name');

  @override
  Future<void> write(String name, String text) async =>
      (await SharedPreferences.getInstance()).setString('elvenai.$name', text);

  @override
  Future<void> remove(String name) async =>
      (await SharedPreferences.getInstance()).remove('elvenai.$name');
}
