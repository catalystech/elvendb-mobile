// Writing a loan on the phone: who it is to, what it comes to on the
// slab as the terms are typed, the terms themselves, who stands behind
// it, and its fees. It ends as a draft or goes for approval. The same
// page changes a loan that has not been approved yet.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_draft.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/loan_form_sheets.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/loan_sheets.dart' show fxRed;
import 'package:elvendb/apps/finaxt/loans_page.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/row_form.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

const _white = Color(0xFFFFFFFF);

/// Opens the form on a new loan. On saving it gives way to the loan's
/// own page.
/// With [borrower], the loan starts out as theirs.
Future<void> openNewLoan(BuildContext context, {LoanParty? borrower}) =>
    Navigator.of(context).push(
      deckRoute(
        fullscreenDialog: true,
        builder: (_) => LoanFormPage(borrower: borrower),
      ),
    );

/// Opens the form on the loan [id], to change it.
Future<void> openEditLoan(BuildContext context, String id) =>
    Navigator.of(context).push(
      deckRoute(
        fullscreenDialog: true,
        builder: (_) => LoanFormPage(loanId: id),
      ),
    );

class LoanFormPage extends StatefulWidget {
  const LoanFormPage({
    super.key,
    this.loanId,
    this.desk = const LoanDesk(),
    this.onSaved,
    this.borrower,
  });

  /// The account a new loan is for, chosen before the form opened.
  final LoanParty? borrower;

  /// The loan being changed; none when adding one.
  final String? loanId;
  final LoanDesk desk;

  /// What happens once a loan is saved, in place of going to its page.
  final void Function(SaveOutcome outcome)? onSaved;

  @override
  State<LoanFormPage> createState() => _LoanFormPageState();
}

class _LoanFormPageState extends State<LoanFormPage> {
  LoanSpec? _spec;
  bool _failed = false;

  /// The loan as it stands in the form, and as it was when it opened.
  LoanDraft _d = LoanDraft();
  LoanDraft _was = LoanDraft();
  final _parties = <String, LoanParty>{};
  Map<String, Map<String, dynamic>> _known = const {};

  /// The name a new loan is saved under, the same on every try.
  late final String _id = widget.loanId ?? widget.desk.newId();

  final _principal = TextEditingController();
  final _rate = TextEditingController();
  final _term = TextEditingController();
  final _count = TextEditingController();
  final _processing = TextEditingController();
  final _insurance = TextEditingController();
  final _focus = {
    for (final key in const [
      LoanKey.principal,
      LoanKey.rate,
      LoanKey.term,
      LoanKey.installments,
      LoanKey.processingFee,
      LoanKey.insurance,
    ])
      key: FocusNode(),
  };

  /// Where each field is on the page, to bring a fault into view.
  final _at = <String, GlobalKey>{};
  final _faults = <String, DraftFault>{};

  /// The person has set these themselves; until then the number of
  /// installments follows the term, and their gap its unit.
  bool _countSet = false;
  bool _gapSet = false;
  bool _officerSet = false;

  /// Which ending is being sent: false a draft, true for approval.
  bool? _sending;

  /// The form has been saved or given up, and may close.
  bool _done = false;

  final _scroll = ScrollController();
  final _slab = GlobalKey();
  final _port = GlobalKey();

  /// The slab has scrolled out of sight, so a short summary stands in.
  bool _away = false;

  bool get _adding => widget.loanId == null;

  GlobalKey _key(String field) => _at.putIfAbsent(field, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_watch);
    for (final node in _focus.values) {
      node.addListener(_redraw);
    }
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final c in [
      _principal,
      _rate,
      _term,
      _count,
      _processing,
      _insurance,
    ]) {
      c.dispose();
    }
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      final spec = widget.desk.spec();
      final id = widget.loanId;
      if (id == null) {
        _open(spec, spec.blank(), const {});
        if (widget.borrower case final who? when spec.has(LoanKey.account)) {
          setState(() {
            _parties[LoanKey.account] = who;
            _d.account = who.id;
            // Theirs from the start, as the officer is.
            _was.account = who.id;
          });
        }
        // Whoever is signed in is usually the officer.
        final me = await widget.desk.me(spec);
        if (me != null && mounted && !_officerSet && _d.officer == null) {
          setState(() {
            _parties[LoanKey.officer] = me;
            _d.officer = me.id;
            // Theirs from the start: leaving without a word typed is
            // not leaving something unsaved.
            _was.officer = me.id;
          });
        }
        return;
      }
      final got = await widget.desk.open(spec, id);
      if (!mounted) return;
      _known = got.known;
      _open(spec, got.draft, got.parties);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _open(LoanSpec spec, LoanDraft draft, Map<String, LoanParty> parties) {
    for (final c in spec.extras) {
      draft.extras.putIfAbsent(
        c.key,
        () => _adding ? ColumnInput.initial(c) : null,
      );
    }
    setState(() {
      _spec = spec;
      _d = draft;
      _was = draft.copy();
      _parties
        ..clear()
        ..addAll(parties);
      _principal.text = sumText(draft.principal, spec.scale);
      _rate.text = LoanRules.percent(draft.rate);
      _term.text = draft.term == null ? '' : '${draft.term}';
      _count.text = draft.installments == null ? '' : '${draft.installments}';
      _processing.text = sumText(draft.processingFee, spec.scale);
      _insurance.text = sumText(draft.insurance, spec.scale);
      // A loan that exists keeps what it was given.
      _countSet = draft.installments != null;
      _gapSet = !_adding;
    });
  }

  // ── what is typed ──────────────────────────────────────────────

  /// A change to what the sums are worked out from: an installment set
  /// by hand gives way to the formula again, as on the desktop.
  void _terms(String field, VoidCallback change) {
    final before = _d.copy();
    change();
    if (!_countSet) _follow();
    setState(() {
      if (!_d.sameTerms(before)) _d.manual = null;
      _faults.remove(field);
      // A number of installments that came with the term is one.
      if ((_d.installments ?? 0) > 0) _faults.remove(LoanKey.installments);
    });
  }

  /// Until the person says otherwise there is an installment for every
  /// gap the term has room for: twelve months, twelve installments.
  void _follow() {
    final most = LoanRules.mostInstallments(_d);
    _d.installments = most == null || most <= 0 ? null : most;
    _count.text = _d.installments == null ? '' : '${_d.installments}';
  }

  void _unit(String unit) => _terms(LoanKey.term, () {
    _d.unit = unit;
    if (!_gapSet) _d.measure = unit;
  });

  void _gap(String measure) {
    _gapSet = true;
    _terms(LoanKey.installments, () => _d.measure = measure);
  }

  int? _whole(String text) => text.trim().isEmpty ? null : int.tryParse(text);

  Future<void> _pick(String field, String title) async {
    final spec = _spec;
    if (spec == null || _sending != null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await pickParty(
      context,
      desk: widget.desk,
      spec: spec,
      field: field,
      title: title,
      chosen: switch (field) {
        LoanKey.account => _d.account,
        LoanKey.guarantor => _d.guarantor,
        _ => _d.officer,
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _parties[field] = picked;
      _faults.remove(field);
      switch (field) {
        case LoanKey.account:
          _d.account = picked.id;
        case LoanKey.guarantor:
          _d.guarantor = picked.id;
        default:
          _d.officer = picked.id;
          _officerSet = true;
      }
    });
  }

  Future<void> _adjust() async {
    final spec = _spec;
    if (spec == null || _sending != null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final set = await adjustInstallment(context, spec: spec, draft: _d);
    if (set == null || !mounted) return;
    setState(() {
      // The same sum the formula gives is not an adjustment.
      _d.manual = set == LoanRules.calculated(_d)?.installment ? null : set;
    });
  }

  // ── the slab coming and going ──────────────────────────────────

  void _watch() {
    final slab = _slab.currentContext?.findRenderObject();
    final port = _port.currentContext?.findRenderObject();
    if (slab is! RenderBox || port is! RenderBox || !slab.attached) return;
    final top = slab.localToGlobal(Offset.zero, ancestor: port).dy;
    // Gone once less than a third of it shows.
    final shown =
        (top + slab.size.height).clamp(0, port.size.height) -
        top.clamp(0, port.size.height);
    final away = shown < slab.size.height / 3;
    if (away != _away && mounted) setState(() => _away = away);
  }

  void _toSlab() {
    FocusManager.instance.primaryFocus?.unfocus();
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  // ── the two endings ────────────────────────────────────────────

  bool get _dirty {
    final spec = _spec;
    if (spec == null) return false;
    final changed = LoanRules.changed(
      _was,
      _d,
      columns: spec.columns,
      fields: spec.fields,
    );
    // The count still to come is filled in for the person, not by them.
    changed.remove(spec.columns[LoanKey.due]);
    return changed.isNotEmpty;
  }

  /// What is wrong, to the fields the form has.
  List<(String, DraftFault)> _check(LoanSpec spec, bool submit) => [
    for (final fault in LoanRules.faults(
      _d,
      submit: submit,
      required: spec.required,
      extras: [for (final c in spec.extras) c.key],
    ))
      if (!LoanKey.all.contains(fault.$1) || spec.has(fault.$1)) fault,
  ];

  Future<void> _save(bool submit) async {
    final spec = _spec;
    if (spec == null || _sending != null) return;
    final s = S.of(context);
    FocusManager.instance.primaryFocus?.unfocus();
    final faults = _check(spec, submit);
    if (faults.isNotEmpty) {
      HapticFeedback.lightImpact();
      setState(() {
        _faults
          ..clear()
          ..addEntries([
            for (final (field, fault) in faults) MapEntry(field, fault),
          ]);
      });
      // The first of them is brought into view.
      final first = _at[faults.first.$1]?.currentContext;
      if (first != null) {
        Scrollable.ensureVisible(
          first,
          alignment: .2,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    setState(() {
      _faults.clear();
      _sending = submit;
    });
    final outcome = _adding
        ? await widget.desk.create(spec, _d, id: _id, submit: submit)
        : await widget.desk.update(
            spec,
            _id,
            was: _was,
            now: _d,
            submit: submit,
          );
    if (!mounted) return;
    setState(() => _sending = null);
    switch (outcome.state) {
      case SaveState.done:
        deckToast(
          context,
          submit && _was.status != 'pending'
              ? s.finSubmitted
              : _adding
              ? s.finDraftSaved
              : s.saved,
        );
        _leave(outcome);
      case SaveState.moved || SaveState.denied:
        deckToast(
          context,
          outcome.state == SaveState.moved ? s.finFormMoved : s.finFormDenied,
        );
        // Nothing more can be done to it from here.
        if (!_adding) _leave(outcome);
      case SaveState.unsent || SaveState.missing:
        deckToast(context, s.finFormUnsent);
      case SaveState.refused:
        deckToast(context, s.finFormRefused);
      case SaveState.unknown:
        // Nobody knows. It is not sent again from here unasked: the
        // person looks first.
        final look = await saveUnknown(
          context,
          words: _adding ? s.finSaveUnknown : s.finEditUnknown,
          check: _adding ? s.finOpenLoans : s.finCheckLoan,
        );
        if (look && mounted) _leave(outcome, unknown: true);
    }
  }

  /// Closes the form on what was saved: a new loan gives way to its
  /// own page, a changed one goes back to it. With [unknown], a new
  /// loan gives way to the list it would be on.
  void _leave(SaveOutcome outcome, {bool unknown = false}) {
    setState(() => _done = true);
    final after = widget.onSaved;
    if (after != null) return after(outcome);
    final nav = Navigator.of(context);
    if (!_adding) return nav.pop();
    final id = outcome.id;
    nav.pushReplacement(
      deckRoute(
        builder: (_) => unknown || outcome.state != SaveState.done || id == null
            ? const LoansPage(list: LoanList.drafts, everyone: false)
            : LoanPage(loanId: id),
      ),
    );
  }

  Future<void> _close() async {
    if (!_dirty) {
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
    setState(() => _done = true);
    Navigator.of(context).pop();
  }

  // ── the page ───────────────────────────────────────────────────

  String _faultWords(S s, String field, DraftFault fault, String label) {
    if (fault == DraftFault.notPositive) return s.finNeedMoreThanZero;
    return switch (field) {
      LoanKey.account => s.finNeedBorrower,
      LoanKey.guarantor => s.finNeedGuarantor,
      LoanKey.officer => s.finNeedOfficer,
      LoanKey.principal => s.finNeedPrincipal,
      LoanKey.rate => s.finNeedRate,
      LoanKey.term => s.finNeedTerm,
      LoanKey.installments => s.finNeedInstallments,
      _ => s.fieldNeeded(label),
    };
  }

  /// The words under [field] when something is wrong with it.
  Widget? _fault(String field, String label) {
    final fault = _faults[field];
    if (fault == null) return null;
    final d = Deck.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        _faultWords(S.of(context), field, fault, label),
        style: DeckText.small(
          d,
        ).copyWith(color: fxRed(d), fontWeight: FontWeight.w500),
      ),
    );
  }

  String? _countWords(S s) {
    final fault = LoanRules.countFault(_d);
    if (fault == null) return null;
    final term = loanSpan(s, _d.term ?? 0, _d.unit);
    return switch (fault) {
      CountFault.notPositive => s.finCountNotPositive,
      CountFault.intervalTooLong => s.finCountTooLong(
        loanSpan(s, 1, _d.measure),
        term,
      ),
      CountFault.tooMany => s.finCountTooMany(
        LoanRules.mostInstallments(_d) ?? 0,
        term,
        loanEvery(s, _d.measure ?? 'month'),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final spec = _spec;
    final busy = _sending != null;
    // A loan already waiting for approval is only saved; a draft can
    // also be sent.
    final pending = !_adding && _was.status == 'pending';
    final blocked = _adding ? spec?.blocked : null;

    final Widget body;
    if (spec == null) {
      body = _failed
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
              child: Align(
                alignment: Alignment.topCenter,
                child: MoneyRetry(onRetry: _load),
              ),
            )
          : const BonePage(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 6),
                  Row(
                    children: [
                      Bone.disc(56),
                      SizedBox(width: 14),
                      Bone(width: 132, height: 16, radius: 8),
                    ],
                  ),
                  SizedBox(height: 20),
                  BoneDetail(slab: true, slabHeight: 200, facts: 4),
                ],
              ),
            );
    } else if (blocked != null) {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
        child: Align(
          alignment: Alignment.topCenter,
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
                    s.finFormDesktop(blocked),
                    style: DeckText.body(d).copyWith(height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      body = _form(context, spec);
    }

    final ready = spec != null && blocked == null;
    final made = LoanRules.sums(_d);
    return PopScope(
      canPop: _done,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !busy) _close();
      },
      child: DeckPage(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              DeckHead(
                close: true,
                title: _adding ? s.finNewLoan : s.finEditLoan,
              ),
              Expanded(
                key: _port,
                child: NotificationListener<ScrollMetricsNotification>(
                  onNotification: (_) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _watch(),
                    );
                    return false;
                  },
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
              ),
              // What it comes to, kept in reach while the slab is out
              // of sight and the terms are typed.
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child: ready && _away && made != null
                    ? _Strip(
                        sums: made,
                        count: _d.installments,
                        adjusted: _d.manual != null,
                        warned: LoanRules.countFault(_d) != null,
                        onTap: _toSlab,
                      )
                    : const SizedBox(width: double.infinity),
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
                  child: pending || !spec.submits
                      ? DeckButton(
                          label: pending || !_adding ? s.save : s.finSaveDraft,
                          height: 56,
                          radius: 20,
                          busy: _sending == false,
                          onPressed: busy ? null : () => _save(false),
                        )
                      : Row(
                          children: [
                            Expanded(
                              flex: 5,
                              child: DeckButton(
                                label: _adding ? s.finSaveDraft : s.save,
                                kind: DeckButtonKind.quiet,
                                height: 56,
                                radius: 20,
                                busy: _sending == false,
                                onPressed: busy ? null : () => _save(false),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 8,
                              child: DeckButton(
                                label: s.finSubmit,
                                height: 56,
                                radius: 20,
                                busy: _sending == true,
                                onPressed: busy ? null : () => _save(true),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
      ),
    );
  }

  Widget _form(BuildContext context, LoanSpec spec) {
    final d = Deck.of(context);
    final s = S.of(context);
    final decimals = Cells.decimals(spec.scale);
    final sumKeys = TextInputType.numberWithOptions(decimal: decimals > 0);
    final borrower = _parties[LoanKey.account];
    final warning = _countWords(s);
    final sums = LoanRules.sums(_d);
    final formula = LoanRules.calculated(_d);

    Widget rule() => Container(height: 1, color: d.sunk);

    // The terms, one to a row: what it is at the left, its number at
    // the right, and under it whatever it is counted in.
    Widget row(
      String field,
      String label, {
      required Widget trailing,
      Widget? under,
      Widget? note,
    }) => Padding(
      key: _key(field),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: DeckText.body(d).copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(width: 12),
              trailing,
            ],
          ),
          if (under != null) ...[const SizedBox(height: 12), under],
          ?note,
          ?_fault(field, label),
        ],
      ),
    );

    Widget fee(String field, String label, TextEditingController c) => row(
      field,
      label,
      trailing: _Number(
        controller: c,
        focus: _focus[field]!,
        width: 148,
        hint: '0',
        lead: spec.signAfter ? null : spec.sign,
        suffix: spec.signAfter ? spec.sign : null,
        keyboard: sumKeys,
        formats: [SumFormat(decimals)],
        wrong: _faults.containsKey(field),
        action: field == LoanKey.processingFee && spec.has(LoanKey.insurance)
            ? TextInputAction.next
            : TextInputAction.done,
        onSubmitted: field == LoanKey.processingFee
            ? () => _focus[LoanKey.insurance]!.requestFocus()
            : null,
        onChanged: (text) => setState(() {
          final sum = sumOf(text, spec.scale);
          if (field == LoanKey.processingFee) {
            _d.processingFee = sum;
          } else {
            _d.insurance = sum;
          }
          _faults.remove(field);
        }),
      ),
    );

    final terms = [
      if (spec.has(LoanKey.principal))
        _Principal(
          key: _key(LoanKey.principal),
          controller: _principal,
          focus: _focus[LoanKey.principal]!,
          sign: spec.sign,
          signAfter: spec.signAfter,
          keyboard: sumKeys,
          formats: [SumFormat(decimals)],
          fault: _fault(LoanKey.principal, s.finPrincipal),
          onSubmitted: () => _focus[LoanKey.rate]!.requestFocus(),
          onChanged: (text) => _terms(
            LoanKey.principal,
            () => _d.principal = sumOf(text, spec.scale),
          ),
        ),
      if (spec.has(LoanKey.rate))
        row(
          LoanKey.rate,
          s.finAnnualRate,
          trailing: _Number(
            controller: _rate,
            focus: _focus[LoanKey.rate]!,
            width: 112,
            hint: '0',
            suffix: '%',
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            formats: [_RateFormat()],
            wrong: _faults.containsKey(LoanKey.rate),
            onSubmitted: () => _focus[LoanKey.term]!.requestFocus(),
            onChanged: (text) =>
                _terms(LoanKey.rate, () => _d.rate = LoanRules.fraction(text)),
          ),
        ),
      if (spec.has(LoanKey.term))
        row(
          LoanKey.term,
          s.finTerm,
          trailing: _Number(
            controller: _term,
            focus: _focus[LoanKey.term]!,
            width: 112,
            hint: '0',
            keyboard: TextInputType.number,
            formats: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            wrong: _faults.containsKey(LoanKey.term),
            onSubmitted: () => _focus[LoanKey.installments]!.requestFocus(),
            onChanged: (text) =>
                _terms(LoanKey.term, () => _d.term = _whole(text)),
          ),
          under: !spec.has(LoanKey.unit)
              ? null
              : DeckSegments<String?>(
                  value: _d.unit,
                  onChanged: (unit) => _unit(unit!),
                  options: [
                    ('week', s.finUnitWeeks),
                    ('month', s.finUnitMonths),
                    ('quarter', s.finUnitQuarters),
                    ('year', s.finUnitYears),
                  ],
                ),
        ),
      if (spec.has(LoanKey.installments))
        row(
          LoanKey.installments,
          s.finInstallments,
          trailing: _Number(
            controller: _count,
            focus: _focus[LoanKey.installments]!,
            width: 112,
            hint: '0',
            keyboard: TextInputType.number,
            formats: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            wrong: _faults.containsKey(LoanKey.installments),
            action: TextInputAction.done,
            onChanged: (text) {
              _countSet = text.trim().isNotEmpty;
              _terms(
                LoanKey.installments,
                () => _d.installments = _whole(text),
              );
            },
          ),
          under: !spec.has(LoanKey.measure)
              ? null
              : DeckSegments<String?>(
                  value: _d.measure,
                  onChanged: (measure) => _gap(measure!),
                  options: [
                    ('week', s.finEveryWeek),
                    ('month', s.finEveryMonth),
                    ('quarter', s.finEveryQuarter),
                    ('year', s.finEveryYear),
                  ],
                ),
          note: warning == null ? null : _Warning(warning),
        ),
      if (spec.has(LoanKey.compounded))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.finCompoundInterest,
                      style: DeckText.body(d).copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 1),
                    Text(s.finCompoundSub, style: DeckText.small(d)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              DeckSwitch(
                value: _d.compounded,
                onChanged: (on) =>
                    _terms(LoanKey.compounded, () => _d.compounded = on),
              ),
            ],
          ),
        ),
    ];

    final people = [
      if (spec.has(LoanKey.guarantor))
        _Person(
          key: _key(LoanKey.guarantor),
          label: s.finGuarantor,
          party: _parties[LoanKey.guarantor],
          icon: Iconsax.shield_tick_outline,
          fault: _fault(LoanKey.guarantor, s.finGuarantor),
          onTap: () => _pick(LoanKey.guarantor, s.finGuarantor),
        ),
      if (spec.has(LoanKey.officer))
        _Person(
          key: _key(LoanKey.officer),
          label: s.finOfficer,
          party: _parties[LoanKey.officer],
          icon: Iconsax.user_outline,
          fault: _fault(LoanKey.officer, s.finOfficer),
          onTap: () => _pick(LoanKey.officer, s.finOfficer),
        ),
    ];

    final fees = [
      if (spec.has(LoanKey.processingFee))
        fee(LoanKey.processingFee, s.finProcessingFee, _processing),
      if (spec.has(LoanKey.insurance))
        fee(LoanKey.insurance, s.finInsuranceFee, _insurance),
    ];

    Widget tray(List<Widget> rows, {double top = 0}) => Tray(
      padding: EdgeInsets.fromLTRB(18, top, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, child) in rows.indexed) ...[if (n > 0) rule(), child],
        ],
      ),
    );

    return SingleChildScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (spec.has(LoanKey.account)) ...[
            _Borrower(
              key: _key(LoanKey.account),
              party: borrower,
              fault: _fault(LoanKey.account, s.finBorrower),
              onTap: () => _pick(LoanKey.account, s.finBorrower),
            ),
            const SizedBox(height: 20),
          ],
          _Summary(
            key: _slab,
            sums: sums,
            count: _d.installments,
            adjusted: _d.manual != null,
            formula: formula?.installment,
            warning: warning,
            onAdjust: spec.has(LoanKey.installment) && LoanRules.adjustable(_d)
                ? _adjust
                : null,
            onReset: _d.manual == null
                ? null
                : () => setState(() => _d.manual = null),
          ),
          if (terms.isNotEmpty) ...[DeckSection(s.finTerms), tray(terms)],
          if (people.isNotEmpty) ...[DeckSection(s.finPeople), tray(people)],
          if (fees.isNotEmpty) ...[DeckSection(s.finFees), tray(fees)],
          if (spec.extras.isNotEmpty) ...[
            DeckSection(s.finFormMore),
            for (final c in spec.extras)
              Padding(
                key: _key(c.key),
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
                      table: spec.table!,
                      column: c,
                      value: _d.extras[c.key],
                      known: _known,
                      onChanged: (v) => setState(() {
                        _d.extras[c.key] = v;
                        _faults.remove(c.key);
                      }),
                    ),
                    ?_fault(c.key, c.label ?? c.key),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A rate as it is typed: up to three digits, and four after the point.
/// A comma is the decimal mark of some keypads and becomes the point.
class _RateFormat extends TextInputFormatter {
  static final _fits = RegExp(r'^\d{0,3}(\.\d{0,4})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(',', '.');
    if (!_fits.hasMatch(text)) return oldValue;
    return newValue.copyWith(text: text);
  }
}

/// Who the loan is to, at the head of the page as on the loan's own.
class _Borrower extends StatelessWidget {
  const _Borrower({
    super.key,
    required this.party,
    required this.onTap,
    this.fault,
  });

  final LoanParty? party;
  final VoidCallback onTap;
  final Widget? fault;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final party = this.party;
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Row(
          children: [
            if (party != null)
              PartyDisc(party: party, size: 56)
            else
              _Blank(size: 56, icon: Iconsax.add_outline, wrong: fault != null),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    party?.name ?? s.finChooseBorrower,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.title(d).copyWith(fontSize: 22),
                  ),
                  const SizedBox(height: 3),
                  fault ??
                      Text(
                        party == null
                            ? s.finBorrowerHint
                            : party.line.isEmpty
                            ? s.finBorrower
                            : party.line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d).copyWith(
                          fontSize: 14,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
          ],
        ),
      ),
    );
  }
}

/// The place of someone not chosen yet: a ring with a sign in it.
class _Blank extends StatelessWidget {
  const _Blank({required this.size, required this.icon, this.wrong = false});

  final double size;
  final IconData icon;
  final bool wrong;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final hue = wrong ? fxRed(d) : d.muted;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: wrong ? hue.withValues(alpha: .08) : d.sunk,
        shape: BoxShape.circle,
        border: Border.all(color: wrong ? hue.withValues(alpha: .5) : d.faint),
      ),
      child: Icon(icon, size: size * .42, color: hue),
    );
  }
}

/// The guarantor or the officer: what they are to the loan, who they
/// are, and the way to choose.
class _Person extends StatelessWidget {
  const _Person({
    super.key,
    required this.label,
    required this.party,
    required this.icon,
    required this.onTap,
    this.fault,
  });

  final String label;
  final LoanParty? party;
  final IconData icon;
  final VoidCallback onTap;
  final Widget? fault;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final party = this.party;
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
                _Blank(size: 42, icon: icon, wrong: fault != null),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: DeckText.small(d)),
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
                      style: DeckText.strong(d).copyWith(
                        fontSize: 16,
                        color: party == null ? d.muted : d.ink,
                        fontWeight: party == null
                            ? FontWeight.w500
                            : FontWeight.w600,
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

/// The amount lent, set large: the one figure everything else follows.
class _Principal extends StatelessWidget {
  const _Principal({
    super.key,
    required this.controller,
    required this.focus,
    required this.sign,
    required this.signAfter,
    required this.keyboard,
    required this.formats,
    required this.onChanged,
    required this.onSubmitted,
    this.fault,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final String sign;
  final bool signAfter;
  final TextInputType keyboard;
  final List<TextInputFormatter> formats;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final Widget? fault;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final figure = TextStyle(
      fontSize: 36,
      height: 1.15,
      fontWeight: FontWeight.w600,
      letterSpacing: -1.2,
      color: d.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // The sign is quiet until there is a sum beside it.
    final signStyle = figure.copyWith(
      color: controller.text.isEmpty ? d.muted : d.ink,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: focus.requestFocus,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.finPrincipal,
              style: DeckText.small(d).copyWith(fontSize: 14),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (sign.isNotEmpty && !signAfter) ...[
                  Text(sign, style: signStyle),
                  if (sign.length > 1) const SizedBox(width: 8),
                ],
                Expanded(
                  child: DeckField(
                    controller: controller,
                    focusNode: focus,
                    hint: '0',
                    style: figure,
                    autocorrect: false,
                    suggestions: false,
                    keyboardType: keyboard,
                    inputFormatters: formats,
                    textInputAction: TextInputAction.next,
                    onChanged: onChanged,
                    onSubmitted: (_) => onSubmitted(),
                  ),
                ),
                if (sign.isNotEmpty && signAfter) ...[
                  const SizedBox(width: 6),
                  Text(sign, style: signStyle),
                ],
              ],
            ),
            ?fault,
          ],
        ),
      ),
    );
  }
}

/// A number in its own small box at the end of a row, with what it is
/// counted in beside it.
class _Number extends StatelessWidget {
  const _Number({
    required this.controller,
    required this.focus,
    required this.width,
    required this.keyboard,
    required this.formats,
    required this.onChanged,
    this.hint,
    this.lead,
    this.suffix,
    this.wrong = false,
    this.action = TextInputAction.next,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final double width;
  final TextInputType keyboard;
  final List<TextInputFormatter> formats;
  final ValueChanged<String> onChanged;
  final String? hint;
  final String? lead;
  final String? suffix;
  final bool wrong;
  final TextInputAction action;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final mark = DeckText.body(d).copyWith(fontSize: 16, color: d.muted);
    final edge = wrong
        ? fxRed(d)
        : focus.hasFocus
        ? d.accent
        : d.sunk;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: focus.requestFocus,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: width,
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: d.sunk,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: edge, width: 1.5),
        ),
        child: Row(
          children: [
            if (lead != null && lead!.isNotEmpty) ...[
              Text(lead!, style: mark),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: DeckField(
                controller: controller,
                focusNode: focus,
                hint: hint,
                textAlign: TextAlign.right,
                autocorrect: false,
                suggestions: false,
                keyboardType: keyboard,
                inputFormatters: formats,
                textInputAction: action,
                onChanged: onChanged,
                onSubmitted: (_) => onSubmitted?.call(),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -.2,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (suffix != null && suffix!.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(suffix!, style: mark),
            ],
          ],
        ),
      ),
    );
  }
}

/// A remark on what was typed that does not stop the loan being saved.
class _Warning extends StatelessWidget {
  const _Warning(this.text, {this.onSlab = false});

  final String text;

  /// On the dark slab, where the page's own warm is too deep.
  final bool onSlab;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    // Amber, not the red of something that has to be put right.
    final hue = onSlab || d.isDark
        ? const Color(0xFFFCD34D)
        : const Color(0xFF946200);
    return Padding(
      padding: EdgeInsets.only(top: onSlab ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(Iconsax.danger_outline, size: 15, color: hue),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: hue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the loan comes to, on the slab, as the loan's own page will
/// show it: the total to repay, the interest in it, and each
/// installment. It follows the terms as they are typed.
class _Summary extends StatelessWidget {
  const _Summary({
    super.key,
    required this.sums,
    required this.count,
    required this.adjusted,
    this.formula,
    this.warning,
    this.onAdjust,
    this.onReset,
  });

  final LoanSums? sums;
  final int? count;

  /// The installment was set by hand.
  final bool adjusted;

  /// The installment the formula gives, to go back to.
  final int? formula;
  final String? warning;
  final VoidCallback? onAdjust;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final quiet = _white.withValues(alpha: .66);
    final sums = this.sums;
    final count = this.count ?? 0;
    final each = sums != null && count > 0 && sums.installment > 0;

    Widget cell(String label, String value, {String? times}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: quiet)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(child: Figure(value, size: 19, color: _white)),
              if (times != null) ...[
                const SizedBox(width: 6),
                Text(
                  times,
                  style: TextStyle(
                    fontSize: 13,
                    color: quiet,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    Widget link(IconData icon, String label, VoidCallback onTap) => Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: _white.withValues(alpha: .86)),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _white.withValues(alpha: .92),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
      decoration: BoxDecoration(
        color: d.slab,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // As tall with the pill as without, so nothing steps down
          // when an installment is set by hand.
          SizedBox(
            height: 20,
            child: OverflowBox(
              maxHeight: 40,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      s.finTotal,
                      style: TextStyle(fontSize: 14, color: quiet),
                    ),
                  ),
                  if (adjusted)
                    DeckPill(
                      s.finAdjusted,
                      color: _white.withValues(alpha: .14),
                      onColor: _white,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Figure(
            fxMoney(sums?.amount ?? 0),
            size: 40,
            color: sums == null ? _white.withValues(alpha: .34) : _white,
          ),
          if (sums == null) ...[
            const SizedBox(height: 12),
            Text(
              s.finFormHint,
              style: TextStyle(fontSize: 13, height: 1.4, color: quiet),
            ),
            const SizedBox(height: 4),
          ] else ...[
            const SizedBox(height: 18),
            Container(height: 1, color: _white.withValues(alpha: .1)),
            const SizedBox(height: 14),
            Row(
              children: [
                cell(s.finInterest, fxMoney(sums.interest)),
                const SizedBox(width: 12),
                cell(
                  s.finEachInstallment,
                  each ? fxMoney(sums.installment) : '–',
                  times: each ? '× $count' : null,
                ),
              ],
            ),
            if (warning != null) ...[
              const SizedBox(height: 14),
              _Warning(warning!, onSlab: true),
            ],
            if (onAdjust != null || onReset != null) ...[
              const SizedBox(height: 12),
              Container(height: 1, color: _white.withValues(alpha: .1)),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (onAdjust != null)
                    link(
                      Iconsax.edit_2_outline,
                      s.finAdjustInstallment,
                      onAdjust!,
                    ),
                  const Spacer(),
                  if (onReset != null && formula != null)
                    Flexible(
                      flex: 0,
                      child: link(
                        Iconsax.rotate_left_outline,
                        s.finUseCalculated(fxMoney(formula)),
                        onReset!,
                      ),
                    ),
                ],
              ),
            ] else
              const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }
}

/// The summary in one line, standing over the buttons while the slab
/// is out of sight. A tap goes back up to the slab.
class _Strip extends StatelessWidget {
  const _Strip({
    required this.sums,
    required this.count,
    required this.adjusted,
    required this.warned,
    required this.onTap,
  });

  final LoanSums? sums;
  final int? count;
  final bool adjusted;
  final bool warned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final quiet = _white.withValues(alpha: .66);
    final sums = this.sums;
    final count = this.count ?? 0;
    final each = sums != null && count > 0 && sums.installment > 0;
    const figures = [FontFeature.tabularFigures()];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
      child: Semantics(
        button: true,
        child: Tap(
          onTap: onTap,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: d.slab,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Text(s.finTotal, style: TextStyle(fontSize: 13, color: quiet)),
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      fxMoney(sums?.amount ?? 0),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -.4,
                        color: sums == null
                            ? _white.withValues(alpha: .34)
                            : _white,
                        fontFeatures: figures,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                if (warned) ...[
                  const Icon(
                    Iconsax.danger_outline,
                    size: 15,
                    color: Color(0xFFFCD34D),
                  ),
                  const SizedBox(width: 8),
                ],
                if (each)
                  Text(
                    '$count × ${fxMoney(sums.installment)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: adjusted ? FontWeight.w600 : FontWeight.w400,
                      color: adjusted ? _white : quiet,
                      fontFeatures: figures,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
