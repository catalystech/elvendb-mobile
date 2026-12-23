// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class SEn extends S {
  SEn([String locale = 'en']) : super(locale);

  @override
  String get signInTitle => 'Sign in to\nyour workspace';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get signIn => 'Sign in';

  @override
  String get wrongCredentials => 'That email or password isn\'t right.';

  @override
  String signInFailed(String reason) {
    return 'Couldn\'t sign in. $reason';
  }

  @override
  String get enterEmailAndPassword => 'Enter your email and password.';

  @override
  String get home => 'Home';

  @override
  String get apps => 'Apps';

  @override
  String get me => 'Me';

  @override
  String thingsNeedYou(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things\nneed you',
      one: '1 thing\nneeds you',
    );
    return '$_temp0';
  }

  @override
  String get allClear => 'All clear';

  @override
  String get allClearSub => 'Nothing is waiting on you.';

  @override
  String get dueToday => 'Due today';

  @override
  String get overdue => 'Overdue';

  @override
  String get leaveRequest => 'Leave request';

  @override
  String asksForDaysOff(String name, num days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$name asks for\n$days days off',
      one: '$name asks for\n1 day off',
    );
    return '$_temp0';
  }

  @override
  String asksForTimeOff(String name, String days) {
    return '$name asks for\n$days days off';
  }

  @override
  String get decline => 'Decline';

  @override
  String get approve => 'Approve';

  @override
  String positionOf(int index, int count) {
    return '$index of $count';
  }

  @override
  String get leaveApproved => 'Approved';

  @override
  String get leaveDeclined => 'Declined';

  @override
  String get ownLeaveMsg => 'You can\'t decide your own request.';

  @override
  String leaveOverBalance(String asked, String left) {
    return 'This asks for $asked days and only $left are left this year. Approve anyway?';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get errorMsg => 'Something went wrong. Try again.';

  @override
  String get couldNotLoad => 'Couldn\'t load this. Pull down to try again.';

  @override
  String get noAppsInstalled => 'No apps are installed in this workspace yet.';

  @override
  String get installedApps => 'Installed in this workspace';

  @override
  String get language => 'Language';

  @override
  String get appearance => 'Appearance';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get system => 'System';

  @override
  String get signOut => 'Sign out';

  @override
  String get about => 'About';

  @override
  String get workspace => 'Workspace';

  @override
  String get admin => 'Admin';

  @override
  String version(String v) {
    return 'Version $v';
  }
}
