// Adding someone to lend to. A loan goes to an account; an account is
// held by a person or by a company. So a new borrower is two records:
// the person (or the company) first, then the account that links to
// them, as the desktop adds them one after the other. Here is what the
// page may ask for in this workspace, what is written, and the writes
// themselves: each record under an id chosen once, so that trying again
// never adds anyone twice.
import 'dart:async';

import 'package:appwrite/appwrite.dart';
import 'package:elvendb/apis/core.dart';
import 'package:elvendb/apps/finaxt/faces.dart';
import 'package:elvendb/apps/finaxt/keys.dart';
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/helpers/fuid_generator.dart';
import 'package:elvendb/apps/helpers/permission_resolver.dart';
import 'package:elvendb/apps/shared/person_name.dart';
import 'package:elvendb/base/cells.dart';
import 'package:elvendb/base/files_repo.dart';
import 'package:elvendb/base/row_form.dart';
import 'package:elvendb/base/tables_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/dev/demo_finaxt.dart';
import 'package:elvendb/dev/demo_hr.dart';
import 'package:elvendb/models/db.dart';
import 'package:elvendb/models/roles.dart' as roles;
import 'package:elvendb/models/storage.dart';
import 'package:flutter/foundation.dart';

/// How a column is filled in on the borrower's page.
enum AskKind {
  /// Typed.
  text,

  /// One of the choices the column lists.
  choice,

  /// A day: of birth, of registration.
  day,

  /// Anything else the record form has an input for.
  other,
}

/// One thing the page asks: a column, and what the app calls it.
class Ask {
  const Ask({required this.field, required this.column, required this.kind});

  /// The app's key for the column; the column's own key where the app
  /// has none.
  final String field;
  final DBColumn column;
  final AskKind kind;

  String get key => column.key;

  /// The workspace will not save the record without it.
  bool get needed => BorrowerSpec.demands(column);
}

/// One of the records a borrower is made of, as the page asks for it.
class PartSpec {
  const PartSpec({
    required this.table,
    this.asks = const [],
    this.extras = const [],
    this.blocked,
  });

  final DBTable table;

  /// What the page has fields of its own for, in order.
  final List<Ask> asks;

  /// Columns the workspace demands that the page knows nothing about.
  final List<DBColumn> extras;

  /// The name of a column the record needs that cannot be filled in on
  /// the phone; with one, the record has to be added on the desktop.
  final String? blocked;

  Ask? ask(String field) {
    for (final a in asks) {
      if (a.field == field) return a;
    }
    return null;
  }
}

/// The workspace as the borrower's page reads it: handed over whole, so
/// that the rules can be tried with no server.
class BorrowerBook {
  const BorrowerBook({
    this.individuals,
    this.entities,
    this.accounts,
    this.bound = const {},
    this.adds = const {},
    this.kept = _none,
    this.inputs = _all,
    this.opens = _any,
    this.prefix,
  });

  final DBTable? individuals, entities, accounts;

  /// The app's key to the client's column, by the app's table key.
  final Map<String, Map<String, String>> bound;

  /// The app's table keys this person may add records to.
  final Set<String> adds;

  /// Whether a column is kept from this person: not ready, or their
  /// role may not see or change it.
  final bool Function(DBTable table, DBColumn column) kept;

  /// Whether the record form has an input for a column.
  final bool Function(DBTable table, DBColumn column) inputs;

  /// Whether this person may open a table to choose from.
  final bool Function(String tableId) opens;

  /// What the workspace's account numbers start with.
  final String? prefix;

  static bool _none(DBTable t, DBColumn c) => false;
  static bool _all(DBTable t, DBColumn c) => true;
  static bool _any(String id) => true;
}

/// What the page is made of in this workspace.
class BorrowerSpec {
  const BorrowerSpec({
    this.person,
    this.firm,
    this.account,
    this.avatar,
    this.owner,
    this.personLink,
    this.firmLink,
    this.type,
    this.types = const [],
    this.prefix,
  });

  /// The person's record; null when this person may not add one, or an
  /// account could not be linked to it.
  final PartSpec? person;

  /// The company's record, likewise.
  final PartSpec? firm;
  final PartSpec? account;

  /// Where a person's picture is kept, when one can be given.
  final DBColumn? avatar;

  /// The column that names the person who stands for a company, when
  /// there is no doubt which it is and it can be set.
  final ColumnRelationship? owner;

  /// The account's links to whoever holds it.
  final ColumnRelationship? personLink, firmLink;

  /// The account's column for what kind of holder it has, and the
  /// values it lists (none where anything may be written).
  final DBColumn? type;
  final List<String> types;
  final String? prefix;

  /// The fields of a person, in the order they are asked, and those of
  /// an account. A company's are its name and whatever else the
  /// workspace has mapped for it.
  static const personFields = [
    'firstname',
    'lastname',
    'mobile',
    'gender',
    'dob',
    'idType',
    'nin',
    'email',
    'address',
    'country',
  ];
  static const accountFields = ['name', 'currency'];

  /// The fields set at the head of a record; the rest wait under More
  /// details unless the workspace demands them.
  static const leading = {'firstname', 'lastname', 'mobile', 'name'};

  static bool demands(DBColumn c) => c.required && c.defaultValue == null;

  static bool many(ColumnRelationship c) =>
      c.relationType == RelationType.manyToMany ||
      (c.relationType == RelationType.oneToMany && c.side == Side.parent) ||
      (c.relationType == RelationType.manyToOne && c.side == Side.child);

  static AskKind kindOf(DBColumn c) {
    if (c.array || Cells.isFile(c) || c.rowOf != null) return AskKind.other;
    if (c is ColumnRelationship) return AskKind.other;
    if (Cells.choices(c).isNotEmpty) return AskKind.choice;
    if (c is ColumnDateTime) {
      return c.mode == DateTimeMode.time ? AskKind.other : AskKind.day;
    }
    if (c is ColumnString ||
        c is ColumnVarchar ||
        c is ColumnEmail ||
        c is ColumnPhone ||
        c is ColumnCountry ||
        Cells.isLongText(c)) {
      return AskKind.text;
    }
    return AskKind.other;
  }

  static DBColumn? _column(DBTable t, String? key) {
    if (key == null) return null;
    for (final c in t.columns) {
      if (c.key == key) return c;
    }
    return null;
  }

  /// One record's questions: [fields] the page knows, less the columns
  /// in [own], which it deals with itself; then whatever else the table
  /// demands.
  static PartSpec _part(
    BorrowerBook book,
    DBTable table,
    Map<String, String> bound,
    List<String> fields, {
    Set<String> own = const {},
    String? blocked,
  }) {
    final asks = <Ask>[];
    final covered = {...own};
    for (final field in fields) {
      final c = _column(table, bound[field]);
      if (c == null || own.contains(c.key)) continue;
      covered.add(c.key);
      final kind = kindOf(c);
      final usable =
          !book.kept(table, c) &&
          (kind != AskKind.other || book.inputs(table, c));
      if (usable) {
        asks.add(Ask(field: field, column: c, kind: kind));
      } else if (demands(c)) {
        blocked ??= c.label ?? c.key;
      }
    }
    final extras = <DBColumn>[];
    for (final c in table.columns) {
      if (!demands(c) || c.status != ColumnStatus.available) continue;
      if (covered.contains(c.key)) continue;
      if (!book.kept(table, c) && book.inputs(table, c)) {
        extras.add(c);
      } else {
        blocked ??= c.label ?? c.key;
      }
    }
    return PartSpec(table: table, asks: asks, extras: extras, blocked: blocked);
  }

  /// What the page asks for in the workspace [book] describes.
  factory BorrowerSpec.build(BorrowerBook book) {
    final people = book.individuals;
    final firms = book.entities;
    final accounts = book.accounts;
    final a = book.bound[Fx.accounts] ?? const {};
    final p = book.bound[Fx.individuals] ?? const {};
    final e = book.bound[Fx.entities] ?? const {};

    ColumnRelationship? link(String field, DBTable? to) {
      if (accounts == null || to == null) return null;
      final c = _column(accounts, a[field]);
      if (c is! ColumnRelationship || c.relatedTable != to.$id) return null;
      return book.kept(accounts, c) ? null : c;
    }

    final personLink = book.adds.contains(Fx.individuals)
        ? link('individual', people)
        : null;
    final firmLink = book.adds.contains(Fx.entities)
        ? link('entity', firms)
        : null;

    // The account: its kind and its two links are the page's own.
    PartSpec? account;
    DBColumn? type;
    if (accounts != null && book.adds.contains(Fx.accounts)) {
      final typed = _column(accounts, a['type']);
      String? blocked;
      if (typed != null && !book.kept(accounts, typed)) {
        type = typed;
      } else if (typed != null && demands(typed)) {
        blocked = typed.label ?? typed.key;
      }
      account = _part(
        book,
        accounts,
        a,
        accountFields,
        own: {
          ?typed?.key,
          ?_column(accounts, a['individual'])?.key,
          ?_column(accounts, a['entity'])?.key,
        },
        blocked: blocked,
      );
    }

    // A person: their picture is the page's own.
    PartSpec? person;
    DBColumn? avatar;
    if (people != null && book.adds.contains(Fx.individuals)) {
      final face = _column(people, p['avatar']);
      String? blocked;
      if (face != null && Cells.isFile(face) && !book.kept(people, face)) {
        avatar = face;
      } else if (face != null && demands(face)) {
        blocked = face.label ?? face.key;
      }
      person = _part(
        book,
        people,
        p,
        personFields,
        own: {?face?.key},
        blocked: blocked,
      );
    }

    // A company: its name, whatever else the workspace has mapped for
    // it, and the person who stands for it.
    PartSpec? firm;
    ColumnRelationship? owner;
    if (firms != null && book.adds.contains(Fx.entities)) {
      String? key = e['owner'];
      if (_column(firms, key) == null) {
        key = people == null ? null : FxFaces.keyPerson(firms, people.$id);
      }
      final named = _column(firms, key);
      String? blocked;
      if (named is ColumnRelationship &&
          people != null &&
          named.relatedTable == people.$id &&
          !book.kept(firms, named) &&
          book.opens(people.$id)) {
        owner = named;
      } else if (named is ColumnRelationship && demands(named)) {
        blocked = named.label ?? named.key;
      }
      firm = _part(
        book,
        firms,
        e,
        ['name', ...e.keys.where((k) => k != 'name')],
        own: {if (named is ColumnRelationship) named.key},
        blocked: blocked,
      );
    }

    return BorrowerSpec(
      person: personLink == null ? null : person,
      firm: firmLink == null ? null : firm,
      account: account,
      avatar: avatar,
      owner: owner,
      personLink: personLink,
      firmLink: firmLink,
      type: type,
      types: type == null
          ? const []
          : [for (final (value, _) in Cells.choices(type)) '$value'],
      prefix: book.prefix,
    );
  }

  /// A person on their own, with no account: someone to stand for a
  /// company.
  BorrowerSpec get personOnly => BorrowerSpec(person: person, avatar: avatar);

  /// Someone can be added from here at all.
  bool get any => account != null && (person != null || firm != null);
}

/// A borrower as the page holds them. Values are kept by the client's
/// own column keys, in the shape they are stored in.
class BorrowerDraft {
  bool company = false;
  final person = <String, Object?>{};
  final firm = <String, Object?>{};
  final account = <String, Object?>{};

  /// The person's picture: a stored file's id.
  String? photo;

  /// The person who stands for the company.
  String? owner;

  /// What kind of holder the account has, where the person had to say.
  String? type;

  /// The holder's name, where they are on the books already and only
  /// an account is being added for them.
  String? named;
}

/// What is wrong with a field.
enum BorrowerFault { missing, email, day }

/// The pure rules of adding a borrower: what is asked, what is wrong,
/// and exactly what is written.
class BorrowerRules {
  BorrowerRules._();

  static bool _empty(Object? v) =>
      v == null ||
      (v is String && v.trim().isEmpty) ||
      (v is List && v.isEmpty);

  static String _text(Object? v) => v is String ? v.trim() : '';

  /// Whoever holds the account, by name.
  static String holder(BorrowerSpec spec, BorrowerDraft d) {
    if (d.named case final name?) return name;
    if (d.company) {
      return _text(d.firm[spec.firm?.ask('name')?.key]);
    }
    final part = spec.person;
    return PersonName.join(
      _text(d.person[part?.ask('firstname')?.key]),
      _text(d.person[part?.ask('lastname')?.key]),
    );
  }

  /// What the account is called: what was typed, else its holder's
  /// name.
  static String accountName(BorrowerSpec spec, BorrowerDraft d) {
    final typed = _text(d.account[spec.account?.ask('name')?.key]);
    return typed.isEmpty ? holder(spec, d) : typed;
  }

  /// The kinds of holder an account's column lets a person or a
  /// [company] be. A person is 'individual', which is what the desktop
  /// and the server look for (actions/disburse.dart 177-179); a company
  /// is whatever else the column lists.
  static List<String> typeChoices(
    List<String> listed, {
    required bool company,
  }) {
    if (!company) {
      return listed.isEmpty || listed.contains('individual')
          ? const ['individual']
          : listed;
    }
    return [
      for (final v in listed)
        if (v != 'individual') v,
    ];
  }

  /// The kind written for the account: the one there is, or the one the
  /// person chose among several. Null writes nothing, and the column's
  /// own default stands.
  static String? typeOf(BorrowerSpec spec, BorrowerDraft d) {
    if (spec.type == null) return null;
    final choices = typeChoices(spec.types, company: d.company);
    if (choices.contains(d.type)) return d.type;
    return choices.length == 1 ? choices.single : null;
  }

  static final _mail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static Iterable<(String, BorrowerFault)> _faults(
    PartSpec part,
    Map<String, Object?> values,
  ) sync* {
    for (final ask in part.asks) {
      final v = values[ask.key];
      if (_empty(v)) {
        if (ask.needed) yield (ask.key, BorrowerFault.missing);
      } else if (ask.column is ColumnEmail && !_mail.hasMatch(_text(v))) {
        yield (ask.key, BorrowerFault.email);
      } else if (ask.kind == AskKind.day && v is! DateTime) {
        yield (ask.key, BorrowerFault.day);
      }
    }
    for (final c in part.extras) {
      if (_empty(values[c.key])) yield (c.key, BorrowerFault.missing);
    }
  }

  /// The key the page files a person's picture, a company's person and
  /// the account's kind under.
  static const photoField = 'photo';
  static const ownerField = 'owner';
  static const typeField = 'type';

  /// What is wrong, in the order the page asks: the record's part
  /// ('holder' or 'account'), the field, and the fault. Of a holder who
  /// is on the books already nothing is asked.
  static List<(String, String, BorrowerFault)> faults(
    BorrowerSpec spec,
    BorrowerDraft d,
  ) {
    final out = <(String, String, BorrowerFault)>[];
    final part = d.named != null
        ? null
        : d.company
        ? spec.firm
        : spec.person;
    final values = d.company ? d.firm : d.person;
    if (part != null) {
      final found = _faults(part, values).toList();
      // Nobody is added with no name at all.
      final names = d.company
          ? const ['name']
          : const ['firstname', 'lastname'];
      final asked = [for (final n in names) ?part.ask(n)];
      if (asked.isNotEmpty &&
          asked.every((a) => _empty(values[a.key])) &&
          !found.any((f) => asked.any((a) => a.key == f.$1))) {
        found.insert(0, (asked.first.key, BorrowerFault.missing));
      }
      out.addAll([for (final (key, fault) in found) ('holder', key, fault)]);
      final face = spec.avatar;
      if (!d.company &&
          face != null &&
          BorrowerSpec.demands(face) &&
          d.photo == null) {
        out.add(('holder', photoField, BorrowerFault.missing));
      }
      final owner = spec.owner;
      if (d.company &&
          owner != null &&
          BorrowerSpec.demands(owner) &&
          d.owner == null) {
        out.add(('holder', ownerField, BorrowerFault.missing));
      }
    }
    final account = spec.account;
    if (account != null) {
      final type = spec.type;
      if (type != null &&
          BorrowerSpec.demands(type) &&
          typeOf(spec, d) == null) {
        out.add(('account', typeField, BorrowerFault.missing));
      }
      out.addAll([
        for (final (key, fault) in _faults(account, d.account))
          // An account with no name of its own takes its holder's.
          if (key != account.ask('name')?.key || fault != BorrowerFault.missing)
            ('account', key, fault),
      ]);
    }
    return out;
  }

  static Object? _wire(Object? v) => switch (v) {
    final String s => s.trim(),
    final DateTime at => at.toIso8601String(),
    _ => v,
  };

  /// A record's own columns as they are written: what was filled in,
  /// and nothing for what was left empty.
  static Map<String, dynamic> _row(PartSpec part, Map<String, Object?> values) {
    final keys = [
      for (final a in part.asks) a.key,
      for (final c in part.extras) c.key,
    ];
    return {
      for (final key in keys)
        if (!_empty(values[key])) key: _wire(values[key]),
    };
  }

  static Object _linked(ColumnRelationship c, String id) =>
      BorrowerSpec.many(c) ? [id] : id;

  /// The person's record.
  static Map<String, dynamic> personRow(BorrowerSpec spec, BorrowerDraft d) {
    final face = spec.avatar;
    final photo = d.photo;
    return {
      ..._row(spec.person!, d.person),
      if (face != null && photo != null) face.key: face.array ? [photo] : photo,
    };
  }

  /// The company's record.
  static Map<String, dynamic> firmRow(BorrowerSpec spec, BorrowerDraft d) {
    final owner = spec.owner;
    final person = d.owner;
    return {
      ..._row(spec.firm!, d.firm),
      if (owner != null && person != null) owner.key: _linked(owner, person),
    };
  }

  /// The account's record, linked to the holder saved as [holderId].
  static Map<String, dynamic> accountRow(
    BorrowerSpec spec,
    BorrowerDraft d,
    String holderId,
  ) {
    final part = spec.account!;
    final name = part.ask('name');
    final type = typeOf(spec, d);
    final link = d.company ? spec.firmLink : spec.personLink;
    return {
      ..._row(part, d.account),
      if (name != null && accountName(spec, d).isNotEmpty)
        name.key: accountName(spec, d),
      if (spec.type case final column?) column.key: ?type,
      if (link != null) link.key: _linked(link, holderId),
    };
  }

  /// The new account as someone a loan can name.
  static LoanParty party(
    BorrowerSpec spec,
    BorrowerDraft d,
    BorrowerAttempt attempt,
  ) {
    final name = holder(spec, d);
    final account = attempt.accountId;
    if (account == null) {
      // A person on their own.
      return LoanParty(
        id: attempt.holderId,
        name: name,
        line: _text(d.person[spec.person?.ask('mobile')?.key]),
        face: d.photo,
      );
    }
    final called = accountName(spec, d);
    final number = RegExp(r'^[\d\s-]{6,}$').hasMatch(account) ? account : '';
    return LoanParty(
      id: account,
      name: name.isEmpty ? called : name,
      line: [
        if (called != name) called,
        LoanForms.grouped(number),
      ].where((x) => x.isNotEmpty).join(' · '),
      company: d.company,
      face: d.company ? null : d.photo,
      firmId: d.company ? attempt.holderId : null,
    );
  }
}

/// The ids one borrower is saved under, chosen once, and how far the
/// saving has got. A second try goes on from where the first stopped.
class BorrowerAttempt {
  BorrowerAttempt(this.holderId);

  /// The person's, or the company's.
  final String holderId;

  /// The account's number, once one has been found free.
  String? accountId;

  /// The holder's record may have reached the server.
  bool holderSent = false;

  /// The server has the holder's record.
  bool holderSaved = false;

  /// The account's record may have reached the server under
  /// [accountId].
  bool accountSent = false;
}

/// How adding a borrower ended.
enum BorrowerState {
  /// Both records are in.
  done,

  /// Nothing was sent: another write is still going.
  unsent,

  /// The server would not take the person, or the company. Nothing is
  /// saved.
  refused,

  /// No answer about the person, or the company, and they could not be
  /// found afterwards.
  unknown,

  /// The holder is saved; a number for the account could not be found.
  accountUnsent,

  /// The holder is saved; the server would not take the account.
  accountRefused,

  /// The holder is saved; no answer about the account.
  accountUnknown,
}

class BorrowerOutcome {
  const BorrowerOutcome(this.state, {this.party});

  final BorrowerState state;

  /// The new account, to lend to.
  final LoanParty? party;
}

/// How the records reach the server. A test puts its own here.
class BorrowerWire {
  const BorrowerWire();

  /// How long the server gets to answer.
  static const patience = Duration(seconds: 45);

  Future<void> create(DBTable table, String id, Map<String, dynamic> data) =>
      Core.instance.tablesDB
          .createRow(
            databaseId: Core.instance.db,
            tableId: table.$id,
            rowId: id,
            data: data,
          )
          .timeout(patience);

  /// Whether the record [id] is on the server; null when that could not
  /// be asked.
  Future<bool?> there(DBTable table, String id) async {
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
          .timeout(patience);
      return true;
    } on AppwriteException catch (e) {
      return e.code == 404 ? false : null;
    } catch (_) {
      return null;
    }
  }

  /// A number no account has yet, as the desktop finds one
  /// (lib/apps/finaxt/module.dart 166-184): the workspace's prefix, and
  /// the server asked whether the number is taken. A workspace with no
  /// prefix gets no account: the desktop gives it one first.
  Future<String> accountNumber(DBTable accounts, String? prefix) async {
    if (!BorrowerForms.numbered(prefix)) throw StateError('no prefix');
    prefix = prefix!.trim();
    return FinaxtAccountNumberGenerator(
      institutionPrefix: prefix,
    ).generateUnique(
      exists: (candidate) async {
        final res = await Core.instance.tablesDB
            .listRows(
              databaseId: Core.instance.db,
              tableId: accounts.$id,
              queries: [Query.equal(r'$id', candidate)],
            )
            .timeout(patience);
        return res.total > 0;
      },
    );
  }
}

enum _Wrote { yes, no, unknown, taken }

class BorrowerForms {
  BorrowerForms._();

  /// One write at a time, whatever the screen lets through.
  static bool _busy = false;

  /// Whether this person may add a borrower at all: an account, and a
  /// person or a company to hold it.
  // An account's number starts with the workspace's prefix, which the
  // desktop gives it. Without one no account is made, as on the desktop.
  static bool get canAdd => kDemo
      ? !DemoHr.limited
      : numbered(_prefix) &&
            Fx.adds(Fx.accounts) &&
            (Fx.adds(Fx.individuals) || Fx.adds(Fx.entities));

  static String? get _prefix {
    try {
      return Core.instance.central.container.iuid;
    } catch (_) {
      // No workspace is open.
      return null;
    }
  }

  /// Whether an account can be added for someone who is on the books
  /// already: for a person, and for a company. It takes what adding
  /// them anew takes, and an account the phone can fill in.
  static ({bool person, bool company}) get opens {
    const no = (person: false, company: false);
    if (!canAdd) return no;
    try {
      final s = spec();
      final account = s.account;
      if (account == null || account.blocked != null) return no;
      return (person: s.person != null, company: s.firm != null);
    } catch (_) {
      return no;
    }
  }

  /// Whether [prefix] is one an account's number can start with.
  static bool numbered(String? prefix) =>
      prefix != null && prefix.trim().isNotEmpty;

  /// A name for a record not saved yet.
  static String newId() => ID.unique();

  static BorrowerSpec spec() {
    if (kDemo) return DemoFinaxt.borrowerSpec();
    final resolver = PermissionResolver.instance;
    Map<String, String> bound(String key) {
      try {
        final binding = Core.instance.central
            .getApp(Fx.appId)
            .tableBindings[key];
        if (binding is! Map) return const {};
        return {
          for (final e in binding.entries)
            if (e.key != 'tableId' && e.value is String)
              '${e.key}': e.value as String,
        };
      } catch (_) {
        return const {};
      }
    }

    return BorrowerSpec.build(
      BorrowerBook(
        individuals: Fx.tableOrNull(Fx.individuals),
        entities: Fx.tableOrNull(Fx.entities),
        accounts: Fx.tableOrNull(Fx.accounts),
        bound: {
          for (final key in const [Fx.individuals, Fx.entities, Fx.accounts])
            key: bound(key),
        },
        adds: {
          for (final key in const [Fx.individuals, Fx.entities, Fx.accounts])
            if (Fx.adds(key)) key,
        },
        kept: (t, c) =>
            c.status != ColumnStatus.available ||
            resolver.columnDenied(t.$id, c.key, roles.Action.view) ||
            resolver.columnDenied(t.$id, c.key, roles.Action.update),
        inputs: ColumnInput.can,
        opens: TablesRepo.canOpen,
        prefix: Core.instance.central.container.iuid,
      ),
    );
  }

  /// The people a company's person can be chosen from, narrowed by
  /// [text].
  static Future<List<LoanParty>> people(String text) async {
    if (kDemo) return Demo.read(() => DemoFinaxt.people(text));
    final table = Fx.tableOrNull(Fx.individuals);
    if (table == null) throw StateError('not mapped');
    return LoanForms.among(table, text);
  }

  /// Sends a picture up, into the folder its column [c] names.
  static Future<ElvenFile> upload(
    DBColumn c, {
    String? path,
    Uint8List? bytes,
    required String name,
  }) =>
      FilesRepo.upload(path: path, bytes: bytes, name: name, folder: c.bucket);

  /// Takes a picture that ended up on nobody back off the server.
  static Future<void> discard(ElvenFile file) async {
    try {
      await FilesRepo.delete(file);
    } catch (_) {}
  }

  /// Saves the borrower [d]: the person or the company first, then the
  /// account that links to them. What [attempt] says is saved already
  /// is not written again.
  static Future<BorrowerOutcome> save(
    BorrowerSpec spec,
    BorrowerDraft d,
    BorrowerAttempt attempt, {
    BorrowerWire? wire,
  }) async {
    if (_busy) return const BorrowerOutcome(BorrowerState.unsent);
    _busy = true;
    try {
      return await _save(
        spec,
        d,
        attempt,
        wire ?? (kDemo ? DemoFinaxt.wire : const BorrowerWire()),
      );
    } finally {
      _busy = false;
    }
  }

  static Future<_Wrote> _write(
    BorrowerWire wire,
    DBTable table,
    String id,
    Map<String, dynamic> data, {
    required bool sentBefore,
  }) async {
    try {
      await wire.create(table, id, data);
      return _Wrote.yes;
    } on AppwriteException catch (e) {
      // A record by this name being there already is an earlier try
      // that went through after all; on a first try it is someone
      // else's. A refusal with no number is no answer at all.
      if (e.code == 409 && !sentBefore) return _Wrote.taken;
      if (e.code == null || e.code == 409) {
        if (await wire.there(table, id) == true) return _Wrote.yes;
      }
      return e.code == null ? _Wrote.unknown : _Wrote.no;
    } catch (_) {
      // No answer. It is not sent again: the record is looked for once.
      return await wire.there(table, id) == true ? _Wrote.yes : _Wrote.unknown;
    }
  }

  static Future<BorrowerOutcome> _save(
    BorrowerSpec spec,
    BorrowerDraft d,
    BorrowerAttempt attempt,
    BorrowerWire wire,
  ) async {
    final part = d.company ? spec.firm : spec.person;
    if (part == null) return const BorrowerOutcome(BorrowerState.unsent);
    if (!attempt.holderSaved) {
      final sent = attempt.holderSent;
      attempt.holderSent = true;
      final wrote = await _write(
        wire,
        part.table,
        attempt.holderId,
        d.company
            ? BorrowerRules.firmRow(spec, d)
            : BorrowerRules.personRow(spec, d),
        sentBefore: sent,
      );
      switch (wrote) {
        case _Wrote.yes:
          attempt.holderSaved = true;
        case _Wrote.no || _Wrote.taken:
          // The server said no in so many words: nothing is there.
          attempt.holderSent = sent;
          return const BorrowerOutcome(BorrowerState.refused);
        case _Wrote.unknown:
          return const BorrowerOutcome(BorrowerState.unknown);
      }
    }
    final account = spec.account;
    if (account == null) {
      return BorrowerOutcome(
        BorrowerState.done,
        party: BorrowerRules.party(spec, d, attempt),
      );
    }
    // A number taken by someone else in the moment between asking and
    // writing is given up for another, a few times at most.
    for (var tries = 0; tries < 3; tries++) {
      if (attempt.accountId == null) {
        try {
          attempt.accountId = await wire.accountNumber(
            account.table,
            spec.prefix,
          );
        } catch (_) {
          return const BorrowerOutcome(BorrowerState.accountUnsent);
        }
      }
      final sent = attempt.accountSent;
      attempt.accountSent = true;
      final wrote = await _write(
        wire,
        account.table,
        attempt.accountId!,
        BorrowerRules.accountRow(spec, d, attempt.holderId),
        sentBefore: sent,
      );
      switch (wrote) {
        case _Wrote.yes:
          return BorrowerOutcome(
            BorrowerState.done,
            party: BorrowerRules.party(spec, d, attempt),
          );
        case _Wrote.taken:
          attempt
            ..accountId = null
            ..accountSent = false;
        case _Wrote.no:
          attempt.accountSent = sent;
          return const BorrowerOutcome(BorrowerState.accountRefused);
        case _Wrote.unknown:
          return const BorrowerOutcome(BorrowerState.accountUnknown);
      }
    }
    return const BorrowerOutcome(BorrowerState.accountUnsent);
  }
}

/// What the page asks of the server. The page is handed one, so that a
/// test can stand in for the server.
class BorrowerDesk {
  const BorrowerDesk();

  BorrowerSpec spec() => BorrowerForms.spec();

  String newId() => BorrowerForms.newId();

  Future<List<LoanParty>> people(String text) => BorrowerForms.people(text);

  Future<ElvenFile> upload(
    DBColumn c, {
    String? path,
    Uint8List? bytes,
    required String name,
  }) => BorrowerForms.upload(c, path: path, bytes: bytes, name: name);

  Future<void> discard(ElvenFile file) => BorrowerForms.discard(file);

  Future<BorrowerOutcome> save(
    BorrowerSpec spec,
    BorrowerDraft d,
    BorrowerAttempt attempt,
  ) => BorrowerForms.save(spec, d, attempt);
}
