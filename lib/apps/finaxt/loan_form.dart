// Writing a loan from the phone: what the form may ask for in this
// workspace, who can be chosen, and the three writes there are: a new
// loan, a change to one, and sending one for approval. Each looks at
// the loan again before it acts, acts once, and when no answer comes
// back says so instead of trying again.
import 'dart:async';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as aw;
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/borrower.dart';
import 'package:elvendb/apps/finaxt/data.dart';
import 'package:elvendb/apps/finaxt/faces.dart';
import 'package:elvendb/apps/finaxt/holder_search.dart';
import 'package:elvendb/apps/finaxt/holders.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_draft.dart';
import 'package:elvendb/apps/finaxt/money_repo.dart';
import 'package:elvendb/apps/helpers/access.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/apps/hr/keys.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/paged_rows.dart';
import 'package:elvendb/base/row_form.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart' as roles;

/// Someone a loan names: the borrower's account, the guarantor, the
/// officer.
class LoanParty {
  const LoanParty({
    required this.id,
    required this.name,
    this.line = '',
    this.company = false,
    this.face,
    this.firmId,
  });

  final String id;

  /// Who it is: for an account, whoever holds it.
  final String name;

  /// A line under the name: the account and its number, a phone.
  final String line;

  /// A company, not a person.
  final bool company;

  /// The person's picture, and the company whose person's stands for it.
  final String? face;
  final String? firmId;
}

/// What the form is made of in this workspace.
class LoanSpec {
  const LoanSpec({
    required this.fields,
    required this.columns,
    this.table,
    this.extras = const [],
    this.required = const {},
    this.many = const {},
    this.scale = 100,
    this.sign = '',
    this.signAfter = false,
    this.blocked,
    this.statusNeeded = false,
    this.fees = const (null, null),
    this.compounded = false,
  });

  /// The form with every field, as the demo and the tests have it.
  factory LoanSpec.whole({String sign = '', int scale = 100}) => LoanSpec(
    fields: LoanKey.all.toSet(),
    columns: {for (final key in LoanKey.all) key: key},
    sign: sign,
    scale: scale,
  );

  /// The app's keys of the columns this person may fill in or have
  /// filled in for them: mapped in this workspace, and not kept from
  /// their role.
  final Set<String> fields;

  /// The app's key to the client's column.
  final Map<String, String> columns;
  final DBTable? table;

  /// Columns the workspace's table demands that the form has no field
  /// of its own for.
  final List<DBColumn> extras;

  /// The form's own columns the table demands, by the app's key.
  final Set<String> required;

  /// The links that are kept as a list of ids.
  final Set<String> many;

  /// Minor units to one of what is typed.
  final int scale;
  final String sign;
  final bool signAfter;

  /// The name of a column a new loan needs that cannot be filled in on
  /// the phone; with one, a loan has to be added on the desktop.
  final String? blocked;

  /// The table demands a status and gives none of its own, so a draft
  /// says in so many words that it is incomplete.
  final bool statusNeeded;

  /// What the two fees start at, where their columns say.
  final (int?, int?) fees;
  final bool compounded;

  bool has(String key) => fields.contains(key);

  /// A loan can be sent for approval from here.
  bool get submits => has(LoanKey.status);

  /// A new loan as the form opens on it.
  LoanDraft blank() => LoanDraft(
    processingFee: has(LoanKey.processingFee) ? fees.$1 : null,
    insurance: has(LoanKey.insurance) ? fees.$2 : null,
    compounded: compounded,
  );
}

/// A loan opened to be changed.
class LoanOpened {
  const LoanOpened({
    required this.draft,
    required this.parties,
    this.known = const {},
  });

  final LoanDraft draft;

  /// Who the loan names already, by field.
  final Map<String, LoanParty> parties;

  /// Records the workspace's own columns link to, by id.
  final Map<String, Map<String, dynamic>> known;
}

/// How a write ended.
enum SaveState {
  /// The server has it.
  done,

  /// Not sent: the loan is no longer one that can be changed.
  moved,

  /// Not sent: this person may not change it after all.
  denied,

  /// Not sent: the loan is not finished, and has to be opened and
  /// completed first.
  missing,

  /// Not sent: the loan could not be looked at again just now, or
  /// another write is still going.
  unsent,

  /// Sent, and the server said no.
  refused,

  /// Sent, and no answer came back. It may or may not be saved.
  unknown,
}

class SaveOutcome {
  const SaveOutcome(this.state, {this.id});

  final SaveState state;

  /// The loan that was written.
  final String? id;
}

class LoanForms {
  LoanForms._();

  /// One write at a time, whatever the screen lets through.
  static bool _busy = false;

  /// How long the server gets to answer.
  static const _patience = Duration(seconds: 45);

  /// Whether this person may start a loan at all.
  static bool get canAdd => kDemo ? !DemoHr.limited : Fx.adds(Fx.loans);

  /// A name for a loan not saved yet. It is chosen once for a form, so
  /// a second try after silence cannot make a second loan.
  static String newId() => ID.unique();

  // ── what the form holds ────────────────────────────────────────

  static LoanSpec spec() {
    if (kDemo) return LoanSpec.whole(sign: MoneyRepo.coin?.sign ?? '');
    final table = Fx.table(Fx.loans);
    final coin = MoneyRepo.coin;
    final scale = coin?.minorUnitsPerMajor ?? 100;
    final resolver = PermissionResolver.instance;
    DBColumn? column(String key) {
      final bound = Fx.col(Fx.loans, key);
      if (bound == null) return null;
      for (final c in table.columns) {
        if (c.key == bound) return c;
      }
      return null;
    }

    bool kept(DBColumn c) =>
        c.status != ColumnStatus.available ||
        resolver.columnDenied(table.$id, c.key, roles.Action.view) ||
        resolver.columnDenied(table.$id, c.key, roles.Action.update);
    const money = {
      LoanKey.principal,
      LoanKey.processingFee,
      LoanKey.insurance,
      LoanKey.amount,
      LoanKey.interest,
      LoanKey.installment,
    };

    final columns = <String, String>{};
    final fields = <String>{};
    final needed = <String>{};
    final many = <String>{};
    for (final key in LoanKey.all) {
      final c = column(key);
      if (c == null) continue;
      columns[key] = c.key;
      if (c.required && c.defaultValue == null) needed.add(key);
      if (kept(c)) continue;
      // A sum typed against another scale than the one it is shown in
      // could be out a hundredfold, so it is not typed here.
      if (money.contains(key) &&
          (c is! ColumnCurrency || c.minorUnitsPerMajor != scale)) {
        continue;
      }
      if (LoanKey.people.contains(key)) {
        if (c is! ColumnRelationship) continue;
        final related = Cells.table(c.relatedTable);
        if (related == null || !TablesRepo.canOpen(related.$id)) continue;
        if (_many(c)) many.add(key);
      }
      fields.add(key);
    }

    final covered = columns.values.toSet();
    final extras = <DBColumn>[];
    String? blocked;
    for (final key in [...LoanKey.people, ...needed]) {
      if (columns.containsKey(key) && !fields.contains(key)) {
        // A sum is worked out, never asked for.
        if (LoanKey.worked.contains(key) || key == LoanKey.due) continue;
        blocked ??= _label(table, columns[key]!);
      }
    }
    for (final c in table.columns) {
      if (!c.required || c.defaultValue != null) continue;
      if (c.status != ColumnStatus.available || covered.contains(c.key)) {
        continue;
      }
      final seen = !resolver.columnDenied(table.$id, c.key, roles.Action.view);
      if (seen && ColumnInput.can(table, c)) {
        extras.add(c);
      } else {
        blocked ??= c.label ?? c.key;
      }
    }

    int? fee(String key) =>
        fields.contains(key) ? FxData.amount(column(key)?.defaultValue) : null;
    return LoanSpec(
      fields: fields,
      columns: columns,
      table: table,
      extras: extras,
      required: needed,
      many: many,
      scale: scale,
      sign: coin?.sign ?? '',
      signAfter: coin?.symbolAfter ?? false,
      blocked: blocked,
      statusNeeded: needed.contains(LoanKey.status),
      fees: (fee(LoanKey.processingFee), fee(LoanKey.insurance)),
      compounded: column(LoanKey.compounded)?.defaultValue == true,
    );
  }

  static String _label(DBTable table, String key) {
    for (final c in table.columns) {
      if (c.key == key) return c.label ?? c.key;
    }
    return key;
  }

  static bool _many(ColumnRelationship c) =>
      c.relationType == RelationType.manyToMany ||
      (c.relationType == RelationType.oneToMany && c.side == Side.parent) ||
      (c.relationType == RelationType.manyToOne && c.side == Side.child);

  /// The table a loan's [field] links to.
  static DBTable? _related(LoanSpec spec, String field) {
    final table = spec.table;
    final key = spec.columns[field];
    if (table == null || key == null) return null;
    for (final c in table.columns) {
      if (c.key == key && c is ColumnRelationship) {
        return Cells.table(c.relatedTable);
      }
    }
    return null;
  }

  /// A row with what it links to, one step out.
  static List<String> _select(DBTable t) => [
    '*',
    for (final c in t.columns)
      if (c is ColumnRelationship) '${c.key}.*',
  ];

  /// Who can be chosen for [field], narrowed by [text]: the latest
  /// changed first, or whoever a search finds, by their own columns and
  /// through the links to whoever holds an account.
  static Future<List<LoanParty>> parties(
    LoanSpec spec,
    String field,
    String text,
  ) async {
    if (kDemo) {
      final found = await Demo.read(() => DemoFinaxt.parties(field, text));
      return text.trim().isEmpty ? found : nearest(found, text);
    }
    final related = _related(spec, field);
    if (related == null) throw StateError('not linked');
    return among(related, text);
  }

  /// Whether the borrower is chosen by who holds the account: where
  /// the loan's account is one of Finaxt's own accounts.
  static bool byHolder(LoanSpec spec) {
    if (kDemo) return true;
    final related = _related(spec, LoanKey.account);
    return related != null && related.$id == Fx.tableOrNull(Fx.accounts)?.$id;
  }

  /// The people and companies a loan can go to, each with their
  /// accounts, narrowed by [text]; with nothing typed, those of the
  /// accounts changed last.
  static Future<List<Holder>> holders(String text) => kDemo
      ? Demo.read(() => DemoFinaxt.holders(text))
      : HolderSearch.find(text);

  /// How many loans each of [accounts] has; null when there is no
  /// telling.
  static Future<Map<String, int>?> loanCounts(List<String> accounts) async =>
      kDemo ? DemoFinaxt.loanCounts(accounts) : HolderSearch.loans(accounts);

  /// The records of [related] to choose from, narrowed by [text], each
  /// as someone to show.
  static Future<List<LoanParty>> among(DBTable related, String text) async {
    final q = text.trim();
    final List<aw.Row> rows;
    if (q.isEmpty) {
      rows = await TablesRepo.pick(related, '');
    } else {
      final plan = TablesRepo.plan(related);
      rows = plan.any
          ? (await PagedRows.search(
              related.$id,
              plan,
              q,
              select: _select(related),
              limit: 50,
            )).rows
          : await TablesRepo.search(related, q);
    }
    final seen = <String>{};
    final all = [
      for (final r in rows)
        if (seen.add(r.$id)) party(related, {...r.data, r'$id': r.$id}),
    ];
    return q.isEmpty ? all : nearest(all, q);
  }

  /// The digits of [text] when it is an account's number, or part of
  /// one: three digits or more and nothing else but spaces and dashes.
  static String? digits(String text) {
    final bare = text.replaceAll(RegExp(r'[\s-]'), '');
    return RegExp(r'^\d{3,}$').hasMatch(bare) ? bare : null;
  }

  /// [found] with the nearest to [text] first: a number that holds it,
  /// a name that starts with it, a name that holds it, then the rest as
  /// they came.
  static List<LoanParty> nearest(List<LoanParty> found, String text) {
    String bare(String v) => v.toLowerCase().replaceAll(RegExp(r'[\s-]'), '');
    final q = bare(text);
    final part = digits(text);
    int rank(LoanParty p) {
      if (part != null && bare(p.id).contains(part)) return 0;
      final name = bare(p.name);
      if (name.startsWith(q)) return 1;
      if (name.contains(q)) return 2;
      return bare(p.line).contains(q) ? 3 : 4;
    }

    final ranked = [for (final (i, p) in found.indexed) (rank(p), i, p)]
      ..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    return [for (final r in ranked) r.$3];
  }

  /// An account's number in fours, as on a card.
  static String grouped(String number) {
    final bare = number.replaceAll(RegExp(r'[\s-]'), '');
    return [
      for (var i = 0; i < bare.length; i += 4)
        bare.substring(i, i + 4 > bare.length ? bare.length : i + 4),
    ].join(' ');
  }

  /// A linked record as someone to show: an account by whoever holds
  /// it, a person by their name, anything else by what its table calls
  /// its records.
  static LoanParty party(DBTable related, Map<String, dynamic> data) {
    final id = '${data[r'$id'] ?? ''}';
    Object? cell(String table, String column) {
      final key = Fx.seen(table, column);
      return key == null ? null : data[key];
    }

    if (related.$id == Fx.tableOrNull(Fx.accounts)?.$id) {
      final person = FxData.map(cell(Fx.accounts, 'individual'));
      final firm = cell(Fx.accounts, 'entity');
      final called = FxData.text(cell(Fx.accounts, 'name'));
      String part(String column) {
        final key = Fx.seen(Fx.individuals, column);
        return key == null ? '' : FxData.text(person?[key]);
      }

      final name = FxCalc.borrower(
        first: part('firstname'),
        last: part('lastname'),
        entity: MoneyRepo.firmName(firm),
        account: called,
      );
      // Finaxt gives its accounts a number for an id; any other id says
      // nothing to a person.
      final number = RegExp(r'^[\d\s-]{6,}$').hasMatch(id) ? id : '';
      return LoanParty(
        id: id,
        name: name.isEmpty ? id : name,
        line: [
          if (called != name) called,
          grouped(number),
        ].where((x) => x.isNotEmpty).join(' · '),
        company: person == null && firm != null,
        face: FxFaces.of(person),
        firmId: person == null ? FxData.id(firm) : null,
      );
    }
    if (related.$id == Fx.tableOrNull(Fx.employees)?.$id) {
      final name = MoneyRepo.personName(data);
      return LoanParty(id: id, name: name.isEmpty ? id : name);
    }
    if (related.$id == Fx.tableOrNull(Fx.individuals)?.$id) {
      final name = FxCalc.borrower(
        first: FxData.text(cell(Fx.individuals, 'firstname')),
        last: FxData.text(cell(Fx.individuals, 'lastname')),
      );
      if (name.isNotEmpty) {
        return LoanParty(
          id: id,
          name: name,
          line: FxData.text(cell(Fx.individuals, 'mobile')),
          face: FxFaces.of(data),
        );
      }
    }
    return LoanParty(id: id, name: Cells.title(related, data, id));
  }

  /// The signed-in person as a loan's officer, when the officers are
  /// the employees and one of them is this person.
  static Future<LoanParty?> me(LoanSpec spec) async {
    if (kDemo) return DemoFinaxt.officer();
    try {
      final related = _related(spec, LoanKey.officer);
      if (related == null || !spec.has(LoanKey.officer)) return null;
      if (related.$id != Fx.tableOrNull(Fx.employees)?.$id) return null;
      final id = await Hr.myEmployeeId(Fx.appId);
      if (id == null) return null;
      final row = await TablesRepo.get(related, id);
      return party(related, {...row.data, r'$id': row.$id});
    } catch (_) {
      return null;
    }
  }

  /// The loan [id] as the form opens on it.
  static Future<LoanOpened> open(LoanSpec spec, String id) async {
    if (kDemo) return Demo.read(() => DemoFinaxt.opened(id));
    final table = spec.table!;
    final row = await Core.instance.tablesDB.getRow(
      databaseId: Core.instance.db,
      tableId: table.$id,
      rowId: id,
      queries: [
        Query.select([
          ...FxData.loanSelect(),
          if (spec.columns[LoanKey.guarantor] case final c?) '$c.*',
          for (final c in spec.extras)
            if (c is ColumnRelationship) '${c.key}.*',
        ]),
      ],
    );
    final parties = <String, LoanParty>{};
    for (final field in LoanKey.people) {
      final related = _related(spec, field);
      var value = row.data[spec.columns[field]];
      if (value is List) value = value.firstOrNull;
      final data = FxData.map(value);
      if (related != null && data != null) {
        parties[field] = party(related, data);
      } else if (FxData.id(value) case final id?) {
        parties[field] = LoanParty(id: id, name: id);
      }
    }
    final known = <String, Map<String, dynamic>>{};
    final extras = <String, Object?>{};
    for (final c in spec.extras) {
      final raw = row.data[c.key];
      for (final v in raw is List ? raw : [raw]) {
        if (FxData.map(v) case final data?) known['${data[r'$id']}'] = data;
      }
      extras[c.key] = ColumnInput.stored(c, raw);
    }
    return LoanOpened(
      draft: LoanRules.opened(read(spec, row.data, extras: extras)),
      parties: parties,
      known: known,
    );
  }

  /// A loan's row as the form holds it.
  static LoanDraft read(
    LoanSpec spec,
    Map<String, dynamic> data, {
    Map<String, Object?>? extras,
  }) {
    Object? of(String key) {
      final column = spec.columns[key];
      return column == null ? null : data[column];
    }

    String? link(String key) {
      final value = of(key);
      return FxData.id(value is List ? value.firstOrNull : value);
    }

    String? word(String key) {
      final text = FxData.text(of(key));
      return text.isEmpty ? null : text;
    }

    final rate = of(LoanKey.rate);
    return LoanDraft(
      account: link(LoanKey.account),
      guarantor: link(LoanKey.guarantor),
      officer: link(LoanKey.officer),
      principal: FxData.amount(of(LoanKey.principal)),
      rate: rate is num
          ? rate.toDouble()
          : rate is String
          ? double.tryParse(rate)
          : null,
      term: FxData.amount(of(LoanKey.term)),
      unit: word(LoanKey.unit),
      installments: FxData.amount(of(LoanKey.installments)),
      measure: word(LoanKey.measure),
      compounded: of(LoanKey.compounded) == true,
      processingFee: FxData.amount(of(LoanKey.processingFee)),
      insurance: FxData.amount(of(LoanKey.insurance)),
      status: word(LoanKey.status),
      due: FxData.amount(of(LoanKey.due)),
      amount: FxData.amount(of(LoanKey.amount)),
      interest: FxData.amount(of(LoanKey.interest)),
      installment: FxData.amount(of(LoanKey.installment)),
      extras: extras,
    );
  }

  // ── the writes ─────────────────────────────────────────────────

  /// Runs [act] alone, and tells the pages when what they hold may be
  /// stale: after anything that may have reached the server.
  static Future<SaveOutcome> _once(Future<SaveOutcome> Function() act) async {
    if (_busy) return const SaveOutcome(SaveState.unsent);
    _busy = true;
    try {
      final outcome = await act();
      if (outcome.state != SaveState.unsent) MoneyRepo.changed();
      return outcome;
    } finally {
      _busy = false;
    }
  }

  /// Adds the loan [d] under the name [id], as a draft or, with
  /// [submit], waiting for approval: one row, as the desktop's own page
  /// writes it (lib/db/views/row.dart 398-440). The server makes the
  /// schedule later, when the loan is paid out.
  static Future<SaveOutcome> create(
    LoanSpec spec,
    LoanDraft d, {
    required String id,
    required bool submit,
  }) => _once(() async {
    if (kDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      DemoFinaxt.create(id, d, submit: submit);
      return SaveOutcome(SaveState.done, id: id);
    }
    final table = spec.table;
    if (table == null) return const SaveOutcome(SaveState.unsent);
    final data = LoanRules.created(
      d,
      columns: spec.columns,
      fields: spec.fields,
      many: spec.many,
      status: submit
          ? 'pending'
          : spec.statusNeeded
          ? 'incomplete'
          : null,
    );
    try {
      await Core.instance.tablesDB
          .createRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: id,
            data: data,
          )
          .timeout(_patience);
      return SaveOutcome(SaveState.done, id: id);
    } on AppwriteException catch (e) {
      // A refusal with no number is no answer at all. And a loan by
      // this name being there already is an earlier try that went
      // through after all.
      final there = e.code == null || e.code == 409
          ? await _there(table, id)
          : false;
      if (there == true) return SaveOutcome(SaveState.done, id: id);
      return SaveOutcome(
        e.code == null ? SaveState.unknown : SaveState.refused,
        id: id,
      );
    } catch (_) {
      // No answer. It is not sent again: the loan is looked for once.
      return SaveOutcome(
        await _there(table, id) == true ? SaveState.done : SaveState.unknown,
        id: id,
      );
    }
  });

  /// Whether the loan [id] is on the server; null when that could not
  /// be asked.
  static Future<bool?> _there(DBTable table, String id) async {
    try {
      await Core.instance.tablesDB
          .getRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: id,
            queries: [
              Query.select([r'$id']),
            ],
          )
          .timeout(_patience);
      return true;
    } on AppwriteException catch (e) {
      return e.code == 404 ? false : null;
    } catch (_) {
      return null;
    }
  }

  /// Whether a loan read as [data] may still be changed by this person:
  /// not yet approved, theirs to update, and not locked by the app's
  /// own rule, which is read as it stands now.
  static bool mayChange(DBTable table, Map<String, dynamic> data, String? of) {
    if (!LoanRules.open.contains(LoanRules.status(of))) return false;
    try {
      return AppAccessHelper.instance.canUpdate(table.$id, data);
    } catch (_) {
      return false;
    }
  }

  /// Writes what differs between [was], the loan as the form opened on
  /// it, and [now]; with [submit], sends an incomplete one for approval
  /// in the same write.
  static Future<SaveOutcome> update(
    LoanSpec spec,
    String id, {
    required LoanDraft was,
    required LoanDraft now,
    required bool submit,
  }) => _once(() async {
    if (kDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      return SaveOutcome(
        DemoFinaxt.update(id, now, submit: submit)
            ? SaveState.done
            : SaveState.moved,
        id: id,
      );
    }
    final table = spec.table;
    final statusKey = spec.columns[LoanKey.status];
    if (table == null) return const SaveOutcome(SaveState.unsent);
    // Read again just before writing: it may have been approved, or
    // sent back, since the form opened.
    final aw.Row fresh;
    try {
      fresh = await FxData.loan(id).timeout(_patience);
    } catch (_) {
      return const SaveOutcome(SaveState.unsent);
    }
    final status = LoanRules.status(
      statusKey == null ? null : FxData.text(fresh.data[statusKey]),
    );
    if (!LoanRules.open.contains(status)) {
      return SaveOutcome(SaveState.moved, id: id);
    }
    if (!mayChange(table, fresh.data, status)) {
      return SaveOutcome(SaveState.denied, id: id);
    }
    final data = LoanRules.changed(
      was,
      now,
      columns: spec.columns,
      fields: spec.fields,
      many: spec.many,
      status: submit && status == 'incomplete' ? 'pending' : null,
    );
    if (data.isEmpty) return SaveOutcome(SaveState.done, id: id);
    return _write(table, id, data);
  });

  static Future<SaveOutcome> _write(
    DBTable table,
    String id,
    Map<String, dynamic> data,
  ) async {
    try {
      await Core.instance.tablesDB
          .updateRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: id,
            data: data,
          )
          .timeout(_patience);
      return SaveOutcome(SaveState.done, id: id);
    } on AppwriteException catch (e) {
      return SaveOutcome(
        e.code == null ? SaveState.unknown : SaveState.refused,
        id: id,
      );
    } catch (_) {
      return SaveOutcome(SaveState.unknown, id: id);
    }
  }

  /// Sends the incomplete loan [id] for approval: the status alone, as
  /// the desktop's Submit does (actions/loans.dart 85-92, 206-210),
  /// after the checks its save makes (module.dart 171-198, lib/db/views/
  /// row.dart 466-488): the three people, then every column the table
  /// demands.
  static Future<SaveOutcome> submit(String id) => _once(() async {
    if (kDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      return SaveOutcome(DemoFinaxt.submit(id), id: id);
    }
    final table = Fx.tableOrNull(Fx.loans);
    final statusKey = FxData.l(LoanKey.status);
    if (table == null || statusKey == null) {
      return const SaveOutcome(SaveState.unsent);
    }
    final aw.Row fresh;
    try {
      fresh = await FxData.loan(id).timeout(_patience);
    } catch (_) {
      return const SaveOutcome(SaveState.unsent);
    }
    final status = LoanRules.status(FxData.text(fresh.data[statusKey]));
    if (status != 'incomplete') return SaveOutcome(SaveState.moved, id: id);
    if (!mayChange(table, fresh.data, status)) {
      return SaveOutcome(SaveState.denied, id: id);
    }
    bool empty(Object? v) => v == null || (v is List && v.isEmpty);
    final dueKey = FxData.l(LoanKey.due);
    final count = fresh.data[FxData.l(LoanKey.installments)];
    final fills = dueKey != null && fresh.data[dueKey] == null && count != null;
    for (final key in LoanKey.people) {
      final column = FxData.l(key);
      if (column != null && empty(fresh.data[column])) {
        return SaveOutcome(SaveState.missing, id: id);
      }
    }
    for (final c in table.columns) {
      if (!c.required || c.status != ColumnStatus.available) continue;
      if (c.key == statusKey || (fills && c.key == dueKey)) continue;
      if (fresh.data[c.key] == null) {
        return SaveOutcome(SaveState.missing, id: id);
      }
    }
    final outcome = await _write(table, id, {
      statusKey: 'pending',
      // The count still to come is filled in where it was empty, as
      // every save on the desktop does.
      if (fills) dueKey: count,
    });
    if (outcome.state != SaveState.unknown) return outcome;
    // No answer: the loan is read once more, and says.
    try {
      final after = await FxData.loan(id).timeout(_patience);
      if (FxData.text(after.data[statusKey]) == 'pending') {
        return SaveOutcome(SaveState.done, id: id);
      }
    } catch (_) {}
    return outcome;
  });
}

/// What the form asks of the server. The page is handed one, so that a
/// test can stand in for the server.
class LoanDesk {
  const LoanDesk();

  LoanSpec spec() => LoanForms.spec();

  String newId() => LoanForms.newId();

  /// Whether a borrower who is not on the list yet can be added from
  /// the form.
  bool get addsBorrowers => BorrowerForms.canAdd;

  Future<LoanParty?> me(LoanSpec spec) => LoanForms.me(spec);

  Future<LoanOpened> open(LoanSpec spec, String id) => LoanForms.open(spec, id);

  Future<List<LoanParty>> parties(LoanSpec spec, String field, String text) =>
      LoanForms.parties(spec, field, text);

  /// Whether the borrower is looked for by who holds the account.
  bool byHolder(LoanSpec spec) => LoanForms.byHolder(spec);

  /// The people and companies a loan can go to, with their accounts.
  Future<List<Holder>> holders(String text) => LoanForms.holders(text);

  /// How many loans each of [accounts] has; null when there is no
  /// telling.
  Future<Map<String, int>?> loanCounts(List<String> accounts) =>
      LoanForms.loanCounts(accounts);

  /// Whether an account can be opened from the form for a person who
  /// is on the books already, and for a company.
  ({bool person, bool company}) get opens => BorrowerForms.opens;

  /// What the page that adds a borrower, or an account, asks the
  /// server through.
  BorrowerDesk get borrowers => const BorrowerDesk();

  Future<SaveOutcome> create(
    LoanSpec spec,
    LoanDraft d, {
    required String id,
    required bool submit,
  }) => LoanForms.create(spec, d, id: id, submit: submit);

  Future<SaveOutcome> update(
    LoanSpec spec,
    String id, {
    required LoanDraft was,
    required LoanDraft now,
    required bool submit,
  }) => LoanForms.update(spec, id, was: was, now: now, submit: submit);
}
