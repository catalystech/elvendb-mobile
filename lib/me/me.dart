// Me: who is signed in, what they do most days (clocking in, asking
// for leave), then their own pages and the settings as rows.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/apps/hr/pages/data.dart';
import 'package:elvendb/apps/hr/payslips_page.dart';
import 'package:elvendb/apps/hr/people_page.dart';
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/apps/hr/person_page.dart';
import 'package:elvendb/apps/hr/remote_page.dart';
import 'package:elvendb/apps/hr/self_repo.dart';
import 'package:elvendb/base/files_page.dart';
import 'package:elvendb/base/tables_page.dart';
import 'package:elvendb/chat/chat_page.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_chat.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/dev/demo_inbox.dart';
import 'package:elvendb/dev/demo_lists.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/me/about_page.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

class MePage extends StatelessWidget {
  const MePage({super.key});

  Future<void> _pickLanguage(BuildContext context, String current) async {
    final d = Deck.of(context);
    final got = await deckSheet<String>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (value, label) in _languages)
            DeckRow(
              title: label,
              trailing: value == current
                  ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                  : null,
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    );
    if (got != null) Core.instance.changeLanguage(got);
  }

  static const _languages = [('en', 'English'), ('zh', '中文')];

  // What the demo's ElvenAI row shows, and what its sheet says.
  static const _usages = [
    (DemoUsage.free, 'Free', 'Free questions left'),
    (DemoUsage.billed, 'Billed', 'Free ones used up, billed as extra'),
    (DemoUsage.blocked, 'Blocked', 'Blocked, as someone not the admin'),
  ];

  // The demo's vaults: one, the book's two, a deck that shows a dot
  // for each, or more than that.
  static const _shelves = [
    (DemoShelf.one, 'One'),
    (DemoShelf.two, 'Two'),
    (DemoShelf.five, 'Five'),
    (DemoShelf.many, 'Nine'),
    (DemoShelf.lots, 'Fourteen'),
  ];

  /// Demo only: how many vaults Money has, so its cards can be seen
  /// alone, as a pair, and as a deck short and long.
  Future<void> _pickShelf(BuildContext context) async {
    final d = Deck.of(context);
    final got = await deckSheet<DemoShelf>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (value, label) in _shelves)
            DeckRow(
              title: label,
              trailing: value == DemoFinaxt.shelf
                  ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                  : null,
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    );
    if (got == null) return;
    DemoFinaxt.setShelf(got);
    Demo.flips.value++;
  }

  /// Demo only: how much of the month's ElvenAI is used, so the chat
  /// can be seen each way.
  Future<void> _pickUsage(BuildContext context) async {
    final d = Deck.of(context);
    final got = await deckSheet<DemoUsage>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (value, _, label) in _usages)
            DeckRow(
              title: label,
              trailing: value == DemoChat.mode
                  ? Icon(Iconsax.tick_circle_bold, color: d.accent)
                  : null,
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    );
    if (got != null) DemoChat.setMode(got);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final core = Core.instance;
    final me = core.current;
    final dark = Deck.of(context).isDark;
    final lang = core.locale.languageCode == 'zh' ? 'zh' : 'en';
    final red = dark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
    final apps = kDemo
        ? (Demo.base
              ? 0
              : Demo.solo
              ? 1
              : 3)
        : core.container.apps.length;
    final ai = ChatUsage.offered;
    final hr = hasApp(Hr.appId);

    Widget section(String text) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 6),
      child: Row(
        children: [
          Text(text, style: DeckText.small(d).copyWith(fontSize: 14)),
          const SizedBox(width: 14),
          Expanded(child: Container(height: 1, color: d.faint)),
        ],
      ),
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        children: [
          Semantics(
            header: true,
            child: Text(
              s.me,
              textAlign: TextAlign.center,
              style: DeckText.title(d).copyWith(fontSize: 22),
            ),
          ),
          const SizedBox(height: 22),
          Center(
            child: hr
                ? Semantics(
                    button: true,
                    label: s.hrMyProfile,
                    child: Tap(
                      onTap: () => openMyProfile(context),
                      child: PersonDisc(name: me?.displayName ?? '', size: 96),
                    ),
                  )
                : PersonDisc(name: me?.displayName ?? '', size: 96),
          ),
          const SizedBox(height: 16),
          Text(
            me?.displayName ?? '',
            textAlign: TextAlign.center,
            style: DeckText.title(d).copyWith(fontSize: 22),
          ),
          const SizedBox(height: 6),
          Text(
            me?.email ?? '',
            textAlign: TextAlign.center,
            style: DeckText.small(d).copyWith(fontSize: 15),
          ),
          // What the person does most days, a touch away.
          if (hr) ...[const SizedBox(height: 26), const _Quick()],
          // Who the person is at work, and what they are paid.
          if (hr) ...[
            section(s.hrAtWork),
            _Row(
              icon: Iconsax.personalcard_outline,
              title: s.hrMyProfile,
              onTap: () => openMyProfile(context),
            ),
            // Not offered to a role that may not read payslips.
            if (SelfRepo.access.payslips)
              _Row(
                icon: Iconsax.receipt_item_outline,
                title: s.hrMyPayslips,
                onTap: () => openMyPayslips(context),
              ),
          ],
          // With apps installed the bar goes to them, so the workspace's
          // own tables and files are reached from here.
          if (apps > 0 || ai) section(s.workspace),
          if (ai)
            _Row(
              icon: Iconsax.magic_star_outline,
              title: s.elvenAi,
              onTap: () => openElvenAI(context),
            ),
          if (apps > 0) ...[
            _Row(
              icon: Iconsax.grid_1_outline,
              title: s.tables,
              onTap: () => Navigator.of(
                context,
              ).push(deckRoute(builder: (_) => const TablesPage(pushed: true))),
            ),
            _Row(
              icon: Iconsax.folder_2_outline,
              title: s.storage,
              onTap: () => Navigator.of(
                context,
              ).push(deckRoute(builder: (_) => const FilesPage(pushed: true))),
            ),
          ],
          section(s.general),
          _Row(
            icon: Iconsax.translate_outline,
            title: s.language,
            value: _languages.firstWhere((x) => x.$1 == lang).$2,
            onTap: () => _pickLanguage(context, lang),
          ),
          _Row(
            icon: Iconsax.moon_outline,
            title: s.darkMode,
            trailing: DeckSwitch(
              value: dark,
              onChanged: (on) =>
                  core.changeMode(on ? ThemeMode.dark : ThemeMode.light),
            ),
          ),
          if (kDemo)
            _Row(
              icon: Iconsax.element_3_outline,
              title: 'Demo: no apps installed',
              trailing: DeckSwitch(value: Demo.base, onChanged: Demo.setBase),
            ),
          if (kDemo && !Demo.base)
            _Row(
              icon: Iconsax.profile_2user_outline,
              title: 'Demo: People is the only app',
              trailing: DeckSwitch(value: Demo.solo, onChanged: Demo.setSolo),
            ),
          if (kDemo && !Demo.base)
            _Row(
              icon: Iconsax.location_outline,
              title: 'Demo: away from the office',
              trailing: DeckSwitch(value: Demo.away, onChanged: Demo.setAway),
            ),
          if (kDemo && !Demo.base)
            _Row(
              icon: Iconsax.notification_circle_outline,
              title: 'Demo: busy inbox',
              trailing: DeckSwitch(
                value: DemoInbox.busy,
                onChanged: DemoInbox.setBusy,
              ),
            ),
          if (kDemo && !Demo.base)
            _Row(
              icon: Iconsax.lock_1_outline,
              title: 'Demo: self-service role',
              trailing: DeckSwitch(
                value: DemoHr.limited,
                onChanged: DemoHr.setLimited,
              ),
            ),
          if (kDemo && !Demo.base && !Demo.solo)
            _Row(
              icon: Iconsax.strongbox_outline,
              title: 'Demo: vaults',
              value: _shelves.firstWhere((x) => x.$1 == DemoFinaxt.shelf).$2,
              onTap: () => _pickShelf(context),
            ),
          if (kDemo)
            _Row(
              icon: Iconsax.info_circle_outline,
              title: 'Demo: lists fail to load',
              trailing: DeckSwitch(
                value: DemoLists.failing,
                onChanged: DemoLists.setFailing,
              ),
            ),
          if (kDemo)
            _Row(
              icon: Iconsax.timer_1_outline,
              title: 'Demo: slow loading',
              trailing: DeckSwitch(value: Demo.slow, onChanged: Demo.setSlow),
            ),
          if (kDemo)
            _Row(
              icon: Iconsax.magic_star_outline,
              title: 'Demo: ElvenAI',
              value: _usages.firstWhere((x) => x.$1 == DemoChat.mode).$2,
              onTap: () => _pickUsage(context),
            ),
          section(s.about),
          _Row(
            icon: Iconsax.info_circle_outline,
            title: s.aboutElven,
            value: Environment.mobile,
            onTap: () => AboutPage.open(context),
          ),
          _Row(
            icon: Iconsax.logout_outline,
            title: s.signOut,
            color: red,
            onTap: core.logout,
          ),
        ],
      ),
    );
  }
}

/// What is started from here rather than looked up: clocking in or
/// out, asking for leave, asking to check in away from the site. Three
/// make a block with the clock leading; fewer share a row.
class _Quick extends StatefulWidget {
  const _Quick();

  @override
  State<_Quick> createState() => _QuickState();
}

class _QuickState extends State<_Quick> {
  bool _busy = false;

  /// The read made here came to nothing, and no other has landed.
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    // Home and People read the people too, but neither may have yet,
    // and theirs may fail: this block does not wait on them.
    if (PeopleRepo.latest.value == null) _read(PeopleRepo.ready());
  }

  Future<void> _read(Future<People> reading) async {
    if (_failed) setState(() => _failed = false);
    try {
      await reading;
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _clock(ClockDay day) async {
    setState(() => _busy = true);
    final now = await clockNow(context, day);
    // Read again, so Home and People show the same day.
    if (now != null) await PeopleRepo.load().then((_) {}, onError: (_) {});
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return ValueListenableBuilder<People?>(
      valueListenable: PeopleRepo.latest,
      builder: (context, people, _) {
        // Null where no attendance is kept, or nothing is read yet.
        final day = people?.clock;
        final remote = people != null && people.linked && CheckIn.canAsk;
        // A type with no limit has no days left to count.
        final kinds = [...?people?.kinds.where((k) => k.limited)];

        Widget leave({required bool tall, bool arrow = false}) => _Action(
          icon: Iconsax.calendar_1_outline,
          hue: d.accent,
          label: s.requestLeave,
          sub: kinds.isEmpty
              ? null
              : s.daysLeft(HrData.days(kinds.first.left), kinds.first.left),
          tall: tall,
          arrow: arrow,
          onTap: () => openRequestLeave(context),
        );
        Widget away({required bool tall}) => _Action(
          icon: Iconsax.location_outline,
          hue: d.accent,
          label: s.remoteWork,
          sub: s.remoteShort,
          tall: tall,
          onTap: () => openRemote(context),
        );

        if (people == null) {
          // Leave can still be asked for; the rest waits on a read
          // that this page has no pull to make again.
          if (_failed) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                leave(tall: false, arrow: true),
                const SizedBox(height: 12),
                _Action(
                  icon: Iconsax.rotate_left_outline,
                  hue: d.muted,
                  label: s.tryAgain,
                  sub: s.loadFailedShort,
                  tall: false,
                  onTap: () => _read(PeopleRepo.load()),
                ),
              ],
            );
          }
          return const _Waiting();
        }
        if (day == null && !remote) return leave(tall: false, arrow: true);
        final clock = day == null
            ? null
            : _ClockTile(day: day, busy: _busy, onTap: () => _clock(day));
        if (clock == null || !remote) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: clock ?? leave(tall: true)),
                const SizedBox(width: 12),
                Expanded(
                  child: clock == null ? away(tall: true) : leave(tall: true),
                ),
              ],
            ),
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: clock),
              const SizedBox(width: 12),
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: leave(tall: false)),
                    const SizedBox(height: 12),
                    Expanded(child: away(tall: false)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The block before anything is read: the slab and the two tiles as
/// bare shapes of the size they will be, so the page under them does
/// not move when they fill.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    // Where each will carry its mark: a disc on the slab, a rounded
    // square on the tiles.
    Widget mark(Color color, double radius) => Align(
      alignment: AlignmentDirectional.topStart,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
    Widget tile() => Tray(
      padding: const EdgeInsets.fromLTRB(12, 14, 10, 14),
      child: mark(d.muted.withValues(alpha: d.isDark ? .2 : .1), 12),
    );
    return ExcludeSemantics(
      child: SizedBox(
        height: 148,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: d.slab,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: mark(const Color(0xFFFFFFFF).withValues(alpha: .14), 20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tile()),
                  const SizedBox(height: 12),
                  Expanded(child: tile()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clocking in or out, on the slab: what a touch does, and under it
/// how the day stands. Once the day is done it only says so.
class _ClockTile extends StatelessWidget {
  const _ClockTile({
    required this.day,
    required this.busy,
    required this.onTap,
  });

  final ClockDay day;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    const on = Color(0xFFFFFFFF);
    final t = DateFormat('HH:mm');
    final cameIn = day.cameIn, left = day.left;
    final done = left != null;
    final label = cameIn == null
        ? s.clockIn
        : done
        ? s.dayDone
        : s.clockOut;
    final sub = cameIn == null
        ? s.notClockedIn
        : done
        ? '${t.format(cameIn)} – ${t.format(left)}'
        : s.inSince(t.format(cameIn));

    return Semantics(
      button: !done,
      child: Tap(
        onTap: done || busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: d.slab,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: done ? on.withValues(alpha: .14) : on,
                  shape: BoxShape.circle,
                ),
                child: busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: DeckRing(
                          strokeWidth: 2.2,
                          color: Deck.light.ink,
                        ),
                      )
                    : done
                    ? const MarkIcon(Mark.check, color: on, size: 20)
                    : Icon(
                        cameIn == null
                            ? Iconsax.login_outline
                            : Iconsax.logout_outline,
                        size: 21,
                        color: Deck.light.ink,
                      ),
              ),
              const SizedBox(height: 26),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.2,
                      color: on,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: on.withValues(alpha: .66),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Something to start, on a white tile: upright beside the clock when
/// two share the row, lying down otherwise.
class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.hue,
    required this.label,
    required this.tall,
    required this.onTap,
    this.sub,
    this.arrow = false,
  });

  final IconData icon;
  final Color hue;
  final String label;
  final String? sub;
  final bool tall;
  final bool arrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final mark = HueTile(hue: hue, icon: icon, size: 40);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Shrunk a little rather than cut, where the tile is narrow.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            label,
            maxLines: 1,
            style: DeckText.strong(d).copyWith(fontSize: tall ? 17 : 15),
          ),
        ),
        if (sub != null) ...[
          const SizedBox(height: 2),
          Text(
            sub!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DeckText.small(d),
          ),
        ],
      ],
    );
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        child: Tray(
          padding: tall
              ? const EdgeInsets.all(16)
              : const EdgeInsets.fromLTRB(12, 14, 10, 14),
          child: tall
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [mark, const SizedBox(height: 26), words],
                )
              : Row(
                  children: [
                    mark,
                    const SizedBox(width: 10),
                    Expanded(child: words),
                    if (arrow)
                      Icon(
                        Iconsax.arrow_right_3_outline,
                        size: 18,
                        color: d.muted,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A row of the page: an icon, what it is, and what it is set to. Rows
/// that open something end in an arrow.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.value,
    this.trailing,
    this.onTap,
    this.color,
  });

  final IconData icon;
  final String title;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Semantics(
      button: onTap != null,
      child: Tap(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Row(
            children: [
              Icon(icon, size: 24, color: color ?? d.ink),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: DeckText.body(d).copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: color ?? d.ink,
                  ),
                ),
              ),
              if (value != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 190),
                  child: Text(
                    value!,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: DeckText.body(d).copyWith(fontSize: 16),
                  ),
                ),
              ?trailing,
              if (onTap != null && color == null) ...[
                const SizedBox(width: 10),
                Icon(Iconsax.arrow_right_3_outline, size: 20, color: d.ink),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
