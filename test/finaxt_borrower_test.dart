// Adding a borrower from the phone. First the account's number, made
// as the desktop makes it. Then the rules with no screen: what is asked
// in a workspace, what is wrong, exactly what is written for a person,
// a company and the account, and what a second try writes after the
// first got half way. Then the page.
import 'dart:convert';
import 'dart:math';

import 'package:appwrite/appwrite.dart' show AppwriteException;
import 'package:elvendb/apps/finaxt/borrower.dart';
import 'package:elvendb/apps/finaxt/borrower_page.dart';
import 'package:elvendb/apps/finaxt/loan_draft.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/helpers/fuid_generator.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/l10n/l10n.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/ui/parts.dart';
import 'package:elvendb/ui/theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show ShadApp, ShadAppBuilder;

/// Gives the digits it was handed, one after the other.
class _Digits implements Random {
  _Digits(this.digits);

  final List<int> digits;
  int at = 0;

  @override
  int nextInt(int max) => digits[at++ % digits.length] % max;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

const _at = '2026-11-02T09:00:00.000+00:00';

Map<String, dynamic> _col(
  String key,
  String type, {
  bool required = false,
  bool array = false,
  Object? fallback,
  Map<String, dynamic> more = const {},
}) => {
  'key': key,
  'type': type,
  'array': array,
  'required': required,
  'status': 'available',
  'default': ?fallback,
  r'$createdAt': _at,
  r'$updatedAt': _at,
  ...more,
};

Map<String, dynamic> _link(String key, String to, {bool required = false}) =>
    _col(
      key,
      'relationship',
      required: required,
      more: {'relatedTable': to, 'relationType': 'manyToOne', 'side': 'parent'},
    );

DBTable _table(
  String id,
  List<Map<String, dynamic>> columns, [
  List<Map<String, dynamic>> custom = const [],
]) => DBTable.fromJson(
  {
    r'$id': id,
    'name': id,
    'enabled': true,
    'rowSecurity': false,
    'databaseId': 'db',
    r'$createdAt': _at,
    r'$updatedAt': _at,
    'columns': columns,
    'indexes': const <Map<String, dynamic>>[],
  },
  customization: {
    'table': id,
    'displayNames': const <String>[],
    'separator': ' ',
    'columns': [for (final c in custom) jsonEncode(c)],
  },
);

/// A workspace whose columns have names of their own.
BorrowerBook _book({
  List<Map<String, dynamic>> firmLinks = const [],
  Map<String, String> firmBound = const {'name': 'f_name'},
  List<String> types = const ['individual', 'entity'],
  bool typeNeeded = true,
  List<Map<String, dynamic>> moreAccount = const [],
  List<Map<String, dynamic>> morePerson = const [],
  Set<String> adds = const {'individuals', 'entities', 'accounts'},
  bool Function(DBTable, DBColumn)? kept,
  bool Function(DBTable, DBColumn)? inputs,
  String? prefix = '402',
}) {
  final people = _table(
    'tb_people',
    [
      _col('p_first', 'string'),
      _col('p_last', 'string'),
      _col('p_mobile', 'string'),
      _col('p_mail', 'string', more: {'format': 'email'}),
      _col('p_born', 'datetime'),
      _col(
        'p_sex',
        'string',
        more: {
          'format': 'enum',
          'elements': ['female', 'male'],
        },
      ),
      _col('p_face', 'string'),
      ...morePerson,
    ],
    [
      {'key': 'p_face', 'isFile': true},
      {'key': 'p_scan', 'isFile': true, 'label': 'ID scan'},
      {'key': 'p_born', 'mode': 'date'},
    ],
  );
  final firms = _table('tb_firms', [
    _col('f_name', 'string', required: true),
    _col('f_reg', 'string'),
    ...firmLinks,
  ]);
  final accounts = _table('tb_accounts', [
    _col('a_name', 'string'),
    _col(
      'a_type',
      'string',
      required: typeNeeded,
      more: {'format': 'enum', 'elements': types},
    ),
    _col('a_balance', 'integer'),
    _link('a_person', 'tb_people'),
    _link('a_firm', 'tb_firms'),
    ...moreAccount,
  ]);
  return BorrowerBook(
    individuals: people,
    entities: firms,
    accounts: accounts,
    bound: {
      'individuals': const {
        'firstname': 'p_first',
        'lastname': 'p_last',
        'mobile': 'p_mobile',
        'email': 'p_mail',
        'dob': 'p_born',
        'gender': 'p_sex',
        'avatar': 'p_face',
      },
      'entities': firmBound,
      'accounts': const {
        'name': 'a_name',
        'type': 'a_type',
        'balance': 'a_balance',
        'individual': 'a_person',
        'entity': 'a_firm',
      },
    },
    adds: adds,
    kept: kept ?? (_, _) => false,
    inputs: inputs ?? (_, c) => c.isFile != true,
    prefix: prefix,
  );
}

/// Stands in for the server: keeps what was written, in order, and
/// fails where it is told to.
class _Wire extends BorrowerWire {
  final wrote = <(String, String, Map<String, dynamic>)>[];
  final rows = <String>{};

  /// What each write does, in turn: null goes through; 'lost' goes
  /// through and never answers; 'silent' neither; a number is the
  /// server refusing with it.
  final script = <Object?>[];
  var numbers = ['4021234567890126', '4029876543210985'];
  bool numbersFail = false;

  @override
  Future<void> create(DBTable t, String id, Map<String, dynamic> data) async {
    wrote.add((t.$id, id, data));
    final act = script.isEmpty ? null : script.removeAt(0);
    if (act is int) throw AppwriteException('no', act);
    if (act == 'silent') throw StateError('timeout');
    if (rows.contains('${t.$id}/$id')) throw AppwriteException('there', 409);
    rows.add('${t.$id}/$id');
    if (act == 'lost') throw StateError('timeout');
  }

  @override
  Future<bool?> there(DBTable t, String id) async =>
      rows.contains('${t.$id}/$id');

  @override
  Future<String> accountNumber(DBTable accounts, String? prefix) async {
    if (numbersFail) throw StateError('offline');
    return numbers.removeAt(0);
  }
}

BorrowerDraft _wang(BorrowerSpec spec) => BorrowerDraft()
  ..person['p_first'] = ' 伟 '
  ..person['p_last'] = '陈'
  ..person['p_mobile'] = '138 0000 1111';

/// The page on the demo's workspace, saving into the demo's book.
class _Desk extends BorrowerDesk {
  _Desk({this.build});

  final BorrowerSpec Function()? build;

  @override
  BorrowerSpec spec() => (build ?? DemoFinaxt.borrowerSpec)();

  @override
  String newId() => 'new-holder';

  @override
  Future<List<LoanParty>> people(String text) async => DemoFinaxt.people(text);

  @override
  Future<BorrowerOutcome> save(
    BorrowerSpec spec,
    BorrowerDraft d,
    BorrowerAttempt attempt,
  ) => BorrowerForms.save(spec, d, attempt, wire: DemoFinaxt.wire);
}

Widget _stage(
  BorrowerDesk desk, {
  String locale = 'en',
  List<LoanParty?>? got,
}) => ShadApp.custom(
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
    home: Builder(
      builder: (context) => Center(
        child: DeckButton(
          label: 'open',
          onPressed: () async {
            final party = await Navigator.of(context).push<LoanParty>(
              deckRoute(builder: (_) => BorrowerPage(desk: desk)),
            );
            got?.add(party);
          },
        ),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester, Widget stage) async {
  tester.view.physicalSize = const Size(390, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(stage);
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    DemoFinaxt.reset();
    DemoHr.limited = false;
  });
  tearDown(() => DemoHr.limited = false);

  group('an account\'s number', () {
    test('is the prefix, the digits drawn, and the desktop\'s check digit', () {
      String made(String prefix, List<int> digits, {int length = 16}) =>
          FinaxtAccountNumberGenerator(
            institutionPrefix: prefix,
            totalLength: length,
            random: _Digits(digits),
          ).generate();
      // Worked out by hand from the desktop's rule: every second digit
      // from the right of the body doubled, nines cast out.
      expect(
        made('402', [1, 2, 3, 4, 5, 6, 7, 8, 9, 0, 1, 2]),
        '4021234567890126',
      );
      expect(made('402', [0]), '4020000000000008');
      expect(
        made('402', [9, 8, 7, 6, 5, 4, 3, 2, 1, 0, 9, 8]),
        '4029876543210985',
      );
      // Another workspace's prefix, and a shorter number.
      expect(
        made('88', [1, 2, 3, 4, 5, 6, 7, 8, 9, 0, 1, 2], length: 15),
        '881234567890123',
      );
      // The textbook number.
      expect(made('7992', [7, 3, 9, 8, 7, 1], length: 11), '79927398713');
    });

    test('is sixteen digits that check, whatever is drawn', () {
      final g = FinaxtAccountNumberGenerator(institutionPrefix: '517');
      for (var i = 0; i < 200; i++) {
        final n = g.generate();
        expect(n, hasLength(16));
        expect(n, startsWith('517'));
        expect(g.isValid(n), isTrue, reason: n);
      }
    });

    test('one digit wrong, or two swapped, does not check', () {
      final g = FinaxtAccountNumberGenerator();
      expect(g.isValid('4021234567890126'), isTrue);
      expect(g.isValid('4021 2345 6789 0126'), isTrue);
      expect(g.isValid('4021234567890127'), isFalse);
      expect(g.isValid('4021234567980126'), isFalse);
      expect(g.isValid('5021234567890126'), isFalse);
      expect(g.isValid('402123456789012'), isFalse);
      expect(g.isValid('40212345678901x6'), isFalse);
    });

    test('a prefix as long as the number is refused', () {
      expect(
        () => FinaxtAccountNumberGenerator(
          institutionPrefix: '1234',
          totalLength: 4,
        ),
        throwsArgumentError,
      );
    });

    test('one that is taken is passed over for the next', () async {
      final g = FinaxtAccountNumberGenerator(
        random: _Digits([1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2]),
      );
      final asked = <String>[];
      final got = await g.generateUnique(
        exists: (n) async {
          asked.add(n);
          return asked.length == 1;
        },
      );
      expect(asked, hasLength(2));
      expect(got, asked.last);
      expect(got, isNot(asked.first));
      await expectLater(
        g.generateUnique(exists: (_) async => true, maxAttempts: 3),
        throwsStateError,
      );
    });
  });

  group('what the page asks for', () {
    test('a person, a company and an account, by the workspace\'s columns', () {
      final spec = BorrowerSpec.build(_book());
      expect(spec.any, isTrue);
      expect(
        [for (final a in spec.person!.asks) (a.field, a.key, a.kind)],
        [
          ('firstname', 'p_first', AskKind.text),
          ('lastname', 'p_last', AskKind.text),
          ('mobile', 'p_mobile', AskKind.text),
          ('gender', 'p_sex', AskKind.choice),
          ('dob', 'p_born', AskKind.day),
          ('email', 'p_mail', AskKind.text),
        ],
      );
      expect(spec.avatar?.key, 'p_face');
      expect([for (final a in spec.firm!.asks) a.key], ['f_name']);
      // Balance, and the links, are not asked for.
      expect([for (final a in spec.account!.asks) a.key], ['a_name']);
      expect(spec.account!.extras, isEmpty);
      expect(spec.personLink?.key, 'a_person');
      expect(spec.firmLink?.key, 'a_firm');
      expect(spec.types, ['individual', 'entity']);
    });

    test('whatever else a company has mapped is asked too', () {
      final spec = BorrowerSpec.build(
        _book(firmBound: const {'name': 'f_name', 'registration': 'f_reg'}),
      );
      expect(
        [for (final a in spec.firm!.asks) (a.field, a.key)],
        [('name', 'f_name'), ('registration', 'f_reg')],
      );
    });

    test(
      'the company\'s person: the app\'s owner, or the one link there is',
      () {
        // The owner the app names, though another column links to people.
        final named = BorrowerSpec.build(
          _book(
            firmLinks: [
              _link('f_boss', 'tb_people'),
              _link('f_contact', 'tb_people'),
            ],
            firmBound: const {'name': 'f_name', 'owner': 'f_boss'},
          ),
        );
        expect(named.owner?.key, 'f_boss');
        // The other link is one more of the company's mapped columns.
        expect([for (final a in named.firm!.asks) a.key], ['f_name']);

        final single = BorrowerSpec.build(
          _book(firmLinks: [_link('f_boss', 'tb_people')]),
        );
        expect(single.owner?.key, 'f_boss');

        // Two that might be it, and none named: there is no telling.
        final two = BorrowerSpec.build(
          _book(
            firmLinks: [
              _link('f_boss', 'tb_people'),
              _link('f_contact', 'tb_people'),
            ],
          ),
        );
        expect(two.owner, isNull);
        expect(two.firm!.blocked, isNull);
        expect(BorrowerSpec.build(_book()).owner, isNull);
      },
    );

    test('a role that may not add accounts, people or companies', () {
      expect(
        BorrowerSpec.build(_book(adds: const {'individuals', 'entities'})).any,
        isFalse,
      );
      final people = BorrowerSpec.build(
        _book(adds: const {'individuals', 'accounts'}),
      );
      expect(people.person, isNotNull);
      expect(people.firm, isNull);
      final firms = BorrowerSpec.build(
        _book(adds: const {'entities', 'accounts'}),
      );
      expect(firms.person, isNull);
      expect(firms.firm, isNotNull);
    });

    test('a column kept from the role is not asked for', () {
      final spec = BorrowerSpec.build(
        _book(kept: (_, c) => c.key == 'p_mobile' || c.key == 'p_face'),
      );
      expect(spec.person!.ask('mobile'), isNull);
      expect(spec.avatar, isNull);
      expect(spec.person!.blocked, isNull);
      // An account that cannot be linked to a person is not offered.
      final unlinked = BorrowerSpec.build(
        _book(kept: (_, c) => c.key == 'a_person'),
      );
      expect(unlinked.person, isNull);
      expect(unlinked.firm, isNotNull);
    });

    test('what the workspace demands is asked, or sends the person to the '
        'desktop', () {
      final spec = BorrowerSpec.build(
        _book(
          moreAccount: [
            _col('a_branch', 'string', required: true),
            _col('a_state', 'string', required: true, fallback: 'active'),
          ],
          morePerson: [_col('p_tax', 'string', required: true)],
        ),
      );
      expect([for (final c in spec.account!.extras) c.key], ['a_branch']);
      expect([for (final c in spec.person!.extras) c.key], ['p_tax']);
      expect(spec.account!.blocked, isNull);

      // A scan of an ID cannot be given from the phone.
      final scans = BorrowerSpec.build(
        _book(morePerson: [_col('p_scan', 'string', required: true)]),
      );
      expect(scans.person!.blocked, 'ID scan');
      // A demanded column the role may not write.
      final shut = BorrowerSpec.build(
        _book(
          moreAccount: [_col('a_branch', 'string', required: true)],
          kept: (_, c) => c.key == 'a_branch',
        ),
      );
      expect(shut.account!.blocked, 'a_branch');
    });
  });

  group('what kind of account', () {
    test(
      'a person\'s is individual; a company\'s is whatever else is listed',
      () {
        const two = ['individual', 'entity'];
        expect(BorrowerRules.typeChoices(two, company: false), ['individual']);
        expect(BorrowerRules.typeChoices(two, company: true), ['entity']);
        expect(
          BorrowerRules.typeChoices(const [
            'individual',
            'company',
            'group',
          ], company: true),
          ['company', 'group'],
        );
        expect(BorrowerRules.typeChoices(const [], company: false), [
          'individual',
        ]);
        expect(BorrowerRules.typeChoices(const [], company: true), isEmpty);
        // A column that does not list individual at all is not written
        // with it.
        expect(
          BorrowerRules.typeChoices(const [
            'retail',
            'corporate',
          ], company: false),
          ['retail', 'corporate'],
        );
      },
    );

    test('one choice is taken; among several the person says', () {
      final spec = BorrowerSpec.build(
        _book(types: const ['individual', 'company', 'group']),
      );
      final d = BorrowerDraft();
      expect(BorrowerRules.typeOf(spec, d), 'individual');
      d.company = true;
      expect(BorrowerRules.typeOf(spec, d), isNull);
      expect(BorrowerRules.faults(spec, d..firm['f_name'] = 'Acme'), [
        ('account', 'type', BorrowerFault.missing),
      ]);
      d.type = 'group';
      expect(BorrowerRules.typeOf(spec, d), 'group');
      // A kind the column does not list for a company is never written.
      d.type = 'individual';
      expect(BorrowerRules.typeOf(spec, d), isNull);
      d.type = 'bank';
      expect(BorrowerRules.typeOf(spec, d), isNull);
    });
  });

  group('what is wrong', () {
    test('nobody is added with no name', () {
      final spec = BorrowerSpec.build(_book());
      expect(BorrowerRules.faults(spec, BorrowerDraft()), [
        ('holder', 'p_first', BorrowerFault.missing),
      ]);
      expect(
        BorrowerRules.faults(spec, BorrowerDraft()..person['p_last'] = '王'),
        isEmpty,
      );
      expect(BorrowerRules.faults(spec, BorrowerDraft()..company = true), [
        ('holder', 'f_name', BorrowerFault.missing),
      ]);
    });

    test('an email that is not one, a date half typed', () {
      final spec = BorrowerSpec.build(_book());
      final d = _wang(spec)
        ..person['p_mail'] = 'chen@'
        ..person['p_born'] = '1990-05-';
      expect(BorrowerRules.faults(spec, d), [
        ('holder', 'p_born', BorrowerFault.day),
        ('holder', 'p_mail', BorrowerFault.email),
      ]);
      d
        ..person['p_mail'] = 'chen@example.com'
        ..person['p_born'] = DateTime(1990, 5, 12);
      expect(BorrowerRules.faults(spec, d), isEmpty);
    });

    test('what the workspace demands, in the order it is asked', () {
      final spec = BorrowerSpec.build(
        _book(
          moreAccount: [_col('a_branch', 'string', required: true)],
          morePerson: [_col('p_tax', 'string', required: true)],
        ),
      );
      expect(BorrowerRules.faults(spec, _wang(spec)), [
        ('holder', 'p_tax', BorrowerFault.missing),
        ('account', 'a_branch', BorrowerFault.missing),
      ]);
    });
  });

  group('what is written', () {
    test('for a person: what was filled in, trimmed, and their picture', () {
      final spec = BorrowerSpec.build(_book());
      final d = _wang(spec)
        ..person['p_mail'] = ''
        ..person['p_sex'] = 'male'
        ..person['p_born'] = DateTime(1990, 5, 12)
        ..photo = 'file-1'
        // Typed for a company before changing one's mind.
        ..firm['f_name'] = 'Acme';
      expect(BorrowerRules.personRow(spec, d), {
        'p_first': '伟',
        'p_last': '陈',
        'p_mobile': '138 0000 1111',
        'p_sex': 'male',
        'p_born': '1990-05-12T00:00:00.000',
        'p_face': 'file-1',
      });
      expect(BorrowerRules.holder(spec, d), '陈伟');
    });

    test('for their account: its name, its kind and the link, no more', () {
      final spec = BorrowerSpec.build(_book());
      final d = _wang(spec);
      expect(BorrowerRules.accountRow(spec, d, 'person-1'), {
        'a_name': '陈伟',
        'a_type': 'individual',
        'a_person': 'person-1',
      });
      d.account['a_name'] = ' Savings ';
      expect(
        BorrowerRules.accountRow(spec, d, 'person-1')['a_name'],
        'Savings',
      );
    });

    test('for a company and its account', () {
      final spec = BorrowerSpec.build(
        _book(
          firmLinks: [_link('f_boss', 'tb_people')],
          firmBound: const {
            'name': 'f_name',
            'registration': 'f_reg',
            'owner': 'f_boss',
          },
        ),
      );
      final d = BorrowerDraft()
        ..company = true
        ..firm['f_name'] = 'Acme Trading Ltd'
        ..firm['f_reg'] = '91330200MA2'
        ..owner = 'person-9'
        // Typed for a person before changing one's mind.
        ..person['p_first'] = 'Ann'
        ..photo = 'file-1';
      expect(BorrowerRules.firmRow(spec, d), {
        'f_name': 'Acme Trading Ltd',
        'f_reg': '91330200MA2',
        'f_boss': 'person-9',
      });
      expect(BorrowerRules.accountRow(spec, d, 'firm-1'), {
        'a_name': 'Acme Trading Ltd',
        'a_type': 'entity',
        'a_firm': 'firm-1',
      });
    });

    test(
      'a kind the role may not write, or a column with none, is left out',
      () {
        final spec = BorrowerSpec.build(
          _book(typeNeeded: false, kept: (_, c) => c.key == 'a_type'),
        );
        expect(spec.type, isNull);
        expect(
          BorrowerRules.accountRow(
            spec,
            _wang(spec),
            'p',
          ).containsKey('a_type'),
          isFalse,
        );
      },
    );
  });

  group('the two writes', () {
    test('the person first, then the account that links to them', () async {
      final spec = BorrowerSpec.build(_book());
      final wire = _Wire();
      final attempt = BorrowerAttempt('person-1');
      final out = await BorrowerForms.save(
        spec,
        _wang(spec),
        attempt,
        wire: wire,
      );
      expect(out.state, BorrowerState.done);
      expect(
        [for (final w in wire.wrote) (w.$1, w.$2)],
        [('tb_people', 'person-1'), ('tb_accounts', '4021234567890126')],
      );
      expect(wire.wrote.last.$3['a_person'], 'person-1');
      final party = out.party!;
      expect(party.id, '4021234567890126');
      expect(party.name, '陈伟');
      expect(party.line, '4021 2345 6789 0126');
      expect(party.company, isFalse);
    });

    test(
      'a company\'s account names the company to find its face by',
      () async {
        final spec = BorrowerSpec.build(_book());
        final wire = _Wire();
        final d = BorrowerDraft()
          ..company = true
          ..firm['f_name'] = 'Acme';
        final out = await BorrowerForms.save(
          spec,
          d,
          BorrowerAttempt('firm-1'),
          wire: wire,
        );
        expect(wire.wrote.first.$1, 'tb_firms');
        expect(out.party!.company, isTrue);
        expect(out.party!.firmId, 'firm-1');
      },
    );

    test('the account refused: the person stays, and only the account is '
        'tried again', () async {
      final spec = BorrowerSpec.build(_book());
      final wire = _Wire()..script.addAll([null, 400]);
      final attempt = BorrowerAttempt('person-1');
      final d = _wang(spec);
      final first = await BorrowerForms.save(spec, d, attempt, wire: wire);
      expect(first.state, BorrowerState.accountRefused);
      expect(attempt.holderSaved, isTrue);
      expect(first.party, isNull);

      d.account['a_name'] = 'Second go';
      final second = await BorrowerForms.save(spec, d, attempt, wire: wire);
      expect(second.state, BorrowerState.done);
      // One person, written once; the account twice under one number.
      expect(
        [for (final w in wire.wrote) (w.$1, w.$2)],
        [
          ('tb_people', 'person-1'),
          ('tb_accounts', '4021234567890126'),
          ('tb_accounts', '4021234567890126'),
        ],
      );
      expect(wire.wrote.last.$3['a_name'], 'Second go');
      expect(wire.wrote.last.$3['a_person'], 'person-1');
    });

    test('no answer about the person, who is there after all', () async {
      final spec = BorrowerSpec.build(_book());
      final wire = _Wire()..script.add('lost');
      final out = await BorrowerForms.save(
        spec,
        _wang(spec),
        BorrowerAttempt('person-1'),
        wire: wire,
      );
      // Looked for by id, found, and the account went on.
      expect(out.state, BorrowerState.done);
      expect(wire.wrote.where((w) => w.$1 == 'tb_people'), hasLength(1));
    });

    test(
      'no answer and not found: said so, and a second try adds one',
      () async {
        final spec = BorrowerSpec.build(_book());
        final wire = _Wire()..script.add('silent');
        final attempt = BorrowerAttempt('person-1');
        final d = _wang(spec);
        final first = await BorrowerForms.save(spec, d, attempt, wire: wire);
        expect(first.state, BorrowerState.unknown);
        expect(attempt.holderSent, isTrue);
        expect(attempt.holderSaved, isFalse);
        expect(wire.wrote, hasLength(1));

        final second = await BorrowerForms.save(spec, d, attempt, wire: wire);
        expect(second.state, BorrowerState.done);
        expect(wire.rows, {
          'tb_people/person-1',
          'tb_accounts/4021234567890126',
        });
      },
    );

    test('a first try that went through unheard is not made twice', () async {
      final spec = BorrowerSpec.build(_book());
      final wire = _Wire();
      final attempt = BorrowerAttempt('person-1')..holderSent = true;
      // The person landed on the earlier, unanswered, try.
      wire.rows.add('tb_people/person-1');
      final out = await BorrowerForms.save(
        spec,
        _wang(spec),
        attempt,
        wire: wire,
      );
      expect(out.state, BorrowerState.done);
      expect(wire.rows, hasLength(2));
    });

    test('the person refused: nothing is saved, nothing goes on', () async {
      final spec = BorrowerSpec.build(_book());
      final wire = _Wire()..script.add(401);
      final attempt = BorrowerAttempt('person-1');
      final out = await BorrowerForms.save(
        spec,
        _wang(spec),
        attempt,
        wire: wire,
      );
      expect(out.state, BorrowerState.refused);
      expect(attempt.holderSent, isFalse);
      expect(wire.wrote, hasLength(1));
      expect(wire.rows, isEmpty);
    });

    test(
      'no number to be had: the person is saved, the account waits',
      () async {
        final spec = BorrowerSpec.build(_book());
        final wire = _Wire()..numbersFail = true;
        final attempt = BorrowerAttempt('person-1');
        final d = _wang(spec);
        final first = await BorrowerForms.save(spec, d, attempt, wire: wire);
        expect(first.state, BorrowerState.accountUnsent);
        expect(attempt.holderSaved, isTrue);
        wire.numbersFail = false;
        final second = await BorrowerForms.save(spec, d, attempt, wire: wire);
        expect(second.state, BorrowerState.done);
        expect(wire.wrote.where((w) => w.$1 == 'tb_people'), hasLength(1));
      },
    );

    test(
      'a number someone else took in the meantime gives way to another',
      () async {
        final spec = BorrowerSpec.build(_book());
        final wire = _Wire()..rows.add('tb_accounts/4021234567890126');
        final out = await BorrowerForms.save(
          spec,
          _wang(spec),
          BorrowerAttempt('person-1'),
          wire: wire,
        );
        expect(out.state, BorrowerState.done);
        expect(out.party!.id, '4029876543210985');
      },
    );

    test(
      'no answer about the account: the same number on the next try',
      () async {
        final spec = BorrowerSpec.build(_book());
        final wire = _Wire()..script.addAll([null, 'silent']);
        final attempt = BorrowerAttempt('person-1');
        final d = _wang(spec);
        final first = await BorrowerForms.save(spec, d, attempt, wire: wire);
        expect(first.state, BorrowerState.accountUnknown);
        final second = await BorrowerForms.save(spec, d, attempt, wire: wire);
        expect(second.state, BorrowerState.done);
        expect(second.party!.id, '4021234567890126');
        expect(wire.numbers, hasLength(1));
      },
    );

    test('a person on their own has no account', () async {
      final spec = BorrowerSpec.build(_book()).personOnly;
      final wire = _Wire();
      final out = await BorrowerForms.save(
        spec,
        _wang(spec),
        BorrowerAttempt('person-1'),
        wire: wire,
      );
      expect(out.state, BorrowerState.done);
      expect(wire.wrote, hasLength(1));
      expect(out.party!.id, 'person-1');
      expect(out.party!.line, '138 0000 1111');
    });
  });

  group('in the demo', () {
    test('a new borrower can be chosen and lent to', () async {
      final spec = DemoFinaxt.borrowerSpec();
      final d = BorrowerDraft()
        ..person['firstname'] = '晓'
        ..person['lastname'] = '林'
        ..person['mobile'] = '139 0000 2222';
      final out = await BorrowerForms.save(
        spec,
        d,
        BorrowerAttempt('demo-person'),
        wire: DemoFinaxt.wire,
      );
      expect(out.state, BorrowerState.done);
      final id = out.party!.id;
      expect(id, hasLength(16));
      expect(FinaxtAccountNumberGenerator().isValid(id), isTrue);
      final first = DemoFinaxt.parties(LoanKey.account, '').first;
      expect(first.id, id);
      expect(first.name, '林晓');
      expect(first.line, LoanForms.grouped(id));
      expect(DemoFinaxt.parties(LoanKey.account, id), hasLength(1));
      expect(DemoFinaxt.people('').first.name, '林晓');

      DemoFinaxt.create(
        'loan-new',
        LoanDraft(account: id, principal: 500000, rate: .12, term: 6),
        submit: false,
      );
      final loan = DemoFinaxt.loan('loan-new').loan;
      expect(loan.borrower, '林晓');
      expect(loan.mobile, '139 0000 2222');
    });

    test('the self-service role adds nobody', () async {
      DemoHr.limited = true;
      final spec = DemoFinaxt.borrowerSpec();
      expect(spec.any, isFalse);
      expect(spec.person, isNull);
      expect(spec.firm, isNull);
    });
  });

  group('the page', () {
    testWidgets('asks for a name, then saves a person and their account', (
      tester,
    ) async {
      final got = <LoanParty?>[];
      await _open(tester, _stage(_Desk(), got: got));
      expect(find.text('New borrower'), findsOneWidget);
      expect(find.text('Person'), findsOneWidget);
      expect(find.text('Company'), findsOneWidget);
      expect(find.text('First name'), findsWidgets);
      expect(find.text('Mobile'), findsWidgets);
      // The rest waits under More details.
      expect(find.text('Gender'), findsNothing);

      await tester.tap(find.text('Add borrower'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      expect(got, isEmpty);

      await tester.enterText(find.byType(EditableText).at(0), 'Sofia');
      await tester.enterText(find.byType(EditableText).at(1), 'Rossi');
      await tester.enterText(find.byType(EditableText).at(2), '138 0000 3333');
      await tester.pump();
      expect(find.text('Enter a name'), findsNothing);
      // The name leads the page, and the account takes it.
      expect(find.text('Sofia Rossi'), findsWidgets);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(3))
            .controller
            .text,
        'Sofia Rossi',
      );

      await tester.tap(find.text('Add borrower'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(got, hasLength(1));
      final party = got.single!;
      expect(party.name, 'Sofia Rossi');
      expect(party.company, isFalse);
      expect(DemoFinaxt.parties(LoanKey.account, '').first.id, party.id);
      // The toast goes.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('a company has an owner to choose', (tester) async {
      await _open(tester, _stage(_Desk()));
      await tester.tap(find.text('Company'));
      await tester.pumpAndSettle();
      expect(find.text('Company name'), findsWidgets);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('First name'), findsNothing);
    });

    testWidgets('and none where there is no telling who it is', (tester) async {
      await _open(
        tester,
        _stage(
          _Desk(
            build: () => BorrowerSpec.build(
              _book(
                firmLinks: [
                  _link('f_boss', 'tb_people'),
                  _link('f_contact', 'tb_people'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Company'));
      await tester.pumpAndSettle();
      expect(find.text('Company name'), findsWidgets);
      expect(find.text('Owner'), findsNothing);
    });

    testWidgets('speaks Chinese, family name first', (tester) async {
      await _open(tester, _stage(_Desk(), locale: 'zh'));
      expect(find.text('新建借款人'), findsOneWidget);
      expect(find.text('添加借款人'), findsOneWidget);
      final family = tester.getTopLeft(find.text('姓').first).dx;
      final given = tester.getTopLeft(find.text('名').first).dx;
      expect(family, lessThan(given));
      await tester.enterText(find.byType(EditableText).at(0), '林');
      await tester.enterText(find.byType(EditableText).at(1), '晓');
      await tester.pump();
      expect(find.text('林晓'), findsWidgets);
    });
  });

  test('with no prefix for its numbers a workspace adds no account', () {
    expect(BorrowerForms.numbered(null), isFalse);
    expect(BorrowerForms.numbered('  '), isFalse);
    expect(BorrowerForms.numbered('402'), isTrue);
  });
}
