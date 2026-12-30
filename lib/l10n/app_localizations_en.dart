// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get bugaoshan => 'Bugaoshan';

  @override
  String get selfLanguage => 'English';

  @override
  String get wizardWelcomeTitle => 'Welcome to Bugaoshan';

  @override
  String get wizardWelcomeDesc =>
      'Your campus assistant: schedules, grades and campus services in one place';

  @override
  String get resetWizardTitle => 'Reset Wizard Status';

  @override
  String get resetWizardSubtitle =>
      'After resetting, you will enter the Wizard page';

  @override
  String get wizardLoginTitle => 'Login & Import Schedule';

  @override
  String get wizardLoginStep1 => 'Log in with SCU Unified Identity';

  @override
  String get wizardLoginStep2 => 'Import schedule from academic system';

  @override
  String get wizardLoginDone => 'Logged in';

  @override
  String get wizardLoginButton => 'Go to Login';

  @override
  String get wizardImportButton => 'Import Schedule';

  @override
  String get wizardHasSchedule => 'Schedule Exists';

  @override
  String get wizardImportHint => 'Auto-fetch schedule after login';

  @override
  String get wizardStudentTypeTitle => 'Choose Your Identity';

  @override
  String get wizardStudentTypeDesc =>
      'This decides how you import your schedule and which campus features are shown. You can change it later in Settings';

  @override
  String get studentTypeSetting => 'Student Type';

  @override
  String get studentTypeUndergraduate => 'Undergraduate';

  @override
  String get studentTypeGraduate => 'Graduate';

  @override
  String get studentTypeUndergraduateDesc =>
      'Show undergraduate features: grade statistics, exam plans, classroom availability, training programs, etc.';

  @override
  String get studentTypeGraduateDesc =>
      'Show graduate features: graduate grades, training progress, schedule import, etc.';

  @override
  String get studentTypeHint =>
      'After switching, schedule import options and campus features adjust accordingly. Saved schedules and custom layouts are kept; you can switch back anytime.';

  @override
  String get wizardFeatureTitle => 'Explore More Features';

  @override
  String get wizardFeatureCourse => 'Course Schedule';

  @override
  String get wizardFeatureCourseDesc =>
      'View weekly classes, manage multiple schedules, import from academic system, share and export as calendar files';

  @override
  String get wizardFeatureCampus => 'Campus Services';

  @override
  String get wizardFeatureCampusDesc =>
      'Check classroom availability and grades, join CCYL activities, query utility balance, manage network devices';

  @override
  String get wizardFeatureProfile => 'Profile';

  @override
  String get wizardFeatureProfileDesc =>
      'Log in with SCU Unified Identity, bind CCYL account, customize theme colors, dark mode and language preferences';

  @override
  String get wizardFeatureWidget => 'Desktop Widget';

  @override
  String get wizardFeatureWidgetDesc =>
      'Add course schedule widgets to your home screen to check today\'s classes without opening the app';

  @override
  String get widgetShowTomorrowAfterEnd =>
      'Show next day\'s courses after today\'s classes finish';

  @override
  String get widgetAppearanceTitle => 'Widget Appearance';

  @override
  String get widgetAppearanceDescription =>
      'Customize every Bugaoshan course widget on this device.';

  @override
  String get widgetColorStyle => 'Color';

  @override
  String get widgetColorful => 'Course colors';

  @override
  String get widgetMonochrome => 'Monochrome';

  @override
  String get widgetDensity => 'Information density';

  @override
  String get widgetDensityStandard => 'Standard';

  @override
  String get widgetDensityCompact => 'Compact';

  @override
  String get widgetSystemAppearanceHint =>
      'On iOS 26 and later, Clear and Tinted Home Screen appearances automatically use the system glass or tint treatment.';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingStart => 'Get Started';

  @override
  String get course => 'Course';

  @override
  String get profile => 'Profile';

  @override
  String get campus => 'Campus';

  @override
  String get classroomQuery => 'Classroom Query';

  @override
  String get classroomQueryDesc =>
      'Check classroom availability and borrowing status';

  @override
  String get classroomSearchHint => 'Search classrooms, e.g. 一教A101 or A101';

  @override
  String get classroomSearchGroupFailed =>
      'Failed to load this building. Tap to retry';

  @override
  String classroomSearchGroupCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String get utilitiesSection => 'Utilities';

  @override
  String get academicSection => 'Academic';

  @override
  String get moreFeaturesTitle => 'More Features';

  @override
  String get moreFeaturesDesc => 'Create an Issue to request more features';

  @override
  String get selectCampus => 'Select Campus';

  @override
  String get selectBuilding => 'Select Building';

  @override
  String get seats => 'seats';

  @override
  String get free => 'Free';

  @override
  String get currentlyFree => 'Currently Free';

  @override
  String get inClass => 'In Class';

  @override
  String get borrowed => 'Borrowed';

  @override
  String get classroomPeriodExam => 'Exam';

  @override
  String get classroomPeriodExperiment => 'Experiment';

  @override
  String classroomTeachingWeek(int week) {
    return 'Week $week';
  }

  @override
  String classroomQueryDate(String date) {
    return 'Query Date: $date';
  }

  @override
  String get classroomCanBorrow => 'Borrowable';

  @override
  String get classroomRemark => 'Remark';

  @override
  String get period => 'Period';

  @override
  String periodN(int n) {
    return 'Period $n';
  }

  @override
  String get periodStart => 'Start';

  @override
  String get periodEnd => 'End';

  @override
  String get periodUnlimited => 'Any';

  @override
  String get clear => 'Clear';

  @override
  String get loading => 'Loading...';

  @override
  String get loadFailed => 'Load Failed';

  @override
  String get retry => 'Retry';

  @override
  String get campusNetworkRequired =>
      'This feature is only available on campus network. Please connect to campus Wi-Fi or use the school VPN.';

  @override
  String get campusNetworkRequiredAtNight =>
      'Access is restricted to campus network during 23:00-6:00. Please connect to campus Wi-Fi or use the school VPN.';

  @override
  String get softwareSetting => 'Software Setting';

  @override
  String get followSystem => 'Follow System';

  @override
  String get modifyLanguage => 'Language';

  @override
  String get current => 'Current';

  @override
  String get animationDuration => 'Duration';

  @override
  String get confirm => 'Confirm';

  @override
  String get today => 'Today';

  @override
  String currentAnimationDuration(Object value) {
    return 'Current Animation Duration: $value ms';
  }

  @override
  String get animationDurationHint =>
      'Hint: Adjust the slider to preview the animation, click Confirm to save the settings';

  @override
  String get enableDockSwitchAnimation => 'Dock Switch Animation';

  @override
  String get enableDockSwitchAnimationHint =>
      'Enable slide and fade animation when switching between Dock items';

  @override
  String get themeColor => 'Theme Color';

  @override
  String get confirmButton => 'Confirm';

  @override
  String get customizedColorHint =>
      'Customized color is generated by color seed';

  @override
  String get tips => 'Tips';

  @override
  String get resetToDefault => 'Reset to Default';

  @override
  String get themeColorModeSystem => 'System';

  @override
  String get themeColorModeBackgroundImage => 'Bg Image';

  @override
  String get themeColorModeCustom => 'Custom';

  @override
  String get themeColorModeBackgroundImageNotSet =>
      'Please set a background image first';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get themeModeLight => 'Light';

  @override
  String get themeModeDark => 'Dark';

  @override
  String get about => 'About';

  @override
  String get developmentTeam => 'Dev Team';

  @override
  String get appName => 'App Name';

  @override
  String get version => 'Version';

  @override
  String get gitTag => 'Git Tag';

  @override
  String get appDescription => 'Explore everything, all on the Bugaoshan';

  @override
  String get projectRepository => 'Repository';

  @override
  String get checkForUpdates => 'Check Updates';

  @override
  String get newVersionAvailable => 'New Version Available';

  @override
  String get newTestVersionAvailable => 'New Test Available';

  @override
  String get anotherVersionDownloading => 'Another version is downloading...';

  @override
  String stableVersion(String version) {
    return 'Stable: $version';
  }

  @override
  String previewVersion(String version) {
    return 'Preview: $version';
  }

  @override
  String get noUpdateAvailable => 'Already on Latest Version';

  @override
  String get startUpdate => 'Start Update';

  @override
  String get startUpdatePreview => 'Update to Preview';

  @override
  String get updateToLatest => 'Update to Latest';

  @override
  String get updateToStable => 'Update to Latest Stable';

  @override
  String get updateToPreview => 'Update to Latest (Include Preview)';

  @override
  String get usePreviewUpdateSource => 'Use Preview Release Source';

  @override
  String get usePreviewUpdateSourceHint =>
      'Affects only the automatic checks on the home and about pages. The developer page always checks both channels.';

  @override
  String get networkProxy => 'Network Acceleration';

  @override
  String get ghProxyMirror => 'GitHub Mirror';

  @override
  String get ghProxyMirrorHint =>
      'Download GitHub resources (app updates, academic calendar) via the gh-proxy mirror; falls back to direct connection on failure.';

  @override
  String get forceCaptchaForDownload => 'Force CAPTCHA for Download';

  @override
  String get forceCaptchaForDownloadHint =>
      'When enabled, tapping an attachment download will show the CAPTCHA dialog for testing.';

  @override
  String get captchaDialogTitle => 'Enter CAPTCHA';

  @override
  String get captchaCancelled => 'CAPTCHA cancelled';

  @override
  String get downloading => 'Downloading';

  @override
  String get updateFailed => 'Update failed';

  @override
  String notificationDownloading(int percent) {
    return 'Downloading... $percent%';
  }

  @override
  String notificationUpdateFailed(String error) {
    return 'Update failed: $error';
  }

  @override
  String get preReleaseWarning =>
      'This is a pre-release version. Use with caution.';

  @override
  String get releaseNotes => 'Release Notes';

  @override
  String get neverMind => 'Never Mind';

  @override
  String get clearAllData => 'Clear All Data';

  @override
  String get confirmMessage => 'Are you sure?';

  @override
  String get environmentInfo => 'Environment Info';

  @override
  String get devPage => 'Developer Page';

  @override
  String get viewAppLog => 'View Runtime Log';

  @override
  String get logEmpty => 'No runtime log yet.';

  @override
  String logLastEntry(String time, String level, String tag) {
    return '$level · $tag · $time';
  }

  @override
  String get scheduleSetting => 'Schedule Setting';

  @override
  String get scheduleManagement => 'Schedule Management';

  @override
  String get noSchedule => 'No schedule yet';

  @override
  String get noScheduleHint => 'Import or create a schedule to get started';

  @override
  String get addSchedule => 'Add Schedule';

  @override
  String get addCourse => 'Add Course';

  @override
  String get editCourse => 'Edit Course';

  @override
  String get deleteCourse => 'Delete Course';

  @override
  String get deleteCourseConfirm =>
      'Are you sure you want to delete this course?';

  @override
  String get courseName => 'Course Name';

  @override
  String get teacher => 'Teacher';

  @override
  String courseTeacher(String teacher) {
    return 'Instructor: $teacher';
  }

  @override
  String get location => 'Location';

  @override
  String get courseColor => 'Course Color';

  @override
  String get week => 'Week';

  @override
  String get startWeek => 'Start Week';

  @override
  String get endWeek => 'End Week';

  @override
  String get dayOfWeek => 'Day of Week';

  @override
  String get startSection => 'Start Section';

  @override
  String get endSection => 'End Section';

  @override
  String get monday => 'Mon';

  @override
  String get tuesday => 'Tue';

  @override
  String get wednesday => 'Wed';

  @override
  String get thursday => 'Thu';

  @override
  String get friday => 'Fri';

  @override
  String get saturday => 'Sat';

  @override
  String get sunday => 'Sun';

  @override
  String currentWeek(Object week) {
    return 'Week $week';
  }

  @override
  String get notStarted => 'Not Started';

  @override
  String get thisWeek => 'This week';

  @override
  String weekRange(int start, int end) {
    return 'Week $start-$end';
  }

  @override
  String get weekType => 'Week Type';

  @override
  String get everyWeek => 'Every Week';

  @override
  String get oddWeek => 'Odd Week';

  @override
  String get evenWeek => 'Even Week';

  @override
  String get customWeeksHint => 'Custom Weeks';

  @override
  String get selectAtLeastOneWeek => 'Please select at least one week';

  @override
  String get activeWeeks => 'Active Weeks';

  @override
  String weekSegments(String segments) {
    return 'Weeks $segments';
  }

  @override
  String get section => 'Sec';

  @override
  String sectionRange(int start, int end) {
    return 'Sec $start-$end';
  }

  @override
  String get sectionCount => 'Sections per Day';

  @override
  String get timeSlot => 'Time Slot';

  @override
  String get startTime => 'Start Time';

  @override
  String get endTime => 'End Time';

  @override
  String get semesterConfig => 'Semester Config';

  @override
  String get semesterName => 'Semester Name';

  @override
  String get semesterStartDate => 'Semester Start Date';

  @override
  String get setCurrentWeek => 'Set Current Week';

  @override
  String get setCurrentWeekHint =>
      'Automatically calculates the semester start date based on the current week';

  @override
  String get autoFetchCurrentWeek => 'Auto Fetch Current Week';

  @override
  String get autoFetchCurrentWeekHint =>
      'Fetch current teaching week from academic system';

  @override
  String get autoFetchCurrentWeekOnVacation =>
      'No teaching week is available during vacation. Schedule unchanged.';

  @override
  String get loginRequired =>
      'Please complete SCU Unified Identity login in the Profile page first';

  @override
  String get goToLogin => 'Go to Login';

  @override
  String get semesterEndDate => 'Semester End Date';

  @override
  String get displaySetting => 'Display Setting';

  @override
  String get courseCardSection => 'Course Card';

  @override
  String get courseGridSection => 'Course Grid';

  @override
  String get courseStyleSetting => 'Course Style';

  @override
  String get otherSection => 'Other';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsStyle => 'Style';

  @override
  String get setFont => 'Font';

  @override
  String get useGoogleFonts => 'Use Google Fonts';

  @override
  String get fontHint =>
      'Font size and weight can be adjusted in system settings';

  @override
  String get settingsDanger => 'Danger Zone';

  @override
  String get colorOpacity => 'Color Opacity';

  @override
  String get fontSize => 'Font Size';

  @override
  String get showCourseGrid => 'Show Course Grid';

  @override
  String get courseRowHeight => 'Course Row Height';

  @override
  String get backgroundImage => 'Background Image';

  @override
  String get setBackgroundImage => 'Set Background Image';

  @override
  String get extractColorFromBackgroundImage => 'Extract Color from Background';

  @override
  String get removeBackgroundImage => 'Remove Background Image';

  @override
  String get editBackgroundArea => 'Adjust Visible Area';

  @override
  String get cropEditorHint => 'Drag to reposition, pinch or scroll to zoom.';

  @override
  String get backgroundImageOpacity => 'Background Image Opacity';

  @override
  String get backgroundImageSetHint =>
      'Background image set. You can go to Theme Color to modify the theme color.';

  @override
  String get showTeacher => 'Show Teacher';

  @override
  String get showLocation => 'Show Location';

  @override
  String get showWeekend => 'Show Weekend';

  @override
  String get showNonCurrentWeekCourses => 'Show Non-Current Week Courses';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get downloadInBackground => 'Download in Background';

  @override
  String get back => 'Back';

  @override
  String get next => 'Next';

  @override
  String get customColor => 'Custom Color';

  @override
  String get timeConflict => 'Time Conflict';

  @override
  String get timeConflictMessage =>
      'The selected time slot conflicts with an existing course.';

  @override
  String get fieldRequired => 'This field is required';

  @override
  String get duplicateScheduleName => 'Schedule name already exists';

  @override
  String importNameConflictAction(Object name) {
    return 'Schedule \"$name\" already exists, please choose:';
  }

  @override
  String get importNameConflictAddSuffix => 'Import with suffix';

  @override
  String get importNameConflictUpdate => 'Update existing schedule';

  @override
  String get importAllConflictAction =>
      'Some schedule names conflict, please choose how to proceed:';

  @override
  String get importAllConflictAddSuffix => 'Add suffix to all';

  @override
  String get importAllConflictUpdate => 'Update all';

  @override
  String get importSchedule => 'Import Schedule';

  @override
  String get importFromShare => 'Import from Share';

  @override
  String get importFromJwxt => 'Import from Education System';

  @override
  String get importDataHint => 'Paste JSON data here...';

  @override
  String get importSuccess => 'Schedule imported successfully';

  @override
  String get importFailedTip =>
      'Import failed, please check data format or log back in.';

  @override
  String get importedScheduleDefaultName => 'Imported Schedule';

  @override
  String get importNameSuffix => '(Import)';

  @override
  String get defaultScheduleName => 'Default Schedule';

  @override
  String deleteScheduleConfirm(Object name) {
    return 'Are you sure you want to delete schedule \"$name\"?';
  }

  @override
  String get exportSchedule => 'Export Schedule';

  @override
  String get exportExamPlan => 'Export Exam Schedule';

  @override
  String get exportScheduleAsCopy => 'Copy to Clipboard';

  @override
  String get exportScheduleAsImage => 'Export as Image';

  @override
  String get generatingScheduleImage => 'Generating schedule image…';

  @override
  String get saveScheduleImageToGallery => 'Save to System Gallery';

  @override
  String get shareScheduleImage => 'System Share';

  @override
  String get exportScheduleAsImageFailed =>
      'Failed to generate schedule image, please try later';

  @override
  String get exportScheduleAsImageEmpty => 'No courses to export as image';

  @override
  String get scheduleImageSavedToGallery => 'Saved to system gallery';

  @override
  String get scheduleImageGalleryPermissionDenied =>
      'Gallery permission denied, cannot save';

  @override
  String get scheduleImageShareFailed => 'Share failed, please try later';

  @override
  String get exportScheduleAsIcs => 'Export to Calendar File';

  @override
  String get exportScheduleAsCopySuccess => 'Schedule data copied to clipboard';

  @override
  String get exportExamPlanAsCopySuccess =>
      'Exam schedule data copied to clipboard';

  @override
  String get exportScheduleAsCopyFailed =>
      'Copy failed, maybe you can try later';

  @override
  String get exportScheduleAsIcsTo => 'Save Calendar File to...';

  @override
  String get exportScheduleAsIcsSuccess => 'File saved successfully';

  @override
  String get exportScheduleAsIcsFailed => 'File save failed';

  @override
  String get exportScheduleAsIcsCanceled => 'File save canceled';

  @override
  String get icsTeacherLabel => 'Teacher(s)';

  @override
  String get exportScheduleAddToCalendar => 'Import to Calendar';

  @override
  String get exportScheduleAddToCalendarSuccess => 'Imported to calendar';

  @override
  String get exportScheduleAddToCalendarFailed => 'Import failed';

  @override
  String get exportScheduleAddToCalendarEmpty => 'No courses to import';

  @override
  String get exportScheduleSelectCalendar => 'Choose Calendar';

  @override
  String get exportScheduleCalendarDefault => 'Default calendar';

  @override
  String get copySuffix => ' (Copy)';

  @override
  String get notThisWeek => '[Not]';

  @override
  String actualCurrentWeek(Object week) {
    return 'Week $week';
  }

  @override
  String totalWeeksSubtitle(Object count) {
    return '$count weeks';
  }

  @override
  String get crossPeriodError => 'Cross Period Error';

  @override
  String get crossPeriodErrorMessage =>
      'A course cannot span across morning, afternoon, or evening periods.';

  @override
  String totalWeeks(Object value) {
    return 'Total Weeks: $value';
  }

  @override
  String get morning => 'Morning';

  @override
  String get afternoon => 'Afternoon';

  @override
  String get evening => 'Evening';

  @override
  String get courseDuration => 'Course Duration (mins)';

  @override
  String get breakDuration => 'Break Duration (mins)';

  @override
  String get autoSyncTime => 'Auto-calculate subsequent times';

  @override
  String get scuLogin => 'SCU Unified Identity Login';

  @override
  String get loggedIn => 'Logged In';

  @override
  String get notLoggedIn => 'Not Logged In';

  @override
  String get loginSessionExpired => 'Login Session Expired';

  @override
  String get loginSessionExpiredDesc =>
      'Your login session has expired after 1 hour. Please login again.';

  @override
  String get logout => 'Logout';

  @override
  String get logoutConfirm => 'Are you sure you want to logout?';

  @override
  String get importFromJwxtOnline => 'Online Import from JWXT';

  @override
  String get importFromJwxtOnlineHint =>
      'Automatically fetch schedule. Please login with SCU Unified Identity in the Profile page first.';

  @override
  String get importFromGraduate => 'Import from Graduate System';

  @override
  String get selectSemester => 'Select Semester';

  @override
  String get importAll => 'Import All';

  @override
  String importingProgress(int current, int total) {
    return 'Importing $current/$total...';
  }

  @override
  String get scuUnifiedAuth => 'Unified Identity Authentication';

  @override
  String get studentId => 'Student ID';

  @override
  String get studentIdHint => 'Please enter your student ID';

  @override
  String get studentIdRequired => 'Please enter your student ID';

  @override
  String get password => 'Password';

  @override
  String get passwordHint => 'Please enter your password';

  @override
  String get passwordRequired => 'Please enter your password';

  @override
  String get captcha => 'Captcha';

  @override
  String get captchaHint => 'Captcha';

  @override
  String get captchaRequired => 'Please enter the captcha';

  @override
  String get rememberPassword => 'Remember Password';

  @override
  String get autoLogin => 'Auto Login';

  @override
  String get autoLoggingIn => 'Logging in...';

  @override
  String get loginButton => 'Login';

  @override
  String get captchaNotLoaded => 'Please load the captcha first';

  @override
  String get gradesStats => 'Grade Statistics';

  @override
  String get gradesStatsDesc => 'View and analyze your academic performance';

  @override
  String get schemeScores => 'Scheme Scores';

  @override
  String get passingScores => 'Passing Scores';

  @override
  String get gradesNoData => 'No grade data';

  @override
  String get gradesRefreshFailed => 'Refresh failed, showing cached data';

  @override
  String get gradesNoPassingData => 'No passing grade data';

  @override
  String get gradesSearchHint => 'Search course name';

  @override
  String get gradesNoSearchResults => 'No matching courses found';

  @override
  String get customStats => 'Custom Stats';

  @override
  String get deselectAll => 'Deselect All';

  @override
  String get customStatsSelectHint =>
      'Select courses to calculate custom statistics';

  @override
  String selectedCount(Object count) {
    return '$count selected';
  }

  @override
  String get gradesGet => 'Fetch Grades';

  @override
  String get gpa => 'GPA';

  @override
  String get overallGpa => 'Overall GPA';

  @override
  String get earnedCredits => 'Earned Cr.';

  @override
  String get passedCount => 'Passed';

  @override
  String get failedCount => 'Failed';

  @override
  String get avgScore => 'Avg Score';

  @override
  String get requiredAvgScore => 'Required Avg';

  @override
  String get requiredCredits => 'Required Cr.';

  @override
  String get electiveCredits => 'Elective Cr.';

  @override
  String get optionalCredits => 'Optional Cr.';

  @override
  String get requiredGpa => 'Required GPA';

  @override
  String get totalPassedCount => 'Passed';

  @override
  String get termCount => 'Terms';

  @override
  String get accumulatedCredits => 'Total Credits';

  @override
  String creditUnit(Object credit) {
    return '$credit cr.';
  }

  @override
  String termPassedSummary(Object count, Object credits) {
    return '$count courses · $credits cr.';
  }

  @override
  String get sessionExpired => 'Session expired';

  @override
  String get undergradDataOnly =>
      'Undergraduate academic session unavailable. Graduate accounts: use the Graduate section under Campus. Undergraduate accounts: sign in again and retry.';

  @override
  String get trainProgram => 'Training Program';

  @override
  String get trainProgramDesc =>
      'Search training programs by college and grade';

  @override
  String get trainProgramCollege => 'College';

  @override
  String get trainProgramGrade => 'Grade';

  @override
  String get trainProgramAll => 'All';

  @override
  String get trainProgramSearch => 'Search';

  @override
  String get trainProgramNoData => 'No training program data';

  @override
  String get trainProgramMajor => 'Major';

  @override
  String get trainProgramEducationSystem => 'Education System';

  @override
  String get trainProgramDegreeType => 'Degree Type';

  @override
  String get trainProgramDetail => 'Training Program Detail';

  @override
  String get trainProgramCredits => 'Total Credits';

  @override
  String get trainProgramHours => 'Total Hours';

  @override
  String get trainProgramCourses => 'Courses';

  @override
  String get trainProgramObjective => 'Training Objective';

  @override
  String get trainProgramCourseStructure => 'Course Structure';

  @override
  String get trainProgramCourseNumber => 'Course Number';

  @override
  String get trainProgramOpenCollege => 'Offering College';

  @override
  String get trainProgramCourseType => 'Course Type';

  @override
  String get trainProgramExamType => 'Exam Type';

  @override
  String get trainProgramTeachingMethod => 'Teaching Method';

  @override
  String get trainProgramCourseHoursDetail => 'Course Hours Detail';

  @override
  String get trainProgramWeekHours => 'Weekly Hours';

  @override
  String get trainProgramActualHours => 'Practice Hours';

  @override
  String get trainProgramOpenCourse => 'Open Course';

  @override
  String get trainProgramCourseArrangement => 'Course Arrangement';

  @override
  String get trainProgramPlanName => 'Plan Name';

  @override
  String get trainProgramCourseAttribute => 'Course Attribute';

  @override
  String get trainProgramAcademicYear => 'Academic Year';

  @override
  String get trainProgramSemester => 'Semester';

  @override
  String get trainProgramExperimentHours => 'Experiment Hours';

  @override
  String get planCompletion => 'Plan Completion';

  @override
  String get planCompletionDesc =>
      'View progress of each training program module';

  @override
  String get planCompletionNoData => 'No plan completion data';

  @override
  String get planCompletionTotalEarned => 'Earned Credits';

  @override
  String get planCompletionCompleted => 'Completed';

  @override
  String get planCompletionCredits => 'Credits';

  @override
  String get planCompletionCreditsUnit => 'cr';

  @override
  String get planCompletionCourses => 'Courses';

  @override
  String get planCompletionPlanFallback => 'Training Program';

  @override
  String get planCompletionRateLimited =>
      'Too many requests, please try again later';

  @override
  String get planCompletionSearchHint => 'Search course name';

  @override
  String get planCompletionSearchTip =>
      'Enter a keyword to search courses in the training program. Tap a result to jump to its position in the program.';

  @override
  String get planCompletionSearchEmpty => 'No matching courses';

  @override
  String get ccylTitle => 'Second Classroom';

  @override
  String get ccylDesc => 'Browse activities, participate, make reservations';

  @override
  String get ccylSearchActivities => 'Activity Search';

  @override
  String get ccylMyActivities => 'My Activities';

  @override
  String get ccylOrderedActivities => 'Reserved';

  @override
  String get ccylMyCredits => 'Credit List';

  @override
  String get ccylSelect => 'Select';

  @override
  String get ccylSelectAll => 'Select All';

  @override
  String get ccylExportEmail => 'Export to Email';

  @override
  String get ccylEmailAddress => 'QQ Email';

  @override
  String get ccylEmailHint => 'Enter QQ email to receive the report';

  @override
  String get ccylSearchHint => 'Search activity name';

  @override
  String get ccylHours => 'Hours';

  @override
  String get ccylAvailable => 'Available';

  @override
  String get ccylInProgress => 'In Progress';

  @override
  String get ccylCompleted => 'Completed';

  @override
  String get ccylSubscribed => 'Subscribed';

  @override
  String get ccylSubscribe => 'Subscribe';

  @override
  String get ccylCancelSubscribe => 'Cancel Subscribe';

  @override
  String get ccylSubscribeSuccess => 'Subscribed successfully';

  @override
  String get ccylCancelSuccess => 'Subscription cancelled successfully';

  @override
  String get ccylActionFailed => 'Action failed';

  @override
  String get ccylSignUp => 'Sign Up';

  @override
  String get ccylCancelSignUp => 'Cancel Sign Up';

  @override
  String get ccylSelectScoreType => 'Select ability type to improve';

  @override
  String get ccylSignUpSuccess => 'Signed up successfully';

  @override
  String get ccylNoScoreType => 'No ability types available';

  @override
  String get ccylCurrentValue => 'Current value';

  @override
  String get ccylBindRequired =>
      'Please bind your Second Classroom account first';

  @override
  String get ccylBindTitle => 'Bind Second Classroom';

  @override
  String get ccylBindDesc =>
      'Bind your Second Classroom account to view activities';

  @override
  String get ccylDoBind => 'Bind Second Classroom';

  @override
  String get ccylBindHelp => 'Click button to bind automatically';

  @override
  String get ccylActivitySeries => 'Activity Series';

  @override
  String get ccylActivityDetail => 'Activity Detail';

  @override
  String get ccylActivityInfo => 'Activity Info';

  @override
  String get ccylTimeInfo => 'Time Info';

  @override
  String get ccylLocationInfo => 'Location Info';

  @override
  String get ccylContactInfo => 'Contact Info';

  @override
  String get ccylStarLevel => 'Star Level';

  @override
  String get ccylQuality => 'Quality';

  @override
  String get ccylScoreType => 'Score Type';

  @override
  String get ccylLiablePerson => 'Liable Person';

  @override
  String get ccylLiablePhone => 'Contact Phone';

  @override
  String get ccylLiableTeacher => 'Liable Teacher';

  @override
  String get ccylActivities => 'Activities';

  @override
  String get ccylQuota => 'Quota';

  @override
  String get ccylActivityTarget => 'Activity Target';

  @override
  String get ccylActivityTime => 'Activity Time';

  @override
  String get ccylEnrollTime => 'Enrollment Time';

  @override
  String get ccylActivityAddress => 'Activity Address';

  @override
  String get ccylContactPhone => 'Contact Phone';

  @override
  String get ccylSignIn => 'Sign In';

  @override
  String get ccylSignOut => 'Sign Out';

  @override
  String get ccylEnabled => 'Enabled';

  @override
  String get ccylDisabled => 'Disabled';

  @override
  String get ccylSeriesName => 'Series Name';

  @override
  String get ccylOrganizer => 'Organizer';

  @override
  String get ccylStatusEnrolling => 'Enrolling';

  @override
  String get ccylStatusNotStarted => 'Not Started';

  @override
  String get ccylFilter => 'Filter';

  @override
  String get ccylFilterStatus => 'Status';

  @override
  String get ccylFilterClassHour => 'Class Hours';

  @override
  String get ccylFilterLevel => 'Activity Level';

  @override
  String get ccylFilterOrganizer => 'Organizer';

  @override
  String get ccylFilterUnlimited => 'Unlimited';

  @override
  String get ccylFilterReset => 'Reset';

  @override
  String get ccylFilterApply => 'Apply';

  @override
  String get ccylFilterClear => 'Clear Filters';

  @override
  String ccylFilterMinHoursValue(int hours) {
    return '$hours+ class hours';
  }

  @override
  String get ccylFilterNoMatch => 'No activities match the filters';

  @override
  String ccylFilterLocalHint(int count) {
    return 'Status and class-hour filters apply to the $count loaded activities';
  }

  @override
  String get ccylFilterChooseOrganizer => 'Choose Organizer';

  @override
  String get ccylFilterSearchOrganizer => 'Search organizer';

  @override
  String get ccylFilterNoOrganizer => 'No matching organizer';

  @override
  String get ccylLoadMore => 'Load More';

  @override
  String get noData => 'No Data';

  @override
  String get noFreeClassrooms => 'No free classrooms right now';

  @override
  String get networkDeviceQuery => 'Network Device Query';

  @override
  String get networkDeviceQueryDesc =>
      'Query campus network account and online devices';

  @override
  String get networkDeviceUserInfo => 'User Information';

  @override
  String get networkDeviceOnlineDevices => 'Online Devices';

  @override
  String get networkDeviceDeviceId => 'Device ID';

  @override
  String get networkDeviceIp => 'IP Address';

  @override
  String get networkDeviceForceOffline => 'Force Offline';

  @override
  String get networkDeviceConfirmOffline =>
      'Are you sure you want to offline this device?';

  @override
  String get networkDeviceOperationSuccess => 'Operation successful';

  @override
  String get showPrivacyInfo => 'Show personal information';

  @override
  String get hidePrivacyInfo => 'Hide personal information';

  @override
  String get passpointTitle => 'Passive Authentication';

  @override
  String get passpointDesc =>
      'Bind device MAC to auto authenticate on campus network';

  @override
  String get passpointAddDevice => 'Add Device';

  @override
  String get passpointUserInfo => 'User Information';

  @override
  String get passpointUserGroup => 'User Group';

  @override
  String get passpointAccountState => 'Account State';

  @override
  String get passpointOnline => 'Online';

  @override
  String get passpointOffline => 'Offline';

  @override
  String get passpointMyDevices => 'My Devices';

  @override
  String get passpointExpireTime => 'Expire Time';

  @override
  String get passpointExpireLongest => 'Max 6 years';

  @override
  String get passpointExit => 'Device Exit';

  @override
  String get passpointMac => 'MAC Address';

  @override
  String get passpointCancelAuth => 'Cancel Passive Auth';

  @override
  String get passpointCancelAuthConfirm =>
      'Are you sure you want to cancel passive authentication for this device?';

  @override
  String get passpointOperationSuccess => 'Operation successful';

  @override
  String get operationFailed => 'Operation failed';

  @override
  String get passpointMacRequired => 'Please enter MAC';

  @override
  String get passpointMacInvalid => 'Invalid MAC format, need 12 hex digits';

  @override
  String get passpointExpireRequired => 'Please enter binding validity';

  @override
  String get passpointExpireInvalid => 'Validity must be between 0 and 365';

  @override
  String get passpointExpireHint => '0-365 days, 0 means max 6 years';

  @override
  String get passpointAddWarning =>
      'Note: once passive authentication is enabled, the device will auto join the campus network and dormitory traffic will be billed. Please use with caution!';

  @override
  String get captchaLoadFailed => 'Failed to load captcha';

  @override
  String get networkError => 'Network error';

  @override
  String get calendarRefreshSuccess => 'Calendar updated';

  @override
  String get invalidCaptcha => 'Invalid captcha, please try again';

  @override
  String loginFailedWillLock(int count) {
    return 'Login failed, $count more attempt(s) will lock your account';
  }

  @override
  String get loginSuccess => 'Logged in successfully';

  @override
  String get ccylBindFailed => 'Binding failed, please try again later';

  @override
  String get ccylActivityLoadFailed => 'Failed to load activity';

  @override
  String get networkOfflineFailed => 'Failed to offline device';

  @override
  String get importFailed => 'Import failed';

  @override
  String get balanceQuery => 'Electricity Query';

  @override
  String get balanceQueryDesc => 'Query lighting and AC electricity balance';

  @override
  String get electricityFee => 'Lighting';

  @override
  String get acFee => 'AC Power';

  @override
  String get balance => 'Remaining';

  @override
  String get unitKwh => 'kWh';

  @override
  String get bindRoom => 'Bind Room';

  @override
  String get bindNewRoom => 'Bind New Room';

  @override
  String get switchRoom => 'Switch Room';

  @override
  String get deleteRoom => 'Delete Room';

  @override
  String get selectUnit => 'Select Unit';

  @override
  String get stepCampus => 'Cmp';

  @override
  String get stepBuilding => 'Bld';

  @override
  String get stepUnit => 'Unit';

  @override
  String get stepInfo => 'Info';

  @override
  String get inputBindingInfo => 'Input Binding Info';

  @override
  String get cusName => 'Name';

  @override
  String get roomNumber => 'Room Number';

  @override
  String get roomNumberHint => 'Enter room number, e.g. 301C';

  @override
  String get pricePerUnit => 'Price per unit';

  @override
  String get balanceQueryNoBinding =>
      'You haven\'t bound any room yet, please bind first';

  @override
  String get balanceTrend => 'Usage Trend';

  @override
  String get balanceTrendDailyAvgCost => 'Daily Avg Cost';

  @override
  String get balanceTrendTotalCost => 'Total Cost';

  @override
  String get balanceTrendTotalKwh => 'Total Consumption';

  @override
  String get balanceTrendTotalDays => 'Statistical Days';

  @override
  String get balanceTrendCurrentPrice => 'Current Price';

  @override
  String get balanceTrendRecordCount => 'Raw Record Count';

  @override
  String get balanceTrendRecordRange => 'Record Time Range';

  @override
  String get balanceTrendSkippedRecharge => 'Skipped Recharge Segments';

  @override
  String get balanceTrendNoData =>
      'No history data yet. Refresh the page to start recording.';

  @override
  String get balanceTrendTimeRange7 => 'Last 7d';

  @override
  String get balanceTrendTimeRange30 => 'Last 30d';

  @override
  String get balanceTrendTimeRange90 => 'Last 90d';

  @override
  String get balanceTrendTimeRangeCustom => 'Custom';

  @override
  String get balanceTrendCustomStart => 'Start date';

  @override
  String get balanceTrendCustomEnd => 'End date';

  @override
  String get balanceTrendRawRecords => 'Raw Records';

  @override
  String get balanceTrendYAxisBalance => 'Balance (kWh)';

  @override
  String get balanceTrendTooltipPrice => 'Price';

  @override
  String get balanceTrendUnitYuanPerKwh => 'CNY/kWh';

  @override
  String get balanceTrendKnownRecharges => 'Matched Recharges';

  @override
  String get balanceTrendShareSync => 'Dorm Sync';

  @override
  String get balanceTrendExportGzipToggle => 'Compress with Gzip';

  @override
  String get balanceTrendExportGzipDesc =>
      'Shortens long histories; import auto-detects';

  @override
  String get balanceTrendExportJson => 'Copy Export Data';

  @override
  String get balanceTrendExportJsonDesc =>
      'Samples & order IDs/amounts only (no student ID or name)';

  @override
  String get balanceTrendImportClipboard => 'Import from Clipboard';

  @override
  String get balanceTrendImportClipboardDesc =>
      'Auto-detects plain JSON or Gzip and merges idempotently';

  @override
  String get balanceTrendClipboardEmpty =>
      'Clipboard is empty. Copy your roommate\'s exported data first.';

  @override
  String get balanceTrendReplyExport => 'Copy Reply';

  @override
  String get balanceTrendCopied => 'Copied to clipboard';

  @override
  String get balanceTrendImportSuccess => 'Import completed';

  @override
  String get balanceQuerySettings => 'Balance Query Settings';

  @override
  String get autoSampleBalanceOnLogin =>
      'Auto-collect balance details on login';

  @override
  String get autoSampleBalanceOnLoginDesc =>
      'When payment session is ready and over 2 hours since the last record, automatically query electricity and AC balances once to improve statistics';

  @override
  String get scuLoginDisclaimerPwd =>
      'When \'Remember Password\' is enabled, your password is encrypted and stored locally using system-level encryption';

  @override
  String get scuLoginDisclaimerOcr =>
      'Captcha is recognized by a local OCR model';

  @override
  String get scuLoginDisclaimerPrivacy =>
      'We do not collect any personal information';

  @override
  String get scuLoginPasswordHint =>
      'Password is the unified identity authentication password, not the academic affairs password';

  @override
  String get openSourceLicenseDesc => 'This app is open-sourced under AGPL-3.0';

  @override
  String get openSourceLicenses => 'Open-Source Licenses';

  @override
  String get academicCalendar => 'Academic Calendar';

  @override
  String get academicCalendarDesc =>
      'View SCU academic calendar and semester schedule';

  @override
  String get campusNotices => 'JWC Notices';

  @override
  String get campusNoticesDesc => 'View SCU Academic Affairs notices';

  @override
  String get campusNoticesExternalLink =>
      'This is an external page, please open in browser to view';

  @override
  String get campusNoticesOpenInBrowser => 'Open in browser';

  @override
  String campusNoticesConfirmOpenLink(String url) {
    return 'This link will open in an external browser. Continue?\n\n$url';
  }

  @override
  String get selectAcademicYear => 'Select Academic Year';

  @override
  String get userInfoLoading => 'Loading user info...';

  @override
  String get userInfoLoadFailed => 'Failed to load user info';

  @override
  String get userInfoRetry => 'Tap to retry';

  @override
  String get labelBookBorrowCount => 'Books Borrowed';

  @override
  String get labelCampusCardBalance => 'Card Balance';

  @override
  String get labelNetworkFeeBalance => 'Network Fee';

  @override
  String get customDock => 'Custom Dock';

  @override
  String get dockPreview => 'Dock Preview';

  @override
  String get resetDock => 'Reset to Default';

  @override
  String get dockResetConfirm => 'Reset dock bar to default configuration?';

  @override
  String get dockLabelCourse => 'Course';

  @override
  String get dockLabelCampus => 'Campus';

  @override
  String get dockLabelProfile => 'Profile';

  @override
  String get dockLabelGrades => 'Grades';

  @override
  String get dockLabelCcyl => 'CCYL';

  @override
  String get dockLabelPlanCompletion => 'Plan';

  @override
  String get dockLabelTrainProgram => 'Program';

  @override
  String get dockLabelClassroom => 'Classroom';

  @override
  String get dockLabelNetworkDevice => 'Network';

  @override
  String get dockLabelBalanceQuery => 'Electricity';

  @override
  String get dockLabelClassScheduleInquiry => 'Class Schedule';

  @override
  String get dockLabelAcademicCalendar => 'Calendar';

  @override
  String get fitnessTest => 'Fitness Test';

  @override
  String get fitnessTestDesc => 'Query fitness test scores and view notices';

  @override
  String get fitnessTestNotices => 'Notices';

  @override
  String get fitnessTestScores => 'Scores';

  @override
  String get fitnessTestTotalScore => 'Total Score';

  @override
  String get fitnessTestYear => 'Year';

  @override
  String get fitnessTestNoScore => 'No fitness test scores for this year';

  @override
  String get fitnessTestStudentNum => 'Student ID';

  @override
  String get fitnessTestStudentName => 'Name';

  @override
  String get fitnessTestSex => 'Sex';

  @override
  String get fitnessTestReportType => 'Report Type';

  @override
  String get fitnessTestReportStatus => 'Report Status';

  @override
  String get fitnessTestStudentYear => 'Year Level';

  @override
  String get fitnessTestBmi => 'Height/Weight';

  @override
  String get fitnessTestVitalCapacity => 'Vital Capacity';

  @override
  String get fitnessTestStandingLongJump => 'Standing Long Jump';

  @override
  String get fitnessTestSitAndReach => 'Sit and Reach';

  @override
  String get fitnessTestPullUp => 'Pull-ups';

  @override
  String get fitnessTestSitUp => 'Sit-ups';

  @override
  String get fitnessTestFiftyMeters => '50m Sprint';

  @override
  String get fitnessTestRun => '800/1000m Run';

  @override
  String get fitnessTestReadCount => 'reads';

  @override
  String get fitnessTestSticky => 'Pinned';

  @override
  String get dockLabelFitnessTest => 'Fitness';

  @override
  String get dockLabelNotice => 'Notice';

  @override
  String get dockLabelDownloads => 'Downloads';

  @override
  String get eulaTitle => 'User Agreement';

  @override
  String get eulaAgreeCheckbox =>
      'I have read and agree to the User Agreement and Privacy Policy';

  @override
  String get eulaAgree => 'Agree';

  @override
  String get eulaDisagree => 'Disagree';

  @override
  String get revokeEula => 'Revoke User Agreement';

  @override
  String get revokeEulaConfirm =>
      'After revoking, you will need to agree to the user agreement again to continue using. Are you sure?';

  @override
  String eulaAgreedVersion(String version) {
    return 'Agreed version v$version';
  }

  @override
  String get addWidgetPageTitle => 'Widget';

  @override
  String get addWidgetDesc =>
      'Add course schedule widgets to your home screen for quick access.';

  @override
  String get widgetSizeSmall => 'Small (2×2)';

  @override
  String get widgetSizeSmallDesc => 'Shows today\'s next 2 courses';

  @override
  String get widgetSizeMedium => 'Medium (4×2)';

  @override
  String get widgetSizeMediumDesc => 'Shows header and 2 course cards';

  @override
  String get widgetSizeLarge => 'Large (4×4)';

  @override
  String get widgetSizeLargeDesc => 'Shows header and up to 4 course cards';

  @override
  String get pinWidgetButton => 'Add to Home';

  @override
  String get pinWidgetSuccess => 'Widget added to home screen';

  @override
  String get pinWidgetNotSupported =>
      'Widget pinning is not supported on this device';

  @override
  String get pinWidgetRequested =>
      'Pin request sent — confirm in the system dialog to add the widget';

  @override
  String get pinWidgetFailedTitle => 'Widget Not Added';

  @override
  String get pinWidgetFailedDesc =>
      'No system confirmation dialog appeared. The request may have been blocked by a system permission (some systems require the \"Create desktop shortcuts\" permission). Please grant it in Settings and try again, or long-press an empty area of the home screen to add the widget manually.';

  @override
  String get pinWidgetOpenSettings => 'Open Settings';

  @override
  String get pinWidgetDismiss => 'Got It';

  @override
  String get pinWidgetHint =>
      'Tip: Some launchers (ColorOS, MIUI, etc.) may ignore the automatic pin request. If the widget doesn\'t appear, long-press the home screen and select \"Widgets\" to add it manually. Some systems require the \"Create desktop shortcuts\" permission to be granted.';

  @override
  String get batteryOptimizationTitle => 'Disable Battery Optimization';

  @override
  String get batteryOptimizationDesc =>
      'To ensure the widget updates reliably, please disable battery optimization for this app. This prevents the system from delaying background tasks.';

  @override
  String get batteryOptimizationButton => 'Disable Now';

  @override
  String get batteryOptimizationAlreadyDisabled =>
      'Battery optimization is already disabled';

  @override
  String get share => 'Share';

  @override
  String get saveImageToGallery => 'Save to Gallery';

  @override
  String get imageSavedToGallery => 'Saved to Gallery';

  @override
  String get imageSaveFailed => 'Failed to save image';

  @override
  String get attachments => 'Attachments';

  @override
  String get download => 'Download';

  @override
  String get downloadedAttachments => 'Downloaded Attachments';

  @override
  String get open => 'Open';

  @override
  String get delete => 'Delete';

  @override
  String get noDownloadedAttachments => 'No downloaded attachments';

  @override
  String get fileDeleted => 'File deleted';

  @override
  String get confirmDelete => 'Confirm Delete';

  @override
  String get confirmDeleteFile => 'Delete this file?';

  @override
  String deleteSelected(int count) {
    return 'Delete ($count)';
  }

  @override
  String get selectAll => 'Select All';

  @override
  String confirmDeleteSelected(int count) {
    return 'Delete $count selected file(s)?';
  }

  @override
  String get sortByTime => 'By Time';

  @override
  String get sortByName => 'By Name';

  @override
  String get sortBySize => 'By Size';

  @override
  String get searchAttachmentsHint => 'Search attachments...';

  @override
  String get openFolder => 'Open folder';

  @override
  String get openFolderFailed => 'Failed to open folder';

  @override
  String get noticeSection => 'Notices';

  @override
  String get partyNotice => 'Party Notices';

  @override
  String get partyNoticeDesc => 'SCU Party Affairs notices';

  @override
  String get tuanweiNotice => 'Youth SCU Notices';

  @override
  String get tuanweiNoticeDesc => 'SCU Youth League notices';

  @override
  String get downloadedAttachmentsDesc =>
      'Manage downloaded notice attachments';

  @override
  String get jwcTabLabel => 'Academic';

  @override
  String get xgbTabLabel => 'Party Affairs';

  @override
  String get tuanweiTabLabel => 'Youth SCU';

  @override
  String dateMonthDay(int month, int day) {
    return '$month/$day';
  }

  @override
  String get dateFormatSetting => 'Date format';

  @override
  String get holidayLabel => 'Hol';

  @override
  String get festivalLabel => 'Fes';

  @override
  String get solarTermLabel => 'Term';

  @override
  String get holidayTypeLabel => 'Holiday';

  @override
  String get festivalTypeLabel => 'Festival';

  @override
  String get solarTermTypeLabel => 'Solar Term';

  @override
  String get classScheduleInquiry => 'Class Schedule Inquiry';

  @override
  String get classScheduleInquiryDesc => 'View course schedules for each class';

  @override
  String get classScheduleInquiryNoData => 'No class data';

  @override
  String get classScheduleInquiryNoSchedule => 'No schedule data';

  @override
  String get classScheduleInquiryFilter => 'Filter';

  @override
  String get classScheduleInquirySemester => 'Semester';

  @override
  String get classScheduleInquiryGrade => 'Grade';

  @override
  String get classScheduleInquiryDepartment => 'Department';

  @override
  String get classScheduleInquirySubject => 'Major';

  @override
  String get classScheduleInquiryClass => 'Class';

  @override
  String get classScheduleInquirySearch => 'Search';

  @override
  String get classScheduleInquiryLoadMore => 'Load More';

  @override
  String holidayTotalDays(int days) {
    return '$days-day holiday';
  }

  @override
  String get dockLabelExamPlan => 'Exams';

  @override
  String get examPlan => 'Exam Schedule';

  @override
  String get examPlanDesc => 'View exam times, locations and seat numbers';

  @override
  String get examPlanNoData => 'No exam schedule available';

  @override
  String get examPlanEmptyHint =>
      'If the university has already scheduled your exams, open the SCU Service Portal and go to Academic Affairs → Undergraduate Academic System. Check for required tasks such as a safety quiz, survey, or course evaluation, then return here and tap Retry.';

  @override
  String get examPlanPrerequisiteRequired =>
      'Complete the required academic tasks to view your exam schedule';

  @override
  String get examPlanPrerequisiteSteps =>
      'In the SCU Service Portal, go to Academic Affairs → Undergraduate Academic System. Complete the required tasks, then return here and tap Retry.';

  @override
  String get examPlanOpenPortal => 'Open SCU Service Portal';

  @override
  String get examPlanPortalOpenFailed =>
      'Couldn\'t open the browser. Visit my.scu.edu.cn in your browser.';

  @override
  String get campusGridView => 'Grid View';

  @override
  String get campusGridViewDesc => 'Use grid layout for campus page';

  @override
  String get campusSearchHint => 'Search features';

  @override
  String get campusSearchResults => 'Search Results';

  @override
  String get campusNoSearchResults => 'No matching features';

  @override
  String get viewChangelog => 'Version Changelog';

  @override
  String get viewChangelogSubtitle => 'View historical version update logs';

  @override
  String get changelog => 'Changelog';

  @override
  String get unreleased => 'Unreleased';

  @override
  String get dockLabelZysc => 'Volunteer';

  @override
  String get zyscTitle => 'Volunteer Sichuan';

  @override
  String get zyscDesc => 'Browse and sign up for volunteer activities';

  @override
  String get interactiveCalendar => 'Interactive Calendar';

  @override
  String get originalCalendar => 'Official Charts';

  @override
  String get calendarImportCalendarTitle => 'SCU Academic Calendar';

  @override
  String calendarDaysRemaining(int days) {
    return '$days days left';
  }

  @override
  String calendarStartedNDaysAgo(int days) {
    return '$days days ago';
  }

  @override
  String get calendarToday => 'Today';

  @override
  String calendarCurrentWeek(int week) {
    return 'Week $week';
  }

  @override
  String calendarSemesterStart(String date) {
    return 'Semester Starts: $date';
  }

  @override
  String calendarWeeksTotal(int weeks) {
    return '$weeks weeks total';
  }

  @override
  String get calendarImportButton => 'Import to Calendar';

  @override
  String get calendarHolidayTag => 'Holiday';

  @override
  String get calendarExamTag => 'Exam';

  @override
  String get calendarStartTag => 'Start';

  @override
  String get calendarEventTag => 'Event';

  @override
  String get calendarNoEventData => 'No interactive calendar data';

  @override
  String get calendarNextEvent => 'Next Event';

  @override
  String get appIcon => 'App Icon';

  @override
  String get defaultIcon => 'Default';

  @override
  String get oldIcon => 'Old Icon';

  @override
  String get switchAppIcon => 'Switch App Icon';

  @override
  String switchAppIconConfirm(String label) {
    return 'Switch to \"$label\"? The app will restart. Continue?';
  }

  @override
  String switchAppIconConfirmWithoutRestart(String label) {
    return 'Switch to \"$label\"?';
  }

  @override
  String get defaultIconRestored => 'Restored default icon';

  @override
  String iconSwitched(String name) {
    return 'Switched to icon: $name';
  }

  @override
  String iconSwitchFailed(String error) {
    return 'Switch failed: $error';
  }

  @override
  String get iconSwitchNotSupported =>
      'Dynamic icon switching is not supported on this platform';

  @override
  String get featureNotSupported =>
      'This feature is not supported on this platform';

  @override
  String get close => 'Close';

  @override
  String get onVacation => 'On Vacation';

  @override
  String get vacationBadge => 'Vacation';

  @override
  String daysUntilVacation(int days) {
    return '$days days until vacation';
  }

  @override
  String daysUntilNextSemester(int days) {
    return '$days days until next semester classes';
  }

  @override
  String get nextSemester => 'Next Semester';

  @override
  String registrationDates(String start, String end) {
    return 'Registration: $start - $end';
  }

  @override
  String get enjoyVacation => 'Enjoy your vacation~';

  @override
  String get viewNextSemesterSchedule => 'View Next Semester Schedule';

  @override
  String get noNextSemesterSchedule => 'Next semester schedule not imported';

  @override
  String get promptSwitchSemester =>
      'The next semester is about to begin. Switch to next semester schedule?';

  @override
  String get promptSwitchSemesterTitle => 'Switch Schedule';

  @override
  String get switchSchedule => 'Switch';

  @override
  String get teamIntroTitle => 'About the Team';

  @override
  String get teamIntroDesc =>
      'The-Brotherhood-of-SCU is an unofficial open-source organization of Sichuan University, maintained by a group of SCU students who are passionate about technology and campus life. Our goal is to build practical campus tools for SCU students through open-source collaboration.';

  @override
  String get teamJoinUsTitle => 'Join Us';

  @override
  String get teamContributeDesc =>
      'We welcome all forms of contributions, including submitting Issues, providing feedback, initiating Pull Requests, or improving documentation.';

  @override
  String get teamContributeClosing =>
      'The growth of the project depends on every contributor. We look forward to your participation.';

  @override
  String get quickSetting => 'Quick Setting';

  @override
  String get presetJiangAn => 'Jiang\'an Campus (SCU)';

  @override
  String get presetWangJiangHuaXi => 'Wangjiang/Huaxi Campus (SCU)';

  @override
  String get presetScuHint =>
      'Auto-set 4-5-3 sections with corresponding times';

  @override
  String appliedPreset(String campus) {
    return 'Applied $campus time slot preset';
  }

  @override
  String roomCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString rooms',
      one: '1 room',
    );
    return '$_temp0';
  }

  @override
  String totalHours(String hours) {
    return 'Total Hours: $hours';
  }

  @override
  String get sortBy => 'Sort by';

  @override
  String get reset => 'Reset';

  @override
  String get fileType => 'File type';

  @override
  String get all => 'All';

  @override
  String get manage => 'Manage';

  @override
  String get filter => 'Filter';

  @override
  String get courseAttrRequired => 'Required';

  @override
  String get courseAttrElective => 'Elective';

  @override
  String get courseAttrOptional => 'Optional';

  @override
  String get nameLabel => 'Name';

  @override
  String get sexLabel => 'Sex';

  @override
  String get studentIdLabel => 'Student ID';

  @override
  String get identityLabel => 'Identity';

  @override
  String get emailLabel => 'Email';

  @override
  String get phoneLabel => 'Phone';

  @override
  String get collegeLabel => 'College';

  @override
  String get refresh => 'Refresh';

  @override
  String gradeSuffix(String grade) {
    return 'Grade $grade';
  }

  @override
  String campusSuffix(String campusName) {
    return '$campusName Campus';
  }

  @override
  String get examEnded => 'Ended';

  @override
  String pricePerUnitValue(String price) {
    return '$price CNY/kWh';
  }

  @override
  String get verifyFailedCheckInfo =>
      'Verification failed, please check your information';

  @override
  String get getAuthCodeFailed => 'Failed to get authorization code';

  @override
  String get addWidgetIosHint =>
      'Long press on the iOS home screen, select the Bugaoshan course widget to add';

  @override
  String get addWidgetMacHint =>
      'Click \'Edit Widgets\' in macOS Notification Center, add the Bugaoshan course widget';

  @override
  String get autoAdjustedToSunday =>
      'Automatically adjusted to Sunday of that week';

  @override
  String get goForward => 'Forward';

  @override
  String get goBack => 'Back';

  @override
  String get openInBrowser => 'Open in browser';

  @override
  String get webViewFallbackTitle => 'Open this page in your browser';

  @override
  String get webViewFallbackBody =>
      'This platform doesn\'t support an in-app web view. Please continue in your system browser.';

  @override
  String get webViewFallbackOpen => 'Open in default browser';

  @override
  String get webViewFallbackCopyLink => 'Copy link';

  @override
  String get webViewFallbackLinkCopied => 'Link copied';

  @override
  String get webViewFallbackOpenFailed =>
      'Couldn\'t open a browser. Copy the link and open it manually.';

  @override
  String get webViewFallbackCopyFailed =>
      'Couldn\'t copy the link. Please try again.';

  @override
  String get downloadComplete => 'Download complete';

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

    return 'JWXT Import $monthString-$dayString';
  }

  @override
  String get error => 'Error';

  @override
  String get dockLabelLeave => 'Service Hall';

  @override
  String get dockLabelReservation => 'Rooms';

  @override
  String get dockLabelRepair => 'Repair';

  @override
  String get repairTitle => 'Online Repair';

  @override
  String get repairDesc =>
      'Submit dorm/classroom facility repairs and track progress';

  @override
  String get repairTabSubmit => 'Submit';

  @override
  String get repairTabMyTickets => 'My Repairs';

  @override
  String get repairAddress => 'Fault Address';

  @override
  String get repairSelectAddress => 'Please select a fault address';

  @override
  String get repairProject => 'Repair Item';

  @override
  String get repairSelectProject => 'Please select a repair item';

  @override
  String get repairSelectCategory => 'Please select a category first';

  @override
  String get repairNoProjectInCategory => 'No repair items in this category';

  @override
  String get repairSelectProjectHint =>
      'Select a fault address first to load repair items';

  @override
  String get repairContent => 'Description';

  @override
  String get repairContentHint =>
      'Describe the fault in detail to help the technician bring tools';

  @override
  String get repairContentRequired => 'Please fill in the description';

  @override
  String get repairPhotos => 'Photos / Videos';

  @override
  String get repairImageUploading => 'Uploading image…';

  @override
  String get repairSchedule => 'Expected Repair Time';

  @override
  String get repairAllowNoOne => 'Allow repair when no one is home';

  @override
  String get repairBookDate => 'Select Date';

  @override
  String get repairBookTime => 'Select Time Slot';

  @override
  String get repairNotSelected => 'Not selected';

  @override
  String get repairNoBookDate => 'No available booking dates';

  @override
  String get repairNoBookTime => 'No available time slots for this date';

  @override
  String get repairSubmit => 'Submit Repair';

  @override
  String get repairSubmitSuccess => 'Repair submitted successfully';

  @override
  String get repairSubmitFailed => 'Failed to submit repair, please try again';

  @override
  String get repairTicket => 'Repair Ticket';

  @override
  String get repairArea => 'Fault Location';

  @override
  String get repairAddAddress => 'Add Address';

  @override
  String get repairSelectArea => 'Select Area';

  @override
  String get repairAddressDetail => 'Detailed Address';

  @override
  String get repairAddressDetailRequired =>
      'Please fill in the detailed address';

  @override
  String get repairPhoneRequired => 'Please fill in the phone number';

  @override
  String get repairPhoneInvalid => 'Invalid phone number format';

  @override
  String get repairAddressSaved => 'Address saved';

  @override
  String get repairImageTypeInvalid => 'Only JPG/PNG/HEIC images are supported';

  @override
  String get repairImageTooLarge => 'Image must be smaller than 10MB';

  @override
  String get repairDetail => 'Repair Detail';

  @override
  String get repairServiceUnit => 'Service Unit';

  @override
  String get repairPayType => 'Charge Type';

  @override
  String get repairProgress => 'Repair Progress';

  @override
  String get repairWithdraw => 'Withdraw Repair';

  @override
  String get repairWithdrawConfirm => 'Withdraw this repair ticket?';

  @override
  String get repairWithdrawSuccess => 'Repair withdrawn';

  @override
  String get repairWithdrawFailed => 'Withdraw failed, please try again later';

  @override
  String get repairEvaluate => 'Evaluate Repair';

  @override
  String get repairEvaluateHint => 'Write your review (optional)';

  @override
  String get repairEvaluateSuccess => 'Evaluation submitted';

  @override
  String get repairEvaluated => 'Evaluated';

  @override
  String get repairWithdrawn => 'Withdrawn';

  @override
  String get repairEvaluateFailed =>
      'Evaluation failed, please try again later';

  @override
  String get serviceHallTitle => 'Service Hall';

  @override
  String get serviceFormSourceFailed => 'Some form data could not be loaded.';

  @override
  String serviceFormFileCount(int count) {
    return 'Up to $count files';
  }

  @override
  String serviceFormFileSize(int size) {
    return 'Up to $size MB each';
  }

  @override
  String serviceFormFileInvalid(String hint) {
    return 'File does not meet the requirements. $hint';
  }

  @override
  String get serviceFormAddFile => 'Add file';

  @override
  String serviceFormInvalid(String label) {
    return 'Check $label';
  }

  @override
  String serviceFormDateRange(String label) {
    return 'Select a date within the allowed range for $label';
  }

  @override
  String get serviceFormUnsupportedField =>
      'This field or rule requires the university website';

  @override
  String get serviceHallPreviewHint =>
      'This form is read-only in the app. Complete and submit it on the university website.';

  @override
  String get serviceHallOpenOfficial => 'Open university service hall';

  @override
  String get serviceHallNoForms =>
      'No forms are currently available to this account.';

  @override
  String get serviceHallUnavailable => 'Temporarily unavailable';

  @override
  String get serviceFormDisabled =>
      'This service is currently unavailable. Return to the service hall and refresh the list.';

  @override
  String get serviceHallMyAppsTitle => 'My Applications';

  @override
  String get serviceHallMyAppsDesc => 'View your submitted applications';

  @override
  String serviceFormRequired(String label) {
    return 'Please fill in $label';
  }

  @override
  String get serviceFormSchemaFailed =>
      'Failed to load the form. Please retry later.';

  @override
  String get serviceFormSelectHint => 'Please select';

  @override
  String get serviceApproverDialogTitle => 'Select approvers';

  @override
  String serviceApproverNodeFallback(int index) {
    return 'Node $index';
  }

  @override
  String serviceApproverRequired(String name) {
    return 'Select an approver for $name first';
  }

  @override
  String serviceApproverMinSelection(String name, int count) {
    return 'Select at least $count approvers for $name';
  }

  @override
  String get serviceApproverSms => 'Send an SMS to the handler';

  @override
  String get serviceApproverBackToEdit => 'Back to edit';

  @override
  String get serviceApproverConfirmSubmit => 'Confirm and submit';

  @override
  String get leaveDesc => 'Complete campus forms and view your applications';

  @override
  String get reservationTitle => 'Room Reservation';

  @override
  String get reservationDesc => 'Check free slots of Wangjiang activity rooms';

  @override
  String get reservationChooseRoom => 'Choose a room';

  @override
  String get reservationAvailability => 'Free slots';

  @override
  String get reservationTimeColumn => 'Time';

  @override
  String get reservationNoResources => 'No rooms available';

  @override
  String get reservationNoSlots => 'No bookable slots in this range';

  @override
  String get reservationSessionExpired =>
      'The reservation session is missing or expired. Please sign in with the unified identity first.';

  @override
  String get reservationPreviousWeek => 'Previous 7 days';

  @override
  String get reservationBackToToday => 'Back to today';

  @override
  String get reservationScrollLeft => 'Scroll left for more rooms';

  @override
  String get reservationScrollRight => 'Scroll right for more rooms';

  @override
  String get reservationNextWeek => 'Next 7 days';

  @override
  String reservationRemaining(int count) {
    return '$count left';
  }

  @override
  String get reservationStatusAvailable => 'Available';

  @override
  String get reservationStatusFull => 'Full';

  @override
  String get reservationStatusUnavailable => 'Unavailable';

  @override
  String get reservationNeedsApproval => 'Approval required';

  @override
  String reservationDailyLimit(int count) {
    return 'Up to $count slots per day';
  }

  @override
  String get reservationGoOfficial => 'Book on the official page';

  @override
  String get reservationLaunchButton => 'Book selected slots';

  @override
  String get reservationLaunchConfirmTitle => 'Confirm booking';

  @override
  String get reservationPeopleNumber => 'People';

  @override
  String get reservationLaunchSubmit => 'Book';

  @override
  String get reservationLaunchSuccess => 'Booked successfully';

  @override
  String get reservationLaunchProcessTitle => 'Booking submitted';

  @override
  String get reservationLaunchProcessBody =>
      'The booking has been created. This room requires approval — please continue the application process; the booking takes effect after approval.';

  @override
  String get reservationOpenProcess => 'Open application';

  @override
  String get reservationApplyPendingBody =>
      'This account already has a pending booking. Please submit or cancel it under \"My reservations\" on the official page before making a new one.';

  @override
  String reservationDailyLimitReached(int count) {
    return 'Up to $count slots per day for this room';
  }

  @override
  String get reservationClearSelection => 'Clear selected slots';

  @override
  String get reservationApplyPendingTitle => 'Pending booking exists';

  @override
  String get reservationLaunchFailedGeneric =>
      'Booking failed, please try again later';

  @override
  String get reservationMyAppointments => 'My reservations';

  @override
  String get reservationMyAppointmentsEmpty => 'No reservations yet';

  @override
  String get reservationMyAppointmentsError =>
      'Failed to load reservations, please retry';

  @override
  String get reservationStatusPendingApply => 'Pending application';

  @override
  String get reservationStatusReviewing => 'Under review';

  @override
  String get reservationStatusBooked => 'Booked';

  @override
  String get reservationStatusCheckInPending => 'Awaiting check-in';

  @override
  String get reservationStatusClosed => 'Closed';

  @override
  String get reservationCancel => 'Cancel reservation';

  @override
  String get reservationCancelConfirm =>
      'Cancel this reservation? The slot is released immediately.';

  @override
  String get reservationCancelSuccess => 'Cancelled';

  @override
  String get leaveMyApplications => 'My Requests';

  @override
  String get leaveSubmit => 'Submit';

  @override
  String get leaveEndAfterStart => 'End time must be after start time';

  @override
  String get leaveSubmitSuccess => 'Application submitted';

  @override
  String get leaveSubmitFailed => 'Failed to submit. Please try again.';

  @override
  String get leaveInfo => 'Prefilled information';

  @override
  String get leaveAttachmentHint => 'Optional: upload 1-3 images as proof';

  @override
  String get leaveAttachmentAdd => 'Add Image';

  @override
  String get regionProvince => 'Province';

  @override
  String get regionCity => 'City';

  @override
  String get regionArea => 'District';

  @override
  String get regionSelectHint => 'Select';

  @override
  String get regionDetailHint => 'Detailed address (street, building no.)';

  @override
  String get regionPickProvince => 'Select Province';

  @override
  String get regionPickCity => 'Select City';

  @override
  String get regionPickArea => 'Select District';

  @override
  String get leaveNoApplications => 'No applications yet';

  @override
  String get leaveSubmitTime => 'Submitted';

  @override
  String get leaveStatusProcessing => 'Processing';

  @override
  String get leaveStatusDraft => 'Draft';

  @override
  String get leaveStatusDone => 'Done';

  @override
  String get graduateGrades => 'Graduate Grades';

  @override
  String get graduateGradesDesc => 'View graduate course grades';

  @override
  String get graduateGradesEmpty => 'No graduate grades yet';

  @override
  String get graduateGradesStats => 'Grade Summary';

  @override
  String get graduateStatsCourseCount => 'Courses';

  @override
  String get graduateStatsTotalCredit => 'Total Credits';

  @override
  String get graduateStatsAverage => 'Weighted Avg';

  @override
  String get graduateStatsPassRate => 'Pass Rate';

  @override
  String get graduateTrainPlan => 'Training Progress';

  @override
  String get graduateTrainPlanDesc => 'View your graduate training progress';

  @override
  String get graduateScheduleImport => 'Import Schedule';

  @override
  String get graduateScheduleImportDesc => 'Import the graduate schedule';

  @override
  String get graduateScheduleImportName => 'Graduate Timetable';

  @override
  String get graduateScheduleImportFound => 'Courses detected';

  @override
  String get graduateScheduleImportWaiting =>
      'Waiting for timetable data — sign in below and open the timetable';

  @override
  String get graduateScheduleImportEmpty =>
      'Data captured but no courses recognised — try switching weeks on the page';

  @override
  String get graduateScheduleImportAction => 'Import to timetable';

  @override
  String get graduateScheduleImportOverwriteTitle =>
      'Overwrite the existing schedule?';

  @override
  String graduateScheduleImportOverwriteBody(String name) {
    return 'A schedule named \"$name\" already exists. Continuing will clear and replace all of its courses.';
  }

  @override
  String graduateScheduleImportDoneTo(String name) {
    return 'Timetable imported — switched to \"$name\"';
  }

  @override
  String get graduateScheduleImportFailed => 'Import failed, please try again';

  @override
  String get graduateScheduleImportNoWebView =>
      'Direct connection failed and this platform has no in-app web fallback. Check your network and retry, or import on Android, iOS or desktop.';

  @override
  String get graduateScheduleImportRetryDirect => 'I have signed in, retry';

  @override
  String get graduateScheduleImportSessionExpired =>
      'The graduate system session is missing or expired — sign in with SCU Unified Identity first';

  @override
  String get graduateScheduleImportGoLogin => 'Go to login';

  @override
  String get graduateScheduleImportEmergencyCapture =>
      'Emergency web capture (when direct connection is unavailable)';

  @override
  String get graduateTrainPlanEmpty => 'No training progress data';

  @override
  String get graduateTrainPlanProgress => 'Progress';

  @override
  String graduateTrainPlanCreditText(String completed, String requiredCredit) {
    return '$completed / $requiredCredit credits earned';
  }

  @override
  String graduateTrainPlanModuleCredit(
    String completed,
    String requiredCredit,
  ) {
    return '$completed / $requiredCredit credits earned';
  }

  @override
  String get graduateTrainPlanNoCourses => 'No courses in this module';

  @override
  String get userManual => 'User Manual';

  @override
  String get officialWebsite => 'Website';

  @override
  String get showCourseWeeks => 'Show Course Weeks';

  @override
  String get copyCourseTitle => 'New Copy';

  @override
  String get copyCourseSave => 'Save Copy';

  @override
  String get resetPassword => 'Reset Password';

  @override
  String get resetPasswordStepAccount => 'Account';

  @override
  String get resetPasswordStepVerify => 'Verification';

  @override
  String get resetPasswordStepReset => 'New Password';

  @override
  String get resetPasswordNext => 'Next';

  @override
  String get resetPasswordChooseMethod =>
      'You are resetting your login password. Choose a verification method:';

  @override
  String get resetPasswordViaSms => 'Via SMS';

  @override
  String resetPasswordSmsTip(String phone) {
    return 'A verification code will be sent via SMS to your phone $phone';
  }

  @override
  String get resetPasswordViaEmail => 'Via Email';

  @override
  String resetPasswordEmailTip(String email) {
    return 'A verification code will be sent via email to $email';
  }

  @override
  String get resetPasswordSendCode => 'Send Code';

  @override
  String resetPasswordResendAfter(int seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get resetPasswordCodeRequired =>
      'Please enter the 6-digit verification code';

  @override
  String get resetPasswordNewPasswordLabel => 'New Password';

  @override
  String get resetPasswordConfirmPasswordLabel => 'Confirm Password';

  @override
  String get resetPasswordPasswordMismatch => 'Passwords do not match';

  @override
  String get resetPasswordPolicyTip =>
      'Password must be at least 8 characters and contain upper/lower case letters, digits and special characters';

  @override
  String get resetPasswordPolicyInvalid =>
      'Password does not meet the requirements';

  @override
  String get resetPasswordSubmit => 'Confirm';

  @override
  String get resetPasswordSuccess =>
      'Password reset successfully. Please log in with your new password.';

  @override
  String get resetPasswordBackToLogin => 'Back to Login';

  @override
  String get dockLabelCourseCurriculum => 'Course Table';

  @override
  String get courseCurriculum => 'Course Curriculum';

  @override
  String get courseCurriculumDesc => 'View schedules for each course section';

  @override
  String get courseCurriculumNoData => 'No course data';

  @override
  String get courseCurriculumNoSchedule => 'No schedule data';

  @override
  String get courseCurriculumFilter => 'Filter';

  @override
  String get courseCurriculumSemester => 'Semester';

  @override
  String get courseCurriculumDepartment => 'Department';

  @override
  String get courseCurriculumCategory => 'Course Category';

  @override
  String get courseCurriculumCourseName => 'Course Name';

  @override
  String get courseCurriculumCourseCode => 'Course Code';

  @override
  String get courseCurriculumCourseSeq => 'Course Seq';

  @override
  String get courseCurriculumSearch => 'Search';

  @override
  String get courseCurriculumLoadMore => 'Load More';

  @override
  String get reminderHostProbeTitle => 'Host notification probe';

  @override
  String get reminderHostProbeSubtitle =>
      'Schedules one notification N seconds from now through the real pipeline, so you can verify the host actually delivers it.';

  @override
  String get reminderHostProbeAction => 'Fire in 15s';

  @override
  String get reminderHostProbeSent =>
      'Scheduled. Lock the screen to see the banner.';

  @override
  String get reminderHostProbeDenied =>
      'Notification permission denied — grant it in system settings first.';

  @override
  String get reminderHostProbeFailed => 'Scheduling failed';

  @override
  String get reminderHostProbePermissionTitle => 'Notification permission';

  @override
  String get reminderHostProbePermissionUnknown => 'Checking…';

  @override
  String get reminderHostProbePermissionAuthorized => 'Authorized';

  @override
  String get reminderHostProbePermissionProvisional =>
      'Provisional (quiet delivery)';

  @override
  String get reminderHostProbePermissionEphemeral =>
      'Ephemeral (temporary authorization)';

  @override
  String get reminderHostProbePermissionDeniedLabel =>
      'Denied in system settings';

  @override
  String get reminderHostProbePermissionNotDetermined => 'Not requested yet';

  @override
  String get reminderHostProbePermissionUnsupported =>
      'Unsupported on this platform';

  @override
  String get reminderHostProbeRequestPermission => 'Request';

  @override
  String get reminderHostProbeOpenSettings => 'Open Settings';

  @override
  String get reminderHostProbeOpenSettingsFailed =>
      'Could not open system settings';

  @override
  String get reminderHostProbePermissionGranted =>
      'Notification permission granted';

  @override
  String get reminderHostProbePermissionDenied => 'Permission denied';

  @override
  String get reminderProbeTitle => '课表提醒探针';

  @override
  String get reminderProbeBody => '这是一条 15 秒后触发的测试提醒';

  @override
  String get reminderPlanEmpty => 'No plan generated yet';

  @override
  String reminderPlanSummary(int count, String end) {
    return '$count reminders, window ends $end';
  }

  @override
  String reminderPlanDropped(int count) {
    return '$count dropped by the platform pending limit';
  }

  @override
  String reminderPlanPending(int count) {
    return 'System has $count registered';
  }

  @override
  String reminderStatusScheduled(Object count, Object end) {
    return '$count reminders scheduled, window ends $end';
  }

  @override
  String reminderStatusPending(Object count) {
    return 'The system has $count registered';
  }

  @override
  String reminderStatusDropped(Object count) {
    return '$count dropped by the platform limit';
  }

  @override
  String reminderStatusError(Object error) {
    return 'Scheduling failed: $error';
  }

  @override
  String reminderLeadMinutes(Object count) {
    return '$count min';
  }

  @override
  String get reminderSettingsTitle => 'Notifications & Reminders';

  @override
  String get reminderMasterSwitch => 'Reminders';

  @override
  String get reminderMasterSwitchHint =>
      'Turn off to cancel every scheduled reminder';

  @override
  String get reminderCourseSection => 'Class reminders';

  @override
  String get reminderLeadTime => 'Remind me before class';

  @override
  String get reminderLeadTimeHint => 'How early should a class reminder fire?';

  @override
  String get reminderLeadTimeMultiHint =>
      'You can pick more than one. Each adds a separate notification.';

  @override
  String get reminderQuietSection => 'Quiet hours';

  @override
  String get reminderQuietEnabled => 'Quiet hours';

  @override
  String get reminderQuietStart => 'From';

  @override
  String get reminderQuietEnd => 'To';

  @override
  String get reminderStatusSection => 'Scheduling status';

  @override
  String get reminderStatusEmpty => 'No plan generated yet';

  @override
  String get reminderStatusNoUpcoming => 'No upcoming reminders in this window';

  @override
  String get reminderStatusRefresh => 'Reschedule now';

  @override
  String get reminderPermissionTitle => 'Notifications are off';

  @override
  String get reminderPermissionDeniedHint =>
      'You denied the permission earlier, so iOS will not ask again. Enable it in system settings.';

  @override
  String get reminderPermissionNotDeterminedHint =>
      'Grant the permission so reminders can reach you.';

  @override
  String get reminderPermissionUnsupportedHint =>
      'This platform does not support local reminders.';

  @override
  String get reminderPermissionRequest => 'Allow';

  @override
  String get reminderPermissionOpenSettings => 'Open Settings';

  @override
  String get reminderPermissionOpenFailed => 'Could not open system settings';

  @override
  String get reminderPermissionGrantedToast =>
      'Notification permission granted';

  @override
  String get reminderPermissionDeniedToast => 'Permission denied';

  @override
  String get reminderPermissionFailed => 'Permission request failed';

  @override
  String get reminderPrivacyHint =>
      'Lock-screen reminders also follow the Show Teacher switch under Course Style: turn it off there and the teacher\'s name won\'t appear in reminders.';

  @override
  String get reminderPlanCopy => 'Copy plan JSON';

  @override
  String get reminderPlanCopied => 'Copied';

  @override
  String get reminderPlanFailed => 'Plan serialization failed';

  @override
  String get liveActivityProbeTitle => 'Live Activity probe';

  @override
  String get liveActivityProbeOriginTitle => 'Origin Island probe';

  @override
  String get liveActivityProbeOriginAction => 'Start Origin Island sample';

  @override
  String get liveActivityProbeMagicTitle => 'Magic Capsule probe';

  @override
  String get liveActivityProbeMagicAction => 'Start Magic Capsule sample';

  @override
  String get liveActivityProbeMagicStarted =>
      'Started. Press the Home button — the Magic Capsule should appear at the top of the screen.';

  @override
  String get liveActivityProbeNativeTitle => 'Live notification probe';

  @override
  String get liveActivityProbeNativeAction => 'Start live notification sample';

  @override
  String get liveActivityProbeNativeStarted =>
      'Started. Return to the home screen — the system\'s live notification should appear in the status bar.';

  @override
  String liveActivityProbeSubtitle(Object minutes) {
    return 'Starts a Live Activity for a sample course that ends $minutes minutes from now. Live Activities can only be started while the app is in the foreground.';
  }

  @override
  String get liveActivityProbeDurationLabel => 'Sample duration';

  @override
  String get liveActivityProbeDurationUnit => 'min';

  @override
  String get liveActivityProbeDurationInvalid =>
      'Enter a whole number of minutes between 1 and 600.';

  @override
  String get liveActivityProbeRunning => 'Starting…';

  @override
  String get liveActivityProbeAction => 'Start sample';

  @override
  String get liveActivityProbeStarted =>
      'Started. Press the Home button — the Dynamic Island should appear.';

  @override
  String get liveActivityProbeOriginStarted =>
      'Started. Press the Home button — the Origin Island should appear.';

  @override
  String get liveActivityProbeEnded => 'Sample Live Activity ended';

  @override
  String get liveActivityProbeEndAction => 'End sample';

  @override
  String get liveActivityProbeFailed => 'Failed to start';

  @override
  String get liveActivityProbeUnsupported =>
      'This device or system does not support Live Activities (requires iOS 16.1+).';

  @override
  String get liveActivityProbeUnsupportedAndroid =>
      'Live notifications are unavailable on this device or system (system support and notification permission are required).';

  @override
  String get liveActivityProbeNotAuthorized =>
      'Live Activities are turned off in system settings.';

  @override
  String get liveActivityProbeForegroundRequired =>
      'Live Activities can only be started while the app is in the foreground.';

  @override
  String get liveActivityProbeSampleCourse => 'Sample Course';

  @override
  String get liveActivityProbeSampleLocation => 'Building C · Room 407';

  @override
  String get liveActivityProbeSampleNext => 'Linear Algebra';

  @override
  String get liveActivityProbeCourseNameLabel => 'Course name';

  @override
  String get liveActivityProbeLocationLabel => 'Course location';

  @override
  String get liveActivityProbeNextCourseNameLabel => 'Next course name';

  @override
  String get liveActivityProbeCourseNameRequired => 'Enter a course name.';

  @override
  String get liveActivityProbeEndNowAction => 'End now';

  @override
  String get liveActivityProbeStatusTitle => 'Live Activity status';

  @override
  String get liveActivityProbeStatusSupported => 'Supported and enabled';

  @override
  String get liveActivityProbeStatusUnsupported => 'Not supported / disabled';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get legalInfo => 'Legal Information';

  @override
  String get supportAndHelp => 'Support & Help';

  @override
  String get docLoadFailed => 'Failed to load document';

  @override
  String get logPersistenceSwitch => 'Keep diagnostic logs on device';

  @override
  String get runtimeLogs => 'Runtime logs';

  @override
  String get logCopyAll => 'Copy all';

  @override
  String get logSaveShare => 'Save and share';

  @override
  String get logCopyFolderPath => 'Copy log folder path';

  @override
  String get logOpenFolder => 'Open log folder';

  @override
  String get logClearMemory => 'Clear memory logs';

  @override
  String get logAll => 'All';

  @override
  String get logAuthentication => 'Authentication';

  @override
  String get logBusinessErrors => 'Business errors';

  @override
  String get logAllTags => 'All tags';

  @override
  String get logNoMatches => 'No matching logs';

  @override
  String get logCategoryAuthentication => 'Authentication';

  @override
  String get logCategoryBusiness => 'Business';

  @override
  String get logStackTrace => 'Stack trace';

  @override
  String get logCopied => 'Logs copied to clipboard';

  @override
  String get logCopyFailed => 'Could not copy logs';

  @override
  String get logShared => 'Log snapshot exported';

  @override
  String get logSaveFailed => 'Could not save logs';

  @override
  String get logShareFailed =>
      'Could not share logs. The saved snapshot is still available.';

  @override
  String get logClearTitle => 'Clear logs in memory?';

  @override
  String get logClearHint =>
      'Only logs from the current process will be cleared. Saved log files are kept.';

  @override
  String get logPersistenceOff =>
      'Logs stay in memory and are lost when the app closes';

  @override
  String get logPersistenceActive =>
      'Warnings and errors are saved (about 6 MB)';

  @override
  String get logPersistenceRetryHint =>
      'Turn this off and on to retry. If it still fails, check available storage.';

  @override
  String logPersistenceUnavailable(String reason) {
    return 'Log file writing is unavailable$reason';
  }

  @override
  String logDroppedEntries(int count) {
    return 'Queued log entries dropped: $count';
  }

  @override
  String logDirectoryCopied(String path) {
    return 'Folder path copied: $path\nUse Save and share to export logs.';
  }

  @override
  String logSaved(String path) {
    return 'Log snapshot saved to: $path';
  }

  @override
  String get logDirectoryOpenFailed => 'Could not open the log folder';

  @override
  String get logStartupTitle => 'Bugaoshan could not start';

  @override
  String get logCopy => 'Copy logs';

  @override
  String get logSave => 'Save logs';

  @override
  String get logShare => 'Share logs';

  @override
  String get cloudPrintTitle => 'Library print & scan';

  @override
  String get cloudPrintDock => 'Cloud print';

  @override
  String get cloudPrintDesc =>
      'Batch upload documents, manage print jobs and download scans';

  @override
  String get cloudPrintQueue => 'Upload queue';

  @override
  String get cloudPrintJobs => 'Print jobs';

  @override
  String get cloudPrintScans => 'Scans';

  @override
  String get cloudPrintChoose => 'Add files';

  @override
  String get cloudPrintSettings => 'Default print settings';

  @override
  String get cloudPrintSharedSettings => 'Default print settings';

  @override
  String get cloudPrintFileSettings => 'File print settings';

  @override
  String get cloudPrintEmptyQueue => 'Choose one or more documents to start';

  @override
  String get cloudPrintHint =>
      'Uploads create print jobs. Confirm printing with your campus card at a library terminal.';

  @override
  String get cloudPrintScanHint =>
      'Scan at a library machine first. Your scanned files will appear here for download and sharing.';

  @override
  String get cloudPrintScanEmpty => 'No scanned documents';

  @override
  String get cloudPrintJobsEmpty => 'No print jobs';

  @override
  String get cloudPrintLoadFailed =>
      'Could not load the list. Refresh to try again.';

  @override
  String cloudPrintSelection(int added, int duplicates, int invalid) {
    return 'Added $added; duplicates skipped: $duplicates; unreadable or unsupported: $invalid';
  }

  @override
  String cloudPrintStart(int count) {
    return 'Upload pending ($count)';
  }

  @override
  String get cloudPrintStop => 'Stop uploading';

  @override
  String get cloudPrintStopping => 'Stopping after this file';

  @override
  String get cloudPrintRetryFailed => 'Requeue failed files';

  @override
  String get cloudPrintClearFinished => 'Clear list';

  @override
  String get cloudPrintPending => 'Ready to upload';

  @override
  String cloudPrintUploading(int percent) {
    return 'Uploading $percent%';
  }

  @override
  String get cloudPrintProcessing => 'Processing document…';

  @override
  String get cloudPrintUploaded => 'Uploaded';

  @override
  String get cloudPrintFailed => 'Upload failed';

  @override
  String get cloudPrintUncertain => 'Check whether a job was created';

  @override
  String get cloudPrintVerify => 'Check print jobs';

  @override
  String get cloudPrintVerificationPending =>
      'Upload accepted; verify the job in Print jobs before uploading again.';

  @override
  String get cloudPrintDuplicatePending =>
      'A duplicate file was detected. Check it in Print jobs.';

  @override
  String get cloudPrintRequeue => 'Upload again';

  @override
  String get cloudPrintMissingConfirm => 'I checked: no job was created';

  @override
  String get cloudPrintMissingHint =>
      'Only requeue after checking Print jobs and confirming this document is missing. Uploading again may create a duplicate job.';

  @override
  String get cloudPrintFailureAuth =>
      'The session expired before submission. Sign in again before retrying.';

  @override
  String get cloudPrintFailureSize =>
      'The server rejected this file because it is too large.';

  @override
  String get cloudPrintFailureRequest =>
      'Check the file and network, then upload it again.';

  @override
  String get cloudPrintRemove => 'Remove from upload queue';

  @override
  String get cloudPrintColor => 'Color';

  @override
  String get cloudPrintMono => 'Black & white';

  @override
  String get cloudPrintFullColor => 'Color';

  @override
  String get cloudPrintPaper => 'Paper';

  @override
  String get cloudPrintOriginal => 'Original size';

  @override
  String get cloudPrintDuplex => 'Sides';

  @override
  String get cloudPrintLongEdge => 'Duplex, long edge';

  @override
  String get cloudPrintShortEdge => 'Duplex, short edge';

  @override
  String get cloudPrintSimplex => 'Single-sided';

  @override
  String get cloudPrintCopies => 'Copies';

  @override
  String get cloudPrintPages => 'Pages';

  @override
  String get cloudPrintPagesHint => 'Blank: all pages; or 2, 2-5';

  @override
  String get cloudPrintAllPages => 'All pages';

  @override
  String get cloudPrintInvalidCopies => 'Enter a positive number of copies';

  @override
  String get cloudPrintInvalidPages =>
      'Enter one page or a continuous range such as 2-5';

  @override
  String cloudPrintSummary(int copies, String pages) {
    return '$copies copies · $pages';
  }

  @override
  String cloudPrintJobInfo(int pages, int copies) {
    return '$pages pages · $copies copies';
  }

  @override
  String cloudPrintJobCreated(String date, String time) {
    return '$date $time';
  }

  @override
  String get cloudPrintPreview => 'Preview';

  @override
  String cloudPrintPreviewPage(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String get cloudPrintPreviewFailed => 'Preview failed. Please try again.';

  @override
  String get cloudPrintDelete => 'Delete job';

  @override
  String cloudPrintDeleteConfirm(String name) {
    return 'Delete \"$name\"? You will need to upload it again to print.';
  }

  @override
  String get cloudPrintSelectAll => 'Select all';

  @override
  String cloudPrintDeleteSelected(int count) {
    return 'Delete selected ($count)';
  }

  @override
  String cloudPrintDeleteSelectedConfirm(int count) {
    return 'Delete $count selected item(s)? You will need to upload them again to print.';
  }

  @override
  String cloudPrintScanDeleteConfirm(String name) {
    return 'Delete the scan record for “$name”? Files already downloaded are not affected.';
  }

  @override
  String cloudPrintScanDeleteSelectedConfirm(int count) {
    return 'Delete $count selected scan record(s)? Files already downloaded are not affected.';
  }

  @override
  String cloudPrintDeletedCount(int count) {
    return 'Deleted $count item(s)';
  }

  @override
  String cloudPrintDeletePartial(int deleted, int failed) {
    return 'Deleted $deleted, $failed failed. Please retry.';
  }

  @override
  String get cloudPrintCleanExpired => 'Clean up expired';

  @override
  String cloudPrintCleanExpiredConfirm(int count) {
    return 'Delete $count expired scan record(s)?';
  }

  @override
  String get cloudPrintDownloadSelected => 'Download selected';

  @override
  String get cloudPrintShareSelected => 'Share selected';

  @override
  String get cloudPrintDownload => 'Download';

  @override
  String get cloudPrintShare => 'Share';

  @override
  String get cloudPrintScanExpired => 'Expired';

  @override
  String get cloudPrintDownloadFailed =>
      'Download failed. You can retry the failed files.';

  @override
  String get cloudPrintDownloadDone =>
      'Download finished. Completed files can be opened or shared.';

  @override
  String get cloudPrintOpenFailed =>
      'Could not open the file. Try sharing it to another app.';

  @override
  String get cloudPrintShareFailed =>
      'Could not share the files. Downloaded copies are kept.';

  @override
  String get cloudPrintPickFailed =>
      'Could not select files. Please try again.';

  @override
  String get dockLabelCcfddl => 'CCFDDL';

  @override
  String get ccfddlTitle => 'CCFDDL Deadlines';

  @override
  String get ccfddlDesc =>
      'Track CS conference submission countdowns, CCF/CORE rankings, and acceptance rates';

  @override
  String get ccfddlTabUpcoming => 'Upcoming';

  @override
  String get ccfddlTabAll => 'All Venues';

  @override
  String get ccfddlTabFavorites => 'Favorites';

  @override
  String get ccfddlSearchHint => 'Search acronym, full name, or topic...';

  @override
  String get ccfddlFilterTitle => 'Filter Conferences';

  @override
  String get ccfddlFilterReset => 'Reset';

  @override
  String get ccfddlFilterApply => 'Apply';

  @override
  String get ccfddlFilterCategory => 'CCF Subject Category';

  @override
  String get ccfddlFilterCcfRank => 'CCF Rank';

  @override
  String get ccfddlFilterCoreRank => 'CORE Rank';

  @override
  String get ccfddlFilterThcplRank => 'TH-CPL Rank';

  @override
  String get ccfddlIncludeTbd => 'Include TBD upcoming editions';

  @override
  String get ccfddlTimezoneUtc8 => 'Beijing Time (UTC+8)';

  @override
  String get ccfddlTimezoneOriginal => 'Conference Timezone';

  @override
  String get ccfddlTimezoneOrigShort => 'ORIG';

  @override
  String get ccfddlRefreshSuccess => 'Conference deadlines updated';

  @override
  String get ccfddlEmptyUpcoming =>
      'No upcoming deadlines match current filters';

  @override
  String get ccfddlEmptyFavorites =>
      'No favorite conferences yet. Tap the star icon to track deadlines.';

  @override
  String get ccfddlMilestoneAbstract => 'Abstract Deadline';

  @override
  String get ccfddlMilestoneSubmission => 'Submission Deadline';

  @override
  String get ccfddlMilestoneRebuttal => 'Rebuttal Deadline';

  @override
  String get ccfddlMilestoneDecision => 'Notification';

  @override
  String get ccfddlTbd => 'TBD';

  @override
  String get ccfddlExpired => 'Closed';

  @override
  String ccfddlCountdownDays(int days, String hms) {
    return '${days}d $hms';
  }

  @override
  String get ccfddlAcceptanceRate => 'Acceptance Rate';

  @override
  String get ccfddlTimelineSection => 'Submission Timeline';

  @override
  String get ccfddlAcceptanceSection => 'Historical Acceptance Rates';

  @override
  String get ccfddlNoAcceptanceData =>
      'No historical acceptance statistics recorded';

  @override
  String get ccfddlOfficialWebsite => 'Official Website';

  @override
  String get ccfddlVenuePage => 'CCFDDL Page';

  @override
  String get ccfddlDblpPage => 'DBLP';

  @override
  String get ccfddlOpenLinkFailed => 'Couldn\'t open the link in browser.';

  @override
  String get ccfddlFavorite => 'Add to favorites';

  @override
  String get ccfddlUnfavorite => 'Remove from favorites';

  @override
  String get ccfddlExportCalendarTitle => 'Export Deadlines to Calendar';

  @override
  String get ccfddlExportFavoritesCalendar => 'Export Favorited Deadlines';

  @override
  String get ccfddlConferenceDate => 'Conference Date';

  @override
  String get ccfddlConferencePlace => 'Location';

  @override
  String ccfddlRoundLabel(int round) {
    return 'Round $round';
  }

  @override
  String ccfddlAcceptanceDetail(int accepted, int submitted) {
    return '$accepted / $submitted accepted';
  }

  @override
  String get ccfddlRefreshFailed =>
      'Failed to refresh conference data. Showing cached snapshot.';

  @override
  String get ccfddlNoUpcomingToExport =>
      'No upcoming dated deadlines to export.';

  @override
  String ccfddlLastUpdated(String time) {
    return 'Updated $time';
  }

  @override
  String ccfddlCalendarOriginalDeadline(String value) {
    return 'Original Deadline: $value';
  }

  @override
  String ccfddlCalendarNote(String value) {
    return 'Note: $value';
  }

  @override
  String ccfddlCalendarConferenceDate(String value) {
    return 'Conference Date: $value';
  }

  @override
  String ccfddlCalendarWebsite(String value) {
    return 'Website: $value';
  }

  @override
  String ccfddlShowPastDeadlines(int count) {
    return 'Show past deadlines ($count)';
  }

  @override
  String get ccfddlHidePastDeadlines => 'Hide past deadlines';
}
