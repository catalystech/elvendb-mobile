// What the payslip and profile pages share: how dates, states and
// amounts are worded, the switch that covers amounts, and the card of
// labelled lines.
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

const hrWhite = Color(0xFFFFFFFF);

Color hrHue(BuildContext context) =>
    Deck.appHue(Hr.appId, Deck.brightnessOf(context));

/// A day in few words; the year is said only when it is not this one.
String hrDay(BuildContext context, DateTime date, {bool year = false}) {
  final lang = Localizations.localeOf(context).languageCode;
  final near = !year && date.year == SelfRepo.today.year;
  return DateFormat(
    lang == 'zh'
        ? (near ? 'M月d日' : 'yyyy年M月d日')
        : (near ? 'd MMM' : 'd MMM yyyy'),
    lang,
  ).format(date);
}

/// What a payslip is for: the run's name, or the month it falls in
/// where the run could not be read.
String payPeriod(BuildContext context, Payslip slip) {
  if (slip.period.isNotEmpty) return slip.period;
  final when = slip.when;
  if (when == null) return S.of(context).hrPayslip;
  final lang = Localizations.localeOf(context).languageCode;
  return DateFormat(lang == 'zh' ? 'yyyy年M月' : 'MMMM yyyy', lang).format(when);
}

/// A payslip's state in words: the workspace's own where it has them.
String payStatus(S s, Payslip slip) => slip.statusLabel.isNotEmpty
    ? slip.statusLabel
    : switch (slip.state) {
        'paid' => s.hrStatusPaid,
        'approved' => s.statusApproved,
        'draft' => s.hrStatusDraft,
        final other => other,
      };

/// When a payslip was paid, or is to be; empty when no day is known.
String payWhen(BuildContext context, Payslip slip) {
  final s = S.of(context);
  if (slip.paidAt case final at?) return s.hrPaidDate(hrDay(context, at));
  if (slip.payDate case final at?) {
    return slip.state == 'paid'
        ? s.hrPaidDate(hrDay(context, at))
        : s.hrPayDayOn(hrDay(context, at));
  }
  return '';
}

/// The colours a payslip's state is said in on a card: quiet once
/// paid, the accent while approved and waiting, warm while a draft.
(Color, Color) payPill(Deck d, String state) => switch (state) {
  'approved' => (d.accentSoft, d.onAccentSoft),
  'draft' => (d.warmSoft, d.onWarmSoft),
  _ => (d.sunk, d.ink),
};

String employmentWords(S s, String raw, String label) => label.isNotEmpty
    ? label
    : switch (raw) {
        'full-time' => s.hrFullTime,
        'part-time' => s.hrPartTime,
        'contractor' => s.hrContractor,
        'intern' => s.hrIntern,
        final other => other,
      };

String contractWords(S s, Contract c) => c.typeLabel.isNotEmpty
    ? c.typeLabel
    : switch (c.type) {
        'permanent' => s.hrPermanent,
        'fixedTerm' => s.hrFixedTerm,
        'probation' => s.hrProbation,
        'contractor' => s.hrContractor,
        'intern' => s.hrIntern,
        final other => other,
      };

String frequencyWords(S s, Contract c) => c.frequencyLabel.isNotEmpty
    ? c.frequencyLabel
    : switch (c.frequency) {
        'monthly' => s.hrMonthly,
        'biweekly' => s.hrBiweekly,
        'weekly' => s.hrWeekly,
        final other => other,
      };

String attendanceWords(S s, String status) => switch (status) {
  'present' => s.hrAttPresent,
  'late' => s.hrAttLate,
  'absent' => s.hrAttAbsent,
  'leave' => s.hrAttLeave,
  'remote' => s.hrAttRemote,
  'holiday' => s.hrAttHoliday,
  final other => other,
};

/// Amounts can be covered, for reading a payslip with people around.
/// The choice lasts while the app is open and holds on every page.
class PayPrivacy {
  PayPrivacy._();

  static final hidden = ValueNotifier<bool>(false);

  static String of(String amount) =>
      hidden.value && amount.isNotEmpty ? '••••••' : amount;
}

/// An amount of one of HR's currency columns, covered when amounts
/// are. Each column carries its own currency, so every figure names the
/// column it came from; net pay is the one most asked for.
String payMoney(
  int? value, {
  String table = 'payslips',
  String column = 'net',
}) => PayPrivacy.of(SelfRepo.money(table, column, value));

/// An amount of a payslip line.
String lineMoney(int? value) =>
    payMoney(value, table: 'payslipLines', column: 'amount');

/// Net pay for a slab. A role barred from the figure gets a dash where
/// it would be, so the slab does not stand empty.
String netMoney(Payslip slip) => slip.net == null ? '—' : payMoney(slip.net);

/// The round button that covers and uncovers amounts.
class PayEye extends StatelessWidget {
  const PayEye({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    // Listens for itself: a page keeps it as a constant in its head.
    return ValueListenableBuilder<bool>(
      valueListenable: PayPrivacy.hidden,
      builder: (context, hidden, _) => RoundButton(
        icon: hidden ? Iconsax.eye_slash_outline : Iconsax.eye_outline,
        label: hidden ? s.hrShowAmounts : s.hrHideAmounts,
        onPressed: () => PayPrivacy.hidden.value = !hidden,
      ),
    );
  }
}

/// A group of labelled values on one card, a hairline between each.
class FactCard extends StatelessWidget {
  const FactCard(this.lines, {super.key});

  final List<Widget> lines;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Tray(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Column(
        children: [
          for (final (n, line) in lines.indexed) ...[
            if (n > 0) Container(height: 1, color: d.sunk),
            line,
          ],
        ],
      ),
    );
  }
}

/// A label and its value on one line. [strong] is for a total; a line
/// with [onTap] ends in an arrow, or in [mark] when one is given.
class FactLine extends StatelessWidget {
  const FactLine(
    this.label,
    this.value, {
    super.key,
    this.strong = false,
    this.figure = false,
    this.mark,
    this.onTap,
  });

  final String label;
  final String value;
  final bool strong;

  /// The value is an amount: its digits are set to line up with the
  /// lines above and below.
  final bool figure;
  final Widget? mark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final line = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: strong
                    ? DeckText.strong(d)
                    : DeckText.body(d).copyWith(color: d.muted),
              ),
            ),
            const SizedBox(width: 16),
            // A long value (an address) wraps in its own half.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .52,
              ),
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: DeckText.strong(d).copyWith(
                  fontSize: strong ? 16 : 15,
                  fontFeatures: figure
                      ? const [FontFeature.tabularFigures()]
                      : null,
                ),
              ),
            ),
            if (mark != null) ...[const SizedBox(width: 10), mark!],
            if (onTap != null && mark == null) ...[
              const SizedBox(width: 6),
              Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return line;
    return Semantics(
      button: true,
      child: Tap(onTap: onTap, child: line),
    );
  }
}

/// A payslip as a row: what it is for and when it was paid, then what
/// came home.
class PayslipRow extends StatelessWidget {
  const PayslipRow({super.key, required this.slip, required this.onTap});

  final Payslip slip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final when = payWhen(context, slip);
    final (pill, onPill) = payPill(d, slip.state);
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payPeriod(context, slip),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.strong(d).copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 3),
                    if (slip.state == 'paid')
                      Text(
                        when,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d),
                      )
                    else
                      Row(
                        children: [
                          DeckPill(
                            payStatus(s, slip),
                            color: pill,
                            onColor: onPill,
                          ),
                          if (when.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                when,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DeckText.small(d),
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                payMoney(slip.net),
                style: DeckText.strong(d).copyWith(
                  fontSize: 17,
                  letterSpacing: -.3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Said where a person's payslips would be, when their role may not
/// read them.
class PayKept extends StatelessWidget {
  const PayKept({super.key});

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Tray(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 16, 18, 16),
      child: Row(
        children: [
          HueTile(hue: d.muted, icon: Iconsax.lock_1_outline),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.hrPayNoAccess, style: DeckText.strong(d)),
                const SizedBox(height: 2),
                Text(s.hrPayNoAccessSub, style: DeckText.small(d)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
