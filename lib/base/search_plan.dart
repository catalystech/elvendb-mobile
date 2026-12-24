// What the server can be asked to search in a table, worked out from
// the table's own indexes the way the desktop's search does
// (lib/apis/search.dart): nothing is assumed about any table.
import 'package:appwrite/appwrite.dart';
import 'package:elvendb/models/db.dart';

/// One column to look in.
class SearchProbe {
  const SearchProbe(this.path, {required this.own});

  /// The column, or the way to it through links: "account.individual.
  /// firstname".
  final String path;

  /// A column of the table itself, searched by its full-text index. A
  /// column reached through a link is matched by what it contains.
  final bool own;

  String query(String text) =>
      own ? Query.search(path, text) : Query.contains(path, text);

  @override
  String toString() => own ? 'search($path)' : 'contains($path)';
}

class SearchPlan {
  const SearchPlan(this.probes);

  /// How far through links the desktop looks.
  static const depth = 3;

  /// The columns of [table] and of the tables it links to, as far as
  /// [maxDepth] links away, that have a full-text index. [lookup] finds
  /// a table by id, null when there is no such table. [skip] names
  /// columns of [table] itself to leave out; [links], when given, names
  /// the only link columns of [table] to follow; [hidden] says whether
  /// a column is kept from this person.
  factory SearchPlan.of(
    DBTable table,
    DBTable? Function(String id) lookup, {
    int maxDepth = depth,
    Set<String> skip = const {},
    Set<String>? links,
    bool Function(DBTable table, String column)? hidden,
  }) {
    final probes = <SearchProbe>[];
    final seen = <String>{};
    void walk(DBTable t, String prefix, int at, Set<String> visited) {
      // A link that leads back to a table already passed is not followed.
      if (visited.contains(t.$id)) return;
      final next = {...visited, t.$id};
      for (final index in t.indexes) {
        if (index.type != 'fulltext') continue;
        for (final column in index.columns) {
          if (prefix.isEmpty && skip.contains(column)) continue;
          if (hidden?.call(t, column) ?? false) continue;
          if (seen.add('$prefix$column')) {
            probes.add(SearchProbe('$prefix$column', own: prefix.isEmpty));
          }
        }
      }
      if (at >= maxDepth) return;
      for (final c in t.columns) {
        if (c is! ColumnRelationship) continue;
        if (prefix.isEmpty && links != null && !links.contains(c.key)) {
          continue;
        }
        if (hidden?.call(t, c.key) ?? false) continue;
        final related = lookup(c.relatedTable);
        if (related != null) walk(related, '$prefix${c.key}.', at + 1, next);
      }
    }

    walk(table, '', 0, const {});
    return SearchPlan(probes);
  }

  final List<SearchProbe> probes;

  /// There is something to search: a table with nothing shows no field.
  bool get any => probes.isNotEmpty;

  /// One column of the table itself can be searched a page at a time
  /// with a true total. Anything more is several requests whose answers
  /// are put together, and those come as a short list with no pages.
  bool get paged => probes.length == 1 && probes.single.own;
}
