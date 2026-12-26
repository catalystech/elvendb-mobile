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
  String get storage => 'Storage';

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
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String nString = nNumberFormat.format(n);

    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$nString active loans',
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
  String finSeeAllVaults(int n) {
    return 'See all $n';
  }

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
  String get finPayNoFund => 'This loan has no vault to pay into yet.';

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
      'Once approved it waits to be paid out: its vault is chosen, its fees are taken, then it is disbursed.';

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

  @override
  String get elvenAi => 'ElvenAI';

  @override
  String get aiAsk => 'Ask anything';

  @override
  String get aiNewChat => 'New chat';

  @override
  String get aiNoChats => 'Nothing asked yet';

  @override
  String get aiNoChatsSub => 'What you ask is kept here, on this phone only.';

  @override
  String aiKeptHere(int count) {
    return 'Kept on this phone only. The $count most recent are held.';
  }

  @override
  String get aiSearch => 'Search conversations';

  @override
  String get aiYesterday => 'Yesterday';

  @override
  String get aiLastWeek => 'Last 7 days';

  @override
  String get aiEarlier => 'Earlier';

  @override
  String get aiRenameTitle => 'Name this conversation';

  @override
  String get aiDeleteTitle => 'Delete this conversation?';

  @override
  String get aiDeleteAsk =>
      'It is removed from this phone and cannot be brought back.';

  @override
  String aiUsageFree(int used, int total) {
    return '$used of $total free questions asked this month';
  }

  @override
  String get aiUsageOver => 'This month\'s free questions are used up';

  @override
  String get aiSuggestion1 => 'Summarise what changed in my data this week';

  @override
  String get aiSuggestion2 => 'Which records need attention today?';

  @override
  String get aiSuggestion3 => 'Show the top 10 records by amount';

  @override
  String get aiSuggestion4 => 'Explain how my tables are linked';

  @override
  String get aiDisclaimer =>
      'ElvenAI isn\'t human. It can make mistakes, so double-check it.';

  @override
  String get aiStopped => 'You stopped this response';

  @override
  String get aiFailed =>
      'Sorry, I am not able to provide a response at the moment.';

  @override
  String get aiFaultAuth =>
      'ElvenAI didn\'t accept your sign-in. Sign out and in again.';

  @override
  String get aiFaultNetwork =>
      'The connection was lost. Check your network and try again.';

  @override
  String get aiFaultGone => 'This answer is no longer kept. Ask again.';

  @override
  String get aiFaultUsage => 'Usage fees are owed. Top up to continue.';

  @override
  String get aiThinking => 'Thinking…';

  @override
  String get aiReconnecting => 'Reconnecting…';

  @override
  String get aiCompacting =>
      'Compacting our conversation so we can keep chatting…';

  @override
  String get aiCompacted => 'Memory snapshot ready. Resuming conversation…';

  @override
  String get aiWriting => 'Writing the reply…';

  @override
  String aiPlanProgress(int done, int total) {
    return '$done of $total steps';
  }

  @override
  String aiActions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count actions',
      one: '1 action',
    );
    return '$_temp0';
  }

  @override
  String aiStepSearching(String table) {
    return 'Searching $table…';
  }

  @override
  String aiStepSearched(String table) {
    return 'Searched $table';
  }

  @override
  String aiStepCounting(String table) {
    return 'Counting $table…';
  }

  @override
  String aiStepCounted(String table) {
    return 'Counted $table';
  }

  @override
  String aiStepExploring(String table) {
    return 'Following links from $table…';
  }

  @override
  String aiStepExplored(String table) {
    return 'Followed links from $table';
  }

  @override
  String get aiStepOpening => 'Opening a file…';

  @override
  String aiStepOpened(String name) {
    return 'Opened $name';
  }

  @override
  String aiStepMakingPdf(String name) {
    return 'Making the report $name…';
  }

  @override
  String aiStepMadePdf(String name) {
    return 'Made the report $name';
  }

  @override
  String aiStepMakingDeck(String name) {
    return 'Making the deck $name…';
  }

  @override
  String aiStepMadeDeck(String name) {
    return 'Made the deck $name';
  }

  @override
  String aiStepTotalling(String table) {
    return 'Working out totals in $table…';
  }

  @override
  String aiStepTotalled(String table) {
    return 'Worked out totals in $table';
  }

  @override
  String aiStepMakingSheet(String name) {
    return 'Making the spreadsheet $name…';
  }

  @override
  String aiStepMadeSheet(String name) {
    return 'Made the spreadsheet $name';
  }

  @override
  String aiStepDrafting(String table) {
    return 'Drafting an action for $table…';
  }

  @override
  String aiStepDrafted(String table) {
    return 'Drafted an action for $table';
  }

  @override
  String aiStepDesigning(String name) {
    return 'Designing $name…';
  }

  @override
  String aiStepDesigned(String name) {
    return 'Designed $name';
  }

  @override
  String aiStepRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records',
      one: '1 record',
    );
    return '$_temp0';
  }

  @override
  String aiStepPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String aiStepSlides(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slides',
      one: '1 slide',
    );
    return '$_temp0';
  }

  @override
  String get aiStepFailed => 'didn\'t work';

  @override
  String get aiProgress => 'Steps';

  @override
  String get aiPlan => 'Plan';

  @override
  String get aiDid => 'What it did';

  @override
  String get aiMade => 'Files it made';

  @override
  String get aiSources => 'Sources';

  @override
  String aiShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String get aiShowFewer => 'Show fewer';

  @override
  String aiChartNote(String title) {
    return 'A chart, $title, goes with this answer. Open ElvenDB on your computer to see it.';
  }

  @override
  String get aiChartNoteBare =>
      'A chart goes with this answer. Open ElvenDB on your computer to see it.';

  @override
  String get aiActionNote =>
      'Open ElvenDB on your computer to approve this. Nothing is sent or changed until you do.';

  @override
  String aiDesignNote(String name) {
    return 'ElvenAI designed $name. Open ElvenDB on your computer to create it.';
  }

  @override
  String get aiDesignNoteBare =>
      'ElvenAI drew up a design. Open ElvenDB on your computer to create it.';

  @override
  String get aiCopy => 'Copy';

  @override
  String get aiGood => 'Good answer';

  @override
  String get aiBad => 'Bad answer';

  @override
  String get aiSourceUnnamed => 'Unnamed record';

  @override
  String aiOwedAdmin(String amount) {
    return 'Your account has outstanding usage fees ($amount). Top up to continue using ElvenAI.';
  }

  @override
  String aiOwedMember(String amount) {
    return 'Your organization has outstanding usage fees ($amount). Contact your administrator to top up.';
  }

  @override
  String get aiNoBalanceAdmin =>
      'You\'ve used this month\'s free ElvenAI usage and your balance is empty. Top up to continue.';

  @override
  String get aiNoBalanceMember =>
      'Your organization\'s free ElvenAI usage for this month is used up and its balance is empty. Contact your administrator to top up.';

  @override
  String get aiSpendLimitAdmin =>
      'You\'ve reached your monthly token limit and spending limit. Your access will resume next billing cycle.';

  @override
  String get aiSpendLimitMember =>
      'You\'ve reached your monthly token limit and your organization\'s Extra Usage spending limit. Your access will resume next billing cycle.';

  @override
  String get aiLimitAdmin =>
      'You\'ve reached your monthly token limit. Enable Extra Usage in your settings to continue.';

  @override
  String get aiLimitMember =>
      'You\'ve reached your monthly token limit. Contact your administrator to enable Extra Usage.';

  @override
  String get aiBilledAdmin =>
      'You\'ve used up this month\'s free quota. Additional messages are now billed to your plan.';

  @override
  String get aiBilledMember =>
      'This month\'s free quota has been used up. Additional messages will be billed to your organization.';

  @override
  String get aiLinkFailed => 'Couldn\'t open the link';

  @override
  String get hrMyProfile => 'My profile';

  @override
  String get hrMyPayslips => 'My payslips';

  @override
  String get hrProfileSub => 'Details, leave and attendance';

  @override
  String get hrPayslipsSub => 'Your pay, month by month';

  @override
  String get hrAtWork => 'At work';

  @override
  String get hrPayslip => 'Payslip';

  @override
  String get hrPayslips => 'Payslips';

  @override
  String get hrNetPay => 'Net pay';

  @override
  String get hrLatestNet => 'Latest net pay';

  @override
  String get hrPayDay => 'Pay day';

  @override
  String get hrPaidOn => 'Paid on';

  @override
  String hrPaidDate(String date) {
    return 'Paid $date';
  }

  @override
  String hrPayDayOn(String date) {
    return 'Pay day $date';
  }

  @override
  String get hrNoPayslips => 'No payslips yet';

  @override
  String get hrNoPayslipsSub =>
      'They appear here once HR has approved a pay run.';

  @override
  String get hrPayNoAccess => 'Your payslips are kept by HR';

  @override
  String get hrPayNoAccessSub => 'Ask your administrator for access.';

  @override
  String get hrNotLinked => 'Not linked yet';

  @override
  String get hrHideAmounts => 'Hide amounts';

  @override
  String get hrShowAmounts => 'Show amounts';

  @override
  String get hrEarnings => 'Earnings';

  @override
  String get hrBasicPay => 'Basic pay';

  @override
  String get hrGross => 'Gross';

  @override
  String get hrGrossPay => 'Gross pay';

  @override
  String get hrDeductions => 'Deductions';

  @override
  String get hrTotalDeductions => 'Total deductions';

  @override
  String get hrEmployerPaid => 'Paid by your employer';

  @override
  String get hrEmployerTotal => 'Total';

  @override
  String get hrEmployerNote => 'Paid on top of your pay, not taken from it.';

  @override
  String hrTakeHome(int percent) {
    return '$percent% of gross comes home';
  }

  @override
  String get hrNotes => 'Notes';

  @override
  String get hrNewer => 'Newer';

  @override
  String get hrOlder => 'Older';

  @override
  String get hrStatusPaid => 'Paid';

  @override
  String get hrStatusDraft => 'Draft';

  @override
  String hrPayslipReady(String period) {
    return '$period payslip is ready';
  }

  @override
  String get hrFullTime => 'Full-time';

  @override
  String get hrPartTime => 'Part-time';

  @override
  String get hrContractor => 'Contractor';

  @override
  String get hrIntern => 'Intern';

  @override
  String get hrPermanent => 'Permanent';

  @override
  String get hrFixedTerm => 'Fixed term';

  @override
  String get hrProbation => 'Probation';

  @override
  String get hrMonthly => 'Monthly';

  @override
  String get hrBiweekly => 'Every two weeks';

  @override
  String get hrWeekly => 'Weekly';

  @override
  String get hrAttPresent => 'present';

  @override
  String get hrAttLate => 'late';

  @override
  String get hrAttAbsent => 'absent';

  @override
  String get hrAttLeave => 'on leave';

  @override
  String get hrAttRemote => 'remote';

  @override
  String get hrAttHoliday => 'holiday';

  @override
  String get hrDepartment => 'Department';

  @override
  String get hrEmployeeNo => 'Employee no.';

  @override
  String get hrWithUs => 'With us';

  @override
  String hrServedYM(int y, int m) {
    return '$y yr $m mo';
  }

  @override
  String hrServedY(int y) {
    String _temp0 = intl.Intl.pluralLogic(
      y,
      locale: localeName,
      other: '$y years',
      one: '1 year',
    );
    return '$_temp0';
  }

  @override
  String hrServedM(int m) {
    String _temp0 = intl.Intl.pluralLogic(
      m,
      locale: localeName,
      other: '$m months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String get hrWork => 'Work';

  @override
  String get hrManager => 'Manager';

  @override
  String get hrEmployment => 'Employment';

  @override
  String get hrWorkMode => 'Works';

  @override
  String get hrOnSite => 'On site';

  @override
  String get hrRemote => 'Remotely';

  @override
  String get hrHired => 'Hired';

  @override
  String get hrAttendanceMonth => 'Attendance this month';

  @override
  String get hrNoAttendance => 'Nothing recorded this month.';

  @override
  String get hrContract => 'Contract';

  @override
  String get hrContractType => 'Type';

  @override
  String get hrContractTerm => 'Term';

  @override
  String hrSince(String date) {
    return 'Since $date';
  }

  @override
  String get hrPayFrequency => 'Paid';

  @override
  String get hrEnded => 'Ended';

  @override
  String get hrPersonal => 'Personal';

  @override
  String get hrPersonalNote => 'Only you and HR can see this.';

  @override
  String get hrPersonalNoteHr =>
      'Shown to you because you manage people\'s records.';

  @override
  String get hrDob => 'Date of birth';

  @override
  String get hrGender => 'Gender';

  @override
  String get hrMale => 'Male';

  @override
  String get hrFemale => 'Female';

  @override
  String get hrNationalId => 'National ID';

  @override
  String get hrPassport => 'Passport';

  @override
  String get hrIdNumber => 'ID number';

  @override
  String get hrAddress => 'Address';

  @override
  String hrDaysLeftOf(String total) {
    return 'of $total days left';
  }

  @override
  String get hrDaysTaken => 'days taken';

  @override
  String hrAwayUntil(String day) {
    return 'Away until $day';
  }

  @override
  String hrCopy(String text) {
    return 'Copy $text';
  }

  @override
  String get dayDone => 'Clocked out';

  @override
  String daysLeft(String days, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$days days left',
      one: '$days day left',
    );
    return '$_temp0';
  }

  @override
  String get remoteShort => 'Check in off site';

  @override
  String get loadFailedShort => 'Couldn\'t load';

  @override
  String pgRange(String from, String to, String total) {
    return '$from–$to of $total';
  }

  @override
  String pgRangeOnly(String from, String to) {
    return '$from–$to';
  }

  @override
  String pgPageOf(String n, String pages) {
    return 'Page $n of $pages';
  }

  @override
  String pgPage(String n) {
    return 'Page $n';
  }

  @override
  String get pgPrev => 'Previous page';

  @override
  String get pgNext => 'Next page';

  @override
  String get pgGoTo => 'Go to page';

  @override
  String get pgFirst => 'First page';

  @override
  String get pgLast => 'Last page';

  @override
  String get pgGo => 'Go';

  @override
  String pgPageHint(String pages) {
    return 'Page 1–$pages';
  }

  @override
  String get pgPageHintOpen => 'Page number';

  @override
  String pgPagesTo(String pages) {
    return 'Pages run from 1 to $pages.';
  }

  @override
  String get pgNew => 'New records';

  @override
  String get pgChanged => 'This list has changed';

  @override
  String get pgRefresh => 'Refresh';

  @override
  String get pgKeepTyping => 'Keep typing to search.';

  @override
  String pgFirstMatches(int n) {
    return 'Showing the first $n matches. Narrow your search.';
  }

  @override
  String pgMatches(String shown, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$shown matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String get pgFilters => 'Filters';

  @override
  String get pgAll => 'All';

  @override
  String get pgClear => 'Clear search';

  @override
  String get pgSearchFailed => 'The search could not be run';

  @override
  String get pgNoMatchesSub => 'Try other words, or clear the search.';

  @override
  String pgFilterBy(String name) {
    return 'Filter by $name';
  }

  @override
  String get finSearchLoans => 'Search borrower or account';

  @override
  String get finNoLoans => 'No loans here';

  @override
  String get noPeople => 'Nobody here yet';

  @override
  String recordsShown(String shown, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$shown records',
      one: '1 record',
    );
    return '$_temp0';
  }

  @override
  String finCardOf(int i, int n) {
    return 'card $i of $n';
  }

  @override
  String finVaultCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n vaults',
      one: '1 vault',
    );
    return '$_temp0';
  }

  @override
  String get pmLogTime => 'Log time';

  @override
  String get pmHoursLabel => 'Hours';

  @override
  String get pmMinutesLabel => 'Minutes';

  @override
  String get pmYesterday => 'Yesterday';

  @override
  String get pmOtherDay => 'Another day';

  @override
  String get pmWorkedOn => 'What you worked on (optional)';

  @override
  String pmLogButton(String time) {
    return 'Log $time';
  }

  @override
  String pmRoundedTo(int n) {
    return 'Time is rounded to $n min.';
  }

  @override
  String get pmTimeLogged => 'Time logged';

  @override
  String pmOfEstimate(String used, String estimate) {
    return '$used of $estimate';
  }

  @override
  String get pmAttachments => 'Attachments';

  @override
  String get pmNoFiles => 'No files yet';

  @override
  String get pmRemoveFile => 'Remove';

  @override
  String get pmTasks => 'Tasks';

  @override
  String get pmMilestones => 'Milestones';

  @override
  String pmTasksDone(int done, int total) {
    return '$done of $total tasks done';
  }

  @override
  String pmCountDone(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get pmDue => 'Due';

  @override
  String pmDaysLate(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days late',
      one: '1 day late',
    );
    return '$_temp0';
  }

  @override
  String get pmBudget => 'Budget';

  @override
  String get pmNextMilestone => 'Next milestone';

  @override
  String get pmLedBy => 'Led by';

  @override
  String get pmOpenBoard => 'Open as board';

  @override
  String get pmOpenSeg => 'Open';

  @override
  String pmShowMore(int n) {
    return 'Show $n more';
  }

  @override
  String get pmNoTasks => 'No tasks here';

  @override
  String get pmPlanning => 'Planning';

  @override
  String get pmActive => 'Active';

  @override
  String get pmOnHold => 'On hold';

  @override
  String get pmCompleted => 'Completed';

  @override
  String get pmCancelled => 'Cancelled';

  @override
  String pmEstimated(String hours) {
    return 'of $hours estimated';
  }

  @override
  String pmMin(int n) {
    return '$n min';
  }

  @override
  String pmHr(int n) {
    return '$n h';
  }

  @override
  String pmHrMin(int h, int m) {
    return '$h h $m min';
  }

  @override
  String get searchHome => 'Search';

  @override
  String get searchHomeHint => 'Search this workspace';

  @override
  String get searchHomeSub =>
      'Type a name, a number or a word to look through your tables.';

  @override
  String get searchRecent => 'Recent searches';

  @override
  String searchSeeAllIn(String name) {
    return 'See all in $name';
  }

  @override
  String get searchSomeFailed =>
      'Some places could not be searched. Tap to try again.';

  @override
  String get searchNowhere => 'Nothing here can be searched yet';

  @override
  String get aiReasoning => 'Reasoning';

  @override
  String get aiDeepDive => 'Analyst Mode';

  @override
  String get aiGenius => 'Genius Mode';

  @override
  String get aiGeniusNotice =>
      'You are using Elven AI Genius, token usage is 4x - 12x higher.';

  @override
  String get needsNone => 'Nothing is waiting on you';

  @override
  String get needsNoneSub => 'Requests and approvals show up here.';

  @override
  String get inboxShowAll => 'Show them';

  @override
  String get inboxHide => 'Hide them';

  @override
  String inboxAndMore(String names, int count) {
    return '$names and $count more';
  }

  @override
  String get loading => 'Loading';

  @override
  String get inboxWaiting => 'Waiting on you';

  @override
  String get inboxOverdue => 'Overdue';

  @override
  String get inboxDueToday => 'Due today';

  @override
  String get inboxForYou => 'For you';

  @override
  String inboxLeaveFold(int count) {
    return '$count leave requests';
  }

  @override
  String inboxRemoteFold(int count) {
    return '$count remote-work requests';
  }

  @override
  String inboxApprovalFold(int count) {
    return '$count loans to approve';
  }

  @override
  String inboxTasksFold(int count, String project) {
    return '$count tasks · $project';
  }

  @override
  String inboxLoansLateFold(int count) {
    return '$count repayments overdue';
  }

  @override
  String inboxLoansDueFold(int count) {
    return '$count repayments due today';
  }

  @override
  String inboxAgo(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days ago',
      one: 'yesterday',
      zero: 'today',
    );
    return '$_temp0';
  }

  @override
  String inboxOldest(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'oldest $n days',
      one: 'oldest yesterday',
    );
    return '$_temp0';
  }

  @override
  String inboxUpToLate(int n) {
    return 'up to $n days';
  }

  @override
  String get aiHello => 'What would you like to know?';

  @override
  String get aiHistory => 'History';

  @override
  String get aiLatest => 'Jump to latest';

  @override
  String get aiReasoningSub => 'Thinks it through step by step';

  @override
  String get aiDeepDiveSub => 'Digs deeper into your data';

  @override
  String get aiStyle => 'Answer style';

  @override
  String get aiStandard => 'Standard';

  @override
  String get aiStandardSub => 'Quick, everyday answers';

  @override
  String get aiGeniusShort => 'Genius';

  @override
  String get aboutMobile => 'Mobile';

  @override
  String get aboutBlurb =>
      'The companion to ElvenDB on the desktop. Look things up, act on what is waiting for you, and capture on the go.';

  @override
  String get aboutInstalled => 'Installed';

  @override
  String aboutWorksWith(String release) {
    return 'Works with desktop $release';
  }

  @override
  String get aboutConnection => 'Connection';

  @override
  String get aboutSignedInAs => 'Signed in as';

  @override
  String get aboutCopyVersion => 'Copy version';

  @override
  String aboutPackages(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n packages',
      one: '1 package',
    );
    return '$_temp0';
  }

  @override
  String get aboutSearchPackages => 'Search packages';

  @override
  String aboutCopyright(String start, String end) {
    return 'Copyright © $start - $end Ningbo Catalyst Tech Co. Ltd';
  }

  @override
  String get aboutRights => 'All rights reserved';

  @override
  String get filterTitle => 'Filter';

  @override
  String get filterSub => 'Show only the records that meet every condition.';

  @override
  String get filterEmpty => 'No conditions yet';

  @override
  String get filterAdd => 'Add condition';

  @override
  String get filterApply => 'Apply';

  @override
  String get filterClearAll => 'Clear all';

  @override
  String get filterAnd => 'and';

  @override
  String get filterWhere => 'Show records where';

  @override
  String get filterField => 'Which field?';

  @override
  String get filterTypeValue => 'Type a value';

  @override
  String get filterAddValue => 'Add';

  @override
  String get filterAnyNote => 'Add several to match any of them.';

  @override
  String get filterNoneNote => 'Add several to leave out each of them.';

  @override
  String get filterChooseDate => 'Choose a date';

  @override
  String get filterChooseRecord => 'Choose a record';

  @override
  String get filterRemove => 'Remove condition';

  @override
  String get filterNoValue => 'Nothing more to fill in for this one.';

  @override
  String get filterOpIs => 'is';

  @override
  String get filterOpIsNot => 'is not';

  @override
  String get filterOpEquals => 'equals';

  @override
  String get filterOpNotEquals => 'does not equal';

  @override
  String get filterOpContains => 'contains';

  @override
  String get filterOpNotContains => 'does not contain';

  @override
  String get filterOpStarts => 'starts with';

  @override
  String get filterOpEnds => 'ends with';

  @override
  String get filterOpGreater => 'greater than';

  @override
  String get filterOpGreaterEq => 'at least';

  @override
  String get filterOpLess => 'less than';

  @override
  String get filterOpLessEq => 'at most';

  @override
  String get filterOpAfter => 'after';

  @override
  String get filterOpOnAfter => 'on or after';

  @override
  String get filterOpBefore => 'before';

  @override
  String get filterOpOnBefore => 'on or before';

  @override
  String get filterOpEmpty => 'is empty';

  @override
  String get filterOpNotEmpty => 'is not empty';

  @override
  String get sortLowHigh => 'Low to high';

  @override
  String get sortHighLow => 'High to low';

  @override
  String get sortAZ => 'A to Z';

  @override
  String get sortZA => 'Z to A';

  @override
  String filterActive(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Filter, $n conditions',
      one: 'Filter, 1 condition',
    );
    return '$_temp0';
  }

  @override
  String get filterStart => 'Or start from a field';

  @override
  String get finPayingOut => 'Before paying out';

  @override
  String get finOutVaultTodo => 'Choose where the money comes from';

  @override
  String get finOutVaultFirst => 'Choose the vault first';

  @override
  String finOutHolds(String amount) {
    return 'holds $amount';
  }

  @override
  String finOutHoldsShort(String amount) {
    return 'holds $amount, less than the principal';
  }

  @override
  String get finOutToPay => 'To pay';

  @override
  String get finOutToWaive => 'To waive';

  @override
  String get finWaived => 'Waived';

  @override
  String get finChooseVault => 'Choose vault';

  @override
  String get finChangeVault => 'Change vault';

  @override
  String get finPayProcessing => 'Pay processing fee';

  @override
  String get finPayInsurance => 'Pay insurance fee';

  @override
  String get finDisburse => 'Disburse';

  @override
  String get finOutNeedsVault =>
      'Someone who may choose the vault has to do that first.';

  @override
  String get finOutNeedsFee =>
      'Someone who may record payments has to take this fee.';

  @override
  String get finOutNeedsDisburser =>
      'Ready to be paid out by someone who may disburse.';

  @override
  String finChooseVaultSub(String amount) {
    return 'To pay out $amount';
  }

  @override
  String get finVaultShort => 'Short';

  @override
  String get finVaultChosen => 'Vault chosen';

  @override
  String get finVaultMoved =>
      'This loan has changed, so its vault was left as it was.';

  @override
  String get finVaultDenied => 'You may not choose the vault for this loan.';

  @override
  String get finVaultFailed => 'The vault couldn\'t be saved. Try again.';

  @override
  String finFeeInto(String vault) {
    return 'Goes into $vault';
  }

  @override
  String get finFeeDate => 'Payment date';

  @override
  String get finWaiveFee => 'Waive this fee';

  @override
  String get finWaiveSub => 'Nothing is collected';

  @override
  String get finWaiveNote => 'Nothing goes into the vault';

  @override
  String get finFeeZero =>
      'This fee is zero. Someone who may waive fees has to waive it.';

  @override
  String get finFeeConfirmTitle => 'Record this fee?';

  @override
  String get finWaiveConfirmTitle => 'Waive this fee?';

  @override
  String finFeeConfirmNote(String vault) {
    return 'It goes into $vault. It can\'t be undone from the phone.';
  }

  @override
  String finWaiveConfirm(String name) {
    return 'Not collected from $name. The fee is marked as waived.';
  }

  @override
  String get finWaiveConfirmNote =>
      'Nothing goes into the vault. It can\'t be undone from the phone.';

  @override
  String get finFeeRecord => 'Record fee';

  @override
  String get finFeeRecorded => 'Fee recorded';

  @override
  String get finFeeWaived => 'Fee waived';

  @override
  String get finAlreadyDone =>
      'That was already done. The loan has been read again.';

  @override
  String get finDisburseTitle => 'Disburse loan';

  @override
  String get finOutBalanceNow => 'In the vault now';

  @override
  String get finOutBalanceAfter => 'Left after';

  @override
  String get finDisburseDate => 'Date paid out';

  @override
  String get finDisburseConfirmTitle => 'Disburse this loan?';

  @override
  String finDisburseConfirm(String name, String date) {
    return 'Paid out to $name on $date.';
  }

  @override
  String finDisburseConfirmToday(String name, String date) {
    return 'Paid out to $name today, $date.';
  }

  @override
  String finDisburseConfirmNote(String vault) {
    return 'The money leaves $vault and the repayment schedule is created. It can\'t be undone from the phone.';
  }

  @override
  String get finDisburseConfirmNoteBare =>
      'The money leaves the vault and the repayment schedule is created. It can\'t be undone from the phone.';

  @override
  String get finDisbursedTitle => 'Paid out';

  @override
  String finDisbursedBody(String amount, String vault, String name) {
    return '$amount has left $vault for $name.';
  }

  @override
  String finDisbursedBodyBare(String amount, String name) {
    return '$amount has been paid out to $name.';
  }

  @override
  String finDisbursedSchedule(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The repayment schedule has $count installments.',
      one: 'The repayment schedule has 1 installment.',
    );
    return '$_temp0';
  }

  @override
  String get finDisbursedPlain => 'The repayment schedule has been created.';

  @override
  String get finOutNotApproved =>
      'This loan is no longer waiting to be paid out.';

  @override
  String get finOutProcessingUnpaid =>
      'The processing fee has not been paid yet.';

  @override
  String get finOutInsuranceUnpaid =>
      'The insurance fee has not been paid yet.';

  @override
  String finOutVaultShort(String vault, String balance, String amount) {
    return '$vault holds $balance, less than the $amount to pay out.';
  }

  @override
  String get finOutVaultShortBare =>
      'The vault does not hold enough to pay this loan out.';

  @override
  String get finOutNoPrincipal => 'This loan has no principal to pay out.';

  @override
  String get finOutFuture => 'The date can\'t be in the future.';

  @override
  String get finFeeAlreadyPaid => 'This fee has already been paid.';

  @override
  String get finNoWaiver => 'You may not waive fees.';

  @override
  String get finOutRefusedTitle => 'The server said no';

  @override
  String get finOutMoved =>
      'Someone has acted on it since you opened it, so nothing was sent. Look at it again.';

  @override
  String get finOutUnsent =>
      'The loan couldn\'t be checked just now, so nothing was sent. Try again in a moment.';

  @override
  String get finOutUnableTitle => 'This can\'t be done here';

  @override
  String get finOutUnable =>
      'Who the loan is to couldn\'t be read from its account, so nothing was sent. Do this on the desktop.';

  @override
  String get finFeeUnknownTitle => 'This fee may not have been recorded';

  @override
  String get finFeeUnknown =>
      'No answer came back. The loan was read again and the fee still shows as not paid, but it may yet go through. Check the loan before trying again.';

  @override
  String get finDisburseUnknownTitle => 'The payout may not have gone through';

  @override
  String get finDisburseUnknown =>
      'No answer came back. The loan was read again and still shows as not paid out, but it may yet go through. Check the loan and its vault before trying again.';

  @override
  String get finCodeBadRequest =>
      'The server could not read this request. Update the app and try again.';

  @override
  String get finCodeBadAmount => 'The server does not take this amount.';

  @override
  String get finCodeNotWaivable => 'This fee can\'t be waived.';

  @override
  String get finCodeNoVault => 'This loan has no vault yet. Choose one first.';

  @override
  String get finCodeAlreadyDisbursed => 'This loan has already been paid out.';

  @override
  String get finCodeWrongLoan =>
      'That installment belongs to another loan. Look at the loan again.';

  @override
  String get finCodeInstallmentPaid =>
      'This installment has already been paid.';

  @override
  String finCodeOverpayment(String owed) {
    return 'That is more than is owed, which is $owed.';
  }

  @override
  String get finCodeOverpaymentBare => 'That is more than is owed.';

  @override
  String get finCodeRequestReused =>
      'The server has already seen this request with other details. Open the loan and start again.';

  @override
  String get finCodeNotAllowed => 'Your role does not allow this.';

  @override
  String get finCodeWrongWorkspace => 'This loan belongs to another workspace.';

  @override
  String get finCodeAlreadyRecorded =>
      'Someone else recorded this at the same moment.';

  @override
  String get finCodeFailed => 'The server ran into a problem.';

  @override
  String get finOutVaultNone => 'Not chosen yet';

  @override
  String get finWaiveOnly => 'A fee of zero can only be waived';

  @override
  String get finOutNeedsWaiver =>
      'A fee of zero has to be waived by someone who may waive fees.';

  @override
  String get finNewLoan => 'New loan';

  @override
  String get finEditLoan => 'Edit loan';

  @override
  String get finDrafts => 'Drafts';

  @override
  String get finNoDrafts => 'No drafts';

  @override
  String get finDraftsToFinish => 'Drafts to finish';

  @override
  String get finBorrower => 'Borrower';

  @override
  String get finChooseBorrower => 'Choose borrower';

  @override
  String get finBorrowerHint => 'Who is this loan for?';

  @override
  String get finGuarantor => 'Guarantor';

  @override
  String get finPeople => 'People';

  @override
  String get finSearchAccounts => 'Search name or account';

  @override
  String get finSearchPeople => 'Search by name';

  @override
  String get finUnitWeeks => 'Weeks';

  @override
  String get finUnitMonths => 'Months';

  @override
  String get finUnitQuarters => 'Quarters';

  @override
  String get finUnitYears => 'Years';

  @override
  String get finEveryWeek => 'Weekly';

  @override
  String get finEveryMonth => 'Monthly';

  @override
  String get finEveryQuarter => 'Quarterly';

  @override
  String get finEveryYear => 'Yearly';

  @override
  String get finCompoundInterest => 'Compound interest';

  @override
  String get finCompoundSub => 'Interest is charged on interest';

  @override
  String get finFormHint =>
      'Enter the principal, rate and term to see what the loan comes to.';

  @override
  String get finEachInstallment => 'Each installment';

  @override
  String get finAdjusted => 'Adjusted';

  @override
  String get finAdjustInstallment => 'Adjust installment';

  @override
  String finUseCalculated(String amount) {
    return 'Back to $amount';
  }

  @override
  String finAdjustNote(String amount) {
    return 'The formula gives $amount. Changing the principal, rate, term or number of installments brings that back.';
  }

  @override
  String get finAdjustSet => 'Set installment';

  @override
  String get finAdjustUnder =>
      'That repays less than the principal, so no interest is counted.';

  @override
  String finAdjustCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n installments',
      one: '1 installment',
    );
    return '$_temp0';
  }

  @override
  String get finCountNotPositive =>
      'The number of installments must be more than zero.';

  @override
  String finCountTooLong(String gap, String term) {
    return '$gap between installments is longer than the whole term of $term.';
  }

  @override
  String finCountTooMany(int most, String term, String every) {
    String _temp0 = intl.Intl.pluralLogic(
      most,
      locale: localeName,
      other: 'At most $most installments fit',
      one: 'Only 1 installment fits',
    );
    return '$_temp0 in $term, paid $every.';
  }

  @override
  String get finNeedBorrower => 'Choose who the loan is for.';

  @override
  String get finNeedGuarantor => 'Choose a guarantor.';

  @override
  String get finNeedOfficer => 'Choose the loan officer.';

  @override
  String get finNeedPrincipal => 'Enter the amount to lend.';

  @override
  String get finNeedRate => 'Enter the yearly rate.';

  @override
  String get finNeedTerm => 'Enter how long the loan runs.';

  @override
  String get finNeedInstallments => 'Enter how many installments.';

  @override
  String get finNeedMoreThanZero => 'This must be more than zero.';

  @override
  String get finSaveDraft => 'Save draft';

  @override
  String get finSubmit => 'Submit for approval';

  @override
  String get finDraftSaved => 'Draft saved';

  @override
  String get finSubmitted => 'Sent for approval';

  @override
  String get finFormMoved =>
      'This loan has moved on and can no longer be changed here.';

  @override
  String get finFormDenied => 'You can\'t change this loan.';

  @override
  String get finFormRefused =>
      'The server did not take this loan. Check what you entered and try again.';

  @override
  String get finFormUnsent => 'Nothing was sent. Try again in a moment.';

  @override
  String get finSaveUnknownTitle => 'This loan may not have been saved';

  @override
  String get finSaveUnknown =>
      'No answer came back, so it may or may not be saved. Look for it in the loans list before trying again.';

  @override
  String get finEditUnknown =>
      'No answer came back, so the change may or may not be saved. Check the loan before trying again.';

  @override
  String get finOpenLoans => 'Open loans';

  @override
  String get finBackToForm => 'Back to the form';

  @override
  String get finSubmitTitle => 'Submit for approval?';

  @override
  String get finSubmitNote => 'It then waits for someone who may approve it.';

  @override
  String get finSubmitMoved => 'This loan is no longer a draft.';

  @override
  String get finSubmitMissing =>
      'This loan isn\'t finished yet. Tap Edit and fill in what is missing.';

  @override
  String get finSubmitFailed =>
      'Couldn\'t send it for approval. Check the loan before trying again.';

  @override
  String get finFormMore => 'Also needed';

  @override
  String finFormDesktop(String name) {
    return '$name can only be filled in on the desktop, so this loan has to be added there.';
  }

  @override
  String get finMore => 'More';

  @override
  String get finTerminate => 'Terminate loan';

  @override
  String get finTerminateSub => 'End it in the books';

  @override
  String get finTerminateTitle => 'Terminate this loan?';

  @override
  String get finTerminateEnds =>
      'The loan is closed for good. This cannot be undone.';

  @override
  String get finTerminateKeeps =>
      'Money already paid out or paid back stays as it is. Nothing is refunded.';

  @override
  String get finTerminateFinal =>
      'Unpaid installments stay on record and stop falling overdue.';

  @override
  String get finTerminateDo => 'Terminate';

  @override
  String get finTerminatedTitle => 'Loan terminated';

  @override
  String get finTerminatedNote =>
      'It no longer appears in the lists of loans or in search. This page stays open until you leave it.';

  @override
  String get finTerminateAlreadyTitle => 'Already terminated';

  @override
  String get finTerminateAlready =>
      'Someone else terminated this loan first. Nothing was changed.';

  @override
  String get finTerminateMoved =>
      'It has been rejected or archived since, so there is nothing to terminate.';

  @override
  String get finTerminateDeniedTitle => 'Not terminated';

  @override
  String get finTerminateDenied => 'Your role may not terminate loans.';

  @override
  String get finTerminateUnsent =>
      'The loan could not be checked just now, so nothing was sent. Try again in a moment.';

  @override
  String get finTerminateRefusedTitle => 'The server did not terminate it';

  @override
  String get finTerminateRefused =>
      'The loan is as it was. Your role may not be allowed to change it.';

  @override
  String get finTerminateUnknownTitle => 'Not known whether it was terminated';

  @override
  String get finTerminateUnknown =>
      'No answer came back, and the loan read again does not say it is terminated. Check the loan before trying again.';

  @override
  String get finNewBorrower => 'New borrower';

  @override
  String get finNewBorrowerSub => 'A person or a company';

  @override
  String get finNewPerson => 'New person';

  @override
  String get finNewPersonSub => 'Someone who is not on the list yet';

  @override
  String get finKindPerson => 'Person';

  @override
  String get finKindCompany => 'Company';

  @override
  String get finNamelessPerson => 'New person';

  @override
  String get finNamelessCompany => 'New company';

  @override
  String get finPhoto => 'Photo';

  @override
  String get finAddPhoto => 'Add a photo';

  @override
  String get finChangePhoto => 'Change photo';

  @override
  String get finAddPhotoHint => 'Tap to add a photo';

  @override
  String get finChangePhotoHint => 'Tap to change the photo';

  @override
  String get finRemovePhoto => 'Remove photo';

  @override
  String get finFirstName => 'First name';

  @override
  String get finLastName => 'Last name';

  @override
  String get finMobile => 'Mobile';

  @override
  String get finGender => 'Gender';

  @override
  String get finBirthDate => 'Date of birth';

  @override
  String get finIdType => 'ID type';

  @override
  String get finIdNumber => 'ID number';

  @override
  String get finAddress => 'Address';

  @override
  String get finCountry => 'Country';

  @override
  String get finCompanyName => 'Company name';

  @override
  String get finOwner => 'Owner';

  @override
  String get finMoreDetails => 'More details';

  @override
  String get finAccountName => 'Account name';

  @override
  String get finAccountType => 'Account type';

  @override
  String get finCurrency => 'Currency';

  @override
  String get finAccountNote =>
      'Loans are made to this account. It gets its number when it is saved.';

  @override
  String get finAddBorrower => 'Add borrower';

  @override
  String get finAddPerson => 'Add person';

  @override
  String get finSaveAccount => 'Save account';

  @override
  String get finBorrowerAdded => 'Borrower added';

  @override
  String get finPersonAdded => 'Person added';

  @override
  String get finBorrowerRefused =>
      'The server did not take this. Check what you entered and try again.';

  @override
  String get finBorrowerUnknownTitle => 'It may not have been saved';

  @override
  String finBorrowerUnknown(String name) {
    return 'No answer came back, and $name could not be found just now. Saving again is safe: nobody is added twice.';
  }

  @override
  String finHolderSaved(String name) {
    return '$name is saved, but the account is not yet. Check the account below and save again. $name will not be added twice.';
  }

  @override
  String get finAccountRefused => 'The server did not take the account.';

  @override
  String get finAccountUnknown =>
      'No answer came back about the account. Saving again is safe.';

  @override
  String get finAccountUnsent =>
      'A number for the account could not be found just now. Try again in a moment.';

  @override
  String get finLeaveNoAccountTitle => 'Leave without an account?';

  @override
  String finLeaveNoAccount(String name) {
    return '$name is saved but has no account, so cannot be lent to yet. An account can be added for them on the desktop.';
  }

  @override
  String get finLeaveAnyway => 'Leave';

  @override
  String finBorrowerDesktop(String name) {
    return '$name can only be filled in on the desktop, so this borrower has to be added there.';
  }

  @override
  String get finNeedName => 'Enter a name';

  @override
  String get finNeedCompanyName => 'Enter the company\'s name';

  @override
  String get finBadEmail => 'This does not look like an email address';

  @override
  String get finBadDay => 'Enter the whole date';

  @override
  String get finCodeLoanClosed =>
      'This loan is closed. Nothing more can be paid on it.';

  @override
  String get finTerminateWhy => 'Reason (optional)';

  @override
  String get finSearchBorrower => 'Name, mobile or account number';

  @override
  String get finHoldersAll => 'All';

  @override
  String get finHoldersPeople => 'People';

  @override
  String get finHoldersCompanies => 'Companies';

  @override
  String get finNoAccountYet => 'No account yet';

  @override
  String finAccountsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n accounts',
      one: '1 account',
    );
    return '$_temp0';
  }

  @override
  String finLoansCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n loans',
      one: '1 loan',
    );
    return '$_temp0';
  }

  @override
  String get finOpenAccount => 'Open account';

  @override
  String finNewAccountFor(String name) {
    return 'New account for $name';
  }

  @override
  String finOwnerIs(String name) {
    return 'Owner $name';
  }

  @override
  String get finNobodyFound => 'No borrower found';

  @override
  String get finNobodyFoundSub => 'Try another name, mobile or account number.';

  @override
  String get finNobodyFoundAdd =>
      'Try another name, mobile or account number, or add them as a new borrower.';

  @override
  String get finNewAccount => 'New account';

  @override
  String get finAccountOpened => 'Account opened';

  @override
  String get sxHint => 'Search names, numbers, anything';

  @override
  String get sxBorrower => 'Borrower';

  @override
  String get sxLoan => 'Loan';

  @override
  String get sxEmployee => 'Employee';

  @override
  String get sxTask => 'Task';

  @override
  String get sxProject => 'Project';

  @override
  String get sxFile => 'File';

  @override
  String get sxRecord => 'Record';

  @override
  String get sxAction => 'Action';

  @override
  String get sxGoTo => 'Go to';

  @override
  String get sxAll => 'All';

  @override
  String get sxTasks => 'Tasks';

  @override
  String get sxActions => 'Actions';

  @override
  String get sxRecent => 'Recent';

  @override
  String get sxTry => 'Try';

  @override
  String get sxDo => 'Do';

  @override
  String get sxBest => 'Best match';

  @override
  String get sxMore => 'More results';

  @override
  String get sxClearAll => 'Clear all';

  @override
  String sxRemove(String name) {
    return 'Remove $name';
  }

  @override
  String get sxTryDueToday => 'Loans due today';

  @override
  String get sxTryOverdue => 'Overdue loans';

  @override
  String get sxTryApprovals => 'Waiting for my approval';

  @override
  String get sxTryOnLeave => 'Who is on leave today';

  @override
  String get sxTryMyWeek => 'My tasks due this week';

  @override
  String get sxUpload => 'Upload a file';

  @override
  String get sxAskAi => 'Ask ElvenAI';

  @override
  String sxLateDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '≥ $n days late',
      one: '≥ 1 day late',
    );
    return '$_temp0';
  }

  @override
  String get sxDueTomorrow => 'Due tomorrow';

  @override
  String get sxDueThisWeek => 'Due this week';

  @override
  String get sxDueNextWeek => 'Due next week';

  @override
  String sxAmount(String amount) {
    return 'Amount $amount';
  }

  @override
  String get sxOnLeave => 'On leave today';

  @override
  String get sxMyTasks => 'My tasks';

  @override
  String sxAccounts(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n accounts',
      one: '1 account',
    );
    return '$_temp0';
  }

  @override
  String sxOwed(String amount) {
    return '$amount owed';
  }

  @override
  String sxDaysLate(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days late',
      one: '1 day late',
    );
    return '$_temp0';
  }

  @override
  String get sxOwes => 'Owes';

  @override
  String get sxStatus => 'Status';

  @override
  String get sxPost => 'Post';

  @override
  String get sxCall => 'Call';

  @override
  String get sxMessage => 'Message';

  @override
  String get sxWhyAccount => 'Account';

  @override
  String sxWhy(String label, String value) {
    return '$label: $value';
  }

  @override
  String sxAskAiAbout(String query) {
    return 'Ask ElvenAI: “$query”';
  }

  @override
  String get sxAskAiSub => 'Hand this search to the assistant';

  @override
  String sxNothing(String query) {
    return 'Nothing found for “$query”';
  }

  @override
  String get sxNothingSub =>
      'Try a name, a mobile or account number, or words like “overdue” and “due today”.';

  @override
  String get sxNothingFiltered => 'Nothing matches these filters';

  @override
  String get sxNothingFilteredSub => 'Remove a filter to widen the search.';

  @override
  String get sxShowMore => 'Show more';

  @override
  String get sxNoOpenLoans => 'No open loans';

  @override
  String get sxChooseLoan => 'Which loan is being paid?';

  @override
  String get sxGone => 'This can\'t be opened any more.';

  @override
  String get sxNoCall => 'This phone can\'t do that from here.';

  @override
  String get sxIdleSub =>
      'People, loans, tasks, files and records in one place. Words like “overdue” or “due today” work too.';

  @override
  String get sxOpenLoans => 'Open loans';
}
