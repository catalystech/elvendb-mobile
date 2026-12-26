// Looking for who a loan goes to. First with no screen: which rows
// make which holder, who has one account and who several, who is
// listed under what, who comes first, how a number is found whatever
// way it is typed, and which part of a name is lit up. Then the list
// itself, over the demo's book.
import 'package:elvendb/apps/finaxt/borrower.dart';
import 'package:elvendb/apps/finaxt/borrower_picker.dart';
import 'package:elvendb/apps/finaxt/faces.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/loan_draft.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/finaxt/loan_form_page.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadApp, ShadAppBuilder;

Map<String, dynamic> _person(
  String id,
  String first,
  String last, [
  String mobile = '',
]) => {r'$id': id, 'firstname': first, 'lastname': last, 'mobile': mobile};

Map<String, dynamic> _firm(String id, String name, [Object? owner]) => {
  r'$id': id,
  'name': name,
  'owner': owner,
};

Map<String, dynamic> _account(
  String id,
  String name, {
  Object? person,
  Object? firm,
}) => {r'$id': id, 'name': name, 'individual': person, 'entity': firm};

final _wei = _person('p1', 'Wei', 'Li', '138 0013 8000');
final _anna = _person('p2', 'Anna', 'Li', '186 6741 0915');
final _na = _person('p3', 'Na', 'Li', '139 0574 8821');
final _lei = _person('p4', 'Lei', 'Zhao');
final _trading = _firm('f1', 'Li Trading Ltd', _lei);

/// Li Wei has two accounts, Anna Li one, the company one, Li Na none.
List<Holder> _book() => Holders.gather(
  accounts: [
    _account('4023000011112222', 'Personal loan', person: _wei),
    _account('4023000033334444', 'Anna Li', person: _anna),
    _account('4023000077778888', 'Working capital', firm: _trading),
    _account('4023000055556666', 'Vehicle loan', person: _wei),
  ],
  people: [_wei, _na],
  firms: [_trading],
);

/// The demo's book behind the form's desk.
class _Desk extends LoanDesk {
  _Desk({this.adds = true});

  final bool adds;
  final asked = <String>[];

  /// Answers kept back until the test lets them go, by what was typed.
  final held = <String, Future<void>>{};

  @override
  LoanSpec spec() => LoanSpec.whole();

  @override
  String newId() => 'new';

  @override
  Future<LoanParty?> me(LoanSpec spec) async => null;

  @override
  bool get addsBorrowers => adds;

  @override
  ({bool person, bool company}) get opens => (person: adds, company: adds);

  @override
  bool byHolder(LoanSpec spec) => true;

  @override
  Future<List<Holder>> holders(String text) async {
    asked.add(text);
    final found = DemoFinaxt.holders(text);
    await held[text];
    return found;
  }

  @override
  Future<Map<String, int>?> loanCounts(List<String> accounts) async =>
      DemoFinaxt.loanCounts(accounts);

  @override
  BorrowerDesk get borrowers => _Borrowers();
}

class _Borrowers extends BorrowerDesk {
  @override
  BorrowerSpec spec() => DemoFinaxt.borrowerSpec();

  @override
  String newId() => 'new-holder';

  @override
  Future<BorrowerOutcome> save(
    BorrowerSpec spec,
    BorrowerDraft d,
    BorrowerAttempt attempt,
  ) => BorrowerForms.save(spec, d, attempt, wire: DemoFinaxt.wire);
}

Widget _app(Widget home, {String locale = 'en'}) => ShadApp.custom(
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

/// A page with one button, which opens the list and keeps what was
/// chosen.
Widget _stage(
  _Desk desk,
  List<LoanParty?> got, {
  String locale = 'en',
  String? chosen,
}) => _app(
  locale: locale,
  Builder(
    builder: (context) => Center(
      child: DeckButton(
        label: 'open',
        onPressed: () async => got.add(
          await pickBorrower(
            context,
            desk: desk,
            title: S.of(context).finBorrower,
            chosen: chosen,
          ),
        ),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester, Widget stage) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(stage);
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText).first, text);
  // Past the wait that lets typing finish.
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// A holder's name on their row, and not the initials on their disc
/// or what is typed in the search field.
Finder _row(String name) =>
    find.descendant(of: find.byType(Marked), matching: find.text(name));

/// The tick of the one chosen.
final _tick = find.byWidgetPredicate(
  (w) => w is MarkIcon && w.mark == Mark.check,
);

void main() {
  setUp(() {
    DemoFinaxt.reset();
    DemoHr.limited = false;
    FxFaces.finder = (_) async => null;
    FxFaces.forget();
  });
  tearDown(() {
    DemoHr.limited = false;
    FxFaces.finder = null;
  });

  group('accounts are put together by who holds them', () {
    test(
      'each holder once, with all their accounts, where they first came',
      () {
        final book = _book();
        expect(
          [for (final h in book) h.name],
          ['Wei Li', 'Anna Li', 'Li Trading Ltd', 'Na Li'],
        );
        final wei = book.first;
        expect(wei.company, isFalse);
        expect(wei.mobile, '138 0013 8000');
        expect(
          [for (final a in wei.accounts) a.name],
          ['Personal loan', 'Vehicle loan'],
        );
        expect(wei.accounts.first.number, '4023000011112222');
        final firm = book[2];
        expect(firm.company, isTrue);
        expect(firm.owner, 'Lei Zhao');
        expect(firm.firmId, 'f1');
        expect(firm.accounts, hasLength(1));
        // Found by her own row, and no account links to her.
        expect(book.last.accounts, isEmpty);
      },
    );

    test('the same account twice is one account', () {
      final book = Holders.gather(
        accounts: [
          _account('4023000011112222', 'Personal loan', person: _wei),
          _account('4023000011112222', 'Personal loan', person: _wei),
        ],
      );
      expect(book.single.accounts, hasLength(1));
    });

    test('two people of one name are two holders', () {
      final book = Holders.gather(
        accounts: [
          _account('4023000000000001', 'A', person: _person('a', '伟', '李')),
          _account('4023000000000002', 'B', person: _person('b', '伟', '李')),
        ],
      );
      expect(book, hasLength(2));
      // Family name first, no space.
      expect(book.first.name, '李伟');
    });

    test('an account whose holder cannot be read is listed as itself', () {
      final book = Holders.gather(
        accounts: [_account('4023000099990000', 'Reserve', person: 'p9')],
      );
      expect(book.single.name, 'Reserve');
      expect(book.single.known, isFalse);
      expect(book.single.firmId, isNull);
    });

    test('columns kept from the role are not read', () {
      final book = Holders.gather(
        accounts: [_account('4023000011112222', 'Personal loan', person: _wei)],
        keys: const HolderKeys(
          individual: 'individual',
          accountName: 'name',
          first: 'firstname',
          last: 'lastname',
        ),
      );
      expect(book.single.name, 'Wei Li');
      expect(book.single.mobile, '');
    });

    test('an id that is no number is not shown as one', () {
      expect(Holders.numberOf('4023 0000-1111 2222'), '4023000011112222');
      expect(Holders.numberOf('65f0c1a2b3'), '');
    });
  });

  group('what a row says', () {
    String owner(String name) => 'Owner $name';

    test('one account: the mobile or the owner, and the number in fours', () {
      final book = _book();
      expect(
        Holders.line(book[1], owner: owner),
        '186 6741 0915 · 4023 0000 3333 4444',
      );
      expect(
        Holders.line(book[2], owner: owner),
        'Owner Lei Zhao · 4023 0000 7777 8888',
      );
    });

    test('several, or none: no number', () {
      final book = _book();
      expect(Holders.line(book[0], owner: owner), '138 0013 8000');
      expect(Holders.line(book[3], owner: owner), '139 0574 8821');
    });

    test('the account chosen is who holds it, its name and its number', () {
      final book = _book();
      final party = Holders.party(book[0], book[0].accounts[1]);
      expect(party.id, '4023000055556666');
      expect(party.name, 'Wei Li');
      expect(party.line, 'Vehicle loan · 4023 0000 5555 6666');
      // An account called what its holder is says its number alone.
      final anna = Holders.party(book[1], book[1].accounts.single);
      expect(anna.line, '4023 0000 3333 4444');
      final firm = Holders.party(book[2], book[2].accounts.single);
      expect(firm.company, isTrue);
      expect(firm.firmId, 'f1');
    });
  });

  group('under which heading', () {
    bool any(Holder h) => true;

    test('people, companies, then whoever has no account', () {
      final sections = Holders.sections(_book(), searching: true, opens: any);
      expect(
        [for (final s in sections) s.group],
        [HolderGroup.people, HolderGroup.companies, HolderGroup.none],
      );
      expect([for (final s in sections) s.holders.length], [2, 1, 1]);
      expect(sections.every((s) => s.headed), isTrue);
    });

    test('nobody without an account when nothing is searched for', () {
      final sections = Holders.sections(_book(), searching: false, opens: any);
      expect(
        [for (final s in sections) s.group],
        [HolderGroup.people, HolderGroup.companies],
      );
    });

    test('nor when an account cannot be opened for them', () {
      final sections = Holders.sections(
        _book(),
        searching: true,
        opens: (h) => false,
      );
      expect(sections.any((s) => s.group == HolderGroup.none), isFalse);
    });

    test('a group with nobody in it is not there', () {
      final people = [
        for (final h in _book())
          if (!h.company && h.accounts.isNotEmpty) h,
      ];
      final sections = Holders.sections(people, searching: true, opens: any);
      expect([for (final s in sections) s.group], [HolderGroup.people]);
    });

    test('one kind alone is listed under no heading', () {
      final people = Holders.sections(
        _book(),
        kind: HolderKind.people,
        searching: true,
        opens: any,
      );
      expect(
        [
          for (final s in people)
            for (final h in s.holders) h.name,
        ],
        ['Wei Li', 'Anna Li', 'Na Li'],
      );
      expect(people.any((s) => s.headed), isFalse);
      final firms = Holders.sections(
        _book(),
        kind: HolderKind.companies,
        searching: true,
        opens: any,
      );
      expect(
        [
          for (final s in firms)
            for (final h in s.holders) h.name,
        ],
        ['Li Trading Ltd'],
      );
    });
  });

  group('who comes first', () {
    test('a name that starts with it, then one that holds it, then the '
        'rest', () {
      final found = Holders.arrange(_book(), 'li');
      expect(
        [for (final h in found) h.name],
        ['Li Trading Ltd', 'Wei Li', 'Anna Li', 'Na Li'],
      );
      final loan = Holders.arrange(_book(), 'vehicle');
      expect(loan.first.name, 'Wei Li');
    });

    test('an account number before any name', () {
      final found = Holders.arrange(_book(), '7777 88');
      expect(found.first.name, 'Li Trading Ltd');
      expect(found.first.accounts.single.hit, isTrue);
    });

    test('a number is found however it is typed', () {
      for (final typed in ['55556666', '5555 6666', '5555-6666', ' 555 566 ']) {
        final found = [
          for (final h in _book())
            if (Holders.matches(h, typed)) h,
        ];
        expect([for (final h in found) h.name], ['Wei Li'], reason: typed);
      }
      // Two digits are no number.
      expect(LoanForms.digits('55'), isNull);
      expect(_book().any((h) => Holders.matches(h, '99 99')), isFalse);
    });

    test('a mobile, a name and an account name all find their holder', () {
      List<String> names(String typed) => [
        for (final h in _book())
          if (Holders.matches(h, typed)) h.name,
      ];
      expect(names('186 6741'), ['Anna Li']);
      expect(names('ANNA'), ['Anna Li']);
      expect(names('working cap'), ['Li Trading Ltd']);
      expect(names('nobody'), isEmpty);
    });

    test('the account that was found is marked, and its holder laid open', () {
      final byNumber = Holders.arrange(_book(), '5555 66');
      final wei = byNumber.first;
      expect(wei.name, 'Wei Li');
      expect([for (final a in wei.accounts) a.hit], [false, true]);
      expect(Holders.opened(byNumber), wei.key);

      final byName = Holders.arrange(_book(), 'vehicle');
      expect([for (final a in byName.first.accounts) a.hit], [false, true]);
      expect(Holders.opened(byName), byName.first.key);
    });

    test('found by their own name, nobody is laid open', () {
      final found = Holders.arrange(_book(), 'wei');
      expect(found.first.accounts.any((a) => a.hit), isFalse);
      expect(Holders.opened(found), isNull);
      // Someone with one account has nothing to lay open.
      expect(Holders.opened(Holders.arrange(_book(), '3333 44')), isNull);
    });
  });

  group('the part that was typed is lit up', () {
    test('whatever the case', () {
      expect(Holders.marks('Li Wei', 'li'), [(0, 2)]);
      expect(Holders.marks('Anna Li', 'LI'), [(5, 7)]);
      expect(Holders.marks('Li Wei', 'x'), isEmpty);
      expect(Holders.marks('Li Wei', ''), isEmpty);
    });

    test('in Chinese', () {
      expect(Holders.marks('李伟', '李'), [(0, 1)]);
      expect(Holders.marks('宁波李氏贸易有限公司', '李氏'), [(2, 4)]);
      expect(Holders.marks('欧阳明轩', '明轩'), [(2, 4)]);
    });

    test('across the spaces of a number', () {
      expect(Holders.marks('4023 0000 5555 6666', '55556'), [(10, 16)]);
      expect(Holders.marks('4023 0000 5555 6666', '5555 66'), [(10, 17)]);
      expect(Holders.marks('138 5712 0046', '5712-00'), [(4, 11)]);
    });

    test('a name typed without its space, or the other way round', () {
      expect(Holders.marks('Li Wei', 'liwei'), [(0, 6)]);
      expect(Holders.marks('Li Wei', 'wei li'), [(0, 2), (3, 6)]);
    });

    test('only the part that is there', () {
      expect(Holders.marks('186 6741 0915 · 4023 0000 3333 4444', '3333'), [
        (26, 30),
      ]);
      expect(Holders.marks('Li Wei', 'li zhao'), [(0, 2)]);
      // Half a number found somewhere else is not the number.
      expect(Holders.marks('138 5712 6120', '6120 0073'), isEmpty);
    });
  });

  group("the demo's book", () {
    test('has people with one account, with several, and with none', () {
      final all = DemoFinaxt.holders('');
      expect(all.every((h) => h.accounts.isNotEmpty), isTrue);
      expect(all.length, lessThanOrEqualTo(Holders.most));
      int accounts(String name) =>
          all.firstWhere((h) => h.name == name).accounts.length;
      expect(accounts('顾晓东'), 2);
      expect(accounts('张伟'), 3);
      expect(accounts('沈雨桐'), 1);
      expect(accounts('宁波海通物流有限公司'), 2);
      expect(accounts('绍兴明远包装有限公司'), 1);
      expect(all.firstWhere((h) => h.company).owner, isNotEmpty);
    });

    test('two people of one name are told apart by their mobiles', () {
      final found = DemoFinaxt.holders('李伟');
      final same = [
        for (final h in found)
          if (h.name == '李伟') h.mobile,
      ];
      expect(same, hasLength(2));
      expect(same.toSet(), hasLength(2));
    });

    test('a search brings whoever has no account yet', () {
      final found = DemoFinaxt.holders('李');
      final none = [
        for (final h in found)
          if (h.accounts.isEmpty) h.name,
      ];
      expect(none, ['李娜']);
      expect(found.any((h) => h.company && h.name.contains('李氏')), isTrue);
    });

    test('an account already lent to says how many loans', () {
      final wei = DemoFinaxt.holders('张伟').first;
      final counts = DemoFinaxt.loanCounts([
        for (final a in wei.accounts) a.id,
      ]);
      expect(counts.values.fold<int>(0, (a, b) => a + b), 1);
    });
  });

  group('the list', () {
    testWidgets('is of holders, never of bare accounts', (tester) async {
      await _open(tester, _stage(_Desk(), []));
      expect(find.text('New borrower'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      // The two headings, and the switch.
      expect(find.text('People'), findsNWidgets(2));
      expect(find.text('Companies'), findsNWidgets(2));
      expect(find.text('No account yet'), findsNothing);
      // One row each, however many accounts they have.
      expect(_row('顾晓东'), findsOneWidget);
      expect(_row('张伟'), findsOneWidget);
      expect(find.text('2 accounts'), findsWidgets);
      expect(find.text('3 accounts'), findsOneWidget);
      // No account's own name leads a row.
      expect(find.text('个人经营贷'), findsNothing);
      // One account: its number is on the row.
      expect(find.text('139 0574 4471 · 4023 0044 7100 2093'), findsOneWidget);
      expect(find.text('Owner 顾晓东 · 4023 0000 9100 2254'), findsOneWidget);
    });

    testWidgets('one tap chooses someone with one account', (tester) async {
      final got = <LoanParty?>[];
      await _open(tester, _stage(_Desk(), got));
      await tester.tap(_row('沈雨桐'));
      await tester.pumpAndSettle();
      expect(got.single!.id, '4023004471002093');
      expect(got.single!.name, '沈雨桐');
      expect(got.single!.line, '4023 0044 7100 2093');
      expect(find.byType(BorrowerPicker), findsNothing);
    });

    testWidgets('someone with several opens in place, one at a time', (
      tester,
    ) async {
      final got = <LoanParty?>[];
      await _open(tester, _stage(_Desk(), got));
      await tester.tap(_row('顾晓东'));
      await tester.pumpAndSettle();
      expect(got, isEmpty);
      expect(find.text('个人经营贷'), findsOneWidget);
      expect(find.text('4023 0061 2000 4418'), findsOneWidget);
      expect(find.text('New account for 顾晓东'), findsOneWidget);

      // Another opens, and the first folds away.
      await tester.tap(_row('张伟'));
      await tester.pumpAndSettle();
      expect(find.text('New account for 张伟'), findsOneWidget);
      expect(find.text('New account for 顾晓东'), findsNothing);
      expect(find.text('4023 0061 2000 4418'), findsNothing);
      // The account that has been lent to says so.
      expect(find.text('1 loan'), findsOneWidget);

      await tester.tap(find.text('4023 0088 4100 9902'));
      await tester.pumpAndSettle();
      expect(got.single!.id, '4023008841009902');
      expect(got.single!.name, '张伟');
      expect(got.single!.line, '车辆抵押贷 · 4023 0088 4100 9902');
    });

    testWidgets('an account number lays its holder open', (tester) async {
      await _open(tester, _stage(_Desk(), []));
      await _type(tester, '6120 0073');
      expect(_row('顾晓东'), findsOneWidget);
      expect(find.text('4023 0061 2000 7326'), findsOneWidget);
      expect(find.text('New account for 顾晓东'), findsOneWidget);
      // Nobody else is listed.
      expect(_row('张伟'), findsNothing);
      expect(find.text('Companies'), findsOneWidget);
    });

    testWidgets('a search groups who it finds, and the switch narrows them', (
      tester,
    ) async {
      await _open(tester, _stage(_Desk(), []));
      await _type(tester, '李');
      expect(_row('李伟'), findsNWidgets(2));
      expect(_row('宁波李氏贸易有限公司'), findsOneWidget);
      expect(find.text('No account yet'), findsOneWidget);
      expect(_row('李娜'), findsOneWidget);
      expect(find.text('Open account'), findsOneWidget);

      await tester.tap(find.text('People').first);
      await tester.pumpAndSettle();
      expect(_row('李伟'), findsNWidgets(2));
      expect(_row('李娜'), findsOneWidget);
      expect(_row('宁波李氏贸易有限公司'), findsNothing);
      // Only the switch says People now.
      expect(find.text('People'), findsOneWidget);
      expect(find.text('No account yet'), findsNothing);

      await tester.tap(find.text('Companies'));
      await tester.pumpAndSettle();
      expect(_row('李伟'), findsNothing);
      expect(_row('宁波李氏贸易有限公司'), findsOneWidget);
    });

    testWidgets('nobody found says so, and offers to add them', (tester) async {
      await _open(tester, _stage(_Desk(), []));
      await _type(tester, 'zzzz');
      expect(find.text('No borrower found'), findsOneWidget);
      expect(find.textContaining('add them as a new borrower'), findsOneWidget);
      expect(find.text('New borrower'), findsOneWidget);
      await tester.tap(find.text('New borrower'));
      await tester.pumpAndSettle();
      expect(find.text('Add borrower'), findsOneWidget);
    });

    testWidgets('whoever may add nobody is offered nothing to add', (
      tester,
    ) async {
      await _open(tester, _stage(_Desk(adds: false), []));
      expect(find.text('New borrower'), findsNothing);
      await _type(tester, '李');
      expect(find.text('No account yet'), findsNothing);
      expect(_row('李娜'), findsNothing);
      await _type(tester, '张伟');
      await tester.tap(_row('张伟'));
      await tester.pumpAndSettle();
      expect(find.text('3 accounts'), findsOneWidget);
      expect(find.textContaining('New account for'), findsNothing);
    });

    testWidgets('a late answer to an old search does not replace a newer '
        'one', (tester) async {
      final desk = _Desk();
      await _open(tester, _stage(desk, []));
      desk.held['沈'] = Future<void>.delayed(const Duration(seconds: 5));
      await tester.enterText(find.byType(EditableText).first, '沈');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.byType(EditableText).first, '顾');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(desk.asked, ['', '沈', '顾']);
      expect(_row('顾晓东'), findsOneWidget);
      expect(_row('沈雨桐'), findsNothing);
    });

    testWidgets('the one chosen keeps its tick', (tester) async {
      await _open(tester, _stage(_Desk(), [], chosen: '4023004471002093'));
      expect(_tick, findsOneWidget);
    });

    testWidgets('and one of several is shown, its holder laid open', (
      tester,
    ) async {
      await _open(tester, _stage(_Desk(), [], chosen: '4023006120007326'));
      expect(find.text('4023 0061 2000 7326'), findsOneWidget);
      expect(_tick, findsOneWidget);
    });

    testWidgets('an account is opened for someone who has none, and chosen', (
      tester,
    ) async {
      final got = <LoanParty?>[];
      await _open(tester, _stage(_Desk(), got));
      await _type(tester, '李娜');
      await tester.tap(find.text('Open account'));
      await tester.pumpAndSettle();
      // Only the account is asked for: she is on the books already.
      expect(find.text('New account'), findsOneWidget);
      expect(find.text('李娜'), findsWidgets);
      expect(find.text('First name'), findsNothing);
      expect(find.text('Person'), findsNothing);
      expect(find.text('Save account'), findsOneWidget);
      final people = DemoFinaxt.people('').length;

      await tester.tap(find.text('Save account'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(got, hasLength(1));
      final party = got.single!;
      expect(party.name, '李娜');
      expect(party.id, hasLength(16));
      expect(party.line, LoanForms.grouped(party.id));
      // Nobody was added: she has an account now, that is all.
      expect(DemoFinaxt.people('').length, people);
      final her = DemoFinaxt.holders('李娜').single;
      expect(her.accounts.single.id, party.id);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('one more account for someone who has some', (tester) async {
      final got = <LoanParty?>[];
      await _open(tester, _stage(_Desk(), got));
      await tester.tap(_row('宁波海通物流有限公司'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New account for 宁波海通物流有限公司'));
      await tester.pumpAndSettle();
      expect(find.text('New account'), findsOneWidget);
      expect(find.text('Company name'), findsNothing);
      await tester.enterText(find.byType(EditableText).first, '仓储贷');
      await tester.tap(find.text('Save account'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      final party = got.single!;
      expect(party.name, '宁波海通物流有限公司');
      expect(party.company, isTrue);
      expect(party.firmId, 'f2');
      expect(party.line, '仓储贷 · ${LoanForms.grouped(party.id)}');
      expect(DemoFinaxt.holders('海通').single.accounts, hasLength(3));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('speaks Chinese', (tester) async {
      await _open(tester, _stage(_Desk(), [], locale: 'zh'));
      for (final words in ['借款人', '新建借款人', '全部', '姓名、手机号或账号']) {
        expect(find.text(words), findsOneWidget, reason: words);
      }
      expect(find.text('个人'), findsNWidgets(2));
      expect(find.text('公司'), findsNWidgets(2));
      expect(find.text('3 个账户'), findsOneWidget);
      expect(find.text('负责人 顾晓东 · 4023 0000 9100 2254'), findsOneWidget);
      await _type(tester, '李');
      expect(find.text('尚无账户'), findsOneWidget);
      expect(find.text('开户'), findsOneWidget);
      await _type(tester, '张伟');
      await tester.tap(_row('张伟'));
      await tester.pumpAndSettle();
      expect(find.text('为张伟新开账户'), findsOneWidget);
      expect(find.text('1 笔贷款'), findsOneWidget);
      await _type(tester, 'zzzz');
      expect(find.text('没有找到借款人'), findsOneWidget);
    });
  });

  group('the form', () {
    testWidgets('keeps who was chosen, with the account in fours', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(LoanFormPage(desk: _Desk())));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose borrower'));
      await tester.pumpAndSettle();
      await tester.tap(_row('顾晓东'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('车辆抵押贷'));
      await tester.pumpAndSettle();
      expect(find.text('顾晓东'), findsOneWidget);
      expect(find.text('车辆抵押贷 · 4023 0061 2000 7326'), findsOneWidget);

      // Opened again, the account keeps its tick.
      await tester.tap(find.text('顾晓东'));
      await tester.pumpAndSettle();
      expect(find.byType(BorrowerPicker), findsOneWidget);
      expect(find.text('4023 0061 2000 7326'), findsOneWidget);
      expect(_tick, findsOneWidget);
    });
  });

  test('a draft keeps the account it was made to', () {
    final party = Holders.party(_book()[0], _book()[0].accounts[0]);
    expect(LoanDraft(account: party.id).account, '4023000011112222');
  });
}
