// Sign in: the workspace's name for the app, two fields and the sea of
// light rolling in underneath.
import 'package:elvendb_mobile/apis/core.dart';
import 'package:elvendb_mobile/config/environment.dart';
import 'package:elvendb_mobile/l10n/l10n.dart';
import 'package:elvendb_mobile/ui/parts.dart';
import 'package:elvendb_mobile/ui/theme.dart';
import 'package:elvendb_mobile/ui/tide.dart';
import 'package:flutter/material.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = S.of(context);
    final email = _email.text.trim();
    if (email.isEmpty || _password.text.isEmpty) {
      setState(() => _error = s.enterEmailAndPassword);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await Core.instance.login(email: email, psswd: _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.error) {
        _error = res.message == '503'
            ? s.wrongCredentials
            : s.signInFailed(
                [res.message, ...res.details].join(' · '),
              );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final lang = Core.instance.locale.languageCode;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // The sea keeps to the bottom of the page, under the form.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: MediaQuery.sizeOf(context).height * .40,
            child: ExcludeSemantics(child: Tide(dark: dark)),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        Environment.projectName,
                        style: DeckText.strong(d).copyWith(fontSize: 14, letterSpacing: .3),
                      ),
                      Text(Environment.release, style: DeckText.small(d)),
                    ],
                  ),
                  const SizedBox(height: 36),
                  Text(
                    s.signInTitle,
                    style: DeckText.headline(d).copyWith(fontSize: 40, letterSpacing: -1.2),
                  ),
                  const SizedBox(height: 28),
                  _Field(
                    label: s.email,
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofill: const [AutofillHints.username, AutofillHints.email],
                    action: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    label: s.password,
                    controller: _password,
                    obscure: true,
                    autofill: const [AutofillHints.password],
                    action: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: DeckText.small(d).copyWith(
                          color: dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  DeckButton(
                    label: s.signIn,
                    kind: DeckButtonKind.ink,
                    busy: _busy,
                    height: 56,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 180,
                      child: DeckSegments<String>(
                        options: const [('en', 'English'), ('zh', '中文')],
                        value: lang == 'zh' ? 'zh' : 'en',
                        onChanged: Core.instance.changeLanguage,
                      ),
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

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    this.obscure = false,
    this.keyboardType,
    this.autofill,
    this.action,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final bool obscure;
  final TextInputType? keyboardType;
  final List<String>? autofill;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
      decoration: BoxDecoration(color: d.card, borderRadius: BorderRadius.circular(18)),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        autofillHints: autofill,
        textInputAction: action,
        onSubmitted: onSubmitted,
        autocorrect: false,
        enableSuggestions: !obscure,
        style: TextStyle(fontSize: 17, color: d.ink),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(fontSize: 15, color: d.muted),
          floatingLabelStyle: TextStyle(fontSize: 15, color: d.muted),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.only(top: 4, bottom: 6),
        ),
      ),
    );
  }
}
