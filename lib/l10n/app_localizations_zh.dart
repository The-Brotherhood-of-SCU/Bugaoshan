// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get bugaoshan => '不高山上';

  @override
  String get selfLanguage => '中文';

  @override
  String get wizardWelcomeTitle => '欢迎使用不高山上';

  @override
  String get wizardWelcomeDesc => '你的校园生活助手，一站式查看课表、成绩与校园服务';

  @override
  String get resetWizardTitle => '重置引导状态';

  @override
  String get resetWizardSubtitle => '重置后将进入Wizard页面';

  @override
  String get wizardLoginTitle => '登录与导入课表';

  @override
  String get wizardLoginStep1 => '完成统一身份认证登录';

  @override
  String get wizardLoginStep2 => '从教务系统导入课表';

  @override
  String get wizardLoginDone => '已登录';

  @override
  String get wizardLoginButton => '去登录';

  @override
  String get wizardImportButton => '导入课表';

  @override
  String get wizardHasSchedule => '已有课表';

  @override
  String get wizardImportHint => '登录后可自动获取课表';

  @override
  String get wizardStudentTypeTitle => '选择你的身份';

  @override
  String get wizardStudentTypeDesc => '决定课表导入方式与校园页展示的功能，之后可在设置中更改';

  @override
  String get studentTypeSetting => '学生类型';

  @override
  String get studentTypeUndergraduate => '本科生';

  @override
  String get studentTypeGraduate => '研究生';

  @override
  String get studentTypeUndergraduateDesc => '展示本科教务功能：成绩统计、考试安排、教室查询、培养方案等';

  @override
  String get studentTypeGraduateDesc => '展示研究生功能：研究生成绩、培养进度、课表导入等';

  @override
  String get studentTypeHint => '切换后课表导入入口与校园页功能会随之调整，已保存的课表和自定义配置不受影响，可随时再切换。';

  @override
  String get wizardFeatureTitle => '探索更多功能';

  @override
  String get wizardFeatureCourse => '课表管理';

  @override
  String get wizardFeatureCourseDesc => '查看每周课程安排与多课表管理，支持从教务系统一键导入、分享与导出为日历文件';

  @override
  String get wizardFeatureCampus => '校园服务';

  @override
  String get wizardFeatureCampusDesc =>
      '查询空闲教室与学业成绩，参与第二课堂活动，查询电费与空调余额，管理校园网设备';

  @override
  String get wizardFeatureProfile => '个人中心';

  @override
  String get wizardFeatureProfileDesc => '使用统一身份认证登录并绑定第二课堂，自定义主题颜色、深色模式与语言偏好';

  @override
  String get wizardFeatureWidget => '桌面小组件';

  @override
  String get wizardFeatureWidgetDesc => '将课表小组件添加到桌面，无需打开应用即可随时查看今日课程安排';

  @override
  String get widgetShowTomorrowAfterEnd => '当天课程结束后显示第二天课程';

  @override
  String get widgetAppearanceTitle => '小组件外观';

  @override
  String get widgetAppearanceDescription => '统一调整本设备上的所有不高山课表小组件。';

  @override
  String get widgetColorStyle => '配色';

  @override
  String get widgetColorful => '课程色彩';

  @override
  String get widgetMonochrome => '单色';

  @override
  String get widgetDensity => '信息密度';

  @override
  String get widgetDensityStandard => '标准';

  @override
  String get widgetDensityCompact => '紧凑';

  @override
  String get widgetSystemAppearanceHint =>
      '在 iOS 26 及更高版本中，主屏幕的透明与着色外观会自动使用系统玻璃或着色效果。';

  @override
  String get onboardingSkip => '跳过';

  @override
  String get onboardingNext => '下一步';

  @override
  String get onboardingStart => '立即体验';

  @override
  String get course => '课程';

  @override
  String get profile => '我的';

  @override
  String get campus => '校园';

  @override
  String get classroomQuery => '教室查询';

  @override
  String get classroomQueryDesc => '查询教室空闲、借用和上课信息';

  @override
  String get classroomSearchHint => '搜索教室，如 一教A101 或 A101';

  @override
  String get classroomSearchGroupFailed => '该楼栋加载失败，点此重试';

  @override
  String classroomSearchGroupCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String countString = countNumberFormat.format(count);

    return '命中 $countString 间';
  }

  @override
  String get utilitiesSection => '实用功能';

  @override
  String get academicSection => '学业';

  @override
  String get moreFeaturesTitle => '更多功能';

  @override
  String get moreFeaturesDesc => '更多功能请创建 Issue 交流';

  @override
  String get selectCampus => '选择校区';

  @override
  String get selectBuilding => '选择楼栋';

  @override
  String get seats => '座';

  @override
  String get free => '空闲';

  @override
  String get currentlyFree => '当前空闲';

  @override
  String get inClass => '上课中';

  @override
  String get borrowed => '已借用';

  @override
  String get classroomPeriodExam => '考试中';

  @override
  String get classroomPeriodExperiment => '实验中';

  @override
  String classroomTeachingWeek(int week) {
    return '第 $week 周';
  }

  @override
  String classroomQueryDate(String date) {
    return '查询日期: $date';
  }

  @override
  String get classroomCanBorrow => '可借用';

  @override
  String get classroomRemark => '备注';

  @override
  String get period => '节次';

  @override
  String periodN(int n) {
    return '第 $n 节';
  }

  @override
  String get periodStart => '起始';

  @override
  String get periodEnd => '结束';

  @override
  String get periodUnlimited => '不限';

  @override
  String get clear => '清除';

  @override
  String get loading => '加载中...';

  @override
  String get loadFailed => '加载失败';

  @override
  String get retry => '重试';

  @override
  String get campusNetworkRequired => '该功能仅限校园网访问，请连接校园网或使用学校 VPN 后重试';

  @override
  String get campusNetworkRequiredAtNight =>
      '该时段（23:00-次日6:00）仅限校园网访问，请连接校园网或使用学校 VPN 后重试';

  @override
  String get softwareSetting => '软件设置';

  @override
  String get followSystem => '跟随系统';

  @override
  String get modifyLanguage => '语言';

  @override
  String get current => '当前';

  @override
  String get animationDuration => '动画时长';

  @override
  String get confirm => '确认';

  @override
  String get today => '今天';

  @override
  String currentAnimationDuration(Object value) {
    return '当前动画时长: $value ms';
  }

  @override
  String get animationDurationHint => '提示：调整滑块查看动画效果，点击确认后才会保存设置';

  @override
  String get enableDockSwitchAnimation => 'Dock 栏切换动画';

  @override
  String get enableDockSwitchAnimationHint => '点击 Dock 栏切换功能时启用滑动与淡入淡出动画';

  @override
  String get themeColor => '主题颜色';

  @override
  String get confirmButton => '确认';

  @override
  String get customizedColorHint => '自定义颜色由颜色种子生成';

  @override
  String get tips => '提示';

  @override
  String get resetToDefault => '重置为默认';

  @override
  String get themeColorModeSystem => '跟随系统';

  @override
  String get themeColorModeBackgroundImage => '背景图';

  @override
  String get themeColorModeCustom => '自定义';

  @override
  String get themeColorModeBackgroundImageNotSet => '请先设置背景图片';

  @override
  String get darkMode => '深色模式';

  @override
  String get themeModeLight => '浅色';

  @override
  String get themeModeDark => '深色';

  @override
  String get about => '关于';

  @override
  String get developmentTeam => '开发团队';

  @override
  String get appName => '应用名称';

  @override
  String get version => '版本';

  @override
  String get gitTag => 'Git 标签';

  @override
  String get appDescription => '探索一切，尽在不高山上';

  @override
  String get projectRepository => '项目仓库';

  @override
  String get checkForUpdates => '检查更新';

  @override
  String get newVersionAvailable => '发现新版本';

  @override
  String get newTestVersionAvailable => '发现新测试版';

  @override
  String get anotherVersionDownloading => '另一版本正在下载…';

  @override
  String stableVersion(String version) {
    return '正式版：$version';
  }

  @override
  String previewVersion(String version) {
    return '预览版：$version';
  }

  @override
  String get noUpdateAvailable => '已是最新版本';

  @override
  String get startUpdate => '开始更新';

  @override
  String get startUpdatePreview => '更新到预览版';

  @override
  String get updateToLatest => '升级到最新版本';

  @override
  String get updateToStable => '更新到最新稳定版';

  @override
  String get updateToPreview => '更新到最新版（包括预览版）';

  @override
  String get usePreviewUpdateSource => '软件更新使用预览版源';

  @override
  String get usePreviewUpdateSourceHint => '仅影响首页和关于页面的自动检查；开发者页面始终同时检查两个渠道。';

  @override
  String get networkProxy => '网络加速';

  @override
  String get ghProxyMirror => 'GitHub 加速';

  @override
  String get ghProxyMirrorHint =>
      '通过 gh-proxy 镜像下载 GitHub 资源（软件更新、校历），失败时自动回退直连。';

  @override
  String get forceCaptchaForDownload => '强制下载验证码';

  @override
  String get forceCaptchaForDownloadHint => '开启后点击附件下载将直接弹出验证码弹窗，用于测试验证码流程。';

  @override
  String get captchaDialogTitle => '请输入验证码';

  @override
  String get captchaCancelled => '验证码已取消';

  @override
  String get downloading => '正在下载';

  @override
  String get updateFailed => '更新失败';

  @override
  String notificationDownloading(int percent) {
    return '正在下载... $percent%';
  }

  @override
  String notificationUpdateFailed(String error) {
    return '更新失败:$error';
  }

  @override
  String get preReleaseWarning => '这是预发布版本，使用时请注意。';

  @override
  String get releaseNotes => '更新日志';

  @override
  String get neverMind => '算了吧';

  @override
  String get clearAllData => '清除所有数据';

  @override
  String get confirmMessage => '真的要这样做吗？';

  @override
  String get environmentInfo => '环境信息';

  @override
  String get devPage => '开发者页面';

  @override
  String get viewAppLog => '查看运行日志';

  @override
  String get logEmpty => '暂无运行日志。';

  @override
  String logLastEntry(String time, String level, String tag) {
    return '$level · $tag · $time';
  }

  @override
  String get scheduleSetting => '课表设置';

  @override
  String get scheduleManagement => '课表管理';

  @override
  String get noSchedule => '暂无课表';

  @override
  String get noScheduleHint => '导入或新建一个课表开始使用';

  @override
  String get addSchedule => '新建课表';

  @override
  String get addCourse => '添加课程';

  @override
  String get editCourse => '编辑课程';

  @override
  String get deleteCourse => '删除课程';

  @override
  String get deleteCourseConfirm => '确定要删除这门课程吗？';

  @override
  String get courseName => '课程名称';

  @override
  String get teacher => '教师';

  @override
  String courseTeacher(String teacher) {
    return '授课教师：$teacher';
  }

  @override
  String get location => '教室';

  @override
  String get courseColor => '课程颜色';

  @override
  String get week => '周';

  @override
  String get startWeek => '开始周';

  @override
  String get endWeek => '结束周';

  @override
  String get dayOfWeek => '星期';

  @override
  String get startSection => '开始节次';

  @override
  String get endSection => '结束节次';

  @override
  String get monday => '周一';

  @override
  String get tuesday => '周二';

  @override
  String get wednesday => '周三';

  @override
  String get thursday => '周四';

  @override
  String get friday => '周五';

  @override
  String get saturday => '周六';

  @override
  String get sunday => '周日';

  @override
  String currentWeek(Object week) {
    return '第 $week 周';
  }

  @override
  String get notStarted => '未开学';

  @override
  String get thisWeek => '本周';

  @override
  String weekRange(int start, int end) {
    return '$start-$end 周';
  }

  @override
  String get weekType => '周次类型';

  @override
  String get everyWeek => '每周';

  @override
  String get oddWeek => '单周';

  @override
  String get evenWeek => '双周';

  @override
  String get customWeeksHint => '自定义周次';

  @override
  String get selectAtLeastOneWeek => '请至少选择一个上课周次';

  @override
  String get activeWeeks => '上课周次';

  @override
  String weekSegments(String segments) {
    return '$segments 周';
  }

  @override
  String get section => '节';

  @override
  String sectionRange(int start, int end) {
    return '第$start-$end节';
  }

  @override
  String get sectionCount => '每天节数';

  @override
  String get timeSlot => '时间段';

  @override
  String get startTime => '开始时间';

  @override
  String get endTime => '结束时间';

  @override
  String get semesterConfig => '学期配置';

  @override
  String get semesterName => '学期名称';

  @override
  String get semesterStartDate => '学期开始日期';

  @override
  String get setCurrentWeek => '设置当前周数';

  @override
  String get setCurrentWeekHint => '将根据当前周数自动推算学期开始日期';

  @override
  String get autoFetchCurrentWeek => '自动获取当前周数';

  @override
  String get autoFetchCurrentWeekHint => '从教务系统获取当前教学周';

  @override
  String get autoFetchCurrentWeekOnVacation => '假期中暂无教学周，未修改课表';

  @override
  String get loginRequired => '请先在「我的」页面完成统一身份认证登录';

  @override
  String get goToLogin => '前往登录';

  @override
  String get semesterEndDate => '学期结束日期';

  @override
  String get displaySetting => '显示设置';

  @override
  String get courseCardSection => '课程卡片';

  @override
  String get courseGridSection => '课表网格';

  @override
  String get courseStyleSetting => '课程表样式';

  @override
  String get otherSection => '其他';

  @override
  String get settingsGeneral => '通用';

  @override
  String get settingsStyle => '样式';

  @override
  String get setFont => '字体';

  @override
  String get useGoogleFonts => '使用 Google 字体';

  @override
  String get fontHint => '如需调整字号和字重，请在系统设置中修改';

  @override
  String get settingsDanger => '危险操作';

  @override
  String get colorOpacity => '颜色不透明度';

  @override
  String get fontSize => '字体大小';

  @override
  String get showCourseGrid => '显示课表网格';

  @override
  String get courseRowHeight => '课表网格高度';

  @override
  String get backgroundImage => '背景图片';

  @override
  String get setBackgroundImage => '设置背景图片';

  @override
  String get extractColorFromBackgroundImage => '从背景图取色';

  @override
  String get removeBackgroundImage => '移除背景图片';

  @override
  String get editBackgroundArea => '调整显示区域';

  @override
  String get cropEditorHint => '拖动调整位置，双指或滚轮缩放';

  @override
  String get backgroundImageOpacity => '背景图片不透明度';

  @override
  String get backgroundImageSetHint => '背景图片已设置，您可以前往「主题颜色」修改主题色';

  @override
  String get showTeacher => '显示教师';

  @override
  String get showLocation => '显示教室';

  @override
  String get showWeekend => '显示周末';

  @override
  String get showNonCurrentWeekCourses => '显示非本周课程';

  @override
  String get save => '保存';

  @override
  String get cancel => '取消';

  @override
  String get downloadInBackground => '后台下载';

  @override
  String get back => '上一步';

  @override
  String get next => '下一步';

  @override
  String get customColor => '自定义颜色';

  @override
  String get timeConflict => '时间冲突';

  @override
  String get timeConflictMessage => '所选时间段与已有课程冲突。';

  @override
  String get fieldRequired => '此字段不能为空';

  @override
  String get duplicateScheduleName => '课表名称已存在';

  @override
  String importNameConflictAction(Object name) {
    return '课表 \"$name\" 已存在，请选择操作：';
  }

  @override
  String get importNameConflictAddSuffix => '添加后缀导入';

  @override
  String get importNameConflictUpdate => '更新当前课表';

  @override
  String get importAllConflictAction => '部分课表名称与已有课表冲突，请选择操作方式：';

  @override
  String get importAllConflictAddSuffix => '全部添加后缀';

  @override
  String get importAllConflictUpdate => '全部更新';

  @override
  String get importSchedule => '导入课表';

  @override
  String get importFromShare => '从分享导入';

  @override
  String get importFromJwxt => '从教务系统抓包导入';

  @override
  String get importDataHint => '请在此处粘贴 JSON 数据...';

  @override
  String get importSuccess => '课表导入成功';

  @override
  String get importFailedTip => '导入失败，请检查数据格式或重新登录';

  @override
  String get importedScheduleDefaultName => '导入的课表';

  @override
  String get importNameSuffix => '(导入)';

  @override
  String get defaultScheduleName => '默认课表';

  @override
  String deleteScheduleConfirm(Object name) {
    return '确定要删除课表 \"$name\" 吗？';
  }

  @override
  String get exportSchedule => '导出课表';

  @override
  String get exportExamPlan => '导出考表';

  @override
  String get exportScheduleAsCopy => '复制到剪切板';

  @override
  String get exportScheduleAsImage => '导出为图片';

  @override
  String get generatingScheduleImage => '正在生成课表图片…';

  @override
  String get saveScheduleImageToGallery => '保存到系统相册';

  @override
  String get shareScheduleImage => '系统分享';

  @override
  String get exportScheduleAsImageFailed => '生成课表图片失败，请稍后再试';

  @override
  String get exportScheduleAsImageEmpty => '课表为空，无法导出图片';

  @override
  String get scheduleImageSavedToGallery => '已保存到系统相册';

  @override
  String get scheduleImageGalleryPermissionDenied => '未获得相册权限，无法保存';

  @override
  String get scheduleImageShareFailed => '分享失败，请稍后再试';

  @override
  String get exportScheduleAsIcs => '导出为日历文件';

  @override
  String get exportScheduleAsCopySuccess => '课表已复制到剪切板';

  @override
  String get exportExamPlanAsCopySuccess => '考表已复制到剪切板';

  @override
  String get exportScheduleAsCopyFailed => '复制失败，您可以稍后再试';

  @override
  String get exportScheduleAsIcsTo => '保存日历文件到...';

  @override
  String get exportScheduleAsIcsSuccess => '保存成功';

  @override
  String get exportScheduleAsIcsFailed => '保存失败';

  @override
  String get exportScheduleAsIcsCanceled => '取消保存';

  @override
  String get icsTeacherLabel => '教师';

  @override
  String get exportScheduleAddToCalendar => '一键导入到日历';

  @override
  String get exportScheduleAddToCalendarSuccess => '已导入到日历';

  @override
  String get exportScheduleAddToCalendarFailed => '导入失败';

  @override
  String get exportScheduleAddToCalendarEmpty => '课表为空，无法导入到日历';

  @override
  String get exportScheduleSelectCalendar => '选择目标日历';

  @override
  String get exportScheduleCalendarDefault => '默认日历';

  @override
  String get copySuffix => ' (副本)';

  @override
  String get notThisWeek => '[非本周]';

  @override
  String actualCurrentWeek(Object week) {
    return '本周第 $week 周';
  }

  @override
  String totalWeeksSubtitle(Object count) {
    return '共 $count 周';
  }

  @override
  String get crossPeriodError => '跨时间段错误';

  @override
  String get crossPeriodErrorMessage => '一门课程不能跨越上午、下午或晚上。';

  @override
  String totalWeeks(Object value) {
    return '总周数: $value';
  }

  @override
  String get morning => '上午';

  @override
  String get afternoon => '下午';

  @override
  String get evening => '晚上';

  @override
  String get courseDuration => '单节课程时长 (分钟)';

  @override
  String get breakDuration => '课间休息时长 (分钟)';

  @override
  String get autoSyncTime => '自动推算后续时间';

  @override
  String get scuLogin => '统一身份认证登录';

  @override
  String get loggedIn => '已登录';

  @override
  String get notLoggedIn => '未登录';

  @override
  String get loginSessionExpired => '登录状态已过期';

  @override
  String get loginSessionExpiredDesc => '登录会话过期，请重新登录';

  @override
  String get logout => '退出登录';

  @override
  String get logoutConfirm => '确定要退出登录吗？';

  @override
  String get importFromJwxtOnline => '从教务系统在线导入';

  @override
  String get importFromJwxtOnlineHint => '将自动获取课表，需要先在「我的」页面完成统一身份认证登录';

  @override
  String get importFromGraduate => '从研究生系统导入';

  @override
  String get selectSemester => '选择学期';

  @override
  String get importAll => '全部导入';

  @override
  String importingProgress(int current, int total) {
    return '正在导入 $current/$total...';
  }

  @override
  String get scuUnifiedAuth => '统一身份认证';

  @override
  String get studentId => '学号';

  @override
  String get studentIdHint => '请输入学号';

  @override
  String get studentIdRequired => '请输入学号';

  @override
  String get password => '密码';

  @override
  String get passwordHint => '请输入密码';

  @override
  String get passwordRequired => '请输入密码';

  @override
  String get captcha => '验证码';

  @override
  String get captchaHint => '验证码';

  @override
  String get captchaRequired => '请输入验证码';

  @override
  String get rememberPassword => '记住密码';

  @override
  String get autoLogin => '自动登录';

  @override
  String get autoLoggingIn => '正在登录中...';

  @override
  String get loginButton => '登录';

  @override
  String get captchaNotLoaded => '请先加载验证码';

  @override
  String get gradesStats => '成绩统计';

  @override
  String get gradesStatsDesc => '查看和分析你的学业成绩';

  @override
  String get schemeScores => '方案成绩';

  @override
  String get passingScores => '及格成绩';

  @override
  String get gradesNoData => '暂无成绩数据';

  @override
  String get gradesRefreshFailed => '刷新失败，显示的是缓存数据';

  @override
  String get gradesNoPassingData => '暂无及格成绩数据';

  @override
  String get gradesSearchHint => '搜索课程名称';

  @override
  String get gradesNoSearchResults => '未找到匹配的课程';

  @override
  String get customStats => '自定义统计';

  @override
  String get deselectAll => '取消全选';

  @override
  String get customStatsSelectHint => '选择课程以计算自定义统计';

  @override
  String selectedCount(Object count) {
    return '已选 $count 门';
  }

  @override
  String get gradesGet => '获取成绩';

  @override
  String get gpa => 'GPA';

  @override
  String get overallGpa => '综合 GPA';

  @override
  String get earnedCredits => '已修学分';

  @override
  String get passedCount => '通过';

  @override
  String get failedCount => '未通过';

  @override
  String get avgScore => '平均成绩';

  @override
  String get requiredAvgScore => '必修均分';

  @override
  String get requiredCredits => '必修学分';

  @override
  String get electiveCredits => '选修学分';

  @override
  String get optionalCredits => '任选学分';

  @override
  String get requiredGpa => '必修 GPA';

  @override
  String get totalPassedCount => '通过门数';

  @override
  String get termCount => '学期数';

  @override
  String get accumulatedCredits => '累计学分';

  @override
  String creditUnit(Object credit) {
    return '$credit 学分';
  }

  @override
  String termPassedSummary(Object count, Object credits) {
    return '$count 门 · $credits 学分';
  }

  @override
  String get sessionExpired => '登录会话已过期';

  @override
  String get undergradDataOnly =>
      '本科教务会话未建立。研究生账号请使用「校园 → 研究生」区功能；本科账号请重新登录后重试。';

  @override
  String get trainProgram => '培养方案';

  @override
  String get trainProgramDesc => '查询各学院各年级的培养方案';

  @override
  String get trainProgramCollege => '学院';

  @override
  String get trainProgramGrade => '年级';

  @override
  String get trainProgramAll => '全部';

  @override
  String get trainProgramSearch => '查询';

  @override
  String get trainProgramNoData => '暂无培养方案数据';

  @override
  String get trainProgramMajor => '专业';

  @override
  String get trainProgramEducationSystem => '学制';

  @override
  String get trainProgramDegreeType => '学位类型';

  @override
  String get trainProgramDetail => '培养方案详情';

  @override
  String get trainProgramCredits => '总学分';

  @override
  String get trainProgramHours => '总学时';

  @override
  String get trainProgramCourses => '课程数';

  @override
  String get trainProgramObjective => '培养目标';

  @override
  String get trainProgramCourseStructure => '课程结构';

  @override
  String get trainProgramCourseNumber => '课程号';

  @override
  String get trainProgramOpenCollege => '开课学院';

  @override
  String get trainProgramCourseType => '课程类别';

  @override
  String get trainProgramExamType => '考核方式';

  @override
  String get trainProgramTeachingMethod => '教学方式';

  @override
  String get trainProgramCourseHoursDetail => '内含学时';

  @override
  String get trainProgramWeekHours => '周学时';

  @override
  String get trainProgramActualHours => '实践学时';

  @override
  String get trainProgramOpenCourse => '开放课程';

  @override
  String get trainProgramCourseArrangement => '课程安排';

  @override
  String get trainProgramPlanName => '方案名称';

  @override
  String get trainProgramCourseAttribute => '课程属性';

  @override
  String get trainProgramAcademicYear => '学年';

  @override
  String get trainProgramSemester => '学期';

  @override
  String get trainProgramExperimentHours => '实验学时';

  @override
  String get planCompletion => '方案修读情况';

  @override
  String get planCompletionDesc => '查看培养方案各模块的修读进度';

  @override
  String get planCompletionNoData => '暂无方案修读数据';

  @override
  String get planCompletionTotalEarned => '已获学分';

  @override
  String get planCompletionCompleted => '已完成模块';

  @override
  String get planCompletionCredits => '学分';

  @override
  String get planCompletionCreditsUnit => '学分';

  @override
  String get planCompletionCourses => '课程';

  @override
  String get planCompletionPlanFallback => '培养方案';

  @override
  String get planCompletionRateLimited => '请勿频繁刷新，请稍后再试';

  @override
  String get planCompletionSearchHint => '搜索课程名称';

  @override
  String get planCompletionSearchTip => '输入课程名关键词查找课程，点击结果可直接定位到方案中的位置';

  @override
  String get planCompletionSearchEmpty => '未找到匹配的课程';

  @override
  String get ccylTitle => '第二课堂';

  @override
  String get ccylDesc => '查看活动、参与活动、预约活动';

  @override
  String get ccylSearchActivities => '活动搜索';

  @override
  String get ccylMyActivities => '我参与的活动';

  @override
  String get ccylOrderedActivities => '预约的活动';

  @override
  String get ccylMyCredits => '成绩单';

  @override
  String get ccylSelect => '选择';

  @override
  String get ccylSelectAll => '全选';

  @override
  String get ccylExportEmail => '导出到邮箱';

  @override
  String get ccylEmailAddress => 'QQ邮箱';

  @override
  String get ccylEmailHint => '请输入接收成绩单的QQ邮箱';

  @override
  String get ccylSearchHint => '搜索活动名称';

  @override
  String get ccylHours => '学时';

  @override
  String get ccylAvailable => '可预约';

  @override
  String get ccylInProgress => '进行中';

  @override
  String get ccylCompleted => '已结束';

  @override
  String get ccylSubscribed => '已预约';

  @override
  String get ccylSubscribe => '预约';

  @override
  String get ccylCancelSubscribe => '取消预约';

  @override
  String get ccylSubscribeSuccess => '预约成功';

  @override
  String get ccylCancelSuccess => '取消预约成功';

  @override
  String get ccylActionFailed => '操作失败';

  @override
  String get ccylSignUp => '报名';

  @override
  String get ccylCancelSignUp => '取消报名';

  @override
  String get ccylSelectScoreType => '选择希望提升的能力类型';

  @override
  String get ccylSignUpSuccess => '报名成功';

  @override
  String get ccylNoScoreType => '暂无能力类型';

  @override
  String get ccylCurrentValue => '当前值';

  @override
  String get ccylBindRequired => '请先绑定第二课堂账号';

  @override
  String get ccylBindTitle => '绑定第二课堂';

  @override
  String get ccylBindDesc => '绑定第二课堂账号后即可查看活动信息';

  @override
  String get ccylDoBind => '绑定第二课堂';

  @override
  String get ccylBindHelp => '点击按钮自动完成绑定';

  @override
  String get ccylActivitySeries => '活动系列';

  @override
  String get ccylActivityDetail => '活动详情';

  @override
  String get ccylActivityInfo => '活动信息';

  @override
  String get ccylTimeInfo => '时间信息';

  @override
  String get ccylLocationInfo => '地点信息';

  @override
  String get ccylContactInfo => '联系信息';

  @override
  String get ccylStarLevel => '星级';

  @override
  String get ccylQuality => '性质';

  @override
  String get ccylScoreType => '积分类型';

  @override
  String get ccylLiablePerson => '负责人';

  @override
  String get ccylLiablePhone => '联系电话';

  @override
  String get ccylLiableTeacher => '指导老师';

  @override
  String get ccylActivities => '系列活动';

  @override
  String get ccylQuota => '名额';

  @override
  String get ccylActivityTarget => '活动对象';

  @override
  String get ccylActivityTime => '活动时间';

  @override
  String get ccylEnrollTime => '报名时间';

  @override
  String get ccylActivityAddress => '活动地点';

  @override
  String get ccylContactPhone => '联系电话';

  @override
  String get ccylSignIn => '签到';

  @override
  String get ccylSignOut => '签退';

  @override
  String get ccylEnabled => '开启';

  @override
  String get ccylDisabled => '关闭';

  @override
  String get ccylSeriesName => '系列名称';

  @override
  String get ccylOrganizer => '主办单位';

  @override
  String get ccylStatusEnrolling => '报名中';

  @override
  String get ccylStatusNotStarted => '未开始';

  @override
  String get ccylFilter => '筛选';

  @override
  String get ccylFilterStatus => '状态';

  @override
  String get ccylFilterClassHour => '学时';

  @override
  String get ccylFilterLevel => '活动等级';

  @override
  String get ccylFilterOrganizer => '主办方';

  @override
  String get ccylFilterUnlimited => '不限';

  @override
  String get ccylFilterReset => '重置';

  @override
  String get ccylFilterApply => '应用';

  @override
  String get ccylFilterClear => '清除筛选';

  @override
  String ccylFilterMinHoursValue(int hours) {
    return '$hours 学时以上';
  }

  @override
  String get ccylFilterNoMatch => '没有符合筛选条件的活动';

  @override
  String ccylFilterLocalHint(int count) {
    return '状态与学时筛选基于已加载的 $count 条活动';
  }

  @override
  String get ccylFilterChooseOrganizer => '选择主办方';

  @override
  String get ccylFilterSearchOrganizer => '搜索主办方';

  @override
  String get ccylFilterNoOrganizer => '未找到匹配的主办方';

  @override
  String get ccylLoadMore => '加载更多';

  @override
  String get noData => '暂无数据';

  @override
  String get noFreeClassrooms => '当前没有空闲教室';

  @override
  String get networkDeviceQuery => '校园网设备查询';

  @override
  String get networkDeviceQueryDesc => '查询校园网账户和在线设备';

  @override
  String get networkDeviceUserInfo => '用户信息';

  @override
  String get networkDeviceOnlineDevices => '在线设备';

  @override
  String get networkDeviceDeviceId => '设备ID';

  @override
  String get networkDeviceIp => 'IP 地址';

  @override
  String get networkDeviceForceOffline => '强制下线';

  @override
  String get networkDeviceConfirmOffline => '确定要下线该设备吗？';

  @override
  String get networkDeviceOperationSuccess => '操作成功';

  @override
  String get showPrivacyInfo => '显示隐私信息';

  @override
  String get hidePrivacyInfo => '隐藏隐私信息';

  @override
  String get passpointTitle => '无感认证';

  @override
  String get passpointDesc => '绑定设备 MAC，接入校园网自动认证';

  @override
  String get passpointAddDevice => '添加无感设备';

  @override
  String get passpointUserInfo => '用户信息';

  @override
  String get passpointUserGroup => '用户组';

  @override
  String get passpointAccountState => '账户状态';

  @override
  String get passpointOnline => '在线';

  @override
  String get passpointOffline => '离线';

  @override
  String get passpointMyDevices => '我的设备';

  @override
  String get passpointExpireTime => '到期时间';

  @override
  String get passpointExpireLongest => '最长有效期6年';

  @override
  String get passpointExit => '无感设备出口';

  @override
  String get passpointMac => 'MAC 地址';

  @override
  String get passpointCancelAuth => '取消无感认证';

  @override
  String get passpointCancelAuthConfirm => '确定要取消该设备的无感认证吗？';

  @override
  String get passpointOperationSuccess => '操作成功';

  @override
  String get operationFailed => '操作失败';

  @override
  String get passpointMacRequired => '请填写MAC';

  @override
  String get passpointMacInvalid => 'MAC 格式无效，需 12 位十六进制';

  @override
  String get passpointExpireRequired => '请填写绑定有效期';

  @override
  String get passpointExpireInvalid => '有效期需在 0-365 之间';

  @override
  String get passpointExpireHint => '0-365 天，0 表示最长有效期 6 年';

  @override
  String get passpointAddWarning =>
      '特别提醒：自助开通无感知设备（MAC）后设备将自动接入校园网，学生宿舍区域将自动计时，请谨慎选择！';

  @override
  String get captchaLoadFailed => '验证码加载失败';

  @override
  String get networkError => '网络错误';

  @override
  String get calendarRefreshSuccess => '校历已更新';

  @override
  String get invalidCaptcha => '验证码错误，请重试';

  @override
  String loginFailedWillLock(int count) {
    return '登录失败，再输错 $count 次将锁定账户';
  }

  @override
  String get loginSuccess => '登录成功';

  @override
  String get ccylBindFailed => '绑定失败，请稍后重试';

  @override
  String get ccylActivityLoadFailed => '活动加载失败';

  @override
  String get networkOfflineFailed => '下线失败';

  @override
  String get importFailed => '导入失败';

  @override
  String get balanceQuery => '电费查询';

  @override
  String get balanceQueryDesc => '查询照明和空调电费余额';

  @override
  String get electricityFee => '照明电量';

  @override
  String get acFee => '空调电量';

  @override
  String get balance => '剩余电量';

  @override
  String get unitKwh => '度';

  @override
  String get bindRoom => '绑定房间';

  @override
  String get bindNewRoom => '绑定新房间';

  @override
  String get switchRoom => '切换房间';

  @override
  String get deleteRoom => '删除房间';

  @override
  String get selectUnit => '选择单元';

  @override
  String get stepCampus => '校区';

  @override
  String get stepBuilding => '楼栋';

  @override
  String get stepUnit => '单元';

  @override
  String get stepInfo => '信息';

  @override
  String get inputBindingInfo => '输入绑定信息';

  @override
  String get cusName => '姓名';

  @override
  String get roomNumber => '房间号';

  @override
  String get roomNumberHint => '请输入房间号，如 301C';

  @override
  String get pricePerUnit => '单价';

  @override
  String get balanceQueryNoBinding => '您还没有绑定房间，请先绑定';

  @override
  String get balanceTrend => '用电趋势';

  @override
  String get balanceTrendDailyAvgCost => '日均电费';

  @override
  String get balanceTrendTotalCost => '累计消耗金额';

  @override
  String get balanceTrendTotalKwh => '累计消耗度数';

  @override
  String get balanceTrendTotalDays => '统计天数';

  @override
  String get balanceTrendCurrentPrice => '当前单价';

  @override
  String get balanceTrendRecordCount => '原始记录条数';

  @override
  String get balanceTrendRecordRange => '记录时间范围';

  @override
  String get balanceTrendSkippedRecharge => '已识别充值段';

  @override
  String get balanceTrendNoData => '暂无历史数据，刷新页面后即可开始记录';

  @override
  String get balanceTrendTimeRange7 => '近7天';

  @override
  String get balanceTrendTimeRange30 => '近30天';

  @override
  String get balanceTrendTimeRange90 => '近90天';

  @override
  String get balanceTrendTimeRangeCustom => '自定义';

  @override
  String get balanceTrendCustomStart => '开始日期';

  @override
  String get balanceTrendCustomEnd => '结束日期';

  @override
  String get balanceTrendRawRecords => '原始记录';

  @override
  String get balanceTrendYAxisBalance => '余额 (度)';

  @override
  String get balanceTrendTooltipPrice => '单价';

  @override
  String get balanceTrendUnitYuanPerKwh => '元/度';

  @override
  String get balanceTrendKnownRecharges => '已计入充值';

  @override
  String get balanceTrendShareSync => '寝室电费同步';

  @override
  String get balanceTrendExportGzipToggle => '使用 Gzip 压缩导出';

  @override
  String get balanceTrendExportGzipDesc => '记录较多时可缩短长度，导入自动识别';

  @override
  String get balanceTrendExportJson => '复制导出数据';

  @override
  String get balanceTrendExportJsonDesc => '含采样与充值订单号/金额（不含学号姓名）';

  @override
  String get balanceTrendImportClipboard => '从剪贴板导入';

  @override
  String get balanceTrendImportClipboardDesc => '自动识别明文 JSON 与 Gzip 压缩串并去重合并';

  @override
  String get balanceTrendClipboardEmpty => '剪贴板为空，请先复制舍友分享的数据';

  @override
  String get balanceTrendReplyExport => '回传数据';

  @override
  String get balanceTrendCopied => '已复制到剪贴板';

  @override
  String get balanceTrendImportSuccess => '导入完成';

  @override
  String get balanceQuerySettings => '电费查询设置';

  @override
  String get autoSampleBalanceOnLogin => '登录后自动统计电费详情';

  @override
  String get autoSampleBalanceOnLoginDesc =>
      '缴费会话就绪后若距上次记录已满 2 小时，自动查询一次当前房间的电费与空调余额以完善统计信息';

  @override
  String get scuLoginDisclaimerPwd => '当使用记住密码功能时，密码通过系统级加密仅存储在本机';

  @override
  String get scuLoginDisclaimerOcr => '验证码使用本地OCR模型识别';

  @override
  String get scuLoginDisclaimerPrivacy => '我们不会收集任何信息';

  @override
  String get scuLoginPasswordHint => '密码为统一身份认证密码，非教务处密码';

  @override
  String get openSourceLicenseDesc => '本应用基于 AGPL-3.0 开源许可协议发布';

  @override
  String get openSourceLicenses => '开源许可';

  @override
  String get academicCalendar => '校历查看';

  @override
  String get academicCalendarDesc => '查看四川大学校历，了解学期安排';

  @override
  String get campusNotices => '教务处公告';

  @override
  String get campusNoticesDesc => '查看四川大学教务处通知公告';

  @override
  String get campusNoticesExternalLink => '该链接为外部页面，请在浏览器中打开查看';

  @override
  String get campusNoticesOpenInBrowser => '在浏览器中打开';

  @override
  String campusNoticesConfirmOpenLink(String url) {
    return '该链接将在外部浏览器中打开，是否继续？\n\n$url';
  }

  @override
  String get selectAcademicYear => '选择学年';

  @override
  String get userInfoLoading => '正在加载个人信息...';

  @override
  String get userInfoLoadFailed => '个人信息加载失败';

  @override
  String get userInfoRetry => '点击重试';

  @override
  String get labelBookBorrowCount => '图书借阅量';

  @override
  String get labelCampusCardBalance => '校园卡余额';

  @override
  String get labelNetworkFeeBalance => '网费余额';

  @override
  String get customDock => '自定义Dock栏';

  @override
  String get dockPreview => 'Dock预览';

  @override
  String get resetDock => '恢复默认';

  @override
  String get dockResetConfirm => '确定恢复默认Dock栏配置？';

  @override
  String get dockLabelCourse => '课表';

  @override
  String get dockLabelCampus => '校园';

  @override
  String get dockLabelProfile => '我的';

  @override
  String get dockLabelGrades => '成绩';

  @override
  String get dockLabelCcyl => '第二课堂';

  @override
  String get dockLabelPlanCompletion => '方案';

  @override
  String get dockLabelTrainProgram => '培养方案';

  @override
  String get dockLabelClassroom => '教室';

  @override
  String get dockLabelNetworkDevice => '校园网';

  @override
  String get dockLabelBalanceQuery => '电费';

  @override
  String get dockLabelClassScheduleInquiry => '班级课表';

  @override
  String get dockLabelAcademicCalendar => '校历';

  @override
  String get fitnessTest => '体质测试';

  @override
  String get fitnessTestDesc => '查询体测成绩和查看通知公告';

  @override
  String get fitnessTestNotices => '通知公告';

  @override
  String get fitnessTestScores => '体测成绩';

  @override
  String get fitnessTestTotalScore => '总分';

  @override
  String get fitnessTestYear => '查询年份';

  @override
  String get fitnessTestNoScore => '该年份暂无体测成绩';

  @override
  String get fitnessTestStudentNum => '学号';

  @override
  String get fitnessTestStudentName => '姓名';

  @override
  String get fitnessTestSex => '性别';

  @override
  String get fitnessTestReportType => '报告类型';

  @override
  String get fitnessTestReportStatus => '报告状态';

  @override
  String get fitnessTestStudentYear => '年级';

  @override
  String get fitnessTestBmi => '身高/体重';

  @override
  String get fitnessTestVitalCapacity => '肺活量';

  @override
  String get fitnessTestStandingLongJump => '立定跳远';

  @override
  String get fitnessTestSitAndReach => '坐位体前屈';

  @override
  String get fitnessTestPullUp => '引体向上';

  @override
  String get fitnessTestSitUp => '仰卧起坐';

  @override
  String get fitnessTestFiftyMeters => '50米跑';

  @override
  String get fitnessTestRun => '800/1000米跑';

  @override
  String get fitnessTestReadCount => '次阅读';

  @override
  String get fitnessTestSticky => '置顶';

  @override
  String get dockLabelFitnessTest => '体测';

  @override
  String get dockLabelNotice => '通知';

  @override
  String get dockLabelDownloads => '附件';

  @override
  String get eulaTitle => '用户协议';

  @override
  String get eulaAgreeCheckbox => '我已阅读并同意《用户协议》与《隐私政策》';

  @override
  String get eulaAgree => '同意';

  @override
  String get eulaDisagree => '不同意';

  @override
  String get revokeEula => '撤回用户协议同意';

  @override
  String get revokeEulaConfirm => '撤回后将需要重新同意用户协议才能继续使用，确定要撤回吗？';

  @override
  String eulaAgreedVersion(String version) {
    return '已同意版本 v$version';
  }

  @override
  String get addWidgetPageTitle => '小组件';

  @override
  String get addWidgetDesc => '将课表小组件添加到桌面，随时查看今日课程安排。';

  @override
  String get widgetSizeSmall => '小组件 (2×2)';

  @override
  String get widgetSizeSmallDesc => '显示今天接下来的 2 节课程';

  @override
  String get widgetSizeMedium => '中组件 (4×2)';

  @override
  String get widgetSizeMediumDesc => '显示标题栏和 2 张课程卡片';

  @override
  String get widgetSizeLarge => '大组件 (4×4)';

  @override
  String get widgetSizeLargeDesc => '显示标题栏和最多 4 张课程卡片';

  @override
  String get pinWidgetButton => '添加到桌面';

  @override
  String get pinWidgetSuccess => '小组件已添加到桌面';

  @override
  String get pinWidgetNotSupported => '此设备不支持固定小组件';

  @override
  String get pinWidgetRequested => '已发送添加请求，请在系统弹窗中确认添加';

  @override
  String get pinWidgetFailedTitle => '小组件未添加成功';

  @override
  String get pinWidgetFailedDesc =>
      '没有出现系统确认弹窗，添加请求可能被系统权限拦截（部分系统需要授予「创建桌面快捷方式」权限）。请前往设置开启后重试，或长按桌面空白处手动添加小组件。';

  @override
  String get pinWidgetOpenSettings => '去设置';

  @override
  String get pinWidgetDismiss => '知道了';

  @override
  String get pinWidgetHint =>
      '提示：部分系统（如 ColorOS、MIUI 等）可能会忽略自动添加请求。如果小组件未出现在桌面，请长按桌面空白处，选择「小组件」手动添加。某些系统需要授予「创建桌面快捷方式」权限。';

  @override
  String get batteryOptimizationTitle => '关闭省电优化';

  @override
  String get batteryOptimizationDesc => '为确保小组件可靠更新，请关闭本应用的省电优化。这可以防止系统延迟后台任务。';

  @override
  String get batteryOptimizationButton => '立即关闭';

  @override
  String get batteryOptimizationAlreadyDisabled => '省电优化已关闭';

  @override
  String get share => '分享';

  @override
  String get saveImageToGallery => '保存到相册';

  @override
  String get imageSavedToGallery => '已保存到相册';

  @override
  String get imageSaveFailed => '图片保存失败';

  @override
  String get attachments => '附件';

  @override
  String get download => '下载';

  @override
  String get downloadedAttachments => '已下载附件';

  @override
  String get open => '打开';

  @override
  String get delete => '删除';

  @override
  String get noDownloadedAttachments => '暂无已下载附件';

  @override
  String get fileDeleted => '文件已删除';

  @override
  String get confirmDelete => '确认删除';

  @override
  String get confirmDeleteFile => '确认删除此文件？';

  @override
  String deleteSelected(int count) {
    return '删除 ($count)';
  }

  @override
  String get selectAll => '全选';

  @override
  String confirmDeleteSelected(int count) {
    return '确认删除选中的 $count 个文件？';
  }

  @override
  String get sortByTime => '按时间';

  @override
  String get sortByName => '按名称';

  @override
  String get sortBySize => '按大小';

  @override
  String get searchAttachmentsHint => '搜索附件...';

  @override
  String get openFolder => '打开文件夹';

  @override
  String get openFolderFailed => '打开文件夹失败';

  @override
  String get noticeSection => '通知公告';

  @override
  String get partyNotice => '党委学工部通知';

  @override
  String get partyNoticeDesc => '查看四川大学党委学生工作部通知公告';

  @override
  String get tuanweiNotice => '青春川大通知';

  @override
  String get tuanweiNoticeDesc => '查看四川大学团委通知公告';

  @override
  String get downloadedAttachmentsDesc => '管理已下载的通知附件';

  @override
  String get jwcTabLabel => '教务处';

  @override
  String get xgbTabLabel => '党委学工部';

  @override
  String get tuanweiTabLabel => '青春川大';

  @override
  String dateMonthDay(int month, int day) {
    return '$month月$day日';
  }

  @override
  String get dateFormatSetting => '日期格式';

  @override
  String get holidayLabel => '假';

  @override
  String get festivalLabel => '节';

  @override
  String get solarTermLabel => '气';

  @override
  String get holidayTypeLabel => '节假日';

  @override
  String get festivalTypeLabel => '节日';

  @override
  String get solarTermTypeLabel => '节气';

  @override
  String get classScheduleInquiry => '班级课表';

  @override
  String get classScheduleInquiryDesc => '查看各班级的课表信息';

  @override
  String get classScheduleInquiryNoData => '暂无班级数据';

  @override
  String get classScheduleInquiryNoSchedule => '暂无课表数据';

  @override
  String get classScheduleInquiryFilter => '查询条件';

  @override
  String get classScheduleInquirySemester => '学年学期';

  @override
  String get classScheduleInquiryGrade => '年级';

  @override
  String get classScheduleInquiryDepartment => '院系';

  @override
  String get classScheduleInquirySubject => '专业';

  @override
  String get classScheduleInquiryClass => '班级';

  @override
  String get classScheduleInquirySearch => '查询';

  @override
  String get classScheduleInquiryLoadMore => '加载更多';

  @override
  String holidayTotalDays(int days) {
    return '共$days天假';
  }

  @override
  String get dockLabelExamPlan => '考表';

  @override
  String get examPlan => '考试安排';

  @override
  String get examPlanDesc => '查询本学期考试时间、地点和座位号';

  @override
  String get examPlanNoData => '暂无考试安排';

  @override
  String get examPlanEmptyHint =>
      '若学校已排考，可前往云上川大服务大厅的「教务处 → 本科教务系统」，查看是否有待完成的安全知识测试、问卷或评教任务。完成后回到此页，点击「重试」。';

  @override
  String get examPlanPrerequisiteRequired => '完成教务系统要求的任务后即可查询考表';

  @override
  String get examPlanPrerequisiteSteps =>
      '请前往云上川大服务大厅的「教务处 → 本科教务系统」，完成页面提示的任务，然后回到此页，点击「重试」。';

  @override
  String get examPlanOpenPortal => '打开云上川大服务大厅';

  @override
  String get examPlanPortalOpenFailed => '无法打开浏览器，请在浏览器中访问 my.scu.edu.cn。';

  @override
  String get campusGridView => '网格视图';

  @override
  String get campusGridViewDesc => '校园页面使用网格布局';

  @override
  String get campusSearchHint => '搜索功能';

  @override
  String get campusSearchResults => '搜索结果';

  @override
  String get campusNoSearchResults => '未找到相关功能';

  @override
  String get viewChangelog => '版本更新日志';

  @override
  String get viewChangelogSubtitle => '查看历史版本更新记录';

  @override
  String get changelog => '更新日志';

  @override
  String get unreleased => '未发布';

  @override
  String get dockLabelZysc => '志愿';

  @override
  String get zyscTitle => '志愿四川';

  @override
  String get zyscDesc => '查看志愿服务活动并参与报名';

  @override
  String get interactiveCalendar => '互动校历';

  @override
  String get originalCalendar => '官方图表';

  @override
  String get calendarImportCalendarTitle => '四川大学校历';

  @override
  String calendarDaysRemaining(int days) {
    return '剩 $days 天';
  }

  @override
  String calendarStartedNDaysAgo(int days) {
    return '已过 $days 天';
  }

  @override
  String get calendarToday => '今天';

  @override
  String calendarCurrentWeek(int week) {
    return '当前第 $week 周';
  }

  @override
  String calendarSemesterStart(String date) {
    return '学期开始: $date';
  }

  @override
  String calendarWeeksTotal(int weeks) {
    return '共 $weeks 周';
  }

  @override
  String get calendarImportButton => '导入系统日历';

  @override
  String get calendarHolidayTag => '放假';

  @override
  String get calendarExamTag => '考试';

  @override
  String get calendarStartTag => '开学';

  @override
  String get calendarEventTag => '事件';

  @override
  String get calendarNoEventData => '暂无互动校历数据';

  @override
  String get calendarNextEvent => '下个重要事件';

  @override
  String get appIcon => '应用图标';

  @override
  String get defaultIcon => '默认图标';

  @override
  String get oldIcon => '旧版图标';

  @override
  String get switchAppIcon => '切换应用图标';

  @override
  String switchAppIconConfirm(String label) {
    return '切换至「$label」后应用将重启，是否继续？';
  }

  @override
  String switchAppIconConfirmWithoutRestart(String label) {
    return '是否切换至「$label」？';
  }

  @override
  String get defaultIconRestored => '已恢复默认图标';

  @override
  String iconSwitched(String name) {
    return '已切换到图标: $name';
  }

  @override
  String iconSwitchFailed(String error) {
    return '切换失败: $error';
  }

  @override
  String get iconSwitchNotSupported => '当前平台不支持动态切换应用图标';

  @override
  String get featureNotSupported => '当前平台不支持此功能';

  @override
  String get close => '关闭';

  @override
  String get onVacation => '假期中';

  @override
  String get vacationBadge => '放假中';

  @override
  String daysUntilVacation(int days) {
    return '距离放假还有 $days 天';
  }

  @override
  String daysUntilNextSemester(int days) {
    return '距离下学期上课还有 $days 天';
  }

  @override
  String get nextSemester => '下学期';

  @override
  String registrationDates(String start, String end) {
    return '$start - $end 报到';
  }

  @override
  String get enjoyVacation => '享受假期～';

  @override
  String get viewNextSemesterSchedule => '查看下学期课表';

  @override
  String get noNextSemesterSchedule => '暂未导入下学期课表';

  @override
  String get promptSwitchSemester => '下学期即将开始，是否切换到下学期课表？';

  @override
  String get promptSwitchSemesterTitle => '切换课表';

  @override
  String get switchSchedule => '切换';

  @override
  String get teamIntroTitle => '团队介绍';

  @override
  String get teamIntroDesc =>
      'The-Brotherhood-of-SCU 是一个非官方的四川大学开源组织，由一群热爱技术、关注校园生活的川大学生共同维护。我们的目标是通过开源协作，为川大同学打造实用的校园工具。';

  @override
  String get teamJoinUsTitle => '欢迎加入我们';

  @override
  String get teamContributeDesc =>
      '我们欢迎任何形式的贡献，包括提交 Issue、反馈建议、发起 Pull Request 或改进文档。';

  @override
  String get teamContributeClosing => '项目的成长离不开每一位贡献者，期待你的参与。';

  @override
  String get quickSetting => '快速设置';

  @override
  String get presetJiangAn => '四川大学江安校区';

  @override
  String get presetWangJiangHuaXi => '四川大学望江/华西校区';

  @override
  String get presetScuHint => '自动设置 4-5-3 节数及对应时间点';

  @override
  String appliedPreset(String campus) {
    return '已应用$campus时间表预设';
  }

  @override
  String roomCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String countString = countNumberFormat.format(count);

    return '$countString 间教室';
  }

  @override
  String totalHours(String hours) {
    return '总学时: $hours';
  }

  @override
  String get sortBy => '排序方式';

  @override
  String get reset => '重置';

  @override
  String get fileType => '文件类型';

  @override
  String get all => '全部';

  @override
  String get manage => '管理';

  @override
  String get filter => '筛选';

  @override
  String get courseAttrRequired => '必修';

  @override
  String get courseAttrElective => '选修';

  @override
  String get courseAttrOptional => '任选';

  @override
  String get nameLabel => '姓名';

  @override
  String get sexLabel => '性别';

  @override
  String get studentIdLabel => '学号';

  @override
  String get identityLabel => '身份';

  @override
  String get emailLabel => '邮箱';

  @override
  String get phoneLabel => '手机';

  @override
  String get collegeLabel => '学院';

  @override
  String get refresh => '刷新';

  @override
  String gradeSuffix(String grade) {
    return '$grade级';
  }

  @override
  String campusSuffix(String campusName) {
    return '$campusName校区';
  }

  @override
  String get examEnded => '已结束';

  @override
  String pricePerUnitValue(String price) {
    return '$price 元/度';
  }

  @override
  String get verifyFailedCheckInfo => '验证失败，请检查信息是否正确';

  @override
  String get getAuthCodeFailed => '获取授权码失败';

  @override
  String get addWidgetIosHint => '在 iOS 主屏幕长按，选择「不高山上」的课表组件添加';

  @override
  String get addWidgetMacHint => '在 macOS 通知中心点击「编辑小组件」，添加「不高山上」的课表组件';

  @override
  String get autoAdjustedToSunday => '已自动调整为该周周日';

  @override
  String get goForward => '前进';

  @override
  String get goBack => '后退';

  @override
  String get openInBrowser => '在浏览器中打开';

  @override
  String get webViewFallbackTitle => '用浏览器打开此页面';

  @override
  String get webViewFallbackBody => '当前平台不支持应用内网页视图，请在系统浏览器中继续浏览。';

  @override
  String get webViewFallbackOpen => '在默认浏览器中打开';

  @override
  String get webViewFallbackCopyLink => '复制链接';

  @override
  String get webViewFallbackLinkCopied => '链接已复制';

  @override
  String get webViewFallbackOpenFailed => '无法打开浏览器，请复制链接后手动打开';

  @override
  String get webViewFallbackCopyFailed => '无法复制链接，请稍后重试';

  @override
  String get downloadComplete => '下载完成';

  @override
  String importedScheduleName(int month, int day) {
    final intl.NumberFormat monthNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String monthString = monthNumberFormat.format(month);
    final intl.NumberFormat dayNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String dayString = dayNumberFormat.format(day);

    return 'JWXT 导入 $monthString-$dayString';
  }

  @override
  String get error => '错误';

  @override
  String get dockLabelLeave => '办事大厅';

  @override
  String get dockLabelReservation => '活动室';

  @override
  String get dockLabelRepair => '报修';

  @override
  String get repairTitle => '在线报修';

  @override
  String get repairDesc => '提交宿舍/教室设施报修并跟踪维修进度';

  @override
  String get repairTabSubmit => '我要报修';

  @override
  String get repairTabMyTickets => '我的报修';

  @override
  String get repairAddress => '故障地址';

  @override
  String get repairSelectAddress => '请选择故障地址';

  @override
  String get repairProject => '维修项目';

  @override
  String get repairSelectProject => '请选择维修项目';

  @override
  String get repairSelectCategory => '请先选择类别';

  @override
  String get repairNoProjectInCategory => '该类别下暂无维修项目';

  @override
  String get repairSelectProjectHint => '请先选择故障地址以加载维修项目';

  @override
  String get repairContent => '故障描述';

  @override
  String get repairContentHint => '请描述故障详细情况，便于维修师傅携带工具';

  @override
  String get repairContentRequired => '请填写故障描述';

  @override
  String get repairPhotos => '图片视频';

  @override
  String get repairImageUploading => '上传中…';

  @override
  String get repairSchedule => '期望维修时间';

  @override
  String get repairAllowNoOne => '允许无人时维修';

  @override
  String get repairBookDate => '选择日期';

  @override
  String get repairBookTime => '选择时间段';

  @override
  String get repairNotSelected => '未选择';

  @override
  String get repairNoBookDate => '暂无可用预约日期';

  @override
  String get repairNoBookTime => '该日期暂无可用时间段';

  @override
  String get repairSubmit => '提交报修';

  @override
  String get repairSubmitSuccess => '报修提交成功';

  @override
  String get repairSubmitFailed => '报修提交失败，请稍后重试';

  @override
  String get repairTicket => '报修工单';

  @override
  String get repairArea => '故障地点';

  @override
  String get repairAddAddress => '新增地址';

  @override
  String get repairSelectArea => '请选择区域';

  @override
  String get repairAddressDetail => '详细地址';

  @override
  String get repairAddressDetailRequired => '请填写详细地址';

  @override
  String get repairPhoneRequired => '请填写手机号';

  @override
  String get repairPhoneInvalid => '手机号格式不正确';

  @override
  String get repairAddressSaved => '地址已保存';

  @override
  String get repairImageTypeInvalid => '仅支持 JPG/PNG/HEIC 格式图片';

  @override
  String get repairImageTooLarge => '图片不能超过 10MB';

  @override
  String get repairDetail => '报修详情';

  @override
  String get repairServiceUnit => '服务单位';

  @override
  String get repairPayType => '收费类型';

  @override
  String get repairProgress => '工单进度';

  @override
  String get repairWithdraw => '撤回报修';

  @override
  String get repairWithdrawConfirm => '确定要撤回该报修工单吗？';

  @override
  String get repairWithdrawSuccess => '报修已撤回';

  @override
  String get repairWithdrawFailed => '撤回失败，请稍后重试';

  @override
  String get repairEvaluate => '评价工单';

  @override
  String get repairEvaluateHint => '请填写评价内容（可选）';

  @override
  String get repairEvaluateSuccess => '评价成功';

  @override
  String get repairEvaluated => '已评价';

  @override
  String get repairWithdrawn => '已撤回';

  @override
  String get repairEvaluateFailed => '评价失败，请稍后重试';

  @override
  String get serviceHallTitle => '办事大厅';

  @override
  String get serviceFormSourceFailed => '部分表单数据加载失败';

  @override
  String serviceFormFileCount(int count) {
    return '最多 $count 个文件';
  }

  @override
  String serviceFormFileSize(int size) {
    return '每个不超过 $size MB';
  }

  @override
  String serviceFormFileInvalid(String hint) {
    return '文件不符合要求。$hint';
  }

  @override
  String get serviceFormAddFile => '添加附件';

  @override
  String serviceFormInvalid(String label) {
    return '请检查$label';
  }

  @override
  String serviceFormDateRange(String label) {
    return '请在允许的日期范围内选择$label';
  }

  @override
  String get serviceFormUnsupportedField => '此字段或规则需要在学校页面处理';

  @override
  String get serviceHallPreviewHint => '此表单仅供预览，请前往学校办事大厅填写并提交。';

  @override
  String get serviceHallOpenOfficial => '前往学校办事大厅';

  @override
  String get serviceHallNoForms => '当前账号暂无可办理的事项。';

  @override
  String get serviceHallUnavailable => '暂不可用';

  @override
  String get serviceFormDisabled => '学校暂未开放该事项，请返回办事大厅刷新列表。';

  @override
  String get serviceHallMyAppsTitle => '我的申请';

  @override
  String get serviceHallMyAppsDesc => '查看已提交的申请记录';

  @override
  String serviceFormRequired(String label) {
    return '请填写$label';
  }

  @override
  String get serviceFormSchemaFailed => '表单加载失败，请稍后重试';

  @override
  String get serviceFormSelectHint => '请选择';

  @override
  String get serviceApproverDialogTitle => '选择审批人';

  @override
  String serviceApproverNodeFallback(int index) {
    return '节点 $index';
  }

  @override
  String serviceApproverRequired(String name) {
    return '请先选择「$name」的审批人';
  }

  @override
  String serviceApproverMinSelection(String name, int count) {
    return '「$name」至少需要选择 $count 名审批人';
  }

  @override
  String get serviceApproverSms => '给办理人员发送短信';

  @override
  String get serviceApproverBackToEdit => '返回修改';

  @override
  String get serviceApproverConfirmSubmit => '确定提交';

  @override
  String get leaveDesc => '办理校内事项，查看申请记录';

  @override
  String get reservationTitle => '活动室预约';

  @override
  String get reservationDesc => '查看望江研究生活动室空闲时段';

  @override
  String get reservationChooseRoom => '选择活动室';

  @override
  String get reservationAvailability => '空闲时段';

  @override
  String get reservationTimeColumn => '时段';

  @override
  String get reservationNoResources => '暂无可用活动室';

  @override
  String get reservationNoSlots => '该时间段暂无可预约时段';

  @override
  String get reservationSessionExpired => '预约系统会话未建立或已过期，请先完成统一身份认证登录';

  @override
  String get reservationPreviousWeek => '前 7 天';

  @override
  String get reservationBackToToday => '回到今天';

  @override
  String get reservationScrollLeft => '向左查看更多活动室';

  @override
  String get reservationScrollRight => '向右查看更多活动室';

  @override
  String get reservationNextWeek => '后 7 天';

  @override
  String reservationRemaining(int count) {
    return '余 $count';
  }

  @override
  String get reservationStatusAvailable => '可预约';

  @override
  String get reservationStatusFull => '约满';

  @override
  String get reservationStatusUnavailable => '不可预约';

  @override
  String get reservationNeedsApproval => '需审批';

  @override
  String reservationDailyLimit(int count) {
    return '每天最多 $count 段';
  }

  @override
  String get reservationGoOfficial => '去官方页面预约';

  @override
  String get reservationLaunchButton => '预约所选时段';

  @override
  String get reservationLaunchConfirmTitle => '确认预约';

  @override
  String get reservationPeopleNumber => '预约人数';

  @override
  String get reservationLaunchSubmit => '确认预约';

  @override
  String get reservationLaunchSuccess => '预约成功';

  @override
  String get reservationLaunchProcessTitle => '预约已提交';

  @override
  String get reservationLaunchProcessBody =>
      '预约单已创建。该活动室需要审批，请继续完成申请流程，审核通过后预约生效。';

  @override
  String get reservationOpenProcess => '打开审批流程';

  @override
  String get reservationApplyPendingBody =>
      '当前账号已有未提交的预约单。请先在预约系统「我的预约」里提交或取消，再发起新的预约。';

  @override
  String reservationDailyLimitReached(int count) {
    return '该活动室每天最多可预约 $count 个时段';
  }

  @override
  String get reservationClearSelection => '清空已选时段';

  @override
  String get reservationApplyPendingTitle => '存在未提交的预约';

  @override
  String get reservationLaunchFailedGeneric => '预约失败，请稍后重试';

  @override
  String get reservationMyAppointments => '我的预约';

  @override
  String get reservationMyAppointmentsEmpty => '暂无预约记录';

  @override
  String get reservationMyAppointmentsError => '预约记录加载失败，请重试';

  @override
  String get reservationStatusPendingApply => '待申请';

  @override
  String get reservationStatusReviewing => '审核中';

  @override
  String get reservationStatusBooked => '已预约';

  @override
  String get reservationStatusCheckInPending => '待签到';

  @override
  String get reservationStatusClosed => '已结束';

  @override
  String get reservationCancel => '取消预约';

  @override
  String get reservationCancelConfirm => '确定取消这条预约？取消后名额即时释放。';

  @override
  String get reservationCancelSuccess => '已取消';

  @override
  String get leaveMyApplications => '我的申请';

  @override
  String get leaveSubmit => '提交申请';

  @override
  String get leaveEndAfterStart => '结束时间需晚于开始时间';

  @override
  String get leaveSubmitSuccess => '申请已提交';

  @override
  String get leaveSubmitFailed => '提交失败，请稍后重试';

  @override
  String get leaveInfo => '预填信息';

  @override
  String get leaveAttachmentHint => '可上传 1-3 张图片作为请假证明（非必填）';

  @override
  String get leaveAttachmentAdd => '添加图片';

  @override
  String get regionProvince => '省';

  @override
  String get regionCity => '市';

  @override
  String get regionArea => '区县';

  @override
  String get regionSelectHint => '请选择';

  @override
  String get regionDetailHint => '详细地址（街道、门牌号等）';

  @override
  String get regionPickProvince => '选择省份';

  @override
  String get regionPickCity => '选择城市';

  @override
  String get regionPickArea => '选择区县';

  @override
  String get leaveNoApplications => '暂无申请记录';

  @override
  String get leaveSubmitTime => '提交时间';

  @override
  String get leaveStatusProcessing => '审批中';

  @override
  String get leaveStatusDraft => '草稿';

  @override
  String get leaveStatusDone => '已完成';

  @override
  String get graduateGrades => '研究生成绩';

  @override
  String get graduateGradesDesc => '查看研究生课程成绩';

  @override
  String get graduateGradesEmpty => '暂无研究生成绩';

  @override
  String get graduateGradesStats => '成绩统计';

  @override
  String get graduateStatsCourseCount => '课程数';

  @override
  String get graduateStatsTotalCredit => '总学分';

  @override
  String get graduateStatsAverage => '加权均分';

  @override
  String get graduateStatsPassRate => '通过率';

  @override
  String get graduateTrainPlan => '培养进度';

  @override
  String get graduateTrainPlanDesc => '查看研究生培养进度';

  @override
  String get graduateScheduleImport => '课表导入';

  @override
  String get graduateScheduleImportDesc => '导入研究生课表';

  @override
  String get graduateScheduleImportName => '研究生课表';

  @override
  String get graduateScheduleImportFound => '已识别课程';

  @override
  String get graduateScheduleImportWaiting => '正在等待课表数据，请先在下方页面登录并打开课表';

  @override
  String get graduateScheduleImportEmpty => '已抓到数据但没解析出课程，试试在页面里切换周次';

  @override
  String get graduateScheduleImportAction => '导入到课表';

  @override
  String get graduateScheduleImportOverwriteTitle => '覆盖已有的课表？';

  @override
  String graduateScheduleImportOverwriteBody(String name) {
    return '已存在名为「$name」的课表，继续导入会清空并替换它现有的全部课程。';
  }

  @override
  String graduateScheduleImportDoneTo(String name) {
    return '课表导入完成，已切换到「$name」';
  }

  @override
  String get graduateScheduleImportFailed => '导入失败，请重试';

  @override
  String get graduateScheduleImportNoWebView =>
      '直连获取研究生课表失败，且当前平台没有内置网页兜底。请检查网络后重试，或使用 Android / iOS / 桌面客户端导入。';

  @override
  String get graduateScheduleImportRetryDirect => '我已登录，重试';

  @override
  String get graduateScheduleImportSessionExpired =>
      '研究生教务会话未建立或已过期，请先完成统一身份认证登录';

  @override
  String get graduateScheduleImportGoLogin => '前往登录';

  @override
  String get graduateScheduleImportEmergencyCapture => '应急网页抓取（直连不可用时）';

  @override
  String get graduateTrainPlanEmpty => '暂无培养进度数据';

  @override
  String get graduateTrainPlanProgress => '培养进度';

  @override
  String graduateTrainPlanCreditText(String completed, String requiredCredit) {
    return '已修 $completed / 要求 $requiredCredit 学分';
  }

  @override
  String graduateTrainPlanModuleCredit(
    String completed,
    String requiredCredit,
  ) {
    return '已修 $completed / 要求 $requiredCredit 学分';
  }

  @override
  String get graduateTrainPlanNoCourses => '本模块暂无课程';

  @override
  String get userManual => '用户手册';

  @override
  String get officialWebsite => '官方网站';

  @override
  String get showCourseWeeks => '显示课程周数';

  @override
  String get copyCourseTitle => '新建副本';

  @override
  String get copyCourseSave => '保存副本';

  @override
  String get resetPassword => '重置密码';

  @override
  String get resetPasswordStepAccount => '确认账户';

  @override
  String get resetPasswordStepVerify => '安全验证';

  @override
  String get resetPasswordStepReset => '重置密码';

  @override
  String get resetPasswordNext => '下一步';

  @override
  String get resetPasswordChooseMethod => '您正在重置登录密码，请选择以下安全验证方式：';

  @override
  String get resetPasswordViaSms => '通过短信验证';

  @override
  String resetPasswordSmsTip(String phone) {
    return '您的手机 $phone 将收到一条短信验证码';
  }

  @override
  String get resetPasswordViaEmail => '通过邮件验证';

  @override
  String resetPasswordEmailTip(String email) {
    return '您的邮箱 $email 将收到一条邮件验证码';
  }

  @override
  String get resetPasswordSendCode => '发送验证码';

  @override
  String resetPasswordResendAfter(int seconds) {
    return '${seconds}s后可重发';
  }

  @override
  String get resetPasswordCodeRequired => '请输入6位数字验证码';

  @override
  String get resetPasswordNewPasswordLabel => '新密码';

  @override
  String get resetPasswordConfirmPasswordLabel => '确认新密码';

  @override
  String get resetPasswordPasswordMismatch => '两次输入的密码不一致';

  @override
  String get resetPasswordPolicyTip => '密码至少包含大小写字母+数字+特殊字符，长度至少 8 位';

  @override
  String get resetPasswordPolicyInvalid => '密码不符合要求';

  @override
  String get resetPasswordSubmit => '确定';

  @override
  String get resetPasswordSuccess => '密码重置成功，请使用新密码登录';

  @override
  String get resetPasswordBackToLogin => '返回登录';

  @override
  String get dockLabelCourseCurriculum => '课程课表';

  @override
  String get courseCurriculum => '课程课表';

  @override
  String get courseCurriculumDesc => '查询各课程教学班的课表信息';

  @override
  String get courseCurriculumNoData => '暂无课程数据';

  @override
  String get courseCurriculumNoSchedule => '暂无课表数据';

  @override
  String get courseCurriculumFilter => '查询条件';

  @override
  String get courseCurriculumSemester => '学年学期';

  @override
  String get courseCurriculumDepartment => '开课院系';

  @override
  String get courseCurriculumCategory => '课程类别';

  @override
  String get courseCurriculumCourseName => '课程名';

  @override
  String get courseCurriculumCourseCode => '课程号';

  @override
  String get courseCurriculumCourseSeq => '课序号';

  @override
  String get courseCurriculumSearch => '查询';

  @override
  String get courseCurriculumLoadMore => '加载更多';

  @override
  String get reminderHostProbeTitle => '宿主通知探针';

  @override
  String get reminderHostProbeSubtitle => '走真实链路排一条 N 秒后的通知，用于验证宿主能否真的投递。';

  @override
  String get reminderHostProbeAction => '15 秒后触发';

  @override
  String get reminderHostProbeSent => '已排期。锁屏即可看到横幅。';

  @override
  String get reminderHostProbeDenied => '通知权限被拒绝，请先到系统设置中开启。';

  @override
  String get reminderHostProbeFailed => '排期失败';

  @override
  String get reminderHostProbePermissionTitle => '通知权限';

  @override
  String get reminderHostProbePermissionUnknown => '查询中…';

  @override
  String get reminderHostProbePermissionAuthorized => '已授权';

  @override
  String get reminderHostProbePermissionProvisional => '临时授权（安静投递）';

  @override
  String get reminderHostProbePermissionEphemeral => '临时授权（Ephemeral）';

  @override
  String get reminderHostProbePermissionDeniedLabel => '已被系统设置拒绝';

  @override
  String get reminderHostProbePermissionNotDetermined => '尚未请求';

  @override
  String get reminderHostProbePermissionUnsupported => '当前平台不支持';

  @override
  String get reminderHostProbeRequestPermission => '请求授权';

  @override
  String get reminderHostProbeOpenSettings => '去系统设置';

  @override
  String get reminderHostProbeOpenSettingsFailed => '无法打开系统设置';

  @override
  String get reminderHostProbePermissionGranted => '已获得通知权限';

  @override
  String get reminderHostProbePermissionDenied => '权限被拒绝';

  @override
  String get reminderProbeTitle => '课表提醒探针';

  @override
  String get reminderProbeBody => '这是一条 15 秒后触发的测试提醒';

  @override
  String get reminderPlanEmpty => '尚未生成计划';

  @override
  String reminderPlanSummary(int count, String end) {
    return '共 $count 条，窗口截止 $end';
  }

  @override
  String reminderPlanDropped(int count) {
    return '因平台待投递上限被裁掉 $count 条';
  }

  @override
  String reminderPlanPending(int count) {
    return '系统已登记 $count 条';
  }

  @override
  String reminderStatusScheduled(Object count, Object end) {
    return '已排期 $count 条，窗口截止 $end';
  }

  @override
  String reminderStatusPending(Object count) {
    return '系统已登记 $count 条';
  }

  @override
  String reminderStatusDropped(Object count) {
    return '因平台上限被裁掉 $count 条';
  }

  @override
  String reminderStatusError(Object error) {
    return '排期失败：$error';
  }

  @override
  String reminderLeadMinutes(Object count) {
    return '提前 $count 分钟';
  }

  @override
  String get reminderSettingsTitle => '通知与提醒';

  @override
  String get reminderMasterSwitch => '提醒';

  @override
  String get reminderMasterSwitchHint => '关闭后将清空所有已排期的提醒';

  @override
  String get reminderCourseSection => '课前提醒';

  @override
  String get reminderLeadTime => '提前提醒时间';

  @override
  String get reminderLeadTimeHint => '在上课前多久提醒你';

  @override
  String get reminderLeadTimeMultiHint => '可多选，每选一项会产生一条独立的提醒。';

  @override
  String get reminderQuietSection => '免打扰';

  @override
  String get reminderQuietEnabled => '免打扰时段';

  @override
  String get reminderQuietStart => '开始';

  @override
  String get reminderQuietEnd => '结束';

  @override
  String get reminderStatusSection => '排期状态';

  @override
  String get reminderStatusEmpty => '尚未生成排期计划';

  @override
  String get reminderStatusNoUpcoming => '当前窗口内没有待提醒的课程';

  @override
  String get reminderStatusRefresh => '立即重新排期';

  @override
  String get reminderPermissionTitle => '通知未开启';

  @override
  String get reminderPermissionDeniedHint => '之前已拒绝过授权，系统不会再弹窗，请到系统设置里开启。';

  @override
  String get reminderPermissionNotDeterminedHint => '需要授予通知权限，提醒才能送达。';

  @override
  String get reminderPermissionUnsupportedHint => '当前平台暂不支持本地提醒。';

  @override
  String get reminderPermissionRequest => '去授权';

  @override
  String get reminderPermissionOpenSettings => '去系统设置';

  @override
  String get reminderPermissionOpenFailed => '无法打开系统设置';

  @override
  String get reminderPermissionGrantedToast => '已获得通知权限';

  @override
  String get reminderPermissionDeniedToast => '权限被拒绝';

  @override
  String get reminderPermissionFailed => '请求权限失败';

  @override
  String get reminderPrivacyHint =>
      '锁屏上的提醒也遵循「课程表样式」里的「显示教师」开关：在那里关掉后，提醒里就不会出现老师名字。';

  @override
  String get reminderPlanCopy => '复制计划 JSON';

  @override
  String get reminderPlanCopied => '已复制';

  @override
  String get reminderPlanFailed => '计划序列化失败';

  @override
  String get liveActivityProbeTitle => '灵动岛探针';

  @override
  String get liveActivityProbeOriginTitle => '原子岛探针';

  @override
  String get liveActivityProbeOriginAction => '触发原子岛示例';

  @override
  String get liveActivityProbeMagicTitle => '灵动胶囊探针';

  @override
  String get liveActivityProbeMagicAction => '触发灵动胶囊示例';

  @override
  String get liveActivityProbeMagicStarted => '已启动。按 Home 键回主屏，桌面顶部灵动胶囊应当出现。';

  @override
  String get liveActivityProbeNativeTitle => '实时通知探针';

  @override
  String get liveActivityProbeNativeAction => '触发实时通知示例';

  @override
  String get liveActivityProbeNativeStarted => '已启动。回到桌面，系统状态栏的实时通知应当出现。';

  @override
  String liveActivityProbeSubtitle(Object minutes) {
    return '为一条 $minutes 分钟后下课的示例课程启动实时活动。实时活动只能在应用处于前台时启动。';
  }

  @override
  String get liveActivityProbeDurationLabel => '示例时长';

  @override
  String get liveActivityProbeDurationUnit => '分钟';

  @override
  String get liveActivityProbeDurationInvalid => '请输入 1 到 600 之间的整数分钟。';

  @override
  String get liveActivityProbeRunning => '启动中…';

  @override
  String get liveActivityProbeAction => '立即触发示例';

  @override
  String get liveActivityProbeStarted => '已启动。按 Home 键回主屏，灵动岛应当出现。';

  @override
  String get liveActivityProbeOriginStarted => '已启动。按 Home 键回主屏，原子岛应当出现。';

  @override
  String get liveActivityProbeEnded => '示例实时活动已结束';

  @override
  String get liveActivityProbeEndAction => '结束示例';

  @override
  String get liveActivityProbeFailed => '启动失败';

  @override
  String get liveActivityProbeUnsupported => '当前设备或系统不支持实时活动（需 iOS 16.1+）。';

  @override
  String get liveActivityProbeUnsupportedAndroid =>
      '当前设备或系统未开启实时通知（需要系统支持并允许通知）。';

  @override
  String get liveActivityProbeNotAuthorized => '系统设置中未开启实时活动。';

  @override
  String get liveActivityProbeForegroundRequired => '实时活动只能在应用处于前台时启动。';

  @override
  String get liveActivityProbeSampleCourse => '示例课程';

  @override
  String get liveActivityProbeSampleLocation => '综C407';

  @override
  String get liveActivityProbeSampleNext => '线性代数';

  @override
  String get liveActivityProbeCourseNameLabel => '课程名';

  @override
  String get liveActivityProbeLocationLabel => '课程地点';

  @override
  String get liveActivityProbeNextCourseNameLabel => '下一节课程名';

  @override
  String get liveActivityProbeCourseNameRequired => '请输入课程名。';

  @override
  String get liveActivityProbeEndNowAction => '立即结束';

  @override
  String get liveActivityProbeStatusTitle => '实时活动状态';

  @override
  String get liveActivityProbeStatusSupported => '支持且已开启';

  @override
  String get liveActivityProbeStatusUnsupported => '不支持 / 未开启';

  @override
  String get privacyPolicy => '隐私政策';

  @override
  String get legalInfo => '法律信息';

  @override
  String get supportAndHelp => '支持与帮助';

  @override
  String get docLoadFailed => '文档加载失败';

  @override
  String get logPersistenceSwitch => '在本机保留诊断日志';

  @override
  String get runtimeLogs => '运行日志';

  @override
  String get logCopyAll => '复制全部';

  @override
  String get logSaveShare => '保存并分享';

  @override
  String get logCopyFolderPath => '复制日志目录路径';

  @override
  String get logOpenFolder => '打开日志目录';

  @override
  String get logClearMemory => '清空内存日志';

  @override
  String get logAll => '全部';

  @override
  String get logAuthentication => '认证日志';

  @override
  String get logBusinessErrors => '业务错误';

  @override
  String get logAllTags => '全部 tag';

  @override
  String get logNoMatches => '没有符合条件的日志';

  @override
  String get logCategoryAuthentication => '认证';

  @override
  String get logCategoryBusiness => '业务';

  @override
  String get logStackTrace => '错误堆栈';

  @override
  String get logCopied => '已复制日志到剪贴板';

  @override
  String get logCopyFailed => '复制日志失败';

  @override
  String get logShared => '日志快照已导出';

  @override
  String get logSaveFailed => '保存日志失败';

  @override
  String get logShareFailed => '分享日志失败，已保存的快照仍可使用。';

  @override
  String get logClearTitle => '清空内存中的日志？';

  @override
  String get logClearHint => '仅清空当前进程的内存日志，磁盘上已保存的文件不受影响。';

  @override
  String get logPersistenceOff => '日志仅保留在内存，应用退出即丢失';

  @override
  String get logPersistenceActive => '警告与错误会写入日志（约 6 MB）';

  @override
  String get logPersistenceRetryHint => '请关闭后重新开启；若仍失败，请检查设备剩余存储空间。';

  @override
  String logPersistenceUnavailable(String reason) {
    return '落盘不可用$reason';
  }

  @override
  String logDroppedEntries(int count) {
    return '已丢弃 $count 条待写日志';
  }

  @override
  String logDirectoryCopied(String path) {
    return '已复制目录路径：$path\n点「保存并分享」可导出日志。';
  }

  @override
  String logSaved(String path) {
    return '日志快照已保存至：$path';
  }

  @override
  String get logDirectoryOpenFailed => '打开日志目录失败';

  @override
  String get logStartupTitle => 'Bugaoshan 启动失败';

  @override
  String get logCopy => '复制日志';

  @override
  String get logSave => '保存日志';

  @override
  String get logShare => '分享日志';

  @override
  String get cloudPrintTitle => '图书馆打印与扫描';

  @override
  String get cloudPrintDock => '云打印';

  @override
  String get cloudPrintDesc => '批量上传打印文档，查看任务、下载和分享扫描件';

  @override
  String get cloudPrintQueue => '上传队列';

  @override
  String get cloudPrintJobs => '打印任务';

  @override
  String get cloudPrintScans => '扫描文档';

  @override
  String get cloudPrintChoose => '添加文件';

  @override
  String get cloudPrintSettings => '默认打印设置';

  @override
  String get cloudPrintSharedSettings => '默认打印设置';

  @override
  String get cloudPrintFileSettings => '本文件打印设置';

  @override
  String get cloudPrintEmptyQueue => '选择一个或多个文档开始上传';

  @override
  String get cloudPrintHint => '上传后生成待打印任务，到图书馆终端刷校园卡确认打印。';

  @override
  String get cloudPrintScanHint => '请先在图书馆机器上完成扫描，扫描件会出现在这里，可下载或分享。';

  @override
  String get cloudPrintScanEmpty => '暂无扫描文档';

  @override
  String get cloudPrintJobsEmpty => '暂无打印任务';

  @override
  String get cloudPrintLoadFailed => '列表加载失败，请刷新重试。';

  @override
  String cloudPrintSelection(int added, int duplicates, int invalid) {
    return '已添加 $added 个，跳过重复 $duplicates 个，不可读取或格式不支持 $invalid 个';
  }

  @override
  String cloudPrintStart(int count) {
    return '上传待处理文件（$count）';
  }

  @override
  String get cloudPrintStop => '停止上传';

  @override
  String get cloudPrintStopping => '当前文件结束后停止';

  @override
  String get cloudPrintRetryFailed => '失败文件重新排队';

  @override
  String get cloudPrintClearFinished => '清理记录';

  @override
  String get cloudPrintPending => '等待上传';

  @override
  String cloudPrintUploading(int percent) {
    return '上传中 $percent%';
  }

  @override
  String get cloudPrintProcessing => '文档处理中…';

  @override
  String get cloudPrintUploaded => '已上传';

  @override
  String get cloudPrintFailed => '上传失败';

  @override
  String get cloudPrintUncertain => '上传结果待核对';

  @override
  String get cloudPrintVerify => '核对打印任务';

  @override
  String get cloudPrintVerificationPending => '服务器已接受上传；请先在「打印任务」核对，勿重复上传。';

  @override
  String get cloudPrintDuplicatePending => '已识别到重复文件，请到「打印任务」核对。';

  @override
  String get cloudPrintRequeue => '重新上传';

  @override
  String get cloudPrintMissingConfirm => '已核对，确认未生成任务';

  @override
  String get cloudPrintMissingHint => '请先查看打印任务，确认没有此文档后再重新排队。再次上传可能生成重复任务。';

  @override
  String get cloudPrintFailureAuth => '文件提交前会话已失效，请重新登录后重试。';

  @override
  String get cloudPrintFailureSize => '文件过大，打印服务器已拒绝此文件。';

  @override
  String get cloudPrintFailureRequest => '请检查文件和网络后重新上传。';

  @override
  String get cloudPrintRemove => '从上传队列移除';

  @override
  String get cloudPrintColor => '颜色';

  @override
  String get cloudPrintMono => '黑白';

  @override
  String get cloudPrintFullColor => '彩色';

  @override
  String get cloudPrintPaper => '纸型';

  @override
  String get cloudPrintOriginal => '原文档纸型';

  @override
  String get cloudPrintDuplex => '单双面';

  @override
  String get cloudPrintLongEdge => '长边双面';

  @override
  String get cloudPrintShortEdge => '短边双面';

  @override
  String get cloudPrintSimplex => '单面';

  @override
  String get cloudPrintCopies => '份数';

  @override
  String get cloudPrintPages => '页范围';

  @override
  String get cloudPrintPagesHint => '留空打印全部；或填 2、2-5';

  @override
  String get cloudPrintAllPages => '全部页';

  @override
  String get cloudPrintInvalidCopies => '请输入正整数份数';

  @override
  String get cloudPrintInvalidPages => '请输入单页或连续范围，例如 2-5';

  @override
  String cloudPrintSummary(int copies, String pages) {
    return '$copies 份 · $pages';
  }

  @override
  String cloudPrintJobInfo(int pages, int copies) {
    return '$pages 页 · $copies 份';
  }

  @override
  String cloudPrintJobCreated(String date, String time) {
    return '$date $time';
  }

  @override
  String get cloudPrintPreview => '预览';

  @override
  String cloudPrintPreviewPage(int page, int total) {
    return '第 $page / $total 页';
  }

  @override
  String get cloudPrintPreviewFailed => '预览加载失败，请稍后重试。';

  @override
  String get cloudPrintDelete => '删除任务';

  @override
  String cloudPrintDeleteConfirm(String name) {
    return '删除「$name」后需要重新上传才能打印，确认删除？';
  }

  @override
  String get cloudPrintSelectAll => '全选';

  @override
  String cloudPrintDeleteSelected(int count) {
    return '删除选中（$count）';
  }

  @override
  String cloudPrintDeleteSelectedConfirm(int count) {
    return '删除选中的 $count 项？删除后需重新上传才能打印。';
  }

  @override
  String cloudPrintScanDeleteConfirm(String name) {
    return '删除扫描记录「$name」？本地已下载的文件不受影响。';
  }

  @override
  String cloudPrintScanDeleteSelectedConfirm(int count) {
    return '删除选中的 $count 条扫描记录？本地已下载的文件不受影响。';
  }

  @override
  String cloudPrintDeletedCount(int count) {
    return '已删除 $count 项';
  }

  @override
  String cloudPrintDeletePartial(int deleted, int failed) {
    return '已删除 $deleted 项，$failed 项失败，请重试。';
  }

  @override
  String get cloudPrintCleanExpired => '清理过期文件';

  @override
  String cloudPrintCleanExpiredConfirm(int count) {
    return '将删除 $count 个已过期的扫描记录，确认？';
  }

  @override
  String get cloudPrintDownloadSelected => '下载选中';

  @override
  String get cloudPrintShareSelected => '分享选中';

  @override
  String get cloudPrintDownload => '下载';

  @override
  String get cloudPrintShare => '分享';

  @override
  String get cloudPrintScanExpired => '已过期';

  @override
  String get cloudPrintDownloadFailed => '部分文档下载失败，可单独重试失败项。';

  @override
  String get cloudPrintDownloadDone => '下载完成，可打开或分享已下载文档。';

  @override
  String get cloudPrintOpenFailed => '无法打开此文件，可尝试分享至其他应用。';

  @override
  String get cloudPrintShareFailed => '分享失败，已下载的文件仍然保留。';

  @override
  String get cloudPrintPickFailed => '文件选择失败，请重试。';

  @override
  String get dockLabelCcfddl => '学术会议';

  @override
  String get ccfddlTitle => 'CCFDDL 学术会议';

  @override
  String get ccfddlDesc => '追踪计算机学术会议截稿倒计时、CCF/CORE 分级与历年录用率';

  @override
  String get ccfddlTabUpcoming => '即将截稿';

  @override
  String get ccfddlTabAll => '全部会议';

  @override
  String get ccfddlTabFavorites => '已收藏';

  @override
  String get ccfddlSearchHint => '搜索会议简称、全称或领域...';

  @override
  String get ccfddlFilterTitle => '筛选学术会议';

  @override
  String get ccfddlFilterReset => '重置';

  @override
  String get ccfddlFilterApply => '应用筛选';

  @override
  String get ccfddlFilterCategory => 'CCF 学科领域';

  @override
  String get ccfddlFilterCcfRank => 'CCF 分级';

  @override
  String get ccfddlFilterCoreRank => 'CORE 分级';

  @override
  String get ccfddlFilterThcplRank => '清华推荐 (TH-CPL)';

  @override
  String get ccfddlIncludeTbd => '即将截稿中包含 TBD 会议';

  @override
  String get ccfddlTimezoneUtc8 => '北京时间 (UTC+8)';

  @override
  String get ccfddlTimezoneOriginal => '会议原时区';

  @override
  String get ccfddlTimezoneOrigShort => '原时区';

  @override
  String get ccfddlRefreshSuccess => '会议数据已更新';

  @override
  String get ccfddlEmptyUpcoming => '当前筛选条件下暂无即将截稿的会议';

  @override
  String get ccfddlEmptyFavorites => '暂无收藏会议，点击星标即可追踪截稿倒计时';

  @override
  String get ccfddlMilestoneAbstract => '摘要截稿';

  @override
  String get ccfddlMilestoneSubmission => '全文截稿';

  @override
  String get ccfddlMilestoneRebuttal => 'Rebuttal 截止';

  @override
  String get ccfddlMilestoneDecision => '录用通知';

  @override
  String get ccfddlTbd => 'TBD';

  @override
  String get ccfddlExpired => '已截止';

  @override
  String ccfddlCountdownDays(int days, String hms) {
    return '$days天 $hms';
  }

  @override
  String get ccfddlAcceptanceRate => '录用率';

  @override
  String get ccfddlTimelineSection => '投稿时间线';

  @override
  String get ccfddlAcceptanceSection => '历年录用率统计';

  @override
  String get ccfddlNoAcceptanceData => '暂无历年录用率统计记录';

  @override
  String get ccfddlOfficialWebsite => '会议官网';

  @override
  String get ccfddlVenuePage => 'CCFDDL 详情';

  @override
  String get ccfddlDblpPage => 'DBLP';

  @override
  String get ccfddlOpenLinkFailed => '无法在浏览器中打开该链接';

  @override
  String get ccfddlFavorite => '收藏会议';

  @override
  String get ccfddlUnfavorite => '取消收藏';

  @override
  String get ccfddlExportCalendarTitle => '导出截稿日程到日历';

  @override
  String get ccfddlExportFavoritesCalendar => '导出已收藏会议截稿日程';

  @override
  String get ccfddlConferenceDate => '会议日期';

  @override
  String get ccfddlConferencePlace => '举办地点';

  @override
  String ccfddlRoundLabel(int round) {
    return '第 $round 轮';
  }

  @override
  String ccfddlAcceptanceDetail(int accepted, int submitted) {
    return '录用 $accepted / 投稿 $submitted 篇';
  }

  @override
  String get ccfddlRefreshFailed => '刷新会议数据失败，已保留本地缓存';

  @override
  String get ccfddlNoUpcomingToExport => '暂无可导出的未来明确截稿日期';

  @override
  String ccfddlLastUpdated(String time) {
    return '更新于 $time';
  }

  @override
  String ccfddlCalendarOriginalDeadline(String value) {
    return '原截止时间：$value';
  }

  @override
  String ccfddlCalendarNote(String value) {
    return '备注：$value';
  }

  @override
  String ccfddlCalendarConferenceDate(String value) {
    return '会议日期：$value';
  }

  @override
  String ccfddlCalendarWebsite(String value) {
    return '官网：$value';
  }

  @override
  String ccfddlShowPastDeadlines(int count) {
    return '查看已截止节点（$count）';
  }

  @override
  String get ccfddlHidePastDeadlines => '收起已截止节点';
}

/// The translations for Chinese, as used in China, using the Han script (`zh_Hans_CN`).
class AppLocalizationsZhHansCn extends AppLocalizationsZh {
  AppLocalizationsZhHansCn() : super('zh_Hans_CN');

  @override
  String get bugaoshan => '不高山上';

  @override
  String get selfLanguage => '中文-简体-中国';
}
