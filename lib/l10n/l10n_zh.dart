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
  String get admin => '管理员';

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
  String get newThing => '新建';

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
  String appsInstalledCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已安装 $count 个应用',
      zero: '未安装应用',
    );
    return '$_temp0';
  }

  @override
  String get member => '成员';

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
  String isOverdue(String task) {
    return '$task 已逾期';
  }

  @override
  String isDueToday(String task) {
    return '$task 今天到期';
  }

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
}
