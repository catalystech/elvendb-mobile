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

  @override
  String get work => 'Work';

  @override
  String get people => 'People';

  @override
  String openCount(int n) {
    return '$n open';
  }

  @override
  String overdueCount(int n) {
    return '$n overdue';
  }

  @override
  String get projects => 'Projects';

  @override
  String get myTasks => 'My tasks';

  @override
  String get today => 'Today';

  @override
  String get thisWeek => 'This week';

  @override
  String get later => 'Later';

  @override
  String get nothingAssigned => 'Nothing is assigned to you.';

  @override
  String get pmNotLinked =>
      'An admin needs to link you to an employee before your tasks show here.';

  @override
  String get moveTo => 'Move to';

  @override
  String get nothingHere => 'Nothing here';

  @override
  String pctDone(int n) {
    return '$n% done';
  }

  @override
  String get myDay => 'My day';

  @override
  String get notClockedIn => 'Not clocked in';

  @override
  String inSince(String time) {
    return 'In since $time';
  }

  @override
  String get clockIn => 'Clock in';

  @override
  String get clockOut => 'Clock out';

  @override
  String get doneForToday => 'Done for today';

  @override
  String get awayToday => 'Away today';

  @override
  String untilDay(String day) {
    return 'until $day';
  }

  @override
  String get everyoneIn => 'Everyone is in today.';

  @override
  String get directory => 'Directory';

  @override
  String get searchPeople => 'Search people';

  @override
  String get copied => 'Copied';

  @override
  String get notifications => 'Notifications';

  @override
  String get nothingNew => 'Nothing new.';

  @override
  String isOverdue(String task) {
    return '$task is overdue';
  }

  @override
  String isDueToday(String task) {
    return '$task is due today';
  }

  @override
  String clockedIn(String time) {
    return 'Clocked in at $time';
  }

  @override
  String clockedOut(String time) {
    return 'Clocked out at $time';
  }

  @override
  String get away => 'Away';

  @override
  String get comments => 'Comments';

  @override
  String get leave => 'Leave';

  @override
  String asksForLeave(String name, String days) {
    return '$name asks for $days days off';
  }

  @override
  String get daysLeftLabel => 'Days left';

  @override
  String goodMorning(String name) {
    return 'Good morning, $name';
  }

  @override
  String goodAfternoon(String name) {
    return 'Good afternoon, $name';
  }

  @override
  String goodEvening(String name) {
    return 'Good evening, $name';
  }

  @override
  String get inToday => 'In today';

  @override
  String youAreIn(String time) {
    return 'You\'re in since $time';
  }

  @override
  String get youAreNotIn => 'You haven\'t clocked in';

  @override
  String youLeft(String time) {
    return 'You clocked out at $time';
  }

  @override
  String legendIn(int n) {
    return 'In $n';
  }

  @override
  String legendAway(int n) {
    return 'Away $n';
  }

  @override
  String legendOut(int n) {
    return 'Not in yet $n';
  }

  @override
  String get openTasks => 'Open\ntasks';

  @override
  String get leaveDaysLeft => 'Days of\nleave left';

  @override
  String get needsYou => 'Needs you';

  @override
  String get leaveBalance => 'Leave left this year';

  @override
  String ofTotal(String n) {
    return 'of $n';
  }

  @override
  String peopleIn(int n, int total) {
    return '$n of $total in';
  }

  @override
  String awayCount(int n) {
    return '$n away';
  }

  @override
  String get hUnit => 'h';

  @override
  String get mUnit => 'm';

  @override
  String get workedToday => 'Worked today';

  @override
  String get openTasksLabel => 'Open tasks';

  @override
  String get leaveLeftLabel => 'Days of leave left';
}
