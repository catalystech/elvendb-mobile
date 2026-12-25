// Human Resources: what a refused check-in says, and asking to check in
// away from the work site for some days.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/hr/checkin.dart';
import 'package:elvendb/apps/hr/geofence.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/shimmer.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

Future<void> openRemote(BuildContext context) => Navigator.of(
  context,
).push(deckRoute(fullscreenDialog: true, builder: (_) => const RemotePage()));

/// Says why a check-in was refused and what can be done. Gives back
/// 'retry', 'remote' (ask to work remotely), or null to leave it.
Future<String?> showRefusal(BuildContext context, Checked checked) {
  final s = S.of(context);
  final d = Deck.of(context);
  final decision = checked.decision!;
  final problem = checked.reading?.problem;

  // Outside by a reading so rough that the fence lies within its error:
  // the trouble is the reading, and a distance would only mislead.
  final reading = checked.reading;
  final rough =
      decision.refusal == CheckRefusal.outside &&
      (reading?.accuracy ?? 0) > Geofence.roughest &&
      (decision.distance ?? 0) - reading!.accuracy! <=
          (decision.nearest?.radius ?? WorkSite.defaultRadius);

  final (String title, String sub) = switch (decision.refusal!) {
    CheckRefusal.outside when rough => (s.fenceRough, s.fenceRoughSub),
    CheckRefusal.outside => (
      s.fenceOutside(
        Geofence.distance(decision.distance ?? 0),
        decision.nearest?.name ?? '',
      ),
      s.fenceOutsideSub(decision.nearest?.radius ?? WorkSite.defaultRadius),
    ),
    CheckRefusal.roughPosition => (s.fenceRough, s.fenceRoughSub),
    CheckRefusal.noSites => (s.fenceNoSites, s.fenceNoSitesSub),
    CheckRefusal.noPosition => switch (problem) {
      NoPosition.off => (s.locOff, s.locOffSub),
      NoPosition.denied ||
      NoPosition.deniedForever => (s.locDenied, s.locDeniedSub),
      NoPosition.imprecise => (s.fenceRough, s.locImpreciseSub),
      NoPosition.mocked => (s.locMocked, s.locMockedSub),
      _ => (s.locTimeout, s.locTimeoutSub),
    },
  };
  // Where the phone's own settings are what stands in the way.
  final settings =
      decision.refusal == CheckRefusal.noPosition &&
      (problem == NoPosition.off ||
          problem == NoPosition.deniedForever ||
          problem == NoPosition.imprecise);
  final canAsk = CheckIn.canAsk && decision.refusal != CheckRefusal.noSites;

  return deckSheet<String>(
    context,
    (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: d.warmSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Iconsax.location_bold, size: 28, color: d.onWarmSoft),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: DeckText.title(d).copyWith(fontSize: 21),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            sub,
            textAlign: TextAlign.center,
            style: DeckText.body(d).copyWith(color: d.muted, height: 1.45),
          ),
        ),
        const SizedBox(height: 10),
      ],
    ),
    footer: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (settings) ...[
          // The sheet stays while they are away in the settings, so
          // trying again is theirs to press once they are back.
          DeckButton(
            label: s.openSettings,
            kind: DeckButtonKind.ink,
            onPressed: () => Locator.settings(problem!),
          ),
          const SizedBox(height: 8),
          DeckButton(
            label: s.tryAgain,
            kind: DeckButtonKind.quiet,
            onPressed: () => Navigator.pop(context, 'retry'),
          ),
        ] else
          DeckButton(
            label: s.tryAgain,
            kind: DeckButtonKind.ink,
            onPressed: () => Navigator.pop(context, 'retry'),
          ),
        if (canAsk) ...[
          const SizedBox(height: 8),
          DeckButton(
            label: s.askRemote,
            kind: DeckButtonKind.quiet,
            onPressed: () => Navigator.pop(context, 'remote'),
          ),
        ],
      ],
    ),
  );
}

class RemotePage extends StatefulWidget {
  const RemotePage({super.key});

  @override
  State<RemotePage> createState() => _RemotePageState();
}

class _RemotePageState extends State<RemotePage> {
  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  DateTime _from = _today();
  DateTime _to = _today();
  final _reason = TextEditingController();
  bool _sending = false;
  List<RemoteAsk>? _asks;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final asks = await RemoteAsk.mine();
      if (mounted) setState(() => _asks = asks);
    } catch (_) {
      if (mounted) setState(() => _asks ??= const []);
    }
  }

  Future<void> _pick({required bool from}) async {
    final today = _today();
    final picked = await pickDay(
      context,
      title: from ? S.of(context).fromDay : S.of(context).toDay,
      initial: from ? _from : _to,
      first: from ? today : _from,
      last: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (from) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
      }
    });
  }

  Future<void> _send() async {
    final s = S.of(context);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _sending = true);
    try {
      await RemoteAsk.send(_from, _to, _reason.text);
      if (!mounted) return;
      deckToast(context, s.requestSent);
      _reason.clear();
      setState(() => _sending = false);
      _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      deckToast(context, s.errorMsg);
    }
  }

  Future<void> _cancel(RemoteAsk ask) async {
    final s = S.of(context);
    try {
      await RemoteAsk.cancel(ask);
      if (mounted) _load();
    } catch (_) {
      if (mounted) deckToast(context, s.errorMsg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final asks = _asks;
    String day(DateTime t) => Core.instance.formatDate(t, dateOnly: true);

    Widget date(String label, DateTime value, VoidCallback onTap) => Expanded(
      child: Tap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          decoration: BoxDecoration(
            color: d.sunk,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: DeckText.small(d).copyWith(fontSize: 12.5)),
              const SizedBox(height: 3),
              Text(
                day(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DeckText.strong(d).copyWith(fontSize: 15.5),
              ),
            ],
          ),
        ),
      ),
    );

    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(close: true, title: s.remoteWork),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      s.remoteIntro,
                      style: DeckText.body(
                        d,
                      ).copyWith(color: d.muted, height: 1.45),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      date(s.fromDay, _from, () => _pick(from: true)),
                      const SizedBox(width: 10),
                      date(s.toDay, _to, () => _pick(from: false)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: d.sunk,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: DeckField(
                      controller: _reason,
                      hint: s.reasonOptional,
                      minLines: 2,
                      maxLines: 5,
                      keyboardType: TextInputType.multiline,
                    ),
                  ),
                  const SizedBox(height: 14),
                  DeckButton(
                    label: s.sendRequest,
                    busy: _sending,
                    onPressed: _sending ? null : _send,
                  ),
                  DeckSection(s.yourRequests),
                  if (asks == null)
                    const Shimmer(
                      child: BoneRows(count: 2, leading: false, trailing: true),
                    )
                  else if (asks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                      child: Text(
                        s.noRequests,
                        style: DeckText.body(d).copyWith(color: d.muted),
                      ),
                    )
                  else
                    for (final ask in asks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Tray(
                          radius: 18,
                          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      ask.to == ask.from
                                          ? day(ask.from)
                                          : '${day(ask.from)} – ${day(ask.to)}',
                                      style: DeckText.strong(
                                        d,
                                      ).copyWith(fontSize: 15.5),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  switch (ask.status) {
                                    'approved' => DeckPill(
                                      s.statusApproved,
                                      color: d.accentSoft,
                                      onColor: d.onAccentSoft,
                                    ),
                                    'rejected' => DeckPill(
                                      s.statusRejected,
                                      color: d.warmSoft,
                                      onColor: d.onWarmSoft,
                                    ),
                                    'cancelled' => DeckPill(s.statusCancelled),
                                    _ => DeckPill(s.statusPending),
                                  },
                                ],
                              ),
                              if (ask.reason.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(ask.reason, style: DeckText.small(d)),
                              ],
                              if (ask.status == 'pending') ...[
                                const SizedBox(height: 8),
                                Tap(
                                  onTap: () => _cancel(ask),
                                  child: Text(
                                    s.cancelRequest,
                                    style: DeckText.small(d).copyWith(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: d.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
