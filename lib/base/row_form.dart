// Adding a record or changing one: a field per column, each with the
// input its kind of value calls for. Saving a change writes only the
// fields that differ. A page with a form of its own borrows the same
// inputs for the columns it has no field for ([ColumnInput]).
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/pick.dart';
import 'package:elvendb/base/row_page.dart' show FileChip;
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';

/// How a column is filled in on the phone.
enum _Kind {
  text,
  longText,
  whole,
  decimal,
  money,
  tick,
  choice,
  moment,
  link,
  rowOf,
  files,
  desktop,
}

/// How [c] is filled in; [held] is what a record already has in it.
_Kind _kindOf(DBColumn c, Object? held) {
  if (c is ColumnRelationship) {
    final related = Cells.table(c.relatedTable);
    return related != null && TablesRepo.canOpen(related.$id)
        ? _Kind.link
        : _Kind.desktop;
  }
  if (Cells.isFile(c)) return _Kind.files;
  if (c.array) return _Kind.desktop;
  if (c.rowOf != null) {
    final related = Cells.table(c.rowOf!);
    return related != null && TablesRepo.canOpen(related.$id)
        ? _Kind.rowOf
        : _Kind.desktop;
  }
  if (Cells.choices(c).isNotEmpty) return _Kind.choice;
  if (c is ColumnBoolean) return _Kind.tick;
  if (c is ColumnCurrency) return _Kind.money;
  if (c is ColumnInteger) return _Kind.whole;
  if (c is ColumnFloat) return _Kind.decimal;
  if (c is ColumnDateTime) return _Kind.moment;
  if (Cells.isLongText(c)) return _Kind.longText;
  if (c is ColumnString ||
      c is ColumnVarchar ||
      c is ColumnEmail ||
      c is ColumnPhone ||
      c is ColumnCountry) {
    // Places and shapes come through as text columns holding lists.
    return held == null || held is String ? _Kind.text : _Kind.desktop;
  }
  return _Kind.desktop;
}

class RowForm extends StatefulWidget {
  const RowForm({super.key, required this.table, this.row});

  final DBTable table;

  /// The record being changed; none when adding one.
  final aw.Row? row;

  @override
  State<RowForm> createState() => _RowFormState();
}

class _RowFormState extends State<RowForm> {
  late final List<DBColumn> _columns;
  final _text = <String, TextEditingController>{};

  /// What each field holds now, in the shape it is stored in.
  final _now = <String, Object?>{};

  /// What each held when the form opened.
  final _was = <String, Object?>{};

  /// What each text field read when the form opened: a field left as it
  /// was is never written back, however its value happens to print.
  final _typed = <String, String>{};

  /// Files sent up from this form, and those it has to clear away once
  /// they are no longer on the record.
  final _sent = <String>{};

  /// The linked records behind the ids, for showing their names.
  final _linked = <String, Map<String, dynamic>>{};

  bool _saving = false;

  /// The form has been saved or given up, and may close.
  bool _done = false;

  DBTable get _t => widget.table;
  bool get _adding => widget.row == null;

  @override
  void initState() {
    super.initState();
    _columns = TablesRepo.readable(_t);
    for (final c in _columns) {
      final raw = widget.row?.data[c.key] ?? (_adding ? c.defaultValue : null);
      final value = _stored(c, raw);
      _was[c.key] = value;
      _now[c.key] = value is List ? [...value] : value;
      final kind = _kind(c);
      if (const {
        _Kind.text,
        _Kind.longText,
        _Kind.whole,
        _Kind.decimal,
        _Kind.money,
      }.contains(kind)) {
        final text = kind == _Kind.money && value is num
            ? Cells.major(value, (c as ColumnCurrency).minorUnitsPerMajor)
            : (value == null ? '' : '$value');
        _typed[c.key] = text;
        _text[c.key] = TextEditingController(text: text);
      }
      // A tick that must be given starts as No, which is what the switch
      // shows; left unset it could only be reached by switching twice.
      if (kind == _Kind.tick && c.required && value == null && !_locked(c)) {
        _now[c.key] = false;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  static bool _many(ColumnRelationship c) =>
      c.relationType == RelationType.manyToMany ||
      (c.relationType == RelationType.oneToMany && c.side == Side.parent) ||
      (c.relationType == RelationType.manyToOne && c.side == Side.child);

  /// A value as it is sent back: a link as an id, a moment as it reads on
  /// the wall.
  Object? _stored(DBColumn c, Object? raw) {
    if (raw == null) return null;
    if (c is ColumnRelationship) {
      String id(Object? v) {
        if (v is Map) {
          _linked['${v[r'$id']}'] = Map<String, dynamic>.from(v);
          return '${v[r'$id']}';
        }
        return '$v';
      }

      if (raw is List) return [for (final v in raw) id(v)];
      return _many(c) ? [id(raw)] : id(raw);
    }
    if (c is ColumnDateTime && !c.array) return Cells.moment(raw);
    if (Cells.isFile(c)) {
      return raw is List ? [for (final v in raw) '$v'] : '$raw';
    }
    return raw;
  }

  _Kind _kind(DBColumn c) => _kindOf(c, widget.row?.data[c.key]);

  bool _locked(DBColumn c) =>
      _kind(c) == _Kind.desktop || !TablesRepo.canEditColumn(_t, c);

  static bool _same(Object? a, Object? b) {
    if (a is List && b is List) return listEquals(a, b);
    if (a is DateTime && b is DateTime) return a.isAtSameMomentAs(b);
    return a == b;
  }

  bool get _dirty {
    _readText();
    return _columns.any((c) => !_same(_now[c.key], _was[c.key]));
  }

  /// Takes what was typed into the stored shape. A number that does not
  /// read as one is kept as its text, for the check before saving to name.
  void _readText() {
    for (final c in _columns) {
      final field = _text[c.key];
      if (field == null) continue;
      if (field.text == _typed[c.key]) {
        final was = _was[c.key];
        _now[c.key] = was is List ? [...was] : was;
        continue;
      }
      final typed = field.text.trim();
      final kind = _kind(c);
      if (typed.isEmpty) {
        // Cleared text is stored as empty where it had a value, as on the
        // desktop; a field never filled stays unset.
        final textual = kind == _Kind.text || kind == _Kind.longText;
        _now[c.key] = textual && _was[c.key] != null ? '' : null;
        continue;
      }
      _now[c.key] = switch (kind) {
        _Kind.whole => switch (Cells.number(typed)) {
          final n? when n == n.truncateToDouble() && n.isFinite => n.toInt(),
          _ => typed,
        },
        _Kind.decimal => Cells.number(typed) ?? typed,
        _Kind.money =>
          Cells.minor(typed, (c as ColumnCurrency).minorUnitsPerMajor) ?? typed,
        _ => field.text,
      };
    }
  }

  /// The first thing wrong with the form, in words, or null.
  String? _problem(S s) {
    if (_adding) {
      // A column that must be given but cannot be given here would only
      // come back as a refusal from the server.
      for (final c in _t.columns) {
        if (!c.required || c.defaultValue != null) continue;
        if (c.status != ColumnStatus.available) continue;
        if (!_columns.contains(c) || _locked(c)) {
          return s.needsDesktop(c.label ?? c.key);
        }
      }
    }
    for (final c in _columns) {
      if (_locked(c)) continue;
      final name = c.label ?? c.key;
      final v = _now[c.key];
      final kind = _kind(c);
      final empty =
          v == null ||
          (v is String && v.trim().isEmpty) ||
          (v is List && v.isEmpty);
      if (c.required && empty) return s.fieldNeeded(name);
      if (empty) continue;
      final numeric =
          kind == _Kind.whole || kind == _Kind.decimal || kind == _Kind.money;
      if (numeric && v is! num) return s.fieldNotNumber(name);
      if (c is ColumnInteger && v is num) {
        final min = c.min, max = c.max;
        if ((min != null && v < min) || (max != null && v > max)) {
          return s.fieldRange(name, '${min ?? '−∞'}', '${max ?? '∞'}');
        }
      }
    }
    return null;
  }

  Object? _wire(Object? v) => v is DateTime ? v.toIso8601String() : v;

  Future<void> _save() async {
    final s = S.of(context);
    FocusManager.instance.primaryFocus?.unfocus();
    _readText();
    final problem = _problem(s);
    if (problem != null) return deckToast(context, problem);

    final data = <String, dynamic>{};
    for (final c in _columns) {
      if (_locked(c)) continue;
      final v = _now[c.key];
      if (_adding) {
        if (v != null && !(v is List && v.isEmpty)) data[c.key] = _wire(v);
      } else if (!_same(v, _was[c.key])) {
        data[c.key] = _wire(v);
      }
    }
    if (!_adding && data.isEmpty) {
      _sweep(_fileIds(_was));
      _done = true;
      return Navigator.of(context).pop();
    }

    setState(() => _saving = true);
    try {
      final row = _adding
          ? await TablesRepo.create(_t, data)
          : await TablesRepo.update(_t, widget.row!.$id, data);
      _sweep(_fileIds(_now), saved: true);
      if (!mounted) return;
      deckToast(context, s.saved);
      _done = true;
      Navigator.of(context).pop(row);
    } catch (e) {
      debugPrint('[RowForm] $e');
      if (!mounted) return;
      setState(() => _saving = false);
      deckToast(context, s.couldNotSave);
    }
  }

  void _set(DBColumn c, Object? v) => setState(() => _now[c.key] = v);

  Future<void> _choose(DBColumn c) async {
    final s = S.of(context);
    final picked = await _pickFrom<Object>(
      context,
      title: c.label ?? c.key,
      options: Cells.choices(c),
      current: _now[c.key],
      clear: c.required ? null : s.clear,
    );
    if (picked == null) return;
    _set(c, picked == _cleared ? null : picked);
  }

  Future<void> _moment(ColumnDateTime c) async {
    final s = S.of(context);
    final had = _now[c.key] as DateTime?;
    final today = DateTime.now();
    var day = had ?? DateTime(today.year, today.month, today.day, 9);
    if (c.mode != DateTimeMode.time) {
      final picked = await pickDay(
        context,
        title: c.label ?? c.key,
        initial: day,
        first: DateTime(1900),
        last: DateTime(2100, 12, 31),
      );
      if (picked == null || !mounted) return;
      day = DateTime(
        picked.year,
        picked.month,
        picked.day,
        day.hour,
        day.minute,
      );
      if (c.mode == DateTimeMode.date) {
        return _set(c, DateTime(picked.year, picked.month, picked.day));
      }
    }
    final time = await _pickTime(context, s.time, day.hour, day.minute);
    if (time == null) {
      if (c.mode == DateTimeMode.datetime) _set(c, day);
      return;
    }
    _set(c, DateTime(day.year, day.month, day.day, time.$1, time.$2));
  }

  Future<void> _link(DBColumn c, DBTable related, {required bool many}) async {
    final current = many
        ? [...(_now[c.key] as List? ?? const [])].cast<String>()
        : [if (_now[c.key] case final String id) id];
    final picked = await Navigator.of(context).push<List<aw.Row>>(
      deckRoute(
        fullscreenDialog: true,
        builder: (_) => _RowPicker(
          table: related,
          many: many,
          chosen: current.toSet(),
          known: _linked,
          clearable: !c.required,
        ),
      ),
    );
    if (picked == null) return;
    for (final r in picked) {
      _linked[r.$id] = {...r.data, r'$id': r.$id};
    }
    final ids = [for (final r in picked) r.$id];
    _set(c, many ? ids : (ids.isEmpty ? null : ids.first));
  }

  Future<void> _addFile(DBColumn c) async {
    final file = await pickAndUpload(context, folder: c.bucket);
    if (file == null) return;
    _sent.add(file.$id);
    if (!mounted) return _sweep(const {});
    if (c.array) {
      _set(c, [...(_now[c.key] as List? ?? const []), file.$id]);
    } else {
      _set(c, file.$id);
    }
  }

  /// The ids of the files the form holds, as it stands or as it opened.
  Set<String> _fileIds(Map<String, Object?> values) => {
    for (final c in _columns)
      if (Cells.isFile(c))
        if (values[c.key] case final List list)
          ...list.map((e) => '$e')
        else if (values[c.key] case final String id)
          id,
  };

  /// Clears away files that ended up on no record: those sent from here
  /// and not kept, and, after a save, those taken off the record. [kept]
  /// is what the record holds now.
  void _sweep(Set<String> kept, {bool saved = false}) {
    final drop = {
      ..._sent.difference(kept),
      if (saved) ..._fileIds(_was).difference(kept),
    };
    _sent.clear();
    for (final id in drop) {
      FilesRepo.remove(id);
    }
  }

  String _linkName(DBTable related, String id) {
    final data = _linked[id];
    return data == null ? id : Cells.title(related, data, id);
  }

  Widget _input(DBColumn c) {
    final d = Deck.of(context);
    final s = S.of(context);
    final kind = _kind(c);
    final locked = _locked(c);
    final value = _now[c.key];

    if (locked) {
      final shown = Cells.text(
        c,
        widget.row?.data[c.key],
        yes: s.yes,
        no: s.no,
      );
      return _Box(
        child: Row(
          children: [
            Expanded(
              child: Text(
                shown.isEmpty ? '—' : shown,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: DeckText.body(d).copyWith(color: d.muted),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Iconsax.lock_1_outline, size: 16, color: d.muted),
          ],
        ),
      );
    }

    switch (kind) {
      case _Kind.text || _Kind.longText || _Kind.whole || _Kind.decimal:
        final long = kind == _Kind.longText;
        final size = switch (c) {
          ColumnString(:final size) => size,
          ColumnVarchar(:final size) => size,
          _ => null,
        };
        return _Box(
          padded: false,
          child: DeckField(
            controller: _text[c.key],
            hint: c.description,
            minLines: long ? 3 : null,
            maxLines: long ? 8 : 1,
            maxLength: size,
            autocorrect: long,
            keyboardType: switch (kind) {
              _Kind.whole => const TextInputType.numberWithOptions(
                signed: true,
              ),
              _Kind.decimal => const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              _ when c is ColumnEmail => TextInputType.emailAddress,
              _ when c is ColumnPhone => TextInputType.phone,
              _ when long => TextInputType.multiline,
              _ => TextInputType.text,
            },
          ),
        );
      case _Kind.money:
        final cur = c as ColumnCurrency;
        return _Box(
          padded: false,
          child: Row(
            children: [
              Text(cur.sign, style: DeckText.body(d).copyWith(color: d.muted)),
              const SizedBox(width: 8),
              Expanded(
                child: DeckField(
                  controller: _text[c.key],
                  hint: '0',
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                ),
              ),
            ],
          ),
        );
      case _Kind.tick:
        return _Box(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value == null ? s.notSet : (value == true ? s.yes : s.no),
                  style: DeckText.body(
                    d,
                  ).copyWith(color: value == null ? d.muted : d.ink),
                ),
              ),
              DeckSwitch(value: value == true, onChanged: (v) => _set(c, v)),
            ],
          ),
        );
      case _Kind.choice:
        return _Box(
          onTap: () => _choose(c),
          child: _Picked(
            text: value == null ? null : Cells.choiceLabel(c, value),
            hint: s.choose,
          ),
        );
      case _Kind.moment:
        final at = c as ColumnDateTime;
        return _Box(
          onTap: () => _moment(at),
          onClear: value == null || c.required ? null : () => _set(c, null),
          child: _Picked(
            text: value == null ? null : Cells.date(at, value),
            hint: at.mode == DateTimeMode.time ? s.time : s.date,
            icon: Iconsax.calendar_1_outline,
          ),
        );
      case _Kind.link:
        final rel = c as ColumnRelationship;
        final related = Cells.table(rel.relatedTable)!;
        final many = _many(rel);
        final ids = many
            ? (value as List? ?? const []).cast<String>()
            : [?(value as String?)];
        return _Box(
          onTap: () => _link(c, related, many: many),
          child: _Picked(
            text: ids.isEmpty
                ? null
                : ids.map((id) => _linkName(related, id)).join(', '),
            hint: s.chooseRecord,
            icon: Iconsax.link_2_outline,
          ),
        );
      case _Kind.rowOf:
        final related = Cells.table(c.rowOf!)!;
        final id = value as String?;
        return _Box(
          onTap: () => _link(c, related, many: false),
          child: id == null || _linked.containsKey(id)
              ? _Picked(
                  text: id == null ? null : _linkName(related, id),
                  hint: s.chooseRecord,
                  icon: Iconsax.link_2_outline,
                )
              : FutureBuilder<String>(
                  future: TablesRepo.nameOf(related, id),
                  builder: (_, snap) => _Picked(
                    text: snap.data ?? '…',
                    hint: s.chooseRecord,
                    icon: Iconsax.link_2_outline,
                  ),
                ),
        );
      case _Kind.files:
        final ids = value is List
            ? value.cast<String>()
            : [?(value as String?)];
        final full = !c.array && ids.isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final id in ids)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FileChip(
                  key: ValueKey(id),
                  id: id,
                  onRemove: () =>
                      _set(c, c.array ? ([...ids]..remove(id)) : null),
                ),
              ),
            if (!full)
              _Box(
                onTap: () => _addFile(c),
                child: _Picked(
                  hint: s.addFile,
                  icon: Iconsax.paperclip_2_outline,
                ),
              ),
          ],
        );
      case _Kind.desktop:
        return const SizedBox();
    }
  }

  Future<void> _leave() async {
    if (!_dirty) {
      _sweep(_fileIds(_was));
      setState(() => _done = true);
      return Navigator.of(context).pop();
    }
    final s = S.of(context);
    final go = await deckConfirm(
      context,
      title: s.discardTitle,
      message: s.discardAsk,
      action: s.discard,
    );
    if (!go || !mounted) return;
    _sweep(_fileIds(_was));
    setState(() => _done = true);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return PopScope(
      canPop: _done,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_saving) _leave();
      },
      child: DeckPage(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              DeckHead(close: true, title: _adding ? s.newIn(_t.name) : s.edit),
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                  children: [
                    for (final c in _columns)
                      // What cannot be filled in here has nothing to show
                      // on a record that does not exist yet.
                      if (!(_adding && _locked(c)))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  bottom: 7,
                                ),
                                child: Text.rich(
                                  TextSpan(
                                    text: c.label ?? c.key,
                                    children: [
                                      if (c.required && !_locked(c))
                                        TextSpan(
                                          text: '  *',
                                          style: TextStyle(color: d.warm),
                                        ),
                                    ],
                                  ),
                                  style: DeckText.small(d).copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: d.ink.withValues(alpha: .72),
                                  ),
                                ),
                              ),
                              _input(c),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomBar: Container(
          color: d.ground,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: DeckButton(
              label: s.save,
              busy: _saving,
              onPressed: _saving ? null : _save,
            ),
          ),
        ),
      ),
    );
  }
}

/// The soft box every input sits in.
class _Box extends StatelessWidget {
  const _Box({
    required this.child,
    this.onTap,
    this.onClear,
    this.padded = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final box = Container(
      constraints: const BoxConstraints(minHeight: 50),
      alignment: Alignment.centerLeft,
      padding: padded
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(16),
      ),
      child: onClear == null
          ? child
          : Row(
              children: [
                Expanded(child: child),
                Tap(
                  onTap: onClear!,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: MarkIcon(Mark.cross, color: d.muted, size: 13),
                  ),
                ),
              ],
            ),
    );
    return onTap == null ? box : Tap(onTap: onTap!, child: box);
  }
}

/// What has been chosen, or a hint that something can be.
class _Picked extends StatelessWidget {
  const _Picked({this.text, required this.hint, this.icon});

  final String? text;
  final String hint;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            text ?? hint,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: DeckText.body(
              d,
            ).copyWith(color: text == null ? d.muted : d.ink),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon ?? Iconsax.arrow_down_1_outline, size: 17, color: d.muted),
      ],
    );
  }
}

const _cleared = Object();

/// A sheet of choices. Gives back the stored value, [_cleared] where the
/// person took the choice away, or null where they backed out.
Future<Object?> _pickFrom<T extends Object>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required Object? current,
  String? clear,
}) {
  return deckSheet<Object>(
    context,
    title: title,
    (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (stored, label) in options)
          SheetOption(
            title: label,
            selected: '$stored' == '$current',
            onTap: () => Navigator.pop(context, stored),
          ),
        if (clear != null && current != null)
          SheetOption(
            title: clear,
            onTap: () => Navigator.pop(context, _cleared),
          ),
      ],
    ),
  );
}

/// Hours and minutes, typed.
Future<(int, int)?> _pickTime(
  BuildContext context,
  String title,
  int hour,
  int minute,
) {
  final d = Deck.of(context);
  final s = S.of(context);
  final h = TextEditingController(text: hour.toString().padLeft(2, '0'));
  final m = TextEditingController(text: minute.toString().padLeft(2, '0'));
  Widget part(TextEditingController c) => Container(
    width: 84,
    height: 64,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: d.sunk,
      borderRadius: BorderRadius.circular(16),
    ),
    child: DeckField(
      controller: c,
      keyboardType: TextInputType.number,
      maxLength: 2,
      textAlign: TextAlign.center,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: const TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w600,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ),
  );
  return deckSheet<(int, int)>(
    context,
    title: title,
    (context) => Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          part(h),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(':', style: DeckText.title(d)),
          ),
          part(m),
        ],
      ),
    ),
    footer: (context) => DeckButton(
      label: s.done,
      onPressed: () {
        final hh = (int.tryParse(h.text) ?? 0).clamp(0, 23);
        final mm = (int.tryParse(m.text) ?? 0).clamp(0, 59);
        Navigator.pop(context, (hh, mm));
      },
    ),
  );
}

/// Chooses one record of [table] with the form's own picker, for a
/// page that asks about a record rather than filling one in. Null when
/// the person backed out.
Future<aw.Row?> pickRow(
  BuildContext context,
  DBTable table, {
  String? chosen,
}) async {
  final picked = await Navigator.of(context).push<List<aw.Row>>(
    deckRoute(
      fullscreenDialog: true,
      builder: (_) => _RowPicker(
        table: table,
        many: false,
        chosen: {?chosen},
        known: const {},
        clearable: false,
      ),
    ),
  );
  return picked?.firstOrNull;
}

/// Choosing records of a table to link to, with search.
class _RowPicker extends StatefulWidget {
  const _RowPicker({
    required this.table,
    required this.many,
    required this.chosen,
    required this.known,
    required this.clearable,
  });

  final DBTable table;
  final bool many;
  final Set<String> chosen;
  final Map<String, Map<String, dynamic>> known;
  final bool clearable;

  @override
  State<_RowPicker> createState() => _RowPickerState();
}

class _RowPickerState extends State<_RowPicker> {
  late final Map<String, aw.Row?> _chosen = {
    for (final id in widget.chosen) id: null,
  };
  List<aw.Row>? _rows;
  bool _busy = false;
  int _ask = 0;

  @override
  void initState() {
    super.initState();
    _find('');
  }

  Future<void> _find(String text) async {
    final mine = ++_ask;
    setState(() => _busy = true);
    try {
      final rows = await TablesRepo.pick(widget.table, text);
      if (!mounted || mine != _ask) return;
      setState(() {
        _rows = rows;
        _busy = false;
      });
    } catch (_) {
      if (!mounted || mine != _ask) return;
      setState(() {
        _rows ??= const [];
        _busy = false;
      });
    }
  }

  /// The chosen records, each as a row: those not on screen are rebuilt
  /// from what the form already knew of them.
  List<aw.Row> _result() => [
    for (final e in _chosen.entries)
      e.value ??
          aw.Row(
            $id: e.key,
            $sequence: '',
            $tableId: widget.table.$id,
            $databaseId: Core.instance.db,
            $createdAt: '',
            $updatedAt: '',
            $permissions: const [],
            data: widget.known[e.key] ?? {r'$id': e.key},
          ),
  ];

  void _tap(aw.Row row) {
    if (!widget.many) return Navigator.of(context).pop([row]);
    setState(() {
      if (_chosen.containsKey(row.$id)) {
        _chosen.remove(row.$id);
      } else {
        _chosen[row.$id] = row;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final rows = _rows;
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(close: true, title: widget.table.name),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: DeckSearch(
                hint: s.searchRecords,
                busy: _busy,
                onChanged: (v) => _find(v),
              ),
            ),
            Expanded(
              child: rows == null
                  ? const BonePage(
                      padding: EdgeInsets.fromLTRB(20, 6, 20, 0),
                      child: BoneRows(count: 8, leading: false),
                    )
                  : rows.isEmpty
                  ? DeckEmpty(
                      icon: Iconsax.search_normal_1_outline,
                      title: s.noMatches,
                      top: 56,
                    )
                  : ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                      children: [
                        for (final row in rows)
                          DeckRow(
                            title: Cells.title(widget.table, row.data, row.$id),
                            trailing: _chosen.containsKey(row.$id)
                                ? MarkIcon(Mark.check, color: d.accent)
                                : null,
                            onTap: () => _tap(row),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      bottomBar: widget.many || (widget.clearable && _chosen.isNotEmpty)
          ? Container(
              color: d.ground,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                child: widget.many
                    ? DeckButton(
                        label: '${s.done} · ${s.selected(_chosen.length)}',
                        onPressed: () => Navigator.of(context).pop(_result()),
                      )
                    : DeckButton(
                        label: s.clear,
                        kind: DeckButtonKind.quiet,
                        onPressed: () => Navigator.of(context).pop(<aw.Row>[]),
                      ),
              ),
            )
          : null,
    );
  }
}

/// One column's input on its own, for a page that has a form of its own
/// and still has to ask for a column it knows nothing about. It holds
/// the same boxes and pickers as the record form, and hands back the
/// value in the shape it is stored in: a link as an id (a list of ids
/// where the column takes several), money as whole minor units, a
/// moment as it reads on the wall. A number that does not read as one
/// comes back as its text.
class ColumnInput extends StatefulWidget {
  const ColumnInput({
    super.key,
    required this.table,
    required this.column,
    required this.value,
    required this.onChanged,
    this.known = const {},
  });

  final DBTable table;
  final DBColumn column;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  /// Linked records already read, by id, for showing their names.
  final Map<String, Map<String, dynamic>> known;

  /// Whether the phone can fill [c] in for this person: it has an input
  /// for that kind of value, and their role may change the column.
  static bool can(DBTable t, DBColumn c) =>
      !const {_Kind.desktop, _Kind.files}.contains(_kindOf(c, null)) &&
      TablesRepo.canEditColumn(t, c);

  /// A value as read from a record, in the shape this input holds.
  static Object? stored(DBColumn c, Object? raw) {
    if (raw == null) return null;
    if (c is ColumnRelationship) {
      String id(Object? v) => v is Map
          ? '${v[r'$id']}'
          : v is aw.Row
          ? v.$id
          : '$v';
      if (raw is List) return [for (final v in raw) id(v)];
      return _RowFormState._many(c) ? [id(raw)] : id(raw);
    }
    if (c is ColumnDateTime && !c.array) return Cells.moment(raw);
    return raw;
  }

  /// What a new record starts with in [c].
  static Object? initial(DBColumn c) {
    final value = stored(c, c.defaultValue);
    // A tick that must be given starts as No, which is what the switch
    // shows.
    if (value == null && c.required && _kindOf(c, null) == _Kind.tick) {
      return false;
    }
    return value;
  }

  @override
  State<ColumnInput> createState() => _ColumnInputState();
}

class _ColumnInputState extends State<ColumnInput> {
  TextEditingController? _text;
  late final _linked = <String, Map<String, dynamic>>{...widget.known};

  DBColumn get _c => widget.column;
  late final _Kind _kind = _kindOf(_c, widget.value);

  bool get _typed => const {
    _Kind.text,
    _Kind.longText,
    _Kind.whole,
    _Kind.decimal,
    _Kind.money,
  }.contains(_kind);

  @override
  void initState() {
    super.initState();
    if (!_typed) return;
    final value = widget.value;
    _text = TextEditingController(
      text: _kind == _Kind.money && value is num
          ? Cells.major(value, (_c as ColumnCurrency).minorUnitsPerMajor)
          : (value == null ? '' : '$value'),
    );
  }

  @override
  void dispose() {
    _text?.dispose();
    super.dispose();
  }

  void _read(String text) {
    final typed = text.trim();
    if (typed.isEmpty) return widget.onChanged(null);
    widget.onChanged(switch (_kind) {
      _Kind.whole => switch (Cells.number(typed)) {
        final n? when n == n.truncateToDouble() && n.isFinite => n.toInt(),
        _ => typed,
      },
      _Kind.decimal => Cells.number(typed) ?? typed,
      _Kind.money =>
        Cells.minor(typed, (_c as ColumnCurrency).minorUnitsPerMajor) ?? typed,
      _ => text,
    });
  }

  Future<void> _choose() async {
    final picked = await _pickFrom<Object>(
      context,
      title: _c.label ?? _c.key,
      options: Cells.choices(_c),
      current: widget.value,
      clear: _c.required ? null : S.of(context).clear,
    );
    if (picked == null) return;
    widget.onChanged(picked == _cleared ? null : picked);
  }

  Future<void> _moment(ColumnDateTime c) async {
    final s = S.of(context);
    final had = widget.value as DateTime?;
    final today = DateTime.now();
    var day = had ?? DateTime(today.year, today.month, today.day, 9);
    if (c.mode != DateTimeMode.time) {
      final picked = await pickDay(
        context,
        title: c.label ?? c.key,
        initial: day,
        first: DateTime(1900),
        last: DateTime(2100, 12, 31),
      );
      if (picked == null || !mounted) return;
      day = DateTime(
        picked.year,
        picked.month,
        picked.day,
        day.hour,
        day.minute,
      );
      if (c.mode == DateTimeMode.date) {
        return widget.onChanged(
          DateTime(picked.year, picked.month, picked.day),
        );
      }
    }
    final time = await _pickTime(context, s.time, day.hour, day.minute);
    if (time == null) {
      if (c.mode == DateTimeMode.datetime) widget.onChanged(day);
      return;
    }
    widget.onChanged(DateTime(day.year, day.month, day.day, time.$1, time.$2));
  }

  Future<void> _link(DBTable related, {required bool many}) async {
    final value = widget.value;
    final current = many
        ? [...(value as List? ?? const [])].cast<String>()
        : [if (value case final String id) id];
    final picked = await Navigator.of(context).push<List<aw.Row>>(
      deckRoute(
        fullscreenDialog: true,
        builder: (_) => _RowPicker(
          table: related,
          many: many,
          chosen: current.toSet(),
          known: _linked,
          clearable: !_c.required,
        ),
      ),
    );
    if (picked == null) return;
    for (final r in picked) {
      _linked[r.$id] = {...r.data, r'$id': r.$id};
    }
    final ids = [for (final r in picked) r.$id];
    widget.onChanged(many ? ids : (ids.isEmpty ? null : ids.first));
  }

  String _name(DBTable related, String id) {
    final data = _linked[id];
    return data == null ? id : Cells.title(related, data, id);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final c = _c;
    final value = widget.value;
    switch (_kind) {
      case _Kind.text || _Kind.longText || _Kind.whole || _Kind.decimal:
        final long = _kind == _Kind.longText;
        return _Box(
          padded: false,
          child: DeckField(
            controller: _text,
            hint: c.description,
            minLines: long ? 3 : null,
            maxLines: long ? 8 : 1,
            maxLength: switch (c) {
              ColumnString(:final size) => size,
              ColumnVarchar(:final size) => size,
              _ => null,
            },
            autocorrect: long,
            onChanged: _read,
            keyboardType: switch (_kind) {
              _Kind.whole => const TextInputType.numberWithOptions(
                signed: true,
              ),
              _Kind.decimal => const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              _ when c is ColumnEmail => TextInputType.emailAddress,
              _ when c is ColumnPhone => TextInputType.phone,
              _ when long => TextInputType.multiline,
              _ => TextInputType.text,
            },
          ),
        );
      case _Kind.money:
        return _Box(
          padded: false,
          child: Row(
            children: [
              Text(
                (c as ColumnCurrency).sign,
                style: DeckText.body(d).copyWith(color: d.muted),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DeckField(
                  controller: _text,
                  hint: '0',
                  onChanged: _read,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                ),
              ),
            ],
          ),
        );
      case _Kind.tick:
        return _Box(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value == null ? s.notSet : (value == true ? s.yes : s.no),
                  style: DeckText.body(
                    d,
                  ).copyWith(color: value == null ? d.muted : d.ink),
                ),
              ),
              DeckSwitch(value: value == true, onChanged: widget.onChanged),
            ],
          ),
        );
      case _Kind.choice:
        return _Box(
          onTap: _choose,
          child: _Picked(
            text: value == null ? null : Cells.choiceLabel(c, value),
            hint: s.choose,
          ),
        );
      case _Kind.moment:
        final at = c as ColumnDateTime;
        return _Box(
          onTap: () => _moment(at),
          onClear: value == null || c.required
              ? null
              : () => widget.onChanged(null),
          child: _Picked(
            text: value == null ? null : Cells.date(at, value),
            hint: at.mode == DateTimeMode.time ? s.time : s.date,
            icon: Iconsax.calendar_1_outline,
          ),
        );
      case _Kind.link:
        final rel = c as ColumnRelationship;
        final related = Cells.table(rel.relatedTable)!;
        final many = _RowFormState._many(rel);
        final ids = many
            ? (value as List? ?? const []).cast<String>()
            : [?(value as String?)];
        return _Box(
          onTap: () => _link(related, many: many),
          child: _Picked(
            text: ids.isEmpty
                ? null
                : ids.map((id) => _name(related, id)).join(', '),
            hint: s.chooseRecord,
            icon: Iconsax.link_2_outline,
          ),
        );
      case _Kind.rowOf:
        final related = Cells.table(c.rowOf!)!;
        final id = value as String?;
        return _Box(
          onTap: () => _link(related, many: false),
          child: id == null || _linked.containsKey(id)
              ? _Picked(
                  text: id == null ? null : _name(related, id),
                  hint: s.chooseRecord,
                  icon: Iconsax.link_2_outline,
                )
              : FutureBuilder<String>(
                  future: TablesRepo.nameOf(related, id),
                  builder: (_, snap) => _Picked(
                    text: snap.data ?? '…',
                    hint: s.chooseRecord,
                    icon: Iconsax.link_2_outline,
                  ),
                ),
        );
      case _Kind.files || _Kind.desktop:
        return const SizedBox();
    }
  }
}
