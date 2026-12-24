// The pieces the Money pages share: the day's slab, a borrower's disc,
// a loan as a row, and how dates, states and lateness are worded.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

const _white = Color(0xFFFFFFFF);

/// A day in few words; the year is said only when it is not this one.
String fxDay(BuildContext context, DateTime date) {
  final lang = Localizations.localeOf(context).languageCode;
  final near = date.year == fxNow().year;
  return DateFormat(
    lang == 'zh'
        ? (near ? 'M月d日' : 'yyyy年M月d日')
        : (near ? 'd MMM' : 'd MMM yyyy'),
    lang,
  ).format(date);
}

/// A loan's state in words: the workspace's own where it has them.
String loanStatus(S s, Loan loan) => loan.statusLabel.isNotEmpty
    ? loan.statusLabel
    : switch (loan.status) {
        'incomplete' => s.finStatusIncomplete,
        'pending' => s.statusPending,
        'approved' => s.statusApproved,
        'ongoing' => s.finStatusOngoing,
        'overdue' => s.overdue,
        'cleared' => s.finStatusCleared,
        'terminated' => s.finStatusTerminated,
        'rejected' => s.finStatusRejected,
        'archived' => s.finStatusArchived,
        final other => other,
      };

String listName(S s, LoanList list, {bool short = false}) => switch (list) {
  LoanList.due => s.dueToday,
  LoanList.overdue => s.overdue,
  LoanList.highRisk => s.finHighRisk,
  LoanList.defaulted => s.finDefaulted,
  LoanList.delinquent => s.finDelinquent,
  LoanList.approved => short ? s.statusApproved : s.finToDisburse,
  LoanList.pending => short ? s.statusPending : s.finPendingApproval,
};

/// The colour of each step of lateness, mild to grave.
Color lateHue(Deck d, LoanList list) => switch (list) {
  LoanList.overdue =>
    d.isDark ? const Color(0xFFFCD34D) : const Color(0xFFE8A317),
  LoanList.highRisk => d.warm,
  LoanList.defaulted =>
    d.isDark ? const Color(0xFFF87171) : const Color(0xFFC62828),
  LoanList.delinquent => d.isDark ? const Color(0xFFF1F5F9) : d.ink,
  _ => d.muted,
};

/// The colours a loan's state is said in, the same wherever it is
/// said: quiet while it is repaid or waits, the accent once approved,
/// and red only when it is late.
(Color, Color) statusPill(Deck d, String status) {
  final late = d.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
  return switch (status) {
    'overdue' => (late.withValues(alpha: .1), late),
    'approved' => (d.accentSoft, d.onAccentSoft),
    _ => (d.sunk, d.ink),
  };
}

/// The terms the role may read, as label and value.
List<(String, String)> loanTerms(BuildContext context, Loan loan) {
  final s = S.of(context);
  String span(int n, String? unit) => switch (LoanPeriod.byName(unit)) {
    LoanPeriod.week => s.finWeeks(n),
    LoanPeriod.month => s.finMonths(n),
    LoanPeriod.quarter => s.finQuarters(n),
    LoanPeriod.year => s.finYears(n),
  };
  final every = switch (loan.measure) {
    'week' => s.finWeekly,
    'month' => s.finMonthly,
    'quarter' => s.finQuarterly,
    'year' => s.finYearly,
    _ => '',
  };
  return [
    if (loan.principal != null) (s.finPrincipal, fxMoney(loan.principal)),
    if (loan.rate != null)
      (
        s.finAnnualRate,
        [
          FxCalc.percent(loan.rate!),
          if (loan.compounded) s.finCompound,
        ].join(' · '),
      ),
    if (loan.term != null) (s.finTerm, span(loan.term!, loan.unit)),
    if (loan.installments != null)
      (
        s.finInstallments,
        ['${loan.installments}', every].where((x) => x.isNotEmpty).join(' · '),
      ),
    if (loan.installment != null) (s.finInstallment, fxMoney(loan.installment)),
    if (loan.interest != null) (s.finInterest, fxMoney(loan.interest)),
    if (loan.amount != null) (s.finTotal, fxMoney(loan.amount)),
  ];
}

Color fxHue(BuildContext context) =>
    Deck.appHue(Fx.appId, Deck.brightnessOf(context));

/// A figure of money: tabular, tight, and shrunk to fit rather than cut.
class Figure extends StatelessWidget {
  const Figure(this.text, {super.key, required this.size, this.color});

  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontSize: size,
        height: 1.05,
        fontWeight: FontWeight.w600,
        letterSpacing: -size * .035,
        color: color ?? Deck.of(context).ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

/// An icon on a disc tinted with its own colour.
class HueDisc extends StatelessWidget {
  const HueDisc({
    super.key,
    required this.icon,
    required this.hue,
    this.size = 36,
  });

  final IconData icon;
  final Color hue;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: hue.withValues(alpha: Deck.of(context).isDark ? .2 : .1),
      shape: BoxShape.circle,
    ),
    child: Icon(icon, size: size * .52, color: hue),
  );
}

/// The colours a vault's card is cut from, top left to bottom right:
/// deep cuts of the hues the app already uses.
const _tones = [
  (Color(0xFF4F46E5), Color(0xFF312E81)),
  (Color(0xFF0E7490), Color(0xFF164E63)),
  (Color(0xFFA8500B), Color(0xFF74300F)),
  (Color(0xFF475569), Color(0xFF1E293B)),
  (Color(0xFF9D1D5A), Color(0xFF6A1140)),
  (Color(0xFF15803D), Color(0xFF14532D)),
];

/// The tone each vault wears, by its id. A vault keeps the tone its id
/// gives it wherever it comes in the list and whoever is looking; only
/// one that would match the card before it takes the next tone along.
Map<String, int> vaultTones(List<Vault> vaults) {
  final tones = <String, int>{};
  int? last;
  for (final v in vaults) {
    // Not hashCode, which need not be the same from run to run.
    var tone = v.id.codeUnits.fold(7, (h, c) => (h * 31 + c) & 0x3fffffff);
    tone %= _tones.length;
    if (tone == last) tone = (tone + 1) % _tones.length;
    tones[v.id] = last = tone;
  }
  return tones;
}

/// Where a vault's money is kept, as a card says it: the bank and the
/// last four of the account.
String vaultWhere(Vault vault) {
  final digits = vault.accountNumber.replaceAll(RegExp(r'\s'), '');
  return [
    vault.bank,
    if (digits.length > 4)
      '•••• ${digits.substring(digits.length - 4)}'
    else
      digits,
  ].where((x) => x.isNotEmpty).join('  ');
}

/// The face of a vault's card: its tone, with the rings of a safe's
/// dial let faintly into one corner. The same face leads the vault's
/// own page, so the card that was tapped is the one that opens.
class VaultFace extends StatelessWidget {
  const VaultFace({
    super.key,
    required this.tone,
    required this.child,
    this.radius = 24,
    this.raised = false,
  });

  /// Which of the tones: the vault's, from [vaultTones].
  final int tone;
  final Widget child;
  final double radius;

  /// Throws a soft shadow of its own colour (light mode only).
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final (from, to) = _tones[tone % _tones.length];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: raised && !d.isDark
            ? [
                BoxShadow(
                  color: to.withValues(alpha: .26),
                  blurRadius: 22,
                  spreadRadius: -6,
                  offset: const Offset(0, 14),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(painter: _FacePainter(from, to), child: child),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.from, this.to);

  final Color from, to;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [from, to],
        ).createShader(all),
    );
    // The dial: rings about a point just past the top right corner,
    // fading as they widen. The first is wide enough to pass clear of
    // the currency pill that sits in that corner.
    final hub = Offset(size.width - 26, -18);
    for (var i = 0; i < 6; i++) {
      canvas.drawCircle(
        hub,
        92.0 + i * 34,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _white.withValues(alpha: .13 - i * .018),
      );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.from != from || old.to != to;
}

/// Who a loan is to: a person by their initials, a company by a sign.
class BorrowerDisc extends StatelessWidget {
  const BorrowerDisc({super.key, required this.loan, this.size = 44});

  final Loan loan;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!loan.company) return PersonDisc(name: loan.borrower, size: size);
    return HueDisc(
      icon: Iconsax.buildings_outline,
      hue: HueTile.of(loan.borrower, Deck.of(context).isDark),
      size: size,
    );
  }
}

/// Today on the app's dark slab: what falls due, what has come in, and
/// how much of the one the other covers.
class MoneyHero extends StatelessWidget {
  const MoneyHero({super.key, required this.book, this.onTap});

  final LoanBook book;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final quiet = _white.withValues(alpha: .66);
    final rate = book.rate;
    // Most of the day's dues in is good; less wants a look.
    final ring = rate != null && rate >= 80
        ? const Color(0xFF4ADE80)
        : const Color(0xFFFBBF24);

    Widget cell(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: quiet)),
          const SizedBox(height: 4),
          Figure(value, size: 19, color: _white),
        ],
      ),
    );

    return Semantics(
      button: onTap != null,
      child: Tap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
          decoration: BoxDecoration(
            color: d.slab,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.dueToday,
                          style: TextStyle(fontSize: 14, color: quiet),
                        ),
                        const SizedBox(height: 10),
                        Figure(
                          fxMoney(book.amountDue),
                          size: 44,
                          color: _white,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Semantics(
                    label: '${s.finCollectionRate} ${FxCalc.rateText(rate)}',
                    child: ExcludeSemantics(
                      child: SizedBox(
                        width: 84,
                        height: 84,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned.fill(
                              child: DeckRing(
                                value: (rate ?? 0) / 100,
                                strokeWidth: 7,
                                color: ring,
                                backgroundColor: _white.withValues(alpha: .12),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  FxCalc.rateText(rate),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.1,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -.4,
                                    color: _white,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  s.finCollected,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: quiet,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(height: 1, color: _white.withValues(alpha: .1)),
              const SizedBox(height: 14),
              Row(
                children: [
                  cell(s.finCollectedToday, fxMoney(book.collected)),
                  const SizedBox(width: 12),
                  cell(s.finLoansDueLabel, book.said([LoanList.due])),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A loan as a row: who owes, on which account, how much is left (or
/// is asked for, before it is paid out), and when it is or was due.
class LoanRow extends StatelessWidget {
  const LoanRow({super.key, required this.loan, required this.onTap});

  final Loan loan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final now = fxNow();
    final late = d.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
    final overdue = loan.status == 'overdue';
    final due = loan.due, updated = loan.updated;

    // What the date under the name says depends on where the loan is.
    final String when;
    if (loan.status == 'approved' || loan.status == 'pending') {
      when = updated == null
          ? ''
          : loan.status == 'approved'
          ? s.finApprovedOn(fxDay(context, updated))
          : s.finSubmittedOn(fxDay(context, updated));
    } else if (due == null) {
      when = '';
    } else if (overdue) {
      when = [
        s.finDueOn(fxDay(context, due)),
        s.finDaysOverdue(loan.daysLate(now)),
      ].join(' · ');
    } else {
      when = !sameDay(due, now)
          ? s.finDueOn(fxDay(context, due))
          : loan.installment == null
          ? s.dueToday
          : s.finDueTodayAmount(fxMoney(loan.installment));
    }

    final (pill, onPill) = statusPill(d, loan.status);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Surface(
        color: d.card,
        shadows: d.lift,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Tap(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BorrowerDisc(loan: loan),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Expanded(
                            child: Text(
                              loan.borrower,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DeckText.strong(
                                d,
                              ).copyWith(fontSize: 16, height: 1.25),
                            ),
                          ),
                          if (loan.figure != null) ...[
                            const SizedBox(width: 10),
                            Text(
                              fxMoney(loan.figure),
                              style: DeckText.strong(d).copyWith(
                                fontSize: 16,
                                height: 1.25,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (loan.account.isNotEmpty)
                        Text(
                          loan.account,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DeckText.small(d),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              when,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DeckText.small(d).copyWith(
                                color: overdue ? late : d.ink,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          DeckPill(
                            loanStatus(s, loan),
                            color: pill,
                            onColor: onPill,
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
      ),
    );
  }
}

/// Said in place of a part of the page that could not be read, with
/// the way to ask again.
class MoneyRetry extends StatelessWidget {
  const MoneyRetry({super.key, required this.onRetry, this.text});

  final VoidCallback onRetry;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Tray(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      radius: 18,
      child: Row(
        children: [
          HueDisc(icon: Iconsax.info_circle_outline, hue: d.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text ?? s.couldNotLoad,
              style: DeckText.small(d).copyWith(color: d.ink),
            ),
          ),
          Semantics(
            button: true,
            child: Tap(
              onTap: onRetry,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  s.tryAgain,
                  style: DeckText.strong(
                    d,
                  ).copyWith(fontSize: 14, color: d.accent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
