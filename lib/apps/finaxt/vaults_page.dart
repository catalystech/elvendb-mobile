// Every vault at once, for a workspace with more than a deck is good
// for: one short row each, with the colour its card wears.
import 'package:elvendb/apps/finaxt/money_parts.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/finaxt/vault_page.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class VaultsPage extends StatefulWidget {
  const VaultsPage({super.key, required this.vaults});

  /// The vaults as Money had them, shown until they are read again.
  final List<Vault> vaults;

  @override
  State<VaultsPage> createState() => _VaultsPageState();
}

class _VaultsPageState extends State<VaultsPage> {
  late List<Vault> _vaults = widget.vaults;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    // A payment made from a vault's page, above this one.
    MoneyRepo.changes.addListener(_load);
  }

  @override
  void dispose() {
    MoneyRepo.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final asked = ++_asked;
    try {
      // Only the vaults: Money reads the loans, and shows them.
      final vaults = await MoneyRepo.vaults();
      // An answer that a later asking has overtaken is dropped.
      if (mounted && asked == _asked) setState(() => _vaults = vaults);
    } catch (_) {
      // What could not be read again keeps what is on screen.
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final tones = vaultTones(_vaults);
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DeckHead(),
            Expanded(
              child: DeckRefresh(
                color: d.accent,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                  children: [
                    Semantics(
                      header: true,
                      child: Text(s.finVaults, style: DeckText.headline(d)),
                    ),
                    // Read again and found empty, the page says so as
                    // Money does, and counts nothing.
                    if (_vaults.isEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        s.finNoVaults,
                        style: DeckText.body(d).copyWith(color: d.muted),
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      Text(
                        s.finVaultCount(_vaults.length),
                        style: DeckText.small(d).copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 18),
                      Tray(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, v) in _vaults.indexed) ...[
                              if (i > 0)
                                // From under the names, not the swatches.
                                Container(
                                  height: 1,
                                  margin: const EdgeInsets.only(left: 50),
                                  color: d.sunk,
                                ),
                              _Row(
                                vault: v,
                                tone: tones[v.id] ?? 0,
                                onTap: () => Navigator.of(context).push(
                                  deckRoute(
                                    builder: (_) => VaultPage(
                                      vault: v,
                                      tone: tones[v.id] ?? 0,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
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
    );
  }
}

/// One vault: its card's colour, its name over where the money is
/// kept, and what it holds.
class _Row extends StatelessWidget {
  const _Row({required this.vault, required this.tone, required this.onTap});

  final Vault vault;
  final int tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final where = vaultWhere(vault);
    final sum = fxMoney(vault.balance);
    return Semantics(
      button: true,
      label: [vault.name, sum, where].where((x) => x.isNotEmpty).join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Tap(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  // The card, small: the colour to know it by.
                  VaultFace(
                    tone: tone,
                    radius: 7,
                    // Its edge catches the light, so a dark tone
                    // keeps its shape on the dark tray.
                    lit: true,
                    child: const SizedBox(width: 36, height: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The sum shares the name's line only, so the
                        // bank and the account's last four, which
                        // tell vaults apart, have the row's width.
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                vault.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DeckText.strong(
                                  d,
                                ).copyWith(fontSize: 16),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // The sum is never cut short: a long one
                            // is set smaller, and the name gives way.
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: box.maxWidth * .42,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerEnd,
                                child: Text(
                                  sum,
                                  maxLines: 1,
                                  style: DeckText.strong(d).copyWith(
                                    fontSize: 16,
                                    letterSpacing: -.3,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (where.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            where,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DeckText.small(d).copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Iconsax.arrow_right_3_outline, size: 16, color: d.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
