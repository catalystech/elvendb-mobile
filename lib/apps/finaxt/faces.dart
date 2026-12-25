// The faces of the people money is lent to. A loan is to an account,
// which a person holds or a company does; a company has a person who
// stands for it. People usually have a picture, kept on their own row.
import 'package:appwrite/appwrite.dart';
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/models/db.dart';

class FxFaces {
  FxFaces._();

  /// The picture's file id on a person's row; null when they have none,
  /// the workspace keeps none, or the role may not see it.
  static String? of(Map<String, dynamic>? individual) {
    final key = Fx.seen(Fx.individuals, 'avatar');
    if (individual == null || key == null) return null;
    return first(individual[key]);
  }

  /// A file cell holds one id or a list of them.
  static String? first(Object? value) {
    final id = value is List ? value.firstOrNull : value;
    return id is String && id.isNotEmpty ? id : null;
  }

  /// The column of the companies' table that names the person who
  /// stands for a company: the app's `owner`, which points to a person.
  /// In a workspace that has not bound it, the one column that links to
  /// the people's table; with none, or more than one that might be it,
  /// there is no telling.
  static String? keyPerson(DBTable firms, String peopleTableId) {
    final owner = Fx.col(Fx.entities, 'owner');
    if (owner != null && firms.columns.any((c) => c.key == owner)) {
      return owner;
    }
    final links = [
      for (final c in firms.columns)
        if (c is ColumnRelationship && c.relatedTable == peopleTableId) c.key,
    ];
    return links.length == 1 ? links.first : null;
  }

  static final _firms = <String, Future<String?>>{};

  /// How a company's person's picture is found; tests put their own
  /// here.
  static Future<String?> Function(String firmId)? finder;

  /// The picture of the person who stands for the company [firmId]. Asked
  /// once per company; one that could not be had gives none.
  static Future<String?> firm(String firmId) => _firms[firmId] ??=
      (finder ?? _find)(firmId).then<String?>((v) => v, onError: (_) => null);

  static Future<String?> _find(String firmId) async {
    if (kDemo) return null;
    final firms = Fx.tableOrNull(Fx.entities);
    final people = Fx.tableOrNull(Fx.individuals);
    if (firms == null || people == null) return null;
    final link = keyPerson(firms, people.$id);
    if (link == null || Fx.seen(Fx.individuals, 'avatar') == null) return null;
    final row = await Core.instance.tablesDB.getRow(
      databaseId: Core.instance.db,
      tableId: firms.$id,
      rowId: firmId,
      queries: [
        Query.select([r'$id', '$link.*']),
      ],
    );
    var person = row.data[link];
    if (person is List) person = person.firstOrNull;
    return of(FxData.map(person));
  }

  static void forget() => _firms.clear();
}
