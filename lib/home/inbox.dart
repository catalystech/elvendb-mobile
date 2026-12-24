// Notifications. In this phase they are worked out from what is waiting
// and what is due, each time the page opens; nothing is stored or pushed.
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_page.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/payslip_page.dart';
import 'package:elvendb/apps/hr/self_parts.dart';
import 'package:elvendb/apps/projects/keys.dart';
import 'package:elvendb/apps/projects/task_page.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class InboxPage extends StatelessWidget {
  const InboxPage({super.key, required this.feed});

  final HomeFeed feed;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final b = Deck.brightnessOf(context);
    final empty =
        feed.asks.isEmpty &&
        feed.due.isEmpty &&
        feed.loans.isEmpty &&
        feed.approvals.isEmpty &&
        feed.payslip == null;

    Widget mark(IconData icon, String appId) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Deck.appHue(appId, b).withValues(alpha: .12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 22, color: Deck.appHue(appId, b)),
    );

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: RoundButton(
                icon: Iconsax.arrow_left_2_outline,
                label: s.back,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 12),
              child: Semantics(
                header: true,
                child: Text(s.notifications, style: DeckText.headline(d)),
              ),
            ),
            if (empty)
              Padding(
                padding: const EdgeInsets.all(4),
                child: Text(
                  s.nothingNew,
                  style: DeckText.body(d).copyWith(color: d.muted),
                ),
              ),
            for (final a in feed.asks)
              DeckRow(
                leading: mark(Iconsax.calendar_1_outline, Hr.appId),
                title: a.remote
                    ? s.asksForRemote(a.person, a.days.round())
                    : s.asksForLeave(a.person, HrData.days(a.days), a.days),
                subtitle: [
                  a.type,
                  a.reason,
                ].where((x) => x.isNotEmpty).join(' · '),
                onTap: () => Navigator.of(context).maybePop(),
              ),
            for (final l in feed.approvals)
              DeckRow(
                leading: mark(Iconsax.wallet_3_outline, Fx.appId),
                title: s.finAsksApproval(l.borrower),
                subtitle: [
                  if (l.principal ?? l.amount case final sum?) fxMoney(sum),
                  l.account,
                ].where((x) => x.isNotEmpty).join(' · '),
                onTap: () => Navigator.of(context).pushReplacement(
                  deckRoute(
                    builder: (_) => LoanPage(loanId: l.id, loan: l),
                  ),
                ),
              ),
            if (feed.payslip case final slip?)
              DeckRow(
                leading: mark(Iconsax.receipt_item_outline, Hr.appId),
                title: s.hrPayslipReady(payPeriod(context, slip)),
                subtitle: payWhen(context, slip),
                onTap: () => Navigator.of(context).pushReplacement(
                  deckRoute(builder: (_) => PayslipPage(slip: slip)),
                ),
              ),
            for (final t in feed.due)
              DeckRow(
                leading: mark(Iconsax.note_2_outline, Pm.appId),
                title: t.late ? s.isOverdue(t.title) : s.isDueToday(t.title),
                subtitle: t.project,
                onTap: () => Navigator.of(context).pushReplacement(
                  deckRoute(builder: (_) => TaskPage(taskId: t.id)),
                ),
              ),
            for (final l in feed.loans)
              DeckRow(
                leading: mark(Iconsax.wallet_3_outline, Fx.appId),
                title: l.late
                    ? s.finLoanOverdue(l.borrower)
                    : s.finRepayDue(l.borrower),
                subtitle: [
                  if (l.amount != null) fxMoney(l.amount),
                  l.account,
                ].where((x) => x.isNotEmpty).join(' · '),
                onTap: () => Navigator.of(context).pushReplacement(
                  deckRoute(builder: (_) => LoanPage(loanId: l.id)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
