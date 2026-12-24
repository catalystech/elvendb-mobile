// The rows of what waits on a person, and the answering of a request:
// shared by Home's tray and the Needs you page, so both ask the same
// questions before a request is approved.
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/leave_actions.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_inbox.dart';
import 'package:elvendb/home/feed.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

/// Answers a request for the page it is mixed into. One at a time:
/// while an answer is on its way the other rows are locked.
mixin Answering<T extends StatefulWidget> on State<T> {
  /// The request being answered, and which answer: 'approve' or
  /// 'decline'. [deciding] is null when none is on its way.
  String? busyId;
  String? deciding;

  /// [ask] has been answered: it leaves the page's list.
  void answered(LeaveAsk ask);

  Future<void> decide(LeaveAsk ask, bool approve) async {
    final s = S.of(context);
    if (deciding != null) return;
    busyId = ask.id;
    final row = ask.row;
    if (row != null && approve && !ask.remote) {
      setState(() => deciding = 'approve');
      final over = await LeaveActions.overBalance(row);
      if (!mounted) return;
      if (over != null) {
        final go = await confirm(
          s.leaveOverBalance(HrData.days(over.$1), HrData.days(over.$2)),
        );
        if (!mounted) return;
        if (!go) return setState(() => deciding = null);
      }
    }
    setState(() => deciding = approve ? 'approve' : 'decline');
    final outcome = row == null
        ? LeaveOutcome.done
        : await LeaveActions.decide(
            row,
            approve ? 'approved' : 'rejected',
            table: ask.remote ? Geofence.remoteRequests : LeaveActions.key,
          );
    if (!mounted) return;
    switch (outcome) {
      case LeaveOutcome.done:
        // The demo keeps what was answered, so it stays answered.
        if (kDemo) DemoInbox.answered(ask.id);
        deciding = null;
        answered(ask);
        deckToast(context, approve ? s.leaveApproved : s.leaveDeclined);
      case LeaveOutcome.ownRequest:
        setState(() => deciding = null);
        deckToast(context, s.ownLeaveMsg);
      case LeaveOutcome.failed:
        setState(() => deciding = null);
        deckToast(context, s.errorMsg);
    }
  }

  Future<bool> confirm(String msg) async {
    final d = Deck.of(context);
    final s = S.of(context);
    final go = await deckSheet<bool>(
      context,
      (context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(msg, style: DeckText.body(d).copyWith(fontSize: 17)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: DeckButton(
                    label: s.cancel,
                    kind: DeckButtonKind.quiet,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DeckButton(
                    label: s.approve,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return go == true;
  }
}

/// A request waiting on this person: who, what, and the two answers.
class AskRow extends StatelessWidget {
  const AskRow({
    super.key,
    required this.ask,
    required this.deciding,
    required this.locked,
    required this.onDecide,
  });

  final LeaveAsk ask;
  final String? deciding;
  final bool locked;
  final ValueChanged<bool> onDecide;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final fmt = DateFormat(lang == 'zh' ? 'M月d日' : 'd MMM', lang);
    final from = ask.from, to = ask.to;
    final dates = from == null
        ? ''
        : to == null || sameDay(from, to)
        ? fmt.format(from)
        : '${fmt.format(from)} – ${fmt.format(to)}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          PersonDisc(name: ask.person, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ask.person,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.strong(
                    d,
                  ).copyWith(fontSize: 16, height: 1.25),
                ),
                if (dates.isNotEmpty)
                  Text(
                    dates,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.small(d).copyWith(color: d.ink),
                  ),
                Text(
                  [
                    ask.remote ? S.of(context).remoteWork : ask.type,
                    ask.reason,
                  ].where((x) => x.isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.small(d),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          RoundAction(
            label: s.decline,
            busy: deciding == 'decline',
            size: 40,
            onPressed: locked ? null : () => onDecide(false),
            child: MarkIcon(Mark.cross, color: d.ink, size: 16),
          ),
          const SizedBox(width: 8),
          RoundAction(
            label: s.approve,
            filled: true,
            busy: deciding == 'approve',
            size: 40,
            color: d.slab,
            onPressed: locked ? null : () => onDecide(true),
            child: MarkIcon(
              Mark.check,
              color: const Color(0xFFFFFFFF),
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}

/// A loan waiting on this person's approval: who asks and for how much.
/// It opens the loan; nothing is approved from here.
class LoanAskRow extends StatelessWidget {
  const LoanAskRow({super.key, required this.loan, required this.onTap});

  final Loan loan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final sum = loan.principal ?? loan.amount;
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              BorrowerDisc(loan: loan),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loan.borrower,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.strong(
                        d,
                      ).copyWith(fontSize: 16, height: 1.25),
                    ),
                    Text(
                      [
                        if (sum != null) fxMoney(sum),
                        s.finLoanToApprove,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DeckText.small(d).copyWith(
                        color: d.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    // The account has the line to itself: its number
                    // is what tells two loans apart.
                    if (loan.account.isNotEmpty)
                      Text(
                        loan.account,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Level with the two round answers of the rows above.
              SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Iconsax.arrow_right_3_outline,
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
