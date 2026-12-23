// Notifications. In this phase they are worked out from what is waiting
// and what is due, each time the page opens; nothing is stored or pushed.
import 'package:elvendb_mobile/apps/hr/keys.dart';
import 'package:elvendb_mobile/apps/hr/pages/data.dart';
import 'package:elvendb_mobile/apps/projects/keys.dart';
import 'package:elvendb_mobile/apps/projects/task_page.dart';
import 'package:elvendb_mobile/home/feed.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/iconsax.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';

class InboxPage extends StatelessWidget {
  const InboxPage({super.key, required this.feed});

  final HomeFeed feed;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final b = Theme.of(context).brightness;
    final empty = feed.asks.isEmpty && feed.due.isEmpty;

    Widget mark(IconData icon, String appId) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Deck.appHue(appId, b).withValues(alpha: .12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 22, color: Deck.appHue(appId, b)),
    );

    return Scaffold(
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
                title: s.asksForLeave(a.person, HrData.days(a.days)),
                subtitle: [
                  a.type,
                  a.reason,
                ].where((x) => x.isNotEmpty).join(' · '),
                onTap: () => Navigator.of(context).maybePop(),
              ),
            for (final t in feed.due)
              DeckRow(
                leading: mark(Iconsax.task_square_outline, Pm.appId),
                title: t.late ? s.isOverdue(t.title) : s.isDueToday(t.title),
                subtitle: t.project,
                onTap: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => TaskPage(taskId: t.id)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
