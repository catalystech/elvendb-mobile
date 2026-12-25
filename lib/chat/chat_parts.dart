// The smaller pieces of a conversation: the line that says what the
// assistant is doing and the sheet behind it, the sources under an
// answer, the notes for what only the desktop can show, and the notice
// in the composer's place when usage stands in the way.
import 'package:elvendb/base/row_page.dart' show FileChip;
import 'package:elvendb/chat/events.dart';
import 'package:elvendb/chat/progress.dart';
import 'package:elvendb/chat/reply.dart';
import 'package:elvendb/chat/sources.dart';
import 'package:elvendb/chat/usage.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/clients.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

/// The words for what ElvenAI did or is doing.
class ChatWords {
  ChatWords._();

  /// "Searching Orders…" while it runs, "Searched Orders" after.
  static String activity(Activity a, S s) {
    final table = ChatSources.tableName(a.table ?? '', s);
    final name = a.name ?? '';
    final on = a.running;
    return switch (a.kind) {
      'query' => on ? s.aiStepSearching(table) : s.aiStepSearched(table),
      'count' => on ? s.aiStepCounting(table) : s.aiStepCounted(table),
      'explore' => on ? s.aiStepExploring(table) : s.aiStepExplored(table),
      'file' => on || name.isEmpty ? s.aiStepOpening : s.aiStepOpened(name),
      'pdf' => on ? s.aiStepMakingPdf(name) : s.aiStepMadePdf(name),
      'pptx' => on ? s.aiStepMakingDeck(name) : s.aiStepMadeDeck(name),
      'aggregate' => on ? s.aiStepTotalling(table) : s.aiStepTotalled(table),
      'xlsx' => on ? s.aiStepMakingSheet(name) : s.aiStepMadeSheet(name),
      'action' => on ? s.aiStepDrafting(table) : s.aiStepDrafted(table),
      'design' => on ? s.aiStepDesigning(name) : s.aiStepDesigned(name),
      _ => a.kind,
    };
  }

  /// What came of it: how many records, pages or slides, or that it
  /// did not work.
  static String detail(Activity a, S s) => [
    if (a.status == 'failed') s.aiStepFailed,
    if (!a.running && a.count != null) s.aiStepRecords(a.count!),
    if (a.kind == 'pdf' && a.pages != null) s.aiStepPages(a.pages!),
    if (a.kind == 'pptx' && a.pages != null) s.aiStepSlides(a.pages!),
  ].join(' · ');

  /// The one line over a reply.
  static String line(ReplyView v, S s) {
    final p = v.progress;
    final parts = <String>[
      if (p.plan.isNotEmpty) s.aiPlanProgress(p.done, p.plan.length),
    ];
    if (!v.working) {
      if (p.activities.isNotEmpty) parts.add(s.aiActions(p.activities.length));
      return parts.join(' · ');
    }
    parts.add(switch (v.task) {
      ReplyTask.compacting => s.aiCompacting,
      ReplyTask.compacted => s.aiCompacted,
      ReplyTask.reconnecting => s.aiReconnecting,
      ReplyTask.activity => activity(p.running!, s),
      ReplyTask.writing => s.aiWriting,
      ReplyTask.status => p.current(true)?.title ?? v.live!.status,
      ReplyTask.thinking => p.current(true)?.title ?? s.aiThinking,
    });
    return parts.join(' · ');
  }

  /// Why a reply failed, where there is something to say beyond sorry.
  static String fault(ReplyView v, S s) => switch (v.fault) {
    ReplyFault.auth => s.aiFaultAuth,
    ReplyFault.network => s.aiFaultNetwork,
    ReplyFault.gone => s.aiFaultGone,
    ReplyFault.usage => v.note.isEmpty ? s.aiFaultUsage : v.note,
    ReplyFault.server => v.note,
    null => '',
  };

  /// What stands in the way of asking, in the desktop's words. Those
  /// who are not the admin are told to ask the admin.
  static String blocked(S s) {
    final admin = ChatUsage.admin;
    final sum = ChatUsage.summary;
    switch (ChatUsage.block) {
      case UsageBlock.owed:
        final owed = NumberFormat('#,##0.00').format((sum?.owed ?? 0) / 100);
        final amount = '${sum?.currency ?? ''} $owed'.trim();
        return admin ? s.aiOwedAdmin(amount) : s.aiOwedMember(amount);
      case UsageBlock.noBalance:
        return admin ? s.aiNoBalanceAdmin : s.aiNoBalanceMember;
      case UsageBlock.spendLimit:
        return admin ? s.aiSpendLimitAdmin : s.aiSpendLimitMember;
      case UsageBlock.extraOff:
      case null:
        return admin ? s.aiLimitAdmin : s.aiLimitMember;
    }
  }

  static String billed(S s) =>
      ChatUsage.admin ? s.aiBilledAdmin : s.aiBilledMember;
}

/// What the assistant is doing, in one line. With a plan or steps behind
/// it, a tap opens them.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.view});

  final ReplyView view;

  /// Room kept above and below the line so a finger finds it; the
  /// reply takes as much off the gaps beside it.
  static const slack = 4.0;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final steps = view.progress.hasSteps;
    final working = view.working;
    final line = Container(
      margin: const EdgeInsets.symmetric(vertical: slack),
      padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
      decoration: BoxDecoration(
        color: d.sunk,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: working
                ? DeckRing(strokeWidth: 2, color: d.accent)
                : Center(
                    // A tick only for a reply that ran its course.
                    child: view.canceled || view.failed
                        ? Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: d.muted,
                              shape: BoxShape.circle,
                            ),
                          )
                        : MarkIcon(Mark.check, color: d.accent, size: 13),
                  ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              ChatWords.line(view, s),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DeckText.small(d).copyWith(
                fontSize: 13.5,
                color: working ? d.ink : d.muted,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (steps) ...[
            const SizedBox(width: 6),
            Icon(Iconsax.arrow_right_3_outline, size: 16, color: d.muted),
          ],
        ],
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: steps
          ? Semantics(
              button: true,
              child: Tap(onTap: () => showProgress(context, view), child: line),
            )
          : line,
    );
  }
}

/// The plan and each thing done, in a sheet.
Future<void> showProgress(BuildContext context, ReplyView view) {
  return deckSheet<void>(
    context,
    title: S.of(context).aiProgress,
    close: true,
    (context) {
      final s = S.of(context);
      final p = view.progress;
      final current = p.current(view.working);
      // One file per id: the last time it was made is the one that stands.
      final made = <String>{
        for (final a in p.activities)
          if (const ['pdf', 'pptx', 'xlsx'].contains(a.kind) &&
              a.status == 'done' &&
              a.fileId != null)
            a.fileId!,
      };
      // The first heading sits close under the sheet's own.
      var first = true;
      Widget section(String text, String trailing) {
        final top = first ? 2.0 : 24.0;
        first = false;
        return DeckSection(text, trailing: trailing, top: top);
      }

      return Padding(
        padding: const EdgeInsets.fromLTRB(sheetInset, 0, sheetInset, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (p.plan.isNotEmpty) ...[
              section(s.aiPlan, '${p.done}/${p.plan.length}'),
              for (final step in p.plan)
                _StepRow(
                  title: step.title,
                  state: step.status == 'done'
                      ? _StepState.done
                      : step.status == 'skipped'
                      ? _StepState.skipped
                      : identical(step, current)
                      ? _StepState.now
                      : _StepState.waiting,
                ),
            ],
            if (made.isNotEmpty) ...[
              section(s.aiMade, '${made.length}'),
              for (final id in made)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FileChip(id: id),
                ),
            ],
            if (p.activities.isNotEmpty) ...[
              section(s.aiDid, '${p.activities.length}'),
              for (final a in p.activities)
                _StepRow(
                  title: ChatWords.activity(a, s),
                  sub: ChatWords.detail(a, s),
                  state: a.running
                      ? _StepState.now
                      : a.status == 'failed'
                      ? _StepState.failed
                      : _StepState.done,
                ),
            ],
          ],
        ),
      );
    },
  );
}

enum _StepState { done, now, waiting, skipped, failed }

class _StepRow extends StatelessWidget {
  const _StepRow({required this.title, required this.state, this.sub = ''});

  final String title;
  final String sub;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final off = state == _StepState.skipped || state == _StepState.waiting;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: switch (state) {
                _StepState.done => d.accentSoft,
                _StepState.failed => d.warmSoft,
                _ => null,
              },
              border: off ? Border.all(color: d.faint, width: 1.5) : null,
            ),
            child: switch (state) {
              _StepState.done => MarkIcon(
                Mark.check,
                color: d.onAccentSoft,
                size: 11,
              ),
              _StepState.failed => MarkIcon(
                Mark.cross,
                color: d.onWarmSoft,
                size: 9,
              ),
              _StepState.now => SizedBox(
                width: 16,
                height: 16,
                child: DeckRing(strokeWidth: 2, color: d.accent),
              ),
              _ => null,
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: DeckText.body(d).copyWith(
                      color: off ? d.muted : d.ink,
                      fontWeight: state == _StepState.now
                          ? FontWeight.w600
                          : null,
                      decoration: state == _StepState.skipped
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  if (sub.isNotEmpty)
                    Text(
                      sub,
                      style: DeckText.small(d).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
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

/// What an answer rests on, as chips. Those that open say so with an
/// arrow; the rest are only named.
class SourceChips extends StatefulWidget {
  const SourceChips({super.key, required this.refs});

  final List<ChatRef> refs;

  /// Each chip sits in a taller slot than it draws; this much of the
  /// last row's slot hangs under the chips.
  static const slack = (_slot - _chip) / 2;

  @override
  State<SourceChips> createState() => _SourceChipsState();
}

class _SourceChipsState extends State<SourceChips> {
  bool _all = false;

  static const _first = 6;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final refs = widget.refs;
    final shown = _all || refs.length <= _first
        ? refs
        : refs.sublist(0, _first);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.aiSources, style: DeckText.label(d).copyWith(fontSize: 12.5)),
        const SizedBox(height: 8 - SourceChips.slack),
        // The slots touch, which leaves the chips their usual gap.
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 8,
            children: [
              for (final r in shown) _Source(r, width: box.maxWidth),
              if (refs.length > _first)
                Semantics(
                  button: true,
                  child: Tap(
                    onTap: () => setState(() => _all = !_all),
                    child: SizedBox(
                      height: _slot,
                      child: Center(
                        widthFactor: 1,
                        child: Container(
                          height: _chip,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: d.faint),
                          ),
                          // As wide as its words, like the chips beside it.
                          child: Center(
                            widthFactor: 1,
                            child: Text(
                              _all ? s.aiShowFewer : s.aiShowAll(refs.length),
                              style: DeckText.label(d).copyWith(color: d.ink),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A chip as drawn, and the slot a finger gets.
const _chip = 34.0;
const _slot = 44.0;

class _Source extends StatelessWidget {
  const _Source(this.ref, {required this.width});

  final ChatRef ref;

  /// The room the reply has across the page.
  final double width;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final file = ChatSources.isFile(ref);
    final opens = ChatSources.opens(ref);
    // A source is often a name and a figure, and the figure at the end
    // is what tells two apart. So a chip takes the page's full width
    // when it needs it, and a second line after that, before any of it
    // is cut.
    final chip = Container(
      constraints: BoxConstraints(minHeight: _chip, maxWidth: width),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(
        color: opens ? d.card : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: d.faint),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            file
                ? Iconsax.paperclip_2_outline
                : ref.linked
                ? Iconsax.link_2_outline
                : Iconsax.document_text_outline,
            size: 15,
            color: opens ? d.accent : d.muted,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              ref.display.trim().isEmpty ? s.aiSourceUnnamed : ref.display,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DeckText.small(d).copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: opens ? d.ink : d.muted,
              ),
            ),
          ),
        ],
      ),
    );
    final slot = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _slot),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: (_slot - _chip) / 2),
        child: chip,
      ),
    );
    if (!opens) return slot;
    return Semantics(
      button: true,
      child: Tap(onTap: () => ChatSources.open(context, ref), child: slot),
    );
  }
}

/// A line for something the phone leaves to the desktop: a chart, an
/// action waiting for approval, a design.
class DeskNote extends StatelessWidget {
  const DeskNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(Iconsax.monitor_outline, size: 16, color: d.muted),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(text, style: DeckText.small(d).copyWith(fontSize: 13.5)),
        ),
      ],
    );
  }
}

/// The notes a reply carries for the desktop's cards.
List<Widget> deskNotes(ChatProgress p, S s) {
  String named(Map<String, dynamic> card, String key) {
    final v = card[key];
    return v is String ? v.trim() : '';
  }

  return [
    for (final c in p.charts)
      DeskNote(
        named(c, 'title').isEmpty
            ? s.aiChartNoteBare
            : s.aiChartNote(named(c, 'title')),
      ),
    // Whatever was drafted, it is approved in one place only.
    if (p.actions.isNotEmpty) DeskNote(s.aiActionNote),
    for (final c in p.designs)
      DeskNote(
        named(c, 'name').isEmpty
            ? s.aiDesignNoteBare
            : s.aiDesignNote(named(c, 'name')),
      ),
  ];
}

/// Why nothing can be asked. It stands where the composer would.
class UsageNotice extends StatelessWidget {
  const UsageNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: d.warmSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Iconsax.info_circle_outline, size: 18, color: d.onWarmSoft),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ChatWords.blocked(s),
              style: DeckText.small(
                d,
              ).copyWith(fontSize: 13.5, height: 1.4, color: d.onWarmSoft),
            ),
          ),
        ],
      ),
    );
  }
}
