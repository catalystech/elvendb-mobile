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
  String get me => '我的';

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
  String version(String v) {
    return '版本 $v';
  }

  @override
  String get statusTodo => '待办';

  @override
  String get statusInProgress => '进行中';

  @override
  String get statusReview => '待审核';

  @override
  String get statusDone => '已完成';

  @override
  String dueOn(String date) {
    return '$date 到期';
  }

  @override
  String stepsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已完成 $count 步',
    );
    return '$_temp0';
  }

  @override
  String get next => '下一步';

  @override
  String get startTimer => '开始计时';

  @override
  String get stop => '停止';

  @override
  String get timerRunning => '正在计时';

  @override
  String loggedSoFar(String hours) {
    return '已记录 $hours';
  }

  @override
  String get noTimeLogged => '尚未记录工时';

  @override
  String timeLogged(String time) {
    return '已记录 $time';
  }

  @override
  String get timerElsewhere => '正在为另一项任务计时';

  @override
  String get addComment => '添加评论';

  @override
  String get send => '发送';

  @override
  String get back => '返回';

  @override
  String get close => '关闭';

  @override
  String get changeStatus => '更改状态';

  @override
  String get readOnlyTask => '您的角色只能查看此任务，不能修改。';

  @override
  String get timeOff => '请假';

  @override
  String get requestLeave => '申请请假';

  @override
  String get leaveSentence1 => '我想请';

  @override
  String get leaveSentence2 => '的';

  @override
  String get leaveSentence3 => '，开始于';

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String get halfDay => '半天';

  @override
  String daysText(String days) {
    return '$days 天';
  }

  @override
  String get other => '其他';

  @override
  String get lastDay => '最后一天';

  @override
  String backOn(String date) {
    return '$date返回工作。';
  }

  @override
  String leftAfter(String left, String total) {
    return '此后剩余 $left / $total 天';
  }

  @override
  String overAllowance(String left) {
    return '已超过您剩余的 $left 天。';
  }

  @override
  String used(String n) {
    return '已用 $n';
  }

  @override
  String thisRequest(String n) {
    return '本次 $n';
  }

  @override
  String leftN(String n) {
    return '剩余 $n';
  }

  @override
  String get noteOptional => '添加备注';

  @override
  String get sendRequest => '提交申请';

  @override
  String get requestSent => '申请已提交';

  @override
  String get notLinkedMsg => '您的账号尚未关联员工。请联系工作区管理员在桌面版 ElvenDB 中关联。';

  @override
  String get noLeaveTypes => '尚未设置请假类型。';

  @override
  String get chooseLeaveType => '请假类型';

  @override
  String get account => '账户';

  @override
  String get app => '应用';

  @override
  String get general => '通用';

  @override
  String get darkMode => '深色模式';

  @override
  String get aboutElven => '关于 ElvenDB';

  @override
  String get work => '工作';

  @override
  String get people => '同事';

  @override
  String openCount(int n) {
    return '$n 项进行中';
  }

  @override
  String overdueCount(int n) {
    return '$n 项逾期';
  }

  @override
  String get projects => '项目';

  @override
  String get myTasks => '我的任务';

  @override
  String get today => '今天';

  @override
  String get thisWeek => '本周';

  @override
  String get later => '之后';

  @override
  String get nothingAssigned => '没有分配给你的任务。';

  @override
  String get pmNotLinked => '需要管理员先将你关联到员工，任务才会显示在这里。';

  @override
  String get moveTo => '移至';

  @override
  String get nothingHere => '这里没有内容';

  @override
  String pctDone(int n) {
    return '已完成 $n%';
  }

  @override
  String get myDay => '我的一天';

  @override
  String get notClockedIn => '尚未打卡';

  @override
  String inSince(String time) {
    return '$time 已上班';
  }

  @override
  String get clockIn => '上班打卡';

  @override
  String get clockOut => '下班打卡';

  @override
  String get doneForToday => '今天已下班';

  @override
  String get awayToday => '今天休假';

  @override
  String untilDay(String day) {
    return '至 $day';
  }

  @override
  String get everyoneIn => '今天全员在岗。';

  @override
  String get directory => '通讯录';

  @override
  String get searchPeople => '搜索同事';

  @override
  String get copied => '已复制';

  @override
  String get notifications => '通知';

  @override
  String get nothingNew => '没有新通知。';

  @override
  String clockedIn(String time) {
    return '$time 已上班打卡';
  }

  @override
  String clockedOut(String time) {
    return '$time 已下班打卡';
  }

  @override
  String get away => '休假';

  @override
  String get comments => '评论';

  @override
  String get leave => '休假';

  @override
  String asksForLeave(String name, String days, num count) {
    return '$name 申请休假 $days 天';
  }

  @override
  String get daysLeftLabel => '剩余天数';

  @override
  String goodMorning(String name) {
    return '早上好，$name';
  }

  @override
  String goodAfternoon(String name) {
    return '下午好，$name';
  }

  @override
  String goodEvening(String name) {
    return '晚上好，$name';
  }

  @override
  String get inToday => '今日在岗';

  @override
  String youAreIn(String time) {
    return '你已于 $time 上班';
  }

  @override
  String get youAreNotIn => '你还没有打卡';

  @override
  String youLeft(String time) {
    return '你已于 $time 下班';
  }

  @override
  String legendIn(int n) {
    return '在岗 $n';
  }

  @override
  String legendAway(int n) {
    return '休假 $n';
  }

  @override
  String legendOut(int n) {
    return '未到 $n';
  }

  @override
  String get openTasks => '进行中\n的任务';

  @override
  String get leaveDaysLeft => '剩余\n假期天数';

  @override
  String get needsYou => '待你处理';

  @override
  String get leaveBalance => '今年剩余假期';

  @override
  String ofTotal(String n) {
    return '共 $n';
  }

  @override
  String peopleIn(int n, int total) {
    return '$total 人中 $n 人在岗';
  }

  @override
  String awayCount(int n) {
    return '$n 人休假';
  }

  @override
  String get hUnit => '小时';

  @override
  String get mUnit => '分';

  @override
  String get workedToday => '今日工时';

  @override
  String get openTasksLabel => '进行中的任务';

  @override
  String get leaveLeftLabel => '剩余假期天数';

  @override
  String get tables => '数据表';

  @override
  String get files => '文件';

  @override
  String get storage => '存储';

  @override
  String tablesCount(int n) {
    return '$n 张表';
  }

  @override
  String recordsCount(int n) {
    return '$n 条记录';
  }

  @override
  String fieldsCount(int n) {
    return '$n 个字段';
  }

  @override
  String itemsCount(int n) {
    return '$n 项';
  }

  @override
  String get searchTables => '搜索数据表';

  @override
  String searchIn(String name) {
    return '搜索$name';
  }

  @override
  String get noTables => '还没有数据表';

  @override
  String get noTablesSub => '数据表需在桌面端创建。';

  @override
  String get noAccess => '暂无可查看的内容';

  @override
  String get noAccessSub => '请联系工作区管理员为你的角色开通数据表权限。';

  @override
  String get permsFailed => '无法加载你的权限，请下拉重试。';

  @override
  String get noRecords => '还没有记录';

  @override
  String get noMatches => '没有匹配的结果';

  @override
  String get sortBy => '排序方式';

  @override
  String get newestFirst => '最新在前';

  @override
  String get oldestFirst => '最早在前';

  @override
  String get recentlyUpdated => '最近更新';

  @override
  String ascendingBy(String name) {
    return '$name，从低到高';
  }

  @override
  String descendingBy(String name) {
    return '$name，从高到低';
  }

  @override
  String get newRecord => '新建记录';

  @override
  String newIn(String name) {
    return '在$name中新建';
  }

  @override
  String get edit => '编辑';

  @override
  String get save => '保存';

  @override
  String get delete => '删除';

  @override
  String get deleteRecord => '删除记录';

  @override
  String get deleteRecordAsk => '确定删除这条记录吗？此操作无法撤销。';

  @override
  String get saved => '已保存';

  @override
  String get deleted => '已删除';

  @override
  String get couldNotSave => '无法保存，请检查网络和权限。';

  @override
  String get couldNotDelete => '无法删除';

  @override
  String fieldNeeded(String name) {
    return '请填写$name';
  }

  @override
  String fieldNotNumber(String name) {
    return '$name必须是数字';
  }

  @override
  String fieldRange(String name, String min, String max) {
    return '$name需在 $min 到 $max 之间';
  }

  @override
  String get createdOn => '创建于';

  @override
  String get updatedOn => '更新于';

  @override
  String get yes => '是';

  @override
  String get no => '否';

  @override
  String get notSet => '未设置';

  @override
  String get editOnDesktop => '请在桌面端编辑';

  @override
  String get choose => '请选择';

  @override
  String get chooseRecord => '选择记录';

  @override
  String get clear => '清除';

  @override
  String get done => '完成';

  @override
  String get date => '日期';

  @override
  String get time => '时间';

  @override
  String get addFile => '添加文件';

  @override
  String get takePhoto => '拍照';

  @override
  String get photoLibrary => '相册';

  @override
  String get chooseFile => '选择文件';

  @override
  String get upload => '上传';

  @override
  String uploading(String name) {
    return '正在上传 $name';
  }

  @override
  String get uploadFailed => '上传失败';

  @override
  String get uploaded => '已上传';

  @override
  String get folders => '文件夹';

  @override
  String get emptyFolder => '此文件夹为空';

  @override
  String get searchFolder => '搜索此文件夹';

  @override
  String get rename => '重命名';

  @override
  String get open => '打开';

  @override
  String get openElsewhere => '用其他应用打开';

  @override
  String get deleteFile => '删除文件';

  @override
  String deleteFileAsk(String name) {
    return '确定删除“$name”吗？此操作无法撤销。';
  }

  @override
  String get couldNotRename => '无法重命名';

  @override
  String get couldNotOpen => '无法打开此文件';

  @override
  String get fileGone => '文件不存在';

  @override
  String usedOf(String used, String total) {
    return '已用 $used，共 $total';
  }

  @override
  String usedOnly(String used) {
    return '已用 $used';
  }

  @override
  String get allTables => '全部数据表';

  @override
  String get recentFiles => '最近文件';

  @override
  String get lockedField => '你无法修改此字段';

  @override
  String get accessDenied => '你没有访问权限';

  @override
  String get name => '名称';

  @override
  String get details => '详情';

  @override
  String get noPreview => '此类文件无法预览';

  @override
  String get topLevel => '全部文件';

  @override
  String get recordsLabel => '条记录';

  @override
  String get filesLabel => '个文件';

  @override
  String get storageLabel => '存储';

  @override
  String get yourData => '你的工作区';

  @override
  String get searchRecords => '搜索记录';

  @override
  String selected(int n) {
    return '已选 $n 项';
  }

  @override
  String get discardTitle => '放弃更改？';

  @override
  String get discardAsk => '你在此处的更改尚未保存。';

  @override
  String get discard => '放弃';

  @override
  String needsDesktop(String name) {
    return '“$name”只能在桌面端填写，请在桌面端新建这条记录。';
  }

  @override
  String get tooLarge => '文件过大，无法在手机上打开';

  @override
  String get fetching => '正在获取文件…';

  @override
  String get tapToRetry => '无法加载更多，点按重试。';

  @override
  String get remoteWork => '远程办公';

  @override
  String get remoteWorkSub => '申请在工作地点以外打卡';

  @override
  String asksForRemote(String name, int days) {
    return '$name申请远程办公 $days 天';
  }

  @override
  String fenceOutside(String distance, String site) {
    return '你距离$site还有 $distance';
  }

  @override
  String fenceOutsideSub(int radius) {
    return '进入 $radius 米范围内即可打卡。';
  }

  @override
  String get fenceRough => '定位不够精确';

  @override
  String get fenceRoughSub => '请移到信号更好的位置，或开启精确定位后重试。';

  @override
  String get fenceNoSites => '打卡地点尚未设置';

  @override
  String get fenceNoSitesSub => '请联系人事添加带位置的工作地点。';

  @override
  String get locOff => '定位服务已关闭';

  @override
  String get locOffSub => '请开启定位，以便 ElvenDB 确认你在工作地点。';

  @override
  String get locDenied => 'ElvenDB 无法获取你的位置';

  @override
  String get locDeniedSub => '请允许 ElvenDB 使用定位以便在工作地点打卡。仅在打卡时读取位置。';

  @override
  String get locMocked => '正在使用模拟位置';

  @override
  String get locMockedSub => '请关闭本机的模拟位置后重试。';

  @override
  String get locTimeout => '无法获取你的位置';

  @override
  String get locTimeoutSub => '请到开阔处重试。';

  @override
  String get tryAgain => '重试';

  @override
  String get openSettings => '打开设置';

  @override
  String get askRemote => '申请远程办公';

  @override
  String get remoteIntro => '申请在以下日期于工作地点以外打卡，由负责审批请假的人决定。';

  @override
  String get fromDay => '开始';

  @override
  String get toDay => '结束';

  @override
  String get reasonOptional => '原因（选填）';

  @override
  String get yourRequests => '我的申请';

  @override
  String get noRequests => '暂无申请';

  @override
  String get statusPending => '待审批';

  @override
  String get statusApproved => '已批准';

  @override
  String get statusRejected => '已拒绝';

  @override
  String get statusCancelled => '已取消';

  @override
  String get cancelRequest => '取消申请';

  @override
  String get locating => '正在定位…';

  @override
  String get locImpreciseSub => 'ElvenDB 目前只能获取大致位置。请在设置中为它开启精确位置后重试。';

  @override
  String get upNext => '接下来';

  @override
  String get seeAll => '查看全部';

  @override
  String get showPassword => '显示密码';

  @override
  String get hidePassword => '隐藏密码';

  @override
  String get money => '资金';

  @override
  String get finMine => '我的';

  @override
  String get finEveryone => '全部';

  @override
  String get finCollectedToday => '今日已收';

  @override
  String get finCollected => '已收';

  @override
  String get finCollectionRate => '回收率';

  @override
  String get finLoansDueLabel => '到期笔数';

  @override
  String get finLateLoans => '逾期贷款';

  @override
  String get finHighRisk => '高风险';

  @override
  String get finDefaulted => '违约';

  @override
  String get finDelinquent => '拖欠';

  @override
  String finDaysRange(int a, int b) {
    return '$a–$b 天';
  }

  @override
  String finDaysOver(int n) {
    return '$n 天以上';
  }

  @override
  String get finWaiting => '待处理';

  @override
  String get finToDisburse => '待放款';

  @override
  String get finPendingApproval => '待审批';

  @override
  String get finVaults => '余额';

  @override
  String get finOutstanding => '在贷余额';

  @override
  String finActiveLoans(int n) {
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String nString = nNumberFormat.format(n);

    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$nString 笔在贷',
      zero: '没有在贷',
    );
    return '$_temp0';
  }

  @override
  String get finActiveLoansLabel => '在贷笔数';

  @override
  String get finLoans => '贷款';

  @override
  String get finNoneDue => '今天没有到期的贷款';

  @override
  String get finNoneOverdue => '没有逾期的贷款';

  @override
  String get finNoneHighRisk => '没有高风险贷款';

  @override
  String get finNoneDefaulted => '没有违约贷款';

  @override
  String get finNoneDelinquent => '没有拖欠账户';

  @override
  String get finNoneApproved => '没有待放款的贷款';

  @override
  String get finNonePending => '没有待审批的贷款';

  @override
  String finDueOn(String date) {
    return '$date 到期';
  }

  @override
  String finDaysOverdue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '逾期 $n 天',
      zero: '已逾期',
    );
    return '$_temp0';
  }

  @override
  String finApprovedOn(String date) {
    return '$date 批准';
  }

  @override
  String finSubmittedOn(String date) {
    return '$date 提交';
  }

  @override
  String get finStatusIncomplete => '未完成';

  @override
  String get finStatusOngoing => '还款中';

  @override
  String get finStatusCleared => '已结清';

  @override
  String get finStatusTerminated => '已终止';

  @override
  String get finStatusRejected => '已拒绝';

  @override
  String get finStatusArchived => '已归档';

  @override
  String get finCurrentBalance => '当前余额';

  @override
  String finPaidOf(String paid, String total) {
    return '已还 $paid，共 $total';
  }

  @override
  String get finTerms => '贷款条款';

  @override
  String get finPrincipal => '本金';

  @override
  String get finAnnualRate => '年利率';

  @override
  String get finCompound => '复利';

  @override
  String get finTerm => '期限';

  @override
  String get finInstallments => '期数';

  @override
  String get finInstallment => '每期还款';

  @override
  String get finInterest => '利息';

  @override
  String get finTotal => '应还总额';

  @override
  String finWeeks(int n) {
    return '$n 周';
  }

  @override
  String finMonths(int n) {
    return '$n 个月';
  }

  @override
  String finQuarters(int n) {
    return '$n 个季度';
  }

  @override
  String finYears(int n) {
    return '$n 年';
  }

  @override
  String get finWeekly => '每周一期';

  @override
  String get finMonthly => '每月一期';

  @override
  String get finQuarterly => '每季度一期';

  @override
  String get finYearly => '每年一期';

  @override
  String get finFees => '费用';

  @override
  String get finProcessingFee => '手续费';

  @override
  String get finInsuranceFee => '保险费';

  @override
  String get finPaid => '已付';

  @override
  String get finNotPaid => '未付';

  @override
  String get finOfficer => '信贷员';

  @override
  String get finVault => '金库';

  @override
  String get finIssued => '放款日期';

  @override
  String get finNextDue => '下次到期';

  @override
  String get finSchedule => '还款计划';

  @override
  String finPaidOn(String date) {
    return '$date 已还';
  }

  @override
  String finPaidSoFar(String amount) {
    return '已还 $amount';
  }

  @override
  String get finNoSchedule => '放款后会生成还款计划。';

  @override
  String get finScheduleFailed => '还款计划加载失败';

  @override
  String get finBalance => '余额';

  @override
  String get finThisMonth => '本月';

  @override
  String get finRevenue => '收入';

  @override
  String get finSpend => '支出';

  @override
  String get finCashFlow => '现金流';

  @override
  String get finLast12 => '近 12 个月';

  @override
  String get finFlowFailed => '现金流加载失败';

  @override
  String get finDueFromLoans => '今日应收';

  @override
  String finRepayDue(String name) {
    return '$name 今天有一笔还款到期';
  }

  @override
  String finLoanOverdue(String name) {
    return '$name 的贷款已逾期';
  }

  @override
  String get finCopyNumber => '复制号码';

  @override
  String get finNoVaults => '还没有金库';

  @override
  String finSeeAllVaults(int n) {
    return '查看全部 $n 个';
  }

  @override
  String finDueTodayAmount(String amount) {
    return '今天应还 $amount';
  }

  @override
  String get finRepaid => '已还';

  @override
  String get finDueSince => '到期日';

  @override
  String get finRecordPayment => '登记还款';

  @override
  String finInstallmentOf(int n, int count) {
    return '第 $n 期，共 $count 期';
  }

  @override
  String finInstallmentNo(int n) {
    return '第 $n 期';
  }

  @override
  String get finAmount => '金额';

  @override
  String get finPartial => '部分还款';

  @override
  String get finPartialSub => '收款少于本期应还金额';

  @override
  String get finPayDate => '还款日期';

  @override
  String finLeftOnInstallment(String amount) {
    return '本期尚欠 $amount';
  }

  @override
  String finOwedOnLoan(String amount) {
    return '贷款尚欠 $amount';
  }

  @override
  String get finPayNoFund => '该贷款还没有收款的金库。';

  @override
  String get finPayNoAmount => '请输入收到的金额。';

  @override
  String get finPayNotPositive => '金额必须大于零。';

  @override
  String finPayOver(String amount) {
    return '超过了该贷款尚欠的 $amount。';
  }

  @override
  String get finPayFuture => '还款日期不能晚于今天。';

  @override
  String get finPayUnknownOwed => '这里读不到该贷款的欠款，请在桌面端登记还款。';

  @override
  String get finNoOutstanding => '没有待还的分期';

  @override
  String get finContinue => '继续';

  @override
  String get finPayConfirmTitle => '确认登记这笔还款？';

  @override
  String finPayConfirm(String name, String date) {
    return '$date 收到 $name 的还款。';
  }

  @override
  String finPayConfirmToday(String name, String date) {
    return '今天（$date）收到 $name 的还款。';
  }

  @override
  String finPayConfirmNote(int n, String vault) {
    return '将计入第 $n 期，存入$vault。在手机上无法撤销。';
  }

  @override
  String finPayConfirmNoteBare(int n) {
    return '将计入第 $n 期。在手机上无法撤销。';
  }

  @override
  String get finPayRecorded => '还款已登记';

  @override
  String get finPayUnknownTitle => '这笔还款可能没有登记成功';

  @override
  String get finPayUnknown =>
      '没有收到答复，这笔还款可能已经登记，也可能没有。请先核对该贷款的余额和还款计划，再决定是否重试。';

  @override
  String get finPayRefusedTitle => '服务器拒绝了这笔还款';

  @override
  String get finPayRefused => '没有说明原因。';

  @override
  String get finCheckLoanFirst => '重试前请先核对该贷款。';

  @override
  String get finPayMovedTitle => '该贷款已有变动';

  @override
  String get finPayMoved => '在你打开之后已有人处理过它，因此没有提交。请重新查看后再登记还款。';

  @override
  String get finPayUnsentTitle => '没有提交';

  @override
  String get finPayUnsent => '暂时无法核对该贷款，还款没有提交。请稍后再试。';

  @override
  String get finCheckLoan => '查看贷款';

  @override
  String get finApproveTitle => '批准这笔贷款？';

  @override
  String get finApproveNote => '批准后等待放款：先选择金库、收取费用，然后放款。';

  @override
  String get finApproved => '贷款已批准';

  @override
  String get finApproveMoved => '该贷款已不在待审批状态。';

  @override
  String get finApproveDenied => '你无法批准这笔贷款。';

  @override
  String get finApproveFailed => '未能批准该贷款，请核对后再试。';

  @override
  String get finLoanToApprove => '待审批贷款';

  @override
  String finAsksApproval(String name) {
    return '$name 的贷款等待审批';
  }

  @override
  String finPayOverInstallment(String amount) {
    return '超过了本期尚欠的 $amount，多出的部分请另行登记。';
  }

  @override
  String get finPayUnableTitle => '这笔还款无法在手机上登记';

  @override
  String get finPayUnable => '读不到该贷款账户的还款人，因此没有提交。请在桌面端登记还款。';

  @override
  String get elvenAi => 'ElvenAI';

  @override
  String get aiAsk => '有什么想问的';

  @override
  String get aiNewChat => '新对话';

  @override
  String get aiNoChats => '还没有提问';

  @override
  String get aiNoChatsSub => '你的提问会保存在这里，只保存在这部手机上。';

  @override
  String aiKeptHere(int count) {
    return '仅保存在这部手机上，保留最近的 $count 个对话。';
  }

  @override
  String get aiSearch => '搜索对话';

  @override
  String get aiYesterday => '昨天';

  @override
  String get aiLastWeek => '过去 7 天';

  @override
  String get aiEarlier => '更早';

  @override
  String get aiRenameTitle => '为对话命名';

  @override
  String get aiDeleteTitle => '删除这个对话？';

  @override
  String get aiDeleteAsk => '它会从这部手机上移除，无法恢复。';

  @override
  String aiUsageFree(int used, int total) {
    return '本月免费提问已用 $used/$total 次';
  }

  @override
  String get aiUsageOver => '本月的免费提问已用完';

  @override
  String get aiSuggestion1 => '总结本周数据的变化';

  @override
  String get aiSuggestion2 => '今天有哪些记录需要关注？';

  @override
  String get aiSuggestion3 => '按金额显示前 10 条记录';

  @override
  String get aiSuggestion4 => '解释我的数据表之间的关系';

  @override
  String get aiDisclaimer => 'ElvenAI 不是人类，可能会出错，请务必自行核对。';

  @override
  String get aiStopped => '你已停止此回复';

  @override
  String get aiFailed => '抱歉，我目前无法提供回复。';

  @override
  String get aiFaultAuth => 'ElvenAI 未接受你的登录，请退出后重新登录。';

  @override
  String get aiFaultNetwork => '连接已中断，请检查网络后重试。';

  @override
  String get aiFaultGone => '这条回复已不再保留，请重新提问。';

  @override
  String get aiFaultUsage => '有未结清的使用费用，充值后即可继续。';

  @override
  String get aiThinking => '思考中…';

  @override
  String get aiReconnecting => '重新连接中…';

  @override
  String get aiCompacting => '正在压缩我们的对话，以便继续聊天…';

  @override
  String get aiCompacted => '记忆快照已就绪，正在恢复对话…';

  @override
  String get aiWriting => '正在撰写回复…';

  @override
  String aiPlanProgress(int done, int total) {
    return '已完成 $done/$total 步';
  }

  @override
  String aiActions(int count) {
    return '$count 项操作';
  }

  @override
  String aiStepSearching(String table) {
    return '正在搜索$table…';
  }

  @override
  String aiStepSearched(String table) {
    return '已搜索$table';
  }

  @override
  String aiStepCounting(String table) {
    return '正在统计$table…';
  }

  @override
  String aiStepCounted(String table) {
    return '已统计$table';
  }

  @override
  String aiStepExploring(String table) {
    return '正在查看$table的关联…';
  }

  @override
  String aiStepExplored(String table) {
    return '已查看$table的关联';
  }

  @override
  String get aiStepOpening => '正在打开文件…';

  @override
  String aiStepOpened(String name) {
    return '已打开 $name';
  }

  @override
  String aiStepMakingPdf(String name) {
    return '正在生成报告 $name…';
  }

  @override
  String aiStepMadePdf(String name) {
    return '已生成报告 $name';
  }

  @override
  String aiStepMakingDeck(String name) {
    return '正在生成演示文稿 $name…';
  }

  @override
  String aiStepMadeDeck(String name) {
    return '已生成演示文稿 $name';
  }

  @override
  String aiStepTotalling(String table) {
    return '正在汇总$table…';
  }

  @override
  String aiStepTotalled(String table) {
    return '已汇总$table';
  }

  @override
  String aiStepMakingSheet(String name) {
    return '正在生成表格 $name…';
  }

  @override
  String aiStepMadeSheet(String name) {
    return '已生成表格 $name';
  }

  @override
  String aiStepDrafting(String table) {
    return '正在为$table起草操作…';
  }

  @override
  String aiStepDrafted(String table) {
    return '已为$table起草操作';
  }

  @override
  String aiStepDesigning(String name) {
    return '正在设计 $name…';
  }

  @override
  String aiStepDesigned(String name) {
    return '已设计 $name';
  }

  @override
  String aiStepRecords(int count) {
    return '$count 条记录';
  }

  @override
  String aiStepPages(int count) {
    return '$count 页';
  }

  @override
  String aiStepSlides(int count) {
    return '$count 张幻灯片';
  }

  @override
  String get aiStepFailed => '未成功';

  @override
  String get aiProgress => '步骤';

  @override
  String get aiPlan => '计划';

  @override
  String get aiDid => '做了什么';

  @override
  String get aiMade => '生成的文件';

  @override
  String get aiSources => '来源';

  @override
  String aiShowAll(int count) {
    return '显示全部 $count 条';
  }

  @override
  String get aiShowFewer => '收起';

  @override
  String aiChartNote(String title) {
    return '这条回复附有图表“$title”，请在电脑上打开 ElvenDB 查看。';
  }

  @override
  String get aiChartNoteBare => '这条回复附有图表，请在电脑上打开 ElvenDB 查看。';

  @override
  String get aiActionNote => '请在电脑上打开 ElvenDB 进行批准。在你批准前不会发送或修改任何内容。';

  @override
  String aiDesignNote(String name) {
    return 'ElvenAI 设计了“$name”，请在电脑上打开 ElvenDB 创建。';
  }

  @override
  String get aiDesignNoteBare => 'ElvenAI 完成了一项设计，请在电脑上打开 ElvenDB 创建。';

  @override
  String get aiCopy => '复制';

  @override
  String get aiGood => '回答得好';

  @override
  String get aiBad => '回答得不好';

  @override
  String get aiSourceUnnamed => '未命名记录';

  @override
  String aiOwedAdmin(String amount) {
    return '你的账户有未结清的使用费用（$amount）。充值后即可继续使用 ElvenAI。';
  }

  @override
  String aiOwedMember(String amount) {
    return '你所在的组织有未结清的使用费用（$amount）。请联系管理员充值。';
  }

  @override
  String get aiNoBalanceAdmin => '本月免费的 ElvenAI 用量已用完，且余额为零。充值后即可继续。';

  @override
  String get aiNoBalanceMember => '你所在组织本月免费的 ElvenAI 用量已用完，且余额为零。请联系管理员充值。';

  @override
  String get aiSpendLimitAdmin => '你已达到每月令牌限制及额外用量支出限制，下一个账单周期开始后即可继续使用。';

  @override
  String get aiSpendLimitMember => '你已达到每月令牌限制及所在组织的额外用量支出限制，下一个账单周期开始后即可继续使用。';

  @override
  String get aiLimitAdmin => '你已达到每月令牌限制。请在设置中启用额外用量以继续。';

  @override
  String get aiLimitMember => '你已达到每月令牌限制。请联系管理员启用额外用量。';

  @override
  String get aiBilledAdmin => '本月免费额度已用完，后续消息将按套餐计费。';

  @override
  String get aiBilledMember => '本月免费额度已用完，后续消息将计入你所在组织的账单。';

  @override
  String get aiLinkFailed => '无法打开链接';

  @override
  String get hrMyProfile => '我的档案';

  @override
  String get hrMyPayslips => '我的工资单';

  @override
  String get hrProfileSub => '资料、假期与考勤';

  @override
  String get hrPayslipsSub => '每月工资明细';

  @override
  String get hrAtWork => '我的工作';

  @override
  String get hrPayslip => '工资单';

  @override
  String get hrPayslips => '工资单';

  @override
  String get hrNetPay => '实发工资';

  @override
  String get hrLatestNet => '最近实发';

  @override
  String get hrPayDay => '发薪日';

  @override
  String get hrPaidOn => '发放日期';

  @override
  String hrPaidDate(String date) {
    return '$date发放';
  }

  @override
  String hrPayDayOn(String date) {
    return '$date发薪';
  }

  @override
  String get hrNoPayslips => '暂无工资单';

  @override
  String get hrNoPayslipsSub => '人事批准发薪后，工资单会显示在这里。';

  @override
  String get hrPayNoAccess => '工资单由人事保管';

  @override
  String get hrPayNoAccessSub => '如需查看，请联系管理员开通权限。';

  @override
  String get hrNotLinked => '尚未关联员工';

  @override
  String get hrHideAmounts => '隐藏金额';

  @override
  String get hrShowAmounts => '显示金额';

  @override
  String get hrEarnings => '收入';

  @override
  String get hrBasicPay => '基本工资';

  @override
  String get hrGross => '应发';

  @override
  String get hrGrossPay => '应发合计';

  @override
  String get hrDeductions => '扣款';

  @override
  String get hrTotalDeductions => '扣款合计';

  @override
  String get hrEmployerPaid => '单位缴纳';

  @override
  String get hrEmployerTotal => '合计';

  @override
  String get hrEmployerNote => '由单位承担，不从工资中扣除。';

  @override
  String hrTakeHome(int percent) {
    return '实发占应发的 $percent%';
  }

  @override
  String get hrNotes => '备注';

  @override
  String get hrNewer => '较新';

  @override
  String get hrOlder => '较早';

  @override
  String get hrStatusPaid => '已发放';

  @override
  String get hrStatusDraft => '草稿';

  @override
  String hrPayslipReady(String period) {
    return '$period 工资单已出';
  }

  @override
  String get hrFullTime => '全职';

  @override
  String get hrPartTime => '兼职';

  @override
  String get hrContractor => '外部合作';

  @override
  String get hrIntern => '实习';

  @override
  String get hrPermanent => '无固定期限';

  @override
  String get hrFixedTerm => '固定期限';

  @override
  String get hrProbation => '试用期';

  @override
  String get hrMonthly => '每月';

  @override
  String get hrBiweekly => '每两周';

  @override
  String get hrWeekly => '每周';

  @override
  String get hrAttPresent => '出勤';

  @override
  String get hrAttLate => '迟到';

  @override
  String get hrAttAbsent => '缺勤';

  @override
  String get hrAttLeave => '请假';

  @override
  String get hrAttRemote => '远程';

  @override
  String get hrAttHoliday => '假日';

  @override
  String get hrDepartment => '部门';

  @override
  String get hrEmployeeNo => '工号';

  @override
  String get hrWithUs => '司龄';

  @override
  String hrServedYM(int y, int m) {
    return '$y 年 $m 个月';
  }

  @override
  String hrServedY(int y) {
    return '$y 年';
  }

  @override
  String hrServedM(int m) {
    return '$m 个月';
  }

  @override
  String get hrWork => '工作信息';

  @override
  String get hrManager => '直属上级';

  @override
  String get hrEmployment => '用工类型';

  @override
  String get hrWorkMode => '办公方式';

  @override
  String get hrOnSite => '现场办公';

  @override
  String get hrRemote => '远程办公';

  @override
  String get hrHired => '入职日期';

  @override
  String get hrAttendanceMonth => '本月考勤';

  @override
  String get hrNoAttendance => '本月暂无考勤记录。';

  @override
  String get hrContract => '合同';

  @override
  String get hrContractType => '合同类型';

  @override
  String get hrContractTerm => '合同期限';

  @override
  String hrSince(String date) {
    return '自$date起';
  }

  @override
  String get hrPayFrequency => '发薪周期';

  @override
  String get hrEnded => '已结束';

  @override
  String get hrPersonal => '个人信息';

  @override
  String get hrPersonalNote => '仅本人和人事可见。';

  @override
  String get hrPersonalNoteHr => '因你负责人事档案而可见。';

  @override
  String get hrDob => '出生日期';

  @override
  String get hrGender => '性别';

  @override
  String get hrMale => '男';

  @override
  String get hrFemale => '女';

  @override
  String get hrNationalId => '身份证';

  @override
  String get hrPassport => '护照';

  @override
  String get hrIdNumber => '证件号码';

  @override
  String get hrAddress => '住址';

  @override
  String hrDaysLeftOf(String total) {
    return '天，共 $total 天';
  }

  @override
  String get hrDaysTaken => '天已休';

  @override
  String hrAwayUntil(String day) {
    return '休假至$day';
  }

  @override
  String hrCopy(String text) {
    return '复制 $text';
  }

  @override
  String get dayDone => '已下班';

  @override
  String daysLeft(String days, num count) {
    return '还剩 $days 天';
  }

  @override
  String get remoteShort => '异地打卡';

  @override
  String get loadFailedShort => '加载失败';

  @override
  String pgRange(String from, String to, String total) {
    return '第 $from–$to 条，共 $total 条';
  }

  @override
  String pgRangeOnly(String from, String to) {
    return '第 $from–$to 条';
  }

  @override
  String pgPageOf(String n, String pages) {
    return '第 $n / $pages 页';
  }

  @override
  String pgPage(String n) {
    return '第 $n 页';
  }

  @override
  String get pgPrev => '上一页';

  @override
  String get pgNext => '下一页';

  @override
  String get pgGoTo => '跳转到指定页';

  @override
  String get pgFirst => '第一页';

  @override
  String get pgLast => '最后一页';

  @override
  String get pgGo => '前往';

  @override
  String pgPageHint(String pages) {
    return '页码 1–$pages';
  }

  @override
  String get pgPageHintOpen => '页码';

  @override
  String pgPagesTo(String pages) {
    return '页码只能是 1–$pages。';
  }

  @override
  String get pgNew => '有新记录';

  @override
  String get pgChanged => '列表有变动';

  @override
  String get pgRefresh => '刷新';

  @override
  String get pgKeepTyping => '再多输入几个字即可搜索。';

  @override
  String pgFirstMatches(int n) {
    return '仅显示前 $n 条结果，请缩小搜索范围。';
  }

  @override
  String pgMatches(String shown, num count) {
    return '$shown 条结果';
  }

  @override
  String get pgFilters => '筛选';

  @override
  String get pgAll => '全部';

  @override
  String get pgClear => '清除搜索';

  @override
  String get pgSearchFailed => '搜索未能完成';

  @override
  String get pgNoMatchesSub => '换个关键词试试，或清除搜索。';

  @override
  String pgFilterBy(String name) {
    return '按$name筛选';
  }

  @override
  String get finSearchLoans => '搜索借款人或账户';

  @override
  String get finNoLoans => '这里没有贷款';

  @override
  String get noPeople => '还没有同事';

  @override
  String recordsShown(String shown, num count) {
    return '$shown 条记录';
  }

  @override
  String finCardOf(int i, int n) {
    return '第 $i 张，共 $n 张';
  }

  @override
  String finVaultCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n 个金库',
    );
    return '$_temp0';
  }

  @override
  String get pmLogTime => '记录工时';

  @override
  String get pmHoursLabel => '小时';

  @override
  String get pmMinutesLabel => '分钟';

  @override
  String get pmYesterday => '昨天';

  @override
  String get pmOtherDay => '其他日期';

  @override
  String get pmWorkedOn => '你做了什么（选填）';

  @override
  String pmLogButton(String time) {
    return '记录 $time';
  }

  @override
  String pmRoundedTo(int n) {
    return '工时按 $n 分钟取整。';
  }

  @override
  String get pmTimeLogged => '已记录工时';

  @override
  String pmOfEstimate(String used, String estimate) {
    return '$used / 预计 $estimate';
  }

  @override
  String get pmAttachments => '附件';

  @override
  String get pmNoFiles => '还没有文件';

  @override
  String get pmRemoveFile => '移除';

  @override
  String get pmTasks => '任务';

  @override
  String get pmMilestones => '里程碑';

  @override
  String pmTasksDone(int done, int total) {
    return '已完成 $done/$total 个任务';
  }

  @override
  String pmCountDone(int done, int total) {
    return '已完成 $done/$total';
  }

  @override
  String get pmDue => '截止';

  @override
  String pmDaysLate(int n) {
    return '已逾期 $n 天';
  }

  @override
  String get pmBudget => '预算';

  @override
  String get pmNextMilestone => '下一个里程碑';

  @override
  String get pmLedBy => '负责人';

  @override
  String get pmOpenBoard => '打开看板';

  @override
  String get pmOpenSeg => '未完成';

  @override
  String pmShowMore(int n) {
    return '再显示 $n 个';
  }

  @override
  String get pmNoTasks => '这里没有任务';

  @override
  String get pmPlanning => '规划中';

  @override
  String get pmActive => '进行中';

  @override
  String get pmOnHold => '已暂停';

  @override
  String get pmCompleted => '已完成';

  @override
  String get pmCancelled => '已取消';

  @override
  String pmEstimated(String hours) {
    return '预计 $hours';
  }

  @override
  String pmMin(int n) {
    return '$n 分钟';
  }

  @override
  String pmHr(int n) {
    return '$n 小时';
  }

  @override
  String pmHrMin(int h, int m) {
    return '$h 小时 $m 分钟';
  }

  @override
  String get searchHome => '搜索';

  @override
  String get searchHomeHint => '搜索这个工作区';

  @override
  String get searchHomeSub => '输入名称、编号或关键词，在你的表格里查找。';

  @override
  String get searchRecent => '最近搜索';

  @override
  String searchSeeAllIn(String name) {
    return '查看“$name”中的全部结果';
  }

  @override
  String get searchSomeFailed => '有些内容没能搜索到，点一下重试。';

  @override
  String get searchNowhere => '这里还没有可以搜索的内容';

  @override
  String get aiReasoning => '推理';

  @override
  String get aiDeepDive => '分析模式';

  @override
  String get aiGenius => '天才模式';

  @override
  String get aiGeniusNotice => '你正在使用 Elven AI 天才模式，Token 消耗量将高出 4 到 12 倍。';

  @override
  String get needsNone => '没有待你处理的事';

  @override
  String get needsNoneSub => '有申请和审批时会出现在这里。';

  @override
  String get inboxShowAll => '展开';

  @override
  String get inboxHide => '收起';

  @override
  String inboxAndMore(String names, int count) {
    return '$names，还有 $count 个';
  }

  @override
  String get loading => '正在加载';

  @override
  String get inboxWaiting => '等你处理';

  @override
  String get inboxOverdue => '已逾期';

  @override
  String get inboxDueToday => '今天到期';

  @override
  String get inboxForYou => '给你的消息';

  @override
  String inboxLeaveFold(int count) {
    return '$count 个休假申请';
  }

  @override
  String inboxRemoteFold(int count) {
    return '$count 个远程办公申请';
  }

  @override
  String inboxApprovalFold(int count) {
    return '$count 笔贷款待审批';
  }

  @override
  String inboxTasksFold(int count, String project) {
    return '$count 个任务 · $project';
  }

  @override
  String inboxLoansLateFold(int count) {
    return '$count 笔还款逾期';
  }

  @override
  String inboxLoansDueFold(int count) {
    return '$count 笔还款今天到期';
  }

  @override
  String inboxAgo(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n 天前',
      one: '昨天',
      zero: '今天',
    );
    return '$_temp0';
  }

  @override
  String inboxOldest(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '最早 $n 天前',
      one: '最早昨天',
    );
    return '$_temp0';
  }

  @override
  String inboxUpToLate(int n) {
    return '最长 $n 天';
  }

  @override
  String get aiHello => '你想了解什么？';

  @override
  String get aiHistory => '历史对话';

  @override
  String get aiLatest => '回到最新';

  @override
  String get aiReasoningSub => '一步步想清楚再回答';

  @override
  String get aiDeepDiveSub => '深入分析你的数据';

  @override
  String get aiStyle => '回答方式';

  @override
  String get aiStandard => '标准';

  @override
  String get aiStandardSub => '日常问题，快速回答';

  @override
  String get aiGeniusShort => '天才模式';

  @override
  String get aboutMobile => '移动版';

  @override
  String get aboutBlurb => 'ElvenDB 桌面版的随身搭档。随时查资料，处理等着你的事，走到哪儿记到哪儿。';

  @override
  String get aboutInstalled => '已安装';

  @override
  String aboutWorksWith(String release) {
    return '搭配桌面版 $release';
  }

  @override
  String get aboutConnection => '连接';

  @override
  String get aboutSignedInAs => '当前账号';

  @override
  String get aboutCopyVersion => '复制版本号';

  @override
  String aboutPackages(int n) {
    return '$n 个软件包';
  }

  @override
  String get aboutSearchPackages => '搜索软件包';

  @override
  String aboutCopyright(String start, String end) {
    return 'Copyright © $start - $end 宁波楷特列科技有限责任公司';
  }

  @override
  String get aboutRights => '保留所有权利';

  @override
  String get filterTitle => '筛选';

  @override
  String get filterSub => '只显示同时满足所有条件的记录。';

  @override
  String get filterEmpty => '还没有筛选条件';

  @override
  String get filterAdd => '添加条件';

  @override
  String get filterApply => '应用';

  @override
  String get filterClearAll => '全部清除';

  @override
  String get filterAnd => '且';

  @override
  String get filterWhere => '显示符合以下条件的记录';

  @override
  String get filterField => '按哪个字段筛选？';

  @override
  String get filterTypeValue => '输入内容';

  @override
  String get filterAddValue => '添加';

  @override
  String get filterAnyNote => '可以添加多个，符合其中一个即可。';

  @override
  String get filterNoneNote => '可以添加多个，全部排除。';

  @override
  String get filterChooseDate => '选择日期';

  @override
  String get filterChooseRecord => '选择记录';

  @override
  String get filterRemove => '移除条件';

  @override
  String get filterNoValue => '这个条件不需要再填内容。';

  @override
  String get filterOpIs => '是';

  @override
  String get filterOpIsNot => '不是';

  @override
  String get filterOpEquals => '等于';

  @override
  String get filterOpNotEquals => '不等于';

  @override
  String get filterOpContains => '包含';

  @override
  String get filterOpNotContains => '不包含';

  @override
  String get filterOpStarts => '开头是';

  @override
  String get filterOpEnds => '结尾是';

  @override
  String get filterOpGreater => '大于';

  @override
  String get filterOpGreaterEq => '不小于';

  @override
  String get filterOpLess => '小于';

  @override
  String get filterOpLessEq => '不大于';

  @override
  String get filterOpAfter => '晚于';

  @override
  String get filterOpOnAfter => '不早于';

  @override
  String get filterOpBefore => '早于';

  @override
  String get filterOpOnBefore => '不晚于';

  @override
  String get filterOpEmpty => '为空';

  @override
  String get filterOpNotEmpty => '不为空';

  @override
  String get sortLowHigh => '从低到高';

  @override
  String get sortHighLow => '从高到低';

  @override
  String get sortAZ => '升序';

  @override
  String get sortZA => '降序';

  @override
  String filterActive(int n) {
    return '筛选，$n 个条件';
  }

  @override
  String get filterStart => '或从一个字段开始';

  @override
  String get finPayingOut => '放款前';

  @override
  String get finOutVaultTodo => '选择从哪个金库放款';

  @override
  String get finOutVaultFirst => '请先选择金库';

  @override
  String finOutHolds(String amount) {
    return '余额 $amount';
  }

  @override
  String finOutHoldsShort(String amount) {
    return '余额 $amount，不足本金';
  }

  @override
  String get finOutToPay => '待收取';

  @override
  String get finOutToWaive => '待免除';

  @override
  String get finWaived => '已免除';

  @override
  String get finChooseVault => '选择金库';

  @override
  String get finChangeVault => '更换金库';

  @override
  String get finPayProcessing => '收取手续费';

  @override
  String get finPayInsurance => '收取保险费';

  @override
  String get finDisburse => '放款';

  @override
  String get finOutNeedsVault => '需要先由有权选择金库的人选好金库。';

  @override
  String get finOutNeedsFee => '需要由有权登记收款的人来收取这笔费用。';

  @override
  String get finOutNeedsDisburser => '已准备好，等待有放款权限的人放款。';

  @override
  String finChooseVaultSub(String amount) {
    return '放款 $amount';
  }

  @override
  String get finVaultShort => '余额不足';

  @override
  String get finVaultChosen => '已选择金库';

  @override
  String get finVaultMoved => '该贷款已有变动，金库没有更改。';

  @override
  String get finVaultDenied => '你无权为该贷款选择金库。';

  @override
  String get finVaultFailed => '金库没有保存成功，请重试。';

  @override
  String finFeeInto(String vault) {
    return '存入$vault';
  }

  @override
  String get finFeeDate => '收款日期';

  @override
  String get finWaiveFee => '免除这笔费用';

  @override
  String get finWaiveSub => '不收取这笔费用';

  @override
  String get finWaiveNote => '不会有款项存入金库';

  @override
  String get finFeeZero => '这笔费用为零，需要由有权免除费用的人来免除。';

  @override
  String get finFeeConfirmTitle => '确认登记这笔费用？';

  @override
  String get finWaiveConfirmTitle => '确认免除这笔费用？';

  @override
  String finFeeConfirmNote(String vault) {
    return '将存入$vault。在手机上无法撤销。';
  }

  @override
  String finWaiveConfirm(String name) {
    return '不向 $name 收取，这笔费用将记为已免除。';
  }

  @override
  String get finWaiveConfirmNote => '不会有款项存入金库。在手机上无法撤销。';

  @override
  String get finFeeRecord => '登记费用';

  @override
  String get finFeeRecorded => '费用已登记';

  @override
  String get finFeeWaived => '费用已免除';

  @override
  String get finAlreadyDone => '这一步已经完成，贷款信息已刷新。';

  @override
  String get finDisburseTitle => '发放贷款';

  @override
  String get finOutBalanceNow => '金库当前余额';

  @override
  String get finOutBalanceAfter => '放款后余额';

  @override
  String get finDisburseDate => '放款日期';

  @override
  String get finDisburseConfirmTitle => '确认发放这笔贷款？';

  @override
  String finDisburseConfirm(String name, String date) {
    return '$date 向 $name 放款。';
  }

  @override
  String finDisburseConfirmToday(String name, String date) {
    return '今天（$date）向 $name 放款。';
  }

  @override
  String finDisburseConfirmNote(String vault) {
    return '这笔钱将从$vault支出，并生成还款计划。在手机上无法撤销。';
  }

  @override
  String get finDisburseConfirmNoteBare => '这笔钱将从金库支出，并生成还款计划。在手机上无法撤销。';

  @override
  String get finDisbursedTitle => '已放款';

  @override
  String finDisbursedBody(String amount, String vault, String name) {
    return '$amount 已从$vault支出，发放给 $name。';
  }

  @override
  String finDisbursedBodyBare(String amount, String name) {
    return '$amount 已发放给 $name。';
  }

  @override
  String finDisbursedSchedule(int count) {
    return '还款计划共 $count 期。';
  }

  @override
  String get finDisbursedPlain => '还款计划已生成。';

  @override
  String get finOutNotApproved => '该贷款已不在待放款状态。';

  @override
  String get finOutProcessingUnpaid => '手续费还没有收取。';

  @override
  String get finOutInsuranceUnpaid => '保险费还没有收取。';

  @override
  String finOutVaultShort(String vault, String balance, String amount) {
    return '$vault余额 $balance，不足以放款 $amount。';
  }

  @override
  String get finOutVaultShortBare => '金库余额不足，无法放款。';

  @override
  String get finOutNoPrincipal => '该贷款没有可放款的本金。';

  @override
  String get finOutFuture => '日期不能晚于今天。';

  @override
  String get finFeeAlreadyPaid => '这笔费用已经收取。';

  @override
  String get finNoWaiver => '你无权免除费用。';

  @override
  String get finOutRefusedTitle => '服务器没有通过';

  @override
  String get finOutMoved => '在你打开之后已有人处理过它，因此没有提交。请重新查看。';

  @override
  String get finOutUnsent => '暂时无法核对该贷款，因此没有提交。请稍后再试。';

  @override
  String get finOutUnableTitle => '这一步无法在手机上完成';

  @override
  String get finOutUnable => '读不到该贷款账户的借款人，因此没有提交。请在桌面端操作。';

  @override
  String get finFeeUnknownTitle => '这笔费用可能没有登记成功';

  @override
  String get finFeeUnknown => '没有收到答复。重新读取后这笔费用仍显示未收取，但也可能稍后才生效。重试前请先核对该贷款。';

  @override
  String get finDisburseUnknownTitle => '放款可能没有成功';

  @override
  String get finDisburseUnknown =>
      '没有收到答复。重新读取后该贷款仍显示未放款，但也可能稍后才生效。重试前请先核对该贷款和金库。';

  @override
  String get finCodeBadRequest => '服务器无法识别这次请求，请更新应用后再试。';

  @override
  String get finCodeBadAmount => '服务器不接受这个金额。';

  @override
  String get finCodeNotWaivable => '这笔费用不能免除。';

  @override
  String get finCodeNoVault => '该贷款还没有金库，请先选择。';

  @override
  String get finCodeAlreadyDisbursed => '该贷款已经放款。';

  @override
  String get finCodeWrongLoan => '这一期不属于该贷款，请重新查看。';

  @override
  String get finCodeInstallmentPaid => '这一期已经还清。';

  @override
  String finCodeOverpayment(String owed) {
    return '超过了应还金额 $owed。';
  }

  @override
  String get finCodeOverpaymentBare => '超过了应还金额。';

  @override
  String get finCodeRequestReused => '服务器已收到过内容不同的同一请求。请重新打开该贷款再操作。';

  @override
  String get finCodeNotAllowed => '你的角色无权进行此操作。';

  @override
  String get finCodeWrongWorkspace => '该贷款属于其他工作区。';

  @override
  String get finCodeAlreadyRecorded => '刚刚已有人登记过了。';

  @override
  String get finCodeFailed => '服务器出了问题。';

  @override
  String get finOutVaultNone => '尚未选择';

  @override
  String get finWaiveOnly => '金额为零的费用只能免除';

  @override
  String get finOutNeedsWaiver => '金额为零的费用需要由有权免除费用的人来免除。';

  @override
  String get finNewLoan => '新建贷款';

  @override
  String get finEditLoan => '编辑贷款';

  @override
  String get finDrafts => '草稿';

  @override
  String get finNoDrafts => '没有草稿';

  @override
  String get finDraftsToFinish => '待完成的草稿';

  @override
  String get finBorrower => '借款人';

  @override
  String get finChooseBorrower => '选择借款人';

  @override
  String get finBorrowerHint => '这笔贷款贷给谁？';

  @override
  String get finGuarantor => '担保人';

  @override
  String get finPeople => '相关人员';

  @override
  String get finSearchAccounts => '搜索姓名或账户';

  @override
  String get finSearchPeople => '按姓名搜索';

  @override
  String get finUnitWeeks => '周';

  @override
  String get finUnitMonths => '月';

  @override
  String get finUnitQuarters => '季度';

  @override
  String get finUnitYears => '年';

  @override
  String get finEveryWeek => '每周';

  @override
  String get finEveryMonth => '每月';

  @override
  String get finEveryQuarter => '每季';

  @override
  String get finEveryYear => '每年';

  @override
  String get finCompoundInterest => '复利计息';

  @override
  String get finCompoundSub => '利息计入下期本金';

  @override
  String get finFormHint => '填写本金、利率和期限后，这里会算出应还总额。';

  @override
  String get finEachInstallment => '每期还款';

  @override
  String get finAdjusted => '已调整';

  @override
  String get finAdjustInstallment => '调整每期金额';

  @override
  String finUseCalculated(String amount) {
    return '恢复为 $amount';
  }

  @override
  String finAdjustNote(String amount) {
    return '按公式计算为 $amount。修改本金、利率、期限或期数后，会恢复为计算值。';
  }

  @override
  String get finAdjustSet => '确定';

  @override
  String get finAdjustUnder => '这样应还总额低于本金，利息按零计算。';

  @override
  String finAdjustCount(int n) {
    return '共 $n 期';
  }

  @override
  String get finCountNotPositive => '期数必须大于零。';

  @override
  String finCountTooLong(String gap, String term) {
    return '还款间隔为 $gap，已超过 $term的贷款期限。';
  }

  @override
  String finCountTooMany(int most, String term, String every) {
    return '$term的期限，按$every还款最多可分 $most 期。';
  }

  @override
  String get finNeedBorrower => '请选择借款人。';

  @override
  String get finNeedGuarantor => '请选择担保人。';

  @override
  String get finNeedOfficer => '请选择信贷员。';

  @override
  String get finNeedPrincipal => '请填写贷款本金。';

  @override
  String get finNeedRate => '请填写年利率。';

  @override
  String get finNeedTerm => '请填写贷款期限。';

  @override
  String get finNeedInstallments => '请填写期数。';

  @override
  String get finNeedMoreThanZero => '必须大于零。';

  @override
  String get finSaveDraft => '保存草稿';

  @override
  String get finSubmit => '提交审批';

  @override
  String get finDraftSaved => '草稿已保存';

  @override
  String get finSubmitted => '已提交审批';

  @override
  String get finFormMoved => '这笔贷款的状态已变化，不能再在这里修改。';

  @override
  String get finFormDenied => '你无权修改这笔贷款。';

  @override
  String get finFormRefused => '服务器没有接受这笔贷款，请检查你填写的内容后重试。';

  @override
  String get finFormUnsent => '没有发送任何内容，请稍后重试。';

  @override
  String get finSaveUnknownTitle => '这笔贷款可能没有保存成功';

  @override
  String get finSaveUnknown => '没有收到服务器的答复，无法确定是否已保存。请先到贷款列表里找一找，再决定是否重试。';

  @override
  String get finEditUnknown => '没有收到服务器的答复，无法确定修改是否已保存。请先查看这笔贷款，再决定是否重试。';

  @override
  String get finOpenLoans => '查看贷款列表';

  @override
  String get finBackToForm => '返回表单';

  @override
  String get finSubmitTitle => '提交审批？';

  @override
  String get finSubmitNote => '提交后，将等待有权限的人审批。';

  @override
  String get finSubmitMoved => '这笔贷款已不是草稿。';

  @override
  String get finSubmitMissing => '这笔贷款还没填完，请点“编辑”补全缺少的内容。';

  @override
  String get finSubmitFailed => '未能提交审批，请先查看这笔贷款再重试。';

  @override
  String get finFormMore => '其他必填项';

  @override
  String finFormDesktop(String name) {
    return '“$name”只能在桌面端填写，所以这笔贷款需要在桌面端添加。';
  }

  @override
  String get finMore => '更多';

  @override
  String get finTerminate => '终止贷款';

  @override
  String get finTerminateSub => '在账目中结束这笔贷款';

  @override
  String get finTerminateTitle => '终止这笔贷款？';

  @override
  String get finTerminateEnds => '贷款将永久关闭，无法撤销。';

  @override
  String get finTerminateKeeps => '已发放和已收回的款项保持不变，不会退款。';

  @override
  String get finTerminateFinal => '未还的分期保留记录，不再计为逾期。';

  @override
  String get finTerminateDo => '终止';

  @override
  String get finTerminatedTitle => '贷款已终止';

  @override
  String get finTerminatedNote => '它不会再出现在贷款列表和搜索结果中。在你离开之前，这一页仍可查看。';

  @override
  String get finTerminateAlreadyTitle => '已被终止';

  @override
  String get finTerminateAlready => '这笔贷款已被其他人终止，没有做任何更改。';

  @override
  String get finTerminateMoved => '这笔贷款已被拒绝或归档，无需终止。';

  @override
  String get finTerminateDeniedTitle => '未终止';

  @override
  String get finTerminateDenied => '你的角色无权终止贷款。';

  @override
  String get finTerminateUnsent => '暂时无法核对这笔贷款，因此没有提交。请稍后重试。';

  @override
  String get finTerminateRefusedTitle => '服务器没有终止这笔贷款';

  @override
  String get finTerminateRefused => '贷款保持原状。你的角色可能无权修改它。';

  @override
  String get finTerminateUnknownTitle => '无法确定是否已终止';

  @override
  String get finTerminateUnknown => '服务器没有回应，重新读取后贷款也没有显示为已终止。请先查看贷款，再决定是否重试。';

  @override
  String get finNewBorrower => '新建借款人';

  @override
  String get finNewBorrowerSub => '个人或公司';

  @override
  String get finNewPerson => '新建人员';

  @override
  String get finNewPersonSub => '添加不在列表中的人';

  @override
  String get finKindPerson => '个人';

  @override
  String get finKindCompany => '公司';

  @override
  String get finNamelessPerson => '新借款人';

  @override
  String get finNamelessCompany => '新公司';

  @override
  String get finPhoto => '照片';

  @override
  String get finAddPhoto => '添加照片';

  @override
  String get finChangePhoto => '更换照片';

  @override
  String get finAddPhotoHint => '点按添加照片';

  @override
  String get finChangePhotoHint => '点按更换照片';

  @override
  String get finRemovePhoto => '移除照片';

  @override
  String get finFirstName => '名';

  @override
  String get finLastName => '姓';

  @override
  String get finMobile => '手机号';

  @override
  String get finGender => '性别';

  @override
  String get finBirthDate => '出生日期';

  @override
  String get finIdType => '证件类型';

  @override
  String get finIdNumber => '证件号码';

  @override
  String get finAddress => '地址';

  @override
  String get finCountry => '国家或地区';

  @override
  String get finCompanyName => '公司名称';

  @override
  String get finOwner => '负责人';

  @override
  String get finMoreDetails => '更多信息';

  @override
  String get finAccountName => '账户名称';

  @override
  String get finAccountType => '账户类型';

  @override
  String get finCurrency => '币种';

  @override
  String get finAccountNote => '贷款会发放到这个账户。保存时会自动生成账号。';

  @override
  String get finAddBorrower => '添加借款人';

  @override
  String get finAddPerson => '添加人员';

  @override
  String get finSaveAccount => '保存账户';

  @override
  String get finBorrowerAdded => '已添加借款人';

  @override
  String get finPersonAdded => '已添加人员';

  @override
  String get finBorrowerRefused => '服务器没有接受这些信息，请检查你填写的内容后重试。';

  @override
  String get finBorrowerUnknownTitle => '可能没有保存成功';

  @override
  String finBorrowerUnknown(String name) {
    return '服务器没有回应，目前也查不到$name。你可以放心再保存一次，不会重复添加。';
  }

  @override
  String finHolderSaved(String name) {
    return '$name已保存，但账户还没有保存。请检查下方的账户信息后再保存一次，$name不会被重复添加。';
  }

  @override
  String get finAccountRefused => '服务器没有接受这个账户。';

  @override
  String get finAccountUnknown => '服务器没有回应，账户是否已保存还不确定。你可以放心再保存一次。';

  @override
  String get finAccountUnsent => '暂时无法生成账号，请稍后重试。';

  @override
  String get finLeaveNoAccountTitle => '不保存账户就离开？';

  @override
  String finLeaveNoAccount(String name) {
    return '$name已保存，但还没有账户，暂时无法向其放款。之后可以在桌面端为其添加账户。';
  }

  @override
  String get finLeaveAnyway => '离开';

  @override
  String finBorrowerDesktop(String name) {
    return '“$name”只能在桌面端填写，所以这位借款人需要在桌面端添加。';
  }

  @override
  String get finNeedName => '请填写姓名';

  @override
  String get finNeedCompanyName => '请填写公司名称';

  @override
  String get finBadEmail => '邮箱地址格式不正确';

  @override
  String get finBadDay => '请填写完整的日期';

  @override
  String get finCodeLoanClosed => '这笔贷款已关闭，不能再付款。';

  @override
  String get finTerminateWhy => '原因（选填）';

  @override
  String get finSearchBorrower => '姓名、手机号或账号';

  @override
  String get finHoldersAll => '全部';

  @override
  String get finHoldersPeople => '个人';

  @override
  String get finHoldersCompanies => '公司';

  @override
  String get finNoAccountYet => '尚无账户';

  @override
  String finAccountsCount(int n) {
    return '$n 个账户';
  }

  @override
  String finLoansCount(int n) {
    return '$n 笔贷款';
  }

  @override
  String get finOpenAccount => '开户';

  @override
  String finNewAccountFor(String name) {
    return '为$name新开账户';
  }

  @override
  String finOwnerIs(String name) {
    return '负责人 $name';
  }

  @override
  String get finNobodyFound => '没有找到借款人';

  @override
  String get finNobodyFoundSub => '换个姓名、手机号或账号试试。';

  @override
  String get finNobodyFoundAdd => '换个姓名、手机号或账号试试，或者新建借款人。';

  @override
  String get finNewAccount => '新开账户';

  @override
  String get finAccountOpened => '已开户';

  @override
  String get sxHint => '搜索姓名、号码或任何内容';

  @override
  String get sxBorrower => '借款人';

  @override
  String get sxLoan => '贷款';

  @override
  String get sxEmployee => '员工';

  @override
  String get sxTask => '任务';

  @override
  String get sxProject => '项目';

  @override
  String get sxFile => '文件';

  @override
  String get sxRecord => '记录';

  @override
  String get sxAction => '操作';

  @override
  String get sxGoTo => '前往';

  @override
  String get sxAll => '全部';

  @override
  String get sxTasks => '任务';

  @override
  String get sxActions => '操作';

  @override
  String get sxRecent => '最近';

  @override
  String get sxTry => '试试';

  @override
  String get sxDo => '快捷操作';

  @override
  String get sxBest => '最佳匹配';

  @override
  String get sxMore => '更多结果';

  @override
  String get sxClearAll => '全部清除';

  @override
  String sxRemove(String name) {
    return '移除$name';
  }

  @override
  String get sxTryDueToday => '今天到期的贷款';

  @override
  String get sxTryOverdue => '逾期贷款';

  @override
  String get sxTryApprovals => '等我审批';

  @override
  String get sxTryOnLeave => '今天谁请假';

  @override
  String get sxTryMyWeek => '本周到期的我的任务';

  @override
  String get sxUpload => '上传文件';

  @override
  String get sxAskAi => '问 ElvenAI';

  @override
  String sxLateDays(int n) {
    return '逾期 ≥ $n 天';
  }

  @override
  String get sxDueTomorrow => '明天到期';

  @override
  String get sxDueThisWeek => '本周到期';

  @override
  String get sxDueNextWeek => '下周到期';

  @override
  String sxAmount(String amount) {
    return '金额 $amount';
  }

  @override
  String get sxOnLeave => '今天请假';

  @override
  String get sxMyTasks => '我的任务';

  @override
  String sxAccounts(int n) {
    return '$n 个账户';
  }

  @override
  String sxOwed(String amount) {
    return '欠 $amount';
  }

  @override
  String sxDaysLate(int n) {
    return '逾期 $n 天';
  }

  @override
  String get sxOwes => '欠款';

  @override
  String get sxStatus => '状态';

  @override
  String get sxPost => '职位';

  @override
  String get sxCall => '拨打';

  @override
  String get sxMessage => '短信';

  @override
  String get sxWhyAccount => '账户';

  @override
  String sxWhy(String label, String value) {
    return '$label：$value';
  }

  @override
  String sxAskAiAbout(String query) {
    return '问 ElvenAI：“$query”';
  }

  @override
  String get sxAskAiSub => '把这次搜索交给助手';

  @override
  String sxNothing(String query) {
    return '没有找到“$query”';
  }

  @override
  String get sxNothingSub => '试试姓名、手机号或账号，或者“逾期”“今天到期”这样的词。';

  @override
  String get sxNothingFiltered => '没有符合这些条件的结果';

  @override
  String get sxNothingFilteredSub => '移除一个条件，扩大搜索范围。';

  @override
  String get sxShowMore => '显示更多';

  @override
  String get sxNoOpenLoans => '没有未结清的贷款';

  @override
  String get sxChooseLoan => '要记录哪笔贷款的还款？';

  @override
  String get sxGone => '已经无法打开。';

  @override
  String get sxNoCall => '这部手机无法在这里完成该操作。';

  @override
  String get sxIdleSub => '人员、贷款、任务、文件和记录，一处搜索。也可以输入“逾期”“今天到期”这样的词。';

  @override
  String get sxOpenLoans => '未结清贷款';
}
