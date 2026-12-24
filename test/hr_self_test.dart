// The rules of HR self-service on the phone: which payslips a person is
// shown, how a payslip's lines fall into its blocks, how the signed-in
// person's employee row is found, and which facts of a person a viewer
// may see.
import 'package:elvendb/apps/hr/self.dart';
import 'package:flutter_test/flutter_test.dart';

Payslip slip(
  String id, {
  String? who = 'me',
  String? status = 'paid',
  String? run,
  DateTime? to,
  DateTime? paidAt,
  DateTime? payDate,
  DateTime? created,
  int? gross,
  int? net,
}) => Payslip(
  id: id,
  employeeId: who,
  status: status,
  runStatus: run,
  to: to,
  paidAt: paidAt,
  payDate: payDate,
  created: created,
  gross: gross,
  net: net,
);

void main() {
  test('a slip goes by its own state, else its run\'s', () {
    expect(HrSelf.stateOf('paid', 'draft'), 'paid');
    expect(HrSelf.stateOf('draft', 'paid'), 'draft');
    expect(HrSelf.stateOf(null, 'approved'), 'approved');
    expect(HrSelf.stateOf('  ', 'paid'), 'paid');
    expect(HrSelf.stateOf(null, null), '');
    expect(HrSelf.isFinal(slip('a', status: 'paid')), true);
    expect(HrSelf.isFinal(slip('a', status: 'approved')), true);
    expect(HrSelf.isFinal(slip('a', status: 'draft')), false);
    // A draft slip in a run already paid is still a draft.
    expect(HrSelf.isFinal(slip('a', status: 'draft', run: 'paid')), false);
    expect(HrSelf.isFinal(slip('a', status: null, run: 'paid')), true);
    // No state at all, or one the phone does not know, is not settled.
    expect(HrSelf.isFinal(slip('a', status: null)), false);
    expect(HrSelf.isFinal(slip('a', status: 'void')), false);
  });

  test('a person sees their own settled payslips, latest first', () {
    final all = [
      slip('oct', to: DateTime(2026, 10, 31)),
      slip('dec', status: 'approved', to: DateTime(2026, 12, 31)),
      slip('bonus', status: 'draft', payDate: DateTime(2027, 1, 15)),
      slip('nov', to: DateTime(2026, 11, 30)),
      slip('theirs', who: 'other', to: DateTime(2026, 12, 31)),
      slip('nobody', who: null, to: DateTime(2026, 12, 31)),
    ];
    expect(
      [for (final p in HrSelf.mine(all, 'me')) p.id],
      ['dec', 'nov', 'oct'],
    );
    // Someone not linked to an employee is shown nothing, and never a
    // slip that names no one.
    expect(HrSelf.mine(all, null), isEmpty);
    expect(HrSelf.mine(all, ''), isEmpty);
    // Whoever runs the payroll sees another person's drafts too.
    expect(
      [for (final p in HrSelf.of(all, 'me', drafts: true)) p.id],
      ['bonus', 'dec', 'nov', 'oct'],
    );
    expect([for (final p in HrSelf.of(all, 'other')) p.id], ['theirs']);
  });

  test('order falls back from the period to the pay day to the making', () {
    final a = slip('a', created: DateTime(2026, 3, 1));
    final b = slip('b', paidAt: DateTime(2026, 5, 1));
    final c = slip(
      'c',
      to: DateTime(2026, 4, 30),
      paidAt: DateTime(2026, 6, 1),
    );
    final d = slip('d');
    expect(
      [
        for (final p in HrSelf.mine([a, d, c, b], 'me')) p.id,
      ],
      ['b', 'c', 'a', 'd'],
    );
    expect(b.paid, DateTime(2026, 5, 1));
    expect(slip('x', payDate: DateTime(2026, 7, 1)).paid, DateTime(2026, 7, 1));
  });

  test('a payslip is news for a few days, until it is opened', () {
    final now = DateTime(2026, 12, 23, 9);
    final dec = slip(
      'dec',
      status: 'approved',
      created: DateTime(2026, 12, 22, 10),
      payDate: DateTime(2026, 12, 31),
    );
    expect(HrSelf.fresh(dec, now), true);
    expect(HrSelf.fresh(dec, now, seen: 'dec'), false);
    expect(HrSelf.fresh(dec, now, seen: 'nov'), true);
    // What is kept is the newest seen. Going back to November after
    // December leaves the mark on December, so it is not news again.
    final nov = slip(
      'nov',
      created: DateTime(2026, 11, 26),
      paidAt: DateTime(2026, 11, 30),
    );
    expect(HrSelf.advances(nov, null), true);
    final sawNov = HrSelf.seenMark(nov);
    expect(HrSelf.fresh(dec, now, seen: sawNov), true);
    expect(HrSelf.advances(dec, sawNov), true);
    final sawDec = HrSelf.seenMark(dec);
    expect(HrSelf.advances(nov, sawDec), false);
    expect(HrSelf.advances(dec, sawDec), false);
    expect(HrSelf.fresh(dec, now, seen: sawDec), false);
    // A mark with no day on it gives way to one that has it.
    expect(HrSelf.advances(dec, 'dec'), true);
    expect(HrSelf.fresh(dec, DateTime(2027, 1, 20)), false);
    expect(HrSelf.fresh(slip('d', status: 'draft', created: now), now), false);
    // The day it was paid counts before the day it was made.
    final paid = slip(
      'nov',
      created: DateTime(2026, 11, 1),
      paidAt: DateTime(2026, 12, 20),
    );
    expect(HrSelf.fresh(paid, now), true);
    expect(HrSelf.fresh(slip('none'), now), false);
  });

  test('lines fall into earnings, deductions and the employer\'s', () {
    final sheet = PaySheet.of(const [
      PayLine('Meal allowance', 'earning', 60000),
      PayLine('Pension insurance', 'deduction', 128000),
      PayLine('Pension insurance', 'employer', 256000),
      PayLine('Bonus', 'earning', 150000),
      PayLine('Income tax', 'deduction', 94000),
      PayLine('Housing fund', 'contribution', 112000),
      PayLine('Unknown', 'somethingElse', 5),
      PayLine('No amount', 'employer', null),
    ]);
    expect([for (final l in sheet.earned) l.name], ['Meal allowance', 'Bonus']);
    expect([for (final l in sheet.taken) l.amount], [128000, 94000]);
    expect(sheet.employer.length, 3);
    expect(sheet.employerTotal, 368000);
    expect(PaySheet.of(const []).taken, isEmpty);
    expect(PaySheet.of(const []).employerTotal, 0);
  });

  test('the share taken home comes from the stored totals', () {
    expect(
      PaySheet.takeHome(slip('a', gross: 1720000, net: 1346000)),
      closeTo(.7826, .0001),
    );
    expect(PaySheet.takeHome(slip('a', gross: 0, net: 0)), null);
    expect(PaySheet.takeHome(slip('a', gross: null, net: 5)), null);
    expect(PaySheet.takeHome(slip('a', gross: 100, net: null)), null);
    // Figures that do not add up are shown, not corrected.
    expect(PaySheet.takeHome(slip('a', gross: 100, net: 150)), 1);
    expect(PaySheet.takeHome(slip('a', gross: 100, net: -5)), 0);
  });

  test(
    'the employee row: by user first, then the row with the user\'s id',
    () async {
      var asked = 0;
      Future<String?> fallback() async {
        asked++;
        return 'user1';
      }

      expect(
        await HrSelf.employee(byUser: () async => 'emp7', byRowId: fallback),
        'emp7',
      );
      expect(asked, 0);
      expect(
        await HrSelf.employee(byUser: () async => null, byRowId: fallback),
        'user1',
      );
      expect(asked, 1);
      expect(
        await HrSelf.employee(byUser: () async => '', byRowId: fallback),
        'user1',
      );
      // No row under the user's id either: not linked.
      expect(
        await HrSelf.employee(
          byUser: () async => null,
          byRowId: () async => throw StateError('not found'),
        ),
        null,
      );
      expect(
        await HrSelf.employee(
          byUser: () async => null,
          byRowId: () async => null,
        ),
        null,
      );
      // As on the desktop, a lookup that fails outright is not retried
      // another way.
      asked = 0;
      expect(
        await HrSelf.employee(
          byUser: () async => throw StateError('refused'),
          byRowId: fallback,
        ),
        null,
      );
      expect(asked, 0);
    },
  );

  test('an employee number that is really an id is not one', () {
    expect(HrSelf.number(' LT-0012 ', rowId: 'r1'), 'LT-0012');
    expect(HrSelf.number('r1', rowId: 'r1'), '');
    expect(HrSelf.number('u9', rowId: 'r1', user: 'u9'), '');
    expect(HrSelf.number('u9', rowId: 'r1', user: ''), 'u9');
    expect(HrSelf.number(null, rowId: 'r1'), '');
    expect(HrSelf.number('  ', rowId: 'r1'), '');
  });

  test('which facts of a person a viewer is shown', () {
    bool sees(String f, {bool own = false, bool hr = false, bool no = false}) =>
        HrSelf.shows(f, own: own, hr: hr, denied: no);
    // What the directory shows anyone.
    for (final f in ['fullname', 'position', 'email', 'mobile', 'hireDate']) {
      expect(sees(f), true, reason: f);
    }
    // Identity: the person and HR, nobody else.
    for (final f in ['dob', 'gender', 'address', 'idType', 'idNumber']) {
      expect(sees(f), false, reason: f);
      expect(sees(f, own: true), true, reason: f);
      expect(sees(f, hr: true), true, reason: f);
    }
    // HR's notes are not for the person either.
    expect(sees('notes', own: true), false);
    expect(sees('terminationDate', own: true), false);
    expect(sees('notes', hr: true), true);
    // A column the role is barred from is never shown, whoever looks.
    expect(sees('email', no: true), false);
    expect(sees('idNumber', own: true, hr: true, no: true), false);
    expect(sees('notes', hr: true, no: true), false);
  });

  test('time with the company, in whole years and months', () {
    final today = DateTime(2026, 12, 23);
    expect(HrSelf.served(DateTime(2020, 9, 1), today), (6, 3));
    expect(HrSelf.served(DateTime(2020, 12, 24), today), (5, 11));
    expect(HrSelf.served(DateTime(2025, 12, 23), today), (1, 0));
    expect(HrSelf.served(DateTime(2026, 12, 1), today), (0, 0));
    expect(HrSelf.served(DateTime(2027, 2, 1), today), null);
  });

  test('an ID number keeps only its last four characters', () {
    expect(HrSelf.masked('330203199105172428'), '•••• 2428');
    expect(HrSelf.masked('1234'), '••••');
    expect(HrSelf.masked(''), '••••');
  });
}
