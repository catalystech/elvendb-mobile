// Writing a loan from the phone. First the rules with no screen: a rate
// typed as a percentage and stored as a fraction, what a loan comes to,
// what is remarked on in the number of installments, an installment set
// by hand and what puts the formula back, what is asked for and in
// which order, and exactly what is written for a new loan and for a
// changed one. Then the form itself.
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/loan_draft.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/loan_form_page.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadApp, ShadAppBuilder;

/// 100,000.00 at 18% a year over twelve months, in twelve installments.
LoanDraft _loan() => LoanDraft(
  account: 'a1',
  guarantor: 'p1',
  officer: 'e1',
  principal: 10000000,
  rate: .18,
  term: 12,
  installments: 12,
);

final _columns = {for (final key in LoanKey.all) key: 'c_$key'};
final _fields = LoanKey.all.toSet();

/// Stands in for the server: three of each to choose from, and a note
/// of what was written.
class _Desk extends LoanDesk {
  final created = <(LoanDraft, bool)>[];

  @override
  LoanSpec spec() => LoanSpec.whole();

  @override
  String newId() => 'new';

  @override
  Future<LoanParty?> me(LoanSpec spec) async => null;

  @override
  Future<List<LoanParty>> parties(
    LoanSpec spec,
    String field,
    String text,
  ) async => [
    for (var i = 1; i <= 3; i++)
      LoanParty(id: '$field$i', name: '$field person $i'),
  ];

  @override
  Future<SaveOutcome> create(
    LoanSpec spec,
    LoanDraft d, {
    required String id,
    required bool submit,
  }) async {
    created.add((d.copy(), submit));
    return SaveOutcome(SaveState.done, id: id);
  }
}

Widget _stage(_Desk desk, {String locale = 'en', List<SaveOutcome>? saved}) =>
    ShadApp.custom(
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
        home: LoanFormPage(desk: desk, onSaved: (o) => saved?.add(o)),
      ),
    );

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The form's own fields, top to bottom: principal, rate, term,
/// installments, then the two fees.
Finder _field(int n) => find.byType(EditableText).at(n);

void main() {
  group('a rate is typed as a percentage and stored as a fraction', () {
    test('the point is moved, exactly', () {
      expect(LoanRules.fraction('18'), .18);
      expect(LoanRules.fraction('12.5'), .125);
      expect(LoanRules.fraction('7'), .07);
      expect(LoanRules.fraction('.5'), .005);
      expect(LoanRules.fraction('0.1'), .001);
      expect(LoanRules.fraction('100'), 1.0);
      expect(LoanRules.fraction('8,25'), .0825);
      // 0.07 * 3 is not 0.21 in floating point; typed, it is.
      expect(LoanRules.fraction('21'), .21);
    });

    test('nothing typed, or no number, is no rate', () {
      expect(LoanRules.fraction(''), isNull);
      expect(LoanRules.fraction('  '), isNull);
      expect(LoanRules.fraction('.'), isNull);
      expect(LoanRules.fraction('abc'), isNull);
      expect(LoanRules.fraction('1.2.3'), isNull);
    });

    test('and read back as it was typed', () {
      expect(LoanRules.percent(.18), '18');
      expect(LoanRules.percent(.125), '12.5');
      expect(LoanRules.percent(.07), '7');
      expect(LoanRules.percent(.0825), '8.25');
      expect(LoanRules.percent(null), '');
      for (final typed in ['18', '12.5', '0.5', '29.99', '3.125']) {
        expect(LoanRules.percent(LoanRules.fraction(typed)), typed);
      }
    });
  });

  group('what a loan comes to', () {
    test('simple interest over the term', () {
      final made = LoanRules.sums(_loan())!;
      expect(made.interest, 1800000);
      expect(made.amount, 11800000);
      expect(made.installment, 983333);
    });

    test('compounded each period of the term', () {
      final made = LoanRules.sums(_loan()..compounded = true)!;
      // 100,000 x (1.015^12 - 1)
      expect(made.interest, 1956182);
      expect(made.amount, 11956182);
      expect(made.installment, 996349);
    });

    test('the term counts in its own unit', () {
      // One year at 18% is twelve months at 18%.
      final year = LoanRules.sums(
        _loan()
          ..term = 1
          ..unit = 'year',
      )!;
      expect(year.interest, 1800000);
      final weeks = LoanRules.sums(
        _loan()
          ..term = 26
          ..unit = 'week',
      )!;
      expect(weeks.interest, 900000);
    });

    test('nothing until there is a principal, a rate and a term', () {
      expect(LoanRules.sums(LoanDraft()), isNull);
      expect(LoanRules.sums(_loan()..principal = null), isNull);
      expect(LoanRules.sums(_loan()..rate = 0), isNull);
      expect(LoanRules.sums(_loan()..term = null), isNull);
      // Without a number of installments there is a total and no
      // installment.
      final made = LoanRules.sums(_loan()..installments = null)!;
      expect(made.amount, 11800000);
      expect(made.installment, 0);
    });

    test('and not at all once the loan is approved', () {
      expect(LoanRules.sums(_loan()..status = 'approved'), isNull);
      expect(LoanRules.sums(_loan()..status = 'pending'), isNotNull);
      expect(LoanRules.sums(_loan()..status = 'incomplete'), isNotNull);
    });
  });

  group('the number of installments', () {
    test('fits the term', () {
      expect(LoanRules.countFault(_loan()), isNull);
      expect(LoanRules.countFault(_loan()..installments = 6), isNull);
      expect(LoanRules.mostInstallments(_loan()), 12);
      expect(LoanRules.mostInstallments(_loan()..measure = 'week'), 48);
      expect(LoanRules.mostInstallments(_loan()..measure = 'quarter'), 3);
    });

    test('more than the term has room for is remarked on', () {
      expect(
        LoanRules.countFault(_loan()..installments = 13),
        CountFault.tooMany,
      );
      expect(
        LoanRules.countFault(_loan()..measure = 'quarter'),
        CountFault.tooMany,
      );
    });

    test('a gap longer than the whole term', () {
      expect(
        LoanRules.countFault(
          _loan()
            ..term = 2
            ..installments = 1
            ..measure = 'quarter',
        ),
        CountFault.intervalTooLong,
      );
    });

    test('nought is not a number of installments', () {
      expect(
        LoanRules.countFault(_loan()..installments = 0),
        CountFault.notPositive,
      );
    });

    test('nothing is said before there is something to say it of', () {
      expect(LoanRules.countFault(_loan()..installments = null), isNull);
      expect(LoanRules.countFault(_loan()..term = null), isNull);
    });

    test('a remark does not stop the sums', () {
      final d = _loan()..installments = 13;
      expect(LoanRules.sums(d)!.installment, 907692);
      expect(LoanRules.faults(d, submit: true), isEmpty);
    });
  });

  group('an installment set by hand', () {
    test('makes the total, and the interest what is left over', () {
      final made = LoanRules.sums(_loan()..manual = 1000000)!;
      expect(made.installment, 1000000);
      expect(made.amount, 12000000);
      expect(made.interest, 2000000);
    });

    test('never less than no interest', () {
      final made = LoanRules.sums(_loan()..manual = 500000)!;
      expect(made.amount, 6000000);
      expect(made.interest, 0);
    });

    test('the formula still says what it would have been', () {
      final d = _loan()..manual = 1000000;
      expect(LoanRules.calculated(d)!.installment, 983333);
    });

    test('is known again on a loan read back', () {
      final stored = _loan()
        ..amount = 12000000
        ..interest = 2000000
        ..installment = 1000000;
      expect(LoanRules.opened(stored).manual, 1000000);
      // One that is what the formula gives was not set by hand.
      expect(LoanRules.opened(stored..installment = 983333).manual, isNull);
    });

    test('needs a number of installments to multiply by', () {
      expect(LoanRules.adjustable(_loan()), isTrue);
      expect(LoanRules.adjustable(_loan()..installments = null), isFalse);
      expect(LoanRules.adjustable(_loan()..status = 'approved'), isFalse);
    });

    test('changed terms are not the same terms', () {
      final was = _loan()..manual = 1000000;
      expect(was.copy().sameTerms(was), isTrue);
      expect((was.copy()..principal = 1).sameTerms(was), isFalse);
      expect((was.copy()..rate = .2).sameTerms(was), isFalse);
      expect((was.copy()..term = 6).sameTerms(was), isFalse);
      expect((was.copy()..unit = 'week').sameTerms(was), isFalse);
      expect((was.copy()..installments = 6).sameTerms(was), isFalse);
      expect((was.copy()..compounded = true).sameTerms(was), isFalse);
      // Who it is to has nothing to do with the sums.
      expect((was.copy()..guarantor = 'p9').sameTerms(was), isTrue);
    });
  });

  group('what is asked for, in order', () {
    test('a draft needs its three people and nothing else', () {
      expect(LoanRules.faults(LoanDraft(), submit: false), [
        (LoanKey.account, DraftFault.needed),
        (LoanKey.guarantor, DraftFault.needed),
        (LoanKey.officer, DraftFault.needed),
      ]);
      expect(
        LoanRules.faults(
          LoanDraft(account: 'a', guarantor: 'g', officer: 'o'),
          submit: false,
        ),
        isEmpty,
      );
    });

    test('one sent for approval needs its terms too, top to bottom', () {
      expect(
        [for (final f in LoanRules.faults(LoanDraft(), submit: true)) f.$1],
        [
          LoanKey.account,
          LoanKey.guarantor,
          LoanKey.officer,
          LoanKey.principal,
          LoanKey.rate,
          LoanKey.term,
          LoanKey.installments,
        ],
      );
      expect(LoanRules.faults(_loan(), submit: true), isEmpty);
    });

    test('nought is said to be nought, not missing', () {
      expect(
        LoanRules.faults(
          _loan()
            ..principal = 0
            ..installments = 0,
          submit: true,
        ),
        [
          (LoanKey.principal, DraftFault.notPositive),
          (LoanKey.installments, DraftFault.notPositive),
        ],
      );
    });

    test('what the table demands is asked of a draft as well', () {
      final d = LoanDraft(account: 'a', guarantor: 'g', officer: 'o');
      expect(
        LoanRules.faults(
          d,
          submit: false,
          required: {LoanKey.principal, LoanKey.processingFee},
          extras: ['purpose', 'branch'],
        ),
        [
          (LoanKey.principal, DraftFault.needed),
          (LoanKey.processingFee, DraftFault.needed),
          ('purpose', DraftFault.needed),
          ('branch', DraftFault.needed),
        ],
      );
      d.extras['purpose'] = 'Stock';
      d.extras['branch'] = <String>[];
      expect(
        LoanRules.faults(d, submit: false, extras: ['purpose', 'branch']),
        [('branch', DraftFault.needed)],
      );
    });
  });

  group('what a new loan is written with', () {
    test('everything filled in, the sums, and the count still to come', () {
      final data = LoanRules.created(
        _loan()..processingFee = 100000,
        columns: _columns,
        fields: _fields,
        status: 'pending',
      );
      expect(data, {
        'c_account': 'a1',
        'c_guarantor': 'p1',
        'c_officer': 'e1',
        'c_principal': 10000000,
        'c_rate': .18,
        'c_repaymentTerm': 12,
        'c_unit': 'month',
        'c_installments': 12,
        'c_measure': 'month',
        'c_compounded': false,
        'c_processingFee': 100000,
        'c_amount': 11800000,
        'c_interest': 1800000,
        'c_installment': 983333,
        'c_due': 12,
        'c_status': 'pending',
      });
      // Money goes as whole minor units.
      for (final key in ['c_principal', 'c_amount', 'c_installment']) {
        expect(data[key], isA<int>());
      }
    });

    test('a draft leaves the status to the table', () {
      final data = LoanRules.created(
        LoanDraft(account: 'a', guarantor: 'g', officer: 'o'),
        columns: _columns,
        fields: _fields,
      );
      expect(data.containsKey('c_status'), isFalse);
      // Nothing empty is sent, and no sums that cannot be worked out.
      expect(data, {
        'c_account': 'a',
        'c_guarantor': 'g',
        'c_officer': 'o',
        'c_unit': 'month',
        'c_measure': 'month',
        'c_compounded': false,
      });
    });

    test('only columns the workspace has and the person may write', () {
      final data = LoanRules.created(
        _loan(),
        columns: {..._columns}..remove(LoanKey.insurance),
        fields: {..._fields}..remove(LoanKey.interest),
        many: {LoanKey.guarantor},
      );
      expect(data.containsKey('c_interest'), isFalse);
      expect(data['c_guarantor'], ['p1']);
      expect(data['c_amount'], 11800000);
    });

    test('an installment set by hand is what is written', () {
      final data = LoanRules.created(
        _loan()..manual = 1000000,
        columns: _columns,
        fields: _fields,
      );
      expect(data['c_installment'], 1000000);
      expect(data['c_amount'], 12000000);
      expect(data['c_interest'], 2000000);
    });

    test("the workspace's own columns go as they are", () {
      final d = _loan()
        ..extras['purpose'] = 'Stock'
        ..extras['opened'] = DateTime.utc(2026, 12, 23)
        ..extras['empty'] = null;
      final data = LoanRules.created(d, columns: _columns, fields: _fields);
      expect(data['purpose'], 'Stock');
      expect(data['opened'], '2026-12-23T00:00:00.000Z');
      expect(data.containsKey('empty'), isFalse);
    });
  });

  group('what a change writes', () {
    LoanDraft stored() => LoanRules.opened(
      _loan()
        ..status = 'incomplete'
        ..due = 12
        ..amount = 11800000
        ..interest = 1800000
        ..installment = 983333,
    );

    Map<String, dynamic> changed(LoanDraft was, LoanDraft now, {String? to}) =>
        LoanRules.changed(
          was,
          now,
          columns: _columns,
          fields: _fields,
          status: to,
        );

    test('nothing when nothing changed', () {
      final was = stored();
      expect(changed(was, was.copy()), isEmpty);
    });

    test('only the column that did', () {
      final was = stored();
      expect(changed(was, was.copy()..guarantor = 'p2'), {'c_guarantor': 'p2'});
      expect(changed(was, was.copy()..processingFee = 5000), {
        'c_processingFee': 5000,
      });
    });

    test('a changed term takes its sums with it', () {
      final was = stored();
      expect(changed(was, was.copy()..principal = 20000000), {
        'c_principal': 20000000,
        'c_amount': 23600000,
        'c_interest': 3600000,
        'c_installment': 1966667,
      });
    });

    test('a fee cleared is written as empty', () {
      final was = stored()..insurance = 5000;
      expect(changed(was, was.copy()..insurance = null), {'c_insurance': null});
    });

    test('sums are left alone while the terms are', () {
      // Stored sums that are not what the formula gives are not put
      // right behind the person's back.
      final was = stored()..amount = 11800001;
      expect(changed(was, was.copy()..officer = 'e2'), {'c_officer': 'e2'});
    });

    test('an installment set by hand, and going back to the formula', () {
      final was = stored();
      final set = was.copy()..manual = 1000000;
      expect(changed(was, set), {
        'c_amount': 12000000,
        'c_interest': 2000000,
        'c_installment': 1000000,
      });
      final kept = LoanRules.opened(
        was.copy()
          ..amount = 12000000
          ..interest = 2000000
          ..installment = 1000000,
      );
      expect(kept.manual, 1000000);
      expect(changed(kept, kept.copy()..manual = null), {
        'c_amount': 11800000,
        'c_interest': 1800000,
        'c_installment': 983333,
      });
    });

    test('sent for approval, the status alone', () {
      final was = stored();
      expect(changed(was, was.copy(), to: 'pending'), {'c_status': 'pending'});
      // Already waiting: nothing to say again.
      final waiting = stored()..status = 'pending';
      expect(changed(waiting, waiting.copy(), to: 'pending'), isEmpty);
    });

    test('the count still to come is filled in only where it was empty', () {
      final was = stored();
      expect(
        changed(was, was.copy()..installments = 6).containsKey('c_due'),
        isFalse,
      );
      final bare = stored()..due = null;
      expect(changed(bare, bare.copy())['c_due'], 12);
    });

    test('never a column kept from the person', () {
      final was = stored();
      final data = LoanRules.changed(
        was,
        was.copy()
          ..principal = 20000000
          ..guarantor = 'p2',
        columns: _columns,
        fields: {..._fields}..removeAll([LoanKey.guarantor, LoanKey.amount]),
      );
      expect(data.keys, isNot(contains('c_guarantor')));
      expect(data.keys, isNot(contains('c_amount')));
      expect(data['c_principal'], 20000000);
    });
  });

  group('the drafts are a list of their own', () {
    test('a loan with no status, or an incomplete one, is a draft', () {
      final now = DateTime(2026, 12, 23, 12);
      final window = LoanWindow.of(LoanList.drafts, now);
      expect(window.admits('incomplete', null), isTrue);
      expect(window.admits(null, null), isTrue);
      expect(window.admits('', null), isTrue);
      expect(window.admits('pending', null), isFalse);
      expect(LoanWindow.of(LoanList.pending, now).admits(null, null), isFalse);
    });
  });

  group('in the demo', () {
    setUp(DemoFinaxt.reset);

    test('there are people to choose, and a search narrows them', () {
      for (final field in LoanKey.people) {
        expect(DemoFinaxt.parties(field, ''), isNotEmpty);
      }
      final found = DemoFinaxt.parties(LoanKey.guarantor, '顾');
      expect(found, isNotEmpty);
      expect(found.every((p) => p.name.contains('顾')), isTrue);
      expect(DemoFinaxt.officer().id, DemoFinaxt.me);
    });

    test('a loan made is a draft in the book, then waits', () async {
      final before = await DemoFinaxt.count(LoanList.drafts, everyone: false);
      final account = DemoFinaxt.parties(LoanKey.account, '').first;
      final d = _loan()
        ..account = account.id
        ..officer = DemoFinaxt.me;
      DemoFinaxt.create('n1', d, submit: false);
      // The same name twice is one loan.
      DemoFinaxt.create('n1', d, submit: false);
      expect(
        await DemoFinaxt.count(LoanList.drafts, everyone: false),
        before! + 1,
      );
      final made = (DemoFinaxt.loan('n1')).loan;
      expect(made.borrower, account.name);
      expect(made.status, 'incomplete');
      expect(made.amount, 11800000);
      expect(made.installment, 983333);

      // Changed: an installment by hand is kept and known again.
      expect(
        DemoFinaxt.update('n1', d.copy()..manual = 1000000, submit: false),
        isTrue,
      );
      expect((DemoFinaxt.loan('n1')).loan.amount, 12000000);
      expect(DemoFinaxt.opened('n1').draft.manual, 1000000);

      final pending = await DemoFinaxt.count(LoanList.pending, everyone: false);
      expect(DemoFinaxt.submit('n1'), SaveState.done);
      expect(DemoFinaxt.submit('n1'), SaveState.moved);
      expect(
        await DemoFinaxt.count(LoanList.pending, everyone: false),
        pending! + 1,
      );
      expect(await DemoFinaxt.count(LoanList.drafts, everyone: false), before);
    });

    test('a draft without its people is not sent', () {
      DemoFinaxt.create('n2', LoanDraft(account: 'c1'), submit: false);
      expect(DemoFinaxt.submit('n2'), SaveState.missing);
    });
  });

  group('the form', () {
    testWidgets('works the loan out as it is typed', (tester) async {
      await _phone(tester);
      await tester.pumpWidget(_stage(_Desk()));
      await tester.pumpAndSettle();
      expect(find.text('New loan'), findsOneWidget);
      // Nothing to show yet.
      expect(find.textContaining('Enter the principal'), findsOneWidget);

      await tester.enterText(_field(0), '100000');
      await tester.enterText(_field(1), '18');
      await tester.enterText(_field(2), '12');
      await tester.pump();
      // The principal is marked off as typed, and the number of
      // installments has followed the term.
      expect(find.text('100,000'), findsOneWidget);
      expect(tester.widget<EditableText>(_field(3)).controller.text, '12');
      expect(find.text('118,000'), findsOneWidget);
      expect(find.text('18,000'), findsOneWidget);
      expect(find.text('9,833.33'), findsOneWidget);

      // A different rate, at once.
      await tester.enterText(_field(1), '24');
      await tester.pump();
      expect(find.text('124,000'), findsOneWidget);

      // More installments than months: remarked on, still worked out.
      await tester.enterText(_field(3), '15');
      await tester.pump();
      expect(find.textContaining('At most 12 installments fit'), findsWidgets);
      expect(find.text('8,266.67'), findsOneWidget);
    });

    testWidgets('is not sent for approval until its people are chosen', (
      tester,
    ) async {
      await _phone(tester);
      final desk = _Desk();
      final saved = <SaveOutcome>[];
      await tester.pumpWidget(_stage(desk, saved: saved));
      await tester.pumpAndSettle();

      await tester.enterText(_field(0), '100000');
      await tester.enterText(_field(1), '18');
      await tester.enterText(_field(2), '12');
      await tester.pump();
      await tester.tap(find.text('Submit for approval'));
      await tester.pumpAndSettle();
      expect(desk.created, isEmpty);
      expect(find.text('Choose who the loan is for.'), findsOneWidget);
      expect(find.text('Choose a guarantor.'), findsOneWidget);
      expect(find.text('Choose the loan officer.'), findsOneWidget);

      // Nor saved as a draft without them.
      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();
      expect(desk.created, isEmpty);

      Future<void> choose(String row, String person) async {
        await tester.tap(find.text(row));
        await tester.pumpAndSettle();
        await tester.tap(find.text(person));
        await tester.pumpAndSettle();
      }

      await choose('Choose borrower', 'account person 2');
      await choose('Guarantor', 'guarantor person 1');
      await choose('Loan officer', 'officer person 3');
      expect(find.text('Choose who the loan is for.'), findsNothing);
      expect(find.text('account person 2'), findsOneWidget);

      await tester.tap(find.text('Submit for approval'));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(desk.created, hasLength(1));
      final (d, submit) = desk.created.single;
      expect(submit, isTrue);
      expect(d.account, 'account2');
      expect(d.guarantor, 'guarantor1');
      expect(d.officer, 'officer3');
      expect(d.principal, 10000000);
      expect(d.rate, .18);
      expect(d.installments, 12);
      expect(saved.single.state, SaveState.done);
    });

    testWidgets('speaks Chinese', (tester) async {
      await _phone(tester);
      await tester.pumpWidget(_stage(_Desk(), locale: 'zh'));
      await tester.pumpAndSettle();
      for (final words in [
        '新建贷款',
        '选择借款人',
        '本金',
        '年利率',
        '担保人',
        '保存草稿',
        '提交审批',
      ]) {
        expect(find.text(words), findsOneWidget, reason: words);
      }
      await tester.tap(find.text('提交审批'));
      await tester.pumpAndSettle();
      expect(find.text('请选择借款人。'), findsOneWidget);
      expect(find.text('请填写贷款本金。'), findsOneWidget);
    });
  });

  test('found borrowers come nearest first, and a number reads in fours', () {
    const found = [
      LoanParty(id: '4023000011112222', name: 'Zhao Lei', line: 'Li Trading'),
      LoanParty(id: '4023000033334444', name: 'Anna Li'),
      LoanParty(id: '4023000055556666', name: 'Li Wei'),
      LoanParty(id: '4023000077778888', name: 'Chen Bo'),
    ];
    expect(
      [for (final p in LoanForms.nearest(found, 'li')) p.name],
      ['Li Wei', 'Anna Li', 'Zhao Lei', 'Chen Bo'],
    );
    expect(LoanForms.nearest(found, '7777 88').first.name, 'Chen Bo');
    expect(LoanForms.digits('7777-88'), '777788');
    expect(LoanForms.digits('77'), isNull);
    expect(LoanForms.digits('li 77'), isNull);
    expect(LoanForms.grouped('4023000011112222'), '4023 0000 1111 2222');
    expect(LoanForms.grouped(''), '');
  });
}
