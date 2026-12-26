// What the loan form opens over itself: the list a borrower, guarantor
// or officer is chosen from, the sheet that sets the installment by
// hand, the one that says a save went unanswered, and the question
// before a loan is sent for approval.
import 'dart:async';

import 'package:elvendb/apps/finaxt/borrower_page.dart';
import 'package:elvendb/apps/finaxt/borrower_picker.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_draft.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/loan_sheets.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// An amount as a field holds it: no sign, the thousands marked off,
/// cents in full when there are any.
String sumText(int? minor, int scale) {
  if (minor == null) return '';
  final text = Cells.major(minor, scale);
  final dot = text.indexOf('.');
  return FxPay.grouped(
    dot < 0 ? text : text.padRight(dot + 1 + Cells.decimals(scale), '0'),
  );
}

/// What a field of money reads as, in minor units; null when empty or
/// not a sum.
int? sumOf(String text, int scale) =>
    FxPay.minor(text.replaceAll(',', ''), scale);

/// Keeps a sum readable as it is typed: digits and one decimal point,
/// the thousands marked off.
class SumFormat extends TextInputFormatter {
  SumFormat(this.decimals);

  /// How many decimals the currency has.
  final int decimals;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final got = FxPay.retype(
      was: oldValue.text,
      wasAt: oldValue.selection.start,
      now: newValue.text,
      at: newValue.selection.end,
      decimals: decimals,
    );
    if (got == null) return oldValue;
    return TextEditingValue(
      text: got.text,
      selection: TextSelection.collapsed(offset: got.caret),
    );
  }
}

/// Who a party is, on a disc: a person by their initials, a company by
/// a sign.
class PartyDisc extends StatelessWidget {
  const PartyDisc({super.key, required this.party, this.size = 44});

  final LoanParty party;
  final double size;

  @override
  Widget build(BuildContext context) => PartyFace(
    name: party.name,
    company: party.company,
    face: party.face,
    firmId: party.firmId,
    size: size,
  );
}

/// A way to add someone who is not on the list a picker shows.
class PartyAdd {
  const PartyAdd({required this.title, required this.sub, required this.open});

  final String title;
  final String sub;

  /// Opens the page that adds them; gives whoever was added.
  final Future<LoanParty?> Function(BuildContext context) open;
}

/// Chooses who a loan's [field] names. Null when the person backed
/// out. Whoever may add a borrower can do it from the list of them.
Future<LoanParty?> pickParty(
  BuildContext context, {
  required LoanDesk desk,
  required LoanSpec spec,
  required String field,
  required String title,
  String? chosen,
}) {
  final s = S.of(context);
  final account = field == LoanKey.account;
  // A borrower is looked for by who holds the account.
  if (account && desk.byHolder(spec)) {
    return pickBorrower(context, desk: desk, title: title, chosen: chosen);
  }
  return pickAmong(
    context,
    title: title,
    hint: account ? s.finSearchAccounts : s.finSearchPeople,
    find: (text) => desk.parties(spec, field, text),
    chosen: chosen,
    add: account && desk.addsBorrowers
        ? PartyAdd(
            title: s.finNewBorrower,
            sub: s.finNewBorrowerSub,
            open: (context) => openNewBorrower(context, desk: desk.borrowers),
          )
        : null,
  );
}

/// Chooses one of the people [find] gives for what is typed.
Future<LoanParty?> pickAmong(
  BuildContext context, {
  required String title,
  required String hint,
  required Future<List<LoanParty>> Function(String text) find,
  String? chosen,
  PartyAdd? add,
}) => Navigator.of(context).push<LoanParty>(
  deckRoute(
    fullscreenDialog: true,
    builder: (_) => _PartyPicker(
      title: title,
      hint: hint,
      find: find,
      chosen: chosen,
      add: add,
    ),
  ),
);

class _PartyPicker extends StatefulWidget {
  const _PartyPicker({
    required this.title,
    required this.hint,
    required this.find,
    this.chosen,
    this.add,
  });

  final String title;
  final String hint;
  final Future<List<LoanParty>> Function(String text) find;
  final String? chosen;
  final PartyAdd? add;

  @override
  State<_PartyPicker> createState() => _PartyPickerState();
}

class _PartyPickerState extends State<_PartyPicker> {
  List<LoanParty>? _found;
  bool _busy = false;
  bool _failed = false;
  String _text = '';
  int _asked = 0;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _find();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _typed(String text) {
    _text = text;
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 350), _find);
  }

  Future<void> _find() async {
    final asked = ++_asked;
    setState(() => _busy = true);
    try {
      final got = await widget.find(_text);
      // An answer to an older search is dropped.
      if (!mounted || asked != _asked) return;
      setState(() {
        _found = got;
        _busy = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || asked != _asked) return;
      setState(() {
        _busy = false;
        _failed = _found == null;
      });
    }
  }

  /// Adds someone new, who is then the one chosen.
  Future<void> _new() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final made = await widget.add!.open(context);
    if (made != null && mounted) Navigator.of(context).pop(made);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final found = _found;
    final add = widget.add;
    final Widget body;
    if (found == null) {
      body = _failed
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Align(
                alignment: Alignment.topCenter,
                child: MoneyRetry(onRetry: _find),
              ),
            )
          : const BonePage(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: BoneRows(count: 8, disc: true),
            );
    } else if (found.isEmpty) {
      final none = DeckEmpty(
        icon: Iconsax.search_normal_1_outline,
        title: s.noMatches,
        top: 56,
      );
      body = add == null
          ? none
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                  child: _AddRow(add: add, onTap: _new),
                ),
                Expanded(child: none),
              ],
            );
    } else {
      final lead = add == null ? 0 : 1;
      body = ListView.builder(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 28),
        itemCount: found.length + lead,
        itemBuilder: (context, i) {
          if (i < lead) return _AddRow(add: add!, onTap: _new);
          final party = found[i - lead];
          final on = party.id == widget.chosen;
          return Semantics(
            button: true,
            selected: on ? true : null,
            child: Tap(
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).pop(party);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: on ? d.sunk : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    PartyDisc(party: party),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            party.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.strong(
                              d,
                            ).copyWith(fontSize: 16, height: 1.3),
                          ),
                          if (party.line.isNotEmpty)
                            Text(
                              party.line,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DeckText.small(d).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (on) ...[
                      const SizedBox(width: 12),
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: d.accent,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: MarkIcon(
                            Mark.check,
                            color: d.onAccent,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
    }
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(close: true, title: widget.title),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: DeckSearch(
                hint: widget.hint,
                busy: _busy && found != null,
                onChanged: _typed,
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// The first row of a list of people: the way to add one who is not
/// on it.
class _AddRow extends StatelessWidget {
  const _AddRow({required this.add, required this.onTap});

  final PartyAdd add;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      child: Tap(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: d.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Iconsax.add_outline,
                  size: 22,
                  color: d.onAccentSoft,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      add.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.strong(
                        d,
                      ).copyWith(fontSize: 16, height: 1.3, color: d.accent),
                    ),
                    Text(
                      add.sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.small(d),
                    ),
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

/// Sets the installment of [draft] by hand. Gives the new installment
/// in minor units, or null when the person thought better of it.
Future<int?> adjustInstallment(
  BuildContext context, {
  required LoanSpec spec,
  required LoanDraft draft,
}) => deckSheet<int>(
  context,
  raw: true,
  (_) => _AdjustSheet(spec: spec, draft: draft),
);

class _AdjustSheet extends StatefulWidget {
  const _AdjustSheet({required this.spec, required this.draft});

  final LoanSpec spec;
  final LoanDraft draft;

  @override
  State<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<_AdjustSheet> {
  late final _field = TextEditingController(
    text: sumText(LoanRules.sums(widget.draft)?.installment, widget.spec.scale),
  );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // The sum is there to be typed over.
    _field.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _field.text.length,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  int? get _typed => sumOf(_field.text, widget.spec.scale);

  void _set() {
    final typed = _typed;
    if (typed == null || typed <= 0) return;
    Navigator.pop(context, typed);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final spec = widget.spec;
    final draft = widget.draft;
    final count = draft.installments ?? 0;
    final typed = _typed;
    final ok = typed != null && typed > 0;
    final made = ok
        ? LoanCalc.manual(
            installment: typed,
            installments: count,
            principal: draft.principal ?? 0,
          )
        : null;
    final formula = LoanRules.calculated(draft);
    final under = made != null && made.amount < (draft.principal ?? 0);
    final figure = TextStyle(
      fontSize: 34,
      height: 1.15,
      fontWeight: FontWeight.w600,
      letterSpacing: -1.1,
      color: d.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Text(label, style: DeckText.body(d).copyWith(color: d.muted)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeckText.strong(
                d,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ],
      ),
    );

    return SheetLayout(
      title: s.finAdjustInstallment,
      subtitle: s.finAdjustCount(count),
      footer: SheetActions(
        primaryFlex: 2,
        secondary: DeckButton(
          label: s.cancel,
          kind: DeckButtonKind.quiet,
          onPressed: () => Navigator.pop(context),
        ),
        primary: DeckButton(label: s.finAdjustSet, onPressed: ok ? _set : null),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            decoration: BoxDecoration(
              color: d.sunk,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: d.accent, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.finEachInstallment, style: DeckText.label(d)),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    if (spec.sign.isNotEmpty && !spec.signAfter) ...[
                      Text(spec.sign, style: figure),
                      if (spec.sign.length > 1) const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: DeckField(
                        controller: _field,
                        focusNode: _focus,
                        hint: '0',
                        style: figure,
                        autocorrect: false,
                        suggestions: false,
                        keyboardType: TextInputType.numberWithOptions(
                          decimal: spec.scale > 1,
                        ),
                        inputFormatters: [
                          SumFormat(Cells.decimals(spec.scale)),
                        ],
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _set(),
                      ),
                    ),
                    if (spec.sign.isNotEmpty && spec.signAfter) ...[
                      const SizedBox(width: 6),
                      Text(spec.sign, style: figure),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: sheetInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                line(s.finTotal, fxMoney(made?.amount)),
                Container(height: 1, color: d.faint),
                line(s.finInterest, fxMoney(made?.interest)),
                const SizedBox(height: 4),
                Text(
                  fxSentences(context, [
                    if (under) s.finAdjustUnder,
                    if (formula != null)
                      s.finAdjustNote(fxMoney(formula.installment)),
                  ]),
                  style: DeckText.small(d).copyWith(height: 1.45),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Says a save went unanswered, and gives the way to find out: [check]
/// is what its button is called. True when the person takes it, false
/// when they would rather go back to the form.
Future<bool> saveUnknown(
  BuildContext context, {
  required String words,
  required String check,
  String? title,
}) async {
  final go = await deckSheet<bool>(
    context,
    (context) {
      final d = Deck.of(context);
      final s = S.of(context);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: sheetInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            HueDisc(icon: Iconsax.info_circle_outline, hue: d.warm, size: 44),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                title ?? s.finSaveUnknownTitle,
                style: DeckText.title(d).copyWith(fontSize: 20),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              words,
              style: DeckText.body(d).copyWith(color: d.muted, height: 1.45),
            ),
            const SizedBox(height: 6),
          ],
        ),
      );
    },
    footer: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeckButton(
          label: check,
          kind: DeckButtonKind.ink,
          onPressed: () => Navigator.pop(context, true),
        ),
        const SizedBox(height: 8),
        DeckButton(
          label: S.of(context).finBackToForm,
          kind: DeckButtonKind.quiet,
          onPressed: () => Navigator.pop(context, false),
        ),
      ],
    ),
  );
  return go == true;
}

/// Asks whether to send [loan] for approval and does it. Null when the
/// person thought better of it.
Future<SaveState?> submitLoan(BuildContext context, Loan loan) =>
    deckSheet<SaveState>(context, raw: true, (_) => _SubmitSheet(loan: loan));

class _SubmitSheet extends StatefulWidget {
  const _SubmitSheet({required this.loan});

  final Loan loan;

  @override
  State<_SubmitSheet> createState() => _SubmitSheetState();
}

class _SubmitSheetState extends State<_SubmitSheet> {
  bool _sending = false;

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    final outcome = await LoanForms.submit(widget.loan.id);
    if (mounted) Navigator.pop(context, outcome.state);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final loan = widget.loan;
    final lines = [
      if (loan.principal != null) (s.finPrincipal, fxMoney(loan.principal)),
      if (loan.amount != null) (s.finTotal, fxMoney(loan.amount)),
    ];
    return PopScope(
      canPop: !_sending,
      child: SheetLayout(
        title: s.finSubmitTitle,
        footer: SheetActions(
          primaryFlex: 2,
          secondary: DeckButton(
            label: s.cancel,
            kind: DeckButtonKind.quiet,
            onPressed: _sending ? null : () => Navigator.pop(context),
          ),
          primary: DeckButton(
            label: s.finSubmit,
            busy: _sending,
            onPressed: _send,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: sheetInset),
              child: LoanWho(loan: loan, line: loan.account),
            ),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: d.sunk,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    for (final (label, value) in lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            Text(
                              label,
                              style: DeckText.body(d).copyWith(color: d.muted),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                value,
                                textAlign: TextAlign.right,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DeckText.strong(d).copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(sheetInset, 12, sheetInset, 4),
              child: Text(
                s.finSubmitNote,
                style: DeckText.small(d).copyWith(height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
