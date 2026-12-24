// Home's search: every table the person may open that has a full-text
// index, a few at a time, with the directory and the loans where those
// apps are installed. Also keeps the recent searches.
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_search.dart';
import 'package:elvendb/home/search_rules.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/paged.dart';

enum SearchKind { people, loans, table }

/// One place that is searched.
class SearchPlace {
  const SearchPlace(this.kind, this.order, [this.table]);

  final SearchKind kind;

  /// Where its group stands on the page.
  final int order;

  /// The table, for [SearchKind.table].
  final DBTable? table;

  String get key => table?.$id ?? kind.name;
}

/// What one place holds of what was searched for.
class SearchGroup {
  const SearchGroup(this.place, this.rows, {required this.more});

  final SearchPlace place;

  /// Records ([aw.Row]), people ([Person]) or loans ([Loan]).
  final List<Object> rows;
  final bool more;
}

class HomeSearch {
  HomeSearch._();

  /// Everywhere a search looks, in the order the groups are shown:
  /// people, loans, then the tables by name.
  static List<SearchPlace> places() {
    final out = <SearchPlace>[];
    // An app that is half set up is left out rather than failing.
    try {
      if (hasApp(Hr.appId) && PeopleRepo.searchable) {
        out.add(SearchPlace(SearchKind.people, out.length));
      }
    } catch (_) {}
    String? loans;
    try {
      final can = MoneyRepo.access;
      if (hasApp(Fx.appId) &&
          can.enter &&
          can.loans &&
          MoneyRepo.loanSearch.any) {
        out.add(SearchPlace(SearchKind.loans, out.length));
        // The loans have their own group, so their table is not also
        // listed as plain records.
        if (!kDemo) loans = Fx.tableOrNull(Fx.loans)?.$id;
      }
    } catch (_) {}
    for (final t in TablesRepo.visible()) {
      if (t.$id != loans && TablesRepo.finds(t)) {
        out.add(SearchPlace(SearchKind.table, out.length, t));
      }
    }
    return out;
  }

  static Future<SearchGroup> _ask(SearchPlace place, String q) async {
    var text = q;
    if (kDemo) {
      text = DemoSearch.text(q);
      DemoSearch.reach(q, place.key);
    }
    // One more than is shown, to know whether there are more.
    final ask = PageAsk(search: text, size: SearchRules.perGroup + 1);
    final PageOf<Object> page = switch (place.kind) {
      SearchKind.people => await PeopleRepo.directory(ask, total: false),
      SearchKind.loans => await MoneyRepo.loans(
        ask,
        list: null,
        everyone: MoneyRepo.access.everyone,
        total: false,
      ),
      SearchKind.table => await TablesRepo.find(
        place.table!,
        text,
        limit: SearchRules.perRequest,
      ),
    };
    final found = SearchRules.cap(page.rows, capped: page.capped);
    return SearchGroup(place, found.shown, more: found.more);
  }

  /// Searches every place for [q]. Each group that holds something is
  /// handed to [found] as it arrives; [wanted] turns false when the
  /// person has typed something else, and the rest is then not asked.
  /// Answers how many places were asked and how many failed.
  static Future<({int asked, int failed})> run(
    String q, {
    required void Function(SearchGroup group) found,
    required bool Function() wanted,
  }) async {
    final all = places();
    var failed = 0;
    await SearchRules.pooled([
      for (final place in all)
        () async {
          if (!wanted()) return;
          try {
            final group = await _ask(place, q);
            if (wanted() && group.rows.isNotEmpty) found(group);
          } catch (_) {
            failed++;
          }
        },
    ]);
    return (asked: all.length, failed: failed);
  }

  // ── recent searches ────────────────────────────────────────────

  /// Kept for this person in this workspace, so two people sharing a
  /// phone, or one person in two workspaces, do not see each other's.
  static String get _key =>
      'search.recent.${Core.instance.container.$id}.'
      '${Core.instance.current?.$id ?? ''}';

  /// Where nothing can be stored (the demo), they last for the session.
  static final _held = <String, List<String>>{};

  static List<String> recent() {
    final prefs = Core.instance.prefs;
    if (prefs != null) return prefs.getStringList(_key) ?? const [];
    return _held[_key] ??= kDemo ? DemoSearch.recent : const [];
  }

  static void _keep(List<String> list) {
    final prefs = Core.instance.prefs;
    if (prefs == null) {
      _held[_key] = list;
    } else if (list.isEmpty) {
      prefs.remove(_key);
    } else {
      prefs.setStringList(_key, list);
    }
  }

  static void remember(String text) => _keep(Recent.add(recent(), text));

  static void forget() => _keep(const []);
}
