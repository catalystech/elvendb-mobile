// Who a loan can go to. A loan is made to an account, but nobody looks
// for an account: they look for the person or the company that holds
// it. So what is found is put together by holder, each with the
// accounts they have, and it is the holder who is listed. Everything
// here is worked out with no server: which rows make which holder, who
// comes first, what is under which heading, and which part of a name
// is the part that was typed.
import 'package:elvendb/apps/finaxt/loan_form.dart';
import 'package:elvendb/apps/shared/person_name.dart';

/// One account of a holder's.
class HolderAccount {
  const HolderAccount({
    required this.id,
    this.name = '',
    this.number = '',
    this.loans,
    this.hit = false,
  });

  final String id;

  /// What the account is called.
  final String name;

  /// Its number, bare; empty where the workspace gives its accounts
  /// none.
  final String number;

  /// How many loans it has; null when that was not asked, or could not
  /// be counted.
  final int? loans;

  /// The search found this account itself, by its name or its number,
  /// and not whoever holds it.
  final bool hit;

  HolderAccount copyWith({int? loans, bool? hit}) => HolderAccount(
    id: id,
    name: name,
    number: number,
    loans: loans ?? this.loans,
    hit: hit ?? this.hit,
  );
}

/// A person or a company, with the accounts they hold.
class Holder {
  const Holder({
    required this.id,
    required this.name,
    this.company = false,
    this.mobile = '',
    this.owner = '',
    this.face,
    this.accounts = const [],
    this.known = true,
  });

  /// The person's record, or the company's.
  final String id;
  final String name;
  final bool company;

  /// A person's mobile.
  final String mobile;

  /// The name of the person who stands for a company.
  final String owner;

  /// A person's picture.
  final String? face;
  final List<HolderAccount> accounts;

  /// Whether who holds the accounts could be read. An account whose
  /// holder is kept from this person is listed under its own name, and
  /// nothing can be opened for it.
  final bool known;

  /// One name for the holder among people and companies alike.
  String get key => '${company ? 'firm' : 'person'}:$id';

  /// The company, whose person's picture stands for it.
  String? get firmId => company && known ? id : null;

  Holder copyWith({List<HolderAccount>? accounts}) => Holder(
    id: id,
    name: name,
    company: company,
    mobile: mobile,
    owner: owner,
    face: face,
    accounts: accounts ?? this.accounts,
    known: known,
  );
}

/// The columns the rows are read by: the client's own keys, each null
/// where it is not mapped or is kept from this person.
class HolderKeys {
  const HolderKeys({
    this.individual,
    this.entity,
    this.accountName,
    this.first,
    this.last,
    this.mobile,
    this.avatar,
    this.firmName,
    this.owner,
  });

  /// The same keys the app has, as the demo and the tests keep them.
  static const plain = HolderKeys(
    individual: 'individual',
    entity: 'entity',
    accountName: 'name',
    first: 'firstname',
    last: 'lastname',
    mobile: 'mobile',
    avatar: 'avatar',
    firmName: 'name',
    owner: 'owner',
  );

  /// The account's links to whoever holds it, and its own name.
  final String? individual, entity, accountName;

  /// A person's columns.
  final String? first, last, mobile, avatar;

  /// A company's name, and its link to the person who stands for it.
  final String? firmName, owner;
}

/// Which holders a list shows.
enum HolderKind { all, people, companies }

/// A heading of the list and who is under it.
enum HolderGroup { people, companies, none }

class HolderSection {
  const HolderSection(this.group, this.holders, {this.headed = true});

  final HolderGroup group;
  final List<Holder> holders;

  /// Whether the heading is said. It is only where both kinds are
  /// listed together.
  final bool headed;
}

class Holders {
  Holders._();

  /// How many holders a list shows at most.
  static const most = 30;

  static final _gaps = RegExp(r'[\s-]');

  /// [text] with its spaces and dashes out, in small letters: how
  /// names and numbers are compared.
  static String bare(String text) => text.toLowerCase().replaceAll(_gaps, '');

  static Map<String, dynamic>? _map(Object? value) {
    if (value is List) value = value.isEmpty ? null : value.first;
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  static String _text(Map<String, dynamic>? data, String? key) {
    final value = key == null ? null : data?[key];
    return value == null ? '' : '$value'.trim();
  }

  static String? _file(Object? value) {
    final id = value is List ? (value.isEmpty ? null : value.first) : value;
    return id is String && id.isNotEmpty ? id : null;
  }

  /// An account's id as its number: Finaxt names its accounts by their
  /// number, and any other id says nothing to a person.
  static String numberOf(String id) =>
      RegExp(r'^[\d\s-]{6,}$').hasMatch(id) ? id.replaceAll(_gaps, '') : '';

  /// A person's row as a holder, with no accounts yet.
  static Holder person(Map<String, dynamic> data, HolderKeys keys) {
    final id = '${data[r'$id'] ?? ''}';
    final name = PersonName.join(
      _text(data, keys.first),
      _text(data, keys.last),
    );
    return Holder(
      id: id,
      name: name.isEmpty ? id : name,
      mobile: _text(data, keys.mobile),
      face: keys.avatar == null ? null : _file(data[keys.avatar]),
    );
  }

  /// A company's row as a holder, with no accounts yet.
  static Holder firm(Map<String, dynamic> data, HolderKeys keys) {
    final id = '${data[r'$id'] ?? ''}';
    final name = _text(data, keys.firmName);
    final owner = keys.owner == null ? null : _map(data[keys.owner]);
    return Holder(
      id: id,
      name: name.isEmpty ? id : name,
      company: true,
      owner: owner == null
          ? ''
          : PersonName.join(_text(owner, keys.first), _text(owner, keys.last)),
    );
  }

  /// Puts what was read together by holder. [accounts] are account
  /// rows, each bringing the person or the company it links to; every
  /// holder is listed once, where their first account came, with all
  /// their accounts in the order they came. [people] and [firms] are
  /// holders' own rows: those among them with no account in [accounts]
  /// follow, with none.
  static List<Holder> gather({
    required List<Map<String, dynamic>> accounts,
    List<Map<String, dynamic>> people = const [],
    List<Map<String, dynamic>> firms = const [],
    HolderKeys keys = HolderKeys.plain,
  }) {
    final order = <String>[];
    final who = <String, Holder>{};
    final held = <String, List<HolderAccount>>{};
    final seen = <String>{};

    void add(Holder holder, HolderAccount? account) {
      if (!who.containsKey(holder.key)) {
        order.add(holder.key);
        who[holder.key] = holder;
        held[holder.key] = [];
      }
      if (account != null) held[holder.key]!.add(account);
    }

    for (final row in accounts) {
      final id = '${row[r'$id'] ?? ''}';
      if (id.isEmpty || !seen.add(id)) continue;
      final account = HolderAccount(
        id: id,
        name: _text(row, keys.accountName),
        number: numberOf(id),
      );
      final individual = keys.individual == null
          ? null
          : _map(row[keys.individual]);
      final entity = keys.entity == null ? null : _map(row[keys.entity]);
      if (individual != null) {
        add(person(individual, keys), account);
      } else if (entity != null) {
        add(firm(entity, keys), account);
      } else {
        // Nobody to be read behind it: it is listed as itself.
        add(
          Holder(
            id: 'account:$id',
            name: account.name.isEmpty ? id : account.name,
            known: false,
          ),
          account,
        );
      }
    }
    for (final row in people) {
      add(person(row, keys), null);
    }
    for (final row in firms) {
      add(firm(row, keys), null);
    }
    return [for (final key in order) who[key]!.copyWith(accounts: held[key])];
  }

  static bool _numbered(HolderAccount a, String? part) =>
      part != null && bare(a.number.isEmpty ? a.id : a.number).contains(part);

  /// Whether [text] is found in the holder [h] at all: in their name,
  /// their mobile, or the name or number of one of their accounts.
  static bool matches(Holder h, String text) {
    final q = bare(text);
    if (q.isEmpty) return true;
    final part = LoanForms.digits(text);
    if (bare(h.name).contains(q)) return true;
    if (h.mobile.isNotEmpty && bare(h.mobile).contains(q)) return true;
    return h.accounts.any(
      (a) => bare(a.name).contains(q) || _numbered(a, part),
    );
  }

  /// [found] with the nearest to [text] first: an account's number that
  /// holds it, a name that starts with it, a name that holds it, then
  /// the rest, each kept in the order it came. An account the search
  /// found by itself, and not by its holder's name, is marked.
  static List<Holder> arrange(List<Holder> found, String text) {
    final q = bare(text);
    if (q.isEmpty) return found;
    final part = LoanForms.digits(text);
    final ranked = <(int, int, Holder)>[];
    for (final (i, h) in found.indexed) {
      final name = bare(h.name);
      final named = name.contains(q);
      final accounts = [
        for (final a in h.accounts)
          a.copyWith(
            hit:
                _numbered(a, part) ||
                (!named && bare(a.name).isNotEmpty && bare(a.name).contains(q)),
          ),
      ];
      final rank = accounts.any((a) => _numbered(a, part))
          ? 0
          : name.startsWith(q)
          ? 1
          : named
          ? 2
          : 3;
      ranked.add((rank, i, h.copyWith(accounts: accounts)));
    }
    ranked.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    return [for (final r in ranked) r.$3];
  }

  /// The holder to lay open when a list arrives: the first whose
  /// account the search found, when they have more than one. Null when
  /// there is none.
  static String? opened(List<Holder> found) {
    for (final h in found) {
      if (h.accounts.length > 1 && h.accounts.any((a) => a.hit)) return h.key;
    }
    return null;
  }

  /// What the list shows of [found], under which headings. People with
  /// accounts, companies with accounts, then whoever has none: those
  /// only while something is searched for and only when an account can
  /// be opened for them ([opens] says for which kind). With [kind] one
  /// kind alone is listed, under no heading.
  static List<HolderSection> sections(
    List<Holder> found, {
    HolderKind kind = HolderKind.all,
    required bool searching,
    bool Function(Holder holder)? opens,
  }) {
    bool wanted(Holder h) => switch (kind) {
      HolderKind.all => true,
      HolderKind.people => !h.company,
      HolderKind.companies => h.company,
    };
    final people = <Holder>[], firms = <Holder>[], none = <Holder>[];
    for (final h in found) {
      if (!wanted(h)) continue;
      if (h.accounts.isEmpty) {
        if (searching && (opens?.call(h) ?? true)) none.add(h);
      } else {
        (h.company ? firms : people).add(h);
      }
    }
    final headed = kind == HolderKind.all;
    return [
      if (people.isNotEmpty)
        HolderSection(HolderGroup.people, people, headed: headed),
      if (firms.isNotEmpty)
        HolderSection(HolderGroup.companies, firms, headed: headed),
      if (none.isNotEmpty)
        HolderSection(HolderGroup.none, none, headed: headed),
    ];
  }

  /// The second line of a holder's row: a person's mobile, or who
  /// stands for a company ([owner] puts their name into words), and the
  /// number of their one account.
  static String line(Holder h, {required String Function(String) owner}) => [
    if (h.company && h.owner.isNotEmpty) owner(h.owner),
    if (!h.company && h.mobile.isNotEmpty) h.mobile,
    if (h.accounts.length == 1) LoanForms.grouped(h.accounts.single.number),
  ].where((x) => x.isNotEmpty).join(' · ');

  /// The account [a] of [h] as someone a loan names: the holder's name,
  /// then what the account is called where that is something else, and
  /// its number in fours.
  static LoanParty party(Holder h, HolderAccount a) => LoanParty(
    id: a.id,
    name: h.name.isEmpty ? (a.name.isEmpty ? a.id : a.name) : h.name,
    line: [
      if (a.name != h.name) a.name,
      LoanForms.grouped(a.number),
    ].where((x) => x.isNotEmpty).join(' · '),
    company: h.company,
    face: h.face,
    firmId: h.firmId,
  );

  /// The parts of [text] that [query] is found in, as start and end:
  /// what is lit up in a row. Letters are compared in small, and spaces
  /// and dashes are passed over on both sides, so "5712 00" is found in
  /// "138 5712 0046" and "liwei" in "Li Wei". Where the whole of what
  /// was typed is not there, each word of it is looked for, unless it
  /// is a number.
  static List<(int, int)> marks(String text, String query) {
    final units = text.codeUnits;
    // Each letter that counts, in small, and where it stands.
    final letters = <int>[], at = <int>[];
    for (var i = 0; i < units.length; i++) {
      final c = String.fromCharCode(units[i]);
      if (_gaps.hasMatch(c)) continue;
      final small = c.toLowerCase();
      letters.add(small.length == 1 ? small.codeUnitAt(0) : units[i]);
      at.add(i);
    }
    List<int> fold(String word) => [
      for (final u in word.codeUnits)
        if (!_gaps.hasMatch(String.fromCharCode(u)))
          String.fromCharCode(u).toLowerCase().length == 1
              ? String.fromCharCode(u).toLowerCase().codeUnitAt(0)
              : u,
    ];

    (int, int)? find(List<int> word) {
      if (word.isEmpty || word.length > letters.length) return null;
      for (var i = 0; i + word.length <= letters.length; i++) {
        var same = true;
        for (var k = 0; k < word.length && same; k++) {
          same = letters[i + k] == word[k];
        }
        if (same) return (at[i], at[i + word.length - 1] + 1);
      }
      return null;
    }

    final whole = find(fold(query));
    if (whole != null) return [whole];
    // A number is one thing: half of it somewhere else is not it.
    if (LoanForms.digits(query) != null) return const [];
    final found = [
      for (final word in query.trim().split(RegExp(r'\s+'))) ?find(fold(word)),
    ]..sort((a, b) => a.$1 - b.$1);
    // Two that run into each other are one.
    final out = <(int, int)>[];
    for (final range in found) {
      if (out.isNotEmpty && range.$1 <= out.last.$2) {
        final last = out.removeLast();
        out.add((last.$1, range.$2 > last.$2 ? range.$2 : last.$2));
      } else {
        out.add(range);
      }
    }
    return out;
  }
}
