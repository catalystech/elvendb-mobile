// A person at work: who they are on the slab, how to reach them, then
// leave, this month's attendance, contract and pay, each only where the
// one looking may read it. Opened for the signed-in person it is "My
// profile" and adds what is personal to them.
import 'package:elvendb/apps/hr/leave_repo.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/payslip_page.dart';
import 'package:elvendb/apps/hr/payslips_page.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/self.dart';
import 'package:elvendb/apps/hr/self_parts.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

Future<void> openMyProfile(BuildContext context) =>
    Navigator.of(context).push(deckRoute(builder: (_) => const PersonPage()));

/// Opens a colleague from the directory; [person] is shown at once and
/// read again behind it.
Future<void> openPerson(BuildContext context, Person person) =>
    Navigator.of(context).push(
      deckRoute(
        builder: (_) => PersonPage(id: person.id, listed: person),
      ),
    );

class PersonPage extends StatefulWidget {
  const PersonPage({super.key, this.id, this.listed});

  /// The employee to show; the signed-in person when null.
  final String? id;

  /// The person as the directory had them, with whether they are in.
  final Person? listed;

  @override
  State<PersonPage> createState() => _PersonPageState();
}

class _PersonPageState extends State<PersonPage> {
  Profile? _p;
  bool _failed = false;
  bool _unlinked = false;

  /// The ID number is uncovered.
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _load();
    PayPrivacy.hidden.addListener(_redraw);
  }

  @override
  void dispose() {
    PayPrivacy.hidden.removeListener(_redraw);
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final got = await SelfRepo.person(widget.id);
      if (!mounted) return;
      setState(() {
        _p = got ?? _p;
        _unlinked = got == null;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = _p == null);
    }
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    deckToast(context, S.of(context).copied);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final p = _p;
    final listed = widget.listed;
    // A role barred from the name columns still has the name the
    // directory listed.
    final name = p == null || p.name.isEmpty ? listed?.name ?? '' : p.name;
    final lang = Localizations.localeOf(context).languageCode;

    final List<Widget> children;
    if (p == null) {
      children = [
        if (listed != null)
          _Who(
            name: listed.name,
            position: listed.role,
            cells: [
              if (listed.department.isNotEmpty)
                (s.hrDepartment, listed.department),
            ],
          ),
        if (_unlinked)
          DeckEmpty(
            icon: Iconsax.profile_circle_outline,
            title: s.hrNotLinked,
            sub: s.notLinkedMsg,
            top: 72,
          )
        else if (_failed)
          DeckEmpty(
            icon: Iconsax.info_circle_outline,
            title: s.couldNotLoad,
            top: 72,
          )
        else
          Shimmer(
            child: BoneDetail(slab: listed == null, slabHeight: 180, facts: 3),
          ),
      ];
    } else {
      final served = p.hired == null
          ? null
          : HrSelf.served(p.hired!, SelfRepo.today);
      final gone = p.status.isNotEmpty && p.status != 'active';
      final pills = [
        if (gone)
          DeckPill(
            p.statusLabel.isNotEmpty ? p.statusLabel : p.status,
            color: const Color(0xFFFFC4B8).withValues(alpha: .16),
            onColor: const Color(0xFFFFC4B8),
          ),
        if (!p.own && listed?.awayUntil != null)
          DeckPill(
            sameDay(listed!.awayUntil, SelfRepo.today)
                ? s.awayToday
                : s.hrAwayUntil(
                    DateFormat('EEE', lang).format(listed.awayUntil!),
                  ),
            color: const Color(0xFFFFC4B8).withValues(alpha: .16),
            onColor: const Color(0xFFFFC4B8),
          )
        else if (!p.own && listed?.cameIn == true)
          DeckPill(
            s.inToday,
            color: hrWhite.withValues(alpha: .14),
            onColor: hrWhite,
          ),
      ];
      final work = [
        if (p.manager.isNotEmpty)
          FactLine(
            s.hrManager,
            p.manager,
            onTap: p.managerId == null
                ? null
                : () => Navigator.of(context).push(
                    deckRoute(builder: (_) => PersonPage(id: p.managerId)),
                  ),
          ),
        if (p.type.isNotEmpty)
          FactLine(s.hrEmployment, employmentWords(s, p.type, p.typeLabel)),
        if (p.workMode.isNotEmpty)
          FactLine(
            s.hrWorkMode,
            p.workModeLabel.isNotEmpty
                ? p.workModeLabel
                : switch (p.workMode) {
                    'onsite' => s.hrOnSite,
                    'remote' => s.hrRemote,
                    final other => other,
                  },
          ),
        if (p.hired != null)
          FactLine(s.hrHired, hrDay(context, p.hired!, year: true)),
      ];
      final kinds = [
        for (final k in p.kinds ?? const <LeaveKind>[])
          if (k.limited || k.used > 0) k,
      ];
      final contract = p.contract;
      final slips = p.slips;

      children = [
        _Who(
          name: name,
          position: p.position,
          pills: pills,
          cells: [
            if (p.department.isNotEmpty) (s.hrDepartment, p.department),
            if (p.number.isNotEmpty) (s.hrEmployeeNo, p.number),
            if (served case (final y, final m)? when y + m > 0)
              (
                s.hrWithUs,
                y > 0 && m > 0
                    ? s.hrServedYM(y, m)
                    : y > 0
                    ? s.hrServedY(y)
                    : s.hrServedM(m),
              ),
          ],
        ),
        if (p.email.isNotEmpty || p.mobile.isNotEmpty) ...[
          const SizedBox(height: 12),
          FactCard([
            if (p.mobile.isNotEmpty)
              _Reach(
                icon: Iconsax.call_outline,
                text: p.mobile,
                onTap: () => _copy(p.mobile),
              ),
            if (p.email.isNotEmpty)
              _Reach(
                icon: Iconsax.sms_outline,
                text: p.email,
                onTap: () => _copy(p.email),
              ),
          ]),
        ],
        if (work.isNotEmpty) ...[DeckSection(s.hrWork), FactCard(work)],
        if (kinds.isNotEmpty) ...[
          DeckSection(s.leaveBalance),
          Tray(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
            child: Column(
              children: [
                for (final (n, k) in kinds.indexed) ...[
                  if (n > 0) Container(height: 1, color: d.sunk),
                  _LeaveLine(kind: k),
                ],
              ],
            ),
          ),
        ],
        if (p.days != null) ...[
          DeckSection(s.hrAttendanceMonth),
          _Month(days: p.days!, today: SelfRepo.today),
        ],
        if (contract != null) ...[
          DeckSection(s.hrContract),
          FactCard([
            FactLine(
              s.hrContractType,
              contractWords(s, contract),
              mark: contract.status.isEmpty || contract.status == 'active'
                  ? null
                  : DeckPill(
                      contract.statusLabel.isNotEmpty
                          ? contract.statusLabel
                          : switch (contract.status) {
                              'draft' => s.hrStatusDraft,
                              'ended' => s.hrEnded,
                              final other => other,
                            },
                    ),
            ),
            if (contract.from != null)
              FactLine(
                s.hrContractTerm,
                contract.to == null
                    ? s.hrSince(hrDay(context, contract.from!, year: true))
                    : '${hrDay(context, contract.from!, year: true)} – '
                          '${hrDay(context, contract.to!, year: true)}',
              ),
            if (contract.salary != null)
              FactLine(
                s.hrBasicPay,
                payMoney(contract.salary, table: 'contracts', column: 'salary'),
              ),
            if (contract.frequency.isNotEmpty)
              FactLine(s.hrPayFrequency, frequencyWords(s, contract)),
          ]),
        ],
        if (slips != null && slips.isNotEmpty) ...[
          DeckSection(s.hrPayslips),
          Tray(
            padding: const EdgeInsets.fromLTRB(18, 2, 12, 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (n, slip) in slips.indexed) ...[
                  if (n > 0) Container(height: 1, color: d.sunk),
                  PayslipRow(
                    slip: slip,
                    onTap: () => Navigator.of(context).push(
                      deckRoute(
                        builder: (_) => PayslipPage(
                          slip: slip,
                          all: slips,
                          name: p.own ? null : name,
                        ),
                      ),
                    ),
                  ),
                ],
                if (p.own) ...[
                  Container(height: 1, color: d.sunk),
                  Semantics(
                    button: true,
                    child: Tap(
                      onTap: () => openMyPayslips(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          s.seeAll,
                          style: DeckText.strong(d).copyWith(color: d.accent),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ] else if (p.own && slips == null) ...[
          DeckSection(s.hrPayslips),
          const PayKept(),
        ],
        if (p.personal) ...[
          DeckSection(s.hrPersonal),
          FactCard([
            if (p.dob != null)
              FactLine(s.hrDob, hrDay(context, p.dob!, year: true)),
            if (p.gender.isNotEmpty)
              FactLine(
                s.hrGender,
                p.genderLabel.isNotEmpty
                    ? p.genderLabel
                    : switch (p.gender) {
                        'male' => s.hrMale,
                        'female' => s.hrFemale,
                        final other => other,
                      },
              ),
            if (p.idNumber.isNotEmpty)
              FactLine(
                p.idTypeLabel.isNotEmpty
                    ? p.idTypeLabel
                    : switch (p.idType) {
                        'nationalID' => s.hrNationalId,
                        'passport' => s.hrPassport,
                        _ => s.hrIdNumber,
                      },
                _shown ? p.idNumber : HrSelf.masked(p.idNumber),
                mark: Icon(
                  _shown ? Iconsax.eye_slash_outline : Iconsax.eye_outline,
                  size: 20,
                  color: d.muted,
                ),
                onTap: () => setState(() => _shown = !_shown),
              ),
            if (p.address.isNotEmpty) FactLine(s.hrAddress, p.address),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              p.own ? s.hrPersonalNote : s.hrPersonalNoteHr,
              style: DeckText.small(d),
            ),
          ),
        ],
      ];
    }

    final money =
        p != null &&
        (p.contract?.salary != null || (p.slips?.isNotEmpty ?? false));
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(
              // One's own page says so, however it was reached.
              title: widget.id == null || p?.own == true ? s.hrMyProfile : null,
              actions: [if (money) const PayEye()],
            ),
            Expanded(
              child: DeckRefresh(
                color: d.accent,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The person on the slab: disc, name and position, what is true of
/// them today, and under a rule the few facts that place them.
class _Who extends StatelessWidget {
  const _Who({
    required this.name,
    this.position = '',
    this.pills = const [],
    this.cells = const [],
  });

  final String name;
  final String position;
  final List<Widget> pills;
  final List<(String, String)> cells;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final quiet = hrWhite.withValues(alpha: .66);
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      decoration: BoxDecoration(
        color: d.slab,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonDisc(name: name, size: 64, solid: true),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 24,
                          height: 1.15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.5,
                          color: hrWhite,
                        ),
                      ),
                    ),
                    if (position.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        position,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, color: quiet),
                      ),
                    ],
                    if (pills.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: pills),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (cells.isNotEmpty) ...[
            const SizedBox(height: 20),
            Container(height: 1, color: hrWhite.withValues(alpha: .1)),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (n, (label, value)) in cells.indexed) ...[
                  if (n > 0) const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: quiet),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          value,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            color: hrWhite,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A way to reach the person. No dialler or mail app is wired into the
/// phone app yet, so a tap copies, and the mark says so.
class _Reach extends StatelessWidget {
  const _Reach({required this.icon, required this.text, required this.onTap});

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: true,
      label: S.of(context).hrCopy(text),
      excludeSemantics: true,
      child: Tap(
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              Icon(icon, size: 22, color: d.ink),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.strong(d).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Icon(Iconsax.copy_outline, size: 18, color: d.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// One kind of leave: what is left of the year's days as a figure and
/// a bar, or for a kind without a limit, the days taken.
class _LeaveLine extends StatelessWidget {
  const _LeaveLine({required this.kind});

  final LeaveKind kind;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final spent = kind.limited && kind.left <= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  kind.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DeckText.body(d),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                HrData.days(kind.limited ? kind.left : kind.used),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -.5,
                  color: spent ? d.onWarmSoft : d.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                kind.limited
                    ? s.hrDaysLeftOf(HrData.days(kind.allowance))
                    : s.hrDaysTaken,
                style: DeckText.small(d).copyWith(fontSize: 12.5),
              ),
            ],
          ),
          if (kind.limited) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: DeckBar(
                value: (kind.left / kind.allowance).clamp(0, 1).toDouble(),
                minHeight: 5,
                color: spent ? d.warm : d.accent,
                backgroundColor: d.faint,
              ),
            ),
            const SizedBox(height: 3),
          ],
        ],
      ),
    );
  }
}

/// The month as a calendar, each recorded day tinted by what it was,
/// with the count of each kind under it.
class _Month extends StatelessWidget {
  const _Month({required this.days, required this.today});

  final List<DayMark> days;
  final DateTime today;

  /// The tint of a day and the colour of its figure.
  static (Color, Color) _tint(BuildContext context, String status) {
    final d = Deck.of(context);
    final hue = hrHue(context);
    final amber = d.isDark ? const Color(0xFFFCD34D) : const Color(0xFFB7791F);
    final red = d.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
    return switch (status) {
      'present' => (hue.withValues(alpha: .16), d.ink),
      'remote' => (d.accentSoft, d.onAccentSoft),
      'late' => (amber.withValues(alpha: .2), d.ink),
      'leave' => (d.warmSoft, d.onWarmSoft),
      'absent' => (red.withValues(alpha: .12), red),
      _ => (d.sunk, d.muted),
    };
  }

  /// The colour that stands for a kind of day in the count.
  static Color _dot(BuildContext context, String status) {
    final d = Deck.of(context);
    return switch (status) {
      'present' => hrHue(context),
      'remote' => d.accent,
      'late' => d.isDark ? const Color(0xFFFCD34D) : const Color(0xFFE8A317),
      'leave' => d.warm,
      'absent' => d.isDark ? const Color(0xFFF87171) : const Color(0xFFC62828),
      _ => d.muted.withValues(alpha: .5),
    };
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final first = DateTime(today.year, today.month);
    final count = DateTime(today.year, today.month + 1, 0).day;
    final lead = first.weekday - 1;
    final by = {for (final m in days) m.day.day: m};
    final counts = <String, int>{};
    for (final m in days) {
      if (m.status.isNotEmpty) counts[m.status] = (counts[m.status] ?? 0) + 1;
    }
    const order = ['present', 'remote', 'late', 'leave', 'absent', 'holiday'];
    final kinds = [
      for (final k in order)
        if (counts[k] != null) k,
      for (final k in counts.keys)
        if (!order.contains(k)) k,
    ];
    // A Monday, to name the days of the week from.
    final monday = DateTime(2024, 1, 1);

    Widget cell(int n) {
      final day = n - lead + 1;
      if (day < 1 || day > count) return const Expanded(child: SizedBox());
      final mark = by[day];
      final isToday = day == today.day;
      final ahead = day > today.day;
      final (fill, ink) = mark == null || mark.status.isEmpty
          ? (null, ahead ? d.muted.withValues(alpha: .45) : d.muted)
          : _tint(context, mark.status);
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(2.5),
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(11),
                border: isToday ? Border.all(color: d.ink, width: 1.5) : null,
              ),
              child: Text(
                '$day',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: mark == null ? FontWeight.w400 : FontWeight.w600,
                  color: ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Tray(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
            child: Text(
              DateFormat(
                lang == 'zh' ? 'yyyy年M月' : 'MMMM yyyy',
                lang,
              ).format(first),
              style: DeckText.strong(d),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      DateFormat(
                        'EEEEE',
                        lang,
                      ).format(monday.add(Duration(days: i))),
                      style: DeckText.small(d).copyWith(fontSize: 11.5),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row * 7 < lead + count; row++)
            Row(children: [for (var i = 0; i < 7; i++) cell(row * 7 + i)]),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: kinds.isEmpty
                ? Text(s.hrNoAttendance, style: DeckText.small(d))
                : Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      for (final k in kinds)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _dot(context, k),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${counts[k]} ${attendanceWords(s, k)}',
                              style: DeckText.small(d).copyWith(
                                color: d.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
