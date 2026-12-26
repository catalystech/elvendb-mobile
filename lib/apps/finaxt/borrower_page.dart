// Adding a borrower on the phone: a person or a company, with their
// picture or sign at the head of the page, what is known of them, and
// the account loans to them will go to. It gives the new account back
// to whoever asked, ready to be lent to.
import 'dart:async';

import 'package:elvendb/apps/finaxt/borrower.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/loan_form_sheets.dart';
import 'package:elvendb/apps/finaxt/loan_sheets.dart' show fxRed;
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/shared/employee_photos.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/row_form.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Opens the page on a new borrower. Gives their account, or null when
/// the person backed out.
Future<LoanParty?> openNewBorrower(
  BuildContext context, {
  BorrowerDesk desk = const BorrowerDesk(),
}) => Navigator.of(context).push<LoanParty>(
  deckRoute(fullscreenDialog: true, builder: (_) => BorrowerPage(desk: desk)),
);

/// Opens the page on one more account for [holder], who is on the
/// books already: only the account is asked for. Gives the new account,
/// or null when the person backed out.
Future<LoanParty?> openNewAccount(
  BuildContext context,
  Holder holder, {
  BorrowerDesk desk = const BorrowerDesk(),
}) => Navigator.of(context).push<LoanParty>(
  deckRoute(
    fullscreenDialog: true,
    builder: (_) => BorrowerPage(desk: desk, holder: holder),
  ),
);

class BorrowerPage extends StatefulWidget {
  const BorrowerPage({
    super.key,
    this.desk = const BorrowerDesk(),
    this.personOnly = false,
    this.holder,
  });

  final BorrowerDesk desk;

  /// A person with no account: someone to stand for a company.
  final bool personOnly;

  /// Someone on the books already, for whom an account is added: they
  /// are not asked for again, and never written twice.
  final Holder? holder;

  @override
  State<BorrowerPage> createState() => _BorrowerPageState();
}

class _BorrowerPageState extends State<BorrowerPage> {
  BorrowerSpec? _spec;
  bool _failed = false;
  final _d = BorrowerDraft();
  late final BorrowerAttempt _attempt = switch (widget.holder) {
    final holder? =>
      BorrowerAttempt(holder.id)
        ..holderSent = true
        ..holderSaved = true,
    null => BorrowerAttempt(widget.desk.newId()),
  };

  /// What is typed, where the cursor is, and where each field is on
  /// the page, by the record's part and the column.
  final _text = <String, TextEditingController>{};
  final _focus = <String, FocusNode>{};
  final _at = <String, GlobalKey>{};
  final _faults = <String, BorrowerFault>{};

  /// Linked records already read, for the inputs that show their names.
  final _known = <String, Map<String, dynamic>>{};

  /// The picture as chosen, shown before it is fetched back.
  Uint8List? _photo;
  ElvenFile? _photoFile;
  bool _uploading = false;

  LoanParty? _owner;

  /// The rest of what can be said of the holder is laid open.
  bool _more = false;

  /// The account has been given a name of its own; until then it takes
  /// its holder's.
  bool _named = false;
  bool _touched = false;
  bool _sending = false;
  bool _done = false;

  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final c in _text.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _load() {
    try {
      var spec = widget.desk.spec();
      if (widget.personOnly) spec = spec.personOnly;
      _d.company = spec.person == null;
      if (widget.holder case final holder?) {
        _d
          ..company = holder.company
          ..named = holder.name
          ..photo = holder.company ? null : holder.face;
      }
      for (final (part, values) in [
        (spec.person, _d.person),
        (spec.firm, _d.firm),
        (spec.account, _d.account),
      ]) {
        if (part == null) continue;
        for (final ask in part.asks) {
          if (ask.kind == AskKind.other || ask.kind == AskKind.choice) {
            values[ask.key] = ColumnInput.initial(ask.column);
          }
        }
        for (final c in part.extras) {
          values[c.key] = ColumnInput.initial(c);
        }
      }
      setState(() {
        _spec = spec;
        _failed = false;
      });
    } catch (_) {
      setState(() => _failed = true);
    }
  }

  // ── what is typed ──────────────────────────────────────────────

  /// The holder's record may be with the server: it is not changed any
  /// more from here.
  bool get _held => _attempt.holderSent;

  PartSpec? get _part => _d.company ? _spec?.firm : _spec?.person;
  Map<String, Object?> get _values => _d.company ? _d.firm : _d.person;
  String get _side => _d.company ? 'firm' : 'person';

  TextEditingController _field(String id, [Object? value]) => _text.putIfAbsent(
    id,
    () => TextEditingController(text: value is String ? value : ''),
  );
  FocusNode _node(String id) =>
      _focus.putIfAbsent(id, () => FocusNode()..addListener(_redraw));
  GlobalKey _key(String id) => _at.putIfAbsent(id, GlobalKey.new);

  void _redraw() {
    if (mounted) setState(() {});
  }

  void _set(String part, Map<String, Object?> values, String key, Object? v) {
    setState(() {
      values[key] = v;
      _touched = true;
      _faults.remove('$part/$key');
    });
    if (part != 'account') _follow();
  }

  /// An account not named by hand is called what its holder is.
  void _follow() {
    final spec = _spec;
    final name = spec?.account?.ask('name');
    if (spec == null || name == null || _named) return;
    final holder = BorrowerRules.holder(spec, _d);
    _d.account[name.key] = holder;
    _field('account/${name.key}').text = holder;
  }

  void _kind(bool company) {
    if (_held || company == _d.company) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _d.company = company;
      _d.type = null;
      _faults.clear();
    });
    _follow();
  }

  // ── the picture ────────────────────────────────────────────────

  Future<void> _choosePhoto() async {
    final spec = _spec;
    final column = spec?.avatar;
    if (column == null || _uploading || _held || _sending) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final s = S.of(context);
    final from = await deckSheet<String>(
      context,
      title: s.finPhoto,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetOption(
            icon: Iconsax.camera_outline,
            title: s.takePhoto,
            onTap: () => Navigator.pop(context, 'camera'),
          ),
          SheetOption(
            icon: Iconsax.gallery_outline,
            title: s.photoLibrary,
            onTap: () => Navigator.pop(context, 'library'),
          ),
          if (_d.photo != null)
            SheetOption(
              icon: Iconsax.trash_outline,
              title: s.finRemovePhoto,
              danger: true,
              onTap: () => Navigator.pop(context, 'remove'),
            ),
        ],
      ),
    );
    if (from == null || !mounted) return;
    if (from == 'remove') {
      final old = _photoFile;
      setState(() {
        _photo = null;
        _photoFile = null;
        _d.photo = null;
      });
      if (old != null) unawaited(widget.desk.discard(old));
      return;
    }
    Uint8List bytes;
    String name;
    try {
      if (kDemo) {
        bytes = await DemoFinaxt.portrait();
        name = 'Photo 2026-12-23.jpg';
      } else {
        final shot = await ImagePicker().pickImage(
          source: from == 'camera' ? ImageSource.camera : ImageSource.gallery,
          // A face on a disc needs no more than this.
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 86,
        );
        if (shot == null) return;
        bytes = await shot.readAsBytes();
        name = shot.name;
      }
    } catch (_) {
      if (mounted) deckToast(context, s.errorMsg);
      return;
    }
    if (!mounted) return;
    final old = _photoFile;
    setState(() {
      _photo = bytes;
      _uploading = true;
    });
    try {
      final file = await widget.desk.upload(column, bytes: bytes, name: name);
      EmployeePhotos.keep(file.$id, bytes);
      if (!mounted) return unawaited(widget.desk.discard(file));
      setState(() {
        _photoFile = file;
        _d.photo = file.$id;
        _uploading = false;
        _touched = true;
        _faults.remove('person/${BorrowerRules.photoField}');
      });
      if (old != null) unawaited(widget.desk.discard(old));
    } catch (_) {
      if (!mounted) return;
      // What was there before stands.
      setState(() {
        _uploading = false;
        if (old == null) _photo = null;
      });
      deckToast(context, s.uploadFailed);
    }
  }

  // ── the company's person ───────────────────────────────────────

  Future<void> _chooseOwner() async {
    if (_held || _sending) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final s = S.of(context);
    final desk = widget.desk;
    final picked = await pickAmong(
      context,
      title: s.finOwner,
      hint: s.finSearchPeople,
      find: desk.people,
      chosen: _d.owner,
      add: _spec?.person == null
          ? null
          : PartyAdd(
              title: s.finNewPerson,
              sub: s.finNewPersonSub,
              open: (context) => Navigator.of(context).push<LoanParty>(
                deckRoute(
                  fullscreenDialog: true,
                  builder: (_) => BorrowerPage(desk: desk, personOnly: true),
                ),
              ),
            ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _owner = picked;
      _d.owner = picked.id;
      _touched = true;
      _faults.remove('firm/${BorrowerRules.ownerField}');
    });
  }

  // ── saving ─────────────────────────────────────────────────────

  Future<void> _save() async {
    final spec = _spec;
    if (spec == null || _sending || _uploading) return;
    final s = S.of(context);
    FocusManager.instance.primaryFocus?.unfocus();
    final faults = BorrowerRules.faults(spec, _d);
    if (faults.isNotEmpty) {
      HapticFeedback.lightImpact();
      String id((String, String, BorrowerFault) f) =>
          '${f.$1 == 'account' ? 'account' : _side}/${f.$2}';
      final part = _part;
      setState(() {
        _faults
          ..clear()
          ..addEntries([for (final f in faults) MapEntry(id(f), f.$3)]);
        // A fault under More details is brought out with them.
        if (part != null &&
            faults.any(
              (f) =>
                  f.$1 == 'holder' &&
                  part.asks.any((a) => a.key == f.$2 && !_leads(a)),
            )) {
          _more = true;
        }
      });
      // The first of them is brought into view.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final first = _at[id(faults.first)]?.currentContext;
        if (first == null || !mounted) return;
        // Only if it is out of sight: a page that moves for nothing
        // loses the person their place.
        final box = first.findRenderObject();
        final port = Scrollable.maybeOf(first)?.context.findRenderObject();
        if (box is! RenderBox || port is! RenderBox) return;
        final top = box.localToGlobal(Offset.zero, ancestor: port).dy;
        if (top >= 0 && top + box.size.height <= port.size.height) return;
        Scrollable.ensureVisible(
          first,
          alignment: .2,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      });
      return;
    }
    setState(() {
      _faults.clear();
      _sending = true;
    });
    final name = BorrowerRules.holder(spec, _d);
    final outcome = await widget.desk.save(spec, _d, _attempt);
    if (!mounted) return;
    setState(() => _sending = false);
    switch (outcome.state) {
      case BorrowerState.done:
        deckToast(
          context,
          widget.holder != null
              ? s.finAccountOpened
              : widget.personOnly
              ? s.finPersonAdded
              : s.finBorrowerAdded,
        );
        setState(() => _done = true);
        Navigator.of(context).pop(outcome.party);
      case BorrowerState.unsent:
        deckToast(context, s.finFormUnsent);
      case BorrowerState.refused:
        deckToast(context, s.finBorrowerRefused);
      case BorrowerState.unknown:
        // Nobody knows. The same record under the same id is all a
        // second try can make, so it is safe; the person decides.
        final again = await saveUnknown(
          context,
          title: s.finBorrowerUnknownTitle,
          words: s.finBorrowerUnknown(name),
          check: s.tryAgain,
        );
        if (again && mounted) _save();
      case BorrowerState.accountUnsent ||
          BorrowerState.accountRefused ||
          BorrowerState.accountUnknown:
        deckToast(context, switch (outcome.state) {
          BorrowerState.accountRefused => s.finAccountRefused,
          BorrowerState.accountUnknown => s.finAccountUnknown,
          _ => s.finAccountUnsent,
        });
        // The page says what stands, at its head.
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
    }
  }

  Future<void> _close() async {
    final spec = _spec;
    final s = S.of(context);
    void leave() {
      // A picture sent for someone who was never saved is taken back.
      final file = _photoFile;
      if (file != null && !_attempt.holderSent) {
        unawaited(widget.desk.discard(file));
      }
      setState(() => _done = true);
      Navigator.of(context).pop();
    }

    final known = widget.holder != null;
    if (!_touched && (known || !_held)) return leave();
    final saved = !known && _attempt.holderSaved && spec != null;
    final go = saved
        ? await deckConfirm(
            context,
            title: s.finLeaveNoAccountTitle,
            message: s.finLeaveNoAccount(BorrowerRules.holder(spec, _d)),
            action: s.finLeaveAnyway,
          )
        : await deckConfirm(
            context,
            title: s.discardTitle,
            message: s.discardAsk,
            action: s.discard,
          );
    if (go && mounted) leave();
  }

  // ── the page ───────────────────────────────────────────────────

  bool _leads(Ask ask) =>
      BorrowerSpec.leading.contains(ask.field) || ask.needed;

  String _label(S s, String part, Ask ask) {
    final own = ask.column.label;
    if (part == 'person') {
      return switch (ask.field) {
        'firstname' => s.finFirstName,
        'lastname' => s.finLastName,
        'mobile' => s.finMobile,
        'gender' => s.finGender,
        'dob' => s.finBirthDate,
        'idType' => s.finIdType,
        'nin' => s.finIdNumber,
        'email' => s.email,
        'address' => s.finAddress,
        'country' => s.finCountry,
        _ => own ?? Cells.sentence(ask.field),
      };
    }
    if (part == 'firm') {
      return ask.field == 'name'
          ? s.finCompanyName
          : own ?? Cells.sentence(ask.field);
    }
    return switch (ask.field) {
      'name' => s.finAccountName,
      'currency' => own ?? s.finCurrency,
      _ => own ?? Cells.sentence(ask.field),
    };
  }

  String _faultWords(S s, String id, BorrowerFault fault, String label) {
    if (fault == BorrowerFault.email) return s.finBadEmail;
    if (fault == BorrowerFault.day) return s.finBadDay;
    final spec = _spec;
    final names = {
      for (final f in const ['firstname', 'lastname'])
        if (spec?.person?.ask(f) case final a?) 'person/${a.key}',
    };
    if (names.contains(id)) return s.finNeedName;
    if (id == 'firm/${spec?.firm?.ask('name')?.key}') {
      return s.finNeedCompanyName;
    }
    return s.fieldNeeded(label);
  }

  Widget? _fault(String id, String label) {
    final fault = _faults[id];
    if (fault == null) return null;
    final d = Deck.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(
        _faultWords(S.of(context), id, fault, label),
        style: DeckText.small(
          d,
        ).copyWith(color: fxRed(d), fontWeight: FontWeight.w500),
      ),
    );
  }

  TextInputType _keys(Ask ask) {
    final c = ask.column;
    if (c is ColumnPhone || c.isPhone || ask.field == 'mobile') {
      return TextInputType.phone;
    }
    if (c is ColumnEmail || ask.field == 'email') {
      return TextInputType.emailAddress;
    }
    return switch (ask.field) {
      'firstname' || 'lastname' => TextInputType.name,
      'address' => TextInputType.streetAddress,
      _ => TextInputType.text,
    };
  }

  /// One question, as a row of a tray.
  Widget _ask(
    String part,
    PartSpec spec,
    Map<String, Object?> values,
    Ask ask, {
    VoidCallback? onNext,
    String? hint,
  }) {
    final s = S.of(context);
    final id = '$part/${ask.key}';
    final label = _label(s, part, ask);
    final wrong = _faults.containsKey(id);
    final fault = _fault(id, label);
    final value = values[ask.key];
    switch (ask.kind) {
      case AskKind.text:
        final c = ask.column;
        final plain = const {
          'firstname',
          'lastname',
          'nin',
          'email',
          'mobile',
        }.contains(ask.field);
        // Until something is typed the field says what it is for
        // itself; then its name goes small above it.
        final lifted = _node(id).hasFocus || _field(id, value).text.isNotEmpty;
        return _Entry(
          key: _key(id),
          label: label,
          lifted: lifted,
          wrong: wrong,
          fault: fault,
          onTap: () => _node(id).requestFocus(),
          child: DeckField(
            controller: _field(id, value),
            focusNode: _node(id),
            hint: lifted ? hint ?? c.description : label,
            style: const TextStyle(fontSize: 17, height: 1.3),
            keyboardType: _keys(ask),
            autocorrect: !plain && c is! ColumnEmail && c is! ColumnPhone,
            suggestions: !plain,
            maxLines: Cells.isLongText(c) || ask.field == 'address' ? 4 : 1,
            minLines: 1,
            inputFormatters: [
              if (switch (c) {
                    ColumnString(:final size) => size,
                    ColumnVarchar(:final size) => size,
                    _ => null,
                  }
                  case final int size)
                LengthLimitingTextInputFormatter(size),
            ],
            textInputAction: onNext == null
                ? TextInputAction.done
                : TextInputAction.next,
            onSubmitted: (_) => onNext?.call(),
            onChanged: (text) {
              if (part == 'account' && ask.field == 'name') {
                _named = text.trim().isNotEmpty;
              }
              _set(part, values, ask.key, text);
            },
          ),
        );
      case AskKind.choice:
        final choices = Cells.choices(ask.column);
        return _Entry(
          key: _key(id),
          label: label,
          lifted: value != null,
          wrong: wrong,
          fault: fault,
          trailing: const _Down(),
          onTap: () async {
            FocusManager.instance.primaryFocus?.unfocus();
            final picked = await _choose(
              context,
              title: label,
              choices: choices,
              current: value,
              clearable: !ask.needed,
            );
            if (picked == null) return;
            _set(part, values, ask.key, picked == _cleared ? null : picked);
          },
          child: _Value(
            value == null ? null : Cells.choiceLabel(ask.column, value),
            hint: label,
          ),
        );
      case AskKind.day:
        return _Entry(
          key: _key(id),
          label: label,
          wrong: wrong,
          fault: fault,
          child: _DayField(
            value: value is DateTime ? value : null,
            onChanged: (v) => _set(part, values, ask.key, v),
          ),
        );
      case AskKind.other:
        return _Entry(
          key: _key(id),
          label: label,
          wrong: wrong,
          fault: fault,
          gap: 7,
          child: ColumnInput(
            table: spec.table,
            column: ask.column,
            value: value,
            known: _known,
            onChanged: (v) => _set(part, values, ask.key, v),
          ),
        );
    }
  }

  /// The questions of one record, as rows: a person's two names share
  /// a row, family name first where the app speaks Chinese.
  List<Widget> _rows(
    String part,
    PartSpec spec,
    Map<String, Object?> values,
    List<Ask> asks,
  ) {
    final lang = Localizations.localeOf(context).languageCode;
    final d = Deck.of(context);
    final texts = [
      for (final a in asks)
        if (a.kind == AskKind.text) a,
    ];
    VoidCallback? next(Ask ask) {
      final at = texts.indexOf(ask);
      if (at < 0 || at + 1 >= texts.length) return null;
      return () => _node('$part/${texts[at + 1].key}').requestFocus();
    }

    final first = asks.where((a) => a.field == 'firstname').firstOrNull;
    final last = asks.where((a) => a.field == 'lastname').firstOrNull;
    final paired =
        part == 'person' &&
        first != null &&
        last != null &&
        first.kind == AskKind.text &&
        last.kind == AskKind.text;
    final out = <Widget>[];
    if (paired) {
      final pair = lang == 'zh' ? [last, first] : [first, last];
      // The cursor goes on in the order the two are read.
      texts
        ..remove(first)
        ..remove(last)
        ..insertAll(0, pair);
      out.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: lang == 'zh' ? 2 : 1,
                child: _ask(part, spec, values, pair[0], onNext: next(pair[0])),
              ),
              Container(
                width: 1,
                margin: const EdgeInsets.fromLTRB(0, 12, 16, 12),
                color: d.sunk,
              ),
              Expanded(
                flex: lang == 'zh' ? 3 : 1,
                child: _ask(part, spec, values, pair[1], onNext: next(pair[1])),
              ),
            ],
          ),
        ),
      );
    }
    for (final a in asks) {
      if (paired && (a == first || a == last)) continue;
      out.add(_ask(part, spec, values, a, onNext: next(a)));
    }
    return out;
  }

  Widget _tray(List<Widget> rows) {
    final d = Deck.of(context);
    return Tray(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, child) in rows.indexed) ...[
            if (n > 0) Container(height: 1, color: d.sunk),
            child,
          ],
        ],
      ),
    );
  }

  /// The columns the workspace demands and the page has no field of its
  /// own for, each in the record form's own input.
  List<Widget> _extras(
    String part,
    PartSpec spec,
    Map<String, Object?> values,
  ) {
    final d = Deck.of(context);
    return [
      for (final c in spec.extras)
        Padding(
          key: _key('$part/${c.key}'),
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 7),
                child: Text(
                  c.label ?? c.key,
                  style: DeckText.small(d).copyWith(
                    fontWeight: FontWeight.w500,
                    color: d.ink.withValues(alpha: .72),
                  ),
                ),
              ),
              ColumnInput(
                table: spec.table,
                column: c,
                value: values[c.key],
                known: _known,
                onChanged: (v) => _set(part, values, c.key, v),
              ),
              ?_fault('$part/${c.key}', c.label ?? c.key),
            ],
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final spec = _spec;
    final part = _part;
    final account = spec?.account;
    final known = widget.holder;
    // Of someone on the books already only the account is asked.
    final blocked = spec == null
        ? null
        : known != null
        ? account?.blocked
        : part?.blocked ?? account?.blocked;
    final both = known == null && spec?.person != null && spec?.firm != null;

    final Widget body;
    if (spec == null || part == null) {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
        child: Align(
          alignment: Alignment.topCenter,
          child: _failed || spec != null
              ? MoneyRetry(onRetry: _load)
              : const DeckLoading(),
        ),
      );
    } else {
      body = _form(context, spec, part, blocked);
    }

    final ready = spec != null && part != null && blocked == null;
    return PopScope(
      canPop: _done,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_sending) _close();
      },
      child: DeckPage(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              DeckHead(
                close: true,
                title: known != null
                    ? s.finNewAccount
                    : widget.personOnly
                    ? s.finNewPerson
                    : s.finNewBorrower,
              ),
              if (both)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: IgnorePointer(
                    ignoring: _held || _sending,
                    child: Opacity(
                      opacity: _held ? .5 : 1,
                      child: DeckSegments<bool>(
                        value: _d.company,
                        onChanged: _kind,
                        options: [
                          (false, s.finKindPerson),
                          (true, s.finKindCompany),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: body),
                    // The form runs out softly above what is pinned.
                    if (ready)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 22,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  d.ground.withValues(alpha: 0),
                                  d.ground,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomBar: !ready
            ? null
            : Container(
                color: d.ground,
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  child: DeckButton(
                    label: _attempt.holderSaved
                        ? s.finSaveAccount
                        : widget.personOnly
                        ? s.finAddPerson
                        : s.finAddBorrower,
                    height: 56,
                    radius: 20,
                    busy: _sending,
                    onPressed: _sending || _uploading ? null : _save,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _form(
    BuildContext context,
    BorrowerSpec spec,
    PartSpec part,
    String? blocked,
  ) {
    final d = Deck.of(context);
    final s = S.of(context);
    final side = _side;
    final values = _values;
    final account = spec.account;
    final name = BorrowerRules.holder(spec, _d);
    final lead = [
      for (final a in part.asks)
        if (_leads(a)) a,
    ];
    final rest = [
      for (final a in part.asks)
        if (!_leads(a)) a,
    ];
    final owner = _d.company ? spec.owner : null;
    final ownerId = 'firm/${BorrowerRules.ownerField}';
    final types = BorrowerRules.typeChoices(spec.types, company: _d.company);
    final type = spec.type;
    final typeId = 'account/${BorrowerRules.typeField}';
    final photoId = 'person/${BorrowerRules.photoField}';
    final known = widget.holder;
    final saved = _attempt.holderSaved && known == null;

    final head = Column(
      children: [
        if (known != null)
          PartyFace(
            name: known.name,
            company: known.company,
            face: known.face,
            firmId: known.firmId,
            size: _Face.size,
          )
        else
          _Face(
            key: _key(photoId),
            name: name,
            company: _d.company,
            photo: _photo,
            busy: _uploading,
            wrong: _faults.containsKey(photoId),
            onTap: _d.company || spec.avatar == null || _held
                ? null
                : _choosePhoto,
            label: _d.photo == null ? s.finAddPhoto : s.finChangePhoto,
          ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            name.isEmpty
                ? (_d.company ? s.finNamelessCompany : s.finNamelessPerson)
                : name,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: DeckText.title(
              d,
            ).copyWith(fontSize: 24, color: name.isEmpty ? d.muted : d.ink),
          ),
        ),
        if (known != null &&
            Holders.line(
              known.copyWith(accounts: const []),
              owner: s.finOwnerIs,
            ).isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            Holders.line(
              known.copyWith(accounts: const []),
              owner: s.finOwnerIs,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DeckText.small(d).copyWith(
              fontSize: 14,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        if (known == null && !_d.company && spec.avatar != null && !_held) ...[
          const SizedBox(height: 4),
          _faults.containsKey(photoId)
              ? Text(
                  s.fieldNeeded(s.finPhoto),
                  style: DeckText.small(
                    d,
                  ).copyWith(color: fxRed(d), fontWeight: FontWeight.w500),
                )
              : Text(
                  _d.photo == null ? s.finAddPhotoHint : s.finChangePhotoHint,
                  style: DeckText.small(d),
                ),
        ],
      ],
    );

    if (blocked != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
        child: Tray(
          padding: const EdgeInsets.fromLTRB(16, 16, 18, 16),
          radius: 18,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HueDisc(icon: Iconsax.info_circle_outline, hue: d.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.finBorrowerDesktop(blocked),
                  style: DeckText.body(d).copyWith(height: 1.45),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final holder = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tray([
          ..._rows(side, part, values, lead),
          if (owner != null)
            _Owner(
              key: _key(ownerId),
              label: s.finOwner,
              party: _owner,
              fault: _fault(ownerId, s.finOwner),
              onTap: _chooseOwner,
            ),
        ]),
        if (rest.isNotEmpty) ...[
          _Fold(
            label: s.finMoreDetails,
            open: _more,
            onTap: () => setState(() => _more = !_more),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _more
                ? _tray(_rows(side, part, values, rest))
                : const SizedBox(width: double.infinity),
          ),
        ],
        if (part.extras.isNotEmpty) ...[
          DeckSection(s.finFormMore),
          ..._extras(side, part, values),
        ],
      ],
    );

    return SingleChildScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          if (saved && account != null) ...[
            const SizedBox(height: 18),
            _Notice(s.finHolderSaved(name)),
          ],
          SizedBox(height: known == null ? 22 : 6),
          // Once the holder may be with the server, only the account
          // is left to put right.
          if (known == null)
            IgnorePointer(
              ignoring: _held || _sending,
              child: Opacity(opacity: _held ? .5 : 1, child: holder),
            ),
          if (account != null) ...[
            DeckSection(s.account),
            IgnorePointer(
              ignoring: _sending,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _tray([
                    for (final a in account.asks)
                      _ask(
                        'account',
                        account,
                        _d.account,
                        a,
                        hint: a.field == 'name' ? name : null,
                      ),
                    if (type != null && types.length > 1)
                      _Entry(
                        key: _key(typeId),
                        label: s.finAccountType,
                        lifted: BorrowerRules.typeOf(spec, _d) != null,
                        wrong: _faults.containsKey(typeId),
                        fault: _fault(typeId, s.finAccountType),
                        trailing: const _Down(),
                        onTap: () async {
                          FocusManager.instance.primaryFocus?.unfocus();
                          final picked = await _choose(
                            context,
                            title: s.finAccountType,
                            choices: [
                              for (final (value, label) in Cells.choices(type))
                                if (types.contains('$value')) (value, label),
                            ],
                            current: BorrowerRules.typeOf(spec, _d),
                            clearable: false,
                          );
                          if (picked == null) return;
                          setState(() {
                            _d.type = '$picked';
                            _touched = true;
                            _faults.remove(typeId);
                          });
                        },
                        child: _Value(switch (BorrowerRules.typeOf(spec, _d)) {
                          final v? => Cells.choiceLabel(type, v),
                          null => null,
                        }, hint: s.finAccountType),
                      ),
                  ]),
                  if (spec.prefix != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                      child: Text(
                        s.finAccountNote,
                        style: DeckText.small(d).copyWith(height: 1.45),
                      ),
                    ),
                  if (account.extras.isNotEmpty) ...[
                    DeckSection(s.finFormMore),
                    ..._extras('account', account, _d.account),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const _cleared = Object();

/// Chooses one of a column's [choices]. Gives the stored value, or
/// [_cleared] when the person would rather have none.
Future<Object?> _choose(
  BuildContext context, {
  required String title,
  required List<(Object, String)> choices,
  required Object? current,
  required bool clearable,
}) => deckSheet<Object>(
  context,
  title: title,
  (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (value, label) in choices)
        SheetOption(
          title: label,
          selected: current != null && '$value' == '$current',
          onTap: () => Navigator.pop(context, value),
        ),
      if (clearable && current != null)
        SheetOption(
          title: S.of(context).clear,
          danger: true,
          onTap: () => Navigator.pop(context, _cleared),
        ),
    ],
  ),
);

/// Who is being added, at the head of the page: a person's picture, or
/// their initials once they have a name, with the way to give a
/// picture; a company's sign.
class _Face extends StatelessWidget {
  const _Face({
    super.key,
    required this.name,
    required this.company,
    required this.photo,
    required this.busy,
    required this.wrong,
    required this.onTap,
    required this.label,
  });

  final String name;
  final bool company;
  final Uint8List? photo;
  final bool busy;
  final bool wrong;
  final VoidCallback? onTap;
  final String label;

  static const size = 104.0;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final bytes = photo;
    final Widget disc;
    if (company) {
      disc = HueDisc(
        icon: Iconsax.buildings_outline,
        hue: name.isEmpty ? d.muted : HueTile.of(name, d.isDark),
        size: size,
      );
    } else if (bytes != null) {
      disc = ClipOval(
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    } else if (name.isNotEmpty) {
      disc = PersonDisc(name: name, size: size, plain: true);
    } else {
      final hue = wrong ? fxRed(d) : d.muted;
      disc = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: wrong ? hue.withValues(alpha: .08) : d.sunk,
          shape: BoxShape.circle,
          border: Border.all(
            color: wrong ? hue.withValues(alpha: .5) : d.faint,
          ),
        ),
        child: Icon(Iconsax.user_outline, size: 40, color: hue),
      );
    }
    final tap = onTap;
    final face = SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: disc),
          if (busy)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: d.ground.withValues(alpha: .6),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: SizedBox(width: 26, height: 26, child: DeckRing()),
                ),
              ),
            ),
          if (tap != null)
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: d.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: d.ground, width: 3),
                ),
                child: Icon(Iconsax.camera_outline, size: 18, color: d.ground),
              ),
            ),
        ],
      ),
    );
    if (tap == null) return face;
    return Semantics(
      button: true,
      label: label,
      child: Tap(onTap: tap, child: face),
    );
  }
}

/// One question in a tray: what it is in small above, the answer under
/// it, and what is wrong with it where something is. One not answered
/// yet says what it is in the answer's own place, and its name is not
/// [lifted] above it.
class _Entry extends StatelessWidget {
  const _Entry({
    super.key,
    required this.label,
    required this.child,
    this.lifted = true,
    this.wrong = false,
    this.fault,
    this.trailing,
    this.onTap,
    this.gap = 3,
  });

  final String label;
  final Widget child;
  final bool lifted;
  final bool wrong;
  final Widget? fault;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double gap;

  static const _time = Duration(milliseconds: 160);

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedOpacity(
                  opacity: lifted ? 1 : 0,
                  duration: _time,
                  // Unseen, it is still the field's name to a reader.
                  alwaysIncludeSemantics: true,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.small(d).copyWith(
                      fontWeight: FontWeight.w500,
                      color: wrong ? fxRed(d) : d.muted,
                    ),
                  ),
                ),
                SizedBox(height: gap),
                // With no name above it, the answer sits in the middle
                // of the row.
                AnimatedSlide(
                  offset: Offset(0, lifted ? 0 : -.46),
                  duration: _time,
                  curve: Curves.easeOutCubic,
                  child: child,
                ),
                ?fault,
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: row,
    );
  }
}

/// What has been chosen, or that something can be.
class _Value extends StatelessWidget {
  const _Value(this.text, {required this.hint});

  final String? text;

  /// What the choice is of, said where the answer will be.
  final String hint;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Text(
      text ?? hint,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 17,
        height: 1.3,
        color: text == null ? d.muted : d.ink,
      ),
    );
  }
}

class _Down extends StatelessWidget {
  const _Down();

  @override
  Widget build(BuildContext context) => Icon(
    Iconsax.arrow_down_1_outline,
    size: 18,
    color: Deck.of(context).muted,
  );
}

/// A day, typed: three short fields, in the order the language reads a
/// date in. A date of birth is decades back, which no calendar is
/// quick at.
class _DayField extends StatefulWidget {
  const _DayField({required this.value, required this.onChanged});

  final DateTime? value;

  /// The day once all of it is typed and it is a real one; null when
  /// nothing is; and the text typed so far otherwise.
  final ValueChanged<Object?> onChanged;

  @override
  State<_DayField> createState() => _DayFieldState();
}

class _DayFieldState extends State<_DayField> {
  late final _day = TextEditingController(text: _two(widget.value?.day));
  late final _month = TextEditingController(text: _two(widget.value?.month));
  late final _year = TextEditingController(
    text: widget.value == null ? '' : '${widget.value!.year}',
  );
  final _nodes = [FocusNode(), FocusNode(), FocusNode()];

  static String _two(int? n) => n == null ? '' : '$n'.padLeft(2, '0');

  @override
  void dispose() {
    _day.dispose();
    _month.dispose();
    _year.dispose();
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _read() {
    final typed = [_year.text, _month.text, _day.text];
    if (typed.every((t) => t.isEmpty)) return widget.onChanged(null);
    final y = int.tryParse(_year.text);
    final m = int.tryParse(_month.text);
    final day = int.tryParse(_day.text);
    if (y != null && m != null && day != null && y >= 1900 && y <= 2100) {
      final at = DateTime(y, m, day);
      // The thirtieth of February is no day.
      if (at.month == m && at.day == day) return widget.onChanged(at);
    }
    widget.onChanged(typed.join('-'));
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    const style = TextStyle(
      fontSize: 17,
      height: 1.3,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    Widget box(
      int at,
      TextEditingController c,
      String hint,
      int length,
      double width,
    ) => SizedBox(
      width: width,
      child: DeckField(
        controller: c,
        focusNode: _nodes[at],
        hint: hint,
        style: style,
        keyboardType: TextInputType.number,
        autocorrect: false,
        suggestions: false,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(length),
        ],
        textInputAction: at < 2 ? TextInputAction.next : TextInputAction.done,
        onChanged: (text) {
          // A part typed in full hands the cursor on.
          if (text.length == length && at < 2) _nodes[at + 1].requestFocus();
          _read();
        },
        onSubmitted: (_) {
          if (at < 2) _nodes[at + 1].requestFocus();
        },
      ),
    );
    Widget mark(String text) => Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Text(text, style: style.copyWith(color: d.muted)),
    );
    return Row(
      children: zh
          ? [
              box(0, _year, 'YYYY', 4, 56),
              mark('年'),
              box(1, _month, 'MM', 2, 36),
              mark('月'),
              box(2, _day, 'DD', 2, 32),
              mark('日'),
            ]
          : [
              box(0, _day, 'DD', 2, 32),
              mark('/'),
              box(1, _month, 'MM', 2, 36),
              mark('/'),
              box(2, _year, 'YYYY', 4, 56),
            ],
    );
  }
}

/// The person who stands for a company, and the way to choose them.
class _Owner extends StatelessWidget {
  const _Owner({
    super.key,
    required this.label,
    required this.party,
    required this.onTap,
    this.fault,
  });

  final String label;
  final LoanParty? party;
  final VoidCallback onTap;
  final Widget? fault;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final party = this.party;
    final wrong = fault != null;
    final hue = wrong ? fxRed(d) : d.muted;
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            children: [
              if (party != null)
                PartyDisc(party: party, size: 42)
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: wrong ? hue.withValues(alpha: .08) : d.sunk,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: wrong ? hue.withValues(alpha: .5) : d.faint,
                    ),
                  ),
                  child: Icon(Iconsax.user_outline, size: 18, color: hue),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: DeckText.small(
                        d,
                      ).copyWith(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 1),
                    Text.rich(
                      TextSpan(
                        text: party?.name ?? s.choose,
                        children: [
                          if (party != null && party.line.isNotEmpty)
                            TextSpan(
                              text: '  ${party.line}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                                color: d.muted,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.3,
                        color: party == null ? d.muted : d.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    ?fault,
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The heading over what is asked second: tapped, it lays the rest
/// open or puts it away.
class _Fold extends StatelessWidget {
  const _Fold({required this.label, required this.open, required this.onTap});

  final String label;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      expanded: open,
      child: Tap(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 10),
          child: Row(
            children: [
              Text(label, style: DeckText.small(d).copyWith(fontSize: 14)),
              const SizedBox(width: 14),
              Expanded(child: Container(height: 1, color: d.faint)),
              const SizedBox(width: 12),
              AnimatedRotation(
                turns: open ? .5 : 0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: Icon(
                  Iconsax.arrow_down_1_outline,
                  size: 18,
                  color: d.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What stands after a save that got half way.
class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 16, 13),
      decoration: BoxDecoration(
        color: d.warmSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Iconsax.info_circle_outline,
              size: 20,
              color: d.onWarmSoft,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: DeckText.body(
                d,
              ).copyWith(fontSize: 14, height: 1.45, color: d.onWarmSoft),
            ),
          ),
        ],
      ),
    );
  }
}
