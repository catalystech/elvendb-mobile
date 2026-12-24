// One record, read as a page: its name, where it stands, then every
// field the person may see, in the table's own order.
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/file_view.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/row_form.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

class RowPage extends StatefulWidget {
  const RowPage({super.key, required this.table, this.row, this.rowId})
    : assert(row != null || rowId != null);

  final DBTable table;
  final aw.Row? row;

  /// Opens by id where only a link to the record is known.
  final String? rowId;

  @override
  State<RowPage> createState() => _RowPageState();
}

class _RowPageState extends State<RowPage> {
  aw.Row? _row;
  bool _failed = false;
  bool _busy = false;

  DBTable get _t => widget.table;

  @override
  void initState() {
    super.initState();
    _row = widget.row;
    _load();
  }

  /// Reads the record again: what a list hands over can be a step behind.
  Future<void> _load() async {
    try {
      final row = await TablesRepo.get(_t, widget.row?.$id ?? widget.rowId!);
      if (mounted) setState(() => _row = row);
    } catch (_) {
      if (mounted && _row == null) setState(() => _failed = true);
    }
  }

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<aw.Row>(
      deckRoute(
        fullscreenDialog: true,
        builder: (_) => RowForm(table: _t, row: _row),
      ),
    );
    if (saved == null || !mounted) return;
    setState(() => _row = saved);
  }

  Future<void> _delete() async {
    final s = S.of(context);
    final go = await deckConfirm(
      context,
      title: s.deleteRecord,
      message: s.deleteRecordAsk,
      action: s.delete,
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {
      await TablesRepo.delete(_t, _row!);
      if (!mounted) return;
      deckToast(context, s.deleted);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      deckToast(context, s.couldNotDelete);
    }
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    deckToast(context, S.of(context).copied);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final row = _row;

    Widget body;
    if (row == null) {
      body = _failed
          ? DeckEmpty(icon: Iconsax.info_circle_outline, title: s.couldNotLoad)
          : const BonePage(child: BoneDetail());
    } else {
      final columns = TablesRepo.readable(_t);
      final title = Cells.title(_t, row.data, row.$id);
      DBColumn? state;
      for (final c in columns) {
        if (!c.array &&
            Cells.choices(c).isNotEmpty &&
            row.data[c.key] != null) {
          state = c;
          break;
        }
      }
      final updated = Cells.moment(
        DateTime.tryParse(row.$updatedAt)?.toLocal(),
      );
      final created = Cells.moment(
        DateTime.tryParse(row.$createdAt)?.toLocal(),
      );

      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
        children: [
          Text(_t.name, style: DeckText.small(d).copyWith(fontSize: 14)),
          const SizedBox(height: 4),
          Semantics(
            header: true,
            child: Text(title, style: DeckText.title(d).copyWith(fontSize: 26)),
          ),
          if (state != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: DeckPill(
                Cells.text(state, row.data[state.key]),
                color: d.accentSoft,
                onColor: d.onAccentSoft,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Tray(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < columns.length; i++) ...[
                  if (i > 0) Container(height: 1, color: d.sunk),
                  _Field(
                    table: _t,
                    column: columns[i],
                    value: row.data[columns[i].key],
                    onCopy: _copy,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              [
                if (created != null)
                  '${s.createdOn} ${Core.instance.formatDate(created)}',
                if (updated != null)
                  '${s.updatedOn} ${Core.instance.formatDate(updated)}',
              ].join('\n'),
              style: DeckText.small(d).copyWith(height: 1.6),
            ),
          ),
        ],
      );
    }

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              actions: [
                if (row != null && TablesRepo.canDelete(_t, row))
                  RoundAction(
                    label: s.delete,
                    busy: _busy,
                    onPressed: _busy ? () {} : _delete,
                    child: Icon(Iconsax.trash_outline, size: 20, color: d.ink),
                  ),
                if (row != null && TablesRepo.canUpdate(_t, row))
                  RoundAction(
                    label: s.edit,
                    filled: true,
                    color: d.slab,
                    onPressed: _edit,
                    child: const Icon(
                      Iconsax.edit_2_outline,
                      size: 20,
                      color: Color(0xFFFFFFFF),
                    ),
                  ),
              ],
            ),
            Expanded(
              // What was read fades in where the bones were.
              child: Arrive(key: ValueKey(row == null), child: body),
            ),
          ],
        ),
      ),
    );
  }
}

/// One field of a record: what it is called, then what it holds.
class _Field extends StatelessWidget {
  const _Field({
    required this.table,
    required this.column,
    required this.value,
    required this.onCopy,
  });

  final DBTable table;
  final DBColumn column;
  final Object? value;
  final ValueChanged<String> onCopy;

  bool get _blank =>
      value == null ||
      (value is String && (value as String).trim().isEmpty) ||
      (value is List && (value as List).isEmpty);

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final c = column;
    final label = Text(
      c.label ?? c.key,
      style: DeckText.small(d).copyWith(fontSize: 13),
    );

    Widget content;
    VoidCallback? onLongPress;
    if (_blank) {
      content = Text('—', style: DeckText.body(d).copyWith(color: d.muted));
    } else if (c is ColumnRelationship) {
      final related = Cells.table(c.relatedTable);
      final items = value is List ? value as List : [value];
      content = Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in items)
            _Link(
              text: Cells.one(c, item),
              onTap:
                  related == null ||
                      !TablesRepo.canOpen(related.$id) ||
                      (item is! Map && item is! String)
                  ? null
                  : () => Navigator.of(context).push(
                      deckRoute(
                        builder: (_) => RowPage(
                          table: related,
                          rowId: item is Map ? '${item[r'$id']}' : '$item',
                        ),
                      ),
                    ),
            ),
        ],
      );
    } else if (Cells.isFile(c)) {
      final ids = value is List ? value as List : [value];
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final id in ids)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: FileChip(id: '$id'),
            ),
        ],
      );
    } else if (c.rowOf != null && value is String) {
      final related = Cells.table(c.rowOf!);
      final id = value as String;
      content = related == null || !TablesRepo.canOpen(related.$id)
          ? Text(id, style: DeckText.body(d))
          : Align(
              alignment: Alignment.centerLeft,
              child: FutureBuilder<String>(
                future: TablesRepo.nameOf(related, id),
                builder: (context, snap) => _Link(
                  text: snap.data ?? '…',
                  onTap: () => Navigator.of(context).push(
                    deckRoute(
                      builder: (_) => RowPage(table: related, rowId: id),
                    ),
                  ),
                ),
              ),
            );
    } else if (c is ColumnBoolean) {
      content = Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: value == true ? const Color(0xFF16A34A) : d.faint,
            ),
          ),
          const SizedBox(width: 8),
          Text(value == true ? s.yes : s.no, style: DeckText.body(d)),
        ],
      );
    } else {
      final text = Cells.text(c, value, yes: s.yes, no: s.no);
      final figure =
          c is ColumnCurrency || c is ColumnInteger || c is ColumnFloat;
      content = Text(
        text,
        style: DeckText.body(d).copyWith(
          height: 1.45,
          fontFeatures: figure ? const [FontFeature.tabularFigures()] : null,
          fontWeight: c is ColumnCurrency ? FontWeight.w600 : null,
        ),
      );
      onLongPress = () => onCopy(text);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [label, const SizedBox(height: 4), content],
        ),
      ),
    );
  }
}

/// A linked record, as something to press.
class _Link extends StatelessWidget {
  const _Link({required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final chip = Container(
      padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
      decoration: BoxDecoration(
        color: onTap == null ? d.sunk : d.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeckText.body(d).copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: onTap == null ? d.ink : d.onAccentSoft,
              ),
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(
              Iconsax.arrow_right_3_outline,
              size: 14,
              color: d.onAccentSoft,
            ),
          ],
        ],
      ),
    );
    return onTap == null ? chip : Tap(onTap: onTap!, child: chip);
  }
}

/// A file a record holds, by its id: its name once known, opening on a
/// press. [onRemove] adds a cross to take it off the record.
class FileChip extends StatefulWidget {
  const FileChip({super.key, required this.id, this.onRemove});

  final String id;
  final VoidCallback? onRemove;

  @override
  State<FileChip> createState() => _FileChipState();
}

class _FileChipState extends State<FileChip> {
  late Future<ElvenFile?> _file = FilesRepo.byId(widget.id);

  @override
  void didUpdateWidget(FileChip old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _file = FilesRepo.byId(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return FutureBuilder<ElvenFile?>(
      future: _file,
      builder: (context, snap) {
        final file = snap.data;
        final waiting = snap.connectionState != ConnectionState.done;
        final row = Container(
          padding: EdgeInsets.only(
            left: 10,
            right: widget.onRemove == null ? 10 : 0,
          ),
          decoration: BoxDecoration(
            color: d.sunk,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: FileGlyph(file: file, size: 36),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      waiting ? '…' : (file?.name ?? s.fileGone),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.body(
                        d,
                      ).copyWith(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    if (file != null)
                      Text(
                        Cells.bytes(file.size),
                        style: DeckText.small(d).copyWith(fontSize: 12),
                      ),
                  ],
                ),
              ),
              if (widget.onRemove != null)
                Tap(
                  onTap: widget.onRemove!,
                  // The whole end of the chip, so a touch meant to
                  // remove does not open the file instead.
                  child: SizedBox(
                    width: 44,
                    height: 54,
                    child: Center(
                      child: MarkIcon(Mark.cross, color: d.muted, size: 14),
                    ),
                  ),
                ),
            ],
          ),
        );
        if (file == null) return row;
        return Tap(onTap: () => openFile(context, file), child: row);
      },
    );
  }
}
