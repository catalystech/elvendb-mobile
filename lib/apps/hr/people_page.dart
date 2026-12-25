// People: my own day first (clocking in, leave left), then who is away
// today and everyone who works here.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/remote_page.dart';
import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/payslips_page.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/person_page.dart';
import 'package:elvendb/apps/hr/presence.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/apps/hr/request_leave_page.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/paged.dart';
import 'package:elvendb/ui/paged_parts.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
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

/// Clocks in or out and says so; gives the day as it now stands. Where
/// the workspace fences its sites the phone is first asked where it is,
/// and a refusal is explained with what can be done about it.
/// One check-in at a time, wherever in the app it was started from.
bool _clocking = false;

Future<ClockDay?> clockNow(BuildContext context, ClockDay day) async {
  if (_clocking) return null;
  _clocking = true;
  try {
    return await _clockNow(context, day);
  } finally {
    _clocking = false;
  }
}

Future<ClockDay?> _clockNow(BuildContext context, ClockDay day) async {
  final s = S.of(context);
  HapticFeedback.mediumImpact();
  try {
    final me = kDemo ? 'demo' : await Hr.myEmployeeId();
    if (me == null) throw StateError('not linked');
    Checked checked;
    while (true) {
      checked = await CheckIn.decide(
        me,
        onLocating: () {
          if (context.mounted) deckToast(context, s.locating);
        },
      );
      if (checked.allowed) break;
      if (!context.mounted) return null;
      final next = await showRefusal(context, checked);
      if (!context.mounted) return null;
      if (next == 'remote') {
        await openRemote(context);
        return null;
      }
      if (next != 'retry') return null;
    }
    final now = await PeopleRepo.clock(day, checked: checked);
    if (kDemo) Demo.clockDay = now;
    if (!context.mounted) return now;
    final at = DateFormat('HH:mm').format(now.left ?? now.cameIn!);
    final said = now.left == null ? s.clockedIn(at) : s.clockedOut(at);
    final where = switch (checked.decision?.via) {
      CheckVia.site => now.place,
      CheckVia.exempt => s.remoteWork,
      _ => null,
    };
    deckToast(context, where == null ? said : '$said · $where');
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

  /// Everyone who works here, a page at a time, by name.
  late final _directory = PagedController<Person>(
    initial: const PageAsk(),
    load: PeopleRepo.directory,
    // The table also holds those who have left, so its count is only
    // word of a change; the total is asked for.
    live: PeopleRepo.directoryLive,
    count: PeopleRepo.directoryCount,
  );

  @override
  void initState() {
    super.initState();
    PeopleRepo.latest.addListener(_adopt);
    _directory.addListener(_redraw);
    _directory.start();
    load();
  }

  void _redraw() {
    if (!mounted) return;
    setState(() {});
    // The list is a different height now.
    _lookSoon();
  }

  bool _looking = false;

  /// Looks once the frame is laid out: word of a scroll comes before
  /// the rows have moved.
  void _lookSoon() {
    if (_looking) return;
    _looking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _looking = false;
      _look();
    });
  }

  final _list = GlobalKey();

  /// The directory is on screen, so its pager is too. The page holds
  /// more than the directory, and a pager over the rest of it would
  /// turn pages nobody is looking at.
  bool _listed = false;

  void _look() {
    if (!mounted) return;
    final port = context.findRenderObject() as RenderBox?;
    final box = _list.currentContext?.findRenderObject() as RenderBox?;
    var seen = false;
    if (port != null && box != null && box.attached) {
      final top = box.localToGlobal(Offset.zero, ancestor: port).dy;
      // A couple of rows in from either end.
      seen = top < port.size.height - 220 && top + box.size.height > 160;
    }
    if (seen != _listed) setState(() => _listed = seen);
  }

  /// A pull reads everything on the page again, the directory too.
  Future<void> _refresh() {
    PeopleRepo.directoryAgain();
    return Future.wait([load(), _directory.refresh()]);
  }

  @override
  void dispose() {
    _directory.dispose();
    PeopleRepo.latest.removeListener(_adopt);
    super.dispose();
  }

  /// A read made elsewhere (clocking in from Me, Home reading again)
  /// is shown here too.
  void _adopt() {
    final got = PeopleRepo.latest.value;
    if (mounted && got != null && !identical(got, people)) {
      setState(() => people = got);
    }
  }

  Future<void> load() async {
    try {
      final got = await PeopleRepo.load();
      if (mounted) {
        setState(() {
          people = got;
          failed = false;
        });
      }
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

  /// A person's page; back from it the list is read again.
  Future<void> _show(Person p) async {
    await openPerson(context, p);
    load();
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final p = people;
    final lang = Localizations.localeOf(context).languageCode;
    final known = {for (final e in p?.everyone ?? const <Person>[]) e.id: e};

    return SafeArea(
      bottom: false,
      child: PagedFloat<Person>(
        controller: _directory,
        show: _listed,
        // The tab bar is under the page, not over it.
        bottom: 12,
        child: NotificationListener<ScrollNotification>(
          onNotification: (_) {
            _lookSoon();
            return false;
          },
          child: DeckRefresh(
            color: d.accent,
            backgroundColor: d.card,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                24,
                20,
                24,
                // The last people scroll clear of the pager.
                24 + (PagedFloat.paging(_directory) ? PagedFloat.room : 0),
              ),
              children: [
                Semantics(
                  header: true,
                  child: Text(s.people, style: DeckText.headline(d)),
                ),
                if (p == null)
                  failed
                      ? Padding(
                          padding: const EdgeInsets.only(top: 140),
                          child: Center(
                            child: Text(
                              s.couldNotLoad,
                              style: DeckText.small(d),
                            ),
                          ),
                        )
                      : const Shimmer(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(height: 18),
                              // Who is in, then the leave that is left.
                              BoneCard(
                                radius: 22,
                                padding: EdgeInsets.all(20),
                                height: 149,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Bone(width: 72, height: 38, radius: 10),
                                    SizedBox(height: 10),
                                    Bone(width: 180, height: 10, radius: 5),
                                    Spacer(),
                                    Bone(width: 268, height: 36, radius: 18),
                                    Spacer(),
                                    Bone(width: 200, height: 10, radius: 5),
                                  ],
                                ),
                              ),
                              SizedBox(height: 12),
                              BoneCard(
                                radius: 22,
                                padding: EdgeInsets.all(20),
                                height: 217,
                                child: BoneRows(
                                  count: 3,
                                  leading: false,
                                  sub: false,
                                  trailing: true,
                                ),
                              ),
                              SizedBox(height: 12),
                              BoneTiles(height: 147),
                            ],
                          ),
                        )
                else
                  ...arrive([
                    const SizedBox(height: 18),
                    if (!p.linked)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          s.notLinkedMsg,
                          textAlign: TextAlign.center,
                          style: DeckText.body(d).copyWith(color: d.muted),
                        ),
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
                    // A role that may not read payslips is not offered them:
                    // the profile then takes the row to itself.
                    if (p.linked && !SelfRepo.access.payslips) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        button: true,
                        child: Tap(
                          onTap: () => openMyProfile(context),
                          child: Tray(
                            radius: 18,
                            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                            child: Row(
                              children: [
                                PersonDisc(
                                  name:
                                      Core.instance.current?.displayName ?? '',
                                  size: 44,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.hrMyProfile,
                                        style: DeckText.strong(
                                          d,
                                        ).copyWith(fontSize: 16),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        s.hrProfileSub,
                                        style: DeckText.small(d),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Iconsax.arrow_right_3_outline,
                                  size: 18,
                                  color: d.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ] else if (p.linked) ...[
                      const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _MineTile(
                                lead: PersonDisc(
                                  name:
                                      Core.instance.current?.displayName ?? '',
                                  size: 44,
                                ),
                                title: s.hrMyProfile,
                                sub: s.hrProfileSub,
                                onTap: () => openMyProfile(context),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MineTile(
                                lead: HueTile(
                                  hue: d.accent,
                                  icon: Iconsax.receipt_item_outline,
                                ),
                                title: s.hrMyPayslips,
                                sub: s.hrPayslipsSub,
                                onTap: () => openMyPayslips(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (p.linked && CheckIn.canAsk) ...[
                      const SizedBox(height: 12),
                      Tap(
                        onTap: () => openRemote(context),
                        child: Tray(
                          radius: 18,
                          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                          child: Row(
                            children: [
                              HueTile(
                                hue: d.accent,
                                icon: Iconsax.location_outline,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.remoteWork,
                                      style: DeckText.strong(
                                        d,
                                      ).copyWith(fontSize: 16),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      s.remoteWorkSub,
                                      style: DeckText.small(d),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Iconsax.arrow_right_3_outline,
                                size: 18,
                                color: d.muted,
                              ),
                            ],
                          ),
                        ),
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
                                    style: DeckText.strong(
                                      d,
                                    ).copyWith(fontSize: 13),
                                  ),
                                  Text(
                                    s.untilDay(
                                      DateFormat(
                                        'EEE',
                                        lang,
                                      ).format(a.awayUntil!),
                                    ),
                                    style: DeckText.small(
                                      d,
                                    ).copyWith(fontSize: 12),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    DeckSection(
                      s.directory,
                      // The directory's own count once it has one; a search
                      // says how many it found under its field instead.
                      trailing: switch (_directory.ask.searching
                          ? null
                          : _directory.span.total) {
                        final n? => countText(n, plus: _directory.span.plus),
                        null => null,
                      },
                    ),
                    PagedSection<Person>(
                      key: _list,
                      controller: _directory,
                      skeleton: const BoneRows(count: 6, disc: true),
                      inset: 0,
                      // A turned page comes to rest under its heading.
                      lead: 44,
                      searchHint: PeopleRepo.searchable ? s.searchPeople : null,
                      empty: DeckEmpty(
                        icon: Iconsax.people_outline,
                        title: s.noPeople,
                        top: 40,
                      ),
                      itemBuilder: (context, listed) {
                        // Who is away or in today comes from the read at the
                        // top of the page, laid over the directory's row.
                        final e = known[listed.id] ?? listed;
                        return DeckRow(
                          key: ValueKey(e.id),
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
                        );
                      },
                    ),
                  ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A way into something of the person's own: their profile, their
/// payslips.
class _MineTile extends StatelessWidget {
  const _MineTile({
    required this.lead,
    required this.title,
    required this.sub,
    required this.onTap,
  });

  final Widget lead;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Tray(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  lead,
                  const Spacer(),
                  Icon(Iconsax.arrow_right_3_outline, size: 18, color: d.muted),
                ],
              ),
              const SizedBox(height: 14),
              Text(title, style: DeckText.strong(d).copyWith(fontSize: 16)),
              const SizedBox(height: 2),
              Text(sub, style: DeckText.small(d)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Leave left, by type: each bar is as full as what remains of the
/// year's allowance.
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
    ].take(4).toList();
    return Tray(
      color: d.accentSoft,
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.leaveBalance,
                  style: DeckText.strong(d).copyWith(color: d.onAccentSoft),
                ),
              ),
              Tap(
                onTap: onRequest,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: d.slab,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    s.requestLeave,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFFFFFFF),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final k in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, right: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(
                        color: d.onAccentSoft.withValues(alpha: .07),
                      ),
                    ),
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: k.allowance > 0
                            ? (k.left / k.allowance).clamp(.0, 1.0)
                            : 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: d.card,
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              k.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DeckText.body(d),
                            ),
                          ),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: HrData.days(k.left),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -.4,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      '  ${s.ofTotal(HrData.days(k.allowance))}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: d.muted,
                                  ),
                                ),
                              ],
                            ),
                            style: TextStyle(
                              color: d.ink,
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
