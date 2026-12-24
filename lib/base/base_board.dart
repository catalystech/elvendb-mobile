// Home for a workspace with no apps installed: what the workspace holds,
// its tables to jump into, and the latest files.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/file_view.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/table_page.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/ui/tide.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class BaseBoard extends StatefulWidget {
  const BaseBoard({super.key, required this.onTables, required this.onFiles});

  /// Go to the full list of tables, or of files.
  final VoidCallback onTables;
  final VoidCallback onFiles;

  @override
  State<BaseBoard> createState() => BaseBoardState();
}

class BaseBoardState extends State<BaseBoard> {
  Map<String, int> _counts = const {};
  List<ElvenFile> _recent = const [];
  int? _used;

  @override
  void initState() {
    super.initState();
    Core.instance.central.addListener(_changed);
    load();
  }

  @override
  void dispose() {
    Core.instance.central.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> load() async {
    final counts = TablesRepo.counts();
    final recent = FilesRepo.recent(4).catchError((_) => <ElvenFile>[]);
    final top = FilesRepo.list(
      null,
    ).then<Listing?>((l) => l, onError: (_) => null);
    final c = await counts, r = await recent, l = await top;
    if (!mounted) return;
    setState(() {
      _counts = c;
      _recent = r;
      _used = l == null
          ? null
          : l.folders.fold<int>(0, (a, f) => a + f.size) +
                l.files.fold<int>(0, (a, f) => a + f.size);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final tables = TablesRepo.visible();
    final records = tables.fold<int>(0, (a, t) => a + (_counts[t.$id] ?? 0));
    final busiest = [...tables]
      ..sort((a, b) => (_counts[b.$id] ?? 0).compareTo(_counts[a.$id] ?? 0));
    final shown = busiest.take(4).toList();

    Widget figure(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 19,
            height: 1.1,
            fontWeight: FontWeight.w600,
            color: Color(0xFFFFFFFF),
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: Color(0xB3FFFFFF)),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Container(
            color: d.slab,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 118,
                  child: IgnorePointer(
                    child: ShaderMask(
                      shaderCallback: (r) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
                      ).createShader(r),
                      blendMode: BlendMode.dstIn,
                      child: const Opacity(
                        opacity: .8,
                        child: Tide(dark: true),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.yourData,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Color(0xB3FFFFFF),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            Cells.grouped('$records'),
                            style: const TextStyle(
                              fontSize: 44,
                              height: 1.05,
                              letterSpacing: -1.6,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFFFFFFFF),
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            s.recordsLabel.toLowerCase(),
                            style: const TextStyle(
                              fontSize: 15,
                              color: Color(0xB3FFFFFF),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 26),
                      Row(
                        children: [
                          Expanded(child: figure('${tables.length}', s.tables)),
                          Expanded(
                            child: figure(
                              _used == null ? '—' : Cells.bytes(_used!),
                              s.storageLabel,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (Core.instance.permissionsFailed) ...[
          const SizedBox(height: 12),
          Tray(
            color: d.warmSoft,
            padding: const EdgeInsets.all(16),
            child: Text(
              s.permsFailed,
              style: DeckText.body(d).copyWith(color: d.onWarmSoft),
            ),
          ),
        ],
        if (shown.isNotEmpty) ...[
          _Heading(text: s.tables, more: s.allTables, onMore: widget.onTables),
          for (var i = 0; i < shown.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _TableCard(
                        table: shown[i],
                        count: _counts[shown[i].$id],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: i + 1 < shown.length
                          ? _TableCard(
                              table: shown[i + 1],
                              count: _counts[shown[i + 1].$id],
                            )
                          : const SizedBox(),
                    ),
                  ],
                ),
              ),
            ),
        ] else
          DeckEmpty(
            icon: Core.instance.current?.isAdmin == true
                ? Iconsax.grid_1_outline
                : Iconsax.shield_cross_outline,
            title: Core.instance.current?.isAdmin == true
                ? s.noTables
                : s.noAccess,
            sub: Core.instance.current?.isAdmin == true
                ? s.noTablesSub
                : s.noAccessSub,
            top: 40,
          ),
        if (_recent.isNotEmpty) ...[
          _Heading(
            text: s.recentFiles,
            more: s.storage,
            onMore: widget.onFiles,
          ),
          Tray(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < _recent.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 70),
                      child: Container(height: 1, color: d.sunk),
                    ),
                  Tap(
                    onTap: () => openFile(context, _recent[i]),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: Row(
                        children: [
                          FileGlyph(file: _recent[i], size: 42),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _recent[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DeckText.strong(
                                    d,
                                  ).copyWith(fontSize: 15),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${Cells.bytes(_recent[i].size)} · '
                                  '${Core.instance.formatDate(_recent[i].$createdAt.toLocal(), dateOnly: true)}',
                                  style: DeckText.small(
                                    d,
                                  ).copyWith(fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({
    required this.text,
    required this.more,
    required this.onMore,
  });

  final String text;
  final String more;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 0, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: DeckText.strong(d).copyWith(fontSize: 17)),
          ),
          Tap(
            onTap: onMore,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  Text(
                    more,
                    style: DeckText.small(d).copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: d.accent,
                    ),
                  ),
                  Icon(
                    Iconsax.arrow_right_3_outline,
                    size: 14,
                    color: d.accent,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TableCard extends StatelessWidget {
  const _TableCard({required this.table, this.count});

  final DBTable table;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final name = table.name.trim();
    return Tap(
      onTap: () => Navigator.of(
        context,
      ).push(deckRoute(builder: (_) => TablePage(table: table))),
      child: Tray(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HueTile(
                  hue: HueTile.of(table.$id, d.isDark),
                  size: 40,
                  letter: name.isEmpty
                      ? '?'
                      : String.fromCharCode(name.runes.first).toUpperCase(),
                ),
                const Spacer(),
                if (count != null)
                  Text(
                    Cells.grouped('$count'),
                    style: DeckText.title(d).copyWith(
                      fontSize: 22,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeckText.strong(d).copyWith(fontSize: 15.5),
            ),
            const SizedBox(height: 1),
            Text(
              s.fieldsCount(TablesRepo.readable(table).length),
              style: DeckText.small(d).copyWith(fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}
