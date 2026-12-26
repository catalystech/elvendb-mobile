import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'l10n_en.dart';
import 'l10n_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of S
/// returned by `S.of(context)`.
///
/// Applications need to include `S.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/l10n.dart';
///
/// return MaterialApp(
///   localizationsDelegates: S.localizationsDelegates,
///   supportedLocales: S.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the S.supportedLocales
/// property.
abstract class S {
  S(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static S of(BuildContext context) {
    return Localizations.of<S>(context, S)!;
  }

  static const LocalizationsDelegate<S> delegate = _SDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to\nyour workspace'**
  String get signInTitle;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @wrongCredentials.
  ///
  /// In en, this message translates to:
  /// **'That email or password isn\'t right.'**
  String get wrongCredentials;

  /// No description provided for @signInFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t sign in. {reason}'**
  String signInFailed(String reason);

  /// No description provided for @enterEmailAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and password.'**
  String get enterEmailAndPassword;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @me.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get me;

  /// No description provided for @thingsNeedYou.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing\nneeds you} other{{count} things\nneed you}}'**
  String thingsNeedYou(int count);

  /// No description provided for @allClear.
  ///
  /// In en, this message translates to:
  /// **'All clear'**
  String get allClear;

  /// No description provided for @allClearSub.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting on you.'**
  String get allClearSub;

  /// No description provided for @dueToday.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get dueToday;

  /// No description provided for @overdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue;

  /// No description provided for @leaveRequest.
  ///
  /// In en, this message translates to:
  /// **'Leave request'**
  String get leaveRequest;

  /// No description provided for @asksForDaysOff.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{{name} asks for\n1 day off} other{{name} asks for\n{days} days off}}'**
  String asksForDaysOff(String name, num days);

  /// No description provided for @asksForTimeOff.
  ///
  /// In en, this message translates to:
  /// **'{name} asks for\n{days} days off'**
  String asksForTimeOff(String name, String days);

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @positionOf.
  ///
  /// In en, this message translates to:
  /// **'{index} of {count}'**
  String positionOf(int index, int count);

  /// No description provided for @leaveApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get leaveApproved;

  /// No description provided for @leaveDeclined.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get leaveDeclined;

  /// No description provided for @ownLeaveMsg.
  ///
  /// In en, this message translates to:
  /// **'You can\'t decide your own request.'**
  String get ownLeaveMsg;

  /// No description provided for @leaveOverBalance.
  ///
  /// In en, this message translates to:
  /// **'This asks for {asked} days and only {left} are left this year. Approve anyway?'**
  String leaveOverBalance(String asked, String left);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @errorMsg.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorMsg;

  /// No description provided for @couldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this. Pull down to try again.'**
  String get couldNotLoad;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @workspace.
  ///
  /// In en, this message translates to:
  /// **'Workspace'**
  String get workspace;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {v}'**
  String version(String v);

  /// No description provided for @statusTodo.
  ///
  /// In en, this message translates to:
  /// **'To do'**
  String get statusTodo;

  /// No description provided for @statusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get statusInProgress;

  /// No description provided for @statusReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get statusReview;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @dueOn.
  ///
  /// In en, this message translates to:
  /// **'due {date}'**
  String dueOn(String date);

  /// No description provided for @stepsDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 step done} other{{count} steps done}}'**
  String stepsDone(int count);

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @startTimer.
  ///
  /// In en, this message translates to:
  /// **'Start timer'**
  String get startTimer;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @timerRunning.
  ///
  /// In en, this message translates to:
  /// **'Timer running'**
  String get timerRunning;

  /// No description provided for @loggedSoFar.
  ///
  /// In en, this message translates to:
  /// **'{hours} logged'**
  String loggedSoFar(String hours);

  /// No description provided for @noTimeLogged.
  ///
  /// In en, this message translates to:
  /// **'No time logged yet'**
  String get noTimeLogged;

  /// No description provided for @timeLogged.
  ///
  /// In en, this message translates to:
  /// **'Logged {time}'**
  String timeLogged(String time);

  /// No description provided for @timerElsewhere.
  ///
  /// In en, this message translates to:
  /// **'The timer is running on another task'**
  String get timerElsewhere;

  /// No description provided for @addComment.
  ///
  /// In en, this message translates to:
  /// **'Add a comment'**
  String get addComment;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @changeStatus.
  ///
  /// In en, this message translates to:
  /// **'Change status'**
  String get changeStatus;

  /// No description provided for @readOnlyTask.
  ///
  /// In en, this message translates to:
  /// **'Your role can view this task but not change it.'**
  String get readOnlyTask;

  /// No description provided for @timeOff.
  ///
  /// In en, this message translates to:
  /// **'Time off'**
  String get timeOff;

  /// No description provided for @requestLeave.
  ///
  /// In en, this message translates to:
  /// **'Request leave'**
  String get requestLeave;

  /// No description provided for @leaveSentence1.
  ///
  /// In en, this message translates to:
  /// **'I\'d like'**
  String get leaveSentence1;

  /// No description provided for @leaveSentence2.
  ///
  /// In en, this message translates to:
  /// **'of'**
  String get leaveSentence2;

  /// No description provided for @leaveSentence3.
  ///
  /// In en, this message translates to:
  /// **'starting'**
  String get leaveSentence3;

  /// No description provided for @daysCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String daysCount(int count);

  /// No description provided for @halfDay.
  ///
  /// In en, this message translates to:
  /// **'half a day'**
  String get halfDay;

  /// No description provided for @daysText.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String daysText(String days);

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @lastDay.
  ///
  /// In en, this message translates to:
  /// **'Last day'**
  String get lastDay;

  /// No description provided for @backOn.
  ///
  /// In en, this message translates to:
  /// **'Back on {date}.'**
  String backOn(String date);

  /// No description provided for @leftAfter.
  ///
  /// In en, this message translates to:
  /// **'{left} of {total} days left after this'**
  String leftAfter(String left, String total);

  /// No description provided for @overAllowance.
  ///
  /// In en, this message translates to:
  /// **'This is more than the {left} days you have left.'**
  String overAllowance(String left);

  /// No description provided for @used.
  ///
  /// In en, this message translates to:
  /// **'Used {n}'**
  String used(String n);

  /// No description provided for @thisRequest.
  ///
  /// In en, this message translates to:
  /// **'This request {n}'**
  String thisRequest(String n);

  /// No description provided for @leftN.
  ///
  /// In en, this message translates to:
  /// **'Left {n}'**
  String leftN(String n);

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Add a note'**
  String get noteOptional;

  /// No description provided for @sendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get sendRequest;

  /// No description provided for @requestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get requestSent;

  /// No description provided for @notLinkedMsg.
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t linked to an employee yet. Ask your workspace admin to link it in ElvenDB on the desktop.'**
  String get notLinkedMsg;

  /// No description provided for @noLeaveTypes.
  ///
  /// In en, this message translates to:
  /// **'No leave types are set up yet.'**
  String get noLeaveTypes;

  /// No description provided for @chooseLeaveType.
  ///
  /// In en, this message translates to:
  /// **'Leave type'**
  String get chooseLeaveType;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @app.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get app;

  /// No description provided for @general.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get general;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get darkMode;

  /// No description provided for @aboutElven.
  ///
  /// In en, this message translates to:
  /// **'About ElvenDB'**
  String get aboutElven;

  /// No description provided for @work.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get work;

  /// No description provided for @people.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get people;

  /// No description provided for @openCount.
  ///
  /// In en, this message translates to:
  /// **'{n} open'**
  String openCount(int n);

  /// No description provided for @overdueCount.
  ///
  /// In en, this message translates to:
  /// **'{n} overdue'**
  String overdueCount(int n);

  /// No description provided for @projects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get projects;

  /// No description provided for @myTasks.
  ///
  /// In en, this message translates to:
  /// **'My tasks'**
  String get myTasks;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @nothingAssigned.
  ///
  /// In en, this message translates to:
  /// **'Nothing is assigned to you.'**
  String get nothingAssigned;

  /// No description provided for @pmNotLinked.
  ///
  /// In en, this message translates to:
  /// **'An admin needs to link you to an employee before your tasks show here.'**
  String get pmNotLinked;

  /// No description provided for @moveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to'**
  String get moveTo;

  /// No description provided for @nothingHere.
  ///
  /// In en, this message translates to:
  /// **'Nothing here'**
  String get nothingHere;

  /// No description provided for @pctDone.
  ///
  /// In en, this message translates to:
  /// **'{n}% done'**
  String pctDone(int n);

  /// No description provided for @myDay.
  ///
  /// In en, this message translates to:
  /// **'My day'**
  String get myDay;

  /// No description provided for @notClockedIn.
  ///
  /// In en, this message translates to:
  /// **'Not clocked in'**
  String get notClockedIn;

  /// No description provided for @inSince.
  ///
  /// In en, this message translates to:
  /// **'In since {time}'**
  String inSince(String time);

  /// No description provided for @clockIn.
  ///
  /// In en, this message translates to:
  /// **'Clock in'**
  String get clockIn;

  /// No description provided for @clockOut.
  ///
  /// In en, this message translates to:
  /// **'Clock out'**
  String get clockOut;

  /// No description provided for @doneForToday.
  ///
  /// In en, this message translates to:
  /// **'Done for today'**
  String get doneForToday;

  /// No description provided for @awayToday.
  ///
  /// In en, this message translates to:
  /// **'Away today'**
  String get awayToday;

  /// No description provided for @untilDay.
  ///
  /// In en, this message translates to:
  /// **'until {day}'**
  String untilDay(String day);

  /// No description provided for @everyoneIn.
  ///
  /// In en, this message translates to:
  /// **'Everyone is in today.'**
  String get everyoneIn;

  /// No description provided for @directory.
  ///
  /// In en, this message translates to:
  /// **'Directory'**
  String get directory;

  /// No description provided for @searchPeople.
  ///
  /// In en, this message translates to:
  /// **'Search people'**
  String get searchPeople;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @nothingNew.
  ///
  /// In en, this message translates to:
  /// **'Nothing new.'**
  String get nothingNew;

  /// No description provided for @clockedIn.
  ///
  /// In en, this message translates to:
  /// **'Clocked in at {time}'**
  String clockedIn(String time);

  /// No description provided for @clockedOut.
  ///
  /// In en, this message translates to:
  /// **'Clocked out at {time}'**
  String clockedOut(String time);

  /// No description provided for @away.
  ///
  /// In en, this message translates to:
  /// **'Away'**
  String get away;

  /// No description provided for @comments.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get comments;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @asksForLeave.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{name} asks for {days} day off} other{{name} asks for {days} days off}}'**
  String asksForLeave(String name, String days, num count);

  /// No description provided for @daysLeftLabel.
  ///
  /// In en, this message translates to:
  /// **'Days left'**
  String get daysLeftLabel;

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning, {name}'**
  String goodMorning(String name);

  /// No description provided for @goodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon, {name}'**
  String goodAfternoon(String name);

  /// No description provided for @goodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening, {name}'**
  String goodEvening(String name);

  /// No description provided for @inToday.
  ///
  /// In en, this message translates to:
  /// **'In today'**
  String get inToday;

  /// No description provided for @youAreIn.
  ///
  /// In en, this message translates to:
  /// **'You\'re in since {time}'**
  String youAreIn(String time);

  /// No description provided for @youAreNotIn.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t clocked in'**
  String get youAreNotIn;

  /// No description provided for @youLeft.
  ///
  /// In en, this message translates to:
  /// **'You clocked out at {time}'**
  String youLeft(String time);

  /// No description provided for @legendIn.
  ///
  /// In en, this message translates to:
  /// **'In {n}'**
  String legendIn(int n);

  /// No description provided for @legendAway.
  ///
  /// In en, this message translates to:
  /// **'Away {n}'**
  String legendAway(int n);

  /// No description provided for @legendOut.
  ///
  /// In en, this message translates to:
  /// **'Not in yet {n}'**
  String legendOut(int n);

  /// No description provided for @openTasks.
  ///
  /// In en, this message translates to:
  /// **'Open\ntasks'**
  String get openTasks;

  /// No description provided for @leaveDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'Days of\nleave left'**
  String get leaveDaysLeft;

  /// No description provided for @needsYou.
  ///
  /// In en, this message translates to:
  /// **'Needs you'**
  String get needsYou;

  /// No description provided for @leaveBalance.
  ///
  /// In en, this message translates to:
  /// **'Leave left this year'**
  String get leaveBalance;

  /// No description provided for @ofTotal.
  ///
  /// In en, this message translates to:
  /// **'of {n}'**
  String ofTotal(String n);

  /// No description provided for @peopleIn.
  ///
  /// In en, this message translates to:
  /// **'{n} of {total} in'**
  String peopleIn(int n, int total);

  /// No description provided for @awayCount.
  ///
  /// In en, this message translates to:
  /// **'{n} away'**
  String awayCount(int n);

  /// No description provided for @hUnit.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get hUnit;

  /// No description provided for @mUnit.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get mUnit;

  /// No description provided for @workedToday.
  ///
  /// In en, this message translates to:
  /// **'Worked today'**
  String get workedToday;

  /// No description provided for @openTasksLabel.
  ///
  /// In en, this message translates to:
  /// **'Open tasks'**
  String get openTasksLabel;

  /// No description provided for @leaveLeftLabel.
  ///
  /// In en, this message translates to:
  /// **'Days of leave left'**
  String get leaveLeftLabel;

  /// No description provided for @tables.
  ///
  /// In en, this message translates to:
  /// **'Tables'**
  String get tables;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get files;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @tablesCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 table} other{{n} tables}}'**
  String tablesCount(int n);

  /// No description provided for @recordsCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 record} other{{n} records}}'**
  String recordsCount(int n);

  /// No description provided for @fieldsCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 field} other{{n} fields}}'**
  String fieldsCount(int n);

  /// No description provided for @itemsCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 item} other{{n} items}}'**
  String itemsCount(int n);

  /// No description provided for @searchTables.
  ///
  /// In en, this message translates to:
  /// **'Search tables'**
  String get searchTables;

  /// No description provided for @searchIn.
  ///
  /// In en, this message translates to:
  /// **'Search {name}'**
  String searchIn(String name);

  /// No description provided for @noTables.
  ///
  /// In en, this message translates to:
  /// **'No tables yet'**
  String get noTables;

  /// No description provided for @noTablesSub.
  ///
  /// In en, this message translates to:
  /// **'Tables are created in the desktop app.'**
  String get noTablesSub;

  /// No description provided for @noAccess.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show yet'**
  String get noAccess;

  /// No description provided for @noAccessSub.
  ///
  /// In en, this message translates to:
  /// **'Ask your workspace admin to give your role access to tables.'**
  String get noAccessSub;

  /// No description provided for @permsFailed.
  ///
  /// In en, this message translates to:
  /// **'Your permissions could not be loaded. Pull down to try again.'**
  String get permsFailed;

  /// No description provided for @noRecords.
  ///
  /// In en, this message translates to:
  /// **'No records yet'**
  String get noRecords;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches'**
  String get noMatches;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @newestFirst.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get newestFirst;

  /// No description provided for @oldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get oldestFirst;

  /// No description provided for @recentlyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Recently updated'**
  String get recentlyUpdated;

  /// No description provided for @ascendingBy.
  ///
  /// In en, this message translates to:
  /// **'{name}, low to high'**
  String ascendingBy(String name);

  /// No description provided for @descendingBy.
  ///
  /// In en, this message translates to:
  /// **'{name}, high to low'**
  String descendingBy(String name);

  /// No description provided for @newRecord.
  ///
  /// In en, this message translates to:
  /// **'New record'**
  String get newRecord;

  /// No description provided for @newIn.
  ///
  /// In en, this message translates to:
  /// **'New in {name}'**
  String newIn(String name);

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteRecord.
  ///
  /// In en, this message translates to:
  /// **'Delete record'**
  String get deleteRecord;

  /// No description provided for @deleteRecordAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete this record? This cannot be undone.'**
  String get deleteRecordAsk;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @deleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get deleted;

  /// No description provided for @couldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Check your connection and your permissions.'**
  String get couldNotSave;

  /// No description provided for @couldNotDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete'**
  String get couldNotDelete;

  /// No description provided for @fieldNeeded.
  ///
  /// In en, this message translates to:
  /// **'{name} is needed'**
  String fieldNeeded(String name);

  /// No description provided for @fieldNotNumber.
  ///
  /// In en, this message translates to:
  /// **'{name} must be a number'**
  String fieldNotNumber(String name);

  /// No description provided for @fieldRange.
  ///
  /// In en, this message translates to:
  /// **'{name} must be between {min} and {max}'**
  String fieldRange(String name, String min, String max);

  /// No description provided for @createdOn.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get createdOn;

  /// No description provided for @updatedOn.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get updatedOn;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @editOnDesktop.
  ///
  /// In en, this message translates to:
  /// **'Edit on desktop'**
  String get editOnDesktop;

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get choose;

  /// No description provided for @chooseRecord.
  ///
  /// In en, this message translates to:
  /// **'Choose a record'**
  String get chooseRecord;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @addFile.
  ///
  /// In en, this message translates to:
  /// **'Add file'**
  String get addFile;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @photoLibrary.
  ///
  /// In en, this message translates to:
  /// **'Photo library'**
  String get photoLibrary;

  /// No description provided for @chooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get chooseFile;

  /// No description provided for @upload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get upload;

  /// No description provided for @uploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading {name}'**
  String uploading(String name);

  /// No description provided for @uploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get uploadFailed;

  /// No description provided for @uploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get uploaded;

  /// No description provided for @folders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get folders;

  /// No description provided for @emptyFolder.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get emptyFolder;

  /// No description provided for @searchFolder.
  ///
  /// In en, this message translates to:
  /// **'Search this folder'**
  String get searchFolder;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @openElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Open in another app'**
  String get openElsewhere;

  /// No description provided for @deleteFile.
  ///
  /// In en, this message translates to:
  /// **'Delete file'**
  String get deleteFile;

  /// No description provided for @deleteFileAsk.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”? This cannot be undone.'**
  String deleteFileAsk(String name);

  /// No description provided for @couldNotRename.
  ///
  /// In en, this message translates to:
  /// **'Could not rename'**
  String get couldNotRename;

  /// No description provided for @couldNotOpen.
  ///
  /// In en, this message translates to:
  /// **'Could not open this file'**
  String get couldNotOpen;

  /// No description provided for @fileGone.
  ///
  /// In en, this message translates to:
  /// **'File not found'**
  String get fileGone;

  /// No description provided for @usedOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {total} used'**
  String usedOf(String used, String total);

  /// No description provided for @usedOnly.
  ///
  /// In en, this message translates to:
  /// **'{used} used'**
  String usedOnly(String used);

  /// No description provided for @allTables.
  ///
  /// In en, this message translates to:
  /// **'All tables'**
  String get allTables;

  /// No description provided for @recentFiles.
  ///
  /// In en, this message translates to:
  /// **'Recent files'**
  String get recentFiles;

  /// No description provided for @lockedField.
  ///
  /// In en, this message translates to:
  /// **'You can\'t change this field'**
  String get lockedField;

  /// No description provided for @accessDenied.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have access to this'**
  String get accessDenied;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @noPreview.
  ///
  /// In en, this message translates to:
  /// **'No preview for this kind of file'**
  String get noPreview;

  /// No description provided for @topLevel.
  ///
  /// In en, this message translates to:
  /// **'All files'**
  String get topLevel;

  /// No description provided for @recordsLabel.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get recordsLabel;

  /// No description provided for @filesLabel.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesLabel;

  /// No description provided for @storageLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storageLabel;

  /// No description provided for @yourData.
  ///
  /// In en, this message translates to:
  /// **'Your workspace'**
  String get yourData;

  /// No description provided for @searchRecords.
  ///
  /// In en, this message translates to:
  /// **'Search records'**
  String get searchRecords;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'{n} selected'**
  String selected(int n);

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardTitle;

  /// No description provided for @discardAsk.
  ///
  /// In en, this message translates to:
  /// **'What you changed here has not been saved.'**
  String get discardAsk;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @needsDesktop.
  ///
  /// In en, this message translates to:
  /// **'{name} can only be filled in on the desktop, so this record has to be added there.'**
  String needsDesktop(String name);

  /// No description provided for @tooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file is too large to open on the phone'**
  String get tooLarge;

  /// No description provided for @fetching.
  ///
  /// In en, this message translates to:
  /// **'Getting the file…'**
  String get fetching;

  /// No description provided for @tapToRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load more. Tap to try again.'**
  String get tapToRetry;

  /// No description provided for @remoteWork.
  ///
  /// In en, this message translates to:
  /// **'Remote work'**
  String get remoteWork;

  /// No description provided for @remoteWorkSub.
  ///
  /// In en, this message translates to:
  /// **'Ask to check in away from your work site'**
  String get remoteWorkSub;

  /// No description provided for @asksForRemote.
  ///
  /// In en, this message translates to:
  /// **'{name} asks to work remotely for {days, plural, =1{1 day} other{{days} days}}'**
  String asksForRemote(String name, int days);

  /// No description provided for @fenceOutside.
  ///
  /// In en, this message translates to:
  /// **'You\'re {distance} from {site}'**
  String fenceOutside(String distance, String site);

  /// No description provided for @fenceOutsideSub.
  ///
  /// In en, this message translates to:
  /// **'Check in once you are within {radius} m of it.'**
  String fenceOutsideSub(int radius);

  /// No description provided for @fenceRough.
  ///
  /// In en, this message translates to:
  /// **'Your position isn\'t precise enough'**
  String get fenceRough;

  /// No description provided for @fenceRoughSub.
  ///
  /// In en, this message translates to:
  /// **'Move somewhere with a clearer signal, or turn on precise location, and try again.'**
  String get fenceRoughSub;

  /// No description provided for @fenceNoSites.
  ///
  /// In en, this message translates to:
  /// **'Check-in isn\'t set up yet'**
  String get fenceNoSites;

  /// No description provided for @fenceNoSitesSub.
  ///
  /// In en, this message translates to:
  /// **'Ask HR to add a work site with a location.'**
  String get fenceNoSitesSub;

  /// No description provided for @locOff.
  ///
  /// In en, this message translates to:
  /// **'Location is turned off'**
  String get locOff;

  /// No description provided for @locOffSub.
  ///
  /// In en, this message translates to:
  /// **'Turn on location so ElvenDB can tell you are at your work site.'**
  String get locOffSub;

  /// No description provided for @locDenied.
  ///
  /// In en, this message translates to:
  /// **'ElvenDB can\'t see where you are'**
  String get locDenied;

  /// No description provided for @locDeniedSub.
  ///
  /// In en, this message translates to:
  /// **'Allow location for ElvenDB to check in at your work site. It is read only when you check in or out.'**
  String get locDeniedSub;

  /// No description provided for @locMocked.
  ///
  /// In en, this message translates to:
  /// **'A mock location is in use'**
  String get locMocked;

  /// No description provided for @locMockedSub.
  ///
  /// In en, this message translates to:
  /// **'Turn off mock locations on this phone, then try again.'**
  String get locMockedSub;

  /// No description provided for @locTimeout.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t find your position'**
  String get locTimeout;

  /// No description provided for @locTimeoutSub.
  ///
  /// In en, this message translates to:
  /// **'Try again somewhere with a clearer view of the sky.'**
  String get locTimeoutSub;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @askRemote.
  ///
  /// In en, this message translates to:
  /// **'Ask to work remotely'**
  String get askRemote;

  /// No description provided for @remoteIntro.
  ///
  /// In en, this message translates to:
  /// **'Ask to check in away from your work site on these days. Someone who approves leave decides.'**
  String get remoteIntro;

  /// No description provided for @fromDay.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromDay;

  /// No description provided for @toDay.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toDay;

  /// No description provided for @reasonOptional.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get reasonOptional;

  /// No description provided for @yourRequests.
  ///
  /// In en, this message translates to:
  /// **'Your requests'**
  String get yourRequests;

  /// No description provided for @noRequests.
  ///
  /// In en, this message translates to:
  /// **'No requests yet'**
  String get noRequests;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get statusRejected;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @cancelRequest.
  ///
  /// In en, this message translates to:
  /// **'Cancel request'**
  String get cancelRequest;

  /// No description provided for @locating.
  ///
  /// In en, this message translates to:
  /// **'Finding where you are…'**
  String get locating;

  /// No description provided for @locImpreciseSub.
  ///
  /// In en, this message translates to:
  /// **'ElvenDB is only allowed your approximate location. Turn on precise location for it in settings, then try again.'**
  String get locImpreciseSub;

  /// No description provided for @upNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get upNext;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @money.
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get money;

  /// No description provided for @finMine.
  ///
  /// In en, this message translates to:
  /// **'Mine'**
  String get finMine;

  /// No description provided for @finEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get finEveryone;

  /// No description provided for @finCollectedToday.
  ///
  /// In en, this message translates to:
  /// **'Collected today'**
  String get finCollectedToday;

  /// No description provided for @finCollected.
  ///
  /// In en, this message translates to:
  /// **'collected'**
  String get finCollected;

  /// No description provided for @finCollectionRate.
  ///
  /// In en, this message translates to:
  /// **'Collection rate'**
  String get finCollectionRate;

  /// No description provided for @finLoansDueLabel.
  ///
  /// In en, this message translates to:
  /// **'Loans due'**
  String get finLoansDueLabel;

  /// No description provided for @finLateLoans.
  ///
  /// In en, this message translates to:
  /// **'Late loans'**
  String get finLateLoans;

  /// No description provided for @finHighRisk.
  ///
  /// In en, this message translates to:
  /// **'High risk'**
  String get finHighRisk;

  /// No description provided for @finDefaulted.
  ///
  /// In en, this message translates to:
  /// **'Defaulted'**
  String get finDefaulted;

  /// No description provided for @finDelinquent.
  ///
  /// In en, this message translates to:
  /// **'Delinquent'**
  String get finDelinquent;

  /// No description provided for @finDaysRange.
  ///
  /// In en, this message translates to:
  /// **'{a}–{b} days'**
  String finDaysRange(int a, int b);

  /// No description provided for @finDaysOver.
  ///
  /// In en, this message translates to:
  /// **'{n}+ days'**
  String finDaysOver(int n);

  /// No description provided for @finWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get finWaiting;

  /// No description provided for @finToDisburse.
  ///
  /// In en, this message translates to:
  /// **'To disburse'**
  String get finToDisburse;

  /// No description provided for @finPendingApproval.
  ///
  /// In en, this message translates to:
  /// **'To approve'**
  String get finPendingApproval;

  /// No description provided for @finVaults.
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get finVaults;

  /// No description provided for @finOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get finOutstanding;

  /// No description provided for @finActiveLoans.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{No active loans} =1{1 active loan} other{{n} active loans}}'**
  String finActiveLoans(int n);

  /// No description provided for @finActiveLoansLabel.
  ///
  /// In en, this message translates to:
  /// **'Active loans'**
  String get finActiveLoansLabel;

  /// No description provided for @finLoans.
  ///
  /// In en, this message translates to:
  /// **'Loans'**
  String get finLoans;

  /// No description provided for @finNoneDue.
  ///
  /// In en, this message translates to:
  /// **'No loans due today'**
  String get finNoneDue;

  /// No description provided for @finNoneOverdue.
  ///
  /// In en, this message translates to:
  /// **'No overdue loans'**
  String get finNoneOverdue;

  /// No description provided for @finNoneHighRisk.
  ///
  /// In en, this message translates to:
  /// **'No high-risk loans'**
  String get finNoneHighRisk;

  /// No description provided for @finNoneDefaulted.
  ///
  /// In en, this message translates to:
  /// **'No defaulted loans'**
  String get finNoneDefaulted;

  /// No description provided for @finNoneDelinquent.
  ///
  /// In en, this message translates to:
  /// **'No delinquent accounts'**
  String get finNoneDelinquent;

  /// No description provided for @finNoneApproved.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting to be disbursed'**
  String get finNoneApproved;

  /// No description provided for @finNonePending.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting for approval'**
  String get finNonePending;

  /// No description provided for @finDueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String finDueOn(String date);

  /// No description provided for @finDaysOverdue.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{Late} =1{1 day late} other{{n} days late}}'**
  String finDaysOverdue(int n);

  /// No description provided for @finApprovedOn.
  ///
  /// In en, this message translates to:
  /// **'Approved {date}'**
  String finApprovedOn(String date);

  /// No description provided for @finSubmittedOn.
  ///
  /// In en, this message translates to:
  /// **'Submitted {date}'**
  String finSubmittedOn(String date);

  /// No description provided for @finStatusIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete'**
  String get finStatusIncomplete;

  /// No description provided for @finStatusOngoing.
  ///
  /// In en, this message translates to:
  /// **'Ongoing'**
  String get finStatusOngoing;

  /// No description provided for @finStatusCleared.
  ///
  /// In en, this message translates to:
  /// **'Cleared'**
  String get finStatusCleared;

  /// No description provided for @finStatusTerminated.
  ///
  /// In en, this message translates to:
  /// **'Terminated'**
  String get finStatusTerminated;

  /// No description provided for @finStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get finStatusRejected;

  /// No description provided for @finStatusArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get finStatusArchived;

  /// No description provided for @finCurrentBalance.
  ///
  /// In en, this message translates to:
  /// **'Current balance'**
  String get finCurrentBalance;

  /// No description provided for @finPaidOf.
  ///
  /// In en, this message translates to:
  /// **'{paid} paid of {total}'**
  String finPaidOf(String paid, String total);

  /// No description provided for @finTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get finTerms;

  /// No description provided for @finPrincipal.
  ///
  /// In en, this message translates to:
  /// **'Principal'**
  String get finPrincipal;

  /// No description provided for @finAnnualRate.
  ///
  /// In en, this message translates to:
  /// **'Annual rate'**
  String get finAnnualRate;

  /// No description provided for @finCompound.
  ///
  /// In en, this message translates to:
  /// **'compound'**
  String get finCompound;

  /// No description provided for @finTerm.
  ///
  /// In en, this message translates to:
  /// **'Term'**
  String get finTerm;

  /// No description provided for @finInstallments.
  ///
  /// In en, this message translates to:
  /// **'Installments'**
  String get finInstallments;

  /// No description provided for @finInstallment.
  ///
  /// In en, this message translates to:
  /// **'Installment'**
  String get finInstallment;

  /// No description provided for @finInterest.
  ///
  /// In en, this message translates to:
  /// **'Interest'**
  String get finInterest;

  /// No description provided for @finTotal.
  ///
  /// In en, this message translates to:
  /// **'Total to repay'**
  String get finTotal;

  /// No description provided for @finWeeks.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 week} other{{n} weeks}}'**
  String finWeeks(int n);

  /// No description provided for @finMonths.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 month} other{{n} months}}'**
  String finMonths(int n);

  /// No description provided for @finQuarters.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 quarter} other{{n} quarters}}'**
  String finQuarters(int n);

  /// No description provided for @finYears.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 year} other{{n} years}}'**
  String finYears(int n);

  /// No description provided for @finWeekly.
  ///
  /// In en, this message translates to:
  /// **'weekly'**
  String get finWeekly;

  /// No description provided for @finMonthly.
  ///
  /// In en, this message translates to:
  /// **'monthly'**
  String get finMonthly;

  /// No description provided for @finQuarterly.
  ///
  /// In en, this message translates to:
  /// **'quarterly'**
  String get finQuarterly;

  /// No description provided for @finYearly.
  ///
  /// In en, this message translates to:
  /// **'yearly'**
  String get finYearly;

  /// No description provided for @finFees.
  ///
  /// In en, this message translates to:
  /// **'Fees'**
  String get finFees;

  /// No description provided for @finProcessingFee.
  ///
  /// In en, this message translates to:
  /// **'Processing fee'**
  String get finProcessingFee;

  /// No description provided for @finInsuranceFee.
  ///
  /// In en, this message translates to:
  /// **'Insurance fee'**
  String get finInsuranceFee;

  /// No description provided for @finPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get finPaid;

  /// No description provided for @finNotPaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid'**
  String get finNotPaid;

  /// No description provided for @finOfficer.
  ///
  /// In en, this message translates to:
  /// **'Loan officer'**
  String get finOfficer;

  /// No description provided for @finVault.
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get finVault;

  /// No description provided for @finIssued.
  ///
  /// In en, this message translates to:
  /// **'Issued'**
  String get finIssued;

  /// No description provided for @finNextDue.
  ///
  /// In en, this message translates to:
  /// **'Next due'**
  String get finNextDue;

  /// No description provided for @finSchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get finSchedule;

  /// No description provided for @finPaidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid {date}'**
  String finPaidOn(String date);

  /// No description provided for @finPaidSoFar.
  ///
  /// In en, this message translates to:
  /// **'{amount} paid'**
  String finPaidSoFar(String amount);

  /// No description provided for @finNoSchedule.
  ///
  /// In en, this message translates to:
  /// **'The schedule appears once the loan is paid out.'**
  String get finNoSchedule;

  /// No description provided for @finScheduleFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the schedule'**
  String get finScheduleFailed;

  /// No description provided for @finBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get finBalance;

  /// No description provided for @finThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get finThisMonth;

  /// No description provided for @finRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get finRevenue;

  /// No description provided for @finSpend.
  ///
  /// In en, this message translates to:
  /// **'Expenditure'**
  String get finSpend;

  /// No description provided for @finCashFlow.
  ///
  /// In en, this message translates to:
  /// **'Cash flow'**
  String get finCashFlow;

  /// No description provided for @finLast12.
  ///
  /// In en, this message translates to:
  /// **'Last 12 months'**
  String get finLast12;

  /// No description provided for @finFlowFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the cash flow'**
  String get finFlowFailed;

  /// No description provided for @finDueFromLoans.
  ///
  /// In en, this message translates to:
  /// **'Due from loans today'**
  String get finDueFromLoans;

  /// No description provided for @finRepayDue.
  ///
  /// In en, this message translates to:
  /// **'{name} has a repayment due today'**
  String finRepayDue(String name);

  /// No description provided for @finLoanOverdue.
  ///
  /// In en, this message translates to:
  /// **'{name} is behind on a loan'**
  String finLoanOverdue(String name);

  /// No description provided for @finCopyNumber.
  ///
  /// In en, this message translates to:
  /// **'Copy number'**
  String get finCopyNumber;

  /// No description provided for @finNoVaults.
  ///
  /// In en, this message translates to:
  /// **'No vaults yet'**
  String get finNoVaults;

  /// No description provided for @finSeeAllVaults.
  ///
  /// In en, this message translates to:
  /// **'See all {n}'**
  String finSeeAllVaults(int n);

  /// No description provided for @finDueTodayAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount} due today'**
  String finDueTodayAmount(String amount);

  /// No description provided for @finRepaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get finRepaid;

  /// No description provided for @finDueSince.
  ///
  /// In en, this message translates to:
  /// **'Due since'**
  String get finDueSince;

  /// No description provided for @finRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get finRecordPayment;

  /// No description provided for @finInstallmentOf.
  ///
  /// In en, this message translates to:
  /// **'Installment {n} of {count}'**
  String finInstallmentOf(int n, int count);

  /// No description provided for @finInstallmentNo.
  ///
  /// In en, this message translates to:
  /// **'Installment {n}'**
  String finInstallmentNo(int n);

  /// No description provided for @finAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get finAmount;

  /// No description provided for @finPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial payment'**
  String get finPartial;

  /// No description provided for @finPartialSub.
  ///
  /// In en, this message translates to:
  /// **'Take less than is due on this installment'**
  String get finPartialSub;

  /// No description provided for @finPayDate.
  ///
  /// In en, this message translates to:
  /// **'Payment date'**
  String get finPayDate;

  /// No description provided for @finLeftOnInstallment.
  ///
  /// In en, this message translates to:
  /// **'{amount} left on this installment'**
  String finLeftOnInstallment(String amount);

  /// No description provided for @finOwedOnLoan.
  ///
  /// In en, this message translates to:
  /// **'{amount} still owed on the loan'**
  String finOwedOnLoan(String amount);

  /// No description provided for @finPayNoFund.
  ///
  /// In en, this message translates to:
  /// **'This loan has no vault to pay into yet.'**
  String get finPayNoFund;

  /// No description provided for @finPayNoAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount received.'**
  String get finPayNoAmount;

  /// No description provided for @finPayNotPositive.
  ///
  /// In en, this message translates to:
  /// **'The amount must be more than zero.'**
  String get finPayNotPositive;

  /// No description provided for @finPayOver.
  ///
  /// In en, this message translates to:
  /// **'That is more than the {amount} still owed on this loan.'**
  String finPayOver(String amount);

  /// No description provided for @finPayFuture.
  ///
  /// In en, this message translates to:
  /// **'The payment date can\'t be in the future.'**
  String get finPayFuture;

  /// No description provided for @finPayUnknownOwed.
  ///
  /// In en, this message translates to:
  /// **'What is still owed on this loan can\'t be read here. Record the payment on the desktop.'**
  String get finPayUnknownOwed;

  /// No description provided for @finNoOutstanding.
  ///
  /// In en, this message translates to:
  /// **'No outstanding installments'**
  String get finNoOutstanding;

  /// No description provided for @finContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get finContinue;

  /// No description provided for @finPayConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Record this payment?'**
  String get finPayConfirmTitle;

  /// No description provided for @finPayConfirm.
  ///
  /// In en, this message translates to:
  /// **'Received from {name} on {date}.'**
  String finPayConfirm(String name, String date);

  /// No description provided for @finPayConfirmToday.
  ///
  /// In en, this message translates to:
  /// **'Received from {name} today, {date}.'**
  String finPayConfirmToday(String name, String date);

  /// No description provided for @finPayConfirmNote.
  ///
  /// In en, this message translates to:
  /// **'It goes to installment {n}, into {vault}. It can\'t be undone from the phone.'**
  String finPayConfirmNote(int n, String vault);

  /// No description provided for @finPayConfirmNoteBare.
  ///
  /// In en, this message translates to:
  /// **'It goes to installment {n}. It can\'t be undone from the phone.'**
  String finPayConfirmNoteBare(int n);

  /// No description provided for @finPayRecorded.
  ///
  /// In en, this message translates to:
  /// **'Payment recorded'**
  String get finPayRecorded;

  /// No description provided for @finPayUnknownTitle.
  ///
  /// In en, this message translates to:
  /// **'This payment may not have gone through'**
  String get finPayUnknownTitle;

  /// No description provided for @finPayUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer came back, so it may or may not have been recorded. Check the loan\'s balance and schedule before trying again.'**
  String get finPayUnknown;

  /// No description provided for @finPayRefusedTitle.
  ///
  /// In en, this message translates to:
  /// **'The server refused this payment'**
  String get finPayRefusedTitle;

  /// No description provided for @finPayRefused.
  ///
  /// In en, this message translates to:
  /// **'It gave no reason.'**
  String get finPayRefused;

  /// No description provided for @finCheckLoanFirst.
  ///
  /// In en, this message translates to:
  /// **'Check the loan before trying again.'**
  String get finCheckLoanFirst;

  /// No description provided for @finPayMovedTitle.
  ///
  /// In en, this message translates to:
  /// **'This loan has changed'**
  String get finPayMovedTitle;

  /// No description provided for @finPayMoved.
  ///
  /// In en, this message translates to:
  /// **'Someone has acted on it since you opened it, so nothing was sent. Look at it again before recording a payment.'**
  String get finPayMoved;

  /// No description provided for @finPayUnsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing was sent'**
  String get finPayUnsentTitle;

  /// No description provided for @finPayUnsent.
  ///
  /// In en, this message translates to:
  /// **'The loan couldn\'t be checked just now, so the payment was not sent. Try again in a moment.'**
  String get finPayUnsent;

  /// No description provided for @finCheckLoan.
  ///
  /// In en, this message translates to:
  /// **'Check the loan'**
  String get finCheckLoan;

  /// No description provided for @finApproveTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve this loan?'**
  String get finApproveTitle;

  /// No description provided for @finApproveNote.
  ///
  /// In en, this message translates to:
  /// **'Once approved it waits to be paid out: its vault is chosen, its fees are taken, then it is disbursed.'**
  String get finApproveNote;

  /// No description provided for @finApproved.
  ///
  /// In en, this message translates to:
  /// **'Loan approved'**
  String get finApproved;

  /// No description provided for @finApproveMoved.
  ///
  /// In en, this message translates to:
  /// **'This loan is no longer pending.'**
  String get finApproveMoved;

  /// No description provided for @finApproveDenied.
  ///
  /// In en, this message translates to:
  /// **'You can\'t approve this loan.'**
  String get finApproveDenied;

  /// No description provided for @finApproveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t approve the loan. Check it before trying again.'**
  String get finApproveFailed;

  /// No description provided for @finLoanToApprove.
  ///
  /// In en, this message translates to:
  /// **'Loan to approve'**
  String get finLoanToApprove;

  /// No description provided for @finAsksApproval.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s loan is waiting for approval'**
  String finAsksApproval(String name);

  /// No description provided for @finPayOverInstallment.
  ///
  /// In en, this message translates to:
  /// **'That is more than the {amount} left on this installment. Record the rest separately.'**
  String finPayOverInstallment(String amount);

  /// No description provided for @finPayUnableTitle.
  ///
  /// In en, this message translates to:
  /// **'This payment can\'t be recorded here'**
  String get finPayUnableTitle;

  /// No description provided for @finPayUnable.
  ///
  /// In en, this message translates to:
  /// **'Who is paying couldn\'t be read from the loan\'s account, so nothing was sent. Record the payment on the desktop.'**
  String get finPayUnable;

  /// No description provided for @elvenAi.
  ///
  /// In en, this message translates to:
  /// **'ElvenAI'**
  String get elvenAi;

  /// No description provided for @aiAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask anything'**
  String get aiAsk;

  /// No description provided for @aiNewChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get aiNewChat;

  /// No description provided for @aiNoChats.
  ///
  /// In en, this message translates to:
  /// **'Nothing asked yet'**
  String get aiNoChats;

  /// No description provided for @aiNoChatsSub.
  ///
  /// In en, this message translates to:
  /// **'What you ask is kept here, on this phone only.'**
  String get aiNoChatsSub;

  /// No description provided for @aiKeptHere.
  ///
  /// In en, this message translates to:
  /// **'Kept on this phone only. The {count} most recent are held.'**
  String aiKeptHere(int count);

  /// No description provided for @aiSearch.
  ///
  /// In en, this message translates to:
  /// **'Search conversations'**
  String get aiSearch;

  /// No description provided for @aiYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get aiYesterday;

  /// No description provided for @aiLastWeek.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get aiLastWeek;

  /// No description provided for @aiEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get aiEarlier;

  /// No description provided for @aiRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Name this conversation'**
  String get aiRenameTitle;

  /// No description provided for @aiDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this conversation?'**
  String get aiDeleteTitle;

  /// No description provided for @aiDeleteAsk.
  ///
  /// In en, this message translates to:
  /// **'It is removed from this phone and cannot be brought back.'**
  String get aiDeleteAsk;

  /// No description provided for @aiUsageFree.
  ///
  /// In en, this message translates to:
  /// **'{used} of {total} free questions asked this month'**
  String aiUsageFree(int used, int total);

  /// No description provided for @aiUsageOver.
  ///
  /// In en, this message translates to:
  /// **'This month\'s free questions are used up'**
  String get aiUsageOver;

  /// No description provided for @aiSuggestion1.
  ///
  /// In en, this message translates to:
  /// **'Summarise what changed in my data this week'**
  String get aiSuggestion1;

  /// No description provided for @aiSuggestion2.
  ///
  /// In en, this message translates to:
  /// **'Which records need attention today?'**
  String get aiSuggestion2;

  /// No description provided for @aiSuggestion3.
  ///
  /// In en, this message translates to:
  /// **'Show the top 10 records by amount'**
  String get aiSuggestion3;

  /// No description provided for @aiSuggestion4.
  ///
  /// In en, this message translates to:
  /// **'Explain how my tables are linked'**
  String get aiSuggestion4;

  /// No description provided for @aiDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'ElvenAI isn\'t human. It can make mistakes, so double-check it.'**
  String get aiDisclaimer;

  /// No description provided for @aiStopped.
  ///
  /// In en, this message translates to:
  /// **'You stopped this response'**
  String get aiStopped;

  /// No description provided for @aiFailed.
  ///
  /// In en, this message translates to:
  /// **'Sorry, I am not able to provide a response at the moment.'**
  String get aiFailed;

  /// No description provided for @aiFaultAuth.
  ///
  /// In en, this message translates to:
  /// **'ElvenAI didn\'t accept your sign-in. Sign out and in again.'**
  String get aiFaultAuth;

  /// No description provided for @aiFaultNetwork.
  ///
  /// In en, this message translates to:
  /// **'The connection was lost. Check your network and try again.'**
  String get aiFaultNetwork;

  /// No description provided for @aiFaultGone.
  ///
  /// In en, this message translates to:
  /// **'This answer is no longer kept. Ask again.'**
  String get aiFaultGone;

  /// No description provided for @aiFaultUsage.
  ///
  /// In en, this message translates to:
  /// **'Usage fees are owed. Top up to continue.'**
  String get aiFaultUsage;

  /// No description provided for @aiThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get aiThinking;

  /// No description provided for @aiReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get aiReconnecting;

  /// No description provided for @aiCompacting.
  ///
  /// In en, this message translates to:
  /// **'Compacting our conversation so we can keep chatting…'**
  String get aiCompacting;

  /// No description provided for @aiCompacted.
  ///
  /// In en, this message translates to:
  /// **'Memory snapshot ready. Resuming conversation…'**
  String get aiCompacted;

  /// No description provided for @aiWriting.
  ///
  /// In en, this message translates to:
  /// **'Writing the reply…'**
  String get aiWriting;

  /// No description provided for @aiPlanProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} steps'**
  String aiPlanProgress(int done, int total);

  /// No description provided for @aiActions.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 action} other{{count} actions}}'**
  String aiActions(int count);

  /// No description provided for @aiStepSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching {table}…'**
  String aiStepSearching(String table);

  /// No description provided for @aiStepSearched.
  ///
  /// In en, this message translates to:
  /// **'Searched {table}'**
  String aiStepSearched(String table);

  /// No description provided for @aiStepCounting.
  ///
  /// In en, this message translates to:
  /// **'Counting {table}…'**
  String aiStepCounting(String table);

  /// No description provided for @aiStepCounted.
  ///
  /// In en, this message translates to:
  /// **'Counted {table}'**
  String aiStepCounted(String table);

  /// No description provided for @aiStepExploring.
  ///
  /// In en, this message translates to:
  /// **'Following links from {table}…'**
  String aiStepExploring(String table);

  /// No description provided for @aiStepExplored.
  ///
  /// In en, this message translates to:
  /// **'Followed links from {table}'**
  String aiStepExplored(String table);

  /// No description provided for @aiStepOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening a file…'**
  String get aiStepOpening;

  /// No description provided for @aiStepOpened.
  ///
  /// In en, this message translates to:
  /// **'Opened {name}'**
  String aiStepOpened(String name);

  /// No description provided for @aiStepMakingPdf.
  ///
  /// In en, this message translates to:
  /// **'Making the report {name}…'**
  String aiStepMakingPdf(String name);

  /// No description provided for @aiStepMadePdf.
  ///
  /// In en, this message translates to:
  /// **'Made the report {name}'**
  String aiStepMadePdf(String name);

  /// No description provided for @aiStepMakingDeck.
  ///
  /// In en, this message translates to:
  /// **'Making the deck {name}…'**
  String aiStepMakingDeck(String name);

  /// No description provided for @aiStepMadeDeck.
  ///
  /// In en, this message translates to:
  /// **'Made the deck {name}'**
  String aiStepMadeDeck(String name);

  /// No description provided for @aiStepTotalling.
  ///
  /// In en, this message translates to:
  /// **'Working out totals in {table}…'**
  String aiStepTotalling(String table);

  /// No description provided for @aiStepTotalled.
  ///
  /// In en, this message translates to:
  /// **'Worked out totals in {table}'**
  String aiStepTotalled(String table);

  /// No description provided for @aiStepMakingSheet.
  ///
  /// In en, this message translates to:
  /// **'Making the spreadsheet {name}…'**
  String aiStepMakingSheet(String name);

  /// No description provided for @aiStepMadeSheet.
  ///
  /// In en, this message translates to:
  /// **'Made the spreadsheet {name}'**
  String aiStepMadeSheet(String name);

  /// No description provided for @aiStepDrafting.
  ///
  /// In en, this message translates to:
  /// **'Drafting an action for {table}…'**
  String aiStepDrafting(String table);

  /// No description provided for @aiStepDrafted.
  ///
  /// In en, this message translates to:
  /// **'Drafted an action for {table}'**
  String aiStepDrafted(String table);

  /// No description provided for @aiStepDesigning.
  ///
  /// In en, this message translates to:
  /// **'Designing {name}…'**
  String aiStepDesigning(String name);

  /// No description provided for @aiStepDesigned.
  ///
  /// In en, this message translates to:
  /// **'Designed {name}'**
  String aiStepDesigned(String name);

  /// No description provided for @aiStepRecords.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 record} other{{count} records}}'**
  String aiStepRecords(int count);

  /// No description provided for @aiStepPages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String aiStepPages(int count);

  /// No description provided for @aiStepSlides.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 slide} other{{count} slides}}'**
  String aiStepSlides(int count);

  /// No description provided for @aiStepFailed.
  ///
  /// In en, this message translates to:
  /// **'didn\'t work'**
  String get aiStepFailed;

  /// No description provided for @aiProgress.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get aiProgress;

  /// No description provided for @aiPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get aiPlan;

  /// No description provided for @aiDid.
  ///
  /// In en, this message translates to:
  /// **'What it did'**
  String get aiDid;

  /// No description provided for @aiMade.
  ///
  /// In en, this message translates to:
  /// **'Files it made'**
  String get aiMade;

  /// No description provided for @aiSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get aiSources;

  /// No description provided for @aiShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String aiShowAll(int count);

  /// No description provided for @aiShowFewer.
  ///
  /// In en, this message translates to:
  /// **'Show fewer'**
  String get aiShowFewer;

  /// No description provided for @aiChartNote.
  ///
  /// In en, this message translates to:
  /// **'A chart, {title}, goes with this answer. Open ElvenDB on your computer to see it.'**
  String aiChartNote(String title);

  /// No description provided for @aiChartNoteBare.
  ///
  /// In en, this message translates to:
  /// **'A chart goes with this answer. Open ElvenDB on your computer to see it.'**
  String get aiChartNoteBare;

  /// No description provided for @aiActionNote.
  ///
  /// In en, this message translates to:
  /// **'Open ElvenDB on your computer to approve this. Nothing is sent or changed until you do.'**
  String get aiActionNote;

  /// No description provided for @aiDesignNote.
  ///
  /// In en, this message translates to:
  /// **'ElvenAI designed {name}. Open ElvenDB on your computer to create it.'**
  String aiDesignNote(String name);

  /// No description provided for @aiDesignNoteBare.
  ///
  /// In en, this message translates to:
  /// **'ElvenAI drew up a design. Open ElvenDB on your computer to create it.'**
  String get aiDesignNoteBare;

  /// No description provided for @aiCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get aiCopy;

  /// No description provided for @aiGood.
  ///
  /// In en, this message translates to:
  /// **'Good answer'**
  String get aiGood;

  /// No description provided for @aiBad.
  ///
  /// In en, this message translates to:
  /// **'Bad answer'**
  String get aiBad;

  /// No description provided for @aiSourceUnnamed.
  ///
  /// In en, this message translates to:
  /// **'Unnamed record'**
  String get aiSourceUnnamed;

  /// No description provided for @aiOwedAdmin.
  ///
  /// In en, this message translates to:
  /// **'Your account has outstanding usage fees ({amount}). Top up to continue using ElvenAI.'**
  String aiOwedAdmin(String amount);

  /// No description provided for @aiOwedMember.
  ///
  /// In en, this message translates to:
  /// **'Your organization has outstanding usage fees ({amount}). Contact your administrator to top up.'**
  String aiOwedMember(String amount);

  /// No description provided for @aiNoBalanceAdmin.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used this month\'s free ElvenAI usage and your balance is empty. Top up to continue.'**
  String get aiNoBalanceAdmin;

  /// No description provided for @aiNoBalanceMember.
  ///
  /// In en, this message translates to:
  /// **'Your organization\'s free ElvenAI usage for this month is used up and its balance is empty. Contact your administrator to top up.'**
  String get aiNoBalanceMember;

  /// No description provided for @aiSpendLimitAdmin.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached your monthly token limit and spending limit. Your access will resume next billing cycle.'**
  String get aiSpendLimitAdmin;

  /// No description provided for @aiSpendLimitMember.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached your monthly token limit and your organization\'s Extra Usage spending limit. Your access will resume next billing cycle.'**
  String get aiSpendLimitMember;

  /// No description provided for @aiLimitAdmin.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached your monthly token limit. Enable Extra Usage in your settings to continue.'**
  String get aiLimitAdmin;

  /// No description provided for @aiLimitMember.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached your monthly token limit. Contact your administrator to enable Extra Usage.'**
  String get aiLimitMember;

  /// No description provided for @aiBilledAdmin.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used up this month\'s free quota. Additional messages are now billed to your plan.'**
  String get aiBilledAdmin;

  /// No description provided for @aiBilledMember.
  ///
  /// In en, this message translates to:
  /// **'This month\'s free quota has been used up. Additional messages will be billed to your organization.'**
  String get aiBilledMember;

  /// No description provided for @aiLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the link'**
  String get aiLinkFailed;

  /// No description provided for @hrMyProfile.
  ///
  /// In en, this message translates to:
  /// **'My profile'**
  String get hrMyProfile;

  /// No description provided for @hrMyPayslips.
  ///
  /// In en, this message translates to:
  /// **'My payslips'**
  String get hrMyPayslips;

  /// No description provided for @hrProfileSub.
  ///
  /// In en, this message translates to:
  /// **'Details, leave and attendance'**
  String get hrProfileSub;

  /// No description provided for @hrPayslipsSub.
  ///
  /// In en, this message translates to:
  /// **'Your pay, month by month'**
  String get hrPayslipsSub;

  /// No description provided for @hrAtWork.
  ///
  /// In en, this message translates to:
  /// **'At work'**
  String get hrAtWork;

  /// No description provided for @hrPayslip.
  ///
  /// In en, this message translates to:
  /// **'Payslip'**
  String get hrPayslip;

  /// No description provided for @hrPayslips.
  ///
  /// In en, this message translates to:
  /// **'Payslips'**
  String get hrPayslips;

  /// No description provided for @hrNetPay.
  ///
  /// In en, this message translates to:
  /// **'Net pay'**
  String get hrNetPay;

  /// No description provided for @hrLatestNet.
  ///
  /// In en, this message translates to:
  /// **'Latest net pay'**
  String get hrLatestNet;

  /// No description provided for @hrPayDay.
  ///
  /// In en, this message translates to:
  /// **'Pay day'**
  String get hrPayDay;

  /// No description provided for @hrPaidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid on'**
  String get hrPaidOn;

  /// No description provided for @hrPaidDate.
  ///
  /// In en, this message translates to:
  /// **'Paid {date}'**
  String hrPaidDate(String date);

  /// No description provided for @hrPayDayOn.
  ///
  /// In en, this message translates to:
  /// **'Pay day {date}'**
  String hrPayDayOn(String date);

  /// No description provided for @hrNoPayslips.
  ///
  /// In en, this message translates to:
  /// **'No payslips yet'**
  String get hrNoPayslips;

  /// No description provided for @hrNoPayslipsSub.
  ///
  /// In en, this message translates to:
  /// **'They appear here once HR has approved a pay run.'**
  String get hrNoPayslipsSub;

  /// No description provided for @hrPayNoAccess.
  ///
  /// In en, this message translates to:
  /// **'Your payslips are kept by HR'**
  String get hrPayNoAccess;

  /// No description provided for @hrPayNoAccessSub.
  ///
  /// In en, this message translates to:
  /// **'Ask your administrator for access.'**
  String get hrPayNoAccessSub;

  /// No description provided for @hrNotLinked.
  ///
  /// In en, this message translates to:
  /// **'Not linked yet'**
  String get hrNotLinked;

  /// No description provided for @hrHideAmounts.
  ///
  /// In en, this message translates to:
  /// **'Hide amounts'**
  String get hrHideAmounts;

  /// No description provided for @hrShowAmounts.
  ///
  /// In en, this message translates to:
  /// **'Show amounts'**
  String get hrShowAmounts;

  /// No description provided for @hrEarnings.
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get hrEarnings;

  /// No description provided for @hrBasicPay.
  ///
  /// In en, this message translates to:
  /// **'Basic pay'**
  String get hrBasicPay;

  /// No description provided for @hrGross.
  ///
  /// In en, this message translates to:
  /// **'Gross'**
  String get hrGross;

  /// No description provided for @hrGrossPay.
  ///
  /// In en, this message translates to:
  /// **'Gross pay'**
  String get hrGrossPay;

  /// No description provided for @hrDeductions.
  ///
  /// In en, this message translates to:
  /// **'Deductions'**
  String get hrDeductions;

  /// No description provided for @hrTotalDeductions.
  ///
  /// In en, this message translates to:
  /// **'Total deductions'**
  String get hrTotalDeductions;

  /// No description provided for @hrEmployerPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid by your employer'**
  String get hrEmployerPaid;

  /// No description provided for @hrEmployerTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get hrEmployerTotal;

  /// No description provided for @hrEmployerNote.
  ///
  /// In en, this message translates to:
  /// **'Paid on top of your pay, not taken from it.'**
  String get hrEmployerNote;

  /// No description provided for @hrTakeHome.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of gross comes home'**
  String hrTakeHome(int percent);

  /// No description provided for @hrNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get hrNotes;

  /// No description provided for @hrNewer.
  ///
  /// In en, this message translates to:
  /// **'Newer'**
  String get hrNewer;

  /// No description provided for @hrOlder.
  ///
  /// In en, this message translates to:
  /// **'Older'**
  String get hrOlder;

  /// No description provided for @hrStatusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get hrStatusPaid;

  /// No description provided for @hrStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get hrStatusDraft;

  /// No description provided for @hrPayslipReady.
  ///
  /// In en, this message translates to:
  /// **'{period} payslip is ready'**
  String hrPayslipReady(String period);

  /// No description provided for @hrFullTime.
  ///
  /// In en, this message translates to:
  /// **'Full-time'**
  String get hrFullTime;

  /// No description provided for @hrPartTime.
  ///
  /// In en, this message translates to:
  /// **'Part-time'**
  String get hrPartTime;

  /// No description provided for @hrContractor.
  ///
  /// In en, this message translates to:
  /// **'Contractor'**
  String get hrContractor;

  /// No description provided for @hrIntern.
  ///
  /// In en, this message translates to:
  /// **'Intern'**
  String get hrIntern;

  /// No description provided for @hrPermanent.
  ///
  /// In en, this message translates to:
  /// **'Permanent'**
  String get hrPermanent;

  /// No description provided for @hrFixedTerm.
  ///
  /// In en, this message translates to:
  /// **'Fixed term'**
  String get hrFixedTerm;

  /// No description provided for @hrProbation.
  ///
  /// In en, this message translates to:
  /// **'Probation'**
  String get hrProbation;

  /// No description provided for @hrMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get hrMonthly;

  /// No description provided for @hrBiweekly.
  ///
  /// In en, this message translates to:
  /// **'Every two weeks'**
  String get hrBiweekly;

  /// No description provided for @hrWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get hrWeekly;

  /// No description provided for @hrAttPresent.
  ///
  /// In en, this message translates to:
  /// **'present'**
  String get hrAttPresent;

  /// No description provided for @hrAttLate.
  ///
  /// In en, this message translates to:
  /// **'late'**
  String get hrAttLate;

  /// No description provided for @hrAttAbsent.
  ///
  /// In en, this message translates to:
  /// **'absent'**
  String get hrAttAbsent;

  /// No description provided for @hrAttLeave.
  ///
  /// In en, this message translates to:
  /// **'on leave'**
  String get hrAttLeave;

  /// No description provided for @hrAttRemote.
  ///
  /// In en, this message translates to:
  /// **'remote'**
  String get hrAttRemote;

  /// No description provided for @hrAttHoliday.
  ///
  /// In en, this message translates to:
  /// **'holiday'**
  String get hrAttHoliday;

  /// No description provided for @hrDepartment.
  ///
  /// In en, this message translates to:
  /// **'Department'**
  String get hrDepartment;

  /// No description provided for @hrEmployeeNo.
  ///
  /// In en, this message translates to:
  /// **'Employee no.'**
  String get hrEmployeeNo;

  /// No description provided for @hrWithUs.
  ///
  /// In en, this message translates to:
  /// **'With us'**
  String get hrWithUs;

  /// No description provided for @hrServedYM.
  ///
  /// In en, this message translates to:
  /// **'{y} yr {m} mo'**
  String hrServedYM(int y, int m);

  /// No description provided for @hrServedY.
  ///
  /// In en, this message translates to:
  /// **'{y, plural, =1{1 year} other{{y} years}}'**
  String hrServedY(int y);

  /// No description provided for @hrServedM.
  ///
  /// In en, this message translates to:
  /// **'{m, plural, =1{1 month} other{{m} months}}'**
  String hrServedM(int m);

  /// No description provided for @hrWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get hrWork;

  /// No description provided for @hrManager.
  ///
  /// In en, this message translates to:
  /// **'Manager'**
  String get hrManager;

  /// No description provided for @hrEmployment.
  ///
  /// In en, this message translates to:
  /// **'Employment'**
  String get hrEmployment;

  /// No description provided for @hrWorkMode.
  ///
  /// In en, this message translates to:
  /// **'Works'**
  String get hrWorkMode;

  /// No description provided for @hrOnSite.
  ///
  /// In en, this message translates to:
  /// **'On site'**
  String get hrOnSite;

  /// No description provided for @hrRemote.
  ///
  /// In en, this message translates to:
  /// **'Remotely'**
  String get hrRemote;

  /// No description provided for @hrHired.
  ///
  /// In en, this message translates to:
  /// **'Hired'**
  String get hrHired;

  /// No description provided for @hrAttendanceMonth.
  ///
  /// In en, this message translates to:
  /// **'Attendance this month'**
  String get hrAttendanceMonth;

  /// No description provided for @hrNoAttendance.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded this month.'**
  String get hrNoAttendance;

  /// No description provided for @hrContract.
  ///
  /// In en, this message translates to:
  /// **'Contract'**
  String get hrContract;

  /// No description provided for @hrContractType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get hrContractType;

  /// No description provided for @hrContractTerm.
  ///
  /// In en, this message translates to:
  /// **'Term'**
  String get hrContractTerm;

  /// No description provided for @hrSince.
  ///
  /// In en, this message translates to:
  /// **'Since {date}'**
  String hrSince(String date);

  /// No description provided for @hrPayFrequency.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get hrPayFrequency;

  /// No description provided for @hrEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get hrEnded;

  /// No description provided for @hrPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get hrPersonal;

  /// No description provided for @hrPersonalNote.
  ///
  /// In en, this message translates to:
  /// **'Only you and HR can see this.'**
  String get hrPersonalNote;

  /// No description provided for @hrPersonalNoteHr.
  ///
  /// In en, this message translates to:
  /// **'Shown to you because you manage people\'s records.'**
  String get hrPersonalNoteHr;

  /// No description provided for @hrDob.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get hrDob;

  /// No description provided for @hrGender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get hrGender;

  /// No description provided for @hrMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get hrMale;

  /// No description provided for @hrFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get hrFemale;

  /// No description provided for @hrNationalId.
  ///
  /// In en, this message translates to:
  /// **'National ID'**
  String get hrNationalId;

  /// No description provided for @hrPassport.
  ///
  /// In en, this message translates to:
  /// **'Passport'**
  String get hrPassport;

  /// No description provided for @hrIdNumber.
  ///
  /// In en, this message translates to:
  /// **'ID number'**
  String get hrIdNumber;

  /// No description provided for @hrAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get hrAddress;

  /// No description provided for @hrDaysLeftOf.
  ///
  /// In en, this message translates to:
  /// **'of {total} days left'**
  String hrDaysLeftOf(String total);

  /// No description provided for @hrDaysTaken.
  ///
  /// In en, this message translates to:
  /// **'days taken'**
  String get hrDaysTaken;

  /// No description provided for @hrAwayUntil.
  ///
  /// In en, this message translates to:
  /// **'Away until {day}'**
  String hrAwayUntil(String day);

  /// No description provided for @hrCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy {text}'**
  String hrCopy(String text);

  /// No description provided for @dayDone.
  ///
  /// In en, this message translates to:
  /// **'Clocked out'**
  String get dayDone;

  /// No description provided for @daysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{days} day left} other{{days} days left}}'**
  String daysLeft(String days, num count);

  /// No description provided for @remoteShort.
  ///
  /// In en, this message translates to:
  /// **'Check in off site'**
  String get remoteShort;

  /// No description provided for @loadFailedShort.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load'**
  String get loadFailedShort;

  /// No description provided for @pgRange.
  ///
  /// In en, this message translates to:
  /// **'{from}–{to} of {total}'**
  String pgRange(String from, String to, String total);

  /// No description provided for @pgRangeOnly.
  ///
  /// In en, this message translates to:
  /// **'{from}–{to}'**
  String pgRangeOnly(String from, String to);

  /// No description provided for @pgPageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {n} of {pages}'**
  String pgPageOf(String n, String pages);

  /// No description provided for @pgPage.
  ///
  /// In en, this message translates to:
  /// **'Page {n}'**
  String pgPage(String n);

  /// No description provided for @pgPrev.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get pgPrev;

  /// No description provided for @pgNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get pgNext;

  /// No description provided for @pgGoTo.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get pgGoTo;

  /// No description provided for @pgFirst.
  ///
  /// In en, this message translates to:
  /// **'First page'**
  String get pgFirst;

  /// No description provided for @pgLast.
  ///
  /// In en, this message translates to:
  /// **'Last page'**
  String get pgLast;

  /// No description provided for @pgGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get pgGo;

  /// No description provided for @pgPageHint.
  ///
  /// In en, this message translates to:
  /// **'Page 1–{pages}'**
  String pgPageHint(String pages);

  /// No description provided for @pgPageHintOpen.
  ///
  /// In en, this message translates to:
  /// **'Page number'**
  String get pgPageHintOpen;

  /// No description provided for @pgPagesTo.
  ///
  /// In en, this message translates to:
  /// **'Pages run from 1 to {pages}.'**
  String pgPagesTo(String pages);

  /// No description provided for @pgNew.
  ///
  /// In en, this message translates to:
  /// **'New records'**
  String get pgNew;

  /// No description provided for @pgChanged.
  ///
  /// In en, this message translates to:
  /// **'This list has changed'**
  String get pgChanged;

  /// No description provided for @pgRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get pgRefresh;

  /// No description provided for @pgKeepTyping.
  ///
  /// In en, this message translates to:
  /// **'Keep typing to search.'**
  String get pgKeepTyping;

  /// No description provided for @pgFirstMatches.
  ///
  /// In en, this message translates to:
  /// **'Showing the first {n} matches. Narrow your search.'**
  String pgFirstMatches(int n);

  /// No description provided for @pgMatches.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 match} other{{shown} matches}}'**
  String pgMatches(String shown, num count);

  /// No description provided for @pgFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get pgFilters;

  /// No description provided for @pgAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get pgAll;

  /// No description provided for @pgClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get pgClear;

  /// No description provided for @pgSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'The search could not be run'**
  String get pgSearchFailed;

  /// No description provided for @pgNoMatchesSub.
  ///
  /// In en, this message translates to:
  /// **'Try other words, or clear the search.'**
  String get pgNoMatchesSub;

  /// No description provided for @pgFilterBy.
  ///
  /// In en, this message translates to:
  /// **'Filter by {name}'**
  String pgFilterBy(String name);

  /// No description provided for @finSearchLoans.
  ///
  /// In en, this message translates to:
  /// **'Search borrower or account'**
  String get finSearchLoans;

  /// No description provided for @finNoLoans.
  ///
  /// In en, this message translates to:
  /// **'No loans here'**
  String get finNoLoans;

  /// No description provided for @noPeople.
  ///
  /// In en, this message translates to:
  /// **'Nobody here yet'**
  String get noPeople;

  /// No description provided for @recordsShown.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 record} other{{shown} records}}'**
  String recordsShown(String shown, num count);

  /// No description provided for @finCardOf.
  ///
  /// In en, this message translates to:
  /// **'card {i} of {n}'**
  String finCardOf(int i, int n);

  /// No description provided for @finVaultCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 vault} other{{n} vaults}}'**
  String finVaultCount(int n);

  /// No description provided for @pmLogTime.
  ///
  /// In en, this message translates to:
  /// **'Log time'**
  String get pmLogTime;

  /// No description provided for @pmHoursLabel.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get pmHoursLabel;

  /// No description provided for @pmMinutesLabel.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get pmMinutesLabel;

  /// No description provided for @pmYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get pmYesterday;

  /// No description provided for @pmOtherDay.
  ///
  /// In en, this message translates to:
  /// **'Another day'**
  String get pmOtherDay;

  /// No description provided for @pmWorkedOn.
  ///
  /// In en, this message translates to:
  /// **'What you worked on (optional)'**
  String get pmWorkedOn;

  /// No description provided for @pmLogButton.
  ///
  /// In en, this message translates to:
  /// **'Log {time}'**
  String pmLogButton(String time);

  /// No description provided for @pmRoundedTo.
  ///
  /// In en, this message translates to:
  /// **'Time is rounded to {n} min.'**
  String pmRoundedTo(int n);

  /// No description provided for @pmTimeLogged.
  ///
  /// In en, this message translates to:
  /// **'Time logged'**
  String get pmTimeLogged;

  /// No description provided for @pmOfEstimate.
  ///
  /// In en, this message translates to:
  /// **'{used} of {estimate}'**
  String pmOfEstimate(String used, String estimate);

  /// No description provided for @pmAttachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get pmAttachments;

  /// No description provided for @pmNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No files yet'**
  String get pmNoFiles;

  /// No description provided for @pmRemoveFile.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get pmRemoveFile;

  /// No description provided for @pmTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get pmTasks;

  /// No description provided for @pmMilestones.
  ///
  /// In en, this message translates to:
  /// **'Milestones'**
  String get pmMilestones;

  /// No description provided for @pmTasksDone.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} tasks done'**
  String pmTasksDone(int done, int total);

  /// No description provided for @pmCountDone.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done'**
  String pmCountDone(int done, int total);

  /// No description provided for @pmDue.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get pmDue;

  /// No description provided for @pmDaysLate.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 day late} other{{n} days late}}'**
  String pmDaysLate(int n);

  /// No description provided for @pmBudget.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get pmBudget;

  /// No description provided for @pmNextMilestone.
  ///
  /// In en, this message translates to:
  /// **'Next milestone'**
  String get pmNextMilestone;

  /// No description provided for @pmLedBy.
  ///
  /// In en, this message translates to:
  /// **'Led by'**
  String get pmLedBy;

  /// No description provided for @pmOpenBoard.
  ///
  /// In en, this message translates to:
  /// **'Open as board'**
  String get pmOpenBoard;

  /// No description provided for @pmOpenSeg.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get pmOpenSeg;

  /// No description provided for @pmShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show {n} more'**
  String pmShowMore(int n);

  /// No description provided for @pmNoTasks.
  ///
  /// In en, this message translates to:
  /// **'No tasks here'**
  String get pmNoTasks;

  /// No description provided for @pmPlanning.
  ///
  /// In en, this message translates to:
  /// **'Planning'**
  String get pmPlanning;

  /// No description provided for @pmActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get pmActive;

  /// No description provided for @pmOnHold.
  ///
  /// In en, this message translates to:
  /// **'On hold'**
  String get pmOnHold;

  /// No description provided for @pmCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get pmCompleted;

  /// No description provided for @pmCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get pmCancelled;

  /// No description provided for @pmEstimated.
  ///
  /// In en, this message translates to:
  /// **'of {hours} estimated'**
  String pmEstimated(String hours);

  /// No description provided for @pmMin.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String pmMin(int n);

  /// No description provided for @pmHr.
  ///
  /// In en, this message translates to:
  /// **'{n} h'**
  String pmHr(int n);

  /// No description provided for @pmHrMin.
  ///
  /// In en, this message translates to:
  /// **'{h} h {m} min'**
  String pmHrMin(int h, int m);

  /// No description provided for @searchHome.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchHome;

  /// No description provided for @searchHomeHint.
  ///
  /// In en, this message translates to:
  /// **'Search this workspace'**
  String get searchHomeHint;

  /// No description provided for @searchHomeSub.
  ///
  /// In en, this message translates to:
  /// **'Type a name, a number or a word to look through your tables.'**
  String get searchHomeSub;

  /// No description provided for @searchRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecent;

  /// No description provided for @searchSeeAllIn.
  ///
  /// In en, this message translates to:
  /// **'See all in {name}'**
  String searchSeeAllIn(String name);

  /// No description provided for @searchSomeFailed.
  ///
  /// In en, this message translates to:
  /// **'Some places could not be searched. Tap to try again.'**
  String get searchSomeFailed;

  /// No description provided for @searchNowhere.
  ///
  /// In en, this message translates to:
  /// **'Nothing here can be searched yet'**
  String get searchNowhere;

  /// No description provided for @aiReasoning.
  ///
  /// In en, this message translates to:
  /// **'Reasoning'**
  String get aiReasoning;

  /// No description provided for @aiDeepDive.
  ///
  /// In en, this message translates to:
  /// **'Analyst Mode'**
  String get aiDeepDive;

  /// No description provided for @aiGenius.
  ///
  /// In en, this message translates to:
  /// **'Genius Mode'**
  String get aiGenius;

  /// No description provided for @aiGeniusNotice.
  ///
  /// In en, this message translates to:
  /// **'You are using Elven AI Genius, token usage is 4x - 12x higher.'**
  String get aiGeniusNotice;

  /// No description provided for @needsNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting on you'**
  String get needsNone;

  /// No description provided for @needsNoneSub.
  ///
  /// In en, this message translates to:
  /// **'Requests and approvals show up here.'**
  String get needsNoneSub;

  /// No description provided for @inboxShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show them'**
  String get inboxShowAll;

  /// No description provided for @inboxHide.
  ///
  /// In en, this message translates to:
  /// **'Hide them'**
  String get inboxHide;

  /// No description provided for @inboxAndMore.
  ///
  /// In en, this message translates to:
  /// **'{names} and {count} more'**
  String inboxAndMore(String names, int count);

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @inboxWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting on you'**
  String get inboxWaiting;

  /// No description provided for @inboxOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get inboxOverdue;

  /// No description provided for @inboxDueToday.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get inboxDueToday;

  /// No description provided for @inboxForYou.
  ///
  /// In en, this message translates to:
  /// **'For you'**
  String get inboxForYou;

  /// No description provided for @inboxLeaveFold.
  ///
  /// In en, this message translates to:
  /// **'{count} leave requests'**
  String inboxLeaveFold(int count);

  /// No description provided for @inboxRemoteFold.
  ///
  /// In en, this message translates to:
  /// **'{count} remote-work requests'**
  String inboxRemoteFold(int count);

  /// No description provided for @inboxApprovalFold.
  ///
  /// In en, this message translates to:
  /// **'{count} loans to approve'**
  String inboxApprovalFold(int count);

  /// No description provided for @inboxTasksFold.
  ///
  /// In en, this message translates to:
  /// **'{count} tasks · {project}'**
  String inboxTasksFold(int count, String project);

  /// No description provided for @inboxLoansLateFold.
  ///
  /// In en, this message translates to:
  /// **'{count} repayments overdue'**
  String inboxLoansLateFold(int count);

  /// No description provided for @inboxLoansDueFold.
  ///
  /// In en, this message translates to:
  /// **'{count} repayments due today'**
  String inboxLoansDueFold(int count);

  /// No description provided for @inboxAgo.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{today} =1{yesterday} other{{n} days ago}}'**
  String inboxAgo(int n);

  /// No description provided for @inboxOldest.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{oldest yesterday} other{oldest {n} days}}'**
  String inboxOldest(int n);

  /// No description provided for @inboxUpToLate.
  ///
  /// In en, this message translates to:
  /// **'up to {n} days'**
  String inboxUpToLate(int n);

  /// No description provided for @aiHello.
  ///
  /// In en, this message translates to:
  /// **'What would you like to know?'**
  String get aiHello;

  /// No description provided for @aiHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get aiHistory;

  /// No description provided for @aiLatest.
  ///
  /// In en, this message translates to:
  /// **'Jump to latest'**
  String get aiLatest;

  /// No description provided for @aiReasoningSub.
  ///
  /// In en, this message translates to:
  /// **'Thinks it through step by step'**
  String get aiReasoningSub;

  /// No description provided for @aiDeepDiveSub.
  ///
  /// In en, this message translates to:
  /// **'Digs deeper into your data'**
  String get aiDeepDiveSub;

  /// No description provided for @aiStyle.
  ///
  /// In en, this message translates to:
  /// **'Answer style'**
  String get aiStyle;

  /// No description provided for @aiStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get aiStandard;

  /// No description provided for @aiStandardSub.
  ///
  /// In en, this message translates to:
  /// **'Quick, everyday answers'**
  String get aiStandardSub;

  /// No description provided for @aiGeniusShort.
  ///
  /// In en, this message translates to:
  /// **'Genius'**
  String get aiGeniusShort;

  /// No description provided for @aboutMobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get aboutMobile;

  /// No description provided for @aboutBlurb.
  ///
  /// In en, this message translates to:
  /// **'The companion to ElvenDB on the desktop. Look things up, act on what is waiting for you, and capture on the go.'**
  String get aboutBlurb;

  /// No description provided for @aboutInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get aboutInstalled;

  /// No description provided for @aboutWorksWith.
  ///
  /// In en, this message translates to:
  /// **'Works with desktop {release}'**
  String aboutWorksWith(String release);

  /// No description provided for @aboutConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get aboutConnection;

  /// No description provided for @aboutSignedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as'**
  String get aboutSignedInAs;

  /// No description provided for @aboutCopyVersion.
  ///
  /// In en, this message translates to:
  /// **'Copy version'**
  String get aboutCopyVersion;

  /// No description provided for @aboutPackages.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 package} other{{n} packages}}'**
  String aboutPackages(int n);

  /// No description provided for @aboutSearchPackages.
  ///
  /// In en, this message translates to:
  /// **'Search packages'**
  String get aboutSearchPackages;

  /// No description provided for @aboutCopyright.
  ///
  /// In en, this message translates to:
  /// **'Copyright © {start} - {end} Ningbo Catalyst Tech Co. Ltd'**
  String aboutCopyright(String start, String end);

  /// No description provided for @aboutRights.
  ///
  /// In en, this message translates to:
  /// **'All rights reserved'**
  String get aboutRights;

  /// No description provided for @filterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filterTitle;

  /// No description provided for @filterSub.
  ///
  /// In en, this message translates to:
  /// **'Show only the records that meet every condition.'**
  String get filterSub;

  /// No description provided for @filterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No conditions yet'**
  String get filterEmpty;

  /// No description provided for @filterAdd.
  ///
  /// In en, this message translates to:
  /// **'Add condition'**
  String get filterAdd;

  /// No description provided for @filterApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get filterApply;

  /// No description provided for @filterClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get filterClearAll;

  /// No description provided for @filterAnd.
  ///
  /// In en, this message translates to:
  /// **'and'**
  String get filterAnd;

  /// No description provided for @filterWhere.
  ///
  /// In en, this message translates to:
  /// **'Show records where'**
  String get filterWhere;

  /// No description provided for @filterField.
  ///
  /// In en, this message translates to:
  /// **'Which field?'**
  String get filterField;

  /// No description provided for @filterTypeValue.
  ///
  /// In en, this message translates to:
  /// **'Type a value'**
  String get filterTypeValue;

  /// No description provided for @filterAddValue.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get filterAddValue;

  /// No description provided for @filterAnyNote.
  ///
  /// In en, this message translates to:
  /// **'Add several to match any of them.'**
  String get filterAnyNote;

  /// No description provided for @filterNoneNote.
  ///
  /// In en, this message translates to:
  /// **'Add several to leave out each of them.'**
  String get filterNoneNote;

  /// No description provided for @filterChooseDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a date'**
  String get filterChooseDate;

  /// No description provided for @filterChooseRecord.
  ///
  /// In en, this message translates to:
  /// **'Choose a record'**
  String get filterChooseRecord;

  /// No description provided for @filterRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove condition'**
  String get filterRemove;

  /// No description provided for @filterNoValue.
  ///
  /// In en, this message translates to:
  /// **'Nothing more to fill in for this one.'**
  String get filterNoValue;

  /// No description provided for @filterOpIs.
  ///
  /// In en, this message translates to:
  /// **'is'**
  String get filterOpIs;

  /// No description provided for @filterOpIsNot.
  ///
  /// In en, this message translates to:
  /// **'is not'**
  String get filterOpIsNot;

  /// No description provided for @filterOpEquals.
  ///
  /// In en, this message translates to:
  /// **'equals'**
  String get filterOpEquals;

  /// No description provided for @filterOpNotEquals.
  ///
  /// In en, this message translates to:
  /// **'does not equal'**
  String get filterOpNotEquals;

  /// No description provided for @filterOpContains.
  ///
  /// In en, this message translates to:
  /// **'contains'**
  String get filterOpContains;

  /// No description provided for @filterOpNotContains.
  ///
  /// In en, this message translates to:
  /// **'does not contain'**
  String get filterOpNotContains;

  /// No description provided for @filterOpStarts.
  ///
  /// In en, this message translates to:
  /// **'starts with'**
  String get filterOpStarts;

  /// No description provided for @filterOpEnds.
  ///
  /// In en, this message translates to:
  /// **'ends with'**
  String get filterOpEnds;

  /// No description provided for @filterOpGreater.
  ///
  /// In en, this message translates to:
  /// **'greater than'**
  String get filterOpGreater;

  /// No description provided for @filterOpGreaterEq.
  ///
  /// In en, this message translates to:
  /// **'at least'**
  String get filterOpGreaterEq;

  /// No description provided for @filterOpLess.
  ///
  /// In en, this message translates to:
  /// **'less than'**
  String get filterOpLess;

  /// No description provided for @filterOpLessEq.
  ///
  /// In en, this message translates to:
  /// **'at most'**
  String get filterOpLessEq;

  /// No description provided for @filterOpAfter.
  ///
  /// In en, this message translates to:
  /// **'after'**
  String get filterOpAfter;

  /// No description provided for @filterOpOnAfter.
  ///
  /// In en, this message translates to:
  /// **'on or after'**
  String get filterOpOnAfter;

  /// No description provided for @filterOpBefore.
  ///
  /// In en, this message translates to:
  /// **'before'**
  String get filterOpBefore;

  /// No description provided for @filterOpOnBefore.
  ///
  /// In en, this message translates to:
  /// **'on or before'**
  String get filterOpOnBefore;

  /// No description provided for @filterOpEmpty.
  ///
  /// In en, this message translates to:
  /// **'is empty'**
  String get filterOpEmpty;

  /// No description provided for @filterOpNotEmpty.
  ///
  /// In en, this message translates to:
  /// **'is not empty'**
  String get filterOpNotEmpty;

  /// No description provided for @sortLowHigh.
  ///
  /// In en, this message translates to:
  /// **'Low to high'**
  String get sortLowHigh;

  /// No description provided for @sortHighLow.
  ///
  /// In en, this message translates to:
  /// **'High to low'**
  String get sortHighLow;

  /// No description provided for @sortAZ.
  ///
  /// In en, this message translates to:
  /// **'A to Z'**
  String get sortAZ;

  /// No description provided for @sortZA.
  ///
  /// In en, this message translates to:
  /// **'Z to A'**
  String get sortZA;

  /// No description provided for @filterActive.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Filter, 1 condition} other{Filter, {n} conditions}}'**
  String filterActive(int n);

  /// No description provided for @filterStart.
  ///
  /// In en, this message translates to:
  /// **'Or start from a field'**
  String get filterStart;

  /// No description provided for @finPayingOut.
  ///
  /// In en, this message translates to:
  /// **'Before paying out'**
  String get finPayingOut;

  /// No description provided for @finOutVaultTodo.
  ///
  /// In en, this message translates to:
  /// **'Choose where the money comes from'**
  String get finOutVaultTodo;

  /// No description provided for @finOutVaultFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose the vault first'**
  String get finOutVaultFirst;

  /// No description provided for @finOutHolds.
  ///
  /// In en, this message translates to:
  /// **'holds {amount}'**
  String finOutHolds(String amount);

  /// No description provided for @finOutHoldsShort.
  ///
  /// In en, this message translates to:
  /// **'holds {amount}, less than the principal'**
  String finOutHoldsShort(String amount);

  /// No description provided for @finOutToPay.
  ///
  /// In en, this message translates to:
  /// **'To pay'**
  String get finOutToPay;

  /// No description provided for @finOutToWaive.
  ///
  /// In en, this message translates to:
  /// **'To waive'**
  String get finOutToWaive;

  /// No description provided for @finWaived.
  ///
  /// In en, this message translates to:
  /// **'Waived'**
  String get finWaived;

  /// No description provided for @finChooseVault.
  ///
  /// In en, this message translates to:
  /// **'Choose vault'**
  String get finChooseVault;

  /// No description provided for @finChangeVault.
  ///
  /// In en, this message translates to:
  /// **'Change vault'**
  String get finChangeVault;

  /// No description provided for @finPayProcessing.
  ///
  /// In en, this message translates to:
  /// **'Pay processing fee'**
  String get finPayProcessing;

  /// No description provided for @finPayInsurance.
  ///
  /// In en, this message translates to:
  /// **'Pay insurance fee'**
  String get finPayInsurance;

  /// No description provided for @finDisburse.
  ///
  /// In en, this message translates to:
  /// **'Disburse'**
  String get finDisburse;

  /// No description provided for @finOutNeedsVault.
  ///
  /// In en, this message translates to:
  /// **'Someone who may choose the vault has to do that first.'**
  String get finOutNeedsVault;

  /// No description provided for @finOutNeedsFee.
  ///
  /// In en, this message translates to:
  /// **'Someone who may record payments has to take this fee.'**
  String get finOutNeedsFee;

  /// No description provided for @finOutNeedsDisburser.
  ///
  /// In en, this message translates to:
  /// **'Ready to be paid out by someone who may disburse.'**
  String get finOutNeedsDisburser;

  /// No description provided for @finChooseVaultSub.
  ///
  /// In en, this message translates to:
  /// **'To pay out {amount}'**
  String finChooseVaultSub(String amount);

  /// No description provided for @finVaultShort.
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get finVaultShort;

  /// No description provided for @finVaultChosen.
  ///
  /// In en, this message translates to:
  /// **'Vault chosen'**
  String get finVaultChosen;

  /// No description provided for @finVaultMoved.
  ///
  /// In en, this message translates to:
  /// **'This loan has changed, so its vault was left as it was.'**
  String get finVaultMoved;

  /// No description provided for @finVaultDenied.
  ///
  /// In en, this message translates to:
  /// **'You may not choose the vault for this loan.'**
  String get finVaultDenied;

  /// No description provided for @finVaultFailed.
  ///
  /// In en, this message translates to:
  /// **'The vault couldn\'t be saved. Try again.'**
  String get finVaultFailed;

  /// No description provided for @finFeeInto.
  ///
  /// In en, this message translates to:
  /// **'Goes into {vault}'**
  String finFeeInto(String vault);

  /// No description provided for @finFeeDate.
  ///
  /// In en, this message translates to:
  /// **'Payment date'**
  String get finFeeDate;

  /// No description provided for @finWaiveFee.
  ///
  /// In en, this message translates to:
  /// **'Waive this fee'**
  String get finWaiveFee;

  /// No description provided for @finWaiveSub.
  ///
  /// In en, this message translates to:
  /// **'Nothing is collected'**
  String get finWaiveSub;

  /// No description provided for @finWaiveNote.
  ///
  /// In en, this message translates to:
  /// **'Nothing goes into the vault'**
  String get finWaiveNote;

  /// No description provided for @finFeeZero.
  ///
  /// In en, this message translates to:
  /// **'This fee is zero. Someone who may waive fees has to waive it.'**
  String get finFeeZero;

  /// No description provided for @finFeeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Record this fee?'**
  String get finFeeConfirmTitle;

  /// No description provided for @finWaiveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Waive this fee?'**
  String get finWaiveConfirmTitle;

  /// No description provided for @finFeeConfirmNote.
  ///
  /// In en, this message translates to:
  /// **'It goes into {vault}. It can\'t be undone from the phone.'**
  String finFeeConfirmNote(String vault);

  /// No description provided for @finWaiveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Not collected from {name}. The fee is marked as waived.'**
  String finWaiveConfirm(String name);

  /// No description provided for @finWaiveConfirmNote.
  ///
  /// In en, this message translates to:
  /// **'Nothing goes into the vault. It can\'t be undone from the phone.'**
  String get finWaiveConfirmNote;

  /// No description provided for @finFeeRecord.
  ///
  /// In en, this message translates to:
  /// **'Record fee'**
  String get finFeeRecord;

  /// No description provided for @finFeeRecorded.
  ///
  /// In en, this message translates to:
  /// **'Fee recorded'**
  String get finFeeRecorded;

  /// No description provided for @finFeeWaived.
  ///
  /// In en, this message translates to:
  /// **'Fee waived'**
  String get finFeeWaived;

  /// No description provided for @finAlreadyDone.
  ///
  /// In en, this message translates to:
  /// **'That was already done. The loan has been read again.'**
  String get finAlreadyDone;

  /// No description provided for @finDisburseTitle.
  ///
  /// In en, this message translates to:
  /// **'Disburse loan'**
  String get finDisburseTitle;

  /// No description provided for @finOutBalanceNow.
  ///
  /// In en, this message translates to:
  /// **'In the vault now'**
  String get finOutBalanceNow;

  /// No description provided for @finOutBalanceAfter.
  ///
  /// In en, this message translates to:
  /// **'Left after'**
  String get finOutBalanceAfter;

  /// No description provided for @finDisburseDate.
  ///
  /// In en, this message translates to:
  /// **'Date paid out'**
  String get finDisburseDate;

  /// No description provided for @finDisburseConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Disburse this loan?'**
  String get finDisburseConfirmTitle;

  /// No description provided for @finDisburseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Paid out to {name} on {date}.'**
  String finDisburseConfirm(String name, String date);

  /// No description provided for @finDisburseConfirmToday.
  ///
  /// In en, this message translates to:
  /// **'Paid out to {name} today, {date}.'**
  String finDisburseConfirmToday(String name, String date);

  /// No description provided for @finDisburseConfirmNote.
  ///
  /// In en, this message translates to:
  /// **'The money leaves {vault} and the repayment schedule is created. It can\'t be undone from the phone.'**
  String finDisburseConfirmNote(String vault);

  /// No description provided for @finDisburseConfirmNoteBare.
  ///
  /// In en, this message translates to:
  /// **'The money leaves the vault and the repayment schedule is created. It can\'t be undone from the phone.'**
  String get finDisburseConfirmNoteBare;

  /// No description provided for @finDisbursedTitle.
  ///
  /// In en, this message translates to:
  /// **'Paid out'**
  String get finDisbursedTitle;

  /// No description provided for @finDisbursedBody.
  ///
  /// In en, this message translates to:
  /// **'{amount} has left {vault} for {name}.'**
  String finDisbursedBody(String amount, String vault, String name);

  /// No description provided for @finDisbursedBodyBare.
  ///
  /// In en, this message translates to:
  /// **'{amount} has been paid out to {name}.'**
  String finDisbursedBodyBare(String amount, String name);

  /// No description provided for @finDisbursedSchedule.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The repayment schedule has 1 installment.} other{The repayment schedule has {count} installments.}}'**
  String finDisbursedSchedule(int count);

  /// No description provided for @finDisbursedPlain.
  ///
  /// In en, this message translates to:
  /// **'The repayment schedule has been created.'**
  String get finDisbursedPlain;

  /// No description provided for @finOutNotApproved.
  ///
  /// In en, this message translates to:
  /// **'This loan is no longer waiting to be paid out.'**
  String get finOutNotApproved;

  /// No description provided for @finOutProcessingUnpaid.
  ///
  /// In en, this message translates to:
  /// **'The processing fee has not been paid yet.'**
  String get finOutProcessingUnpaid;

  /// No description provided for @finOutInsuranceUnpaid.
  ///
  /// In en, this message translates to:
  /// **'The insurance fee has not been paid yet.'**
  String get finOutInsuranceUnpaid;

  /// No description provided for @finOutVaultShort.
  ///
  /// In en, this message translates to:
  /// **'{vault} holds {balance}, less than the {amount} to pay out.'**
  String finOutVaultShort(String vault, String balance, String amount);

  /// No description provided for @finOutVaultShortBare.
  ///
  /// In en, this message translates to:
  /// **'The vault does not hold enough to pay this loan out.'**
  String get finOutVaultShortBare;

  /// No description provided for @finOutNoPrincipal.
  ///
  /// In en, this message translates to:
  /// **'This loan has no principal to pay out.'**
  String get finOutNoPrincipal;

  /// No description provided for @finOutFuture.
  ///
  /// In en, this message translates to:
  /// **'The date can\'t be in the future.'**
  String get finOutFuture;

  /// No description provided for @finFeeAlreadyPaid.
  ///
  /// In en, this message translates to:
  /// **'This fee has already been paid.'**
  String get finFeeAlreadyPaid;

  /// No description provided for @finNoWaiver.
  ///
  /// In en, this message translates to:
  /// **'You may not waive fees.'**
  String get finNoWaiver;

  /// No description provided for @finOutRefusedTitle.
  ///
  /// In en, this message translates to:
  /// **'The server said no'**
  String get finOutRefusedTitle;

  /// No description provided for @finOutMoved.
  ///
  /// In en, this message translates to:
  /// **'Someone has acted on it since you opened it, so nothing was sent. Look at it again.'**
  String get finOutMoved;

  /// No description provided for @finOutUnsent.
  ///
  /// In en, this message translates to:
  /// **'The loan couldn\'t be checked just now, so nothing was sent. Try again in a moment.'**
  String get finOutUnsent;

  /// No description provided for @finOutUnableTitle.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be done here'**
  String get finOutUnableTitle;

  /// No description provided for @finOutUnable.
  ///
  /// In en, this message translates to:
  /// **'Who the loan is to couldn\'t be read from its account, so nothing was sent. Do this on the desktop.'**
  String get finOutUnable;

  /// No description provided for @finFeeUnknownTitle.
  ///
  /// In en, this message translates to:
  /// **'This fee may not have been recorded'**
  String get finFeeUnknownTitle;

  /// No description provided for @finFeeUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer came back. The loan was read again and the fee still shows as not paid, but it may yet go through. Check the loan before trying again.'**
  String get finFeeUnknown;

  /// No description provided for @finDisburseUnknownTitle.
  ///
  /// In en, this message translates to:
  /// **'The payout may not have gone through'**
  String get finDisburseUnknownTitle;

  /// No description provided for @finDisburseUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer came back. The loan was read again and still shows as not paid out, but it may yet go through. Check the loan and its vault before trying again.'**
  String get finDisburseUnknown;

  /// No description provided for @finCodeBadRequest.
  ///
  /// In en, this message translates to:
  /// **'The server could not read this request. Update the app and try again.'**
  String get finCodeBadRequest;

  /// No description provided for @finCodeBadAmount.
  ///
  /// In en, this message translates to:
  /// **'The server does not take this amount.'**
  String get finCodeBadAmount;

  /// No description provided for @finCodeNotWaivable.
  ///
  /// In en, this message translates to:
  /// **'This fee can\'t be waived.'**
  String get finCodeNotWaivable;

  /// No description provided for @finCodeNoVault.
  ///
  /// In en, this message translates to:
  /// **'This loan has no vault yet. Choose one first.'**
  String get finCodeNoVault;

  /// No description provided for @finCodeAlreadyDisbursed.
  ///
  /// In en, this message translates to:
  /// **'This loan has already been paid out.'**
  String get finCodeAlreadyDisbursed;

  /// No description provided for @finCodeWrongLoan.
  ///
  /// In en, this message translates to:
  /// **'That installment belongs to another loan. Look at the loan again.'**
  String get finCodeWrongLoan;

  /// No description provided for @finCodeInstallmentPaid.
  ///
  /// In en, this message translates to:
  /// **'This installment has already been paid.'**
  String get finCodeInstallmentPaid;

  /// No description provided for @finCodeOverpayment.
  ///
  /// In en, this message translates to:
  /// **'That is more than is owed, which is {owed}.'**
  String finCodeOverpayment(String owed);

  /// No description provided for @finCodeOverpaymentBare.
  ///
  /// In en, this message translates to:
  /// **'That is more than is owed.'**
  String get finCodeOverpaymentBare;

  /// No description provided for @finCodeRequestReused.
  ///
  /// In en, this message translates to:
  /// **'The server has already seen this request with other details. Open the loan and start again.'**
  String get finCodeRequestReused;

  /// No description provided for @finCodeNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Your role does not allow this.'**
  String get finCodeNotAllowed;

  /// No description provided for @finCodeWrongWorkspace.
  ///
  /// In en, this message translates to:
  /// **'This loan belongs to another workspace.'**
  String get finCodeWrongWorkspace;

  /// No description provided for @finCodeAlreadyRecorded.
  ///
  /// In en, this message translates to:
  /// **'Someone else recorded this at the same moment.'**
  String get finCodeAlreadyRecorded;

  /// No description provided for @finCodeFailed.
  ///
  /// In en, this message translates to:
  /// **'The server ran into a problem.'**
  String get finCodeFailed;

  /// No description provided for @finOutVaultNone.
  ///
  /// In en, this message translates to:
  /// **'Not chosen yet'**
  String get finOutVaultNone;

  /// No description provided for @finWaiveOnly.
  ///
  /// In en, this message translates to:
  /// **'A fee of zero can only be waived'**
  String get finWaiveOnly;

  /// No description provided for @finOutNeedsWaiver.
  ///
  /// In en, this message translates to:
  /// **'A fee of zero has to be waived by someone who may waive fees.'**
  String get finOutNeedsWaiver;

  /// No description provided for @finNewLoan.
  ///
  /// In en, this message translates to:
  /// **'New loan'**
  String get finNewLoan;

  /// No description provided for @finEditLoan.
  ///
  /// In en, this message translates to:
  /// **'Edit loan'**
  String get finEditLoan;

  /// No description provided for @finDrafts.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get finDrafts;

  /// No description provided for @finNoDrafts.
  ///
  /// In en, this message translates to:
  /// **'No drafts'**
  String get finNoDrafts;

  /// No description provided for @finDraftsToFinish.
  ///
  /// In en, this message translates to:
  /// **'Drafts to finish'**
  String get finDraftsToFinish;

  /// No description provided for @finBorrower.
  ///
  /// In en, this message translates to:
  /// **'Borrower'**
  String get finBorrower;

  /// No description provided for @finChooseBorrower.
  ///
  /// In en, this message translates to:
  /// **'Choose borrower'**
  String get finChooseBorrower;

  /// No description provided for @finBorrowerHint.
  ///
  /// In en, this message translates to:
  /// **'Who is this loan for?'**
  String get finBorrowerHint;

  /// No description provided for @finGuarantor.
  ///
  /// In en, this message translates to:
  /// **'Guarantor'**
  String get finGuarantor;

  /// No description provided for @finPeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get finPeople;

  /// No description provided for @finSearchAccounts.
  ///
  /// In en, this message translates to:
  /// **'Search name or account'**
  String get finSearchAccounts;

  /// No description provided for @finSearchPeople.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get finSearchPeople;

  /// No description provided for @finUnitWeeks.
  ///
  /// In en, this message translates to:
  /// **'Weeks'**
  String get finUnitWeeks;

  /// No description provided for @finUnitMonths.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get finUnitMonths;

  /// No description provided for @finUnitQuarters.
  ///
  /// In en, this message translates to:
  /// **'Quarters'**
  String get finUnitQuarters;

  /// No description provided for @finUnitYears.
  ///
  /// In en, this message translates to:
  /// **'Years'**
  String get finUnitYears;

  /// No description provided for @finEveryWeek.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get finEveryWeek;

  /// No description provided for @finEveryMonth.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get finEveryMonth;

  /// No description provided for @finEveryQuarter.
  ///
  /// In en, this message translates to:
  /// **'Quarterly'**
  String get finEveryQuarter;

  /// No description provided for @finEveryYear.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get finEveryYear;

  /// No description provided for @finCompoundInterest.
  ///
  /// In en, this message translates to:
  /// **'Compound interest'**
  String get finCompoundInterest;

  /// No description provided for @finCompoundSub.
  ///
  /// In en, this message translates to:
  /// **'Interest is charged on interest'**
  String get finCompoundSub;

  /// No description provided for @finFormHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the principal, rate and term to see what the loan comes to.'**
  String get finFormHint;

  /// No description provided for @finEachInstallment.
  ///
  /// In en, this message translates to:
  /// **'Each installment'**
  String get finEachInstallment;

  /// No description provided for @finAdjusted.
  ///
  /// In en, this message translates to:
  /// **'Adjusted'**
  String get finAdjusted;

  /// No description provided for @finAdjustInstallment.
  ///
  /// In en, this message translates to:
  /// **'Adjust installment'**
  String get finAdjustInstallment;

  /// No description provided for @finUseCalculated.
  ///
  /// In en, this message translates to:
  /// **'Back to {amount}'**
  String finUseCalculated(String amount);

  /// No description provided for @finAdjustNote.
  ///
  /// In en, this message translates to:
  /// **'The formula gives {amount}. Changing the principal, rate, term or number of installments brings that back.'**
  String finAdjustNote(String amount);

  /// No description provided for @finAdjustSet.
  ///
  /// In en, this message translates to:
  /// **'Set installment'**
  String get finAdjustSet;

  /// No description provided for @finAdjustUnder.
  ///
  /// In en, this message translates to:
  /// **'That repays less than the principal, so no interest is counted.'**
  String get finAdjustUnder;

  /// No description provided for @finAdjustCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 installment} other{{n} installments}}'**
  String finAdjustCount(int n);

  /// No description provided for @finCountNotPositive.
  ///
  /// In en, this message translates to:
  /// **'The number of installments must be more than zero.'**
  String get finCountNotPositive;

  /// No description provided for @finCountTooLong.
  ///
  /// In en, this message translates to:
  /// **'{gap} between installments is longer than the whole term of {term}.'**
  String finCountTooLong(String gap, String term);

  /// No description provided for @finCountTooMany.
  ///
  /// In en, this message translates to:
  /// **'{most, plural, =1{Only 1 installment fits} other{At most {most} installments fit}} in {term}, paid {every}.'**
  String finCountTooMany(int most, String term, String every);

  /// No description provided for @finNeedBorrower.
  ///
  /// In en, this message translates to:
  /// **'Choose who the loan is for.'**
  String get finNeedBorrower;

  /// No description provided for @finNeedGuarantor.
  ///
  /// In en, this message translates to:
  /// **'Choose a guarantor.'**
  String get finNeedGuarantor;

  /// No description provided for @finNeedOfficer.
  ///
  /// In en, this message translates to:
  /// **'Choose the loan officer.'**
  String get finNeedOfficer;

  /// No description provided for @finNeedPrincipal.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount to lend.'**
  String get finNeedPrincipal;

  /// No description provided for @finNeedRate.
  ///
  /// In en, this message translates to:
  /// **'Enter the yearly rate.'**
  String get finNeedRate;

  /// No description provided for @finNeedTerm.
  ///
  /// In en, this message translates to:
  /// **'Enter how long the loan runs.'**
  String get finNeedTerm;

  /// No description provided for @finNeedInstallments.
  ///
  /// In en, this message translates to:
  /// **'Enter how many installments.'**
  String get finNeedInstallments;

  /// No description provided for @finNeedMoreThanZero.
  ///
  /// In en, this message translates to:
  /// **'This must be more than zero.'**
  String get finNeedMoreThanZero;

  /// No description provided for @finSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get finSaveDraft;

  /// No description provided for @finSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit for approval'**
  String get finSubmit;

  /// No description provided for @finDraftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved'**
  String get finDraftSaved;

  /// No description provided for @finSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Sent for approval'**
  String get finSubmitted;

  /// No description provided for @finFormMoved.
  ///
  /// In en, this message translates to:
  /// **'This loan has moved on and can no longer be changed here.'**
  String get finFormMoved;

  /// No description provided for @finFormDenied.
  ///
  /// In en, this message translates to:
  /// **'You can\'t change this loan.'**
  String get finFormDenied;

  /// No description provided for @finFormRefused.
  ///
  /// In en, this message translates to:
  /// **'The server did not take this loan. Check what you entered and try again.'**
  String get finFormRefused;

  /// No description provided for @finFormUnsent.
  ///
  /// In en, this message translates to:
  /// **'Nothing was sent. Try again in a moment.'**
  String get finFormUnsent;

  /// No description provided for @finSaveUnknownTitle.
  ///
  /// In en, this message translates to:
  /// **'This loan may not have been saved'**
  String get finSaveUnknownTitle;

  /// No description provided for @finSaveUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer came back, so it may or may not be saved. Look for it in the loans list before trying again.'**
  String get finSaveUnknown;

  /// No description provided for @finEditUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer came back, so the change may or may not be saved. Check the loan before trying again.'**
  String get finEditUnknown;

  /// No description provided for @finOpenLoans.
  ///
  /// In en, this message translates to:
  /// **'Open loans'**
  String get finOpenLoans;

  /// No description provided for @finBackToForm.
  ///
  /// In en, this message translates to:
  /// **'Back to the form'**
  String get finBackToForm;

  /// No description provided for @finSubmitTitle.
  ///
  /// In en, this message translates to:
  /// **'Submit for approval?'**
  String get finSubmitTitle;

  /// No description provided for @finSubmitNote.
  ///
  /// In en, this message translates to:
  /// **'It then waits for someone who may approve it.'**
  String get finSubmitNote;

  /// No description provided for @finSubmitMoved.
  ///
  /// In en, this message translates to:
  /// **'This loan is no longer a draft.'**
  String get finSubmitMoved;

  /// No description provided for @finSubmitMissing.
  ///
  /// In en, this message translates to:
  /// **'This loan isn\'t finished yet. Tap Edit and fill in what is missing.'**
  String get finSubmitMissing;

  /// No description provided for @finSubmitFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send it for approval. Check the loan before trying again.'**
  String get finSubmitFailed;

  /// No description provided for @finFormMore.
  ///
  /// In en, this message translates to:
  /// **'Also needed'**
  String get finFormMore;

  /// No description provided for @finFormDesktop.
  ///
  /// In en, this message translates to:
  /// **'{name} can only be filled in on the desktop, so this loan has to be added there.'**
  String finFormDesktop(String name);

  /// No description provided for @finMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get finMore;

  /// No description provided for @finTerminate.
  ///
  /// In en, this message translates to:
  /// **'Terminate loan'**
  String get finTerminate;

  /// No description provided for @finTerminateSub.
  ///
  /// In en, this message translates to:
  /// **'End it in the books'**
  String get finTerminateSub;

  /// No description provided for @finTerminateTitle.
  ///
  /// In en, this message translates to:
  /// **'Terminate this loan?'**
  String get finTerminateTitle;

  /// No description provided for @finTerminateEnds.
  ///
  /// In en, this message translates to:
  /// **'The loan is closed for good. This cannot be undone.'**
  String get finTerminateEnds;

  /// No description provided for @finTerminateKeeps.
  ///
  /// In en, this message translates to:
  /// **'Money already paid out or paid back stays as it is. Nothing is refunded.'**
  String get finTerminateKeeps;

  /// No description provided for @finTerminateFinal.
  ///
  /// In en, this message translates to:
  /// **'Unpaid installments stay on record and stop falling overdue.'**
  String get finTerminateFinal;

  /// No description provided for @finTerminateDo.
  ///
  /// In en, this message translates to:
  /// **'Terminate'**
  String get finTerminateDo;

  /// No description provided for @finTerminatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Loan terminated'**
  String get finTerminatedTitle;

  /// No description provided for @finTerminatedNote.
  ///
  /// In en, this message translates to:
  /// **'It no longer appears in the lists of loans or in search. This page stays open until you leave it.'**
  String get finTerminatedNote;

  /// No description provided for @finTerminateAlreadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Already terminated'**
  String get finTerminateAlreadyTitle;

  /// No description provided for @finTerminateAlready.
  ///
  /// In en, this message translates to:
  /// **'Someone else terminated this loan first. Nothing was changed.'**
  String get finTerminateAlready;

  /// No description provided for @finTerminateMoved.
  ///
  /// In en, this message translates to:
  /// **'It has been rejected or archived since, so there is nothing to terminate.'**
  String get finTerminateMoved;

  /// No description provided for @finTerminateDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not terminated'**
  String get finTerminateDeniedTitle;

  /// No description provided for @finTerminateDenied.
  ///
  /// In en, this message translates to:
  /// **'Your role may not terminate loans.'**
  String get finTerminateDenied;

  /// No description provided for @finTerminateUnsent.
  ///
  /// In en, this message translates to:
  /// **'The loan could not be checked just now, so nothing was sent. Try again in a moment.'**
  String get finTerminateUnsent;

  /// No description provided for @finTerminateRefusedTitle.
  ///
  /// In en, this message translates to:
  /// **'The server did not terminate it'**
  String get finTerminateRefusedTitle;

  /// No description provided for @finTerminateRefused.
  ///
  /// In en, this message translates to:
  /// **'The loan is as it was. Your role may not be allowed to change it.'**
  String get finTerminateRefused;

  /// No description provided for @finTerminateUnknownTitle.
  ///
  /// In en, this message translates to:
  /// **'Not known whether it was terminated'**
  String get finTerminateUnknownTitle;

  /// No description provided for @finTerminateUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer came back, and the loan read again does not say it is terminated. Check the loan before trying again.'**
  String get finTerminateUnknown;

  /// No description provided for @finNewBorrower.
  ///
  /// In en, this message translates to:
  /// **'New borrower'**
  String get finNewBorrower;

  /// No description provided for @finNewBorrowerSub.
  ///
  /// In en, this message translates to:
  /// **'A person or a company'**
  String get finNewBorrowerSub;

  /// No description provided for @finNewPerson.
  ///
  /// In en, this message translates to:
  /// **'New person'**
  String get finNewPerson;

  /// No description provided for @finNewPersonSub.
  ///
  /// In en, this message translates to:
  /// **'Someone who is not on the list yet'**
  String get finNewPersonSub;

  /// No description provided for @finKindPerson.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get finKindPerson;

  /// No description provided for @finKindCompany.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get finKindCompany;

  /// No description provided for @finNamelessPerson.
  ///
  /// In en, this message translates to:
  /// **'New person'**
  String get finNamelessPerson;

  /// No description provided for @finNamelessCompany.
  ///
  /// In en, this message translates to:
  /// **'New company'**
  String get finNamelessCompany;

  /// No description provided for @finPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get finPhoto;

  /// No description provided for @finAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add a photo'**
  String get finAddPhoto;

  /// No description provided for @finChangePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get finChangePhoto;

  /// No description provided for @finAddPhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to add a photo'**
  String get finAddPhotoHint;

  /// No description provided for @finChangePhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to change the photo'**
  String get finChangePhotoHint;

  /// No description provided for @finRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get finRemovePhoto;

  /// No description provided for @finFirstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get finFirstName;

  /// No description provided for @finLastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get finLastName;

  /// No description provided for @finMobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get finMobile;

  /// No description provided for @finGender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get finGender;

  /// No description provided for @finBirthDate.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get finBirthDate;

  /// No description provided for @finIdType.
  ///
  /// In en, this message translates to:
  /// **'ID type'**
  String get finIdType;

  /// No description provided for @finIdNumber.
  ///
  /// In en, this message translates to:
  /// **'ID number'**
  String get finIdNumber;

  /// No description provided for @finAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get finAddress;

  /// No description provided for @finCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get finCountry;

  /// No description provided for @finCompanyName.
  ///
  /// In en, this message translates to:
  /// **'Company name'**
  String get finCompanyName;

  /// No description provided for @finOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get finOwner;

  /// No description provided for @finMoreDetails.
  ///
  /// In en, this message translates to:
  /// **'More details'**
  String get finMoreDetails;

  /// No description provided for @finAccountName.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get finAccountName;

  /// No description provided for @finAccountType.
  ///
  /// In en, this message translates to:
  /// **'Account type'**
  String get finAccountType;

  /// No description provided for @finCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get finCurrency;

  /// No description provided for @finAccountNote.
  ///
  /// In en, this message translates to:
  /// **'Loans are made to this account. It gets its number when it is saved.'**
  String get finAccountNote;

  /// No description provided for @finAddBorrower.
  ///
  /// In en, this message translates to:
  /// **'Add borrower'**
  String get finAddBorrower;

  /// No description provided for @finAddPerson.
  ///
  /// In en, this message translates to:
  /// **'Add person'**
  String get finAddPerson;

  /// No description provided for @finSaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Save account'**
  String get finSaveAccount;

  /// No description provided for @finBorrowerAdded.
  ///
  /// In en, this message translates to:
  /// **'Borrower added'**
  String get finBorrowerAdded;

  /// No description provided for @finPersonAdded.
  ///
  /// In en, this message translates to:
  /// **'Person added'**
  String get finPersonAdded;

  /// No description provided for @finBorrowerRefused.
  ///
  /// In en, this message translates to:
  /// **'The server did not take this. Check what you entered and try again.'**
  String get finBorrowerRefused;

  /// No description provided for @finBorrowerUnknownTitle.
  ///
  /// In en, this message translates to:
  /// **'It may not have been saved'**
  String get finBorrowerUnknownTitle;

  /// No description provided for @finBorrowerUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer came back, and {name} could not be found just now. Saving again is safe: nobody is added twice.'**
  String finBorrowerUnknown(String name);

  /// No description provided for @finHolderSaved.
  ///
  /// In en, this message translates to:
  /// **'{name} is saved, but the account is not yet. Check the account below and save again. {name} will not be added twice.'**
  String finHolderSaved(String name);

  /// No description provided for @finAccountRefused.
  ///
  /// In en, this message translates to:
  /// **'The server did not take the account.'**
  String get finAccountRefused;

  /// No description provided for @finAccountUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer came back about the account. Saving again is safe.'**
  String get finAccountUnknown;

  /// No description provided for @finAccountUnsent.
  ///
  /// In en, this message translates to:
  /// **'A number for the account could not be found just now. Try again in a moment.'**
  String get finAccountUnsent;

  /// No description provided for @finLeaveNoAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave without an account?'**
  String get finLeaveNoAccountTitle;

  /// No description provided for @finLeaveNoAccount.
  ///
  /// In en, this message translates to:
  /// **'{name} is saved but has no account, so cannot be lent to yet. An account can be added for them on the desktop.'**
  String finLeaveNoAccount(String name);

  /// No description provided for @finLeaveAnyway.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get finLeaveAnyway;

  /// No description provided for @finBorrowerDesktop.
  ///
  /// In en, this message translates to:
  /// **'{name} can only be filled in on the desktop, so this borrower has to be added there.'**
  String finBorrowerDesktop(String name);

  /// No description provided for @finNeedName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get finNeedName;

  /// No description provided for @finNeedCompanyName.
  ///
  /// In en, this message translates to:
  /// **'Enter the company\'s name'**
  String get finNeedCompanyName;

  /// No description provided for @finBadEmail.
  ///
  /// In en, this message translates to:
  /// **'This does not look like an email address'**
  String get finBadEmail;

  /// No description provided for @finBadDay.
  ///
  /// In en, this message translates to:
  /// **'Enter the whole date'**
  String get finBadDay;

  /// No description provided for @finCodeLoanClosed.
  ///
  /// In en, this message translates to:
  /// **'This loan is closed. Nothing more can be paid on it.'**
  String get finCodeLoanClosed;

  /// No description provided for @finTerminateWhy.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get finTerminateWhy;

  /// No description provided for @finSearchBorrower.
  ///
  /// In en, this message translates to:
  /// **'Name, mobile or account number'**
  String get finSearchBorrower;

  /// No description provided for @finHoldersAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get finHoldersAll;

  /// No description provided for @finHoldersPeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get finHoldersPeople;

  /// No description provided for @finHoldersCompanies.
  ///
  /// In en, this message translates to:
  /// **'Companies'**
  String get finHoldersCompanies;

  /// No description provided for @finNoAccountYet.
  ///
  /// In en, this message translates to:
  /// **'No account yet'**
  String get finNoAccountYet;

  /// No description provided for @finAccountsCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 account} other{{n} accounts}}'**
  String finAccountsCount(int n);

  /// No description provided for @finLoansCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 loan} other{{n} loans}}'**
  String finLoansCount(int n);

  /// No description provided for @finOpenAccount.
  ///
  /// In en, this message translates to:
  /// **'Open account'**
  String get finOpenAccount;

  /// No description provided for @finNewAccountFor.
  ///
  /// In en, this message translates to:
  /// **'New account for {name}'**
  String finNewAccountFor(String name);

  /// No description provided for @finOwnerIs.
  ///
  /// In en, this message translates to:
  /// **'Owner {name}'**
  String finOwnerIs(String name);

  /// No description provided for @finNobodyFound.
  ///
  /// In en, this message translates to:
  /// **'No borrower found'**
  String get finNobodyFound;

  /// No description provided for @finNobodyFoundSub.
  ///
  /// In en, this message translates to:
  /// **'Try another name, mobile or account number.'**
  String get finNobodyFoundSub;

  /// No description provided for @finNobodyFoundAdd.
  ///
  /// In en, this message translates to:
  /// **'Try another name, mobile or account number, or add them as a new borrower.'**
  String get finNobodyFoundAdd;

  /// No description provided for @finNewAccount.
  ///
  /// In en, this message translates to:
  /// **'New account'**
  String get finNewAccount;

  /// No description provided for @finAccountOpened.
  ///
  /// In en, this message translates to:
  /// **'Account opened'**
  String get finAccountOpened;

  /// No description provided for @sxHint.
  ///
  /// In en, this message translates to:
  /// **'Search names, numbers, anything'**
  String get sxHint;

  /// No description provided for @sxBorrower.
  ///
  /// In en, this message translates to:
  /// **'Borrower'**
  String get sxBorrower;

  /// No description provided for @sxLoan.
  ///
  /// In en, this message translates to:
  /// **'Loan'**
  String get sxLoan;

  /// No description provided for @sxEmployee.
  ///
  /// In en, this message translates to:
  /// **'Employee'**
  String get sxEmployee;

  /// No description provided for @sxTask.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get sxTask;

  /// No description provided for @sxProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get sxProject;

  /// No description provided for @sxFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get sxFile;

  /// No description provided for @sxRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get sxRecord;

  /// No description provided for @sxAction.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get sxAction;

  /// No description provided for @sxGoTo.
  ///
  /// In en, this message translates to:
  /// **'Go to'**
  String get sxGoTo;

  /// No description provided for @sxAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get sxAll;

  /// No description provided for @sxTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get sxTasks;

  /// No description provided for @sxActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get sxActions;

  /// No description provided for @sxRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get sxRecent;

  /// No description provided for @sxTry.
  ///
  /// In en, this message translates to:
  /// **'Try'**
  String get sxTry;

  /// No description provided for @sxDo.
  ///
  /// In en, this message translates to:
  /// **'Do'**
  String get sxDo;

  /// No description provided for @sxBest.
  ///
  /// In en, this message translates to:
  /// **'Best match'**
  String get sxBest;

  /// No description provided for @sxMore.
  ///
  /// In en, this message translates to:
  /// **'More results'**
  String get sxMore;

  /// No description provided for @sxClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get sxClearAll;

  /// No description provided for @sxRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String sxRemove(String name);

  /// No description provided for @sxTryDueToday.
  ///
  /// In en, this message translates to:
  /// **'Loans due today'**
  String get sxTryDueToday;

  /// No description provided for @sxTryOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue loans'**
  String get sxTryOverdue;

  /// No description provided for @sxTryApprovals.
  ///
  /// In en, this message translates to:
  /// **'Waiting for my approval'**
  String get sxTryApprovals;

  /// No description provided for @sxTryOnLeave.
  ///
  /// In en, this message translates to:
  /// **'Who is on leave today'**
  String get sxTryOnLeave;

  /// No description provided for @sxTryMyWeek.
  ///
  /// In en, this message translates to:
  /// **'My tasks due this week'**
  String get sxTryMyWeek;

  /// No description provided for @sxUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload a file'**
  String get sxUpload;

  /// No description provided for @sxAskAi.
  ///
  /// In en, this message translates to:
  /// **'Ask ElvenAI'**
  String get sxAskAi;

  /// No description provided for @sxLateDays.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{≥ 1 day late} other{≥ {n} days late}}'**
  String sxLateDays(int n);

  /// No description provided for @sxDueTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Due tomorrow'**
  String get sxDueTomorrow;

  /// No description provided for @sxDueThisWeek.
  ///
  /// In en, this message translates to:
  /// **'Due this week'**
  String get sxDueThisWeek;

  /// No description provided for @sxDueNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Due next week'**
  String get sxDueNextWeek;

  /// No description provided for @sxAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount {amount}'**
  String sxAmount(String amount);

  /// No description provided for @sxOnLeave.
  ///
  /// In en, this message translates to:
  /// **'On leave today'**
  String get sxOnLeave;

  /// No description provided for @sxMyTasks.
  ///
  /// In en, this message translates to:
  /// **'My tasks'**
  String get sxMyTasks;

  /// No description provided for @sxAccounts.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 account} other{{n} accounts}}'**
  String sxAccounts(int n);

  /// No description provided for @sxOwed.
  ///
  /// In en, this message translates to:
  /// **'{amount} owed'**
  String sxOwed(String amount);

  /// No description provided for @sxDaysLate.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 day late} other{{n} days late}}'**
  String sxDaysLate(int n);

  /// No description provided for @sxOwes.
  ///
  /// In en, this message translates to:
  /// **'Owes'**
  String get sxOwes;

  /// No description provided for @sxStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get sxStatus;

  /// No description provided for @sxPost.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get sxPost;

  /// No description provided for @sxCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get sxCall;

  /// No description provided for @sxMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get sxMessage;

  /// No description provided for @sxWhyAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get sxWhyAccount;

  /// No description provided for @sxWhy.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String sxWhy(String label, String value);

  /// No description provided for @sxAskAiAbout.
  ///
  /// In en, this message translates to:
  /// **'Ask ElvenAI: “{query}”'**
  String sxAskAiAbout(String query);

  /// No description provided for @sxAskAiSub.
  ///
  /// In en, this message translates to:
  /// **'Hand this search to the assistant'**
  String get sxAskAiSub;

  /// No description provided for @sxNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing found for “{query}”'**
  String sxNothing(String query);

  /// No description provided for @sxNothingSub.
  ///
  /// In en, this message translates to:
  /// **'Try a name, a mobile or account number, or words like “overdue” and “due today”.'**
  String get sxNothingSub;

  /// No description provided for @sxNothingFiltered.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches these filters'**
  String get sxNothingFiltered;

  /// No description provided for @sxNothingFilteredSub.
  ///
  /// In en, this message translates to:
  /// **'Remove a filter to widen the search.'**
  String get sxNothingFilteredSub;

  /// No description provided for @sxShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get sxShowMore;

  /// No description provided for @sxNoOpenLoans.
  ///
  /// In en, this message translates to:
  /// **'No open loans'**
  String get sxNoOpenLoans;

  /// No description provided for @sxChooseLoan.
  ///
  /// In en, this message translates to:
  /// **'Which loan is being paid?'**
  String get sxChooseLoan;

  /// No description provided for @sxGone.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be opened any more.'**
  String get sxGone;

  /// No description provided for @sxNoCall.
  ///
  /// In en, this message translates to:
  /// **'This phone can\'t do that from here.'**
  String get sxNoCall;

  /// No description provided for @sxIdleSub.
  ///
  /// In en, this message translates to:
  /// **'People, loans, tasks, files and records in one place. Words like “overdue” or “due today” work too.'**
  String get sxIdleSub;

  /// No description provided for @sxOpenLoans.
  ///
  /// In en, this message translates to:
  /// **'Open loans'**
  String get sxOpenLoans;
}

class _SDelegate extends LocalizationsDelegate<S> {
  const _SDelegate();

  @override
  Future<S> load(Locale locale) {
    return SynchronousFuture<S>(lookupS(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_SDelegate old) => false;
}

S lookupS(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return SEn();
    case 'zh':
      return SZh();
  }

  throw FlutterError(
    'S.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
