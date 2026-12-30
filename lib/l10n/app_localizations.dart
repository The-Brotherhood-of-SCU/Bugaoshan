import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
    Locale.fromSubtags(
      languageCode: 'zh',
      countryCode: 'CN',
      scriptCode: 'Hans',
    ),
  ];

  /// No description provided for @bugaoshan.
  ///
  /// In en, this message translates to:
  /// **'Bugaoshan'**
  String get bugaoshan;

  /// No description provided for @selfLanguage.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get selfLanguage;

  /// No description provided for @wizardWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Bugaoshan'**
  String get wizardWelcomeTitle;

  /// No description provided for @wizardWelcomeDesc.
  ///
  /// In en, this message translates to:
  /// **'Your campus assistant: schedules, grades and campus services in one place'**
  String get wizardWelcomeDesc;

  /// Title for the action that resets the onboarding/wizard status so the wizard runs again.
  ///
  /// In en, this message translates to:
  /// **'Reset Wizard Status'**
  String get resetWizardTitle;

  /// No description provided for @resetWizardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'After resetting, you will enter the Wizard page'**
  String get resetWizardSubtitle;

  /// No description provided for @wizardLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Login & Import Schedule'**
  String get wizardLoginTitle;

  /// No description provided for @wizardLoginStep1.
  ///
  /// In en, this message translates to:
  /// **'Log in with SCU Unified Identity'**
  String get wizardLoginStep1;

  /// No description provided for @wizardLoginStep2.
  ///
  /// In en, this message translates to:
  /// **'Import schedule from academic system'**
  String get wizardLoginStep2;

  /// No description provided for @wizardLoginDone.
  ///
  /// In en, this message translates to:
  /// **'Logged in'**
  String get wizardLoginDone;

  /// No description provided for @wizardLoginButton.
  ///
  /// In en, this message translates to:
  /// **'Go to Login'**
  String get wizardLoginButton;

  /// No description provided for @wizardImportButton.
  ///
  /// In en, this message translates to:
  /// **'Import Schedule'**
  String get wizardImportButton;

  /// No description provided for @wizardHasSchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule Exists'**
  String get wizardHasSchedule;

  /// No description provided for @wizardImportHint.
  ///
  /// In en, this message translates to:
  /// **'Auto-fetch schedule after login'**
  String get wizardImportHint;

  /// No description provided for @wizardStudentTypeTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Your Identity'**
  String get wizardStudentTypeTitle;

  /// No description provided for @wizardStudentTypeDesc.
  ///
  /// In en, this message translates to:
  /// **'This decides how you import your schedule and which campus features are shown. You can change it later in Settings'**
  String get wizardStudentTypeDesc;

  /// No description provided for @studentTypeSetting.
  ///
  /// In en, this message translates to:
  /// **'Student Type'**
  String get studentTypeSetting;

  /// No description provided for @studentTypeUndergraduate.
  ///
  /// In en, this message translates to:
  /// **'Undergraduate'**
  String get studentTypeUndergraduate;

  /// No description provided for @studentTypeGraduate.
  ///
  /// In en, this message translates to:
  /// **'Graduate'**
  String get studentTypeGraduate;

  /// No description provided for @studentTypeUndergraduateDesc.
  ///
  /// In en, this message translates to:
  /// **'Show undergraduate features: grade statistics, exam plans, classroom availability, training programs, etc.'**
  String get studentTypeUndergraduateDesc;

  /// No description provided for @studentTypeGraduateDesc.
  ///
  /// In en, this message translates to:
  /// **'Show graduate features: graduate grades, training progress, schedule import, etc.'**
  String get studentTypeGraduateDesc;

  /// No description provided for @studentTypeHint.
  ///
  /// In en, this message translates to:
  /// **'After switching, schedule import options and campus features adjust accordingly. Saved schedules and custom layouts are kept; you can switch back anytime.'**
  String get studentTypeHint;

  /// No description provided for @wizardFeatureTitle.
  ///
  /// In en, this message translates to:
  /// **'Explore More Features'**
  String get wizardFeatureTitle;

  /// No description provided for @wizardFeatureCourse.
  ///
  /// In en, this message translates to:
  /// **'Course Schedule'**
  String get wizardFeatureCourse;

  /// No description provided for @wizardFeatureCourseDesc.
  ///
  /// In en, this message translates to:
  /// **'View weekly classes, manage multiple schedules, import from academic system, share and export as calendar files'**
  String get wizardFeatureCourseDesc;

  /// No description provided for @wizardFeatureCampus.
  ///
  /// In en, this message translates to:
  /// **'Campus Services'**
  String get wizardFeatureCampus;

  /// No description provided for @wizardFeatureCampusDesc.
  ///
  /// In en, this message translates to:
  /// **'Check classroom availability and grades, join CCYL activities, query utility balance, manage network devices'**
  String get wizardFeatureCampusDesc;

  /// No description provided for @wizardFeatureProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get wizardFeatureProfile;

  /// No description provided for @wizardFeatureProfileDesc.
  ///
  /// In en, this message translates to:
  /// **'Log in with SCU Unified Identity, bind CCYL account, customize theme colors, dark mode and language preferences'**
  String get wizardFeatureProfileDesc;

  /// No description provided for @wizardFeatureWidget.
  ///
  /// In en, this message translates to:
  /// **'Desktop Widget'**
  String get wizardFeatureWidget;

  /// No description provided for @wizardFeatureWidgetDesc.
  ///
  /// In en, this message translates to:
  /// **'Add course schedule widgets to your home screen to check today\'s classes without opening the app'**
  String get wizardFeatureWidgetDesc;

  /// Toggle to show next day's courses in the home screen widget when today's classes are finished.
  ///
  /// In en, this message translates to:
  /// **'Show next day\'s courses after today\'s classes finish'**
  String get widgetShowTomorrowAfterEnd;

  /// No description provided for @widgetAppearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Widget Appearance'**
  String get widgetAppearanceTitle;

  /// No description provided for @widgetAppearanceDescription.
  ///
  /// In en, this message translates to:
  /// **'Customize every Bugaoshan course widget on this device.'**
  String get widgetAppearanceDescription;

  /// No description provided for @widgetColorStyle.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get widgetColorStyle;

  /// No description provided for @widgetColorful.
  ///
  /// In en, this message translates to:
  /// **'Course colors'**
  String get widgetColorful;

  /// No description provided for @widgetMonochrome.
  ///
  /// In en, this message translates to:
  /// **'Monochrome'**
  String get widgetMonochrome;

  /// No description provided for @widgetDensity.
  ///
  /// In en, this message translates to:
  /// **'Information density'**
  String get widgetDensity;

  /// No description provided for @widgetDensityStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get widgetDensityStandard;

  /// No description provided for @widgetDensityCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get widgetDensityCompact;

  /// No description provided for @widgetSystemAppearanceHint.
  ///
  /// In en, this message translates to:
  /// **'On iOS 26 and later, Clear and Tinted Home Screen appearances automatically use the system glass or tint treatment.'**
  String get widgetSystemAppearanceHint;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingStart.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get onboardingStart;

  /// No description provided for @course.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get course;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @campus.
  ///
  /// In en, this message translates to:
  /// **'Campus'**
  String get campus;

  /// No description provided for @classroomQuery.
  ///
  /// In en, this message translates to:
  /// **'Classroom Query'**
  String get classroomQuery;

  /// No description provided for @classroomQueryDesc.
  ///
  /// In en, this message translates to:
  /// **'Check classroom availability and borrowing status'**
  String get classroomQueryDesc;

  /// Placeholder of the classroom search field.
  ///
  /// In en, this message translates to:
  /// **'Search classrooms, e.g. 一教A101 or A101'**
  String get classroomSearchHint;

  /// Shown inside one failed building group of a classroom search.
  ///
  /// In en, this message translates to:
  /// **'Failed to load this building. Tap to retry'**
  String get classroomSearchGroupFailed;

  /// Number of matching classrooms shown in a search group header.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{1 match} other{{count} matches}}'**
  String classroomSearchGroupCount(int count);

  /// No description provided for @utilitiesSection.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get utilitiesSection;

  /// No description provided for @academicSection.
  ///
  /// In en, this message translates to:
  /// **'Academic'**
  String get academicSection;

  /// No description provided for @moreFeaturesTitle.
  ///
  /// In en, this message translates to:
  /// **'More Features'**
  String get moreFeaturesTitle;

  /// No description provided for @moreFeaturesDesc.
  ///
  /// In en, this message translates to:
  /// **'Create an Issue to request more features'**
  String get moreFeaturesDesc;

  /// No description provided for @selectCampus.
  ///
  /// In en, this message translates to:
  /// **'Select Campus'**
  String get selectCampus;

  /// No description provided for @selectBuilding.
  ///
  /// In en, this message translates to:
  /// **'Select Building'**
  String get selectBuilding;

  /// No description provided for @seats.
  ///
  /// In en, this message translates to:
  /// **'seats'**
  String get seats;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get free;

  /// No description provided for @currentlyFree.
  ///
  /// In en, this message translates to:
  /// **'Currently Free'**
  String get currentlyFree;

  /// No description provided for @inClass.
  ///
  /// In en, this message translates to:
  /// **'In Class'**
  String get inClass;

  /// No description provided for @borrowed.
  ///
  /// In en, this message translates to:
  /// **'Borrowed'**
  String get borrowed;

  /// No description provided for @classroomPeriodExam.
  ///
  /// In en, this message translates to:
  /// **'Exam'**
  String get classroomPeriodExam;

  /// No description provided for @classroomPeriodExperiment.
  ///
  /// In en, this message translates to:
  /// **'Experiment'**
  String get classroomPeriodExperiment;

  /// No description provided for @classroomTeachingWeek.
  ///
  /// In en, this message translates to:
  /// **'Week {week}'**
  String classroomTeachingWeek(int week);

  /// No description provided for @classroomQueryDate.
  ///
  /// In en, this message translates to:
  /// **'Query Date: {date}'**
  String classroomQueryDate(String date);

  /// No description provided for @classroomCanBorrow.
  ///
  /// In en, this message translates to:
  /// **'Borrowable'**
  String get classroomCanBorrow;

  /// No description provided for @classroomRemark.
  ///
  /// In en, this message translates to:
  /// **'Remark'**
  String get classroomRemark;

  /// No description provided for @period.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get period;

  /// Period number format
  ///
  /// In en, this message translates to:
  /// **'Period {n}'**
  String periodN(int n);

  /// No description provided for @periodStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get periodStart;

  /// No description provided for @periodEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get periodEnd;

  /// No description provided for @periodUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get periodUnlimited;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @loadFailed.
  ///
  /// In en, this message translates to:
  /// **'Load Failed'**
  String get loadFailed;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @campusNetworkRequired.
  ///
  /// In en, this message translates to:
  /// **'This feature is only available on campus network. Please connect to campus Wi-Fi or use the school VPN.'**
  String get campusNetworkRequired;

  /// No description provided for @campusNetworkRequiredAtNight.
  ///
  /// In en, this message translates to:
  /// **'Access is restricted to campus network during 23:00-6:00. Please connect to campus Wi-Fi or use the school VPN.'**
  String get campusNetworkRequiredAtNight;

  /// No description provided for @softwareSetting.
  ///
  /// In en, this message translates to:
  /// **'Software Setting'**
  String get softwareSetting;

  /// No description provided for @followSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow System'**
  String get followSystem;

  /// No description provided for @modifyLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get modifyLanguage;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get current;

  /// No description provided for @animationDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get animationDuration;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @currentAnimationDuration.
  ///
  /// In en, this message translates to:
  /// **'Current Animation Duration: {value} ms'**
  String currentAnimationDuration(Object value);

  /// No description provided for @animationDurationHint.
  ///
  /// In en, this message translates to:
  /// **'Hint: Adjust the slider to preview the animation, click Confirm to save the settings'**
  String get animationDurationHint;

  /// No description provided for @enableDockSwitchAnimation.
  ///
  /// In en, this message translates to:
  /// **'Dock Switch Animation'**
  String get enableDockSwitchAnimation;

  /// No description provided for @enableDockSwitchAnimationHint.
  ///
  /// In en, this message translates to:
  /// **'Enable slide and fade animation when switching between Dock items'**
  String get enableDockSwitchAnimationHint;

  /// No description provided for @themeColor.
  ///
  /// In en, this message translates to:
  /// **'Theme Color'**
  String get themeColor;

  /// No description provided for @confirmButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirmButton;

  /// No description provided for @customizedColorHint.
  ///
  /// In en, this message translates to:
  /// **'Customized color is generated by color seed'**
  String get customizedColorHint;

  /// No description provided for @tips.
  ///
  /// In en, this message translates to:
  /// **'Tips'**
  String get tips;

  /// No description provided for @resetToDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to Default'**
  String get resetToDefault;

  /// No description provided for @themeColorModeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeColorModeSystem;

  /// No description provided for @themeColorModeBackgroundImage.
  ///
  /// In en, this message translates to:
  /// **'Bg Image'**
  String get themeColorModeBackgroundImage;

  /// No description provided for @themeColorModeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get themeColorModeCustom;

  /// No description provided for @themeColorModeBackgroundImageNotSet.
  ///
  /// In en, this message translates to:
  /// **'Please set a background image first'**
  String get themeColorModeBackgroundImageNotSet;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @themeModeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeModeLight;

  /// No description provided for @themeModeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeModeDark;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @developmentTeam.
  ///
  /// In en, this message translates to:
  /// **'Dev Team'**
  String get developmentTeam;

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'App Name'**
  String get appName;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @gitTag.
  ///
  /// In en, this message translates to:
  /// **'Git Tag'**
  String get gitTag;

  /// No description provided for @appDescription.
  ///
  /// In en, this message translates to:
  /// **'Explore everything, all on the Bugaoshan'**
  String get appDescription;

  /// No description provided for @projectRepository.
  ///
  /// In en, this message translates to:
  /// **'Repository'**
  String get projectRepository;

  /// No description provided for @checkForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check Updates'**
  String get checkForUpdates;

  /// No description provided for @newVersionAvailable.
  ///
  /// In en, this message translates to:
  /// **'New Version Available'**
  String get newVersionAvailable;

  /// No description provided for @newTestVersionAvailable.
  ///
  /// In en, this message translates to:
  /// **'New Test Available'**
  String get newTestVersionAvailable;

  /// No description provided for @anotherVersionDownloading.
  ///
  /// In en, this message translates to:
  /// **'Another version is downloading...'**
  String get anotherVersionDownloading;

  /// Stable version label.
  ///
  /// In en, this message translates to:
  /// **'Stable: {version}'**
  String stableVersion(String version);

  /// Preview version label.
  ///
  /// In en, this message translates to:
  /// **'Preview: {version}'**
  String previewVersion(String version);

  /// No description provided for @noUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Already on Latest Version'**
  String get noUpdateAvailable;

  /// No description provided for @startUpdate.
  ///
  /// In en, this message translates to:
  /// **'Start Update'**
  String get startUpdate;

  /// No description provided for @startUpdatePreview.
  ///
  /// In en, this message translates to:
  /// **'Update to Preview'**
  String get startUpdatePreview;

  /// No description provided for @updateToLatest.
  ///
  /// In en, this message translates to:
  /// **'Update to Latest'**
  String get updateToLatest;

  /// No description provided for @updateToStable.
  ///
  /// In en, this message translates to:
  /// **'Update to Latest Stable'**
  String get updateToStable;

  /// No description provided for @updateToPreview.
  ///
  /// In en, this message translates to:
  /// **'Update to Latest (Include Preview)'**
  String get updateToPreview;

  /// Toggle in the developer page that makes the home/about update checks target the preview release channel.
  ///
  /// In en, this message translates to:
  /// **'Use Preview Release Source'**
  String get usePreviewUpdateSource;

  /// No description provided for @usePreviewUpdateSourceHint.
  ///
  /// In en, this message translates to:
  /// **'Affects only the automatic checks on the home and about pages. The developer page always checks both channels.'**
  String get usePreviewUpdateSourceHint;

  /// Settings entry title for GitHub mirror / proxy configuration.
  ///
  /// In en, this message translates to:
  /// **'Network Acceleration'**
  String get networkProxy;

  /// Toggle that routes GitHub resource downloads through the gh-proxy mirror.
  ///
  /// In en, this message translates to:
  /// **'GitHub Mirror'**
  String get ghProxyMirror;

  /// No description provided for @ghProxyMirrorHint.
  ///
  /// In en, this message translates to:
  /// **'Download GitHub resources (app updates, academic calendar) via the gh-proxy mirror; falls back to direct connection on failure.'**
  String get ghProxyMirrorHint;

  /// Toggle in the developer page to force the CAPTCHA dialog when downloading attachments, for testing the CAPTCHA flow.
  ///
  /// In en, this message translates to:
  /// **'Force CAPTCHA for Download'**
  String get forceCaptchaForDownload;

  /// No description provided for @forceCaptchaForDownloadHint.
  ///
  /// In en, this message translates to:
  /// **'When enabled, tapping an attachment download will show the CAPTCHA dialog for testing.'**
  String get forceCaptchaForDownloadHint;

  /// No description provided for @captchaDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter CAPTCHA'**
  String get captchaDialogTitle;

  /// No description provided for @captchaCancelled.
  ///
  /// In en, this message translates to:
  /// **'CAPTCHA cancelled'**
  String get captchaCancelled;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get downloading;

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'Update failed'**
  String get updateFailed;

  /// No description provided for @notificationDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading... {percent}%'**
  String notificationDownloading(int percent);

  /// No description provided for @notificationUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Update failed: {error}'**
  String notificationUpdateFailed(String error);

  /// No description provided for @preReleaseWarning.
  ///
  /// In en, this message translates to:
  /// **'This is a pre-release version. Use with caution.'**
  String get preReleaseWarning;

  /// No description provided for @releaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Release Notes'**
  String get releaseNotes;

  /// No description provided for @neverMind.
  ///
  /// In en, this message translates to:
  /// **'Never Mind'**
  String get neverMind;

  /// No description provided for @clearAllData.
  ///
  /// In en, this message translates to:
  /// **'Clear All Data'**
  String get clearAllData;

  /// No description provided for @confirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure?'**
  String get confirmMessage;

  /// No description provided for @environmentInfo.
  ///
  /// In en, this message translates to:
  /// **'Environment Info'**
  String get environmentInfo;

  /// No description provided for @devPage.
  ///
  /// In en, this message translates to:
  /// **'Developer Page'**
  String get devPage;

  /// No description provided for @viewAppLog.
  ///
  /// In en, this message translates to:
  /// **'View Runtime Log'**
  String get viewAppLog;

  /// No description provided for @logEmpty.
  ///
  /// In en, this message translates to:
  /// **'No runtime log yet.'**
  String get logEmpty;

  /// No description provided for @logLastEntry.
  ///
  /// In en, this message translates to:
  /// **'{level} · {tag} · {time}'**
  String logLastEntry(String time, String level, String tag);

  /// No description provided for @scheduleSetting.
  ///
  /// In en, this message translates to:
  /// **'Schedule Setting'**
  String get scheduleSetting;

  /// No description provided for @scheduleManagement.
  ///
  /// In en, this message translates to:
  /// **'Schedule Management'**
  String get scheduleManagement;

  /// No description provided for @noSchedule.
  ///
  /// In en, this message translates to:
  /// **'No schedule yet'**
  String get noSchedule;

  /// No description provided for @noScheduleHint.
  ///
  /// In en, this message translates to:
  /// **'Import or create a schedule to get started'**
  String get noScheduleHint;

  /// No description provided for @addSchedule.
  ///
  /// In en, this message translates to:
  /// **'Add Schedule'**
  String get addSchedule;

  /// No description provided for @addCourse.
  ///
  /// In en, this message translates to:
  /// **'Add Course'**
  String get addCourse;

  /// No description provided for @editCourse.
  ///
  /// In en, this message translates to:
  /// **'Edit Course'**
  String get editCourse;

  /// No description provided for @deleteCourse.
  ///
  /// In en, this message translates to:
  /// **'Delete Course'**
  String get deleteCourse;

  /// No description provided for @deleteCourseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this course?'**
  String get deleteCourseConfirm;

  /// No description provided for @courseName.
  ///
  /// In en, this message translates to:
  /// **'Course Name'**
  String get courseName;

  /// No description provided for @teacher.
  ///
  /// In en, this message translates to:
  /// **'Teacher'**
  String get teacher;

  /// No description provided for @courseTeacher.
  ///
  /// In en, this message translates to:
  /// **'Instructor: {teacher}'**
  String courseTeacher(String teacher);

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @courseColor.
  ///
  /// In en, this message translates to:
  /// **'Course Color'**
  String get courseColor;

  /// No description provided for @week.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get week;

  /// No description provided for @startWeek.
  ///
  /// In en, this message translates to:
  /// **'Start Week'**
  String get startWeek;

  /// No description provided for @endWeek.
  ///
  /// In en, this message translates to:
  /// **'End Week'**
  String get endWeek;

  /// No description provided for @dayOfWeek.
  ///
  /// In en, this message translates to:
  /// **'Day of Week'**
  String get dayOfWeek;

  /// No description provided for @startSection.
  ///
  /// In en, this message translates to:
  /// **'Start Section'**
  String get startSection;

  /// No description provided for @endSection.
  ///
  /// In en, this message translates to:
  /// **'End Section'**
  String get endSection;

  /// No description provided for @monday.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get monday;

  /// No description provided for @tuesday.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get tuesday;

  /// No description provided for @wednesday.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get wednesday;

  /// No description provided for @thursday.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get thursday;

  /// No description provided for @friday.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get friday;

  /// No description provided for @saturday.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get saturday;

  /// No description provided for @sunday.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sunday;

  /// No description provided for @currentWeek.
  ///
  /// In en, this message translates to:
  /// **'Week {week}'**
  String currentWeek(Object week);

  /// No description provided for @notStarted.
  ///
  /// In en, this message translates to:
  /// **'Not Started'**
  String get notStarted;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @weekRange.
  ///
  /// In en, this message translates to:
  /// **'Week {start}-{end}'**
  String weekRange(int start, int end);

  /// No description provided for @weekType.
  ///
  /// In en, this message translates to:
  /// **'Week Type'**
  String get weekType;

  /// No description provided for @everyWeek.
  ///
  /// In en, this message translates to:
  /// **'Every Week'**
  String get everyWeek;

  /// No description provided for @oddWeek.
  ///
  /// In en, this message translates to:
  /// **'Odd Week'**
  String get oddWeek;

  /// No description provided for @evenWeek.
  ///
  /// In en, this message translates to:
  /// **'Even Week'**
  String get evenWeek;

  /// No description provided for @customWeeksHint.
  ///
  /// In en, this message translates to:
  /// **'Custom Weeks'**
  String get customWeeksHint;

  /// No description provided for @selectAtLeastOneWeek.
  ///
  /// In en, this message translates to:
  /// **'Please select at least one week'**
  String get selectAtLeastOneWeek;

  /// No description provided for @activeWeeks.
  ///
  /// In en, this message translates to:
  /// **'Active Weeks'**
  String get activeWeeks;

  /// 自定义离散周次的展示文本，segments 形如 1-3, 5, 8-10
  ///
  /// In en, this message translates to:
  /// **'Weeks {segments}'**
  String weekSegments(String segments);

  /// No description provided for @section.
  ///
  /// In en, this message translates to:
  /// **'Sec'**
  String get section;

  /// Section range display, e.g. 'Sec 1-2'
  ///
  /// In en, this message translates to:
  /// **'Sec {start}-{end}'**
  String sectionRange(int start, int end);

  /// No description provided for @sectionCount.
  ///
  /// In en, this message translates to:
  /// **'Sections per Day'**
  String get sectionCount;

  /// No description provided for @timeSlot.
  ///
  /// In en, this message translates to:
  /// **'Time Slot'**
  String get timeSlot;

  /// No description provided for @startTime.
  ///
  /// In en, this message translates to:
  /// **'Start Time'**
  String get startTime;

  /// No description provided for @endTime.
  ///
  /// In en, this message translates to:
  /// **'End Time'**
  String get endTime;

  /// No description provided for @semesterConfig.
  ///
  /// In en, this message translates to:
  /// **'Semester Config'**
  String get semesterConfig;

  /// No description provided for @semesterName.
  ///
  /// In en, this message translates to:
  /// **'Semester Name'**
  String get semesterName;

  /// No description provided for @semesterStartDate.
  ///
  /// In en, this message translates to:
  /// **'Semester Start Date'**
  String get semesterStartDate;

  /// No description provided for @setCurrentWeek.
  ///
  /// In en, this message translates to:
  /// **'Set Current Week'**
  String get setCurrentWeek;

  /// No description provided for @setCurrentWeekHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically calculates the semester start date based on the current week'**
  String get setCurrentWeekHint;

  /// No description provided for @autoFetchCurrentWeek.
  ///
  /// In en, this message translates to:
  /// **'Auto Fetch Current Week'**
  String get autoFetchCurrentWeek;

  /// No description provided for @autoFetchCurrentWeekHint.
  ///
  /// In en, this message translates to:
  /// **'Fetch current teaching week from academic system'**
  String get autoFetchCurrentWeekHint;

  /// No description provided for @autoFetchCurrentWeekOnVacation.
  ///
  /// In en, this message translates to:
  /// **'No teaching week is available during vacation. Schedule unchanged.'**
  String get autoFetchCurrentWeekOnVacation;

  /// No description provided for @loginRequired.
  ///
  /// In en, this message translates to:
  /// **'Please complete SCU Unified Identity login in the Profile page first'**
  String get loginRequired;

  /// No description provided for @goToLogin.
  ///
  /// In en, this message translates to:
  /// **'Go to Login'**
  String get goToLogin;

  /// No description provided for @semesterEndDate.
  ///
  /// In en, this message translates to:
  /// **'Semester End Date'**
  String get semesterEndDate;

  /// No description provided for @displaySetting.
  ///
  /// In en, this message translates to:
  /// **'Display Setting'**
  String get displaySetting;

  /// No description provided for @courseCardSection.
  ///
  /// In en, this message translates to:
  /// **'Course Card'**
  String get courseCardSection;

  /// No description provided for @courseGridSection.
  ///
  /// In en, this message translates to:
  /// **'Course Grid'**
  String get courseGridSection;

  /// No description provided for @courseStyleSetting.
  ///
  /// In en, this message translates to:
  /// **'Course Style'**
  String get courseStyleSetting;

  /// No description provided for @otherSection.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get otherSection;

  /// No description provided for @settingsGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsGeneral;

  /// No description provided for @settingsStyle.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get settingsStyle;

  /// No description provided for @setFont.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get setFont;

  /// No description provided for @useGoogleFonts.
  ///
  /// In en, this message translates to:
  /// **'Use Google Fonts'**
  String get useGoogleFonts;

  /// No description provided for @fontHint.
  ///
  /// In en, this message translates to:
  /// **'Font size and weight can be adjusted in system settings'**
  String get fontHint;

  /// No description provided for @settingsDanger.
  ///
  /// In en, this message translates to:
  /// **'Danger Zone'**
  String get settingsDanger;

  /// No description provided for @colorOpacity.
  ///
  /// In en, this message translates to:
  /// **'Color Opacity'**
  String get colorOpacity;

  /// No description provided for @fontSize.
  ///
  /// In en, this message translates to:
  /// **'Font Size'**
  String get fontSize;

  /// No description provided for @showCourseGrid.
  ///
  /// In en, this message translates to:
  /// **'Show Course Grid'**
  String get showCourseGrid;

  /// No description provided for @courseRowHeight.
  ///
  /// In en, this message translates to:
  /// **'Course Row Height'**
  String get courseRowHeight;

  /// No description provided for @backgroundImage.
  ///
  /// In en, this message translates to:
  /// **'Background Image'**
  String get backgroundImage;

  /// No description provided for @setBackgroundImage.
  ///
  /// In en, this message translates to:
  /// **'Set Background Image'**
  String get setBackgroundImage;

  /// No description provided for @extractColorFromBackgroundImage.
  ///
  /// In en, this message translates to:
  /// **'Extract Color from Background'**
  String get extractColorFromBackgroundImage;

  /// No description provided for @removeBackgroundImage.
  ///
  /// In en, this message translates to:
  /// **'Remove Background Image'**
  String get removeBackgroundImage;

  /// No description provided for @editBackgroundArea.
  ///
  /// In en, this message translates to:
  /// **'Adjust Visible Area'**
  String get editBackgroundArea;

  /// No description provided for @cropEditorHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reposition, pinch or scroll to zoom.'**
  String get cropEditorHint;

  /// No description provided for @backgroundImageOpacity.
  ///
  /// In en, this message translates to:
  /// **'Background Image Opacity'**
  String get backgroundImageOpacity;

  /// No description provided for @backgroundImageSetHint.
  ///
  /// In en, this message translates to:
  /// **'Background image set. You can go to Theme Color to modify the theme color.'**
  String get backgroundImageSetHint;

  /// No description provided for @showTeacher.
  ///
  /// In en, this message translates to:
  /// **'Show Teacher'**
  String get showTeacher;

  /// No description provided for @showLocation.
  ///
  /// In en, this message translates to:
  /// **'Show Location'**
  String get showLocation;

  /// No description provided for @showWeekend.
  ///
  /// In en, this message translates to:
  /// **'Show Weekend'**
  String get showWeekend;

  /// No description provided for @showNonCurrentWeekCourses.
  ///
  /// In en, this message translates to:
  /// **'Show Non-Current Week Courses'**
  String get showNonCurrentWeekCourses;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @downloadInBackground.
  ///
  /// In en, this message translates to:
  /// **'Download in Background'**
  String get downloadInBackground;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @customColor.
  ///
  /// In en, this message translates to:
  /// **'Custom Color'**
  String get customColor;

  /// No description provided for @timeConflict.
  ///
  /// In en, this message translates to:
  /// **'Time Conflict'**
  String get timeConflict;

  /// No description provided for @timeConflictMessage.
  ///
  /// In en, this message translates to:
  /// **'The selected time slot conflicts with an existing course.'**
  String get timeConflictMessage;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get fieldRequired;

  /// No description provided for @duplicateScheduleName.
  ///
  /// In en, this message translates to:
  /// **'Schedule name already exists'**
  String get duplicateScheduleName;

  /// No description provided for @importNameConflictAction.
  ///
  /// In en, this message translates to:
  /// **'Schedule \"{name}\" already exists, please choose:'**
  String importNameConflictAction(Object name);

  /// No description provided for @importNameConflictAddSuffix.
  ///
  /// In en, this message translates to:
  /// **'Import with suffix'**
  String get importNameConflictAddSuffix;

  /// No description provided for @importNameConflictUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update existing schedule'**
  String get importNameConflictUpdate;

  /// No description provided for @importAllConflictAction.
  ///
  /// In en, this message translates to:
  /// **'Some schedule names conflict, please choose how to proceed:'**
  String get importAllConflictAction;

  /// No description provided for @importAllConflictAddSuffix.
  ///
  /// In en, this message translates to:
  /// **'Add suffix to all'**
  String get importAllConflictAddSuffix;

  /// No description provided for @importAllConflictUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update all'**
  String get importAllConflictUpdate;

  /// No description provided for @importSchedule.
  ///
  /// In en, this message translates to:
  /// **'Import Schedule'**
  String get importSchedule;

  /// No description provided for @importFromShare.
  ///
  /// In en, this message translates to:
  /// **'Import from Share'**
  String get importFromShare;

  /// No description provided for @importFromJwxt.
  ///
  /// In en, this message translates to:
  /// **'Import from Education System'**
  String get importFromJwxt;

  /// No description provided for @importDataHint.
  ///
  /// In en, this message translates to:
  /// **'Paste JSON data here...'**
  String get importDataHint;

  /// No description provided for @importSuccess.
  ///
  /// In en, this message translates to:
  /// **'Schedule imported successfully'**
  String get importSuccess;

  /// No description provided for @importFailedTip.
  ///
  /// In en, this message translates to:
  /// **'Import failed, please check data format or log back in.'**
  String get importFailedTip;

  /// No description provided for @importedScheduleDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Imported Schedule'**
  String get importedScheduleDefaultName;

  /// No description provided for @importNameSuffix.
  ///
  /// In en, this message translates to:
  /// **'(Import)'**
  String get importNameSuffix;

  /// No description provided for @defaultScheduleName.
  ///
  /// In en, this message translates to:
  /// **'Default Schedule'**
  String get defaultScheduleName;

  /// No description provided for @deleteScheduleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete schedule \"{name}\"?'**
  String deleteScheduleConfirm(Object name);

  /// No description provided for @exportSchedule.
  ///
  /// In en, this message translates to:
  /// **'Export Schedule'**
  String get exportSchedule;

  /// No description provided for @exportExamPlan.
  ///
  /// In en, this message translates to:
  /// **'Export Exam Schedule'**
  String get exportExamPlan;

  /// No description provided for @exportScheduleAsCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy to Clipboard'**
  String get exportScheduleAsCopy;

  /// No description provided for @exportScheduleAsImage.
  ///
  /// In en, this message translates to:
  /// **'Export as Image'**
  String get exportScheduleAsImage;

  /// No description provided for @generatingScheduleImage.
  ///
  /// In en, this message translates to:
  /// **'Generating schedule image…'**
  String get generatingScheduleImage;

  /// No description provided for @saveScheduleImageToGallery.
  ///
  /// In en, this message translates to:
  /// **'Save to System Gallery'**
  String get saveScheduleImageToGallery;

  /// No description provided for @shareScheduleImage.
  ///
  /// In en, this message translates to:
  /// **'System Share'**
  String get shareScheduleImage;

  /// No description provided for @exportScheduleAsImageFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to generate schedule image, please try later'**
  String get exportScheduleAsImageFailed;

  /// No description provided for @exportScheduleAsImageEmpty.
  ///
  /// In en, this message translates to:
  /// **'No courses to export as image'**
  String get exportScheduleAsImageEmpty;

  /// No description provided for @scheduleImageSavedToGallery.
  ///
  /// In en, this message translates to:
  /// **'Saved to system gallery'**
  String get scheduleImageSavedToGallery;

  /// No description provided for @scheduleImageGalleryPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Gallery permission denied, cannot save'**
  String get scheduleImageGalleryPermissionDenied;

  /// No description provided for @scheduleImageShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Share failed, please try later'**
  String get scheduleImageShareFailed;

  /// No description provided for @exportScheduleAsIcs.
  ///
  /// In en, this message translates to:
  /// **'Export to Calendar File'**
  String get exportScheduleAsIcs;

  /// No description provided for @exportScheduleAsCopySuccess.
  ///
  /// In en, this message translates to:
  /// **'Schedule data copied to clipboard'**
  String get exportScheduleAsCopySuccess;

  /// No description provided for @exportExamPlanAsCopySuccess.
  ///
  /// In en, this message translates to:
  /// **'Exam schedule data copied to clipboard'**
  String get exportExamPlanAsCopySuccess;

  /// No description provided for @exportScheduleAsCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Copy failed, maybe you can try later'**
  String get exportScheduleAsCopyFailed;

  /// No description provided for @exportScheduleAsIcsTo.
  ///
  /// In en, this message translates to:
  /// **'Save Calendar File to...'**
  String get exportScheduleAsIcsTo;

  /// No description provided for @exportScheduleAsIcsSuccess.
  ///
  /// In en, this message translates to:
  /// **'File saved successfully'**
  String get exportScheduleAsIcsSuccess;

  /// No description provided for @exportScheduleAsIcsFailed.
  ///
  /// In en, this message translates to:
  /// **'File save failed'**
  String get exportScheduleAsIcsFailed;

  /// No description provided for @exportScheduleAsIcsCanceled.
  ///
  /// In en, this message translates to:
  /// **'File save canceled'**
  String get exportScheduleAsIcsCanceled;

  /// No description provided for @icsTeacherLabel.
  ///
  /// In en, this message translates to:
  /// **'Teacher(s)'**
  String get icsTeacherLabel;

  /// No description provided for @exportScheduleAddToCalendar.
  ///
  /// In en, this message translates to:
  /// **'Import to Calendar'**
  String get exportScheduleAddToCalendar;

  /// No description provided for @exportScheduleAddToCalendarSuccess.
  ///
  /// In en, this message translates to:
  /// **'Imported to calendar'**
  String get exportScheduleAddToCalendarSuccess;

  /// No description provided for @exportScheduleAddToCalendarFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed'**
  String get exportScheduleAddToCalendarFailed;

  /// No description provided for @exportScheduleAddToCalendarEmpty.
  ///
  /// In en, this message translates to:
  /// **'No courses to import'**
  String get exportScheduleAddToCalendarEmpty;

  /// No description provided for @exportScheduleSelectCalendar.
  ///
  /// In en, this message translates to:
  /// **'Choose Calendar'**
  String get exportScheduleSelectCalendar;

  /// No description provided for @exportScheduleCalendarDefault.
  ///
  /// In en, this message translates to:
  /// **'Default calendar'**
  String get exportScheduleCalendarDefault;

  /// No description provided for @copySuffix.
  ///
  /// In en, this message translates to:
  /// **' (Copy)'**
  String get copySuffix;

  /// No description provided for @notThisWeek.
  ///
  /// In en, this message translates to:
  /// **'[Not]'**
  String get notThisWeek;

  /// No description provided for @actualCurrentWeek.
  ///
  /// In en, this message translates to:
  /// **'Week {week}'**
  String actualCurrentWeek(Object week);

  /// No description provided for @totalWeeksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} weeks'**
  String totalWeeksSubtitle(Object count);

  /// No description provided for @crossPeriodError.
  ///
  /// In en, this message translates to:
  /// **'Cross Period Error'**
  String get crossPeriodError;

  /// No description provided for @crossPeriodErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'A course cannot span across morning, afternoon, or evening periods.'**
  String get crossPeriodErrorMessage;

  /// No description provided for @totalWeeks.
  ///
  /// In en, this message translates to:
  /// **'Total Weeks: {value}'**
  String totalWeeks(Object value);

  /// No description provided for @morning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get morning;

  /// No description provided for @afternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get afternoon;

  /// No description provided for @evening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get evening;

  /// No description provided for @courseDuration.
  ///
  /// In en, this message translates to:
  /// **'Course Duration (mins)'**
  String get courseDuration;

  /// No description provided for @breakDuration.
  ///
  /// In en, this message translates to:
  /// **'Break Duration (mins)'**
  String get breakDuration;

  /// No description provided for @autoSyncTime.
  ///
  /// In en, this message translates to:
  /// **'Auto-calculate subsequent times'**
  String get autoSyncTime;

  /// No description provided for @scuLogin.
  ///
  /// In en, this message translates to:
  /// **'SCU Unified Identity Login'**
  String get scuLogin;

  /// No description provided for @loggedIn.
  ///
  /// In en, this message translates to:
  /// **'Logged In'**
  String get loggedIn;

  /// No description provided for @notLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Not Logged In'**
  String get notLoggedIn;

  /// No description provided for @loginSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Login Session Expired'**
  String get loginSessionExpired;

  /// No description provided for @loginSessionExpiredDesc.
  ///
  /// In en, this message translates to:
  /// **'Your login session has expired after 1 hour. Please login again.'**
  String get loginSessionExpiredDesc;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @logoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logoutConfirm;

  /// No description provided for @importFromJwxtOnline.
  ///
  /// In en, this message translates to:
  /// **'Online Import from JWXT'**
  String get importFromJwxtOnline;

  /// No description provided for @importFromJwxtOnlineHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically fetch schedule. Please login with SCU Unified Identity in the Profile page first.'**
  String get importFromJwxtOnlineHint;

  /// No description provided for @importFromGraduate.
  ///
  /// In en, this message translates to:
  /// **'Import from Graduate System'**
  String get importFromGraduate;

  /// No description provided for @selectSemester.
  ///
  /// In en, this message translates to:
  /// **'Select Semester'**
  String get selectSemester;

  /// No description provided for @importAll.
  ///
  /// In en, this message translates to:
  /// **'Import All'**
  String get importAll;

  /// No description provided for @importingProgress.
  ///
  /// In en, this message translates to:
  /// **'Importing {current}/{total}...'**
  String importingProgress(int current, int total);

  /// No description provided for @scuUnifiedAuth.
  ///
  /// In en, this message translates to:
  /// **'Unified Identity Authentication'**
  String get scuUnifiedAuth;

  /// No description provided for @studentId.
  ///
  /// In en, this message translates to:
  /// **'Student ID'**
  String get studentId;

  /// No description provided for @studentIdHint.
  ///
  /// In en, this message translates to:
  /// **'Please enter your student ID'**
  String get studentIdHint;

  /// No description provided for @studentIdRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your student ID'**
  String get studentIdRequired;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get passwordHint;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get passwordRequired;

  /// No description provided for @captcha.
  ///
  /// In en, this message translates to:
  /// **'Captcha'**
  String get captcha;

  /// No description provided for @captchaHint.
  ///
  /// In en, this message translates to:
  /// **'Captcha'**
  String get captchaHint;

  /// No description provided for @captchaRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the captcha'**
  String get captchaRequired;

  /// No description provided for @rememberPassword.
  ///
  /// In en, this message translates to:
  /// **'Remember Password'**
  String get rememberPassword;

  /// No description provided for @autoLogin.
  ///
  /// In en, this message translates to:
  /// **'Auto Login'**
  String get autoLogin;

  /// No description provided for @autoLoggingIn.
  ///
  /// In en, this message translates to:
  /// **'Logging in...'**
  String get autoLoggingIn;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginButton;

  /// No description provided for @captchaNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'Please load the captcha first'**
  String get captchaNotLoaded;

  /// No description provided for @gradesStats.
  ///
  /// In en, this message translates to:
  /// **'Grade Statistics'**
  String get gradesStats;

  /// No description provided for @gradesStatsDesc.
  ///
  /// In en, this message translates to:
  /// **'View and analyze your academic performance'**
  String get gradesStatsDesc;

  /// No description provided for @schemeScores.
  ///
  /// In en, this message translates to:
  /// **'Scheme Scores'**
  String get schemeScores;

  /// No description provided for @passingScores.
  ///
  /// In en, this message translates to:
  /// **'Passing Scores'**
  String get passingScores;

  /// No description provided for @gradesNoData.
  ///
  /// In en, this message translates to:
  /// **'No grade data'**
  String get gradesNoData;

  /// No description provided for @gradesRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed, showing cached data'**
  String get gradesRefreshFailed;

  /// No description provided for @gradesNoPassingData.
  ///
  /// In en, this message translates to:
  /// **'No passing grade data'**
  String get gradesNoPassingData;

  /// No description provided for @gradesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search course name'**
  String get gradesSearchHint;

  /// No description provided for @gradesNoSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matching courses found'**
  String get gradesNoSearchResults;

  /// No description provided for @customStats.
  ///
  /// In en, this message translates to:
  /// **'Custom Stats'**
  String get customStats;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect All'**
  String get deselectAll;

  /// No description provided for @customStatsSelectHint.
  ///
  /// In en, this message translates to:
  /// **'Select courses to calculate custom statistics'**
  String get customStatsSelectHint;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(Object count);

  /// No description provided for @gradesGet.
  ///
  /// In en, this message translates to:
  /// **'Fetch Grades'**
  String get gradesGet;

  /// No description provided for @gpa.
  ///
  /// In en, this message translates to:
  /// **'GPA'**
  String get gpa;

  /// No description provided for @overallGpa.
  ///
  /// In en, this message translates to:
  /// **'Overall GPA'**
  String get overallGpa;

  /// No description provided for @earnedCredits.
  ///
  /// In en, this message translates to:
  /// **'Earned Cr.'**
  String get earnedCredits;

  /// No description provided for @passedCount.
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get passedCount;

  /// No description provided for @failedCount.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failedCount;

  /// No description provided for @avgScore.
  ///
  /// In en, this message translates to:
  /// **'Avg Score'**
  String get avgScore;

  /// No description provided for @requiredAvgScore.
  ///
  /// In en, this message translates to:
  /// **'Required Avg'**
  String get requiredAvgScore;

  /// No description provided for @requiredCredits.
  ///
  /// In en, this message translates to:
  /// **'Required Cr.'**
  String get requiredCredits;

  /// No description provided for @electiveCredits.
  ///
  /// In en, this message translates to:
  /// **'Elective Cr.'**
  String get electiveCredits;

  /// No description provided for @optionalCredits.
  ///
  /// In en, this message translates to:
  /// **'Optional Cr.'**
  String get optionalCredits;

  /// No description provided for @requiredGpa.
  ///
  /// In en, this message translates to:
  /// **'Required GPA'**
  String get requiredGpa;

  /// No description provided for @totalPassedCount.
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get totalPassedCount;

  /// No description provided for @termCount.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get termCount;

  /// No description provided for @accumulatedCredits.
  ///
  /// In en, this message translates to:
  /// **'Total Credits'**
  String get accumulatedCredits;

  /// No description provided for @creditUnit.
  ///
  /// In en, this message translates to:
  /// **'{credit} cr.'**
  String creditUnit(Object credit);

  /// No description provided for @termPassedSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} courses · {credits} cr.'**
  String termPassedSummary(Object count, Object credits);

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired'**
  String get sessionExpired;

  /// No description provided for @undergradDataOnly.
  ///
  /// In en, this message translates to:
  /// **'Undergraduate academic session unavailable. Graduate accounts: use the Graduate section under Campus. Undergraduate accounts: sign in again and retry.'**
  String get undergradDataOnly;

  /// No description provided for @trainProgram.
  ///
  /// In en, this message translates to:
  /// **'Training Program'**
  String get trainProgram;

  /// No description provided for @trainProgramDesc.
  ///
  /// In en, this message translates to:
  /// **'Search training programs by college and grade'**
  String get trainProgramDesc;

  /// No description provided for @trainProgramCollege.
  ///
  /// In en, this message translates to:
  /// **'College'**
  String get trainProgramCollege;

  /// No description provided for @trainProgramGrade.
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get trainProgramGrade;

  /// No description provided for @trainProgramAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get trainProgramAll;

  /// No description provided for @trainProgramSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get trainProgramSearch;

  /// No description provided for @trainProgramNoData.
  ///
  /// In en, this message translates to:
  /// **'No training program data'**
  String get trainProgramNoData;

  /// No description provided for @trainProgramMajor.
  ///
  /// In en, this message translates to:
  /// **'Major'**
  String get trainProgramMajor;

  /// No description provided for @trainProgramEducationSystem.
  ///
  /// In en, this message translates to:
  /// **'Education System'**
  String get trainProgramEducationSystem;

  /// No description provided for @trainProgramDegreeType.
  ///
  /// In en, this message translates to:
  /// **'Degree Type'**
  String get trainProgramDegreeType;

  /// No description provided for @trainProgramDetail.
  ///
  /// In en, this message translates to:
  /// **'Training Program Detail'**
  String get trainProgramDetail;

  /// No description provided for @trainProgramCredits.
  ///
  /// In en, this message translates to:
  /// **'Total Credits'**
  String get trainProgramCredits;

  /// No description provided for @trainProgramHours.
  ///
  /// In en, this message translates to:
  /// **'Total Hours'**
  String get trainProgramHours;

  /// No description provided for @trainProgramCourses.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get trainProgramCourses;

  /// No description provided for @trainProgramObjective.
  ///
  /// In en, this message translates to:
  /// **'Training Objective'**
  String get trainProgramObjective;

  /// No description provided for @trainProgramCourseStructure.
  ///
  /// In en, this message translates to:
  /// **'Course Structure'**
  String get trainProgramCourseStructure;

  /// No description provided for @trainProgramCourseNumber.
  ///
  /// In en, this message translates to:
  /// **'Course Number'**
  String get trainProgramCourseNumber;

  /// No description provided for @trainProgramOpenCollege.
  ///
  /// In en, this message translates to:
  /// **'Offering College'**
  String get trainProgramOpenCollege;

  /// No description provided for @trainProgramCourseType.
  ///
  /// In en, this message translates to:
  /// **'Course Type'**
  String get trainProgramCourseType;

  /// No description provided for @trainProgramExamType.
  ///
  /// In en, this message translates to:
  /// **'Exam Type'**
  String get trainProgramExamType;

  /// No description provided for @trainProgramTeachingMethod.
  ///
  /// In en, this message translates to:
  /// **'Teaching Method'**
  String get trainProgramTeachingMethod;

  /// No description provided for @trainProgramCourseHoursDetail.
  ///
  /// In en, this message translates to:
  /// **'Course Hours Detail'**
  String get trainProgramCourseHoursDetail;

  /// No description provided for @trainProgramWeekHours.
  ///
  /// In en, this message translates to:
  /// **'Weekly Hours'**
  String get trainProgramWeekHours;

  /// No description provided for @trainProgramActualHours.
  ///
  /// In en, this message translates to:
  /// **'Practice Hours'**
  String get trainProgramActualHours;

  /// No description provided for @trainProgramOpenCourse.
  ///
  /// In en, this message translates to:
  /// **'Open Course'**
  String get trainProgramOpenCourse;

  /// No description provided for @trainProgramCourseArrangement.
  ///
  /// In en, this message translates to:
  /// **'Course Arrangement'**
  String get trainProgramCourseArrangement;

  /// No description provided for @trainProgramPlanName.
  ///
  /// In en, this message translates to:
  /// **'Plan Name'**
  String get trainProgramPlanName;

  /// No description provided for @trainProgramCourseAttribute.
  ///
  /// In en, this message translates to:
  /// **'Course Attribute'**
  String get trainProgramCourseAttribute;

  /// No description provided for @trainProgramAcademicYear.
  ///
  /// In en, this message translates to:
  /// **'Academic Year'**
  String get trainProgramAcademicYear;

  /// No description provided for @trainProgramSemester.
  ///
  /// In en, this message translates to:
  /// **'Semester'**
  String get trainProgramSemester;

  /// No description provided for @trainProgramExperimentHours.
  ///
  /// In en, this message translates to:
  /// **'Experiment Hours'**
  String get trainProgramExperimentHours;

  /// No description provided for @planCompletion.
  ///
  /// In en, this message translates to:
  /// **'Plan Completion'**
  String get planCompletion;

  /// No description provided for @planCompletionDesc.
  ///
  /// In en, this message translates to:
  /// **'View progress of each training program module'**
  String get planCompletionDesc;

  /// No description provided for @planCompletionNoData.
  ///
  /// In en, this message translates to:
  /// **'No plan completion data'**
  String get planCompletionNoData;

  /// No description provided for @planCompletionTotalEarned.
  ///
  /// In en, this message translates to:
  /// **'Earned Credits'**
  String get planCompletionTotalEarned;

  /// No description provided for @planCompletionCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get planCompletionCompleted;

  /// No description provided for @planCompletionCredits.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get planCompletionCredits;

  /// No description provided for @planCompletionCreditsUnit.
  ///
  /// In en, this message translates to:
  /// **'cr'**
  String get planCompletionCreditsUnit;

  /// No description provided for @planCompletionCourses.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get planCompletionCourses;

  /// No description provided for @planCompletionPlanFallback.
  ///
  /// In en, this message translates to:
  /// **'Training Program'**
  String get planCompletionPlanFallback;

  /// No description provided for @planCompletionRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests, please try again later'**
  String get planCompletionRateLimited;

  /// No description provided for @planCompletionSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search course name'**
  String get planCompletionSearchHint;

  /// No description provided for @planCompletionSearchTip.
  ///
  /// In en, this message translates to:
  /// **'Enter a keyword to search courses in the training program. Tap a result to jump to its position in the program.'**
  String get planCompletionSearchTip;

  /// No description provided for @planCompletionSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching courses'**
  String get planCompletionSearchEmpty;

  /// No description provided for @ccylTitle.
  ///
  /// In en, this message translates to:
  /// **'Second Classroom'**
  String get ccylTitle;

  /// No description provided for @ccylDesc.
  ///
  /// In en, this message translates to:
  /// **'Browse activities, participate, make reservations'**
  String get ccylDesc;

  /// No description provided for @ccylSearchActivities.
  ///
  /// In en, this message translates to:
  /// **'Activity Search'**
  String get ccylSearchActivities;

  /// No description provided for @ccylMyActivities.
  ///
  /// In en, this message translates to:
  /// **'My Activities'**
  String get ccylMyActivities;

  /// No description provided for @ccylOrderedActivities.
  ///
  /// In en, this message translates to:
  /// **'Reserved'**
  String get ccylOrderedActivities;

  /// No description provided for @ccylMyCredits.
  ///
  /// In en, this message translates to:
  /// **'Credit List'**
  String get ccylMyCredits;

  /// No description provided for @ccylSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get ccylSelect;

  /// No description provided for @ccylSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get ccylSelectAll;

  /// No description provided for @ccylExportEmail.
  ///
  /// In en, this message translates to:
  /// **'Export to Email'**
  String get ccylExportEmail;

  /// No description provided for @ccylEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'QQ Email'**
  String get ccylEmailAddress;

  /// No description provided for @ccylEmailHint.
  ///
  /// In en, this message translates to:
  /// **'Enter QQ email to receive the report'**
  String get ccylEmailHint;

  /// No description provided for @ccylSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search activity name'**
  String get ccylSearchHint;

  /// No description provided for @ccylHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get ccylHours;

  /// No description provided for @ccylAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get ccylAvailable;

  /// No description provided for @ccylInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get ccylInProgress;

  /// No description provided for @ccylCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get ccylCompleted;

  /// No description provided for @ccylSubscribed.
  ///
  /// In en, this message translates to:
  /// **'Subscribed'**
  String get ccylSubscribed;

  /// No description provided for @ccylSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get ccylSubscribe;

  /// No description provided for @ccylCancelSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Cancel Subscribe'**
  String get ccylCancelSubscribe;

  /// No description provided for @ccylSubscribeSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subscribed successfully'**
  String get ccylSubscribeSuccess;

  /// No description provided for @ccylCancelSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subscription cancelled successfully'**
  String get ccylCancelSuccess;

  /// No description provided for @ccylActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Action failed'**
  String get ccylActionFailed;

  /// No description provided for @ccylSignUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get ccylSignUp;

  /// No description provided for @ccylCancelSignUp.
  ///
  /// In en, this message translates to:
  /// **'Cancel Sign Up'**
  String get ccylCancelSignUp;

  /// No description provided for @ccylSelectScoreType.
  ///
  /// In en, this message translates to:
  /// **'Select ability type to improve'**
  String get ccylSelectScoreType;

  /// No description provided for @ccylSignUpSuccess.
  ///
  /// In en, this message translates to:
  /// **'Signed up successfully'**
  String get ccylSignUpSuccess;

  /// No description provided for @ccylNoScoreType.
  ///
  /// In en, this message translates to:
  /// **'No ability types available'**
  String get ccylNoScoreType;

  /// No description provided for @ccylCurrentValue.
  ///
  /// In en, this message translates to:
  /// **'Current value'**
  String get ccylCurrentValue;

  /// No description provided for @ccylBindRequired.
  ///
  /// In en, this message translates to:
  /// **'Please bind your Second Classroom account first'**
  String get ccylBindRequired;

  /// No description provided for @ccylBindTitle.
  ///
  /// In en, this message translates to:
  /// **'Bind Second Classroom'**
  String get ccylBindTitle;

  /// No description provided for @ccylBindDesc.
  ///
  /// In en, this message translates to:
  /// **'Bind your Second Classroom account to view activities'**
  String get ccylBindDesc;

  /// No description provided for @ccylDoBind.
  ///
  /// In en, this message translates to:
  /// **'Bind Second Classroom'**
  String get ccylDoBind;

  /// No description provided for @ccylBindHelp.
  ///
  /// In en, this message translates to:
  /// **'Click button to bind automatically'**
  String get ccylBindHelp;

  /// No description provided for @ccylActivitySeries.
  ///
  /// In en, this message translates to:
  /// **'Activity Series'**
  String get ccylActivitySeries;

  /// No description provided for @ccylActivityDetail.
  ///
  /// In en, this message translates to:
  /// **'Activity Detail'**
  String get ccylActivityDetail;

  /// No description provided for @ccylActivityInfo.
  ///
  /// In en, this message translates to:
  /// **'Activity Info'**
  String get ccylActivityInfo;

  /// No description provided for @ccylTimeInfo.
  ///
  /// In en, this message translates to:
  /// **'Time Info'**
  String get ccylTimeInfo;

  /// No description provided for @ccylLocationInfo.
  ///
  /// In en, this message translates to:
  /// **'Location Info'**
  String get ccylLocationInfo;

  /// No description provided for @ccylContactInfo.
  ///
  /// In en, this message translates to:
  /// **'Contact Info'**
  String get ccylContactInfo;

  /// No description provided for @ccylStarLevel.
  ///
  /// In en, this message translates to:
  /// **'Star Level'**
  String get ccylStarLevel;

  /// No description provided for @ccylQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get ccylQuality;

  /// No description provided for @ccylScoreType.
  ///
  /// In en, this message translates to:
  /// **'Score Type'**
  String get ccylScoreType;

  /// No description provided for @ccylLiablePerson.
  ///
  /// In en, this message translates to:
  /// **'Liable Person'**
  String get ccylLiablePerson;

  /// No description provided for @ccylLiablePhone.
  ///
  /// In en, this message translates to:
  /// **'Contact Phone'**
  String get ccylLiablePhone;

  /// No description provided for @ccylLiableTeacher.
  ///
  /// In en, this message translates to:
  /// **'Liable Teacher'**
  String get ccylLiableTeacher;

  /// No description provided for @ccylActivities.
  ///
  /// In en, this message translates to:
  /// **'Activities'**
  String get ccylActivities;

  /// No description provided for @ccylQuota.
  ///
  /// In en, this message translates to:
  /// **'Quota'**
  String get ccylQuota;

  /// No description provided for @ccylActivityTarget.
  ///
  /// In en, this message translates to:
  /// **'Activity Target'**
  String get ccylActivityTarget;

  /// No description provided for @ccylActivityTime.
  ///
  /// In en, this message translates to:
  /// **'Activity Time'**
  String get ccylActivityTime;

  /// No description provided for @ccylEnrollTime.
  ///
  /// In en, this message translates to:
  /// **'Enrollment Time'**
  String get ccylEnrollTime;

  /// No description provided for @ccylActivityAddress.
  ///
  /// In en, this message translates to:
  /// **'Activity Address'**
  String get ccylActivityAddress;

  /// No description provided for @ccylContactPhone.
  ///
  /// In en, this message translates to:
  /// **'Contact Phone'**
  String get ccylContactPhone;

  /// No description provided for @ccylSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get ccylSignIn;

  /// No description provided for @ccylSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get ccylSignOut;

  /// No description provided for @ccylEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get ccylEnabled;

  /// No description provided for @ccylDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get ccylDisabled;

  /// No description provided for @ccylSeriesName.
  ///
  /// In en, this message translates to:
  /// **'Series Name'**
  String get ccylSeriesName;

  /// No description provided for @ccylOrganizer.
  ///
  /// In en, this message translates to:
  /// **'Organizer'**
  String get ccylOrganizer;

  /// No description provided for @ccylStatusEnrolling.
  ///
  /// In en, this message translates to:
  /// **'Enrolling'**
  String get ccylStatusEnrolling;

  /// No description provided for @ccylStatusNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not Started'**
  String get ccylStatusNotStarted;

  /// No description provided for @ccylFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get ccylFilter;

  /// No description provided for @ccylFilterStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get ccylFilterStatus;

  /// No description provided for @ccylFilterClassHour.
  ///
  /// In en, this message translates to:
  /// **'Class Hours'**
  String get ccylFilterClassHour;

  /// No description provided for @ccylFilterLevel.
  ///
  /// In en, this message translates to:
  /// **'Activity Level'**
  String get ccylFilterLevel;

  /// No description provided for @ccylFilterOrganizer.
  ///
  /// In en, this message translates to:
  /// **'Organizer'**
  String get ccylFilterOrganizer;

  /// No description provided for @ccylFilterUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get ccylFilterUnlimited;

  /// No description provided for @ccylFilterReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get ccylFilterReset;

  /// No description provided for @ccylFilterApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get ccylFilterApply;

  /// No description provided for @ccylFilterClear.
  ///
  /// In en, this message translates to:
  /// **'Clear Filters'**
  String get ccylFilterClear;

  /// No description provided for @ccylFilterMinHoursValue.
  ///
  /// In en, this message translates to:
  /// **'{hours}+ class hours'**
  String ccylFilterMinHoursValue(int hours);

  /// No description provided for @ccylFilterNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No activities match the filters'**
  String get ccylFilterNoMatch;

  /// No description provided for @ccylFilterLocalHint.
  ///
  /// In en, this message translates to:
  /// **'Status and class-hour filters apply to the {count} loaded activities'**
  String ccylFilterLocalHint(int count);

  /// No description provided for @ccylFilterChooseOrganizer.
  ///
  /// In en, this message translates to:
  /// **'Choose Organizer'**
  String get ccylFilterChooseOrganizer;

  /// No description provided for @ccylFilterSearchOrganizer.
  ///
  /// In en, this message translates to:
  /// **'Search organizer'**
  String get ccylFilterSearchOrganizer;

  /// No description provided for @ccylFilterNoOrganizer.
  ///
  /// In en, this message translates to:
  /// **'No matching organizer'**
  String get ccylFilterNoOrganizer;

  /// No description provided for @ccylLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get ccylLoadMore;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No Data'**
  String get noData;

  /// No description provided for @noFreeClassrooms.
  ///
  /// In en, this message translates to:
  /// **'No free classrooms right now'**
  String get noFreeClassrooms;

  /// No description provided for @networkDeviceQuery.
  ///
  /// In en, this message translates to:
  /// **'Network Device Query'**
  String get networkDeviceQuery;

  /// No description provided for @networkDeviceQueryDesc.
  ///
  /// In en, this message translates to:
  /// **'Query campus network account and online devices'**
  String get networkDeviceQueryDesc;

  /// No description provided for @networkDeviceUserInfo.
  ///
  /// In en, this message translates to:
  /// **'User Information'**
  String get networkDeviceUserInfo;

  /// No description provided for @networkDeviceOnlineDevices.
  ///
  /// In en, this message translates to:
  /// **'Online Devices'**
  String get networkDeviceOnlineDevices;

  /// No description provided for @networkDeviceDeviceId.
  ///
  /// In en, this message translates to:
  /// **'Device ID'**
  String get networkDeviceDeviceId;

  /// No description provided for @networkDeviceIp.
  ///
  /// In en, this message translates to:
  /// **'IP Address'**
  String get networkDeviceIp;

  /// No description provided for @networkDeviceForceOffline.
  ///
  /// In en, this message translates to:
  /// **'Force Offline'**
  String get networkDeviceForceOffline;

  /// No description provided for @networkDeviceConfirmOffline.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to offline this device?'**
  String get networkDeviceConfirmOffline;

  /// No description provided for @networkDeviceOperationSuccess.
  ///
  /// In en, this message translates to:
  /// **'Operation successful'**
  String get networkDeviceOperationSuccess;

  /// No description provided for @showPrivacyInfo.
  ///
  /// In en, this message translates to:
  /// **'Show personal information'**
  String get showPrivacyInfo;

  /// No description provided for @hidePrivacyInfo.
  ///
  /// In en, this message translates to:
  /// **'Hide personal information'**
  String get hidePrivacyInfo;

  /// No description provided for @passpointTitle.
  ///
  /// In en, this message translates to:
  /// **'Passive Authentication'**
  String get passpointTitle;

  /// No description provided for @passpointDesc.
  ///
  /// In en, this message translates to:
  /// **'Bind device MAC to auto authenticate on campus network'**
  String get passpointDesc;

  /// No description provided for @passpointAddDevice.
  ///
  /// In en, this message translates to:
  /// **'Add Device'**
  String get passpointAddDevice;

  /// No description provided for @passpointUserInfo.
  ///
  /// In en, this message translates to:
  /// **'User Information'**
  String get passpointUserInfo;

  /// No description provided for @passpointUserGroup.
  ///
  /// In en, this message translates to:
  /// **'User Group'**
  String get passpointUserGroup;

  /// No description provided for @passpointAccountState.
  ///
  /// In en, this message translates to:
  /// **'Account State'**
  String get passpointAccountState;

  /// No description provided for @passpointOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get passpointOnline;

  /// No description provided for @passpointOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get passpointOffline;

  /// No description provided for @passpointMyDevices.
  ///
  /// In en, this message translates to:
  /// **'My Devices'**
  String get passpointMyDevices;

  /// No description provided for @passpointExpireTime.
  ///
  /// In en, this message translates to:
  /// **'Expire Time'**
  String get passpointExpireTime;

  /// No description provided for @passpointExpireLongest.
  ///
  /// In en, this message translates to:
  /// **'Max 6 years'**
  String get passpointExpireLongest;

  /// No description provided for @passpointExit.
  ///
  /// In en, this message translates to:
  /// **'Device Exit'**
  String get passpointExit;

  /// No description provided for @passpointMac.
  ///
  /// In en, this message translates to:
  /// **'MAC Address'**
  String get passpointMac;

  /// No description provided for @passpointCancelAuth.
  ///
  /// In en, this message translates to:
  /// **'Cancel Passive Auth'**
  String get passpointCancelAuth;

  /// No description provided for @passpointCancelAuthConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to cancel passive authentication for this device?'**
  String get passpointCancelAuthConfirm;

  /// No description provided for @passpointOperationSuccess.
  ///
  /// In en, this message translates to:
  /// **'Operation successful'**
  String get passpointOperationSuccess;

  /// No description provided for @operationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed'**
  String get operationFailed;

  /// No description provided for @passpointMacRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter MAC'**
  String get passpointMacRequired;

  /// No description provided for @passpointMacInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid MAC format, need 12 hex digits'**
  String get passpointMacInvalid;

  /// No description provided for @passpointExpireRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter binding validity'**
  String get passpointExpireRequired;

  /// No description provided for @passpointExpireInvalid.
  ///
  /// In en, this message translates to:
  /// **'Validity must be between 0 and 365'**
  String get passpointExpireInvalid;

  /// No description provided for @passpointExpireHint.
  ///
  /// In en, this message translates to:
  /// **'0-365 days, 0 means max 6 years'**
  String get passpointExpireHint;

  /// No description provided for @passpointAddWarning.
  ///
  /// In en, this message translates to:
  /// **'Note: once passive authentication is enabled, the device will auto join the campus network and dormitory traffic will be billed. Please use with caution!'**
  String get passpointAddWarning;

  /// No description provided for @captchaLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load captcha'**
  String get captchaLoadFailed;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'Network error'**
  String get networkError;

  /// No description provided for @calendarRefreshSuccess.
  ///
  /// In en, this message translates to:
  /// **'Calendar updated'**
  String get calendarRefreshSuccess;

  /// No description provided for @invalidCaptcha.
  ///
  /// In en, this message translates to:
  /// **'Invalid captcha, please try again'**
  String get invalidCaptcha;

  /// No description provided for @loginFailedWillLock.
  ///
  /// In en, this message translates to:
  /// **'Login failed, {count} more attempt(s) will lock your account'**
  String loginFailedWillLock(int count);

  /// No description provided for @loginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Logged in successfully'**
  String get loginSuccess;

  /// No description provided for @ccylBindFailed.
  ///
  /// In en, this message translates to:
  /// **'Binding failed, please try again later'**
  String get ccylBindFailed;

  /// No description provided for @ccylActivityLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load activity'**
  String get ccylActivityLoadFailed;

  /// No description provided for @networkOfflineFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to offline device'**
  String get networkOfflineFailed;

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed'**
  String get importFailed;

  /// No description provided for @balanceQuery.
  ///
  /// In en, this message translates to:
  /// **'Electricity Query'**
  String get balanceQuery;

  /// No description provided for @balanceQueryDesc.
  ///
  /// In en, this message translates to:
  /// **'Query lighting and AC electricity balance'**
  String get balanceQueryDesc;

  /// No description provided for @electricityFee.
  ///
  /// In en, this message translates to:
  /// **'Lighting'**
  String get electricityFee;

  /// No description provided for @acFee.
  ///
  /// In en, this message translates to:
  /// **'AC Power'**
  String get acFee;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get balance;

  /// No description provided for @unitKwh.
  ///
  /// In en, this message translates to:
  /// **'kWh'**
  String get unitKwh;

  /// No description provided for @bindRoom.
  ///
  /// In en, this message translates to:
  /// **'Bind Room'**
  String get bindRoom;

  /// No description provided for @bindNewRoom.
  ///
  /// In en, this message translates to:
  /// **'Bind New Room'**
  String get bindNewRoom;

  /// No description provided for @switchRoom.
  ///
  /// In en, this message translates to:
  /// **'Switch Room'**
  String get switchRoom;

  /// No description provided for @deleteRoom.
  ///
  /// In en, this message translates to:
  /// **'Delete Room'**
  String get deleteRoom;

  /// No description provided for @selectUnit.
  ///
  /// In en, this message translates to:
  /// **'Select Unit'**
  String get selectUnit;

  /// No description provided for @stepCampus.
  ///
  /// In en, this message translates to:
  /// **'Cmp'**
  String get stepCampus;

  /// No description provided for @stepBuilding.
  ///
  /// In en, this message translates to:
  /// **'Bld'**
  String get stepBuilding;

  /// No description provided for @stepUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get stepUnit;

  /// No description provided for @stepInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get stepInfo;

  /// No description provided for @inputBindingInfo.
  ///
  /// In en, this message translates to:
  /// **'Input Binding Info'**
  String get inputBindingInfo;

  /// No description provided for @cusName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get cusName;

  /// No description provided for @roomNumber.
  ///
  /// In en, this message translates to:
  /// **'Room Number'**
  String get roomNumber;

  /// No description provided for @roomNumberHint.
  ///
  /// In en, this message translates to:
  /// **'Enter room number, e.g. 301C'**
  String get roomNumberHint;

  /// No description provided for @pricePerUnit.
  ///
  /// In en, this message translates to:
  /// **'Price per unit'**
  String get pricePerUnit;

  /// No description provided for @balanceQueryNoBinding.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t bound any room yet, please bind first'**
  String get balanceQueryNoBinding;

  /// No description provided for @balanceTrend.
  ///
  /// In en, this message translates to:
  /// **'Usage Trend'**
  String get balanceTrend;

  /// No description provided for @balanceTrendDailyAvgCost.
  ///
  /// In en, this message translates to:
  /// **'Daily Avg Cost'**
  String get balanceTrendDailyAvgCost;

  /// No description provided for @balanceTrendTotalCost.
  ///
  /// In en, this message translates to:
  /// **'Total Cost'**
  String get balanceTrendTotalCost;

  /// No description provided for @balanceTrendTotalKwh.
  ///
  /// In en, this message translates to:
  /// **'Total Consumption'**
  String get balanceTrendTotalKwh;

  /// No description provided for @balanceTrendTotalDays.
  ///
  /// In en, this message translates to:
  /// **'Statistical Days'**
  String get balanceTrendTotalDays;

  /// No description provided for @balanceTrendCurrentPrice.
  ///
  /// In en, this message translates to:
  /// **'Current Price'**
  String get balanceTrendCurrentPrice;

  /// No description provided for @balanceTrendRecordCount.
  ///
  /// In en, this message translates to:
  /// **'Raw Record Count'**
  String get balanceTrendRecordCount;

  /// No description provided for @balanceTrendRecordRange.
  ///
  /// In en, this message translates to:
  /// **'Record Time Range'**
  String get balanceTrendRecordRange;

  /// No description provided for @balanceTrendSkippedRecharge.
  ///
  /// In en, this message translates to:
  /// **'Skipped Recharge Segments'**
  String get balanceTrendSkippedRecharge;

  /// No description provided for @balanceTrendNoData.
  ///
  /// In en, this message translates to:
  /// **'No history data yet. Refresh the page to start recording.'**
  String get balanceTrendNoData;

  /// No description provided for @balanceTrendTimeRange7.
  ///
  /// In en, this message translates to:
  /// **'Last 7d'**
  String get balanceTrendTimeRange7;

  /// No description provided for @balanceTrendTimeRange30.
  ///
  /// In en, this message translates to:
  /// **'Last 30d'**
  String get balanceTrendTimeRange30;

  /// No description provided for @balanceTrendTimeRange90.
  ///
  /// In en, this message translates to:
  /// **'Last 90d'**
  String get balanceTrendTimeRange90;

  /// No description provided for @balanceTrendTimeRangeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get balanceTrendTimeRangeCustom;

  /// No description provided for @balanceTrendCustomStart.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get balanceTrendCustomStart;

  /// No description provided for @balanceTrendCustomEnd.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get balanceTrendCustomEnd;

  /// No description provided for @balanceTrendRawRecords.
  ///
  /// In en, this message translates to:
  /// **'Raw Records'**
  String get balanceTrendRawRecords;

  /// No description provided for @balanceTrendYAxisBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance (kWh)'**
  String get balanceTrendYAxisBalance;

  /// No description provided for @balanceTrendTooltipPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get balanceTrendTooltipPrice;

  /// No description provided for @balanceTrendUnitYuanPerKwh.
  ///
  /// In en, this message translates to:
  /// **'CNY/kWh'**
  String get balanceTrendUnitYuanPerKwh;

  /// No description provided for @balanceTrendKnownRecharges.
  ///
  /// In en, this message translates to:
  /// **'Matched Recharges'**
  String get balanceTrendKnownRecharges;

  /// No description provided for @balanceTrendShareSync.
  ///
  /// In en, this message translates to:
  /// **'Dorm Sync'**
  String get balanceTrendShareSync;

  /// No description provided for @balanceTrendExportGzipToggle.
  ///
  /// In en, this message translates to:
  /// **'Compress with Gzip'**
  String get balanceTrendExportGzipToggle;

  /// No description provided for @balanceTrendExportGzipDesc.
  ///
  /// In en, this message translates to:
  /// **'Shortens long histories; import auto-detects'**
  String get balanceTrendExportGzipDesc;

  /// No description provided for @balanceTrendExportJson.
  ///
  /// In en, this message translates to:
  /// **'Copy Export Data'**
  String get balanceTrendExportJson;

  /// No description provided for @balanceTrendExportJsonDesc.
  ///
  /// In en, this message translates to:
  /// **'Samples & order IDs/amounts only (no student ID or name)'**
  String get balanceTrendExportJsonDesc;

  /// No description provided for @balanceTrendImportClipboard.
  ///
  /// In en, this message translates to:
  /// **'Import from Clipboard'**
  String get balanceTrendImportClipboard;

  /// No description provided for @balanceTrendImportClipboardDesc.
  ///
  /// In en, this message translates to:
  /// **'Auto-detects plain JSON or Gzip and merges idempotently'**
  String get balanceTrendImportClipboardDesc;

  /// No description provided for @balanceTrendClipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Clipboard is empty. Copy your roommate\'s exported data first.'**
  String get balanceTrendClipboardEmpty;

  /// No description provided for @balanceTrendReplyExport.
  ///
  /// In en, this message translates to:
  /// **'Copy Reply'**
  String get balanceTrendReplyExport;

  /// No description provided for @balanceTrendCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get balanceTrendCopied;

  /// No description provided for @balanceTrendImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Import completed'**
  String get balanceTrendImportSuccess;

  /// No description provided for @balanceQuerySettings.
  ///
  /// In en, this message translates to:
  /// **'Balance Query Settings'**
  String get balanceQuerySettings;

  /// No description provided for @autoSampleBalanceOnLogin.
  ///
  /// In en, this message translates to:
  /// **'Auto-collect balance details on login'**
  String get autoSampleBalanceOnLogin;

  /// No description provided for @autoSampleBalanceOnLoginDesc.
  ///
  /// In en, this message translates to:
  /// **'When payment session is ready and over 2 hours since the last record, automatically query electricity and AC balances once to improve statistics'**
  String get autoSampleBalanceOnLoginDesc;

  /// No description provided for @scuLoginDisclaimerPwd.
  ///
  /// In en, this message translates to:
  /// **'When \'Remember Password\' is enabled, your password is encrypted and stored locally using system-level encryption'**
  String get scuLoginDisclaimerPwd;

  /// No description provided for @scuLoginDisclaimerOcr.
  ///
  /// In en, this message translates to:
  /// **'Captcha is recognized by a local OCR model'**
  String get scuLoginDisclaimerOcr;

  /// No description provided for @scuLoginDisclaimerPrivacy.
  ///
  /// In en, this message translates to:
  /// **'We do not collect any personal information'**
  String get scuLoginDisclaimerPrivacy;

  /// No description provided for @scuLoginPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Password is the unified identity authentication password, not the academic affairs password'**
  String get scuLoginPasswordHint;

  /// No description provided for @openSourceLicenseDesc.
  ///
  /// In en, this message translates to:
  /// **'This app is open-sourced under AGPL-3.0'**
  String get openSourceLicenseDesc;

  /// No description provided for @openSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-Source Licenses'**
  String get openSourceLicenses;

  /// No description provided for @academicCalendar.
  ///
  /// In en, this message translates to:
  /// **'Academic Calendar'**
  String get academicCalendar;

  /// No description provided for @academicCalendarDesc.
  ///
  /// In en, this message translates to:
  /// **'View SCU academic calendar and semester schedule'**
  String get academicCalendarDesc;

  /// No description provided for @campusNotices.
  ///
  /// In en, this message translates to:
  /// **'JWC Notices'**
  String get campusNotices;

  /// No description provided for @campusNoticesDesc.
  ///
  /// In en, this message translates to:
  /// **'View SCU Academic Affairs notices'**
  String get campusNoticesDesc;

  /// No description provided for @campusNoticesExternalLink.
  ///
  /// In en, this message translates to:
  /// **'This is an external page, please open in browser to view'**
  String get campusNoticesExternalLink;

  /// No description provided for @campusNoticesOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get campusNoticesOpenInBrowser;

  /// No description provided for @campusNoticesConfirmOpenLink.
  ///
  /// In en, this message translates to:
  /// **'This link will open in an external browser. Continue?\n\n{url}'**
  String campusNoticesConfirmOpenLink(String url);

  /// No description provided for @selectAcademicYear.
  ///
  /// In en, this message translates to:
  /// **'Select Academic Year'**
  String get selectAcademicYear;

  /// No description provided for @userInfoLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading user info...'**
  String get userInfoLoading;

  /// No description provided for @userInfoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load user info'**
  String get userInfoLoadFailed;

  /// No description provided for @userInfoRetry.
  ///
  /// In en, this message translates to:
  /// **'Tap to retry'**
  String get userInfoRetry;

  /// No description provided for @labelBookBorrowCount.
  ///
  /// In en, this message translates to:
  /// **'Books Borrowed'**
  String get labelBookBorrowCount;

  /// No description provided for @labelCampusCardBalance.
  ///
  /// In en, this message translates to:
  /// **'Card Balance'**
  String get labelCampusCardBalance;

  /// No description provided for @labelNetworkFeeBalance.
  ///
  /// In en, this message translates to:
  /// **'Network Fee'**
  String get labelNetworkFeeBalance;

  /// No description provided for @customDock.
  ///
  /// In en, this message translates to:
  /// **'Custom Dock'**
  String get customDock;

  /// No description provided for @dockPreview.
  ///
  /// In en, this message translates to:
  /// **'Dock Preview'**
  String get dockPreview;

  /// No description provided for @resetDock.
  ///
  /// In en, this message translates to:
  /// **'Reset to Default'**
  String get resetDock;

  /// No description provided for @dockResetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reset dock bar to default configuration?'**
  String get dockResetConfirm;

  /// No description provided for @dockLabelCourse.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get dockLabelCourse;

  /// No description provided for @dockLabelCampus.
  ///
  /// In en, this message translates to:
  /// **'Campus'**
  String get dockLabelCampus;

  /// No description provided for @dockLabelProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get dockLabelProfile;

  /// No description provided for @dockLabelGrades.
  ///
  /// In en, this message translates to:
  /// **'Grades'**
  String get dockLabelGrades;

  /// No description provided for @dockLabelCcyl.
  ///
  /// In en, this message translates to:
  /// **'CCYL'**
  String get dockLabelCcyl;

  /// No description provided for @dockLabelPlanCompletion.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get dockLabelPlanCompletion;

  /// No description provided for @dockLabelTrainProgram.
  ///
  /// In en, this message translates to:
  /// **'Program'**
  String get dockLabelTrainProgram;

  /// No description provided for @dockLabelClassroom.
  ///
  /// In en, this message translates to:
  /// **'Classroom'**
  String get dockLabelClassroom;

  /// No description provided for @dockLabelNetworkDevice.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get dockLabelNetworkDevice;

  /// No description provided for @dockLabelBalanceQuery.
  ///
  /// In en, this message translates to:
  /// **'Electricity'**
  String get dockLabelBalanceQuery;

  /// No description provided for @dockLabelClassScheduleInquiry.
  ///
  /// In en, this message translates to:
  /// **'Class Schedule'**
  String get dockLabelClassScheduleInquiry;

  /// No description provided for @dockLabelAcademicCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get dockLabelAcademicCalendar;

  /// No description provided for @fitnessTest.
  ///
  /// In en, this message translates to:
  /// **'Fitness Test'**
  String get fitnessTest;

  /// No description provided for @fitnessTestDesc.
  ///
  /// In en, this message translates to:
  /// **'Query fitness test scores and view notices'**
  String get fitnessTestDesc;

  /// No description provided for @fitnessTestNotices.
  ///
  /// In en, this message translates to:
  /// **'Notices'**
  String get fitnessTestNotices;

  /// No description provided for @fitnessTestScores.
  ///
  /// In en, this message translates to:
  /// **'Scores'**
  String get fitnessTestScores;

  /// No description provided for @fitnessTestTotalScore.
  ///
  /// In en, this message translates to:
  /// **'Total Score'**
  String get fitnessTestTotalScore;

  /// No description provided for @fitnessTestYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get fitnessTestYear;

  /// No description provided for @fitnessTestNoScore.
  ///
  /// In en, this message translates to:
  /// **'No fitness test scores for this year'**
  String get fitnessTestNoScore;

  /// No description provided for @fitnessTestStudentNum.
  ///
  /// In en, this message translates to:
  /// **'Student ID'**
  String get fitnessTestStudentNum;

  /// No description provided for @fitnessTestStudentName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fitnessTestStudentName;

  /// No description provided for @fitnessTestSex.
  ///
  /// In en, this message translates to:
  /// **'Sex'**
  String get fitnessTestSex;

  /// No description provided for @fitnessTestReportType.
  ///
  /// In en, this message translates to:
  /// **'Report Type'**
  String get fitnessTestReportType;

  /// No description provided for @fitnessTestReportStatus.
  ///
  /// In en, this message translates to:
  /// **'Report Status'**
  String get fitnessTestReportStatus;

  /// No description provided for @fitnessTestStudentYear.
  ///
  /// In en, this message translates to:
  /// **'Year Level'**
  String get fitnessTestStudentYear;

  /// No description provided for @fitnessTestBmi.
  ///
  /// In en, this message translates to:
  /// **'Height/Weight'**
  String get fitnessTestBmi;

  /// No description provided for @fitnessTestVitalCapacity.
  ///
  /// In en, this message translates to:
  /// **'Vital Capacity'**
  String get fitnessTestVitalCapacity;

  /// No description provided for @fitnessTestStandingLongJump.
  ///
  /// In en, this message translates to:
  /// **'Standing Long Jump'**
  String get fitnessTestStandingLongJump;

  /// No description provided for @fitnessTestSitAndReach.
  ///
  /// In en, this message translates to:
  /// **'Sit and Reach'**
  String get fitnessTestSitAndReach;

  /// No description provided for @fitnessTestPullUp.
  ///
  /// In en, this message translates to:
  /// **'Pull-ups'**
  String get fitnessTestPullUp;

  /// No description provided for @fitnessTestSitUp.
  ///
  /// In en, this message translates to:
  /// **'Sit-ups'**
  String get fitnessTestSitUp;

  /// No description provided for @fitnessTestFiftyMeters.
  ///
  /// In en, this message translates to:
  /// **'50m Sprint'**
  String get fitnessTestFiftyMeters;

  /// No description provided for @fitnessTestRun.
  ///
  /// In en, this message translates to:
  /// **'800/1000m Run'**
  String get fitnessTestRun;

  /// No description provided for @fitnessTestReadCount.
  ///
  /// In en, this message translates to:
  /// **'reads'**
  String get fitnessTestReadCount;

  /// No description provided for @fitnessTestSticky.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get fitnessTestSticky;

  /// No description provided for @dockLabelFitnessTest.
  ///
  /// In en, this message translates to:
  /// **'Fitness'**
  String get dockLabelFitnessTest;

  /// No description provided for @dockLabelNotice.
  ///
  /// In en, this message translates to:
  /// **'Notice'**
  String get dockLabelNotice;

  /// No description provided for @dockLabelDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get dockLabelDownloads;

  /// No description provided for @eulaTitle.
  ///
  /// In en, this message translates to:
  /// **'User Agreement'**
  String get eulaTitle;

  /// No description provided for @eulaAgreeCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I have read and agree to the User Agreement and Privacy Policy'**
  String get eulaAgreeCheckbox;

  /// No description provided for @eulaAgree.
  ///
  /// In en, this message translates to:
  /// **'Agree'**
  String get eulaAgree;

  /// No description provided for @eulaDisagree.
  ///
  /// In en, this message translates to:
  /// **'Disagree'**
  String get eulaDisagree;

  /// No description provided for @revokeEula.
  ///
  /// In en, this message translates to:
  /// **'Revoke User Agreement'**
  String get revokeEula;

  /// No description provided for @revokeEulaConfirm.
  ///
  /// In en, this message translates to:
  /// **'After revoking, you will need to agree to the user agreement again to continue using. Are you sure?'**
  String get revokeEulaConfirm;

  /// No description provided for @eulaAgreedVersion.
  ///
  /// In en, this message translates to:
  /// **'Agreed version v{version}'**
  String eulaAgreedVersion(String version);

  /// No description provided for @addWidgetPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Widget'**
  String get addWidgetPageTitle;

  /// No description provided for @addWidgetDesc.
  ///
  /// In en, this message translates to:
  /// **'Add course schedule widgets to your home screen for quick access.'**
  String get addWidgetDesc;

  /// No description provided for @widgetSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small (2×2)'**
  String get widgetSizeSmall;

  /// No description provided for @widgetSizeSmallDesc.
  ///
  /// In en, this message translates to:
  /// **'Shows today\'s next 2 courses'**
  String get widgetSizeSmallDesc;

  /// No description provided for @widgetSizeMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium (4×2)'**
  String get widgetSizeMedium;

  /// No description provided for @widgetSizeMediumDesc.
  ///
  /// In en, this message translates to:
  /// **'Shows header and 2 course cards'**
  String get widgetSizeMediumDesc;

  /// No description provided for @widgetSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large (4×4)'**
  String get widgetSizeLarge;

  /// No description provided for @widgetSizeLargeDesc.
  ///
  /// In en, this message translates to:
  /// **'Shows header and up to 4 course cards'**
  String get widgetSizeLargeDesc;

  /// No description provided for @pinWidgetButton.
  ///
  /// In en, this message translates to:
  /// **'Add to Home'**
  String get pinWidgetButton;

  /// No description provided for @pinWidgetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Widget added to home screen'**
  String get pinWidgetSuccess;

  /// No description provided for @pinWidgetNotSupported.
  ///
  /// In en, this message translates to:
  /// **'Widget pinning is not supported on this device'**
  String get pinWidgetNotSupported;

  /// No description provided for @pinWidgetRequested.
  ///
  /// In en, this message translates to:
  /// **'Pin request sent — confirm in the system dialog to add the widget'**
  String get pinWidgetRequested;

  /// No description provided for @pinWidgetFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Widget Not Added'**
  String get pinWidgetFailedTitle;

  /// No description provided for @pinWidgetFailedDesc.
  ///
  /// In en, this message translates to:
  /// **'No system confirmation dialog appeared. The request may have been blocked by a system permission (some systems require the \"Create desktop shortcuts\" permission). Please grant it in Settings and try again, or long-press an empty area of the home screen to add the widget manually.'**
  String get pinWidgetFailedDesc;

  /// No description provided for @pinWidgetOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get pinWidgetOpenSettings;

  /// No description provided for @pinWidgetDismiss.
  ///
  /// In en, this message translates to:
  /// **'Got It'**
  String get pinWidgetDismiss;

  /// No description provided for @pinWidgetHint.
  ///
  /// In en, this message translates to:
  /// **'Tip: Some launchers (ColorOS, MIUI, etc.) may ignore the automatic pin request. If the widget doesn\'t appear, long-press the home screen and select \"Widgets\" to add it manually. Some systems require the \"Create desktop shortcuts\" permission to be granted.'**
  String get pinWidgetHint;

  /// No description provided for @batteryOptimizationTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable Battery Optimization'**
  String get batteryOptimizationTitle;

  /// No description provided for @batteryOptimizationDesc.
  ///
  /// In en, this message translates to:
  /// **'To ensure the widget updates reliably, please disable battery optimization for this app. This prevents the system from delaying background tasks.'**
  String get batteryOptimizationDesc;

  /// No description provided for @batteryOptimizationButton.
  ///
  /// In en, this message translates to:
  /// **'Disable Now'**
  String get batteryOptimizationButton;

  /// No description provided for @batteryOptimizationAlreadyDisabled.
  ///
  /// In en, this message translates to:
  /// **'Battery optimization is already disabled'**
  String get batteryOptimizationAlreadyDisabled;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @saveImageToGallery.
  ///
  /// In en, this message translates to:
  /// **'Save to Gallery'**
  String get saveImageToGallery;

  /// No description provided for @imageSavedToGallery.
  ///
  /// In en, this message translates to:
  /// **'Saved to Gallery'**
  String get imageSavedToGallery;

  /// No description provided for @imageSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save image'**
  String get imageSaveFailed;

  /// No description provided for @attachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get attachments;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @downloadedAttachments.
  ///
  /// In en, this message translates to:
  /// **'Downloaded Attachments'**
  String get downloadedAttachments;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @noDownloadedAttachments.
  ///
  /// In en, this message translates to:
  /// **'No downloaded attachments'**
  String get noDownloadedAttachments;

  /// No description provided for @fileDeleted.
  ///
  /// In en, this message translates to:
  /// **'File deleted'**
  String get fileDeleted;

  /// No description provided for @confirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Confirm Delete'**
  String get confirmDelete;

  /// No description provided for @confirmDeleteFile.
  ///
  /// In en, this message translates to:
  /// **'Delete this file?'**
  String get confirmDeleteFile;

  /// No description provided for @deleteSelected.
  ///
  /// In en, this message translates to:
  /// **'Delete ({count})'**
  String deleteSelected(int count);

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get selectAll;

  /// No description provided for @confirmDeleteSelected.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} selected file(s)?'**
  String confirmDeleteSelected(int count);

  /// No description provided for @sortByTime.
  ///
  /// In en, this message translates to:
  /// **'By Time'**
  String get sortByTime;

  /// No description provided for @sortByName.
  ///
  /// In en, this message translates to:
  /// **'By Name'**
  String get sortByName;

  /// No description provided for @sortBySize.
  ///
  /// In en, this message translates to:
  /// **'By Size'**
  String get sortBySize;

  /// No description provided for @searchAttachmentsHint.
  ///
  /// In en, this message translates to:
  /// **'Search attachments...'**
  String get searchAttachmentsHint;

  /// No description provided for @openFolder.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get openFolder;

  /// No description provided for @openFolderFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to open folder'**
  String get openFolderFailed;

  /// No description provided for @noticeSection.
  ///
  /// In en, this message translates to:
  /// **'Notices'**
  String get noticeSection;

  /// No description provided for @partyNotice.
  ///
  /// In en, this message translates to:
  /// **'Party Notices'**
  String get partyNotice;

  /// No description provided for @partyNoticeDesc.
  ///
  /// In en, this message translates to:
  /// **'SCU Party Affairs notices'**
  String get partyNoticeDesc;

  /// No description provided for @tuanweiNotice.
  ///
  /// In en, this message translates to:
  /// **'Youth SCU Notices'**
  String get tuanweiNotice;

  /// No description provided for @tuanweiNoticeDesc.
  ///
  /// In en, this message translates to:
  /// **'SCU Youth League notices'**
  String get tuanweiNoticeDesc;

  /// No description provided for @downloadedAttachmentsDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage downloaded notice attachments'**
  String get downloadedAttachmentsDesc;

  /// No description provided for @jwcTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Academic'**
  String get jwcTabLabel;

  /// No description provided for @xgbTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Party Affairs'**
  String get xgbTabLabel;

  /// No description provided for @tuanweiTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Youth SCU'**
  String get tuanweiTabLabel;

  /// No description provided for @dateMonthDay.
  ///
  /// In en, this message translates to:
  /// **'{month}/{day}'**
  String dateMonthDay(int month, int day);

  /// Separator choice for course schedule dates
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get dateFormatSetting;

  /// Short label for statutory holiday displayed in course grid date header
  ///
  /// In en, this message translates to:
  /// **'Hol'**
  String get holidayLabel;

  /// Short label for festival displayed in course grid date header
  ///
  /// In en, this message translates to:
  /// **'Fes'**
  String get festivalLabel;

  /// Short label for solar term displayed in course grid date header
  ///
  /// In en, this message translates to:
  /// **'Term'**
  String get solarTermLabel;

  /// Label for statutory holiday type shown in special day detail sheet
  ///
  /// In en, this message translates to:
  /// **'Holiday'**
  String get holidayTypeLabel;

  /// Label for festival type shown in special day detail sheet
  ///
  /// In en, this message translates to:
  /// **'Festival'**
  String get festivalTypeLabel;

  /// Label for solar term type shown in special day detail sheet
  ///
  /// In en, this message translates to:
  /// **'Solar Term'**
  String get solarTermTypeLabel;

  /// No description provided for @classScheduleInquiry.
  ///
  /// In en, this message translates to:
  /// **'Class Schedule Inquiry'**
  String get classScheduleInquiry;

  /// No description provided for @classScheduleInquiryDesc.
  ///
  /// In en, this message translates to:
  /// **'View course schedules for each class'**
  String get classScheduleInquiryDesc;

  /// No description provided for @classScheduleInquiryNoData.
  ///
  /// In en, this message translates to:
  /// **'No class data'**
  String get classScheduleInquiryNoData;

  /// No description provided for @classScheduleInquiryNoSchedule.
  ///
  /// In en, this message translates to:
  /// **'No schedule data'**
  String get classScheduleInquiryNoSchedule;

  /// No description provided for @classScheduleInquiryFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get classScheduleInquiryFilter;

  /// No description provided for @classScheduleInquirySemester.
  ///
  /// In en, this message translates to:
  /// **'Semester'**
  String get classScheduleInquirySemester;

  /// No description provided for @classScheduleInquiryGrade.
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get classScheduleInquiryGrade;

  /// No description provided for @classScheduleInquiryDepartment.
  ///
  /// In en, this message translates to:
  /// **'Department'**
  String get classScheduleInquiryDepartment;

  /// No description provided for @classScheduleInquirySubject.
  ///
  /// In en, this message translates to:
  /// **'Major'**
  String get classScheduleInquirySubject;

  /// No description provided for @classScheduleInquiryClass.
  ///
  /// In en, this message translates to:
  /// **'Class'**
  String get classScheduleInquiryClass;

  /// No description provided for @classScheduleInquirySearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get classScheduleInquirySearch;

  /// No description provided for @classScheduleInquiryLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get classScheduleInquiryLoadMore;

  /// Shows total holiday days, e.g. '3-day holiday'
  ///
  /// In en, this message translates to:
  /// **'{days}-day holiday'**
  String holidayTotalDays(int days);

  /// No description provided for @dockLabelExamPlan.
  ///
  /// In en, this message translates to:
  /// **'Exams'**
  String get dockLabelExamPlan;

  /// No description provided for @examPlan.
  ///
  /// In en, this message translates to:
  /// **'Exam Schedule'**
  String get examPlan;

  /// No description provided for @examPlanDesc.
  ///
  /// In en, this message translates to:
  /// **'View exam times, locations and seat numbers'**
  String get examPlanDesc;

  /// No description provided for @examPlanNoData.
  ///
  /// In en, this message translates to:
  /// **'No exam schedule available'**
  String get examPlanNoData;

  /// No description provided for @examPlanEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'If the university has already scheduled your exams, open the SCU Service Portal and go to Academic Affairs → Undergraduate Academic System. Check for required tasks such as a safety quiz, survey, or course evaluation, then return here and tap Retry.'**
  String get examPlanEmptyHint;

  /// No description provided for @examPlanPrerequisiteRequired.
  ///
  /// In en, this message translates to:
  /// **'Complete the required academic tasks to view your exam schedule'**
  String get examPlanPrerequisiteRequired;

  /// No description provided for @examPlanPrerequisiteSteps.
  ///
  /// In en, this message translates to:
  /// **'In the SCU Service Portal, go to Academic Affairs → Undergraduate Academic System. Complete the required tasks, then return here and tap Retry.'**
  String get examPlanPrerequisiteSteps;

  /// No description provided for @examPlanOpenPortal.
  ///
  /// In en, this message translates to:
  /// **'Open SCU Service Portal'**
  String get examPlanOpenPortal;

  /// No description provided for @examPlanPortalOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the browser. Visit my.scu.edu.cn in your browser.'**
  String get examPlanPortalOpenFailed;

  /// No description provided for @campusGridView.
  ///
  /// In en, this message translates to:
  /// **'Grid View'**
  String get campusGridView;

  /// No description provided for @campusGridViewDesc.
  ///
  /// In en, this message translates to:
  /// **'Use grid layout for campus page'**
  String get campusGridViewDesc;

  /// No description provided for @campusSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search features'**
  String get campusSearchHint;

  /// No description provided for @campusSearchResults.
  ///
  /// In en, this message translates to:
  /// **'Search Results'**
  String get campusSearchResults;

  /// No description provided for @campusNoSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matching features'**
  String get campusNoSearchResults;

  /// No description provided for @viewChangelog.
  ///
  /// In en, this message translates to:
  /// **'Version Changelog'**
  String get viewChangelog;

  /// No description provided for @viewChangelogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View historical version update logs'**
  String get viewChangelogSubtitle;

  /// No description provided for @changelog.
  ///
  /// In en, this message translates to:
  /// **'Changelog'**
  String get changelog;

  /// No description provided for @unreleased.
  ///
  /// In en, this message translates to:
  /// **'Unreleased'**
  String get unreleased;

  /// No description provided for @dockLabelZysc.
  ///
  /// In en, this message translates to:
  /// **'Volunteer'**
  String get dockLabelZysc;

  /// No description provided for @zyscTitle.
  ///
  /// In en, this message translates to:
  /// **'Volunteer Sichuan'**
  String get zyscTitle;

  /// No description provided for @zyscDesc.
  ///
  /// In en, this message translates to:
  /// **'Browse and sign up for volunteer activities'**
  String get zyscDesc;

  /// No description provided for @interactiveCalendar.
  ///
  /// In en, this message translates to:
  /// **'Interactive Calendar'**
  String get interactiveCalendar;

  /// No description provided for @originalCalendar.
  ///
  /// In en, this message translates to:
  /// **'Official Charts'**
  String get originalCalendar;

  /// No description provided for @calendarImportCalendarTitle.
  ///
  /// In en, this message translates to:
  /// **'SCU Academic Calendar'**
  String get calendarImportCalendarTitle;

  /// No description provided for @calendarDaysRemaining.
  ///
  /// In en, this message translates to:
  /// **'{days} days left'**
  String calendarDaysRemaining(int days);

  /// No description provided for @calendarStartedNDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days} days ago'**
  String calendarStartedNDaysAgo(int days);

  /// No description provided for @calendarToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get calendarToday;

  /// No description provided for @calendarCurrentWeek.
  ///
  /// In en, this message translates to:
  /// **'Week {week}'**
  String calendarCurrentWeek(int week);

  /// No description provided for @calendarSemesterStart.
  ///
  /// In en, this message translates to:
  /// **'Semester Starts: {date}'**
  String calendarSemesterStart(String date);

  /// No description provided for @calendarWeeksTotal.
  ///
  /// In en, this message translates to:
  /// **'{weeks} weeks total'**
  String calendarWeeksTotal(int weeks);

  /// No description provided for @calendarImportButton.
  ///
  /// In en, this message translates to:
  /// **'Import to Calendar'**
  String get calendarImportButton;

  /// No description provided for @calendarHolidayTag.
  ///
  /// In en, this message translates to:
  /// **'Holiday'**
  String get calendarHolidayTag;

  /// No description provided for @calendarExamTag.
  ///
  /// In en, this message translates to:
  /// **'Exam'**
  String get calendarExamTag;

  /// No description provided for @calendarStartTag.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get calendarStartTag;

  /// No description provided for @calendarEventTag.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get calendarEventTag;

  /// No description provided for @calendarNoEventData.
  ///
  /// In en, this message translates to:
  /// **'No interactive calendar data'**
  String get calendarNoEventData;

  /// No description provided for @calendarNextEvent.
  ///
  /// In en, this message translates to:
  /// **'Next Event'**
  String get calendarNextEvent;

  /// No description provided for @appIcon.
  ///
  /// In en, this message translates to:
  /// **'App Icon'**
  String get appIcon;

  /// No description provided for @defaultIcon.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultIcon;

  /// No description provided for @oldIcon.
  ///
  /// In en, this message translates to:
  /// **'Old Icon'**
  String get oldIcon;

  /// No description provided for @switchAppIcon.
  ///
  /// In en, this message translates to:
  /// **'Switch App Icon'**
  String get switchAppIcon;

  /// No description provided for @switchAppIconConfirm.
  ///
  /// In en, this message translates to:
  /// **'Switch to \"{label}\"? The app will restart. Continue?'**
  String switchAppIconConfirm(String label);

  /// No description provided for @switchAppIconConfirmWithoutRestart.
  ///
  /// In en, this message translates to:
  /// **'Switch to \"{label}\"?'**
  String switchAppIconConfirmWithoutRestart(String label);

  /// No description provided for @defaultIconRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored default icon'**
  String get defaultIconRestored;

  /// No description provided for @iconSwitched.
  ///
  /// In en, this message translates to:
  /// **'Switched to icon: {name}'**
  String iconSwitched(String name);

  /// No description provided for @iconSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Switch failed: {error}'**
  String iconSwitchFailed(String error);

  /// No description provided for @iconSwitchNotSupported.
  ///
  /// In en, this message translates to:
  /// **'Dynamic icon switching is not supported on this platform'**
  String get iconSwitchNotSupported;

  /// No description provided for @featureNotSupported.
  ///
  /// In en, this message translates to:
  /// **'This feature is not supported on this platform'**
  String get featureNotSupported;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @onVacation.
  ///
  /// In en, this message translates to:
  /// **'On Vacation'**
  String get onVacation;

  /// No description provided for @vacationBadge.
  ///
  /// In en, this message translates to:
  /// **'Vacation'**
  String get vacationBadge;

  /// No description provided for @daysUntilVacation.
  ///
  /// In en, this message translates to:
  /// **'{days} days until vacation'**
  String daysUntilVacation(int days);

  /// No description provided for @daysUntilNextSemester.
  ///
  /// In en, this message translates to:
  /// **'{days} days until next semester classes'**
  String daysUntilNextSemester(int days);

  /// No description provided for @nextSemester.
  ///
  /// In en, this message translates to:
  /// **'Next Semester'**
  String get nextSemester;

  /// No description provided for @registrationDates.
  ///
  /// In en, this message translates to:
  /// **'Registration: {start} - {end}'**
  String registrationDates(String start, String end);

  /// No description provided for @enjoyVacation.
  ///
  /// In en, this message translates to:
  /// **'Enjoy your vacation~'**
  String get enjoyVacation;

  /// No description provided for @viewNextSemesterSchedule.
  ///
  /// In en, this message translates to:
  /// **'View Next Semester Schedule'**
  String get viewNextSemesterSchedule;

  /// No description provided for @noNextSemesterSchedule.
  ///
  /// In en, this message translates to:
  /// **'Next semester schedule not imported'**
  String get noNextSemesterSchedule;

  /// No description provided for @promptSwitchSemester.
  ///
  /// In en, this message translates to:
  /// **'The next semester is about to begin. Switch to next semester schedule?'**
  String get promptSwitchSemester;

  /// No description provided for @promptSwitchSemesterTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch Schedule'**
  String get promptSwitchSemesterTitle;

  /// No description provided for @switchSchedule.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchSchedule;

  /// No description provided for @teamIntroTitle.
  ///
  /// In en, this message translates to:
  /// **'About the Team'**
  String get teamIntroTitle;

  /// No description provided for @teamIntroDesc.
  ///
  /// In en, this message translates to:
  /// **'The-Brotherhood-of-SCU is an unofficial open-source organization of Sichuan University, maintained by a group of SCU students who are passionate about technology and campus life. Our goal is to build practical campus tools for SCU students through open-source collaboration.'**
  String get teamIntroDesc;

  /// No description provided for @teamJoinUsTitle.
  ///
  /// In en, this message translates to:
  /// **'Join Us'**
  String get teamJoinUsTitle;

  /// No description provided for @teamContributeDesc.
  ///
  /// In en, this message translates to:
  /// **'We welcome all forms of contributions, including submitting Issues, providing feedback, initiating Pull Requests, or improving documentation.'**
  String get teamContributeDesc;

  /// No description provided for @teamContributeClosing.
  ///
  /// In en, this message translates to:
  /// **'The growth of the project depends on every contributor. We look forward to your participation.'**
  String get teamContributeClosing;

  /// Section title for quick preset time slot settings
  ///
  /// In en, this message translates to:
  /// **'Quick Setting'**
  String get quickSetting;

  /// Preset name for SCU Jiang'an campus time slots
  ///
  /// In en, this message translates to:
  /// **'Jiang\'an Campus (SCU)'**
  String get presetJiangAn;

  /// Preset name for SCU Wangjiang/Huaxi campus time slots
  ///
  /// In en, this message translates to:
  /// **'Wangjiang/Huaxi Campus (SCU)'**
  String get presetWangJiangHuaXi;

  /// Hint for SCU preset time slot configuration
  ///
  /// In en, this message translates to:
  /// **'Auto-set 4-5-3 sections with corresponding times'**
  String get presetScuHint;

  /// Snackbar message when a time slot preset is applied
  ///
  /// In en, this message translates to:
  /// **'Applied {campus} time slot preset'**
  String appliedPreset(String campus);

  /// Number of classrooms found, e.g. '12 rooms'
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{1 room} other{{count} rooms}}'**
  String roomCount(int count);

  /// Total hours label for CCYL credit list, e.g. 'Total Hours: 120'
  ///
  /// In en, this message translates to:
  /// **'Total Hours: {hours}'**
  String totalHours(String hours);

  /// Label for sort mode selector
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// Reset button label
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// Label for file type filter
  ///
  /// In en, this message translates to:
  /// **'File type'**
  String get fileType;

  /// Label for 'All' option in filters
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// Tooltip for manage/selection mode toggle
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage;

  /// Tooltip for filter button
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// Course attribute: required course
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get courseAttrRequired;

  /// Course attribute: elective course
  ///
  /// In en, this message translates to:
  /// **'Elective'**
  String get courseAttrElective;

  /// Course attribute: optional course
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get courseAttrOptional;

  /// Generic label for person name
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// Generic label for sex/gender
  ///
  /// In en, this message translates to:
  /// **'Sex'**
  String get sexLabel;

  /// Generic label for student ID number
  ///
  /// In en, this message translates to:
  /// **'Student ID'**
  String get studentIdLabel;

  /// Generic label for identity/role
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get identityLabel;

  /// Generic label for email address
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// Generic label for phone number
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phoneLabel;

  /// Generic label for college/department
  ///
  /// In en, this message translates to:
  /// **'College'**
  String get collegeLabel;

  /// Refresh button tooltip
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// Grade suffix format, e.g. 'Grade 2024'
  ///
  /// In en, this message translates to:
  /// **'Grade {grade}'**
  String gradeSuffix(String grade);

  /// Campus name suffix, e.g. 'Jiang'an Campus'
  ///
  /// In en, this message translates to:
  /// **'{campusName} Campus'**
  String campusSuffix(String campusName);

  /// Label indicating an exam has already ended
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get examEnded;

  /// Price per unit with unit, e.g. '0.50 CNY/kWh'
  ///
  /// In en, this message translates to:
  /// **'{price} CNY/kWh'**
  String pricePerUnitValue(String price);

  /// Error message when room binding verification fails
  ///
  /// In en, this message translates to:
  /// **'Verification failed, please check your information'**
  String get verifyFailedCheckInfo;

  /// Error message when CCYL OAuth authorization code retrieval fails
  ///
  /// In en, this message translates to:
  /// **'Failed to get authorization code'**
  String get getAuthCodeFailed;

  /// Hint for adding widget on iOS home screen
  ///
  /// In en, this message translates to:
  /// **'Long press on the iOS home screen, select the Bugaoshan course widget to add'**
  String get addWidgetIosHint;

  /// Hint for adding widget on macOS Notification Center
  ///
  /// In en, this message translates to:
  /// **'Click \'Edit Widgets\' in macOS Notification Center, add the Bugaoshan course widget'**
  String get addWidgetMacHint;

  /// SnackBar message when week start date is auto-adjusted to Sunday
  ///
  /// In en, this message translates to:
  /// **'Automatically adjusted to Sunday of that week'**
  String get autoAdjustedToSunday;

  /// Tooltip for webview forward navigation button
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get goForward;

  /// Tooltip for webview back navigation button
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get goBack;

  /// Tooltip to open current page in external browser
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get openInBrowser;

  /// Heading on the desktop fallback page shown when an in-app web view is unavailable
  ///
  /// In en, this message translates to:
  /// **'Open this page in your browser'**
  String get webViewFallbackTitle;

  /// Explanation on the desktop fallback page shown when an in-app web view is unavailable
  ///
  /// In en, this message translates to:
  /// **'This platform doesn\'t support an in-app web view. Please continue in your system browser.'**
  String get webViewFallbackBody;

  /// Primary action on the desktop fallback page
  ///
  /// In en, this message translates to:
  /// **'Open in default browser'**
  String get webViewFallbackOpen;

  /// Tooltip for copying the target URL on the desktop fallback page
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get webViewFallbackCopyLink;

  /// SnackBar message after copying the URL on the desktop fallback page
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get webViewFallbackLinkCopied;

  /// SnackBar message when the external browser cannot be launched
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open a browser. Copy the link and open it manually.'**
  String get webViewFallbackOpenFailed;

  /// SnackBar message when copying the URL fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy the link. Please try again.'**
  String get webViewFallbackCopyFailed;

  /// SnackBar message when a file download is complete
  ///
  /// In en, this message translates to:
  /// **'Download complete'**
  String get downloadComplete;

  /// Default name for imported schedule from JWXT
  ///
  /// In en, this message translates to:
  /// **'JWXT Import {month}-{day}'**
  String importedScheduleName(int month, int day);

  /// Generic error title
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// Short dock label for the service hall entry.
  ///
  /// In en, this message translates to:
  /// **'Service Hall'**
  String get dockLabelLeave;

  /// Short dock label for the activity room reservation entry.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get dockLabelReservation;

  /// Short dock label for the online repair entry.
  ///
  /// In en, this message translates to:
  /// **'Repair'**
  String get dockLabelRepair;

  /// Title of the online repair page.
  ///
  /// In en, this message translates to:
  /// **'Online Repair'**
  String get repairTitle;

  /// Description of the online repair feature on the campus entry card.
  ///
  /// In en, this message translates to:
  /// **'Submit dorm/classroom facility repairs and track progress'**
  String get repairDesc;

  /// Tab label of the repair submission form.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get repairTabSubmit;

  /// Tab label of the my repairs list.
  ///
  /// In en, this message translates to:
  /// **'My Repairs'**
  String get repairTabMyTickets;

  /// Field title of the fault address in the repair form.
  ///
  /// In en, this message translates to:
  /// **'Fault Address'**
  String get repairAddress;

  /// Hint when no fault address is selected.
  ///
  /// In en, this message translates to:
  /// **'Please select a fault address'**
  String get repairSelectAddress;

  /// Field title of the repair item in the form.
  ///
  /// In en, this message translates to:
  /// **'Repair Item'**
  String get repairProject;

  /// Hint when no repair item is selected.
  ///
  /// In en, this message translates to:
  /// **'Please select a repair item'**
  String get repairSelectProject;

  /// Hint of the repair category dropdown.
  ///
  /// In en, this message translates to:
  /// **'Please select a category first'**
  String get repairSelectCategory;

  /// Shown when a category has no available repair items.
  ///
  /// In en, this message translates to:
  /// **'No repair items in this category'**
  String get repairNoProjectInCategory;

  /// Hint shown before repair items load.
  ///
  /// In en, this message translates to:
  /// **'Select a fault address first to load repair items'**
  String get repairSelectProjectHint;

  /// Field title of the fault description in the form.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get repairContent;

  /// Placeholder of the description input.
  ///
  /// In en, this message translates to:
  /// **'Describe the fault in detail to help the technician bring tools'**
  String get repairContentHint;

  /// Hint when the description is empty.
  ///
  /// In en, this message translates to:
  /// **'Please fill in the description'**
  String get repairContentRequired;

  /// Field title of the photo upload in the form.
  ///
  /// In en, this message translates to:
  /// **'Photos / Videos'**
  String get repairPhotos;

  /// Button label shown while images are being uploaded on submit.
  ///
  /// In en, this message translates to:
  /// **'Uploading image…'**
  String get repairImageUploading;

  /// Field title of the expected repair time in the form.
  ///
  /// In en, this message translates to:
  /// **'Expected Repair Time'**
  String get repairSchedule;

  /// Switch for allowing the technician to repair unattended.
  ///
  /// In en, this message translates to:
  /// **'Allow repair when no one is home'**
  String get repairAllowNoOne;

  /// Expected repair date picker item.
  ///
  /// In en, this message translates to:
  /// **'Select Date'**
  String get repairBookDate;

  /// Expected repair time slot picker item.
  ///
  /// In en, this message translates to:
  /// **'Select Time Slot'**
  String get repairBookTime;

  /// Placeholder when no date/time is selected.
  ///
  /// In en, this message translates to:
  /// **'Not selected'**
  String get repairNotSelected;

  /// Hint when there are no available booking dates.
  ///
  /// In en, this message translates to:
  /// **'No available booking dates'**
  String get repairNoBookDate;

  /// Hint when there are no available time slots.
  ///
  /// In en, this message translates to:
  /// **'No available time slots for this date'**
  String get repairNoBookTime;

  /// Submit button label of the repair form.
  ///
  /// In en, this message translates to:
  /// **'Submit Repair'**
  String get repairSubmit;

  /// Toast after a successful repair submission.
  ///
  /// In en, this message translates to:
  /// **'Repair submitted successfully'**
  String get repairSubmitSuccess;

  /// Toast after a failed repair submission.
  ///
  /// In en, this message translates to:
  /// **'Failed to submit repair, please try again'**
  String get repairSubmitFailed;

  /// Generic name of a repair ticket.
  ///
  /// In en, this message translates to:
  /// **'Repair Ticket'**
  String get repairTicket;

  /// Fault location label in a repair ticket.
  ///
  /// In en, this message translates to:
  /// **'Fault Location'**
  String get repairArea;

  /// Button to add a repair address.
  ///
  /// In en, this message translates to:
  /// **'Add Address'**
  String get repairAddAddress;

  /// Hint to select an area when adding an address.
  ///
  /// In en, this message translates to:
  /// **'Select Area'**
  String get repairSelectArea;

  /// Detailed address field in the add-address form.
  ///
  /// In en, this message translates to:
  /// **'Detailed Address'**
  String get repairAddressDetail;

  /// Hint when the detailed address is empty.
  ///
  /// In en, this message translates to:
  /// **'Please fill in the detailed address'**
  String get repairAddressDetailRequired;

  /// Hint when the phone number is empty.
  ///
  /// In en, this message translates to:
  /// **'Please fill in the phone number'**
  String get repairPhoneRequired;

  /// Hint when the phone number format is invalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid phone number format'**
  String get repairPhoneInvalid;

  /// Toast after saving a new address.
  ///
  /// In en, this message translates to:
  /// **'Address saved'**
  String get repairAddressSaved;

  /// Toast when the selected image format is not supported.
  ///
  /// In en, this message translates to:
  /// **'Only JPG/PNG/HEIC images are supported'**
  String get repairImageTypeInvalid;

  /// Toast when the selected image exceeds the size limit.
  ///
  /// In en, this message translates to:
  /// **'Image must be smaller than 10MB'**
  String get repairImageTooLarge;

  /// Title of the repair ticket detail page.
  ///
  /// In en, this message translates to:
  /// **'Repair Detail'**
  String get repairDetail;

  /// Label of the service unit field in a repair ticket.
  ///
  /// In en, this message translates to:
  /// **'Service Unit'**
  String get repairServiceUnit;

  /// Label of the charge type field in a repair ticket.
  ///
  /// In en, this message translates to:
  /// **'Charge Type'**
  String get repairPayType;

  /// Title of the repair progress timeline.
  ///
  /// In en, this message translates to:
  /// **'Repair Progress'**
  String get repairProgress;

  /// Button text to withdraw a repair ticket.
  ///
  /// In en, this message translates to:
  /// **'Withdraw Repair'**
  String get repairWithdraw;

  /// Confirmation prompt before withdrawing a repair ticket.
  ///
  /// In en, this message translates to:
  /// **'Withdraw this repair ticket?'**
  String get repairWithdrawConfirm;

  /// Toast after a repair ticket is withdrawn.
  ///
  /// In en, this message translates to:
  /// **'Repair withdrawn'**
  String get repairWithdrawSuccess;

  /// Toast when withdrawing a repair ticket fails.
  ///
  /// In en, this message translates to:
  /// **'Withdraw failed, please try again later'**
  String get repairWithdrawFailed;

  /// Button text to evaluate a repair ticket.
  ///
  /// In en, this message translates to:
  /// **'Evaluate Repair'**
  String get repairEvaluate;

  /// Placeholder of the evaluation content input.
  ///
  /// In en, this message translates to:
  /// **'Write your review (optional)'**
  String get repairEvaluateHint;

  /// Toast after a repair evaluation is submitted.
  ///
  /// In en, this message translates to:
  /// **'Evaluation submitted'**
  String get repairEvaluateSuccess;

  /// Status text when a repair ticket has been evaluated.
  ///
  /// In en, this message translates to:
  /// **'Evaluated'**
  String get repairEvaluated;

  /// Status text when a repair ticket has been withdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get repairWithdrawn;

  /// Toast when submitting a repair evaluation fails.
  ///
  /// In en, this message translates to:
  /// **'Evaluation failed, please try again later'**
  String get repairEvaluateFailed;

  /// Title for the service hall sub-page listing available matters.
  ///
  /// In en, this message translates to:
  /// **'Service Hall'**
  String get serviceHallTitle;

  /// No description provided for @serviceFormSourceFailed.
  ///
  /// In en, this message translates to:
  /// **'Some form data could not be loaded.'**
  String get serviceFormSourceFailed;

  /// No description provided for @serviceFormFileCount.
  ///
  /// In en, this message translates to:
  /// **'Up to {count} files'**
  String serviceFormFileCount(int count);

  /// No description provided for @serviceFormFileSize.
  ///
  /// In en, this message translates to:
  /// **'Up to {size} MB each'**
  String serviceFormFileSize(int size);

  /// No description provided for @serviceFormFileInvalid.
  ///
  /// In en, this message translates to:
  /// **'File does not meet the requirements. {hint}'**
  String serviceFormFileInvalid(String hint);

  /// No description provided for @serviceFormAddFile.
  ///
  /// In en, this message translates to:
  /// **'Add file'**
  String get serviceFormAddFile;

  /// No description provided for @serviceFormInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check {label}'**
  String serviceFormInvalid(String label);

  /// No description provided for @serviceFormDateRange.
  ///
  /// In en, this message translates to:
  /// **'Select a date within the allowed range for {label}'**
  String serviceFormDateRange(String label);

  /// No description provided for @serviceFormUnsupportedField.
  ///
  /// In en, this message translates to:
  /// **'This field or rule requires the university website'**
  String get serviceFormUnsupportedField;

  /// Instructions for the read-only form preview.
  ///
  /// In en, this message translates to:
  /// **'This form is read-only in the app. Complete and submit it on the university website.'**
  String get serviceHallPreviewHint;

  /// Opens the selected form in the university service hall.
  ///
  /// In en, this message translates to:
  /// **'Open university service hall'**
  String get serviceHallOpenOfficial;

  /// Shown when the service list contains no relevant forms.
  ///
  /// In en, this message translates to:
  /// **'No forms are currently available to this account.'**
  String get serviceHallNoForms;

  /// Heading for known services currently unavailable to this account.
  ///
  /// In en, this message translates to:
  /// **'Temporarily unavailable'**
  String get serviceHallUnavailable;

  /// Shown when the university has disabled this service.
  ///
  /// In en, this message translates to:
  /// **'This service is currently unavailable. Return to the service hall and refresh the list.'**
  String get serviceFormDisabled;

  /// Name of the my-applications matter in the service hall.
  ///
  /// In en, this message translates to:
  /// **'My Applications'**
  String get serviceHallMyAppsTitle;

  /// Description of the my-applications matter in the service hall.
  ///
  /// In en, this message translates to:
  /// **'View your submitted applications'**
  String get serviceHallMyAppsDesc;

  /// Validation message when a required service-hall form field is empty.
  ///
  /// In en, this message translates to:
  /// **'Please fill in {label}'**
  String serviceFormRequired(String label);

  /// Error shown when a service-hall form definition cannot be loaded.
  ///
  /// In en, this message translates to:
  /// **'Failed to load the form. Please retry later.'**
  String get serviceFormSchemaFailed;

  /// Hint text for dropdown fields in service-hall forms.
  ///
  /// In en, this message translates to:
  /// **'Please select'**
  String get serviceFormSelectHint;

  /// Title of the dialog for choosing service-hall approvers.
  ///
  /// In en, this message translates to:
  /// **'Select approvers'**
  String get serviceApproverDialogTitle;

  /// Fallback label for an unnamed approver node.
  ///
  /// In en, this message translates to:
  /// **'Node {index}'**
  String serviceApproverNodeFallback(int index);

  /// Validation message shown when no approver is selected for a node.
  ///
  /// In en, this message translates to:
  /// **'Select an approver for {name} first'**
  String serviceApproverRequired(String name);

  /// Validation message shown when fewer than the required minimum number of approvers are selected for a node.
  ///
  /// In en, this message translates to:
  /// **'Select at least {count} approvers for {name}'**
  String serviceApproverMinSelection(String name, int count);

  /// Checkbox label for sending an SMS when selecting service-hall approvers.
  ///
  /// In en, this message translates to:
  /// **'Send an SMS to the handler'**
  String get serviceApproverSms;

  /// Button that dismisses the approver dialog to edit the form again.
  ///
  /// In en, this message translates to:
  /// **'Back to edit'**
  String get serviceApproverBackToEdit;

  /// Button that confirms selected approvers and submits the service-hall form.
  ///
  /// In en, this message translates to:
  /// **'Confirm and submit'**
  String get serviceApproverConfirmSubmit;

  /// Description shown on the campus entry card for the service hall.
  ///
  /// In en, this message translates to:
  /// **'Complete campus forms and view your applications'**
  String get leaveDesc;

  /// Title of the Wangjiang activity room reservation page.
  ///
  /// In en, this message translates to:
  /// **'Room Reservation'**
  String get reservationTitle;

  /// Description shown on the campus entry card for room reservation.
  ///
  /// In en, this message translates to:
  /// **'Check free slots of Wangjiang activity rooms'**
  String get reservationDesc;

  /// Heading of the room picker section.
  ///
  /// In en, this message translates to:
  /// **'Choose a room'**
  String get reservationChooseRoom;

  /// Heading of the availability table.
  ///
  /// In en, this message translates to:
  /// **'Free slots'**
  String get reservationAvailability;

  /// First column header of the availability table.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get reservationTimeColumn;

  /// Empty state when the topic has no resources.
  ///
  /// In en, this message translates to:
  /// **'No rooms available'**
  String get reservationNoResources;

  /// Empty state when the calendar returns no slots.
  ///
  /// In en, this message translates to:
  /// **'No bookable slots in this range'**
  String get reservationNoSlots;

  /// Shown when the reservation session is invalid.
  ///
  /// In en, this message translates to:
  /// **'The reservation session is missing or expired. Please sign in with the unified identity first.'**
  String get reservationSessionExpired;

  /// Tooltip of the previous range button.
  ///
  /// In en, this message translates to:
  /// **'Previous 7 days'**
  String get reservationPreviousWeek;

  /// Resets the availability range back to today.
  ///
  /// In en, this message translates to:
  /// **'Back to today'**
  String get reservationBackToToday;

  /// Tooltip of the room strip left arrow.
  ///
  /// In en, this message translates to:
  /// **'Scroll left for more rooms'**
  String get reservationScrollLeft;

  /// Tooltip of the room strip right arrow.
  ///
  /// In en, this message translates to:
  /// **'Scroll right for more rooms'**
  String get reservationScrollRight;

  /// Tooltip of the next range button.
  ///
  /// In en, this message translates to:
  /// **'Next 7 days'**
  String get reservationNextWeek;

  /// Remaining capacity shown on a bookable slot.
  ///
  /// In en, this message translates to:
  /// **'{count} left'**
  String reservationRemaining(int count);

  /// Legend: bookable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get reservationStatusAvailable;

  /// Legend: fully booked.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get reservationStatusFull;

  /// Legend: not open / expired / disabled.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get reservationStatusUnavailable;

  /// Chip on the resource info card.
  ///
  /// In en, this message translates to:
  /// **'Approval required'**
  String get reservationNeedsApproval;

  /// Chip showing the daily slot limit.
  ///
  /// In en, this message translates to:
  /// **'Up to {count} slots per day'**
  String reservationDailyLimit(int count);

  /// Button opening the official reservation page.
  ///
  /// In en, this message translates to:
  /// **'Book on the official page'**
  String get reservationGoOfficial;

  /// Submit button on the bottom bar.
  ///
  /// In en, this message translates to:
  /// **'Book selected slots'**
  String get reservationLaunchButton;

  /// Title of the booking confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Confirm booking'**
  String get reservationLaunchConfirmTitle;

  /// Label of the people-number stepper in the confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get reservationPeopleNumber;

  /// Submit button in the confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get reservationLaunchSubmit;

  /// Toast shown when the booking is accepted.
  ///
  /// In en, this message translates to:
  /// **'Booked successfully'**
  String get reservationLaunchSuccess;

  /// Title of the dialog after submitting a booking that needs approval.
  ///
  /// In en, this message translates to:
  /// **'Booking submitted'**
  String get reservationLaunchProcessTitle;

  /// Body of the dialog after submitting a booking that needs approval.
  ///
  /// In en, this message translates to:
  /// **'The booking has been created. This room requires approval — please continue the application process; the booking takes effect after approval.'**
  String get reservationLaunchProcessBody;

  /// Button that opens the approval process page.
  ///
  /// In en, this message translates to:
  /// **'Open application'**
  String get reservationOpenProcess;

  /// Dialog body when the server returns APPLY (a pending booking exists).
  ///
  /// In en, this message translates to:
  /// **'This account already has a pending booking. Please submit or cancel it under \"My reservations\" on the official page before making a new one.'**
  String get reservationApplyPendingBody;

  /// Toast shown when the per-day selection limit is reached.
  ///
  /// In en, this message translates to:
  /// **'Up to {count} slots per day for this room'**
  String reservationDailyLimitReached(int count);

  /// Tooltip of the clear-selection button.
  ///
  /// In en, this message translates to:
  /// **'Clear selected slots'**
  String get reservationClearSelection;

  /// Dialog title when the server returns APPLY (a pending booking exists).
  ///
  /// In en, this message translates to:
  /// **'Pending booking exists'**
  String get reservationApplyPendingTitle;

  /// Fallback message when booking fails without a server reason.
  ///
  /// In en, this message translates to:
  /// **'Booking failed, please try again later'**
  String get reservationLaunchFailedGeneric;

  /// AppBar button (and dialog title) opening my reservation list.
  ///
  /// In en, this message translates to:
  /// **'My reservations'**
  String get reservationMyAppointments;

  /// Empty state of my reservation list.
  ///
  /// In en, this message translates to:
  /// **'No reservations yet'**
  String get reservationMyAppointmentsEmpty;

  /// Fallback error text when loading my reservations fails without a server reason.
  ///
  /// In en, this message translates to:
  /// **'Failed to load reservations, please retry'**
  String get reservationMyAppointmentsError;

  /// Status label: pending application (status=0).
  ///
  /// In en, this message translates to:
  /// **'Pending application'**
  String get reservationStatusPendingApply;

  /// Status label: under review (status=1/2).
  ///
  /// In en, this message translates to:
  /// **'Under review'**
  String get reservationStatusReviewing;

  /// Status label: booked (status=3).
  ///
  /// In en, this message translates to:
  /// **'Booked'**
  String get reservationStatusBooked;

  /// Status label: awaiting check-in (status=4).
  ///
  /// In en, this message translates to:
  /// **'Awaiting check-in'**
  String get reservationStatusCheckInPending;

  /// Status label: other (finished/cancelled).
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get reservationStatusClosed;

  /// Cancel button on a reservation row.
  ///
  /// In en, this message translates to:
  /// **'Cancel reservation'**
  String get reservationCancel;

  /// Confirmation text before cancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancel this reservation? The slot is released immediately.'**
  String get reservationCancelConfirm;

  /// Toast shown after cancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get reservationCancelSuccess;

  /// Tab label for viewing my submitted leave requests.
  ///
  /// In en, this message translates to:
  /// **'My Requests'**
  String get leaveMyApplications;

  /// Button to submit the leave application.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get leaveSubmit;

  /// No description provided for @leaveEndAfterStart.
  ///
  /// In en, this message translates to:
  /// **'End time must be after start time'**
  String get leaveEndAfterStart;

  /// No description provided for @leaveSubmitSuccess.
  ///
  /// In en, this message translates to:
  /// **'Application submitted'**
  String get leaveSubmitSuccess;

  /// No description provided for @leaveSubmitFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to submit. Please try again.'**
  String get leaveSubmitFailed;

  /// No description provided for @leaveInfo.
  ///
  /// In en, this message translates to:
  /// **'Prefilled information'**
  String get leaveInfo;

  /// No description provided for @leaveAttachmentHint.
  ///
  /// In en, this message translates to:
  /// **'Optional: upload 1-3 images as proof'**
  String get leaveAttachmentHint;

  /// No description provided for @leaveAttachmentAdd.
  ///
  /// In en, this message translates to:
  /// **'Add Image'**
  String get leaveAttachmentAdd;

  /// No description provided for @regionProvince.
  ///
  /// In en, this message translates to:
  /// **'Province'**
  String get regionProvince;

  /// No description provided for @regionCity.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get regionCity;

  /// No description provided for @regionArea.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get regionArea;

  /// No description provided for @regionSelectHint.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get regionSelectHint;

  /// No description provided for @regionDetailHint.
  ///
  /// In en, this message translates to:
  /// **'Detailed address (street, building no.)'**
  String get regionDetailHint;

  /// No description provided for @regionPickProvince.
  ///
  /// In en, this message translates to:
  /// **'Select Province'**
  String get regionPickProvince;

  /// No description provided for @regionPickCity.
  ///
  /// In en, this message translates to:
  /// **'Select City'**
  String get regionPickCity;

  /// No description provided for @regionPickArea.
  ///
  /// In en, this message translates to:
  /// **'Select District'**
  String get regionPickArea;

  /// Empty state for the my-applications tab.
  ///
  /// In en, this message translates to:
  /// **'No applications yet'**
  String get leaveNoApplications;

  /// No description provided for @leaveSubmitTime.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get leaveSubmitTime;

  /// No description provided for @leaveStatusProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get leaveStatusProcessing;

  /// No description provided for @leaveStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get leaveStatusDraft;

  /// No description provided for @leaveStatusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get leaveStatusDone;

  /// No description provided for @graduateGrades.
  ///
  /// In en, this message translates to:
  /// **'Graduate Grades'**
  String get graduateGrades;

  /// No description provided for @graduateGradesDesc.
  ///
  /// In en, this message translates to:
  /// **'View graduate course grades'**
  String get graduateGradesDesc;

  /// No description provided for @graduateGradesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No graduate grades yet'**
  String get graduateGradesEmpty;

  /// No description provided for @graduateGradesStats.
  ///
  /// In en, this message translates to:
  /// **'Grade Summary'**
  String get graduateGradesStats;

  /// No description provided for @graduateStatsCourseCount.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get graduateStatsCourseCount;

  /// No description provided for @graduateStatsTotalCredit.
  ///
  /// In en, this message translates to:
  /// **'Total Credits'**
  String get graduateStatsTotalCredit;

  /// No description provided for @graduateStatsAverage.
  ///
  /// In en, this message translates to:
  /// **'Weighted Avg'**
  String get graduateStatsAverage;

  /// No description provided for @graduateStatsPassRate.
  ///
  /// In en, this message translates to:
  /// **'Pass Rate'**
  String get graduateStatsPassRate;

  /// No description provided for @graduateTrainPlan.
  ///
  /// In en, this message translates to:
  /// **'Training Progress'**
  String get graduateTrainPlan;

  /// No description provided for @graduateTrainPlanDesc.
  ///
  /// In en, this message translates to:
  /// **'View your graduate training progress'**
  String get graduateTrainPlanDesc;

  /// No description provided for @graduateScheduleImport.
  ///
  /// In en, this message translates to:
  /// **'Import Schedule'**
  String get graduateScheduleImport;

  /// No description provided for @graduateScheduleImportDesc.
  ///
  /// In en, this message translates to:
  /// **'Import the graduate schedule'**
  String get graduateScheduleImportDesc;

  /// No description provided for @graduateScheduleImportName.
  ///
  /// In en, this message translates to:
  /// **'Graduate Timetable'**
  String get graduateScheduleImportName;

  /// No description provided for @graduateScheduleImportFound.
  ///
  /// In en, this message translates to:
  /// **'Courses detected'**
  String get graduateScheduleImportFound;

  /// No description provided for @graduateScheduleImportWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for timetable data — sign in below and open the timetable'**
  String get graduateScheduleImportWaiting;

  /// No description provided for @graduateScheduleImportEmpty.
  ///
  /// In en, this message translates to:
  /// **'Data captured but no courses recognised — try switching weeks on the page'**
  String get graduateScheduleImportEmpty;

  /// No description provided for @graduateScheduleImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import to timetable'**
  String get graduateScheduleImportAction;

  /// No description provided for @graduateScheduleImportOverwriteTitle.
  ///
  /// In en, this message translates to:
  /// **'Overwrite the existing schedule?'**
  String get graduateScheduleImportOverwriteTitle;

  /// No description provided for @graduateScheduleImportOverwriteBody.
  ///
  /// In en, this message translates to:
  /// **'A schedule named \"{name}\" already exists. Continuing will clear and replace all of its courses.'**
  String graduateScheduleImportOverwriteBody(String name);

  /// No description provided for @graduateScheduleImportDoneTo.
  ///
  /// In en, this message translates to:
  /// **'Timetable imported — switched to \"{name}\"'**
  String graduateScheduleImportDoneTo(String name);

  /// No description provided for @graduateScheduleImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed, please try again'**
  String get graduateScheduleImportFailed;

  /// No description provided for @graduateScheduleImportNoWebView.
  ///
  /// In en, this message translates to:
  /// **'Direct connection failed and this platform has no in-app web fallback. Check your network and retry, or import on Android, iOS or desktop.'**
  String get graduateScheduleImportNoWebView;

  /// No description provided for @graduateScheduleImportRetryDirect.
  ///
  /// In en, this message translates to:
  /// **'I have signed in, retry'**
  String get graduateScheduleImportRetryDirect;

  /// No description provided for @graduateScheduleImportSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'The graduate system session is missing or expired — sign in with SCU Unified Identity first'**
  String get graduateScheduleImportSessionExpired;

  /// No description provided for @graduateScheduleImportGoLogin.
  ///
  /// In en, this message translates to:
  /// **'Go to login'**
  String get graduateScheduleImportGoLogin;

  /// No description provided for @graduateScheduleImportEmergencyCapture.
  ///
  /// In en, this message translates to:
  /// **'Emergency web capture (when direct connection is unavailable)'**
  String get graduateScheduleImportEmergencyCapture;

  /// No description provided for @graduateTrainPlanEmpty.
  ///
  /// In en, this message translates to:
  /// **'No training progress data'**
  String get graduateTrainPlanEmpty;

  /// No description provided for @graduateTrainPlanProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get graduateTrainPlanProgress;

  /// No description provided for @graduateTrainPlanCreditText.
  ///
  /// In en, this message translates to:
  /// **'{completed} / {requiredCredit} credits earned'**
  String graduateTrainPlanCreditText(String completed, String requiredCredit);

  /// No description provided for @graduateTrainPlanModuleCredit.
  ///
  /// In en, this message translates to:
  /// **'{completed} / {requiredCredit} credits earned'**
  String graduateTrainPlanModuleCredit(String completed, String requiredCredit);

  /// No description provided for @graduateTrainPlanNoCourses.
  ///
  /// In en, this message translates to:
  /// **'No courses in this module'**
  String get graduateTrainPlanNoCourses;

  /// No description provided for @userManual.
  ///
  /// In en, this message translates to:
  /// **'User Manual'**
  String get userManual;

  /// No description provided for @officialWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get officialWebsite;

  /// No description provided for @showCourseWeeks.
  ///
  /// In en, this message translates to:
  /// **'Show Course Weeks'**
  String get showCourseWeeks;

  /// No description provided for @copyCourseTitle.
  ///
  /// In en, this message translates to:
  /// **'New Copy'**
  String get copyCourseTitle;

  /// No description provided for @copyCourseSave.
  ///
  /// In en, this message translates to:
  /// **'Save Copy'**
  String get copyCourseSave;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// No description provided for @resetPasswordStepAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get resetPasswordStepAccount;

  /// No description provided for @resetPasswordStepVerify.
  ///
  /// In en, this message translates to:
  /// **'Verification'**
  String get resetPasswordStepVerify;

  /// No description provided for @resetPasswordStepReset.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get resetPasswordStepReset;

  /// No description provided for @resetPasswordNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get resetPasswordNext;

  /// No description provided for @resetPasswordChooseMethod.
  ///
  /// In en, this message translates to:
  /// **'You are resetting your login password. Choose a verification method:'**
  String get resetPasswordChooseMethod;

  /// No description provided for @resetPasswordViaSms.
  ///
  /// In en, this message translates to:
  /// **'Via SMS'**
  String get resetPasswordViaSms;

  /// No description provided for @resetPasswordSmsTip.
  ///
  /// In en, this message translates to:
  /// **'A verification code will be sent via SMS to your phone {phone}'**
  String resetPasswordSmsTip(String phone);

  /// No description provided for @resetPasswordViaEmail.
  ///
  /// In en, this message translates to:
  /// **'Via Email'**
  String get resetPasswordViaEmail;

  /// No description provided for @resetPasswordEmailTip.
  ///
  /// In en, this message translates to:
  /// **'A verification code will be sent via email to {email}'**
  String resetPasswordEmailTip(String email);

  /// No description provided for @resetPasswordSendCode.
  ///
  /// In en, this message translates to:
  /// **'Send Code'**
  String get resetPasswordSendCode;

  /// No description provided for @resetPasswordResendAfter.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String resetPasswordResendAfter(int seconds);

  /// No description provided for @resetPasswordCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the 6-digit verification code'**
  String get resetPasswordCodeRequired;

  /// No description provided for @resetPasswordNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get resetPasswordNewPasswordLabel;

  /// No description provided for @resetPasswordConfirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get resetPasswordConfirmPasswordLabel;

  /// No description provided for @resetPasswordPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get resetPasswordPasswordMismatch;

  /// No description provided for @resetPasswordPolicyTip.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters and contain upper/lower case letters, digits and special characters'**
  String get resetPasswordPolicyTip;

  /// No description provided for @resetPasswordPolicyInvalid.
  ///
  /// In en, this message translates to:
  /// **'Password does not meet the requirements'**
  String get resetPasswordPolicyInvalid;

  /// No description provided for @resetPasswordSubmit.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get resetPasswordSubmit;

  /// No description provided for @resetPasswordSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password reset successfully. Please log in with your new password.'**
  String get resetPasswordSuccess;

  /// No description provided for @resetPasswordBackToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to Login'**
  String get resetPasswordBackToLogin;

  /// No description provided for @dockLabelCourseCurriculum.
  ///
  /// In en, this message translates to:
  /// **'Course Table'**
  String get dockLabelCourseCurriculum;

  /// No description provided for @courseCurriculum.
  ///
  /// In en, this message translates to:
  /// **'Course Curriculum'**
  String get courseCurriculum;

  /// No description provided for @courseCurriculumDesc.
  ///
  /// In en, this message translates to:
  /// **'View schedules for each course section'**
  String get courseCurriculumDesc;

  /// No description provided for @courseCurriculumNoData.
  ///
  /// In en, this message translates to:
  /// **'No course data'**
  String get courseCurriculumNoData;

  /// No description provided for @courseCurriculumNoSchedule.
  ///
  /// In en, this message translates to:
  /// **'No schedule data'**
  String get courseCurriculumNoSchedule;

  /// No description provided for @courseCurriculumFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get courseCurriculumFilter;

  /// No description provided for @courseCurriculumSemester.
  ///
  /// In en, this message translates to:
  /// **'Semester'**
  String get courseCurriculumSemester;

  /// No description provided for @courseCurriculumDepartment.
  ///
  /// In en, this message translates to:
  /// **'Department'**
  String get courseCurriculumDepartment;

  /// No description provided for @courseCurriculumCategory.
  ///
  /// In en, this message translates to:
  /// **'Course Category'**
  String get courseCurriculumCategory;

  /// No description provided for @courseCurriculumCourseName.
  ///
  /// In en, this message translates to:
  /// **'Course Name'**
  String get courseCurriculumCourseName;

  /// No description provided for @courseCurriculumCourseCode.
  ///
  /// In en, this message translates to:
  /// **'Course Code'**
  String get courseCurriculumCourseCode;

  /// No description provided for @courseCurriculumCourseSeq.
  ///
  /// In en, this message translates to:
  /// **'Course Seq'**
  String get courseCurriculumCourseSeq;

  /// No description provided for @courseCurriculumSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get courseCurriculumSearch;

  /// No description provided for @courseCurriculumLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get courseCurriculumLoadMore;

  /// No description provided for @reminderHostProbeTitle.
  ///
  /// In en, this message translates to:
  /// **'Host notification probe'**
  String get reminderHostProbeTitle;

  /// No description provided for @reminderHostProbeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Schedules one notification N seconds from now through the real pipeline, so you can verify the host actually delivers it.'**
  String get reminderHostProbeSubtitle;

  /// No description provided for @reminderHostProbeAction.
  ///
  /// In en, this message translates to:
  /// **'Fire in 15s'**
  String get reminderHostProbeAction;

  /// No description provided for @reminderHostProbeSent.
  ///
  /// In en, this message translates to:
  /// **'Scheduled. Lock the screen to see the banner.'**
  String get reminderHostProbeSent;

  /// No description provided for @reminderHostProbeDenied.
  ///
  /// In en, this message translates to:
  /// **'Notification permission denied — grant it in system settings first.'**
  String get reminderHostProbeDenied;

  /// No description provided for @reminderHostProbeFailed.
  ///
  /// In en, this message translates to:
  /// **'Scheduling failed'**
  String get reminderHostProbeFailed;

  /// No description provided for @reminderHostProbePermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification permission'**
  String get reminderHostProbePermissionTitle;

  /// No description provided for @reminderHostProbePermissionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get reminderHostProbePermissionUnknown;

  /// No description provided for @reminderHostProbePermissionAuthorized.
  ///
  /// In en, this message translates to:
  /// **'Authorized'**
  String get reminderHostProbePermissionAuthorized;

  /// No description provided for @reminderHostProbePermissionProvisional.
  ///
  /// In en, this message translates to:
  /// **'Provisional (quiet delivery)'**
  String get reminderHostProbePermissionProvisional;

  /// No description provided for @reminderHostProbePermissionEphemeral.
  ///
  /// In en, this message translates to:
  /// **'Ephemeral (temporary authorization)'**
  String get reminderHostProbePermissionEphemeral;

  /// No description provided for @reminderHostProbePermissionDeniedLabel.
  ///
  /// In en, this message translates to:
  /// **'Denied in system settings'**
  String get reminderHostProbePermissionDeniedLabel;

  /// No description provided for @reminderHostProbePermissionNotDetermined.
  ///
  /// In en, this message translates to:
  /// **'Not requested yet'**
  String get reminderHostProbePermissionNotDetermined;

  /// No description provided for @reminderHostProbePermissionUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported on this platform'**
  String get reminderHostProbePermissionUnsupported;

  /// No description provided for @reminderHostProbeRequestPermission.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get reminderHostProbeRequestPermission;

  /// No description provided for @reminderHostProbeOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get reminderHostProbeOpenSettings;

  /// No description provided for @reminderHostProbeOpenSettingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open system settings'**
  String get reminderHostProbeOpenSettingsFailed;

  /// No description provided for @reminderHostProbePermissionGranted.
  ///
  /// In en, this message translates to:
  /// **'Notification permission granted'**
  String get reminderHostProbePermissionGranted;

  /// No description provided for @reminderHostProbePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission denied'**
  String get reminderHostProbePermissionDenied;

  /// No description provided for @reminderProbeTitle.
  ///
  /// In en, this message translates to:
  /// **'课表提醒探针'**
  String get reminderProbeTitle;

  /// No description provided for @reminderProbeBody.
  ///
  /// In en, this message translates to:
  /// **'这是一条 15 秒后触发的测试提醒'**
  String get reminderProbeBody;

  /// No description provided for @reminderPlanEmpty.
  ///
  /// In en, this message translates to:
  /// **'No plan generated yet'**
  String get reminderPlanEmpty;

  /// No description provided for @reminderPlanSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} reminders, window ends {end}'**
  String reminderPlanSummary(int count, String end);

  /// No description provided for @reminderPlanDropped.
  ///
  /// In en, this message translates to:
  /// **'{count} dropped by the platform pending limit'**
  String reminderPlanDropped(int count);

  /// No description provided for @reminderPlanPending.
  ///
  /// In en, this message translates to:
  /// **'System has {count} registered'**
  String reminderPlanPending(int count);

  /// No description provided for @reminderStatusScheduled.
  ///
  /// In en, this message translates to:
  /// **'{count} reminders scheduled, window ends {end}'**
  String reminderStatusScheduled(Object count, Object end);

  /// No description provided for @reminderStatusPending.
  ///
  /// In en, this message translates to:
  /// **'The system has {count} registered'**
  String reminderStatusPending(Object count);

  /// No description provided for @reminderStatusDropped.
  ///
  /// In en, this message translates to:
  /// **'{count} dropped by the platform limit'**
  String reminderStatusDropped(Object count);

  /// No description provided for @reminderStatusError.
  ///
  /// In en, this message translates to:
  /// **'Scheduling failed: {error}'**
  String reminderStatusError(Object error);

  /// No description provided for @reminderLeadMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String reminderLeadMinutes(Object count);

  /// No description provided for @reminderSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications & Reminders'**
  String get reminderSettingsTitle;

  /// No description provided for @reminderMasterSwitch.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminderMasterSwitch;

  /// No description provided for @reminderMasterSwitchHint.
  ///
  /// In en, this message translates to:
  /// **'Turn off to cancel every scheduled reminder'**
  String get reminderMasterSwitchHint;

  /// No description provided for @reminderCourseSection.
  ///
  /// In en, this message translates to:
  /// **'Class reminders'**
  String get reminderCourseSection;

  /// No description provided for @reminderLeadTime.
  ///
  /// In en, this message translates to:
  /// **'Remind me before class'**
  String get reminderLeadTime;

  /// No description provided for @reminderLeadTimeHint.
  ///
  /// In en, this message translates to:
  /// **'How early should a class reminder fire?'**
  String get reminderLeadTimeHint;

  /// No description provided for @reminderLeadTimeMultiHint.
  ///
  /// In en, this message translates to:
  /// **'You can pick more than one. Each adds a separate notification.'**
  String get reminderLeadTimeMultiHint;

  /// No description provided for @reminderQuietSection.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get reminderQuietSection;

  /// No description provided for @reminderQuietEnabled.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get reminderQuietEnabled;

  /// No description provided for @reminderQuietStart.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get reminderQuietStart;

  /// No description provided for @reminderQuietEnd.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get reminderQuietEnd;

  /// No description provided for @reminderStatusSection.
  ///
  /// In en, this message translates to:
  /// **'Scheduling status'**
  String get reminderStatusSection;

  /// No description provided for @reminderStatusEmpty.
  ///
  /// In en, this message translates to:
  /// **'No plan generated yet'**
  String get reminderStatusEmpty;

  /// No description provided for @reminderStatusNoUpcoming.
  ///
  /// In en, this message translates to:
  /// **'No upcoming reminders in this window'**
  String get reminderStatusNoUpcoming;

  /// No description provided for @reminderStatusRefresh.
  ///
  /// In en, this message translates to:
  /// **'Reschedule now'**
  String get reminderStatusRefresh;

  /// No description provided for @reminderPermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off'**
  String get reminderPermissionTitle;

  /// No description provided for @reminderPermissionDeniedHint.
  ///
  /// In en, this message translates to:
  /// **'You denied the permission earlier, so iOS will not ask again. Enable it in system settings.'**
  String get reminderPermissionDeniedHint;

  /// No description provided for @reminderPermissionNotDeterminedHint.
  ///
  /// In en, this message translates to:
  /// **'Grant the permission so reminders can reach you.'**
  String get reminderPermissionNotDeterminedHint;

  /// No description provided for @reminderPermissionUnsupportedHint.
  ///
  /// In en, this message translates to:
  /// **'This platform does not support local reminders.'**
  String get reminderPermissionUnsupportedHint;

  /// No description provided for @reminderPermissionRequest.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get reminderPermissionRequest;

  /// No description provided for @reminderPermissionOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get reminderPermissionOpenSettings;

  /// No description provided for @reminderPermissionOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open system settings'**
  String get reminderPermissionOpenFailed;

  /// No description provided for @reminderPermissionGrantedToast.
  ///
  /// In en, this message translates to:
  /// **'Notification permission granted'**
  String get reminderPermissionGrantedToast;

  /// No description provided for @reminderPermissionDeniedToast.
  ///
  /// In en, this message translates to:
  /// **'Permission denied'**
  String get reminderPermissionDeniedToast;

  /// No description provided for @reminderPermissionFailed.
  ///
  /// In en, this message translates to:
  /// **'Permission request failed'**
  String get reminderPermissionFailed;

  /// No description provided for @reminderPrivacyHint.
  ///
  /// In en, this message translates to:
  /// **'Lock-screen reminders also follow the Show Teacher switch under Course Style: turn it off there and the teacher\'s name won\'t appear in reminders.'**
  String get reminderPrivacyHint;

  /// No description provided for @reminderPlanCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy plan JSON'**
  String get reminderPlanCopy;

  /// No description provided for @reminderPlanCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get reminderPlanCopied;

  /// No description provided for @reminderPlanFailed.
  ///
  /// In en, this message translates to:
  /// **'Plan serialization failed'**
  String get reminderPlanFailed;

  /// No description provided for @liveActivityProbeTitle.
  ///
  /// In en, this message translates to:
  /// **'Live Activity probe'**
  String get liveActivityProbeTitle;

  /// No description provided for @liveActivityProbeOriginTitle.
  ///
  /// In en, this message translates to:
  /// **'Origin Island probe'**
  String get liveActivityProbeOriginTitle;

  /// No description provided for @liveActivityProbeOriginAction.
  ///
  /// In en, this message translates to:
  /// **'Start Origin Island sample'**
  String get liveActivityProbeOriginAction;

  /// No description provided for @liveActivityProbeMagicTitle.
  ///
  /// In en, this message translates to:
  /// **'Magic Capsule probe'**
  String get liveActivityProbeMagicTitle;

  /// No description provided for @liveActivityProbeMagicAction.
  ///
  /// In en, this message translates to:
  /// **'Start Magic Capsule sample'**
  String get liveActivityProbeMagicAction;

  /// No description provided for @liveActivityProbeMagicStarted.
  ///
  /// In en, this message translates to:
  /// **'Started. Press the Home button — the Magic Capsule should appear at the top of the screen.'**
  String get liveActivityProbeMagicStarted;

  /// No description provided for @liveActivityProbeNativeTitle.
  ///
  /// In en, this message translates to:
  /// **'Live notification probe'**
  String get liveActivityProbeNativeTitle;

  /// No description provided for @liveActivityProbeNativeAction.
  ///
  /// In en, this message translates to:
  /// **'Start live notification sample'**
  String get liveActivityProbeNativeAction;

  /// No description provided for @liveActivityProbeNativeStarted.
  ///
  /// In en, this message translates to:
  /// **'Started. Return to the home screen — the system\'s live notification should appear in the status bar.'**
  String get liveActivityProbeNativeStarted;

  /// No description provided for @liveActivityProbeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Starts a Live Activity for a sample course that ends {minutes} minutes from now. Live Activities can only be started while the app is in the foreground.'**
  String liveActivityProbeSubtitle(Object minutes);

  /// No description provided for @liveActivityProbeDurationLabel.
  ///
  /// In en, this message translates to:
  /// **'Sample duration'**
  String get liveActivityProbeDurationLabel;

  /// No description provided for @liveActivityProbeDurationUnit.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get liveActivityProbeDurationUnit;

  /// No description provided for @liveActivityProbeDurationInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number of minutes between 1 and 600.'**
  String get liveActivityProbeDurationInvalid;

  /// No description provided for @liveActivityProbeRunning.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get liveActivityProbeRunning;

  /// No description provided for @liveActivityProbeAction.
  ///
  /// In en, this message translates to:
  /// **'Start sample'**
  String get liveActivityProbeAction;

  /// No description provided for @liveActivityProbeStarted.
  ///
  /// In en, this message translates to:
  /// **'Started. Press the Home button — the Dynamic Island should appear.'**
  String get liveActivityProbeStarted;

  /// No description provided for @liveActivityProbeOriginStarted.
  ///
  /// In en, this message translates to:
  /// **'Started. Press the Home button — the Origin Island should appear.'**
  String get liveActivityProbeOriginStarted;

  /// No description provided for @liveActivityProbeEnded.
  ///
  /// In en, this message translates to:
  /// **'Sample Live Activity ended'**
  String get liveActivityProbeEnded;

  /// No description provided for @liveActivityProbeEndAction.
  ///
  /// In en, this message translates to:
  /// **'End sample'**
  String get liveActivityProbeEndAction;

  /// No description provided for @liveActivityProbeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to start'**
  String get liveActivityProbeFailed;

  /// No description provided for @liveActivityProbeUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This device or system does not support Live Activities (requires iOS 16.1+).'**
  String get liveActivityProbeUnsupported;

  /// No description provided for @liveActivityProbeUnsupportedAndroid.
  ///
  /// In en, this message translates to:
  /// **'Live notifications are unavailable on this device or system (system support and notification permission are required).'**
  String get liveActivityProbeUnsupportedAndroid;

  /// No description provided for @liveActivityProbeNotAuthorized.
  ///
  /// In en, this message translates to:
  /// **'Live Activities are turned off in system settings.'**
  String get liveActivityProbeNotAuthorized;

  /// No description provided for @liveActivityProbeForegroundRequired.
  ///
  /// In en, this message translates to:
  /// **'Live Activities can only be started while the app is in the foreground.'**
  String get liveActivityProbeForegroundRequired;

  /// No description provided for @liveActivityProbeSampleCourse.
  ///
  /// In en, this message translates to:
  /// **'Sample Course'**
  String get liveActivityProbeSampleCourse;

  /// No description provided for @liveActivityProbeSampleLocation.
  ///
  /// In en, this message translates to:
  /// **'Building C · Room 407'**
  String get liveActivityProbeSampleLocation;

  /// No description provided for @liveActivityProbeSampleNext.
  ///
  /// In en, this message translates to:
  /// **'Linear Algebra'**
  String get liveActivityProbeSampleNext;

  /// No description provided for @liveActivityProbeCourseNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Course name'**
  String get liveActivityProbeCourseNameLabel;

  /// No description provided for @liveActivityProbeLocationLabel.
  ///
  /// In en, this message translates to:
  /// **'Course location'**
  String get liveActivityProbeLocationLabel;

  /// No description provided for @liveActivityProbeNextCourseNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Next course name'**
  String get liveActivityProbeNextCourseNameLabel;

  /// No description provided for @liveActivityProbeCourseNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a course name.'**
  String get liveActivityProbeCourseNameRequired;

  /// No description provided for @liveActivityProbeEndNowAction.
  ///
  /// In en, this message translates to:
  /// **'End now'**
  String get liveActivityProbeEndNowAction;

  /// No description provided for @liveActivityProbeStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Live Activity status'**
  String get liveActivityProbeStatusTitle;

  /// No description provided for @liveActivityProbeStatusSupported.
  ///
  /// In en, this message translates to:
  /// **'Supported and enabled'**
  String get liveActivityProbeStatusSupported;

  /// No description provided for @liveActivityProbeStatusUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Not supported / disabled'**
  String get liveActivityProbeStatusUnsupported;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @legalInfo.
  ///
  /// In en, this message translates to:
  /// **'Legal Information'**
  String get legalInfo;

  /// No description provided for @supportAndHelp.
  ///
  /// In en, this message translates to:
  /// **'Support & Help'**
  String get supportAndHelp;

  /// No description provided for @docLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load document'**
  String get docLoadFailed;

  /// No description provided for @logPersistenceSwitch.
  ///
  /// In en, this message translates to:
  /// **'Keep diagnostic logs on device'**
  String get logPersistenceSwitch;

  /// No description provided for @runtimeLogs.
  ///
  /// In en, this message translates to:
  /// **'Runtime logs'**
  String get runtimeLogs;

  /// No description provided for @logCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get logCopyAll;

  /// No description provided for @logSaveShare.
  ///
  /// In en, this message translates to:
  /// **'Save and share'**
  String get logSaveShare;

  /// No description provided for @logCopyFolderPath.
  ///
  /// In en, this message translates to:
  /// **'Copy log folder path'**
  String get logCopyFolderPath;

  /// No description provided for @logOpenFolder.
  ///
  /// In en, this message translates to:
  /// **'Open log folder'**
  String get logOpenFolder;

  /// No description provided for @logClearMemory.
  ///
  /// In en, this message translates to:
  /// **'Clear memory logs'**
  String get logClearMemory;

  /// No description provided for @logAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get logAll;

  /// No description provided for @logAuthentication.
  ///
  /// In en, this message translates to:
  /// **'Authentication'**
  String get logAuthentication;

  /// No description provided for @logBusinessErrors.
  ///
  /// In en, this message translates to:
  /// **'Business errors'**
  String get logBusinessErrors;

  /// No description provided for @logAllTags.
  ///
  /// In en, this message translates to:
  /// **'All tags'**
  String get logAllTags;

  /// No description provided for @logNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching logs'**
  String get logNoMatches;

  /// No description provided for @logCategoryAuthentication.
  ///
  /// In en, this message translates to:
  /// **'Authentication'**
  String get logCategoryAuthentication;

  /// No description provided for @logCategoryBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get logCategoryBusiness;

  /// No description provided for @logStackTrace.
  ///
  /// In en, this message translates to:
  /// **'Stack trace'**
  String get logStackTrace;

  /// No description provided for @logCopied.
  ///
  /// In en, this message translates to:
  /// **'Logs copied to clipboard'**
  String get logCopied;

  /// No description provided for @logCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy logs'**
  String get logCopyFailed;

  /// No description provided for @logShared.
  ///
  /// In en, this message translates to:
  /// **'Log snapshot exported'**
  String get logShared;

  /// No description provided for @logSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save logs'**
  String get logSaveFailed;

  /// No description provided for @logShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not share logs. The saved snapshot is still available.'**
  String get logShareFailed;

  /// No description provided for @logClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear logs in memory?'**
  String get logClearTitle;

  /// No description provided for @logClearHint.
  ///
  /// In en, this message translates to:
  /// **'Only logs from the current process will be cleared. Saved log files are kept.'**
  String get logClearHint;

  /// No description provided for @logPersistenceOff.
  ///
  /// In en, this message translates to:
  /// **'Logs stay in memory and are lost when the app closes'**
  String get logPersistenceOff;

  /// No description provided for @logPersistenceActive.
  ///
  /// In en, this message translates to:
  /// **'Warnings and errors are saved (about 6 MB)'**
  String get logPersistenceActive;

  /// No description provided for @logPersistenceRetryHint.
  ///
  /// In en, this message translates to:
  /// **'Turn this off and on to retry. If it still fails, check available storage.'**
  String get logPersistenceRetryHint;

  /// No description provided for @logPersistenceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Log file writing is unavailable{reason}'**
  String logPersistenceUnavailable(String reason);

  /// No description provided for @logDroppedEntries.
  ///
  /// In en, this message translates to:
  /// **'Queued log entries dropped: {count}'**
  String logDroppedEntries(int count);

  /// No description provided for @logDirectoryCopied.
  ///
  /// In en, this message translates to:
  /// **'Folder path copied: {path}\nUse Save and share to export logs.'**
  String logDirectoryCopied(String path);

  /// No description provided for @logSaved.
  ///
  /// In en, this message translates to:
  /// **'Log snapshot saved to: {path}'**
  String logSaved(String path);

  /// No description provided for @logDirectoryOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the log folder'**
  String get logDirectoryOpenFailed;

  /// No description provided for @logStartupTitle.
  ///
  /// In en, this message translates to:
  /// **'Bugaoshan could not start'**
  String get logStartupTitle;

  /// No description provided for @logCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy logs'**
  String get logCopy;

  /// No description provided for @logSave.
  ///
  /// In en, this message translates to:
  /// **'Save logs'**
  String get logSave;

  /// No description provided for @logShare.
  ///
  /// In en, this message translates to:
  /// **'Share logs'**
  String get logShare;

  /// No description provided for @cloudPrintTitle.
  ///
  /// In en, this message translates to:
  /// **'Library print & scan'**
  String get cloudPrintTitle;

  /// No description provided for @cloudPrintDock.
  ///
  /// In en, this message translates to:
  /// **'Cloud print'**
  String get cloudPrintDock;

  /// No description provided for @cloudPrintDesc.
  ///
  /// In en, this message translates to:
  /// **'Batch upload documents, manage print jobs and download scans'**
  String get cloudPrintDesc;

  /// No description provided for @cloudPrintQueue.
  ///
  /// In en, this message translates to:
  /// **'Upload queue'**
  String get cloudPrintQueue;

  /// No description provided for @cloudPrintJobs.
  ///
  /// In en, this message translates to:
  /// **'Print jobs'**
  String get cloudPrintJobs;

  /// No description provided for @cloudPrintScans.
  ///
  /// In en, this message translates to:
  /// **'Scans'**
  String get cloudPrintScans;

  /// No description provided for @cloudPrintChoose.
  ///
  /// In en, this message translates to:
  /// **'Add files'**
  String get cloudPrintChoose;

  /// No description provided for @cloudPrintSettings.
  ///
  /// In en, this message translates to:
  /// **'Default print settings'**
  String get cloudPrintSettings;

  /// No description provided for @cloudPrintSharedSettings.
  ///
  /// In en, this message translates to:
  /// **'Default print settings'**
  String get cloudPrintSharedSettings;

  /// No description provided for @cloudPrintFileSettings.
  ///
  /// In en, this message translates to:
  /// **'File print settings'**
  String get cloudPrintFileSettings;

  /// No description provided for @cloudPrintEmptyQueue.
  ///
  /// In en, this message translates to:
  /// **'Choose one or more documents to start'**
  String get cloudPrintEmptyQueue;

  /// No description provided for @cloudPrintHint.
  ///
  /// In en, this message translates to:
  /// **'Uploads create print jobs. Confirm printing with your campus card at a library terminal.'**
  String get cloudPrintHint;

  /// No description provided for @cloudPrintScanHint.
  ///
  /// In en, this message translates to:
  /// **'Scan at a library machine first. Your scanned files will appear here for download and sharing.'**
  String get cloudPrintScanHint;

  /// No description provided for @cloudPrintScanEmpty.
  ///
  /// In en, this message translates to:
  /// **'No scanned documents'**
  String get cloudPrintScanEmpty;

  /// No description provided for @cloudPrintJobsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No print jobs'**
  String get cloudPrintJobsEmpty;

  /// No description provided for @cloudPrintLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the list. Refresh to try again.'**
  String get cloudPrintLoadFailed;

  /// No description provided for @cloudPrintSelection.
  ///
  /// In en, this message translates to:
  /// **'Added {added}; duplicates skipped: {duplicates}; unreadable or unsupported: {invalid}'**
  String cloudPrintSelection(int added, int duplicates, int invalid);

  /// No description provided for @cloudPrintStart.
  ///
  /// In en, this message translates to:
  /// **'Upload pending ({count})'**
  String cloudPrintStart(int count);

  /// No description provided for @cloudPrintStop.
  ///
  /// In en, this message translates to:
  /// **'Stop uploading'**
  String get cloudPrintStop;

  /// No description provided for @cloudPrintStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping after this file'**
  String get cloudPrintStopping;

  /// No description provided for @cloudPrintRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Requeue failed files'**
  String get cloudPrintRetryFailed;

  /// No description provided for @cloudPrintClearFinished.
  ///
  /// In en, this message translates to:
  /// **'Clear list'**
  String get cloudPrintClearFinished;

  /// No description provided for @cloudPrintPending.
  ///
  /// In en, this message translates to:
  /// **'Ready to upload'**
  String get cloudPrintPending;

  /// No description provided for @cloudPrintUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading {percent}%'**
  String cloudPrintUploading(int percent);

  /// No description provided for @cloudPrintProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing document…'**
  String get cloudPrintProcessing;

  /// No description provided for @cloudPrintUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get cloudPrintUploaded;

  /// No description provided for @cloudPrintFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get cloudPrintFailed;

  /// No description provided for @cloudPrintUncertain.
  ///
  /// In en, this message translates to:
  /// **'Check whether a job was created'**
  String get cloudPrintUncertain;

  /// No description provided for @cloudPrintVerify.
  ///
  /// In en, this message translates to:
  /// **'Check print jobs'**
  String get cloudPrintVerify;

  /// No description provided for @cloudPrintVerificationPending.
  ///
  /// In en, this message translates to:
  /// **'Upload accepted; verify the job in Print jobs before uploading again.'**
  String get cloudPrintVerificationPending;

  /// No description provided for @cloudPrintDuplicatePending.
  ///
  /// In en, this message translates to:
  /// **'A duplicate file was detected. Check it in Print jobs.'**
  String get cloudPrintDuplicatePending;

  /// No description provided for @cloudPrintRequeue.
  ///
  /// In en, this message translates to:
  /// **'Upload again'**
  String get cloudPrintRequeue;

  /// No description provided for @cloudPrintMissingConfirm.
  ///
  /// In en, this message translates to:
  /// **'I checked: no job was created'**
  String get cloudPrintMissingConfirm;

  /// No description provided for @cloudPrintMissingHint.
  ///
  /// In en, this message translates to:
  /// **'Only requeue after checking Print jobs and confirming this document is missing. Uploading again may create a duplicate job.'**
  String get cloudPrintMissingHint;

  /// No description provided for @cloudPrintFailureAuth.
  ///
  /// In en, this message translates to:
  /// **'The session expired before submission. Sign in again before retrying.'**
  String get cloudPrintFailureAuth;

  /// No description provided for @cloudPrintFailureSize.
  ///
  /// In en, this message translates to:
  /// **'The server rejected this file because it is too large.'**
  String get cloudPrintFailureSize;

  /// No description provided for @cloudPrintFailureRequest.
  ///
  /// In en, this message translates to:
  /// **'Check the file and network, then upload it again.'**
  String get cloudPrintFailureRequest;

  /// No description provided for @cloudPrintRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from upload queue'**
  String get cloudPrintRemove;

  /// No description provided for @cloudPrintColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get cloudPrintColor;

  /// No description provided for @cloudPrintMono.
  ///
  /// In en, this message translates to:
  /// **'Black & white'**
  String get cloudPrintMono;

  /// No description provided for @cloudPrintFullColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get cloudPrintFullColor;

  /// No description provided for @cloudPrintPaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get cloudPrintPaper;

  /// No description provided for @cloudPrintOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original size'**
  String get cloudPrintOriginal;

  /// No description provided for @cloudPrintDuplex.
  ///
  /// In en, this message translates to:
  /// **'Sides'**
  String get cloudPrintDuplex;

  /// No description provided for @cloudPrintLongEdge.
  ///
  /// In en, this message translates to:
  /// **'Duplex, long edge'**
  String get cloudPrintLongEdge;

  /// No description provided for @cloudPrintShortEdge.
  ///
  /// In en, this message translates to:
  /// **'Duplex, short edge'**
  String get cloudPrintShortEdge;

  /// No description provided for @cloudPrintSimplex.
  ///
  /// In en, this message translates to:
  /// **'Single-sided'**
  String get cloudPrintSimplex;

  /// No description provided for @cloudPrintCopies.
  ///
  /// In en, this message translates to:
  /// **'Copies'**
  String get cloudPrintCopies;

  /// No description provided for @cloudPrintPages.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get cloudPrintPages;

  /// No description provided for @cloudPrintPagesHint.
  ///
  /// In en, this message translates to:
  /// **'Blank: all pages; or 2, 2-5'**
  String get cloudPrintPagesHint;

  /// No description provided for @cloudPrintAllPages.
  ///
  /// In en, this message translates to:
  /// **'All pages'**
  String get cloudPrintAllPages;

  /// No description provided for @cloudPrintInvalidCopies.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive number of copies'**
  String get cloudPrintInvalidCopies;

  /// No description provided for @cloudPrintInvalidPages.
  ///
  /// In en, this message translates to:
  /// **'Enter one page or a continuous range such as 2-5'**
  String get cloudPrintInvalidPages;

  /// No description provided for @cloudPrintSummary.
  ///
  /// In en, this message translates to:
  /// **'{copies} copies · {pages}'**
  String cloudPrintSummary(int copies, String pages);

  /// No description provided for @cloudPrintJobInfo.
  ///
  /// In en, this message translates to:
  /// **'{pages} pages · {copies} copies'**
  String cloudPrintJobInfo(int pages, int copies);

  /// No description provided for @cloudPrintJobCreated.
  ///
  /// In en, this message translates to:
  /// **'{date} {time}'**
  String cloudPrintJobCreated(String date, String time);

  /// No description provided for @cloudPrintPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get cloudPrintPreview;

  /// No description provided for @cloudPrintPreviewPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String cloudPrintPreviewPage(int page, int total);

  /// No description provided for @cloudPrintPreviewFailed.
  ///
  /// In en, this message translates to:
  /// **'Preview failed. Please try again.'**
  String get cloudPrintPreviewFailed;

  /// No description provided for @cloudPrintDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete job'**
  String get cloudPrintDelete;

  /// No description provided for @cloudPrintDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? You will need to upload it again to print.'**
  String cloudPrintDeleteConfirm(String name);

  /// No description provided for @cloudPrintSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get cloudPrintSelectAll;

  /// No description provided for @cloudPrintDeleteSelected.
  ///
  /// In en, this message translates to:
  /// **'Delete selected ({count})'**
  String cloudPrintDeleteSelected(int count);

  /// No description provided for @cloudPrintDeleteSelectedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} selected item(s)? You will need to upload them again to print.'**
  String cloudPrintDeleteSelectedConfirm(int count);

  /// No description provided for @cloudPrintScanDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete the scan record for “{name}”? Files already downloaded are not affected.'**
  String cloudPrintScanDeleteConfirm(String name);

  /// No description provided for @cloudPrintScanDeleteSelectedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} selected scan record(s)? Files already downloaded are not affected.'**
  String cloudPrintScanDeleteSelectedConfirm(int count);

  /// No description provided for @cloudPrintDeletedCount.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} item(s)'**
  String cloudPrintDeletedCount(int count);

  /// No description provided for @cloudPrintDeletePartial.
  ///
  /// In en, this message translates to:
  /// **'Deleted {deleted}, {failed} failed. Please retry.'**
  String cloudPrintDeletePartial(int deleted, int failed);

  /// No description provided for @cloudPrintCleanExpired.
  ///
  /// In en, this message translates to:
  /// **'Clean up expired'**
  String get cloudPrintCleanExpired;

  /// No description provided for @cloudPrintCleanExpiredConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} expired scan record(s)?'**
  String cloudPrintCleanExpiredConfirm(int count);

  /// No description provided for @cloudPrintDownloadSelected.
  ///
  /// In en, this message translates to:
  /// **'Download selected'**
  String get cloudPrintDownloadSelected;

  /// No description provided for @cloudPrintShareSelected.
  ///
  /// In en, this message translates to:
  /// **'Share selected'**
  String get cloudPrintShareSelected;

  /// No description provided for @cloudPrintDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get cloudPrintDownload;

  /// No description provided for @cloudPrintShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get cloudPrintShare;

  /// No description provided for @cloudPrintScanExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get cloudPrintScanExpired;

  /// No description provided for @cloudPrintDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed. You can retry the failed files.'**
  String get cloudPrintDownloadFailed;

  /// No description provided for @cloudPrintDownloadDone.
  ///
  /// In en, this message translates to:
  /// **'Download finished. Completed files can be opened or shared.'**
  String get cloudPrintDownloadDone;

  /// No description provided for @cloudPrintOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file. Try sharing it to another app.'**
  String get cloudPrintOpenFailed;

  /// No description provided for @cloudPrintShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not share the files. Downloaded copies are kept.'**
  String get cloudPrintShareFailed;

  /// No description provided for @cloudPrintPickFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not select files. Please try again.'**
  String get cloudPrintPickFailed;

  /// No description provided for @dockLabelCcfddl.
  ///
  /// In en, this message translates to:
  /// **'CCFDDL'**
  String get dockLabelCcfddl;

  /// No description provided for @ccfddlTitle.
  ///
  /// In en, this message translates to:
  /// **'CCFDDL Deadlines'**
  String get ccfddlTitle;

  /// No description provided for @ccfddlDesc.
  ///
  /// In en, this message translates to:
  /// **'Track CS conference submission countdowns, CCF/CORE rankings, and acceptance rates'**
  String get ccfddlDesc;

  /// No description provided for @ccfddlTabUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get ccfddlTabUpcoming;

  /// No description provided for @ccfddlTabAll.
  ///
  /// In en, this message translates to:
  /// **'All Venues'**
  String get ccfddlTabAll;

  /// No description provided for @ccfddlTabFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get ccfddlTabFavorites;

  /// No description provided for @ccfddlSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search acronym, full name, or topic...'**
  String get ccfddlSearchHint;

  /// No description provided for @ccfddlFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter Conferences'**
  String get ccfddlFilterTitle;

  /// No description provided for @ccfddlFilterReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get ccfddlFilterReset;

  /// No description provided for @ccfddlFilterApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get ccfddlFilterApply;

  /// No description provided for @ccfddlFilterCategory.
  ///
  /// In en, this message translates to:
  /// **'CCF Subject Category'**
  String get ccfddlFilterCategory;

  /// No description provided for @ccfddlFilterCcfRank.
  ///
  /// In en, this message translates to:
  /// **'CCF Rank'**
  String get ccfddlFilterCcfRank;

  /// No description provided for @ccfddlFilterCoreRank.
  ///
  /// In en, this message translates to:
  /// **'CORE Rank'**
  String get ccfddlFilterCoreRank;

  /// No description provided for @ccfddlFilterThcplRank.
  ///
  /// In en, this message translates to:
  /// **'TH-CPL Rank'**
  String get ccfddlFilterThcplRank;

  /// No description provided for @ccfddlIncludeTbd.
  ///
  /// In en, this message translates to:
  /// **'Include TBD upcoming editions'**
  String get ccfddlIncludeTbd;

  /// No description provided for @ccfddlTimezoneUtc8.
  ///
  /// In en, this message translates to:
  /// **'Beijing Time (UTC+8)'**
  String get ccfddlTimezoneUtc8;

  /// No description provided for @ccfddlTimezoneOriginal.
  ///
  /// In en, this message translates to:
  /// **'Conference Timezone'**
  String get ccfddlTimezoneOriginal;

  /// No description provided for @ccfddlTimezoneOrigShort.
  ///
  /// In en, this message translates to:
  /// **'ORIG'**
  String get ccfddlTimezoneOrigShort;

  /// No description provided for @ccfddlRefreshSuccess.
  ///
  /// In en, this message translates to:
  /// **'Conference deadlines updated'**
  String get ccfddlRefreshSuccess;

  /// No description provided for @ccfddlEmptyUpcoming.
  ///
  /// In en, this message translates to:
  /// **'No upcoming deadlines match current filters'**
  String get ccfddlEmptyUpcoming;

  /// No description provided for @ccfddlEmptyFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorite conferences yet. Tap the star icon to track deadlines.'**
  String get ccfddlEmptyFavorites;

  /// No description provided for @ccfddlMilestoneAbstract.
  ///
  /// In en, this message translates to:
  /// **'Abstract Deadline'**
  String get ccfddlMilestoneAbstract;

  /// No description provided for @ccfddlMilestoneSubmission.
  ///
  /// In en, this message translates to:
  /// **'Submission Deadline'**
  String get ccfddlMilestoneSubmission;

  /// No description provided for @ccfddlMilestoneRebuttal.
  ///
  /// In en, this message translates to:
  /// **'Rebuttal Deadline'**
  String get ccfddlMilestoneRebuttal;

  /// No description provided for @ccfddlMilestoneDecision.
  ///
  /// In en, this message translates to:
  /// **'Notification'**
  String get ccfddlMilestoneDecision;

  /// No description provided for @ccfddlTbd.
  ///
  /// In en, this message translates to:
  /// **'TBD'**
  String get ccfddlTbd;

  /// No description provided for @ccfddlExpired.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get ccfddlExpired;

  /// No description provided for @ccfddlCountdownDays.
  ///
  /// In en, this message translates to:
  /// **'{days}d {hms}'**
  String ccfddlCountdownDays(int days, String hms);

  /// No description provided for @ccfddlAcceptanceRate.
  ///
  /// In en, this message translates to:
  /// **'Acceptance Rate'**
  String get ccfddlAcceptanceRate;

  /// No description provided for @ccfddlTimelineSection.
  ///
  /// In en, this message translates to:
  /// **'Submission Timeline'**
  String get ccfddlTimelineSection;

  /// No description provided for @ccfddlAcceptanceSection.
  ///
  /// In en, this message translates to:
  /// **'Historical Acceptance Rates'**
  String get ccfddlAcceptanceSection;

  /// No description provided for @ccfddlNoAcceptanceData.
  ///
  /// In en, this message translates to:
  /// **'No historical acceptance statistics recorded'**
  String get ccfddlNoAcceptanceData;

  /// No description provided for @ccfddlOfficialWebsite.
  ///
  /// In en, this message translates to:
  /// **'Official Website'**
  String get ccfddlOfficialWebsite;

  /// No description provided for @ccfddlVenuePage.
  ///
  /// In en, this message translates to:
  /// **'CCFDDL Page'**
  String get ccfddlVenuePage;

  /// No description provided for @ccfddlDblpPage.
  ///
  /// In en, this message translates to:
  /// **'DBLP'**
  String get ccfddlDblpPage;

  /// No description provided for @ccfddlOpenLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the link in browser.'**
  String get ccfddlOpenLinkFailed;

  /// No description provided for @ccfddlFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get ccfddlFavorite;

  /// No description provided for @ccfddlUnfavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get ccfddlUnfavorite;

  /// No description provided for @ccfddlExportCalendarTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Deadlines to Calendar'**
  String get ccfddlExportCalendarTitle;

  /// No description provided for @ccfddlExportFavoritesCalendar.
  ///
  /// In en, this message translates to:
  /// **'Export Favorited Deadlines'**
  String get ccfddlExportFavoritesCalendar;

  /// No description provided for @ccfddlConferenceDate.
  ///
  /// In en, this message translates to:
  /// **'Conference Date'**
  String get ccfddlConferenceDate;

  /// No description provided for @ccfddlConferencePlace.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get ccfddlConferencePlace;

  /// No description provided for @ccfddlRoundLabel.
  ///
  /// In en, this message translates to:
  /// **'Round {round}'**
  String ccfddlRoundLabel(int round);

  /// No description provided for @ccfddlAcceptanceDetail.
  ///
  /// In en, this message translates to:
  /// **'{accepted} / {submitted} accepted'**
  String ccfddlAcceptanceDetail(int accepted, int submitted);

  /// No description provided for @ccfddlRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to refresh conference data. Showing cached snapshot.'**
  String get ccfddlRefreshFailed;

  /// No description provided for @ccfddlNoUpcomingToExport.
  ///
  /// In en, this message translates to:
  /// **'No upcoming dated deadlines to export.'**
  String get ccfddlNoUpcomingToExport;

  /// No description provided for @ccfddlLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String ccfddlLastUpdated(String time);

  /// No description provided for @ccfddlCalendarOriginalDeadline.
  ///
  /// In en, this message translates to:
  /// **'Original Deadline: {value}'**
  String ccfddlCalendarOriginalDeadline(String value);

  /// No description provided for @ccfddlCalendarNote.
  ///
  /// In en, this message translates to:
  /// **'Note: {value}'**
  String ccfddlCalendarNote(String value);

  /// No description provided for @ccfddlCalendarConferenceDate.
  ///
  /// In en, this message translates to:
  /// **'Conference Date: {value}'**
  String ccfddlCalendarConferenceDate(String value);

  /// No description provided for @ccfddlCalendarWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website: {value}'**
  String ccfddlCalendarWebsite(String value);

  /// No description provided for @ccfddlShowPastDeadlines.
  ///
  /// In en, this message translates to:
  /// **'Show past deadlines ({count})'**
  String ccfddlShowPastDeadlines(int count);

  /// No description provided for @ccfddlHidePastDeadlines.
  ///
  /// In en, this message translates to:
  /// **'Hide past deadlines'**
  String get ccfddlHidePastDeadlines;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script+country codes are specified.
  switch (locale.toString()) {
    case 'zh_Hans_CN':
      return AppLocalizationsZhHansCn();
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
