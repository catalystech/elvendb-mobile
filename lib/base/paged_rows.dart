// Reads a table a page at a time, counts it, searches it, and watches
// the count the server keeps for it. Every paged list on the phone goes
// to the server through here.
import 'dart:async';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/search_plan.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/ui/paged.dart';

class PagedRows {
  PagedRows._();

  /// One page of [tableId]: the rows that pass [where], in [order].
  /// The server counts them only when [total] asks: the first page of
  /// a filtered list does, later pages keep that count.
  static Future<PageOf<aw.Row>> page(
    String tableId,
    PageAsk ask, {
    List<String> where = const [],
    required List<String> select,
    required List<String> order,
    required bool total,
  }) async {
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: tableId,
      queries: queries(ask, where: where, select: select, order: order),
      total: total,
    );
    return PageOf(res.rows, total: total ? res.total : null);
  }

  /// What is sent for one page.
  static List<String> queries(
    PageAsk ask, {
    List<String> where = const [],
    required List<String> select,
    required List<String> order,
  }) => [
    ...where,
    Query.select(select),
    ...order,
    // Rows that tie on the order keep one place, so a row is not met
    // twice or missed between pages.
    Query.orderAsc(r'$id'),
    Query.limit(ask.size),
    if (ask.page > 0) Query.offset(ask.offset),
  ];

  /// How many rows of [tableId] pass [where], without reading them.
  static Future<int> count(String tableId, List<String> where) async {
    final res = await Core.instance.tablesDB.listRows(
      databaseId: Core.instance.db,
      tableId: tableId,
      queries: [
        ...where,
        Query.select([r'$id']),
        Query.limit(1),
      ],
      total: true,
    );
    return res.total;
  }

  /// The rows of [tableId] that [text] is found in, by every column in
  /// [plan]: one request a column, side by side, the answers put
  /// together. A short list, not a page: a link's column is matched by
  /// a scan, and whether that can be paged or counted is not known.
  /// Throws only when every request failed; one that the server
  /// refuses while others answer is left out.
  static Future<PageOf<aw.Row>> search(
    String tableId,
    SearchPlan plan,
    String text, {
    List<String> where = const [],
    required List<String> select,
    int limit = Paged.size,
  }) async {
    Object? fault;
    final answers = await Future.wait([
      for (final probe in plan.probes)
        Core.instance.tablesDB
            .listRows(
              databaseId: Core.instance.db,
              tableId: tableId,
              queries: [
                probe.query(text),
                ...where,
                Query.select(select),
                Query.limit(limit),
              ],
              total: false,
            )
            .then<List<aw.Row>?>(
              (r) => r.rows,
              onError: (Object e) {
                fault = e;
                return null;
              },
            ),
    ]);
    return merge(answers, limit, fault: fault);
  }

  /// Puts the answers to a search's requests together: each row once,
  /// in the order the columns were asked. A null answer is a request
  /// that failed; with every one failed, [fault] is thrown.
  static PageOf<T> merge<T>(
    List<List<T>?> answers,
    int limit, {
    Object? fault,
    String Function(T row)? id,
  }) {
    if (answers.isNotEmpty && answers.every((a) => a == null)) {
      throw fault ?? StateError('search failed');
    }
    final seen = <String>{};
    final rows = <T>[];
    var full = false;
    for (final answer in answers) {
      if (answer == null) continue;
      if (answer.length >= limit) full = true;
      for (final row in answer) {
        final key = id != null ? id(row) : (row as aw.Row).$id;
        if (seen.add(key)) rows.add(row);
      }
    }
    return PageOf(rows, unpaged: true, capped: full);
  }

  /// The count the server keeps for a whole table: the `xcount` of the
  /// table's row among the customizations, read when asked and watched
  /// while a list is open. It is a running tally and can be missing or
  /// out of step, so it is only ever the total of a whole table.
  static LiveCount live(String tableId) => LiveCount(
    read: () async {
      final row = await Core.instance.tablesDB.getRow(
        databaseId: Core.instance.db,
        tableId: Environment.customizations,
        rowId: tableId,
        queries: [
          Query.select(['xcount']),
        ],
      );
      return kept(row.data['xcount']);
    },
    watch: () => _watch(tableId),
  );

  /// A kept count as read; null when there is none to go by.
  static int? kept(Object? xcount) =>
      xcount is num && xcount >= 0 ? xcount.toInt() : null;

  static Stream<int?> _watch(String tableId) {
    RealtimeSubscription? sub;
    StreamSubscription<RealtimeMessage>? heard;
    late final StreamController<int?> out;
    out = StreamController<int?>(
      onListen: () {
        try {
          sub = Core.instance.realtime.subscribe([
            'databases.${Core.instance.db}.tables.'
                '${Environment.customizations}.rows.$tableId',
          ]);
          heard = sub!.stream.listen(
            (m) => out.add(kept(m.payload['xcount'])),
            // Without live word the list is as fresh as its last read.
            onError: (_) {},
          );
        } catch (_) {}
      },
      onCancel: () async {
        await heard?.cancel();
        try {
          await sub?.close();
        } catch (_) {}
      },
    );
    return out.stream;
  }
}
