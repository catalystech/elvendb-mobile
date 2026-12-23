// The records of one table: newest first, a page at a time, with search
// and a choice of order.
import 'dart:async';

import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/row_form.dart';
import 'package:elvendb/base/row_page.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class TablePage extends StatefulWidget {
  const TablePage({super.key, required this.table});

  final DBTable table;

  @override
  State<TablePage> createState() => _TablePageState();
}

class _TablePageState extends State<TablePage> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  Timer? _typing;

  List<aw.Row>? _rows;
  List<aw.Row>? _found;
  bool _more = true;
  bool _loading = false;
  bool _searching = false;
  bool _failed = false;
  bool _pageFailed = false;
  int? _count;

  /// Counts the reloads, so an answer to an older question is dropped.
  int _gen = 0;

  String _orderBy = r'$createdAt';
  bool _ascending = false;

  DBTable get _t => widget.table;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) _next();
    });
    _reload();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final gen = ++_gen;
    _more = true;
    _loading = false;
    _pageFailed = false;
    try {
      final results = await Future.wait([
        TablesRepo.rows(_t, orderBy: _orderBy, ascending: _ascending),
        TablesRepo.counts(),
      ]);
      if (!mounted || gen != _gen) return;
      final rows = results[0] as List<aw.Row>;
      setState(() {
        _rows = rows;
        _failed = false;
        _more = rows.length >= TablesRepo.pageSize;
        _count = (results[1] as Map<String, int>)[_t.$id];
      });
    } catch (_) {
      if (mounted && gen == _gen) setState(() => _failed = _rows == null);
    }
    if (mounted && gen == _gen && _search.text.trim().isNotEmpty) {
      await _find(_search.text);
    }
  }

  Future<void> _next({bool retry = false}) async {
    final rows = _rows;
    if (rows == null || !_more || _loading || _found != null) return;
    if (_pageFailed && !retry) return;
    final gen = _gen;
    _loading = true;
    if (_pageFailed) setState(() => _pageFailed = false);
    try {
      final page = await TablesRepo.rows(
        _t,
        offset: rows.length,
        orderBy: _orderBy,
        ascending: _ascending,
      );
      if (!mounted || gen != _gen) return;
      final have = {for (final r in rows) r.$id};
      setState(() {
        rows.addAll(page.where((r) => !have.contains(r.$id)));
        _more = page.length >= TablesRepo.pageSize;
      });
    } catch (_) {
      if (!mounted || gen != _gen) return;
      setState(() => _pageFailed = true);
    }
    if (gen == _gen) _loading = false;
  }

  void _typed(String text) {
    _typing?.cancel();
    if (text.trim().isEmpty) {
      setState(() {
        _found = null;
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _typing = Timer(const Duration(milliseconds: 450), () => _find(text));
  }

  Future<void> _find(String text) async {
    try {
      final found = await TablesRepo.search(_t, text);
      if (!mounted || _search.text != text) return;
      setState(() {
        _found = found;
        _searching = false;
      });
    } catch (_) {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _sort() async {
    final s = S.of(context);
    final d = Deck.of(context);
    final columns = [
      for (final c in TablesRepo.readable(_t))
        if (c is! ColumnRelationship && !c.array && !Cells.isFile(c)) c,
    ];
    final options = <(String, bool, String)>[
      (r'$createdAt', false, s.newestFirst),
      (r'$createdAt', true, s.oldestFirst),
      (r'$updatedAt', false, s.recentlyUpdated),
      for (final c in columns) ...[
        (c.key, true, s.ascendingBy(c.label ?? c.key)),
        (c.key, false, s.descendingBy(c.label ?? c.key)),
      ],
    ];
    final pick = await deckSheet<(String, bool)>(
      context,
      (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              child: Text(
                s.sortBy,
                style: DeckText.title(d).copyWith(fontSize: 20),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (key, asc, label) in options)
                    DeckRow(
                      title: label,
                      trailing: key == _orderBy && asc == _ascending
                          ? MarkIcon(Mark.check, color: d.accent)
                          : null,
                      onTap: () => Navigator.pop(context, (key, asc)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (pick == null || !mounted) return;
    setState(() {
      _orderBy = pick.$1;
      _ascending = pick.$2;
      _rows = null;
    });
    _reload();
  }

  Future<void> _open(aw.Row row) async {
    await Navigator.of(context).push<bool>(
      deckRoute(
        builder: (_) => RowPage(table: _t, row: row),
      ),
    );
    if (!mounted) return;
    // The record may have been changed or removed while it was open:
    // read just that one again, and keep the place in the list.
    aw.Row? fresh;
    var gone = false;
    try {
      fresh = await TablesRepo.get(_t, row.$id);
    } catch (e) {
      gone = TablesRepo.gone(e);
    }
    if (!mounted) return;
    setState(() {
      for (final list in [?_rows, ?_found]) {
        final i = list.indexWhere((r) => r.$id == row.$id);
        if (i < 0) continue;
        if (gone) {
          list.removeAt(i);
        } else if (fresh != null) {
          list[i] = fresh;
        }
      }
      if (gone && _count != null && _count! > 0) _count = _count! - 1;
    });
  }

  Future<void> _new() async {
    final made = await Navigator.of(context).push<aw.Row>(
      deckRoute(fullscreenDialog: true, builder: (_) => RowForm(table: _t)),
    );
    if (made == null || !mounted) return;
    _reload();
    _open(made);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final rows = _found ?? _rows;
    final searchable = TablesRepo.searchable(_t);

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              actions: [
                RoundButton(
                  icon: Iconsax.sort_outline,
                  label: s.sortBy,
                  onPressed: _sort,
                ),
                if (TablesRepo.canCreate(_t))
                  RoundAction(
                    label: s.newRecord,
                    filled: true,
                    color: d.slab,
                    onPressed: _new,
                    child: const Icon(
                      Iconsax.add_outline,
                      size: 22,
                      color: Color(0xFFFFFFFF),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: DeckRefresh(
                color: d.accent,
                onRefresh: _reload,
                child: ListView.builder(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                  itemCount: 1 + (rows?.length ?? 0) + 1,
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              _t.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: DeckText.headline(d),
                            ),
                          ),
                          if (_count != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              s.recordsCount(_count!),
                              style: DeckText.small(d).copyWith(fontSize: 14),
                            ),
                          ],
                          if (searchable) ...[
                            const SizedBox(height: 18),
                            DeckSearch(
                              controller: _search,
                              hint: s.searchRecords,
                              busy: _searching,
                              onChanged: _typed,
                            ),
                          ],
                          const SizedBox(height: 16),
                        ],
                      );
                    }
                    if (i == (rows?.length ?? 0) + 1) {
                      if (rows == null) {
                        return _failed
                            ? DeckEmpty(
                                icon: Iconsax.info_circle_outline,
                                title: s.couldNotLoad,
                                top: 72,
                              )
                            : const Padding(
                                padding: EdgeInsets.only(top: 96),
                                child: DeckLoading(),
                              );
                      }
                      if (rows.isEmpty) {
                        return DeckEmpty(
                          icon: _found != null
                              ? Iconsax.search_normal_1_outline
                              : Iconsax.document_text_outline,
                          title: _found != null ? s.noMatches : s.noRecords,
                          top: 72,
                        );
                      }
                      if (!_more || _found != null) return const SizedBox();
                      if (_pageFailed) {
                        return Tap(
                          onTap: () => _next(retry: true),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              s.tapToRetry,
                              textAlign: TextAlign.center,
                              style: DeckText.small(d).copyWith(fontSize: 14),
                            ),
                          ),
                        );
                      }
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: DeckLoading(),
                      );
                    }
                    final row = rows![i - 1];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RowTile(
                        table: _t,
                        row: row,
                        onTap: () => _open(row),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A record as a card: its name, the few values that tell it apart, and
/// where it stands if the table has a state.
class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    required this.table,
    required this.row,
    required this.onTap,
  });

  final DBTable table;
  final aw.Row row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final title = Cells.title(table, row.data, row.$id);
    final named = {...?table.displayName};
    final columns = TablesRepo.readable(table);

    // The first column of choices stands as the record's state.
    DBColumn? state;
    for (final c in columns) {
      if (!c.array && Cells.choices(c).isNotEmpty && row.data[c.key] != null) {
        state = c;
        break;
      }
    }
    final facts = <String>[];
    for (final c in columns) {
      if (facts.length == 3) break;
      if (named.contains(c.key) || c == state) continue;
      if (Cells.isFile(c) || Cells.isLongText(c) || c is ColumnBoolean) {
        continue;
      }
      final text = Cells.text(c, row.data[c.key], yes: s.yes, no: s.no);
      if (text.isEmpty || text == title) continue;
      facts.add(text);
    }

    return Tap(
      onTap: onTap,
      child: Tray(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.strong(d).copyWith(fontSize: 16),
                  ),
                  if (facts.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      facts.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.small(d),
                    ),
                  ],
                ],
              ),
            ),
            if (state != null) ...[
              const SizedBox(width: 10),
              DeckPill(Cells.text(state, row.data[state.key])),
            ],
          ],
        ),
      ),
    );
  }
}
