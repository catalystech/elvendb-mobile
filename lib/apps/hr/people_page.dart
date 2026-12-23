// People: my own day first (clocking in, leave left), then who is away
// today and everyone who works here.
import 'package:elvendb_mobile/apps/hr/leave_repo.dart';
import 'package:elvendb_mobile/apps/hr/pages/data.dart';
import 'package:elvendb_mobile/apps/hr/people_repo.dart';
import 'package:elvendb_mobile/apps/hr/request_leave_page.dart';
import 'package:elvendb_mobile/dev/demo.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/iconsax.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

void openRequestLeave(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute(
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
      child: RefreshIndicator(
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
              if (p.clock != null)
                ClockCard(day: p.clock!, busy: clocking, onPressed: _clock),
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
                      child: TextField(
                        onChanged: (v) => setState(() => find = v),
                        style: TextStyle(fontSize: 15, color: d.ink),
                        decoration: InputDecoration(
                          hintText: s.searchPeople,
                          hintStyle: TextStyle(color: d.muted),
                          border: InputBorder.none,
                          isCollapsed: true,
                        ),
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

/// The signed-in person's day on the ink: in, out, and the button for
/// whichever comes next.
class ClockCard extends StatelessWidget {
  const ClockCard({
    super.key,
    required this.day,
    required this.onPressed,
    this.busy = false,
  });

  final ClockDay day;
  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final t = DateFormat('HH:mm');
    final done = day.left != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 14, 16),
      decoration: BoxDecoration(
        color: dark ? d.card : d.ink,
        borderRadius: BorderRadius.circular(24),
        border: dark ? Border.all(color: d.faint) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.myDay,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFA9B4C6),
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Text(
                    done
                        ? '${t.format(day.cameIn!)} – ${t.format(day.left!)}'
                        : day.cameIn != null
                        ? s.inSince(t.format(day.cameIn!))
                        : s.notClockedIn,
                    key: ValueKey('${day.cameIn}${day.left}'),
                    style: const TextStyle(
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.4,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (done)
            Text(
              s.doneForToday,
              style: const TextStyle(fontSize: 13, color: Color(0xFFCBD5E1)),
            )
          else
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: busy ? null : onPressed,
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  alignment: Alignment.center,
                  child: Text(
                    day.cameIn == null ? s.clockIn : s.clockOut,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Deck.light.ink,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Leave left, by type, and the way to ask for some.
class _LeaveCard extends StatelessWidget {
  const _LeaveCard({required this.kinds, required this.onRequest});

  final List<LeaveKind> kinds;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final shown = [
      for (final k in kinds)
        if (k.limited) k,
    ].take(3).toList();
    return DeckCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shown.isNotEmpty) ...[
            Text(
              s.daysLeftLabel,
              style: DeckText.label(d).copyWith(fontSize: 12),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final k in shown)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        HrData.days(k.left),
                        style: TextStyle(
                          fontSize: 28,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.8,
                          color: d.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        k.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DeckText.small(d).copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Spacer(),
              Material(
                color: d.accentSoft,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: onRequest,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    child: Text(
                      s.requestLeave,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: d.onAccentSoft,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
