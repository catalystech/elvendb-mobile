// The records of one table, a page at a time: newest first unless
// another order is chosen, searched where the table's indexes allow,
// and narrowed by the record's state where it has one.
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/flat.dart';
import 'package:elvendb/base/row_form.dart';
import 'package:elvendb/base/row_page.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class TablePage extends StatefulWidget {
  const TablePage({super.key, required this.table, this.search = ''});

  final DBTable table;

  /// What to open already searched for, when coming from Home's search.
  final String search;

  @override
  State<TablePage> createState() => _TablePageState();
}

class _TablePageState extends State<TablePage> {
  static const PageSort _newest = (column: r'$createdAt', ascending: false);

  DBTable get _t => widget.table;

  late final _state = TablesRepo.stateColumn(_t);

  /// How many records hold each state; empty until counted, and left
  /// empty where counting would read the whole table.
  Map<Object, int> _tally = const {};

  late final _paged = PagedController<aw.Row>(
    initial: PageAsk(sort: _newest, search: Paged.query(widget.search)),
    load: (ask, {required total}) => TablesRepo.page(_t, ask, total: total),
    // With nothing searched or chosen the list is the whole table, and
    // its total is the count the server keeps for it.
    wholeTable: true,
    live: TablesRepo.live(_t),
    count: (ask) => TablesRepo.count(_t, ask),
  );

  @override
  void initState() {
    super.initState();
    // The field shows what the list was opened searched for.
    _paged.typed = widget.search;
    _paged.addListener(_changed);
    _paged.start();
    _count();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Counts the states for the chips, where the column has an index.
  Future<void> _count() async {
    final c = _state;
    if (c == null || !TablesRepo.countable(_t, c.key)) return;
    try {
      final got = await TablesRepo.stateCounts(_t);
      if (mounted) setState(() => _tally = got);
    } catch (_) {}
  }

  Future<void> _refresh() async {
    await Future.wait([_paged.refresh(), _count()]);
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
    final now = _paged.ask.sort ?? _newest;
    final pick = await deckSheet<PageSort>(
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
                      trailing: key == now.column && asc == now.ascending
                          ? MarkIcon(Mark.check, color: d.accent)
                          : null,
                      onTap: () =>
                          Navigator.pop(context, (column: key, ascending: asc)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (pick == null || !mounted) return;
    _paged.setSort(pick);
  }

  Future<void> _open(aw.Row row) async {
    await Navigator.of(context).push<bool>(
      deckRoute(
        builder: (_) => RowPage(table: _t, row: row),
      ),
    );
    if (!mounted) return;
    // The record may have been changed or removed while it was open:
    // read just that one again, and keep the page and the place in it.
    aw.Row? fresh;
    var gone = false;
    try {
      fresh = await TablesRepo.get(_t, row.$id);
    } catch (e) {
      gone = TablesRepo.gone(e);
    }
    if (!mounted || (fresh == null && !gone)) return;
    _paged.patch((r) => r.$id == row.$id, fresh);
    if (gone) _count();
  }

  Future<void> _new() async {
    final made = await Navigator.of(context).push<aw.Row>(
      deckRoute(fullscreenDialog: true, builder: (_) => RowForm(table: _t)),
    );
    if (made == null || !mounted) return;
    _refresh();
    _open(made);
  }

  /// "640 records" under the name: the whole table's count, or what
  /// the chosen state holds.
  String? _countLine(S s) {
    if (_paged.ask.searching || _paged.unpaged) return null;
    final span = _paged.span;
    final total = span.total;
    if (total == null) return null;
    return s.recordsShown(countText(total, plus: span.plus), total);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final state = _state;
    final line = _countLine(s);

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
              child: PagedDock<aw.Row>(
                controller: _paged,
                onRefresh: _refresh,
                header: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: Column(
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
                      // Kept to its height while the count is on its
                      // way, so the list does not step down under it.
                      const SizedBox(height: 4),
                      Text(
                        line ?? '',
                        style: DeckText.small(d).copyWith(
                          fontSize: 14,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                section: PagedSection<aw.Row>(
                  controller: _paged,
                  skeleton: const BoneRows(
                    count: 8,
                    leading: false,
                    trailing: true,
                  ),
                  searchHint: TablesRepo.plan(_t).any ? s.searchRecords : null,
                  filters: state == null
                      ? null
                      : DeckChips<Object?>(
                          title: s.pgFilterBy(state.label ?? state.key),
                          value: _paged.ask.filters[TablesRepo.stateKey],
                          onChanged: (value) =>
                              _paged.setFilter(TablesRepo.stateKey, value),
                          choices: [
                            ChipChoice(null, s.pgAll),
                            for (final (value, label) in Cells.choices(state))
                              ChipChoice(
                                value,
                                label,
                                count: switch (_tally[value]) {
                                  final n? => cappedCount(n, Paged.cap),
                                  null => null,
                                },
                              ),
                          ],
                        ),
                  empty: DeckEmpty(
                    icon: _paged.ask.filtered
                        ? Iconsax.setting_4_outline
                        : Iconsax.document_text_outline,
                    title: _paged.ask.filtered ? s.noMatches : s.noRecords,
                    top: 56,
                  ),
                  itemBuilder: (context, row) => RowTile(
                    key: ValueKey(row.$id),
                    table: _t,
                    row: row,
                    // No rule over the first: the chips close the top.
                    rule: !identical(_paged.rows?.firstOrNull, row),
                    onTap: () => _open(row),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A record as a flat row: its name, the few values that tell it apart, and
/// where it stands if the table has a state.
class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    required this.table,
    required this.row,
    required this.onTap,
    this.rule = true,
  });

  /// The hairline over the row; off for the first.
  final bool rule;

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

    return FlatRow(
      rule: rule,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FlatText.title(d),
                ),
              ),
              if (state != null) ...[
                const SizedBox(width: 12),
                // Held to a share of the row, so a long state cannot
                // push the name out.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: _StatePill(Cells.text(state, row.data[state.key])),
                ),
              ],
            ],
          ),
          // The facts run the full width under both, so they wrap less.
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              facts.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: FlatText.sub(d),
            ),
          ],
        ],
      ),
    );
  }
}

/// A record's state in a flat row: the pill, a little smaller and on the
/// page's own sunk tone so it sits beside the name rather than over it.
class _StatePill extends StatelessWidget {
  const _StatePill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      // As tall as the name's first line, so the two share a centre.
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(11),
      ),
      // Only as wide as its word.
      child: Center(
        widthFactor: 1,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w500,
            color: d.muted,
          ),
        ),
      ),
    );
  }
}
