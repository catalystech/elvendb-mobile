// Every vault, where there are more than Money's stack has room for:
// the same cards, all of them, to bring out and open.
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/finaxt/vault_page.dart';
import 'package:elvendb/apps/finaxt/vault_stack.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';

class VaultsPage extends StatefulWidget {
  const VaultsPage({super.key, required this.vaults, this.open});

  /// The vaults as Money had them, shown until they are read again.
  final List<Vault> vaults;

  /// The id of the vault whose card was out on Money.
  final String? open;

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
    return DeckPage(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DeckHead(title: s.finVaults),
            Expanded(
              child: DeckRefresh(
                color: d.accent,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                  children: [
                    if (_vaults.isEmpty)
                      Text(
                        s.finNoVaults,
                        style: DeckText.body(d).copyWith(color: d.muted),
                      )
                    else
                      VaultStack(
                        vaults: _vaults,
                        open: widget.open,
                        onOpen: (vault, tone) => Navigator.of(context).push(
                          deckRoute(
                            builder: (_) => VaultPage(vault: vault, tone: tone),
                          ),
                        ),
                      ),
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
