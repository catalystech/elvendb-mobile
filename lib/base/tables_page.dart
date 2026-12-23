// The tables a person may open, by name.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/table_page.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class TablesPage extends StatefulWidget {
  const TablesPage({super.key, this.pushed = false});

  /// Reached from another page rather than standing as a tab.
  final bool pushed;

  @override
  State<TablesPage> createState() => _TablesPageState();
}

class _TablesPageState extends State<TablesPage> {
  Map<String, int> _counts = const {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    Core.instance.central.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    Core.instance.central.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final counts = await TablesRepo.counts();
    if (mounted) setState(() => _counts = counts);
  }

  Future<void> _refresh() async {
    await TablesRepo.refresh();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final all = TablesRepo.visible();
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final t in all)
        if (q.isEmpty || t.name.toLowerCase().contains(q)) t,
    ];
    final admin = Core.instance.current?.isAdmin == true;

    final list = DeckRefresh(
      color: d.accent,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, widget.pushed ? 18 : 14, 20, 32),
        children: [
          Semantics(
            header: true,
            child: Text(s.tables, style: DeckText.headline(d)),
          ),
          const SizedBox(height: 4),
          Text(
            s.tablesCount(all.length),
            style: DeckText.small(d).copyWith(fontSize: 14),
          ),
          if (Core.instance.permissionsFailed) ...[
            const SizedBox(height: 16),
            Tray(
              color: d.warmSoft,
              padding: const EdgeInsets.all(16),
              child: Text(
                s.permsFailed,
                style: DeckText.body(d).copyWith(color: d.onWarmSoft),
              ),
            ),
          ],
          if (all.length > 7 || _query.isNotEmpty) ...[
            const SizedBox(height: 18),
            DeckSearch(
              hint: s.searchTables,
              onChanged: (v) => setState(() => _query = v),
            ),
          ],
          const SizedBox(height: 18),
          if (all.isEmpty)
            admin
                ? DeckEmpty(
                    icon: Iconsax.grid_1_outline,
                    title: s.noTables,
                    sub: s.noTablesSub,
                  )
                : DeckEmpty(
                    icon: Iconsax.shield_cross_outline,
                    title: s.noAccess,
                    sub: s.noAccessSub,
                  )
          else if (shown.isEmpty)
            DeckEmpty(
              icon: Iconsax.search_normal_1_outline,
              title: s.noMatches,
              top: 48,
            )
          else
            for (final t in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TableTile(table: t, count: _counts[t.$id]),
              ),
        ],
      ),
    );

    if (!widget.pushed) return SafeArea(bottom: false, child: list);
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(),
            Expanded(child: list),
          ],
        ),
      ),
    );
  }
}

/// A table as a row: its letter, its name, how much it holds.
class TableTile extends StatelessWidget {
  const TableTile({super.key, required this.table, this.count});

  final DBTable table;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final fields = TablesRepo.readable(table).length;
    final name = table.name.trim();
    return Tap(
      onTap: () => Navigator.of(
        context,
      ).push(deckRoute(builder: (_) => TablePage(table: table))),
      child: Tray(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        child: Row(
          children: [
            HueTile(
              hue: HueTile.of(table.$id, d.isDark),
              letter: name.isEmpty
                  ? '?'
                  : String.fromCharCode(name.runes.first).toUpperCase(),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.strong(d).copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (count != null) s.recordsCount(count!),
                      s.fieldsCount(fields),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.small(d),
                  ),
                ],
              ),
            ),
            Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
          ],
        ),
      ),
    );
  }
}
