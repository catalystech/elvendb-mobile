// Terminating a loan from the phone: who is offered it and for which
// loans, what a loan read again says about going ahead, exactly what is
// written, and the sheet that asks first.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_actions.dart';
import 'package:elvendb/apps/finaxt/loan_end.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadApp, ShadAppBuilder;

Widget _stage(Widget home, {String locale = 'en'}) => ShadApp.custom(
  theme: deckShadTheme(Brightness.light),
  appBuilder: (context) => FluentApp(
    theme: deckTheme(Brightness.light),
    locale: Locale(locale),
    supportedLocales: S.supportedLocales,
    localizationsDelegates: const [
      S.delegate,
      GlobalWidgetsLocalizations.delegate,
      FluentLocalizations.delegate,
    ],
    builder: (context, child) => ShadAppBuilder(child: child!),
    home: home,
  ),
);

void main() {
  setUp(() {
    DemoFinaxt.reset();
    DemoHr.limited = false;
  });
  tearDown(() => DemoHr.limited = false);

  group('who may terminate, and which loans', () {
    test('the action is one of those the phone asks about', () {
      expect(Fx.terminate, 'terminate');
      expect(Fx.actions, contains(Fx.terminate));
    });

    test('whoever holds the action, for any loan not ended already', () {
      for (final status in const [
        'incomplete',
        'pending',
        'approved',
        'ongoing',
        'overdue',
        '',
      ]) {
        expect(
          FxPay.mayTerminate(status: status, terminator: true),
          isTrue,
          reason: status,
        );
        expect(
          FxPay.mayTerminate(status: status, terminator: false),
          isFalse,
          reason: status,
        );
      }
      for (final status in const [
        'terminated',
        'rejected',
        'archived',
        // Paid off: nothing is left to end.
        'cleared',
      ]) {
        expect(
          FxPay.mayTerminate(status: status, terminator: true),
          isFalse,
          reason: status,
        );
      }
    });

    test('the demo person may; the self-service role may not', () {
      expect(DemoFinaxt.loan('l14').canTerminate, isTrue);
      DemoHr.limited = true;
      expect(DemoFinaxt.loan('l14').canTerminate, isFalse);
    });
  });

  group('the loan is read again first', () {
    test('and says whether to go ahead', () {
      expect(LoanActions.endGuard('ongoing', terminator: true), isNull);
      expect(LoanActions.endGuard('cleared', terminator: true), EndState.moved);
      expect(
        LoanActions.endGuard('terminated', terminator: true),
        EndState.already,
      );
      expect(
        LoanActions.endGuard('rejected', terminator: true),
        EndState.moved,
      );
      expect(
        LoanActions.endGuard('archived', terminator: true),
        EndState.moved,
      );
      expect(
        LoanActions.endGuard('ongoing', terminator: false),
        EndState.denied,
      );
    });

    test('the status alone is written, and nothing else', () {
      expect(FxPay.terminated('c_status'), {'c_status': 'terminated'});
    });
  });

  group('in the demo book', () {
    test('a terminated loan is off every list, and is not ended twice', () {
      final now = fxNow();
      final before = DemoFinaxt.loan('l14').loan;
      expect(
        LoanWindow.of(null, now).admits(before.status, before.due),
        isTrue,
      );
      expect(DemoFinaxt.terminate('l14'), isTrue);
      final after = DemoFinaxt.loan('l14');
      expect(after.loan.status, 'terminated');
      // What had come in stays in.
      expect(after.loan.paid, before.paid);
      expect(after.canTerminate, isFalse);
      expect(after.canPay, isFalse);
      expect(after.payout, isNull);
      for (final list in [null, ...LoanList.values]) {
        expect(
          LoanWindow.of(list, now).admits(after.loan.status, after.loan.due),
          isFalse,
          reason: '$list',
        );
      }
      expect(DemoFinaxt.terminate('l14'), isFalse);
    });
  });

  group('the sheet', () {
    Future<void> open(WidgetTester tester, {String locale = 'en'}) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final loan = DemoFinaxt.loan('l14').loan;
      await tester.pumpWidget(
        _stage(
          locale: locale,
          Builder(
            builder: (context) => Center(
              child: DeckButton(
                label: 'open',
                onPressed: () => terminateLoan(context, loan),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('says what it does and does not do, and asks', (tester) async {
      await open(tester);
      expect(find.text('Terminate this loan?'), findsOneWidget);
      expect(find.textContaining('closed for good'), findsOneWidget);
      expect(find.textContaining('stays as it is'), findsOneWidget);
      expect(find.textContaining('stop falling overdue'), findsOneWidget);
      expect(find.text('Reason (optional)'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      final go = tester.widget<DeckButton>(
        find.widgetWithText(DeckButton, 'Terminate'),
      );
      expect(go.kind, DeckButtonKind.danger);

      // Backing out does nothing.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Terminate this loan?'), findsNothing);
      expect(DemoFinaxt.loan('l14').loan.status, 'ongoing');
    });

    testWidgets('with no server to read the loan from, sends nothing', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.widgetWithText(DeckButton, 'Terminate'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing was sent'), findsOneWidget);
      expect(find.text('Check the loan'), findsOneWidget);
    });

    testWidgets('speaks Chinese', (tester) async {
      await open(tester, locale: 'zh');
      expect(find.text('终止这笔贷款？'), findsOneWidget);
      expect(find.widgetWithText(DeckButton, '终止'), findsOneWidget);
    });
  });

  test('a loan ended before it was paid out owes nothing', () {
    Loan loan(String status, {int? paid, bool? disbursed, DateTime? due}) =>
        Loan(
          id: 'x',
          borrower: 'A',
          status: status,
          principal: 30000,
          amount: 34800,
          paid: paid,
          disbursed: disbursed,
          due: due,
        );
    expect(loan('terminated').neverOut, isTrue);
    expect(loan('terminated').figure, 30000);
    expect(loan('terminated', disbursed: true).neverOut, isFalse);
    expect(loan('terminated', due: DateTime(2026, 1, 5)).neverOut, isFalse);
    expect(loan('terminated', paid: 2900, disbursed: false).neverOut, isFalse);
    expect(loan('ongoing').neverOut, isFalse);
  });

  test('the server ends a loan, and an old one is told apart', () {
    expect(FxPay.endBody(installId: 'i', loanId: 'l', dbId: 'd'), {
      'mode': 'terminate',
      'appInstallId': 'i',
      'loanId': 'l',
      'dbId': 'd',
    });
    expect(
      FxPay.endBody(
        installId: 'i',
        loanId: 'l',
        dbId: 'd',
        reason: '  moved\n abroad ${'x' * 300}',
      )['reason'],
      hasLength(200),
    );
    FxReply no(String code) => FxReply(ok: false, code: code);
    expect(FxPay.endOf(const FxReply(ok: true)), 'done');
    expect(FxPay.endOf(no('already_terminated')), 'already');
    expect(FxPay.endOf(no('loan_cleared')), 'moved');
    expect(FxPay.endOf(no('loan_closed')), 'moved');
    expect(FxPay.endOf(no('not_allowed')), 'denied');
    expect(FxPay.endOf(no('bad_mode')), 'old');
    expect(FxPay.endOf(no('no_status')), 'refused');
    expect(FxPay.endOf(null), isNull);
  });

  test('a loan paid off is not offered to be terminated', () {
    expect(FxPay.mayTerminate(status: 'cleared', terminator: true), isFalse);
    expect(FxPay.mayTerminate(status: 'ongoing', terminator: true), isTrue);
  });
}
