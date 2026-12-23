// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class SZh extends S {
  SZh([String locale = 'zh']) : super(locale);

  @override
  String get signInTitle => '登录\n您的工作区';

  @override
  String get email => '邮箱';

  @override
  String get password => '密码';

  @override
  String get signIn => '登录';

  @override
  String get wrongCredentials => '邮箱或密码不正确。';

  @override
  String signInFailed(String reason) {
    return '无法登录。$reason';
  }

  @override
  String get enterEmailAndPassword => '请输入邮箱和密码。';

  @override
  String get home => '首页';

  @override
  String get apps => '应用';

  @override
  String get me => '我';

  @override
  String thingsNeedYou(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件事\n等您处理',
    );
    return '$_temp0';
  }

  @override
  String get allClear => '全部处理完毕';

  @override
  String get allClearSub => '没有等您处理的事项。';

  @override
  String get dueToday => '今日到期';

  @override
  String get overdue => '已逾期';

  @override
  String get leaveRequest => '请假申请';

  @override
  String asksForDaysOff(String name, num days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$name申请\n请假 $days 天',
    );
    return '$_temp0';
  }

  @override
  String asksForTimeOff(String name, String days) {
    return '$name申请\n请假 $days 天';
  }

  @override
  String get decline => '拒绝';

  @override
  String get approve => '批准';

  @override
  String positionOf(int index, int count) {
    return '$index / $count';
  }

  @override
  String get leaveApproved => '已批准';

  @override
  String get leaveDeclined => '已拒绝';

  @override
  String get ownLeaveMsg => '不能审批自己的申请。';

  @override
  String leaveOverBalance(String asked, String left) {
    return '本次申请 $asked 天，今年仅剩 $left 天。仍要批准吗？';
  }

  @override
  String get cancel => '取消';

  @override
  String get errorMsg => '出了点问题，请重试。';

  @override
  String get couldNotLoad => '加载失败，下拉重试。';

  @override
  String get noAppsInstalled => '此工作区尚未安装应用。';

  @override
  String get installedApps => '此工作区已安装';

  @override
  String get language => '语言';

  @override
  String get appearance => '外观';

  @override
  String get light => '浅色';

  @override
  String get dark => '深色';

  @override
  String get system => '跟随系统';

  @override
  String get signOut => '退出登录';

  @override
  String get about => '关于';

  @override
  String get workspace => '工作区';

  @override
  String get admin => '管理员';

  @override
  String version(String v) {
    return '版本 $v';
  }
}
