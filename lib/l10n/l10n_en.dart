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
  String asksForLeave(String name, String days, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name asks for $days days off',
      one: '$name asks for $days day off',
    );
    return '$_temp0';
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

  @override
  String get tables => 'Tables';

  @override
  String get files => 'Files';

  @override
  String tablesCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n tables',
      one: '1 table',
    );
    return '$_temp0';
  }

  @override
  String recordsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n records',
      one: '1 record',
    );
    return '$_temp0';
  }

  @override
  String fieldsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n fields',
      one: '1 field',
    );
    return '$_temp0';
  }

  @override
  String itemsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get searchTables => 'Search tables';

  @override
  String searchIn(String name) {
    return 'Search $name';
  }

  @override
  String get noTables => 'No tables yet';

  @override
  String get noTablesSub => 'Tables are created in the desktop app.';

  @override
  String get noAccess => 'Nothing to show yet';

  @override
  String get noAccessSub =>
      'Ask your workspace admin to give your role access to tables.';

  @override
  String get permsFailed =>
      'Your permissions could not be loaded. Pull down to try again.';

  @override
  String get noRecords => 'No records yet';

  @override
  String get noMatches => 'Nothing matches';

  @override
  String get sortBy => 'Sort by';

  @override
  String get newestFirst => 'Newest first';

  @override
  String get oldestFirst => 'Oldest first';

  @override
  String get recentlyUpdated => 'Recently updated';

  @override
  String ascendingBy(String name) {
    return '$name, low to high';
  }

  @override
  String descendingBy(String name) {
    return '$name, high to low';
  }

  @override
  String get newRecord => 'New record';

  @override
  String newIn(String name) {
    return 'New in $name';
  }

  @override
  String get edit => 'Edit';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get deleteRecord => 'Delete record';

  @override
  String get deleteRecordAsk => 'Delete this record? This cannot be undone.';

  @override
  String get saved => 'Saved';

  @override
  String get deleted => 'Deleted';

  @override
  String get couldNotSave =>
      'Could not save. Check your connection and your permissions.';

  @override
  String get couldNotDelete => 'Could not delete';

  @override
  String fieldNeeded(String name) {
    return '$name is needed';
  }

  @override
  String fieldNotNumber(String name) {
    return '$name must be a number';
  }

  @override
  String fieldRange(String name, String min, String max) {
    return '$name must be between $min and $max';
  }

  @override
  String get createdOn => 'Created';

  @override
  String get updatedOn => 'Updated';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get notSet => 'Not set';

  @override
  String get editOnDesktop => 'Edit on desktop';

  @override
  String get choose => 'Choose';

  @override
  String get chooseRecord => 'Choose a record';

  @override
  String get clear => 'Clear';

  @override
  String get done => 'Done';

  @override
  String get date => 'Date';

  @override
  String get time => 'Time';

  @override
  String get addFile => 'Add file';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get photoLibrary => 'Photo library';

  @override
  String get chooseFile => 'Choose a file';

  @override
  String get upload => 'Upload';

  @override
  String uploading(String name) {
    return 'Uploading $name';
  }

  @override
  String get uploadFailed => 'Upload failed';

  @override
  String get uploaded => 'Uploaded';

  @override
  String get folders => 'Folders';

  @override
  String get emptyFolder => 'This folder is empty';

  @override
  String get searchFolder => 'Search this folder';

  @override
  String get rename => 'Rename';

  @override
  String get open => 'Open';

  @override
  String get openElsewhere => 'Open in another app';

  @override
  String get deleteFile => 'Delete file';

  @override
  String deleteFileAsk(String name) {
    return 'Delete “$name”? This cannot be undone.';
  }

  @override
  String get couldNotRename => 'Could not rename';

  @override
  String get couldNotOpen => 'Could not open this file';

  @override
  String get fileGone => 'File not found';

  @override
  String usedOf(String used, String total) {
    return '$used of $total used';
  }

  @override
  String usedOnly(String used) {
    return '$used used';
  }

  @override
  String get allTables => 'All tables';

  @override
  String get recentFiles => 'Recent files';

  @override
  String get lockedField => 'You can\'t change this field';

  @override
  String get accessDenied => 'You don\'t have access to this';

  @override
  String get name => 'Name';

  @override
  String get details => 'Details';

  @override
  String get noPreview => 'No preview for this kind of file';

  @override
  String get topLevel => 'All files';

  @override
  String get recordsLabel => 'Records';

  @override
  String get filesLabel => 'Files';

  @override
  String get storageLabel => 'Storage';

  @override
  String get yourData => 'Your workspace';

  @override
  String get searchRecords => 'Search records';

  @override
  String selected(int n) {
    return '$n selected';
  }

  @override
  String get discardTitle => 'Discard changes?';

  @override
  String get discardAsk => 'What you changed here has not been saved.';

  @override
  String get discard => 'Discard';

  @override
  String needsDesktop(String name) {
    return '$name can only be filled in on the desktop, so this record has to be added there.';
  }

  @override
  String get tooLarge => 'This file is too large to open on the phone';

  @override
  String get fetching => 'Getting the file…';

  @override
  String get tapToRetry => 'Could not load more. Tap to try again.';

  @override
  String get remoteWork => 'Remote work';

  @override
  String get remoteWorkSub => 'Ask to check in away from your work site';

  @override
  String asksForRemote(String name, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$name asks to work remotely for $_temp0';
  }

  @override
  String fenceOutside(String distance, String site) {
    return 'You\'re $distance from $site';
  }

  @override
  String fenceOutsideSub(int radius) {
    return 'Check in once you are within $radius m of it.';
  }

  @override
  String get fenceRough => 'Your position isn\'t precise enough';

  @override
  String get fenceRoughSub =>
      'Move somewhere with a clearer signal, or turn on precise location, and try again.';

  @override
  String get fenceNoSites => 'Check-in isn\'t set up yet';

  @override
  String get fenceNoSitesSub => 'Ask HR to add a work site with a location.';

  @override
  String get locOff => 'Location is turned off';

  @override
  String get locOffSub =>
      'Turn on location so ElvenDB can tell you are at your work site.';

  @override
  String get locDenied => 'ElvenDB can\'t see where you are';

  @override
  String get locDeniedSub =>
      'Allow location for ElvenDB to check in at your work site. It is read only when you check in or out.';

  @override
  String get locMocked => 'A mock location is in use';

  @override
  String get locMockedSub =>
      'Turn off mock locations on this phone, then try again.';

  @override
  String get locTimeout => 'Couldn\'t find your position';

  @override
  String get locTimeoutSub =>
      'Try again somewhere with a clearer view of the sky.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get openSettings => 'Open settings';

  @override
  String get askRemote => 'Ask to work remotely';

  @override
  String get remoteIntro =>
      'Ask to check in away from your work site on these days. Someone who approves leave decides.';

  @override
  String get fromDay => 'From';

  @override
  String get toDay => 'To';

  @override
  String get reasonOptional => 'Reason (optional)';

  @override
  String get yourRequests => 'Your requests';

  @override
  String get noRequests => 'No requests yet';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusApproved => 'Approved';

  @override
  String get statusRejected => 'Declined';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get cancelRequest => 'Cancel request';

  @override
  String get locating => 'Finding where you are…';

  @override
  String get locImpreciseSub =>
      'ElvenDB is only allowed your approximate location. Turn on precise location for it in settings, then try again.';

  @override
  String get upNext => 'Up next';

  @override
  String get seeAll => 'See all';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get money => 'Money';

  @override
  String get finMine => 'Mine';

  @override
  String get finEveryone => 'Everyone';

  @override
  String get finCollectedToday => 'Collected today';

  @override
  String get finCollected => 'collected';

  @override
  String get finCollectionRate => 'Collection rate';

  @override
  String get finLoansDueLabel => 'Loans due';

  @override
  String get finLateLoans => 'Late loans';

  @override
  String get finHighRisk => 'High risk';

  @override
  String get finDefaulted => 'Defaulted';

  @override
  String get finDelinquent => 'Delinquent';

  @override
  String finDaysRange(int a, int b) {
    return '$a–$b days';
  }

  @override
  String finDaysOver(int n) {
    return '$n+ days';
  }

  @override
  String get finWaiting => 'Waiting';

  @override
  String get finToDisburse => 'To disburse';

  @override
  String get finPendingApproval => 'To approve';

  @override
  String get finVaults => 'Balances';

  @override
  String get finOutstanding => 'Outstanding';

  @override
  String finActiveLoans(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n active loans',
      one: '1 active loan',
      zero: 'No active loans',
    );
    return '$_temp0';
  }

  @override
  String get finActiveLoansLabel => 'Active loans';

  @override
  String get finLoans => 'Loans';

  @override
  String get finNoneDue => 'No loans due today';

  @override
  String get finNoneOverdue => 'No overdue loans';

  @override
  String get finNoneHighRisk => 'No high-risk loans';

  @override
  String get finNoneDefaulted => 'No defaulted loans';

  @override
  String get finNoneDelinquent => 'No delinquent accounts';

  @override
  String get finNoneApproved => 'Nothing is waiting to be disbursed';

  @override
  String get finNonePending => 'Nothing is waiting for approval';

  @override
  String finDueOn(String date) {
    return 'Due $date';
  }

  @override
  String finDaysOverdue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days late',
      one: '1 day late',
      zero: 'Late',
    );
    return '$_temp0';
  }

  @override
  String finApprovedOn(String date) {
    return 'Approved $date';
  }

  @override
  String finSubmittedOn(String date) {
    return 'Submitted $date';
  }

  @override
  String get finStatusIncomplete => 'Incomplete';

  @override
  String get finStatusOngoing => 'Ongoing';

  @override
  String get finStatusCleared => 'Cleared';

  @override
  String get finStatusTerminated => 'Terminated';

  @override
  String get finStatusRejected => 'Rejected';

  @override
  String get finStatusArchived => 'Archived';

  @override
  String get finCurrentBalance => 'Current balance';

  @override
  String finPaidOf(String paid, String total) {
    return '$paid paid of $total';
  }

  @override
  String get finTerms => 'Terms';

  @override
  String get finPrincipal => 'Principal';

  @override
  String get finAnnualRate => 'Annual rate';

  @override
  String get finCompound => 'compound';

  @override
  String get finTerm => 'Term';

  @override
  String get finInstallments => 'Installments';

  @override
  String get finInstallment => 'Installment';

  @override
  String get finInterest => 'Interest';

  @override
  String get finTotal => 'Total to repay';

  @override
  String finWeeks(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String finMonths(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String finQuarters(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n quarters',
      one: '1 quarter',
    );
    return '$_temp0';
  }

  @override
  String finYears(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n years',
      one: '1 year',
    );
    return '$_temp0';
  }

  @override
  String get finWeekly => 'weekly';

  @override
  String get finMonthly => 'monthly';

  @override
  String get finQuarterly => 'quarterly';

  @override
  String get finYearly => 'yearly';

  @override
  String get finFees => 'Fees';

  @override
  String get finProcessingFee => 'Processing fee';

  @override
  String get finInsuranceFee => 'Insurance fee';

  @override
  String get finPaid => 'Paid';

  @override
  String get finNotPaid => 'Not paid';

  @override
  String get finOfficer => 'Loan officer';

  @override
  String get finVault => 'Vault';

  @override
  String get finIssued => 'Issued';

  @override
  String get finNextDue => 'Next due';

  @override
  String get finSchedule => 'Schedule';

  @override
  String finPaidOn(String date) {
    return 'Paid $date';
  }

  @override
  String finPaidSoFar(String amount) {
    return '$amount paid';
  }

  @override
  String get finNoSchedule => 'The schedule appears once the loan is paid out.';

  @override
  String get finScheduleFailed => 'Couldn\'t load the schedule';

  @override
  String get finBalance => 'Balance';

  @override
  String get finThisMonth => 'This month';

  @override
  String get finRevenue => 'Revenue';

  @override
  String get finSpend => 'Expenditure';

  @override
  String get finCashFlow => 'Cash flow';

  @override
  String get finLast12 => 'Last 12 months';

  @override
  String get finFlowFailed => 'Couldn\'t load the cash flow';

  @override
  String get finDueFromLoans => 'Due from loans today';

  @override
  String finRepayDue(String name) {
    return '$name has a repayment due today';
  }

  @override
  String finLoanOverdue(String name) {
    return '$name is behind on a loan';
  }

  @override
  String get finCopyNumber => 'Copy number';

  @override
  String get finNoVaults => 'No vaults yet';

  @override
  String finDueTodayAmount(String amount) {
    return '$amount due today';
  }

  @override
  String get finRepaid => 'Paid';

  @override
  String get finDueSince => 'Due since';

  @override
  String get finRecordPayment => 'Record payment';

  @override
  String finInstallmentOf(int n, int count) {
    return 'Installment $n of $count';
  }

  @override
  String finInstallmentNo(int n) {
    return 'Installment $n';
  }

  @override
  String get finAmount => 'Amount';

  @override
  String get finPartial => 'Partial payment';

  @override
  String get finPartialSub => 'Take less than is due on this installment';

  @override
  String get finPayDate => 'Payment date';

  @override
  String finLeftOnInstallment(String amount) {
    return '$amount left on this installment';
  }

  @override
  String finOwedOnLoan(String amount) {
    return '$amount still owed on the loan';
  }

  @override
  String get finPayNoFund =>
      'This loan has no vault to pay into. Choose one on the desktop first.';

  @override
  String get finPayNoAmount => 'Enter the amount received.';

  @override
  String get finPayNotPositive => 'The amount must be more than zero.';

  @override
  String finPayOver(String amount) {
    return 'That is more than the $amount still owed on this loan.';
  }

  @override
  String get finPayFuture => 'The payment date can\'t be in the future.';

  @override
  String get finPayUnknownOwed =>
      'What is still owed on this loan can\'t be read here. Record the payment on the desktop.';

  @override
  String get finNoOutstanding => 'No outstanding installments';

  @override
  String get finContinue => 'Continue';

  @override
  String get finPayConfirmTitle => 'Record this payment?';

  @override
  String finPayConfirm(String name, String date) {
    return 'Received from $name on $date.';
  }

  @override
  String finPayConfirmToday(String name, String date) {
    return 'Received from $name today, $date.';
  }

  @override
  String finPayConfirmNote(int n, String vault) {
    return 'It goes to installment $n, into $vault. It can\'t be undone from the phone.';
  }

  @override
  String finPayConfirmNoteBare(int n) {
    return 'It goes to installment $n. It can\'t be undone from the phone.';
  }

  @override
  String get finPayRecorded => 'Payment recorded';

  @override
  String get finPayUnknownTitle => 'This payment may not have gone through';

  @override
  String get finPayUnknown =>
      'No answer came back, so it may or may not have been recorded. Check the loan\'s balance and schedule before trying again.';

  @override
  String get finPayRefusedTitle => 'The server refused this payment';

  @override
  String get finPayRefused => 'It gave no reason.';

  @override
  String get finCheckLoanFirst => 'Check the loan before trying again.';

  @override
  String get finPayMovedTitle => 'This loan has changed';

  @override
  String get finPayMoved =>
      'Someone has acted on it since you opened it, so nothing was sent. Look at it again before recording a payment.';

  @override
  String get finPayUnsentTitle => 'Nothing was sent';

  @override
  String get finPayUnsent =>
      'The loan couldn\'t be checked just now, so the payment was not sent. Try again in a moment.';

  @override
  String get finCheckLoan => 'Check the loan';

  @override
  String get finApproveTitle => 'Approve this loan?';

  @override
  String get finApproveNote =>
      'Once approved it waits to be paid out, which is done on the desktop.';

  @override
  String get finApproved => 'Loan approved';

  @override
  String get finApproveMoved => 'This loan is no longer pending.';

  @override
  String get finApproveDenied => 'You can\'t approve this loan.';

  @override
  String get finApproveFailed =>
      'Couldn\'t approve the loan. Check it before trying again.';

  @override
  String get finLoanToApprove => 'Loan to approve';

  @override
  String finAsksApproval(String name) {
    return '$name\'s loan is waiting for approval';
  }

  @override
  String finPayOverInstallment(String amount) {
    return 'That is more than the $amount left on this installment. Record the rest separately.';
  }

  @override
  String get finPayUnableTitle => 'This payment can\'t be recorded here';

  @override
  String get finPayUnable =>
      'Who is paying couldn\'t be read from the loan\'s account, so nothing was sent. Record the payment on the desktop.';
}
