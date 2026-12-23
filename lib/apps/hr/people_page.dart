// People: my own day first (clocking in, leave left), then who is away
// today and everyone who works here.
import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/presence.dart';
import 'package:elvendb/apps/hr/request_leave_page.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

void openRequestLeave(BuildContext context) => Navigator.of(context).push(
  deckRoute(
    fullscreenDialog: true,
    builder: (_) =>
        RequestLeavePage(today: kDemo ? DateTime(2026, 12, 23) : null),
  ),
);

/// Clocks in or out and says so; gives the day as it now stands.
Future<ClockDay?> clockNow(BuildContext context, ClockDay day) async {
  final s = S.of(context);
  HapticFeedback.mediumImpact();
  try {
    final now = await PeopleRepo.clock(day);
    if (kDemo) Demo.clockDay = now;
    if (!context.mounted) return now;
    final at = DateFormat('HH:mm').format(now.left ?? now.cameIn!);
    deckToast(context, now.left == null ? s.clockedIn(at) : s.clockedOut(at));
    return now;
  } catch (_) {
    if (context.mounted) deckToast(context, s.errorMsg);
    return null;
  }
}

class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key});

  @override
  State<PeoplePage> createState() => PeoplePageState();
}

class PeoplePageState extends State<PeoplePage> {
  People? people;
  bool failed = false;
  bool clocking = false;
  String find = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final got = await PeopleRepo.load();
      if (mounted)
        setState(() {
          people = got;
          failed = false;
        });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _clock() async {
    setState(() => clocking = true);
    await clockNow(context, people!.clock!);
    if (!mounted) return;
    clocking = false;
    load();
  }

  void _show(Person p) {
    final s = S.of(context);
    final d = Deck.of(context);
    void copy(String text) {
      Clipboard.setData(ClipboardData(text: text));
      Navigator.pop(context);
      deckToast(context, s.copied);
    }

    deckSheet<void>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          PersonDisc(name: p.name, size: 80),
          const SizedBox(height: 14),
          Text(p.name, style: DeckText.title(d).copyWith(fontSize: 22)),
          const SizedBox(height: 4),
          Text(
            [p.role, p.department].where((x) => x.isNotEmpty).join(' · '),
            textAlign: TextAlign.center,
            style: DeckText.small(d).copyWith(fontSize: 14),
          ),
          const SizedBox(height: 14),
          if (p.email.isNotEmpty)
            DeckRow(
              icon: Iconsax.sms_outline,
              title: p.email,
              onTap: () => copy(p.email),
            ),
          if (p.mobile.isNotEmpty)
            DeckRow(
              icon: Iconsax.call_outline,
              title: p.mobile,
              onTap: () => copy(p.mobile),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final p = people;
    final lang = Localizations.localeOf(context).languageCode;
    final term = find.trim().toLowerCase();

    return SafeArea(
      bottom: false,
      child: DeckRefresh(
        color: d.accent,
        backgroundColor: d.card,
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            Semantics(
              header: true,
              child: Text(s.people, style: DeckText.headline(d)),
            ),
            if (p == null)
              Padding(
                padding: const EdgeInsets.only(top: 140),
                child: failed
                    ? Center(
                        child: Text(s.couldNotLoad, style: DeckText.small(d)),
                      )
                    : const DeckLoading(),
              )
            else ...[
              const SizedBox(height: 18),
              if (!p.linked)
                Text(
                  s.notLinkedMsg,
                  style: DeckText.body(d).copyWith(color: d.muted),
                ),
              if (p.everyone.isNotEmpty)
                PresenceTray(people: p, busy: clocking, onClock: _clock),
              if (p.kinds.isNotEmpty) ...[
                const SizedBox(height: 12),
                _LeaveCard(
                  kinds: p.kinds,
                  onRequest: () => openRequestLeave(context),
                ),
              ],
              DeckSection(
                s.awayToday,
                trailing: p.away.isEmpty ? null : '${p.away.length}',
              ),
              if (p.away.isEmpty)
                Text(
                  s.everyoneIn,
                  style: DeckText.body(d).copyWith(color: d.muted),
                )
              else
                SizedBox(
                  height: 96,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: p.away.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 18),
                    itemBuilder: (context, i) {
                      final a = p.away[i];
                      return GestureDetector(
                        onTap: () => _show(a),
                        child: Column(
                          children: [
                            PersonDisc(name: a.name, size: 52),
                            const SizedBox(height: 6),
                            Text(
                              a.name,
                              style: DeckText.strong(d).copyWith(fontSize: 13),
                            ),
                            Text(
                              s.untilDay(
                                DateFormat('EEE', lang).format(a.awayUntil!),
                              ),
                              style: DeckText.small(d).copyWith(fontSize: 12),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              DeckSection(s.directory, trailing: '${p.everyone.length}'),
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: d.sunk,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(
                      Iconsax.search_normal_1_outline,
                      size: 20,
                      color: d.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DeckField(
                        onChanged: (v) => setState(() => find = v),
                        style: TextStyle(fontSize: 15, color: d.ink),
                        hint: s.searchPeople,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              for (final e in p.everyone)
                if (term.isEmpty ||
                    [
                      e.name,
                      e.role,
                      e.department,
                      e.email,
                    ].any((v) => v.toLowerCase().contains(term)))
                  DeckRow(
                    leading: PersonDisc(name: e.name, size: 44),
                    title: e.name,
                    subtitle: [
                      e.role,
                      e.department,
                    ].where((x) => x.isNotEmpty).join(' · '),
                    trailing: e.awayUntil == null
                        ? null
                        : Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: d.sunk,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              s.away,
                              style: DeckText.small(d).copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                    onTap: () => _show(e),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Leave left, by type, on the accent: each bar is as full as what
/// remains of the year's allowance.
class _LeaveCard extends StatelessWidget {
  const _LeaveCard({required this.kinds, required this.onRequest});

  final List<LeaveKind> kinds;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final on = d.isDark ? d.ink : const Color(0xFFFFFFFF);
    final shown = [
      for (final k in kinds)
        if (k.limited) k,
    ].take(4).toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
      decoration: BoxDecoration(
        color: d.accent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.leaveBalance,
                  style: TextStyle(
                    fontSize: 14,
                    color: on.withValues(alpha: .85),
                  ),
                ),
              ),
              Tap(
                onTap: onRequest,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    s.requestLeave,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: d.isDark ? d.accent : d.onAccentSoft,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final k in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, right: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: on.withValues(alpha: .14)),
                    ),
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: (k.left / k.allowance).clamp(.0, 1.0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: on.withValues(alpha: .2),
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              k.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: on,
                              ),
                            ),
                          ),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: HrData.days(k.left),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      '  ${s.ofTotal(HrData.days(k.allowance))}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: on.withValues(alpha: .8),
                                  ),
                                ),
                              ],
                            ),
                            style: TextStyle(
                              color: on,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
