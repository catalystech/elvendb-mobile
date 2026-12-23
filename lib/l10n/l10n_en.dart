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

  @override
  String get statusTodo => 'To do';

  @override
  String get statusInProgress => 'In progress';

  @override
  String get statusReview => 'Review';

  @override
  String get statusDone => 'Done';

  @override
  String dueOn(String date) {
    return 'due $date';
  }

  @override
  String stepsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count steps done',
      one: '1 step done',
    );
    return '$_temp0';
  }

  @override
  String get next => 'Next';

  @override
  String get startTimer => 'Start timer';

  @override
  String get stop => 'Stop';

  @override
  String get timerRunning => 'Timer running';

  @override
  String loggedSoFar(String hours) {
    return '$hours logged';
  }

  @override
  String get noTimeLogged => 'No time logged yet';

  @override
  String timeLogged(String time) {
    return 'Logged $time';
  }

  @override
  String get timerElsewhere => 'The timer is running on another task';

  @override
  String get addComment => 'Add a comment';

  @override
  String get send => 'Send';

  @override
  String get back => 'Back';

  @override
  String get close => 'Close';

  @override
  String get changeStatus => 'Change status';

  @override
  String get readOnlyTask => 'Your role can view this task but not change it.';

  @override
  String get timeOff => 'Time off';

  @override
  String get requestLeave => 'Request leave';

  @override
  String get leaveSentence1 => 'I\'d like';

  @override
  String get leaveSentence2 => 'of';

  @override
  String get leaveSentence3 => 'starting';

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get halfDay => 'half a day';

  @override
  String daysText(String days) {
    return '$days days';
  }

  @override
  String get other => 'Other';

  @override
  String get lastDay => 'Last day';

  @override
  String backOn(String date) {
    return 'Back on $date.';
  }

  @override
  String leftAfter(String left, String total) {
    return '$left of $total days left after this';
  }

  @override
  String overAllowance(String left) {
    return 'This is more than the $left days you have left.';
  }

  @override
  String used(String n) {
    return 'Used $n';
  }

  @override
  String thisRequest(String n) {
    return 'This request $n';
  }

  @override
  String leftN(String n) {
    return 'Left $n';
  }

  @override
  String get noteOptional => 'Add a note';

  @override
  String get sendRequest => 'Send request';

  @override
  String get requestSent => 'Request sent';

  @override
  String get notLinkedMsg =>
      'Your account isn\'t linked to an employee yet. Ask your workspace admin to link it in ElvenDB on the desktop.';

  @override
  String get noLeaveTypes => 'No leave types are set up yet.';

  @override
  String get newThing => 'New';

  @override
  String get chooseLeaveType => 'Leave type';

  @override
  String get account => 'Account';

  @override
  String get app => 'App';

  @override
  String get general => 'General';

  @override
  String get darkMode => 'Dark mode';

  @override
  String get aboutElven => 'About ElvenDB';

  @override
  String appsInstalledCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apps installed',
      one: '1 app installed',
      zero: 'No apps installed',
    );
    return '$_temp0';
  }

  @override
  String get member => 'Member';
}
