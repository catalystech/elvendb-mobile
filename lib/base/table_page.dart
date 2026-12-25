// The records of one table, a page at a time: newest first unless
// another order is chosen, searched where the table's indexes allow,
// and narrowed by rules the person builds, with the record's state as
// quick chips where it has one.
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/filter_page.dart';
import 'package:elvendb/base/filter_rules.dart';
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

  /// What the list can be filtered by.
  late final _columns = TablesRepo.filterable(_t);

  /// The state column as something to make a rule of: its quick chips
  /// and the rules are one mechanism.
  late final FilterColumn? _stateRule = _columns
      .where((c) => c.key == _state?.key)
      .firstOrNull;

  /// The rules the list is narrowed by. They last for the visit, as on
  /// the desktop: nothing is saved.
  List<FilterRule> _rules = const [];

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
    if (!mounted) return;
    // A read that failed left the list on its old question: the rules
    // shown go back to the ones the rows answer.
    if (!_paged.busy) _rules = TablesRepo.rules(_paged.ask);
    setState(() {});
  }

  /// Asks for the list again by [rules], from its first page.
  void _apply(List<FilterRule> rules) {
    setState(() => _rules = rules);
    _paged.setFilter(
      TablesRepo.rulesKey,
      rules.isEmpty ? null : FilterSet(rules),
    );
  }

  Future<void> _filter() async {
    final rules = await FilterPage.open(
      context,
      columns: _columns,
      rules: _rules,
    );
    if (rules != null && mounted) _apply(rules);
  }

  /// Changes one rule from its chip, without going through the builder.
  Future<void> _editRule(FilterRule rule) async {
    final made = await ConditionPage.open(
      context,
      columns: _columns,
      rule: rule,
    );
    if (made == null || !mounted) return;
    _apply([for (final r in _rules) identical(r, rule) ? made : r]);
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
    await deckSheet<void>(
      context,
      (context) => _SortSheet(
        sort: _paged.ask.sort ?? _newest,
        options: [
          (r'$createdAt', s.createdOn, _SortKind.date),
          (r'$updatedAt', s.updatedOn, _SortKind.date),
          for (final c in TablesRepo.readable(_t))
            if (c is! ColumnRelationship && !c.array && !Cells.isFile(c))
              (
                c.key,
                c.label ?? c.key,
                switch (c) {
                  ColumnDateTime() => _SortKind.date,
                  ColumnInteger() ||
                  ColumnFloat() ||
                  ColumnCurrency() => _SortKind.number,
                  _ => _SortKind.text,
                },
              ),
        ],
        onChanged: _paged.setSort,
      ),
    );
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

  /// Over the rows: the state's quick chips, then the rules they do
  /// not already show. Null where there is neither.
  Widget? _filters(S s) {
    final state = _state;
    final chip = _stateRule;
    final beside = FilterRules.beside(_rules, chip?.key);
    if ((state == null || chip == null) && beside.isEmpty) return null;
    final counted = _rules.every((r) => r.key == chip?.key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state != null && chip != null)
          DeckChips<Object?>(
            // A tap on a chip writes the rule "state is this", and
            // "All" takes every rule on the state away; a rule no chip
            // can say leaves them all unlit.
            value: FilterRules.chipValue(_rules, chip.key),
            onChanged: (value) =>
                _apply(FilterRules.withChip(_rules, chip, value)),
            choices: [
              ChipChoice(null, s.pgAll),
              for (final (value, label) in Cells.choices(state))
                ChipChoice(
                  value,
                  label,
                  // The counts are of the whole table: with a rule on
                  // another column they would promise more than the
                  // list then holds.
                  count: switch (_tally[value]) {
                    final n? when counted => cappedCount(n, Paged.cap),
                    _ => null,
                  },
                ),
            ],
          ),
        if (beside.isNotEmpty)
          RuleChips(
            rules: beside,
            onEdit: _editRule,
            onRemove: (rule) => _apply([
              for (final r in _rules)
                if (!identical(r, rule)) r,
            ]),
            onClear: () => _apply(const []),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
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
                if (_columns.isNotEmpty)
                  RoundAction(
                    label: _rules.isEmpty
                        ? s.filterTitle
                        : s.filterActive(_rules.length),
                    onPressed: _filter,
                    child: _Counted(
                      count: _rules.length,
                      child: Icon(
                        Iconsax.filter_outline,
                        size: 20,
                        color: d.ink,
                      ),
                    ),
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
                  filters: _filters(s),
                  empty: DeckEmpty(
                    icon: _paged.ask.filtered
                        ? Iconsax.filter_outline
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

/// An icon with how many are in force at its shoulder; nothing there
/// for none.
class _Counted extends StatelessWidget {
  const _Counted({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return SizedBox.expand(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(child: child),
          if (count > 0)
            Positioned(
              top: -3,
              right: -3,
              child: Container(
                height: 18,
                constraints: const BoxConstraints(minWidth: 18),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: d.accent,
                  borderRadius: BorderRadius.circular(9),
                  // A ring of the page keeps it apart from the button.
                  border: Border.all(
                    color: d.ground,
                    width: 1.5,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: d.onAccent,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _SortKind { date, number, text }

/// The one order a list is in: which column, and which way. A change
/// reaches the list at once; the sheet stays for another.
class _SortSheet extends StatefulWidget {
  const _SortSheet({
    required this.sort,
    required this.options,
    required this.onChanged,
  });

  final PageSort sort;
  final List<(String, String, _SortKind)> options;
  final ValueChanged<PageSort> onChanged;

  @override
  State<_SortSheet> createState() => _SortSheetState();
}

class _SortSheetState extends State<_SortSheet> {
  late PageSort _now = widget.sort;

  void _set(PageSort sort) {
    setState(() => _now = sort);
    widget.onChanged(sort);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final kind = widget.options
        .where((o) => o.$1 == _now.column)
        .map((o) => o.$3)
        .firstOrNull;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .74,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
            child: Text(
              s.sortBy,
              style: DeckText.title(d).copyWith(fontSize: 20),
            ),
          ),
          // Which way, in the words of what is being put in order.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: DeckSegments<bool>(
              value: _now.ascending,
              onChanged: (asc) => _set((column: _now.column, ascending: asc)),
              options: switch (kind) {
                _SortKind.date ||
                null => [(false, s.newestFirst), (true, s.oldestFirst)],
                _SortKind.number => [
                  (true, s.sortLowHigh),
                  (false, s.sortHighLow),
                ],
                _SortKind.text => [(true, s.sortAZ), (false, s.sortZA)],
              },
            ),
          ),
          const SizedBox(height: 10),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final (key, label, kind) in widget.options)
                  DeckRow(
                    title: label,
                    trailing: key == _now.column
                        ? MarkIcon(Mark.check, color: d.accent)
                        : null,
                    // A date starts newest first, anything else from
                    // its low end.
                    onTap: () => _set((
                      column: key,
                      ascending: key == _now.column
                          ? _now.ascending
                          : kind != _SortKind.date,
                    )),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Inset as the title and the choice above are.
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: DeckButton(
              label: s.done,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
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
