// Sign in: the workspace's name for the app, two fields and the sea of
// light rolling in underneath.
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/config/environment.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/iconsax.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:elvendb/ui/tide.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';

/// Height of the wordmark's drawing on the sign-in page; the letters
/// themselves come out a little over half of it.
const double _logo = 30;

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
    // The demo has no server to ask, so the button simply lets you in.
    if (kDemo) {
      Demo.signIn();
      Core.instance.announce();
      return;
    }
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
            : s.signInFailed([res.message, ...res.details].join(' · '));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final dark = Deck.of(context).isDark;
    return DeckPage(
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
                  Align(
                    alignment: Alignment.centerLeft,
                    // The drawing has empty space round the letters, a
                    // little under a quarter of its height on each side.
                    // It is pulled left by that much so the letters, not
                    // the space, line up with the heading below.
                    child: Transform.translate(
                      offset: const Offset(-_logo * 48 / 208, 0),
                      child: SvgPicture.asset(
                        'assets/images/elven-logo-variant-${dark ? 'dark' : 'light'}.svg',
                        height: _logo,
                        fit: BoxFit.contain,
                        semanticsLabel: Environment.projectName,
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    s.signInTitle,
                    style: DeckText.headline(
                      d,
                    ).copyWith(fontSize: 40, letterSpacing: -1.2),
                  ),
                  const SizedBox(height: 28),
                  _Field(
                    label: s.email,
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofill: const [
                      AutofillHints.username,
                      AutofillHints.email,
                    ],
                    action: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    label: s.password,
                    controller: _password,
                    obscure: true,
                    keyboardType: TextInputType.visiblePassword,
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
                          color: dark
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFB91C1C),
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatefulWidget {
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

  /// A password: hidden until the person asks to see it.
  final bool obscure;
  final TextInputType? keyboardType;
  final List<String>? autofill;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final d = Deck.of(context);
    final s = S.of(context);
    final secret = widget.obscure;
    return Container(
      decoration: BoxDecoration(
        color: d.card,
        borderRadius: BorderRadius.circular(18),
      ),
      // The eye sits over the box, so both fields stay the same height.
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(18, 10, secret ? 52 : 18, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.label,
                  style: TextStyle(fontSize: 12, color: d.muted),
                ),
                DeckField(
                  controller: widget.controller,
                  obscureText: secret && !_shown,
                  suggestions: secret ? false : null,
                  keyboardType: widget.keyboardType,
                  autofillHints: widget.autofill,
                  textInputAction: widget.action,
                  onSubmitted: widget.onSubmitted,
                  autocorrect: false,
                  style: TextStyle(fontSize: 17, color: d.ink),
                ),
              ],
            ),
          ),
          if (secret)
            Positioned(
              top: 0,
              bottom: 0,
              right: 6,
              child: Center(
                child: Semantics(
                  button: true,
                  label: _shown ? s.hidePassword : s.showPassword,
                  child: Tap(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _shown = !_shown),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        _shown
                            ? Iconsax.eye_slash_outline
                            : Iconsax.eye_outline,
                        size: 21,
                        color: d.muted,
                      ),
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
