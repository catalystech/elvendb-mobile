// What Home's search is drawn with: a result's row, drawn for its
// kind; the card the best match stands on; a borrower's loans in a
// sheet; and what the card's buttons do.
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apps/finaxt/borrower_picker.dart' show Marked;
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_actions.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/loan_form_page.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/loan_sheets.dart';
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/work_page.dart' show lateColor, workToday;
import 'package:elvendb/apps/projects/work_repo.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/file_view.dart';
import 'package:elvendb/base/flat.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/home/search_parse.dart';
import 'package:elvendb/home/search_rank.dart';
import 'package:elvendb/home/search_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/storage.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher_string.dart';

String kindWord(S s, HitKind kind) => switch (kind) {
  HitKind.borrower => s.sxBorrower,
  HitKind.loan => s.sxLoan,
  HitKind.employee => s.sxEmployee,
  HitKind.task => s.sxTask,
  HitKind.project => s.sxProject,
  HitKind.file => s.sxFile,
  HitKind.record => s.sxRecord,
  HitKind.action => s.sxAction,
  HitKind.page => s.sxGoTo,
};

String scopeWord(S s, SearchScope scope) => switch (scope) {
  SearchScope.people => s.people,
  SearchScope.loans => s.finLoans,
  SearchScope.tasks => s.sxTasks,
  SearchScope.files => s.files,
  SearchScope.records => s.recordsLabel,
  SearchScope.actions => s.sxActions,
};

String doLabel(S s, DoId id) => switch (id) {
  DoId.newLoan => s.finNewLoan,
  DoId.recordPayment => s.finRecordPayment,
  DoId.requestLeave => s.requestLeave,
  DoId.clockIn => s.clockIn,
  DoId.clockOut => s.clockOut,
  DoId.remoteWork => s.remoteWork,
  DoId.upload => s.sxUpload,
  DoId.askAi => s.sxAskAi,
  DoId.goNeeds => s.needsYou,
  DoId.goLoans => s.finLoans,
  DoId.goMoney => s.money,
  DoId.goWork => s.work,
  DoId.goPeople => s.people,
  DoId.goTables => s.tables,
  DoId.goFiles => s.storage,
  DoId.goProfile => s.hrMyProfile,
  DoId.goPayslips => s.hrMyPayslips,
  DoId.goLanguage => s.language,
  DoId.goDark => s.darkMode,
  DoId.goAbout => s.aboutElven,
};

IconData doIcon(DoId id) => switch (id) {
  DoId.newLoan => Iconsax.add_outline,
  DoId.recordPayment => Iconsax.wallet_1_outline,
  DoId.requestLeave => Iconsax.calendar_1_outline,
  DoId.clockIn => Iconsax.login_outline,
  DoId.clockOut => Iconsax.logout_outline,
  DoId.remoteWork => Iconsax.location_outline,
  DoId.upload => Iconsax.document_upload_outline,
  DoId.askAi => Iconsax.magic_star_outline,
  DoId.goNeeds => Iconsax.tick_circle_outline,
  DoId.goLoans => Iconsax.wallet_1_outline,
  DoId.goMoney => Iconsax.wallet_1_outline,
  DoId.goWork => Iconsax.note_2_outline,
  DoId.goPeople => Iconsax.profile_2user_outline,
  DoId.goTables => Iconsax.grid_1_outline,
  DoId.goFiles => Iconsax.folder_2_outline,
  DoId.goProfile => Iconsax.personalcard_outline,
  DoId.goPayslips => Iconsax.receipt_item_outline,
  DoId.goLanguage => Iconsax.translate_outline,
  DoId.goDark => Iconsax.moon_outline,
  DoId.goAbout => Iconsax.info_circle_outline,
};

/// The app a thing to do belongs to, for its colour; none for the
/// phone's own pages.
String? doApp(DoId id) => switch (id) {
  DoId.newLoan ||
  DoId.recordPayment ||
  DoId.goLoans ||
  DoId.goMoney => Fx.appId,
  DoId.requestLeave ||
  DoId.clockIn ||
  DoId.clockOut ||
  DoId.remoteWork ||
  DoId.goPeople ||
  DoId.goProfile ||
  DoId.goPayslips => Hr.appId,
  DoId.goWork => Pm.appId,
  _ => null,
};

String _whyLabel(S s, Why why) => switch (why.field) {
  WhyField.mobile => s.finMobile,
  WhyField.account => s.sxWhyAccount,
  WhyField.email => s.email,
  WhyField.post => s.sxPost,
  WhyField.department => s.hrDepartment,
  WhyField.project => s.sxProject,
  WhyField.folder => s.sxFile,
  null => why.label ?? '',
};

String _day(BuildContext context, DateTime date) => fxDay(context, date);

/// The small word over a result that says what it is.
class KindLabel extends StatelessWidget {
  const KindLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Text(
      text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 10.5,
        height: 1.35,
        fontWeight: FontWeight.w600,
        letterSpacing: .5,
        color: d.muted.withValues(alpha: .85),
      ),
    );
  }
}

/// "Mobile: 138 0013 8000", the part that was typed lit up.
class WhyLine extends StatelessWidget {
  const WhyLine(this.why, {super.key, required this.query});

  final Why why;
  final String query;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final label = _whyLabel(s, why);
    return Row(
      children: [
        if (label.isNotEmpty)
          Text(s.sxWhy(label, ''), maxLines: 1, style: FlatText.sub(d)),
        Flexible(
          child: Marked(
            why.text,
            query: query,
            style: FlatText.sub(d).copyWith(color: d.ink),
          ),
        ),
      ],
    );
  }
}

/// One result, drawn for what it is.
class HitRow extends StatelessWidget {
  const HitRow({
    super.key,
    required this.hit,
    required this.query,
    required this.onTap,
    this.rule = true,
    this.plain = false,
    this.dark,
    this.onDark,
  });

  /// No word over it saying what it is: for a list of one kind.
  final bool plain;

  final Hit hit;
  final String query;
  final VoidCallback onTap;
  final bool rule;

  /// For the dark mode row: how it stands, and the switch's own tap.
  final bool? dark;
  final ValueChanged<bool>? onDark;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final b = Deck.brightnessOf(context);
    String join(Iterable<String> parts) =>
        parts.where((x) => x.isNotEmpty).join(' · ');

    Widget leading;
    var label = kindWord(s, hit.kind);
    var sub = '';
    Widget? trailing;
    switch (hit.item) {
      case final Holder h:
        leading = PartyFace(
          name: h.name,
          company: h.company,
          face: h.face,
          firmId: h.firmId,
        );
        sub = join([
          if (h.company && h.owner.isNotEmpty) h.owner else h.mobile,
          h.accounts.length == 1
              ? LoanForms.grouped(h.accounts.single.number)
              : s.sxAccounts(h.accounts.length),
        ]);
      case final Loan l:
        leading = HueTile(
          hue: Deck.appHue(Fx.appId, b),
          icon: Iconsax.wallet_1_outline,
        );
        label = join([label, l.account]);
        final late = l.daysLate(fxNow());
        sub = join([
          if (l.figure != null)
            l.unowed ? fxMoney(l.figure) : s.sxOwed(fxMoney(l.figure)),
          // How late says when it was due; both would not fit.
          if (l.due != null && !l.unowed && late <= 0)
            s.dueOn(_day(context, l.due!)),
        ]);
        final (bg, fg) = statusPill(d, l.status);
        trailing = DeckPill(
          late > 0 ? s.sxDaysLate(late) : loanStatus(s, l),
          color: bg,
          onColor: fg,
        );
      case final Person p:
        leading = PersonDisc(name: p.name, size: 44);
        sub = join([p.role, p.department]);
        if (p.awayUntil != null) {
          trailing = DeckPill(s.away, color: d.warmSoft, onColor: d.onWarmSoft);
        }
      case final WorkTask t:
        leading = HueTile(
          hue: Deck.appHue(Pm.appId, b),
          icon: Iconsax.note_2_outline,
        );
        label = join([label, t.project]);
        sub = t.due == null
            ? ''
            : Cells.sentence(s.dueOn(_day(context, t.due!)));
        if (t.open && t.bucket(workToday()) == 'late') {
          final late = lateColor(context);
          trailing = DeckPill(
            s.overdue,
            color: late.withValues(alpha: .1),
            onColor: late,
          );
        }
      case final WorkProject p:
        leading = HueTile(
          hue: Deck.appHue(Pm.appId, b),
          icon: Iconsax.task_square_outline,
        );
        sub = join([
          '${p.progress}%',
          if (p.due != null) s.dueOn(_day(context, p.due!)),
        ]);
      case final ElvenFile f:
        leading = FileGlyph(file: f);
        sub = join([Cells.bytes(f.size), _day(context, f.$createdAt)]);
      case RecordHit(:final table, :final row):
        final name = table.name.trim();
        leading = HueTile(
          hue: HueTile.of(table.$id, d.isDark),
          letter: name.isEmpty
              ? '?'
              : String.fromCharCode(name.runes.first).toUpperCase(),
        );
        label = join([label, name]);
        sub = recordLine(table, row, hit.title, yes: s.yes, no: s.no);
      case final DoId id:
        final app = doApp(id);
        leading = HueTile(
          hue: app == null ? d.muted : Deck.appHue(app, b),
          icon: doIcon(id),
        );
        trailing = id == DoId.goDark && dark != null && onDark != null
            ? DeckSwitch(value: dark!, onChanged: onDark!)
            : const FlatChevron();
      default:
        leading = const SizedBox(width: FlatRow.tile);
    }

    final why = hit.why;
    return FlatRow(
      rule: rule,
      onTap: onTap,
      leading: leading,
      trailing: trailing,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (!plain) ...[KindLabel(label), const SizedBox(height: 1)],
          Marked(hit.title, query: query, style: FlatText.title(d)),
          if (why != null)
            WhyLine(why, query: query)
          else if (sub.isNotEmpty)
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FlatText.sub(d),
            ),
        ],
      ),
    );
  }
}

/// The first couple of things a record says besides its name.
String recordLine(
  DBTable table,
  aw.Row row,
  String title, {
  String yes = 'Yes',
  String no = 'No',
}) {
  final named = {...?table.displayName};
  final facts = <String>[];
  for (final c in TablesRepo.readable(table)) {
    if (facts.length == 2) break;
    if (named.contains(c.key)) continue;
    if (Cells.isFile(c) || Cells.isLongText(c) || c is ColumnBoolean) continue;
    final text = Cells.text(c, row.data[c.key], yes: yes, no: no);
    if (text.isEmpty || text == title) continue;
    facts.add(text);
  }
  return facts.join(' · ');
}

/// What something opened from the search is kept as.
Opened openedOf(Hit hit) {
  String join(Iterable<String> parts) =>
      parts.where((x) => x.isNotEmpty).join(' · ');
  final (line, data) = switch (hit.item) {
    final Holder h => (h.mobile, Opened.ofHolder(h)),
    final Loan l => (
      l.account,
      <String, dynamic>{
        'company': l.company,
        'face': ?l.face,
        'firm': ?l.firmId,
      },
    ),
    final Person p => (join([p.role, p.department]), const <String, dynamic>{}),
    final WorkTask t => (t.project, const <String, dynamic>{}),
    final WorkProject p => ('', <String, dynamic>{'progress': p.progress}),
    final ElvenFile f => (
      Cells.bytes(f.size),
      <String, dynamic>{'ext': f.ext, 'mime': ?f.mime},
    ),
    RecordHit(:final table, :final row) => (
      table.name.trim(),
      <String, dynamic>{'table': table.$id, 'row': row.$id},
    ),
    _ => ('', const <String, dynamic>{}),
  };
  return Opened(
    kind: hit.kind,
    id: hit.id,
    title: hit.title,
    line: line,
    data: data,
  );
}

/// Something opened before, in the list shown before anything is typed.
class OpenedRow extends StatelessWidget {
  const OpenedRow({
    super.key,
    required this.item,
    required this.onTap,
    required this.onRemove,
    this.rule = true,
  });

  final Opened item;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final b = Deck.brightnessOf(context);
    final data = item.data;
    final Widget leading = switch (item.kind) {
      HitKind.borrower => PartyFace(
        name: item.title,
        company: data['company'] == true,
        face: data['face'] is String ? data['face'] as String : null,
      ),
      HitKind.loan => HueTile(
        hue: Deck.appHue(Fx.appId, b),
        icon: Iconsax.wallet_1_outline,
      ),
      HitKind.employee => PersonDisc(name: item.title, size: 44),
      HitKind.task => HueTile(
        hue: Deck.appHue(Pm.appId, b),
        icon: Iconsax.note_2_outline,
      ),
      HitKind.project => HueTile(
        hue: Deck.appHue(Pm.appId, b),
        icon: Iconsax.task_square_outline,
      ),
      HitKind.file => HueTile(
        hue: d.muted,
        icon: Iconsax.document_text_outline,
      ),
      _ => HueTile(
        hue: HueTile.of('${data['table'] ?? item.title}', d.isDark),
        letter: item.line.isEmpty
            ? '?'
            : String.fromCharCode(item.line.runes.first).toUpperCase(),
      ),
    };
    return FlatRow(
      rule: rule,
      onTap: onTap,
      leading: leading,
      action: RemoveButton(label: s.sxRemove(item.title), onTap: onRemove),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlatText.title(d),
          ),
          const SizedBox(height: 1),
          Text(
            [
              kindWord(s, item.kind),
              item.line,
            ].where((x) => x.isNotEmpty).join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FlatText.sub(d),
          ),
        ],
      ),
    );
  }
}

/// The small cross that takes one thing off a list.
class RemoveButton extends StatelessWidget {
  const RemoveButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        // The cross ends on the page's margin; the tap reaches past it.
        child: Container(
          width: 40,
          height: 44,
          alignment: Alignment.centerRight,
          child: MarkIcon(
            Mark.cross,
            size: 13,
            color: d.muted.withValues(alpha: .7),
          ),
        ),
      ),
    );
  }
}

// ── what the best match's buttons do ────────────────────────────

class SearchActs {
  SearchActs._();

  static Future<void> _launch(BuildContext context, String url) async {
    var ok = false;
    try {
      ok = await launchUrlString(url);
    } catch (_) {}
    if (!ok && context.mounted) deckToast(context, S.of(context).sxNoCall);
  }

  static String _dial(String mobile) =>
      mobile.replaceAll(RegExp(r'[^\d+]'), '');

  static Future<void> call(BuildContext context, String mobile) =>
      _launch(context, 'tel:${_dial(mobile)}');

  static Future<void> message(BuildContext context, String mobile) =>
      _launch(context, 'sms:${_dial(mobile)}');

  /// Whether a payment can be recorded on [loan] as far as its state
  /// says; the loan's own page has the last word.
  static bool payable(Loan loan) => FxPay.mayPay(
    status: loan.status,
    seesLoans: true,
    addsTransactions: true,
  );

  /// Opens the payment sheet for the loan [id], read afresh first.
  static Future<void> pay(BuildContext context, String id) async {
    final s = S.of(context);
    try {
      final detail = await MoneyRepo.loan(id);
      if (!context.mounted) return;
      if (!detail.canPay || !detail.funded) {
        // Its page says what stands in the way.
        await Navigator.of(
          context,
        ).push(deckRoute(builder: (_) => LoanPage(loanId: id)));
        return;
      }
      final ended = await recordPayment(context, detail);
      if (!context.mounted) return;
      if (ended == PayState.done) deckToast(context, s.finPayRecorded);
      if (ended == PayState.already) deckToast(context, s.finAlreadyDone);
    } catch (_) {
      if (context.mounted) deckToast(context, s.errorMsg);
    }
  }

  /// A new loan for [holder]: theirs from the start when they have one
  /// account, else the form asks which.
  static Future<void> newLoan(BuildContext context, Holder holder) =>
      openNewLoan(
        context,
        borrower: holder.accounts.length == 1
            ? Holders.party(holder, holder.accounts.single)
            : null,
      );
}

/// A label over a figure.
class _Fig extends StatelessWidget {
  const _Fig(this.label, this.value, {this.color});

  final String label;

  /// Null while it is being read.
  final String? value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DeckText.small(d).copyWith(fontSize: 12),
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 22,
          child: value == null
              ? const Align(
                  alignment: Alignment.centerLeft,
                  child: Shimmer(child: Bone(width: 56, height: 12, radius: 4)),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value!,
                    maxLines: 1,
                    style: DeckText.strong(d).copyWith(
                      fontSize: 16,
                      height: 1.3,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures(this.figures);

  final List<_Fig> figures;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, f) in figures.indexed) ...[
          if (i > 0) ...[
            Container(
              width: 1,
              height: 34,
              margin: const EdgeInsets.only(right: 14, top: 3),
              color: d.ink.withValues(alpha: d.isDark ? .12 : .08),
            ),
          ],
          Expanded(
            child: Padding(padding: const EdgeInsets.only(right: 10), child: f),
          ),
        ],
      ],
    );
  }
}

class _Act {
  const _Act(this.label, this.run);

  final String label;
  final Future<void> Function() run;
}

/// Up to three buttons: the first is the one meant and takes the room,
/// the others are as wide as their word.
class _Acts extends StatefulWidget {
  const _Acts(this.acts);

  final List<_Act> acts;

  @override
  State<_Acts> createState() => _ActsState();
}

class _ActsState extends State<_Acts> {
  int? _busy;

  Future<void> _run(int i) async {
    if (_busy != null) return;
    HapticFeedback.selectionClick();
    setState(() => _busy = i);
    try {
      await widget.acts[i].run();
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    Widget button(int i) {
      final first = i == 0;
      final fg = first ? d.onAccent : d.ink;
      final face = Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: first ? d.accent : d.sunk,
          borderRadius: BorderRadius.circular(12),
        ),
        child: _busy == i
            ? SizedBox(
                width: 16,
                height: 16,
                child: DeckRing(strokeWidth: 2, color: fg),
              )
            : Text(
                widget.acts[i].label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
      );
      return Semantics(
        button: true,
        label: widget.acts[i].label,
        child: Tap(onTap: () => _run(i), child: face),
      );
    }

    return Row(
      children: [
        for (var i = 0; i < widget.acts.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          // Two share the row; of three, the first takes what is left.
          if (i == 0 || widget.acts.length == 2)
            Expanded(child: button(i))
          else
            button(i),
        ],
      ],
    );
  }
}

/// What a borrower owes, as far as it could be read.
class BorrowerSums {
  const BorrowerSums(this.loans);

  final List<Loan> loans;

  /// Those with money still out.
  List<Loan> get out => [
    for (final l in loans)
      if (!l.unowed) l,
  ];

  /// What is owed across them; null when any one's cannot be read.
  int? get owed {
    var sum = 0;
    for (final l in out) {
      final b = l.balance;
      if (b == null) return null;
      sum += b;
    }
    return sum;
  }

  /// The soonest due date among them.
  DateTime? get nextDue {
    DateTime? first;
    for (final l in out) {
      final due = l.due;
      if (due != null && (first == null || due.isBefore(first))) first = due;
    }
    return first;
  }

  /// The loans a payment can be recorded on.
  List<Loan> get payable => [
    for (final l in loans)
      if (SearchActs.payable(l)) l,
  ];
}

/// The best match on a card: who or what it is, two or three figures
/// the app already has, and what can be done with it at once.
class BestCard extends StatefulWidget {
  const BestCard({
    super.key,
    required this.hit,
    required this.query,
    required this.access,
    required this.onOpen,
  });

  final Hit hit;
  final String query;
  final SearchAccess access;
  final VoidCallback onOpen;

  @override
  State<BestCard> createState() => _BestCardState();
}

class _BestCardState extends State<BestCard> {
  BorrowerSums? _sums;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(BestCard old) {
    super.didUpdateWidget(old);
    if (old.hit.key != widget.hit.key) {
      _sums = null;
      _failed = false;
      _read();
    }
  }

  Future<void> _read() async {
    final h = widget.hit.item;
    if (h is! Holder) return;
    final key = widget.hit.key;
    try {
      final loans = await HomeSearch.desk.loansOf([
        for (final a in h.accounts) a.id,
      ]);
      if (mounted && key == widget.hit.key) {
        setState(() => _sums = BorrowerSums(loans));
      }
    } catch (_) {
      if (mounted && key == widget.hit.key) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final hit = widget.hit;
    final can = widget.access;
    String join(Iterable<String> parts) =>
        parts.where((x) => x.isNotEmpty).join(' · ');

    Widget face;
    String line;
    var figures = <_Fig>[];
    var acts = <_Act>[];
    switch (hit.item) {
      case final Holder h:
        face = PartyFace(
          name: h.name,
          company: h.company,
          face: h.face,
          firmId: h.firmId,
          size: 48,
        );
        // The number is a tap away on Call; the line stays whole.
        line = join([
          s.sxBorrower,
          if (h.company) h.owner,
          s.sxAccounts(h.accounts.length),
        ]);
        final sums = _sums;
        String? told(String? Function(BorrowerSums) of) =>
            _failed ? '–' : (sums == null ? null : of(sums) ?? '–');
        figures = [
          _Fig(s.sxOwes, told((x) => x.owed == null ? null : fxMoney(x.owed))),
          _Fig(
            s.finNextDue,
            told((x) => x.nextDue == null ? null : _day(context, x.nextDue!)),
          ),
          _Fig(s.sxOpenLoans, told((x) => '${x.loans.length}')),
        ];
        final payable = sums?.payable ?? const <Loan>[];
        acts = [
          if (can.pay && payable.isNotEmpty)
            _Act(
              s.finRecordPayment,
              () => payable.length == 1
                  ? SearchActs.pay(context, payable.single.id)
                  : openBorrower(context, h, access: can, paying: true),
            ),
          if (can.newLoan)
            _Act(s.finNewLoan, () => SearchActs.newLoan(context, h)),
          if (h.mobile.isNotEmpty)
            _Act(s.sxCall, () => SearchActs.call(context, h.mobile)),
        ];
      case final Loan l:
        face = BorrowerDisc(loan: l, size: 48);
        line = join([s.sxLoan, l.account]);
        final late = l.daysLate(fxNow());
        figures = [
          if (!l.unowed && l.balance != null)
            _Fig(s.sxOwes, fxMoney(l.balance))
          else if (l.principal != null)
            _Fig(s.finPrincipal, fxMoney(l.principal)),
          if (l.due != null && !l.unowed)
            _Fig(s.finNextDue, _day(context, l.due!)),
          _Fig(
            s.sxStatus,
            late > 0 ? s.sxDaysLate(late) : loanStatus(s, l),
            color: late > 0 ? lateColor(context) : null,
          ),
        ];
        final mobile = l.mobile ?? '';
        acts = [
          if (can.pay && SearchActs.payable(l))
            _Act(s.finRecordPayment, () => SearchActs.pay(context, l.id)),
          if (mobile.isNotEmpty) ...[
            _Act(s.sxCall, () => SearchActs.call(context, mobile)),
            _Act(s.sxMessage, () => SearchActs.message(context, mobile)),
          ],
        ];
      case final Person p:
        face = PersonDisc(name: p.name, size: 48);
        line = join([s.sxEmployee, p.mobile.isNotEmpty ? p.mobile : p.email]);
        // Whether they are in is said only of those some page has read
        // today's attendance for.
        final read =
            HomeSearch.desk.peopleNow?.everyone.any((x) => x.id == p.id) ??
            false;
        figures = [
          if (p.role.isNotEmpty) _Fig(s.sxPost, p.role),
          if (p.department.isNotEmpty) _Fig(s.hrDepartment, p.department),
          if (p.awayUntil != null)
            _Fig(s.today, s.away, color: d.onWarmSoft)
          else if (read && p.cameIn)
            _Fig(s.today, s.inToday),
        ];
        acts = [
          if (p.mobile.isNotEmpty) ...[
            _Act(s.sxCall, () => SearchActs.call(context, p.mobile)),
            _Act(s.sxMessage, () => SearchActs.message(context, p.mobile)),
          ],
        ];
      default:
        return const SizedBox();
    }

    return Tray(
      radius: 18,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            child: Tap(
              onTap: widget.onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        face,
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Marked(
                                hit.title,
                                query: widget.query,
                                style: DeckText.strong(d).copyWith(
                                  fontSize: 18,
                                  height: 1.3,
                                  letterSpacing: -.3,
                                ),
                              ),
                              const SizedBox(height: 1),
                              if (hit.why case final why?)
                                WhyLine(why, query: widget.query)
                              else
                                Text(
                                  line,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FlatText.sub(d),
                                ),
                            ],
                          ),
                        ),
                        const FlatChevron(),
                      ],
                    ),
                    if (figures.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _Figures(figures),
                    ],
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
          if (acts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _Acts(acts.take(3).toList()),
            ),
        ],
      ),
    );
  }
}

/// A borrower's loans in a sheet: what they owe, and each loan to open.
/// With [paying], the loans are those a payment can be recorded on and
/// choosing one opens the payment.
Future<void> openBorrower(
  BuildContext context,
  Holder holder, {
  required SearchAccess access,
  bool paying = false,
}) {
  final s = S.of(context);
  return deckSheet<void>(
    context,
    title: paying ? s.sxChooseLoan : holder.name,
    subtitle: paying
        ? holder.name
        : [
            if (holder.company) holder.owner else holder.mobile,
            s.sxAccounts(holder.accounts.length),
          ].where((x) => x.isNotEmpty).join(' · '),
    (context) => _BorrowerLoans(holder: holder, access: access, paying: paying),
  );
}

class _BorrowerLoans extends StatefulWidget {
  const _BorrowerLoans({
    required this.holder,
    required this.access,
    required this.paying,
  });

  final Holder holder;
  final SearchAccess access;
  final bool paying;

  @override
  State<_BorrowerLoans> createState() => _BorrowerLoansState();
}

class _BorrowerLoansState extends State<_BorrowerLoans> {
  BorrowerSums? _sums;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    try {
      final loans = await HomeSearch.desk.loansOf([
        for (final a in widget.holder.accounts) a.id,
      ]);
      if (mounted) setState(() => _sums = BorrowerSums(loans));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final sums = _sums;
    final h = widget.holder;
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Text(
          s.errorMsg,
          textAlign: TextAlign.center,
          style: DeckText.small(d).copyWith(fontSize: 14),
        ),
      );
    }
    if (sums == null) {
      return const Shimmer(child: BoneRows(count: 3));
    }
    final loans = widget.paying ? sums.payable : sums.loans;
    final can = widget.access;
    final acts = [
      if (!widget.paying && can.pay && sums.payable.isNotEmpty)
        _Act(s.finRecordPayment, () async {
          final nav = Navigator.of(context);
          final root = nav.context;
          if (sums.payable.length == 1) {
            nav.pop();
            await SearchActs.pay(root, sums.payable.single.id);
          } else {
            nav.pop();
            await openBorrower(root, h, access: can, paying: true);
          }
        }),
      if (!widget.paying && can.newLoan)
        _Act(s.finNewLoan, () async {
          final nav = Navigator.of(context);
          final root = nav.context;
          nav.pop();
          await SearchActs.newLoan(root, h);
        }),
      if (!widget.paying && h.mobile.isNotEmpty)
        _Act(s.sxCall, () => SearchActs.call(context, h.mobile)),
    ];
    // In line with the sheet's own title.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: _body(context, sums, loans, acts),
    );
  }

  Widget _body(
    BuildContext context,
    BorrowerSums sums,
    List<Loan> loans,
    List<_Act> acts,
  ) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.paying) ...[
          _Figures([
            _Fig(s.sxOwes, sums.owed == null ? '–' : fxMoney(sums.owed)),
            _Fig(
              s.finNextDue,
              sums.nextDue == null ? '–' : _day(context, sums.nextDue!),
            ),
            _Fig(s.sxOpenLoans, '${sums.loans.length}'),
          ]),
          if (acts.isNotEmpty) ...[
            const SizedBox(height: 16),
            _Acts(acts.take(3).toList()),
          ],
          const SizedBox(height: 10),
        ],
        if (loans.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Text(
              s.sxNoOpenLoans,
              textAlign: TextAlign.center,
              style: DeckText.small(d).copyWith(fontSize: 14),
            ),
          ),
        for (final (i, l) in loans.indexed)
          HitRow(
            hit: HomeSearch.loanHit(l, ''),
            query: '',
            rule: i > 0 || !widget.paying,
            onTap: () {
              final nav = Navigator.of(context);
              final root = nav.context;
              nav.pop();
              if (widget.paying) {
                SearchActs.pay(root, l.id);
              } else {
                nav.push(
                  deckRoute(
                    builder: (_) => LoanPage(loanId: l.id, loan: l),
                  ),
                );
              }
            },
          ),
      ],
    );
  }
}

/// A short date for a chip: "5 Jan", "1月5日".
String chipDay(BuildContext context, DateTime date) {
  final lang = Localizations.localeOf(context).languageCode;
  final near = date.year == workToday().year;
  return DateFormat(
    lang == 'zh'
        ? (near ? 'M月d日' : 'yyyy年M月d日')
        : (near ? 'd MMM' : 'd MMM yyyy'),
    lang,
  ).format(date);
}
