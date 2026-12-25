// The app's one connection to ElvenDB's backend, and who is signed in.
// A port of the desktop's Core with the window and updater parts left out;
// sign-in, the profile, teams and workspace load work the same way.
import 'dart:async';

import 'package:appwrite/appwrite.dart' hide Locale;
import 'package:appwrite/models.dart' hide Locale, Account;
import 'package:elvendb/apis/central.dart';
import 'package:elvendb/apis/guarded_tables.dart';
import 'package:elvendb/apps/finaxt/faces.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/apps/shared/employee_photos.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/chat/talk.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/models/api.dart';
import 'package:elvendb/models/app.dart' show I18nOption;
import 'package:elvendb/models/clients.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The one part of the desktop's install service the phone needs: an
/// app's or a table's name in the person's language.
class AppLabels {
  const AppLabels();

  String localize(List<I18nOption> options, String lang) {
    if (options.isEmpty) return '';
    final i = options.indexWhere((x) => x.lang == lang);
    return i > -1 ? options[i].value : options.first.value;
  }
}

class Core with ChangeNotifier {
  Core._();

  static Core get instance => _shared;

  static final Core _shared = Core._();

  late Teams teams;
  late Client client;
  late Account account;
  late Storage storage;
  late TablesDB tablesDB;
  late Realtime realtime;
  late Functions functions;

  // Unset in the demo, which keeps nothing between runs.
  SharedPreferences? prefs;

  /// 'light', 'dark' or 'system'.
  String mode = 'light';

  Locale locale = const Locale('en');

  bool authed = false;

  /// True once [initialize] has finished, signed in or not.
  bool ready = false;

  GrandCentral central = GrandCentral.instance;

  AppLabels get deploy => const AppLabels();

  String get db => central.container.database;

  String get bucket => central.container.bucket;

  EClient get container => central.container;

  User? user;

  /// The person's permissions could not be read, so what they see is
  /// short of what they are allowed.
  bool permissionsFailed = false;

  /// Reads the person's permissions again.
  Future<void> reloadPermissions() async {
    if (user == null) return;
    final res = await PermissionResolver.instance.load(user!.$id);
    permissionsFailed = res.error;
  }

  CloudAccount? current;

  /// Why the last sign-in or startup load failed. Null after a good load.
  ApiRes? lastLoadError;

  Future<void> initialize() async {
    final prefs = this.prefs = await SharedPreferences.getInstance();
    client = Client(endPoint: Environment.endpoint).setProject(Environment.app);
    teams = Teams(client);
    storage = Storage(client);
    realtime = Realtime(client);
    account = Account(client);
    tablesDB = GuardedTablesDB(client);
    functions = Functions(client);

    final lang = prefs.getString('lang');
    if (lang != null) {
      locale = Locale(lang);
    } else {
      final device = WidgetsBinding.instance.platformDispatcher.locale;
      locale = Locale(device.languageCode == 'zh' ? 'zh' : 'en');
    }
    mode = prefs.getString('mode') ?? 'light';
    // Told at once, so the splash opens in the theme that was chosen.
    notifyListeners();

    try {
      user = await account.get();
      await loadUser();
    } catch (_) {
      authed = false;
    }
    ready = true;
    notifyListeners();
  }

  /// "user_invalid_credentials (401): Invalid credentials…" for logs and
  /// error messages.
  static String describeError(Object e) {
    if (e is AppwriteException) {
      final kind = [?e.type, if (e.code != null) '${e.code}'].join(' ');
      return '${e.message ?? 'Appwrite error'}${kind.isEmpty ? '' : ' ($kind)'}';
    }
    final text = e.toString();
    return text.length > 300 ? '${text.substring(0, 300)}…' : text;
  }

  Future<void> _endSession() async {
    try {
      await account.deleteSession(sessionId: 'current');
    } catch (_) {}
  }

  /// Loads the signed-in user's profile, teams, workspace and permissions.
  Future<ApiRes> loadUser() async {
    var step = 'account';
    try {
      user = await account.get();

      step = 'profile';
      final res = await tablesDB.getRow(
        databaseId: Environment.core,
        tableId: Environment.accounts,
        rowId: user!.$id,
      );
      current = CloudAccount.fromRow(res);

      step = 'teams';
      final userTeams = await teams.list();
      final teamIds = userTeams.teams.map((x) => x.$id).toList();
      if (teamIds.contains('overlords')) {
        current!.team = 'overlords';
      } else if (teamIds.contains('admins')) {
        current!.team = 'admins';
      } else if (teamIds.contains('clients')) {
        current!.team = 'clients';
      }

      step = 'workspace';
      final x = await central.load(current!.container);
      if (x.error) {
        authed = false;
        return lastLoadError = x;
      }
      authed = true;
      lastLoadError = null;

      step = 'permissions';
      final permRes = await PermissionResolver.instance.load(user!.$id);
      permissionsFailed = permRes.error;
      if (permRes.error) {
        debugPrint(
          '[Core.loadUser] Permission load failed: ${permRes.message}',
        );
      }
      notifyListeners();
      return ApiRes();
    } catch (e, s) {
      authed = false;
      debugPrint('[Core.loadUser] Failed at $step: $e\n$s');
      return lastLoadError = ApiRes(
        error: true,
        message: '504',
        details: [step, describeError(e)],
      );
    }
  }

  /// Signs in. '503' means the email or password is wrong; anything else
  /// carries the failed step and the server's reason in `details`.
  Future<ApiRes> login({required String email, required String psswd}) async {
    try {
      try {
        await account.createEmailPasswordSession(email: email, password: psswd);
      } on AppwriteException catch (e) {
        // A session left by an earlier failed start makes Appwrite refuse
        // a new one: end it and try once more.
        if (e.type != 'user_session_already_exists') rethrow;
        await _endSession();
        await account.createEmailPasswordSession(email: email, password: psswd);
      }
    } on AppwriteException catch (e) {
      final wrong = e.type == 'user_invalid_credentials';
      return ApiRes(
        error: true,
        message: wrong ? '503' : '509',
        details: wrong ? const [] : ['session', describeError(e)],
      );
    } catch (e) {
      return ApiRes(
        error: true,
        message: '509',
        details: ['session', describeError(e)],
      );
    }
    final res = await loadUser();
    if (!authed) {
      // Signed in, but the workspace didn't load: don't leave the session.
      await _endSession();
      return res;
    }
    return ApiRes();
  }

  /// Tells the app that who is signed in has changed.
  void announce() => notifyListeners();

  Future<void> logout() async {
    await _endSession();
    authed = false;
    current = null;
    user = null;
    central.clear();
    PermissionResolver.instance.clear();
    permissionsFailed = false;
    TablesRepo.forget();
    EmployeePhotos.forget();
    FxFaces.forget();
    FilesRepo.forget();
    ChatBook.forget();
    notifyListeners();
  }

  ThemeMode get themeMode => switch (mode) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => ThemeMode.system,
  };

  void changeLanguage(String lang) {
    prefs?.setString('lang', lang);
    locale = Locale(lang);
    notifyListeners();
  }

  void changeMode(ThemeMode m) {
    mode = switch (m) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      _ => 'system',
    };
    prefs?.setString('mode', mode);
    notifyListeners();
  }

  /// A date the way the desktop writes it, in the app's language.
  String formatDate(
    DateTime elm, {
    bool dateOnly = false,
    bool timeOnly = false,
  }) {
    if (timeOnly) return DateFormat('HH:mm').format(elm);
    final zh = locale.languageCode != 'en';
    final date = DateFormat(zh ? 'yyyy年M月d日' : 'MMM d, yyyy').format(elm);
    if (dateOnly) return date;
    final time = DateFormat('HH:mm').format(elm);
    return zh ? '$date  $time' : '$date at $time';
  }
}
