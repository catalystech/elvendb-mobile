// What the demo's long lists share: the switch that makes every page
// of a list fail to read, so what the lists say then can be seen, and
// the rest of the company's staff, made up by rule so the directory
// runs to pages. Nothing here is reachable in a normal build.
import 'package:elvendb/apps/hr/people_repo.dart';
import 'package:elvendb/dev/demo.dart';
import 'package:elvendb/ui/paged.dart';

class DemoLists {
  DemoLists._();

  /// Every read of a paged list fails while this is on. Switched from Me.
  static bool failing = false;

  static void setFailing(bool on) {
    failing = on;
    Demo.flips.value++;
  }

  /// A read as the demo's server answers it: after a moment, and not
  /// at all while the lists are switched to fail.
  static Future<void> reach([int ms = 260]) async {
    await Future<void>.delayed(Duration(milliseconds: Demo.slow ? 1500 : ms));
    if (failing) throw StateError('The demo is set to fail its lists');
  }

  static const _family = '王李张刘陈杨黄赵吴周徐孙马朱胡郭何高林罗郑梁谢宋唐许韩冯邓曹彭曾肖田董袁潘于蒋蔡余杜叶程苏魏吕丁任沈';
  static const _given = [
    '伟',
    '芳',
    '娜',
    '静',
    '丽',
    '强',
    '磊',
    '军',
    '勇',
    '艳',
    '杰',
    '娟',
    '涛',
    '明',
    '超',
    '霞',
    '平',
    '刚',
    '建华',
    '志强',
    '海燕',
    '雪梅',
    '晓东',
    '丽娟',
    '国强',
    '红梅',
    '俊杰',
    '子涵',
    '欣怡',
    '浩然',
    '雨桐',
    '思远',
    '宇航',
    '嘉怡',
    '佳琪',
    '明轩',
  ];
  static const _first = [
    'Anna',
    'David',
    'Elena',
    'Hugo',
    'Ingrid',
    'Javier',
    'Leila',
    'Noah',
    'Sara',
    'Tom',
    'Priya',
    'Omar',
  ];
  static const _last = [
    'Keller',
    'Okoro',
    'Petrova',
    'Martin',
    'Olsen',
    'Morales',
    'Rahimi',
    'Fischer',
    'Lindgren',
    'Whitaker',
    'Nair',
    'Haddad',
  ];
  static const _work = {
    'Operations': [
      'Warehouse Clerk',
      'Dispatcher',
      'Shift Lead',
      'Operations Assistant',
    ],
    'Sales': ['Account Manager', 'Sales Assistant', 'Regional Sales'],
    'Purchasing': ['Buyer', 'Sourcing Specialist'],
    'Finance': ['Accountant', 'Cashier', 'Finance Assistant'],
    'People': ['Recruiter', 'HR Assistant'],
    'Logistics': ['Driver', 'Customs Clerk', 'Logistics Coordinator'],
  };

  /// How many people the demo's company employs, the seven written out
  /// in demo.dart among them.
  static const headcount = 178;

  /// Everyone but the seven written out: the same people on every run,
  /// numbered on from them (e8, e9 and so on). They are in the
  /// directory only; who is in today is told of the seven.
  static final staff = () {
    var x = 5510;
    int pick(int of) {
      x = (x * 1103515245 + 12345) & 0x7fffffff;
      return (x >> 8) % of;
    }

    final departments = _work.keys.toList();
    // Nobody shares a name with a colleague, so a search for one finds
    // one.
    final taken = {'张伟', for (final p in Demo.people().everyone) p.name};
    String name() {
      while (true) {
        final made = pick(100) < 12
            ? '${_first[pick(_first.length)]} ${_last[pick(_last.length)]}'
            : '${_family[pick(_family.length)]}'
                  '${_given[pick(_given.length)]}';
        if (taken.add(made)) return made;
      }
    }

    return [
      for (var n = 8; n <= headcount; n++)
        () {
          final department = departments[pick(departments.length)];
          final roles = _work[department]!;
          final made = name();
          return Person(
            id: 'e$n',
            // One of them is the namesake of a borrower, so a search
            // for that name has two kinds of person to tell apart.
            name: n == 8 ? '张伟' : made,
            role: roles[pick(roles.length)],
            department: department,
            email: 'lt${(100 + n).toString().padLeft(4, '0')}@lanting.cn',
            mobile: pick(3) == 0
                ? ''
                : '13${pick(10)} ${1000 + pick(9000)} ${1000 + pick(9000)}',
          );
        }(),
    ];
  }();

  /// One page of the directory, by name, as the server would give it;
  /// [search] narrows it to the names that contain it.
  static Future<PageOf<Person>> directory(PageAsk ask) async {
    await reach();
    final q = ask.search.toLowerCase();
    final all = [
      for (final p in [...Demo.people().everyone, ...staff])
        if (q.isEmpty || p.name.toLowerCase().contains(q)) p,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return PageOf(
      all.skip(ask.offset).take(ask.size).toList(),
      total: all.length,
    );
  }
}
