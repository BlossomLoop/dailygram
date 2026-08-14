import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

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

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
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
  static const List<Locale> supportedLocales = <Locale>[Locale('zh')];

  /// 应用标题与品牌名称
  ///
  /// In zh, this message translates to:
  /// **'DailyGram'**
  String get appName;

  /// 底部导航栏“今天”页签标签
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get todayTab;

  /// 底部导航栏“日历”页签标签
  ///
  /// In zh, this message translates to:
  /// **'日历'**
  String get calendarTab;

  /// 底部导航栏“统计”页签标签
  ///
  /// In zh, this message translates to:
  /// **'统计'**
  String get statisticsTab;

  /// 底部导航栏“设置”页签标签
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsTab;

  /// M1 应用骨架主内容区的占位提示
  ///
  /// In zh, this message translates to:
  /// **'功能将在后续里程碑中实现'**
  String get foundationPlaceholder;

  /// No description provided for @todayLoadingLabel.
  ///
  /// In zh, this message translates to:
  /// **'正在读取今天的习惯'**
  String get todayLoadingLabel;

  /// No description provided for @todayEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'从第一个习惯开始'**
  String get todayEmptyTitle;

  /// No description provided for @todayEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'创建一个想坚持的习惯，今天就能开始记录。'**
  String get todayEmptyBody;

  /// No description provided for @todayCreateFirstHabit.
  ///
  /// In zh, this message translates to:
  /// **'创建第一个习惯'**
  String get todayCreateFirstHabit;

  /// No description provided for @todayCompletedSummary.
  ///
  /// In zh, this message translates to:
  /// **'{completed}/{total} 已完成'**
  String todayCompletedSummary(int completed, int total);

  /// No description provided for @todayAllComplete.
  ///
  /// In zh, this message translates to:
  /// **'今天全部完成'**
  String get todayAllComplete;

  /// No description provided for @todayKeepGoing.
  ///
  /// In zh, this message translates to:
  /// **'按自己的节奏继续'**
  String get todayKeepGoing;

  /// No description provided for @todayCompleteStatus.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get todayCompleteStatus;

  /// No description provided for @todayIncompleteStatus.
  ///
  /// In zh, this message translates to:
  /// **'待完成'**
  String get todayIncompleteStatus;

  /// No description provided for @todayWeeklyProgress.
  ///
  /// In zh, this message translates to:
  /// **'本周 {completed}/{target} 天'**
  String todayWeeklyProgress(int completed, int target);

  /// No description provided for @todayValueProgress.
  ///
  /// In zh, this message translates to:
  /// **'{current} / {target} {unit}'**
  String todayValueProgress(String current, String target, String unit);

  /// No description provided for @todayBooleanCompleteAction.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get todayBooleanCompleteAction;

  /// No description provided for @todayBooleanUndoAction.
  ///
  /// In zh, this message translates to:
  /// **'撤销'**
  String get todayBooleanUndoAction;

  /// No description provided for @todayCountAction.
  ///
  /// In zh, this message translates to:
  /// **'+1'**
  String get todayCountAction;

  /// No description provided for @todayIncrementAction.
  ///
  /// In zh, this message translates to:
  /// **'+{amount} {unit}'**
  String todayIncrementAction(String amount, String unit);

  /// No description provided for @todaySavingAction.
  ///
  /// In zh, this message translates to:
  /// **'正在保存…'**
  String get todaySavingAction;

  /// 今天页提示普通提醒时间已经到达，不表示系统通知已送达
  ///
  /// In zh, this message translates to:
  /// **'已到提醒时间'**
  String get todayReminderDueHint;

  /// No description provided for @todayUnknownReadFailure.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取今天的数据，请重试'**
  String get todayUnknownReadFailure;

  /// 设置首页和外观设置页的标题
  ///
  /// In zh, this message translates to:
  /// **'外观与语言'**
  String get appearanceSettingsTitle;

  /// 设置首页和换日时间页的标题
  ///
  /// In zh, this message translates to:
  /// **'换日时间'**
  String get rolloverSettingsTitle;

  /// 外观设置页的主题分组标题
  ///
  /// In zh, this message translates to:
  /// **'主题'**
  String get themeSettingsLabel;

  /// 跟随设备系统主题的选项
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get themeSystemLabel;

  /// 浅色主题选项
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get themeLightLabel;

  /// 深色主题选项
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get themeDarkLabel;

  /// 外观设置页的语言分组标题
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get languageSettingsLabel;

  /// 当前 Beta 版本提供的应用语言
  ///
  /// In zh, this message translates to:
  /// **'简体中文'**
  String get simplifiedChineseLabel;

  /// 换日时间规则说明
  ///
  /// In zh, this message translates to:
  /// **'在这个时间之前的记录归入前一个记录日。'**
  String get rolloverSettingsDescription;

  /// 换日时间选择控件的标签
  ///
  /// In zh, this message translates to:
  /// **'每天换日时间'**
  String get rolloverTimeLabel;

  /// 换日时间选择器的帮助标题
  ///
  /// In zh, this message translates to:
  /// **'选择换日时间'**
  String get rolloverTimePickerHelp;

  /// 保存当前设置的操作标签
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get saveAction;

  /// 取消当前操作的标签
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancelAction;

  /// 确认当前选择的标签
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get confirmAction;

  /// 设置读取失败时显示的安全提示
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取应用设置，请稍后重试'**
  String get settingsReadFailedMessage;

  /// 未知设置写入失败时显示的安全提示
  ///
  /// In zh, this message translates to:
  /// **'暂时无法保存应用设置，请稍后重试'**
  String get settingsWriteFailedMessage;

  /// 启动门禁读取本地设置时的无障碍进度说明
  ///
  /// In zh, this message translates to:
  /// **'正在读取本地设置'**
  String get startupLoadingLabel;

  /// 启动设置出现未知读取错误时的安全提示
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取启动设置，请重试'**
  String get startupReadFailedMessage;

  /// 首次使用引导页标题
  ///
  /// In zh, this message translates to:
  /// **'欢迎使用 DailyGram'**
  String get onboardingTitle;

  /// 首次使用引导页简介
  ///
  /// In zh, this message translates to:
  /// **'从一个习惯开始，把值得坚持的日常留在身边。'**
  String get onboardingIntroduction;

  /// 首次引导的本地数据说明标题
  ///
  /// In zh, this message translates to:
  /// **'数据只保存在这台设备'**
  String get onboardingLocalDataTitle;

  /// 首次引导的本地数据说明正文
  ///
  /// In zh, this message translates to:
  /// **'无需账号和云端服务，你的习惯与记录默认不会离开设备。'**
  String get onboardingLocalDataBody;

  /// 首次引导的提醒价值说明标题
  ///
  /// In zh, this message translates to:
  /// **'让提醒帮你记住重要的事'**
  String get onboardingReminderTitle;

  /// 首次引导的提醒价值说明正文
  ///
  /// In zh, this message translates to:
  /// **'为习惯设置本地提醒，在合适的时间收到通知；权限与精确模式由你决定。'**
  String get onboardingReminderBody;

  /// 首次引导的本地备份提示标题
  ///
  /// In zh, this message translates to:
  /// **'定期备份，换机也更安心'**
  String get onboardingBackupTitle;

  /// 首次引导的本地备份提示正文
  ///
  /// In zh, this message translates to:
  /// **'当前版本尚不支持导出备份。数据仅保存在本机，请勿卸载应用或清除应用数据。'**
  String get onboardingBackupBody;

  /// 完成首次引导并创建习惯的按钮标签
  ///
  /// In zh, this message translates to:
  /// **'开始使用'**
  String get onboardingStartAction;

  /// 首次引导完成标记写入中的按钮标签
  ///
  /// In zh, this message translates to:
  /// **'正在准备…'**
  String get onboardingStartingAction;

  /// 首次引导完成标记出现未知写入错误时的安全提示
  ///
  /// In zh, this message translates to:
  /// **'暂时无法保存引导状态，请重试'**
  String get onboardingWriteFailedMessage;

  /// No description provided for @createHabitTitle.
  ///
  /// In zh, this message translates to:
  /// **'创建习惯'**
  String get createHabitTitle;

  /// No description provided for @editHabitTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑习惯'**
  String get editHabitTitle;

  /// No description provided for @habitNameSection.
  ///
  /// In zh, this message translates to:
  /// **'名称与颜色'**
  String get habitNameSection;

  /// No description provided for @habitNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'习惯名称'**
  String get habitNameLabel;

  /// No description provided for @habitColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'颜色'**
  String get habitColorLabel;

  /// No description provided for @habitRecordSection.
  ///
  /// In zh, this message translates to:
  /// **'记录类型、单位与目标'**
  String get habitRecordSection;

  /// No description provided for @habitRecordTypeLabel.
  ///
  /// In zh, this message translates to:
  /// **'记录类型'**
  String get habitRecordTypeLabel;

  /// No description provided for @habitRecordTypeLocked.
  ///
  /// In zh, this message translates to:
  /// **'创建后不可修改'**
  String get habitRecordTypeLocked;

  /// No description provided for @habitRecordBoolean.
  ///
  /// In zh, this message translates to:
  /// **'完成型'**
  String get habitRecordBoolean;

  /// No description provided for @habitRecordCount.
  ///
  /// In zh, this message translates to:
  /// **'计次型'**
  String get habitRecordCount;

  /// No description provided for @habitRecordNumber.
  ///
  /// In zh, this message translates to:
  /// **'数值型'**
  String get habitRecordNumber;

  /// No description provided for @habitRecordDuration.
  ///
  /// In zh, this message translates to:
  /// **'时长型'**
  String get habitRecordDuration;

  /// No description provided for @habitUnitLabel.
  ///
  /// In zh, this message translates to:
  /// **'单位'**
  String get habitUnitLabel;

  /// No description provided for @habitDefaultUnitBoolean.
  ///
  /// In zh, this message translates to:
  /// **'次'**
  String get habitDefaultUnitBoolean;

  /// No description provided for @habitDefaultUnitCount.
  ///
  /// In zh, this message translates to:
  /// **'次'**
  String get habitDefaultUnitCount;

  /// No description provided for @habitDefaultUnitNumber.
  ///
  /// In zh, this message translates to:
  /// **'单位'**
  String get habitDefaultUnitNumber;

  /// No description provided for @habitDefaultUnitDuration.
  ///
  /// In zh, this message translates to:
  /// **'分钟'**
  String get habitDefaultUnitDuration;

  /// No description provided for @habitTargetLabel.
  ///
  /// In zh, this message translates to:
  /// **'每日目标'**
  String get habitTargetLabel;

  /// No description provided for @habitScheduleSection.
  ///
  /// In zh, this message translates to:
  /// **'周期'**
  String get habitScheduleSection;

  /// No description provided for @habitScheduleWeekdays.
  ///
  /// In zh, this message translates to:
  /// **'固定星期'**
  String get habitScheduleWeekdays;

  /// No description provided for @habitScheduleWeekdaysSummary.
  ///
  /// In zh, this message translates to:
  /// **'固定星期：{weekdays}'**
  String habitScheduleWeekdaysSummary(String weekdays);

  /// No description provided for @habitScheduleWeeklyQuota.
  ///
  /// In zh, this message translates to:
  /// **'每周目标'**
  String get habitScheduleWeeklyQuota;

  /// No description provided for @habitScheduleWeeklyQuotaSummary.
  ///
  /// In zh, this message translates to:
  /// **'每周完成 {days} 天'**
  String habitScheduleWeeklyQuotaSummary(int days);

  /// No description provided for @habitWeeklyTargetDays.
  ///
  /// In zh, this message translates to:
  /// **'每周完成天数'**
  String get habitWeeklyTargetDays;

  /// No description provided for @habitWeekMonday.
  ///
  /// In zh, this message translates to:
  /// **'周一'**
  String get habitWeekMonday;

  /// No description provided for @habitWeekTuesday.
  ///
  /// In zh, this message translates to:
  /// **'周二'**
  String get habitWeekTuesday;

  /// No description provided for @habitWeekWednesday.
  ///
  /// In zh, this message translates to:
  /// **'周三'**
  String get habitWeekWednesday;

  /// No description provided for @habitWeekThursday.
  ///
  /// In zh, this message translates to:
  /// **'周四'**
  String get habitWeekThursday;

  /// No description provided for @habitWeekFriday.
  ///
  /// In zh, this message translates to:
  /// **'周五'**
  String get habitWeekFriday;

  /// No description provided for @habitWeekSaturday.
  ///
  /// In zh, this message translates to:
  /// **'周六'**
  String get habitWeekSaturday;

  /// No description provided for @habitWeekSunday.
  ///
  /// In zh, this message translates to:
  /// **'周日'**
  String get habitWeekSunday;

  /// No description provided for @habitWeekdaySeparator.
  ///
  /// In zh, this message translates to:
  /// **'、'**
  String get habitWeekdaySeparator;

  /// No description provided for @habitWidgetStepSection.
  ///
  /// In zh, this message translates to:
  /// **'快捷步长'**
  String get habitWidgetStepSection;

  /// No description provided for @habitWidgetStepLabel.
  ///
  /// In zh, this message translates to:
  /// **'小组件快捷步长'**
  String get habitWidgetStepLabel;

  /// No description provided for @habitStartsOnSection.
  ///
  /// In zh, this message translates to:
  /// **'首次生效日期'**
  String get habitStartsOnSection;

  /// No description provided for @habitStartsOnLabel.
  ///
  /// In zh, this message translates to:
  /// **'生效日期'**
  String get habitStartsOnLabel;

  /// No description provided for @habitEffectiveDateHint.
  ///
  /// In zh, this message translates to:
  /// **'本次周期修改将于 {date} 生效'**
  String habitEffectiveDateHint(String date);

  /// No description provided for @habitEffectiveThisMonday.
  ///
  /// In zh, this message translates to:
  /// **'本周一（{date}）生效'**
  String habitEffectiveThisMonday(String date);

  /// No description provided for @habitEffectiveNextMonday.
  ///
  /// In zh, this message translates to:
  /// **'下周一（{date}）生效'**
  String habitEffectiveNextMonday(String date);

  /// No description provided for @habitFormInvalidSummary.
  ///
  /// In zh, this message translates to:
  /// **'请检查输入内容'**
  String get habitFormInvalidSummary;

  /// No description provided for @habitFormWriteInvalidMessage.
  ///
  /// In zh, this message translates to:
  /// **'表单内容有误，请检查后重试'**
  String get habitFormWriteInvalidMessage;

  /// No description provided for @habitManagementUnexpectedMessage.
  ///
  /// In zh, this message translates to:
  /// **'操作未完成，请重试'**
  String get habitManagementUnexpectedMessage;

  /// No description provided for @habitNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入习惯名称'**
  String get habitNameRequired;

  /// No description provided for @habitNameTooLong.
  ///
  /// In zh, this message translates to:
  /// **'名称最多 60 个字'**
  String get habitNameTooLong;

  /// No description provided for @habitUnitRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入单位'**
  String get habitUnitRequired;

  /// No description provided for @habitTargetPositive.
  ///
  /// In zh, this message translates to:
  /// **'目标必须大于 0'**
  String get habitTargetPositive;

  /// No description provided for @habitStepPositive.
  ///
  /// In zh, this message translates to:
  /// **'快捷步长必须大于 0'**
  String get habitStepPositive;

  /// No description provided for @habitWeekdayRequired.
  ///
  /// In zh, this message translates to:
  /// **'请至少选择一天'**
  String get habitWeekdayRequired;

  /// No description provided for @habitWeeklyTargetRange.
  ///
  /// In zh, this message translates to:
  /// **'每周完成天数须为 1 至 7 天'**
  String get habitWeeklyTargetRange;

  /// No description provided for @habitNumberInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效数值'**
  String get habitNumberInvalid;

  /// No description provided for @habitDateLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在计算日期…'**
  String get habitDateLoading;

  /// No description provided for @habitReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取习惯，请稍后重试'**
  String get habitReadFailed;

  /// No description provided for @habitNotFound.
  ///
  /// In zh, this message translates to:
  /// **'没有找到这个习惯'**
  String get habitNotFound;

  /// No description provided for @backAction.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get backAction;

  /// No description provided for @habitSaveAction.
  ///
  /// In zh, this message translates to:
  /// **'保存习惯'**
  String get habitSaveAction;

  /// No description provided for @habitSavingAction.
  ///
  /// In zh, this message translates to:
  /// **'正在保存…'**
  String get habitSavingAction;

  /// 直达创建页暂不创建时返回今天的操作标签
  ///
  /// In zh, this message translates to:
  /// **'稍后创建，返回今天'**
  String get habitSkipCreateAction;

  /// No description provided for @habitColorBlue.
  ///
  /// In zh, this message translates to:
  /// **'蓝色'**
  String get habitColorBlue;

  /// No description provided for @habitColorGreen.
  ///
  /// In zh, this message translates to:
  /// **'绿色'**
  String get habitColorGreen;

  /// No description provided for @habitColorOrange.
  ///
  /// In zh, this message translates to:
  /// **'橙色'**
  String get habitColorOrange;

  /// No description provided for @habitColorPurple.
  ///
  /// In zh, this message translates to:
  /// **'紫色'**
  String get habitColorPurple;

  /// No description provided for @habitsTitle.
  ///
  /// In zh, this message translates to:
  /// **'全部习惯'**
  String get habitsTitle;

  /// No description provided for @habitsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有习惯，从创建第一个习惯开始吧'**
  String get habitsEmpty;

  /// No description provided for @habitDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'习惯详情'**
  String get habitDetailTitle;

  /// No description provided for @habitStatusActive.
  ///
  /// In zh, this message translates to:
  /// **'进行中'**
  String get habitStatusActive;

  /// No description provided for @habitStatusPaused.
  ///
  /// In zh, this message translates to:
  /// **'已暂停'**
  String get habitStatusPaused;

  /// No description provided for @habitStatusArchived.
  ///
  /// In zh, this message translates to:
  /// **'已归档'**
  String get habitStatusArchived;

  /// No description provided for @habitDetailType.
  ///
  /// In zh, this message translates to:
  /// **'类型'**
  String get habitDetailType;

  /// No description provided for @habitDetailTarget.
  ///
  /// In zh, this message translates to:
  /// **'目标'**
  String get habitDetailTarget;

  /// No description provided for @habitDetailUnit.
  ///
  /// In zh, this message translates to:
  /// **'单位'**
  String get habitDetailUnit;

  /// No description provided for @habitDetailSchedule.
  ///
  /// In zh, this message translates to:
  /// **'周期'**
  String get habitDetailSchedule;

  /// No description provided for @habitDetailEffectiveDate.
  ///
  /// In zh, this message translates to:
  /// **'生效日'**
  String get habitDetailEffectiveDate;

  /// No description provided for @habitDetailStatus.
  ///
  /// In zh, this message translates to:
  /// **'状态'**
  String get habitDetailStatus;

  /// No description provided for @pauseHabitAction.
  ///
  /// In zh, this message translates to:
  /// **'暂停习惯'**
  String get pauseHabitAction;

  /// No description provided for @resumeHabitAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复习惯'**
  String get resumeHabitAction;

  /// No description provided for @archiveHabitAction.
  ///
  /// In zh, this message translates to:
  /// **'归档习惯'**
  String get archiveHabitAction;

  /// No description provided for @restoreHabitAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复习惯'**
  String get restoreHabitAction;

  /// No description provided for @habitOperationConfirmMessage.
  ///
  /// In zh, this message translates to:
  /// **'确定执行这个操作吗？'**
  String get habitOperationConfirmMessage;

  /// No description provided for @deleteHabitPermanentlyAction.
  ///
  /// In zh, this message translates to:
  /// **'永久删除'**
  String get deleteHabitPermanentlyAction;

  /// No description provided for @deleteHabitPermanentlyTitle.
  ///
  /// In zh, this message translates to:
  /// **'永久删除习惯？'**
  String get deleteHabitPermanentlyTitle;

  /// No description provided for @deleteHabitPermanentlyMessage.
  ///
  /// In zh, this message translates to:
  /// **'该习惯的历史记录也会被删除，且无法恢复。'**
  String get deleteHabitPermanentlyMessage;

  /// No description provided for @habitOperationFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作未完成，请重试'**
  String get habitOperationFailed;

  /// No description provided for @habitOperationBusy.
  ///
  /// In zh, this message translates to:
  /// **'已有操作正在处理中，请稍后再试'**
  String get habitOperationBusy;

  /// No description provided for @retryAction.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retryAction;

  /// No description provided for @backToHabitsAction.
  ///
  /// In zh, this message translates to:
  /// **'返回全部习惯'**
  String get backToHabitsAction;

  /// No description provided for @historicalRecordTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑历史记录'**
  String get historicalRecordTitle;

  /// No description provided for @historicalRecordLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取历史记录'**
  String get historicalRecordLoading;

  /// No description provided for @historicalRecordDate.
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get historicalRecordDate;

  /// No description provided for @historicalRecordValueLabel.
  ///
  /// In zh, this message translates to:
  /// **'记录值'**
  String get historicalRecordValueLabel;

  /// No description provided for @historicalRecordOriginalValue.
  ///
  /// In zh, this message translates to:
  /// **'原值：{value} {unit}'**
  String historicalRecordOriginalValue(String value, String unit);

  /// No description provided for @historicalRecordInvalidValue.
  ///
  /// In zh, this message translates to:
  /// **'请输入大于或等于 0 的有效数值'**
  String get historicalRecordInvalidValue;

  /// No description provided for @historicalRecordSaving.
  ///
  /// In zh, this message translates to:
  /// **'正在保存…'**
  String get historicalRecordSaving;

  /// No description provided for @historicalRecordWriteFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法保存这一天的记录，请重试'**
  String get historicalRecordWriteFailed;

  /// No description provided for @historicalRecordDeleteAction.
  ///
  /// In zh, this message translates to:
  /// **'删除记录'**
  String get historicalRecordDeleteAction;

  /// No description provided for @historicalRecordDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除这一天的记录？'**
  String get historicalRecordDeleteTitle;

  /// No description provided for @historicalRecordDeleteMessage.
  ///
  /// In zh, this message translates to:
  /// **'删除后，这一天将恢复为未记录状态。'**
  String get historicalRecordDeleteMessage;

  /// No description provided for @historicalRecordDeleteConfirm.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get historicalRecordDeleteConfirm;

  /// No description provided for @historicalRecordReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取这一天的记录，请重试'**
  String get historicalRecordReadFailed;

  /// No description provided for @historicalRecordInvalidDate.
  ///
  /// In zh, this message translates to:
  /// **'日期无效'**
  String get historicalRecordInvalidDate;

  /// No description provided for @habitNotStartedYet.
  ///
  /// In zh, this message translates to:
  /// **'这个习惯尚未生效，暂时没有可编辑的日期'**
  String get habitNotStartedYet;

  /// 通知目标不存在、已归档或版本不受支持时的安全提示
  ///
  /// In zh, this message translates to:
  /// **'无法打开这条提醒，已返回今天。'**
  String get notificationLaunchUnavailableMessage;

  /// No description provided for @reminderFormTitle.
  ///
  /// In zh, this message translates to:
  /// **'提醒'**
  String get reminderFormTitle;

  /// No description provided for @reminderEnabledLabel.
  ///
  /// In zh, this message translates to:
  /// **'已开启'**
  String get reminderEnabledLabel;

  /// No description provided for @reminderDisabledLabel.
  ///
  /// In zh, this message translates to:
  /// **'未开启'**
  String get reminderDisabledLabel;

  /// No description provided for @reminderAddTimeAction.
  ///
  /// In zh, this message translates to:
  /// **'添加普通提醒时间'**
  String get reminderAddTimeAction;

  /// No description provided for @reminderTimeLimitHint.
  ///
  /// In zh, this message translates to:
  /// **'最多添加 3 个普通提醒时间'**
  String get reminderTimeLimitHint;

  /// No description provided for @reminderFollowUpStartHint.
  ///
  /// In zh, this message translates to:
  /// **'从最后一次普通提醒后开始'**
  String get reminderFollowUpStartHint;

  /// No description provided for @reminderFollowUpCountLabel.
  ///
  /// In zh, this message translates to:
  /// **'追提醒次数'**
  String get reminderFollowUpCountLabel;

  /// No description provided for @reminderFollowUpCountValue.
  ///
  /// In zh, this message translates to:
  /// **'{count} 次'**
  String reminderFollowUpCountValue(int count);

  /// No description provided for @reminderFollowUpIntervalLabel.
  ///
  /// In zh, this message translates to:
  /// **'追提醒间隔'**
  String get reminderFollowUpIntervalLabel;

  /// No description provided for @reminderMinuteValue.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分钟'**
  String reminderMinuteValue(int minutes);

  /// No description provided for @reminderTimePickerHelp.
  ///
  /// In zh, this message translates to:
  /// **'选择提醒时间'**
  String get reminderTimePickerHelp;

  /// No description provided for @reminderDeleteTimeTooltip.
  ///
  /// In zh, this message translates to:
  /// **'删除 {time}'**
  String reminderDeleteTimeTooltip(String time);

  /// No description provided for @reminderClosedAnnouncement.
  ///
  /// In zh, this message translates to:
  /// **'已关闭提醒'**
  String get reminderClosedAnnouncement;

  /// No description provided for @reminderDuplicateTimeMessage.
  ///
  /// In zh, this message translates to:
  /// **'这个时间已经添加'**
  String get reminderDuplicateTimeMessage;

  /// No description provided for @reminderInvalidTimeMessage.
  ///
  /// In zh, this message translates to:
  /// **'提醒时间无效，请重试'**
  String get reminderInvalidTimeMessage;

  /// No description provided for @habitDetailReminder.
  ///
  /// In zh, this message translates to:
  /// **'提醒'**
  String get habitDetailReminder;

  /// No description provided for @habitReminderDisabledSummary.
  ///
  /// In zh, this message translates to:
  /// **'提醒未开启'**
  String get habitReminderDisabledSummary;

  /// No description provided for @habitReminderEnabledSummary.
  ///
  /// In zh, this message translates to:
  /// **'{times} · 追提醒 {count} 次，每 {minutes} 分钟'**
  String habitReminderEnabledSummary(String times, int count, int minutes);

  /// No description provided for @reminderSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'提醒设置'**
  String get reminderSettingsTitle;

  /// No description provided for @reminderSettingsEntry.
  ///
  /// In zh, this message translates to:
  /// **'提醒与通知'**
  String get reminderSettingsEntry;

  /// No description provided for @reminderDiagnosticsTitle.
  ///
  /// In zh, this message translates to:
  /// **'提醒诊断'**
  String get reminderDiagnosticsTitle;

  /// No description provided for @reminderPermissionAllowed.
  ///
  /// In zh, this message translates to:
  /// **'通知权限：已允许'**
  String get reminderPermissionAllowed;

  /// No description provided for @reminderPermissionDenied.
  ///
  /// In zh, this message translates to:
  /// **'通知权限：未允许'**
  String get reminderPermissionDenied;

  /// No description provided for @reminderPermissionPermanentlyDenied.
  ///
  /// In zh, this message translates to:
  /// **'通知权限：已永久拒绝'**
  String get reminderPermissionPermanentlyDenied;

  /// No description provided for @reminderAppNotificationsEnabled.
  ///
  /// In zh, this message translates to:
  /// **'应用通知：已开启'**
  String get reminderAppNotificationsEnabled;

  /// No description provided for @reminderAppNotificationsDisabled.
  ///
  /// In zh, this message translates to:
  /// **'应用通知：已关闭'**
  String get reminderAppNotificationsDisabled;

  /// No description provided for @reminderChannelEnabled.
  ///
  /// In zh, this message translates to:
  /// **'提醒渠道：已开启'**
  String get reminderChannelEnabled;

  /// No description provided for @reminderChannelDisabled.
  ///
  /// In zh, this message translates to:
  /// **'提醒渠道：已关闭'**
  String get reminderChannelDisabled;

  /// No description provided for @reminderExactAvailable.
  ///
  /// In zh, this message translates to:
  /// **'精确提醒：可用'**
  String get reminderExactAvailable;

  /// No description provided for @reminderExactUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'精确提醒：不可用'**
  String get reminderExactUnavailable;

  /// No description provided for @reminderCapacitySummary.
  ///
  /// In zh, this message translates to:
  /// **'已启用提醒 {enabled} / 容量 {capacity}'**
  String reminderCapacitySummary(int enabled, int capacity);

  /// No description provided for @reminderPrecisionSection.
  ///
  /// In zh, this message translates to:
  /// **'提醒精度'**
  String get reminderPrecisionSection;

  /// No description provided for @reminderPrecisionOrdinary.
  ///
  /// In zh, this message translates to:
  /// **'普通模式'**
  String get reminderPrecisionOrdinary;

  /// No description provided for @reminderPrecisionExactPreferred.
  ///
  /// In zh, this message translates to:
  /// **'尽量准点'**
  String get reminderPrecisionExactPreferred;

  /// No description provided for @reminderRequestPermission.
  ///
  /// In zh, this message translates to:
  /// **'请求通知权限'**
  String get reminderRequestPermission;

  /// No description provided for @reminderOpenAppSettings.
  ///
  /// In zh, this message translates to:
  /// **'打开通知设置'**
  String get reminderOpenAppSettings;

  /// No description provided for @reminderOpenChannelSettings.
  ///
  /// In zh, this message translates to:
  /// **'提醒渠道设置'**
  String get reminderOpenChannelSettings;

  /// No description provided for @reminderOpenExactSettings.
  ///
  /// In zh, this message translates to:
  /// **'精确提醒设置'**
  String get reminderOpenExactSettings;

  /// No description provided for @reminderOpenBatterySettings.
  ///
  /// In zh, this message translates to:
  /// **'电池与后台设置'**
  String get reminderOpenBatterySettings;

  /// No description provided for @reminderXiaomiGuidance.
  ///
  /// In zh, this message translates to:
  /// **'小米手机可能限制后台提醒。若提醒延迟，请允许自启动，并将省电策略设为无限制。'**
  String get reminderXiaomiGuidance;

  /// No description provided for @reminderSendTestNotification.
  ///
  /// In zh, this message translates to:
  /// **'发送测试提醒（10 秒）'**
  String get reminderSendTestNotification;

  /// No description provided for @reminderTestScheduled.
  ///
  /// In zh, this message translates to:
  /// **'测试提醒已安排，将在约 10 秒后出现'**
  String get reminderTestScheduled;

  /// No description provided for @reminderTestPermissionBlocked.
  ///
  /// In zh, this message translates to:
  /// **'测试提醒未安排：请先允许通知权限'**
  String get reminderTestPermissionBlocked;

  /// No description provided for @reminderTestAppBlocked.
  ///
  /// In zh, this message translates to:
  /// **'测试提醒未安排：应用通知已关闭'**
  String get reminderTestAppBlocked;

  /// No description provided for @reminderTestChannelBlocked.
  ///
  /// In zh, this message translates to:
  /// **'测试提醒未安排：提醒渠道已关闭'**
  String get reminderTestChannelBlocked;

  /// No description provided for @reminderTestPlatformFailure.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法安排测试提醒，请重试'**
  String get reminderTestPlatformFailure;

  /// No description provided for @reminderSettingsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取提醒设置，请重试'**
  String get reminderSettingsReadFailed;

  /// No description provided for @reminderSettingsActionFailed.
  ///
  /// In zh, this message translates to:
  /// **'系统操作未完成，请重试'**
  String get reminderSettingsActionFailed;

  /// No description provided for @reminderSettingsCoordinationDeferred.
  ///
  /// In zh, this message translates to:
  /// **'设置已保存，提醒将在后台继续同步'**
  String get reminderSettingsCoordinationDeferred;

  /// No description provided for @reminderDiagnosticsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取提醒诊断，请重试'**
  String get reminderDiagnosticsReadFailed;

  /// No description provided for @reminderDiagnosticsNoData.
  ///
  /// In zh, this message translates to:
  /// **'暂无运行数据'**
  String get reminderDiagnosticsNoData;

  /// No description provided for @reminderRequestedGeneration.
  ///
  /// In zh, this message translates to:
  /// **'请求代际：{generation}'**
  String reminderRequestedGeneration(int generation);

  /// No description provided for @reminderCompletedGeneration.
  ///
  /// In zh, this message translates to:
  /// **'完成代际：{generation}'**
  String reminderCompletedGeneration(int generation);

  /// No description provided for @reminderScheduledCount.
  ///
  /// In zh, this message translates to:
  /// **'已调度：{count}'**
  String reminderScheduledCount(int count);

  /// No description provided for @reminderRetryCount.
  ///
  /// In zh, this message translates to:
  /// **'待重试：{count}'**
  String reminderRetryCount(int count);

  /// No description provided for @reminderCapacityWaitingCount.
  ///
  /// In zh, this message translates to:
  /// **'容量等待：{count}'**
  String reminderCapacityWaitingCount(int count);

  /// No description provided for @reminderLastResultIdle.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：暂无'**
  String get reminderLastResultIdle;

  /// No description provided for @reminderLastResultSuccess.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：成功'**
  String get reminderLastResultSuccess;

  /// No description provided for @reminderLastResultPartial.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：部分完成'**
  String get reminderLastResultPartial;

  /// No description provided for @reminderLastResultFailure.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：失败'**
  String get reminderLastResultFailure;

  /// No description provided for @reminderLastErrorNone.
  ///
  /// In zh, this message translates to:
  /// **'最近错误：无'**
  String get reminderLastErrorNone;

  /// No description provided for @reminderLastErrorRetry.
  ///
  /// In zh, this message translates to:
  /// **'最近错误：等待重试'**
  String get reminderLastErrorRetry;

  /// No description provided for @reminderLastErrorPermission.
  ///
  /// In zh, this message translates to:
  /// **'最近错误：通知权限受限'**
  String get reminderLastErrorPermission;

  /// No description provided for @reminderLastErrorChannel.
  ///
  /// In zh, this message translates to:
  /// **'最近错误：提醒渠道受限'**
  String get reminderLastErrorChannel;

  /// No description provided for @reminderLastErrorPayload.
  ///
  /// In zh, this message translates to:
  /// **'最近错误：提醒数据无效'**
  String get reminderLastErrorPayload;

  /// No description provided for @reminderLastErrorCapacity.
  ///
  /// In zh, this message translates to:
  /// **'最近错误：容量不足'**
  String get reminderLastErrorCapacity;

  /// No description provided for @reminderLastRecoveryNone.
  ///
  /// In zh, this message translates to:
  /// **'最近系统恢复：无'**
  String get reminderLastRecoveryNone;

  /// No description provided for @reminderLastRecoveryBoot.
  ///
  /// In zh, this message translates to:
  /// **'最近系统恢复：设备启动'**
  String get reminderLastRecoveryBoot;

  /// No description provided for @reminderLastRecoveryTime.
  ///
  /// In zh, this message translates to:
  /// **'最近系统恢复：系统时间变化'**
  String get reminderLastRecoveryTime;

  /// No description provided for @reminderLastRecoveryTimezone.
  ///
  /// In zh, this message translates to:
  /// **'最近系统恢复：时区变化'**
  String get reminderLastRecoveryTimezone;

  /// No description provided for @reminderLastRecoveryExact.
  ///
  /// In zh, this message translates to:
  /// **'最近系统恢复：精确提醒权限变化'**
  String get reminderLastRecoveryExact;

  /// No description provided for @reminderLastReconciledAt.
  ///
  /// In zh, this message translates to:
  /// **'最近协调时间：{time}'**
  String reminderLastReconciledAt(String time);

  /// No description provided for @reminderLastRecoveryAt.
  ///
  /// In zh, this message translates to:
  /// **'最近恢复时间：{time}'**
  String reminderLastRecoveryAt(String time);

  /// No description provided for @widgetDiagnosticsSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'小组件健康'**
  String get widgetDiagnosticsSectionTitle;

  /// No description provided for @widgetDiagnosticsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取小组件诊断，请重试'**
  String get widgetDiagnosticsReadFailed;

  /// No description provided for @widgetDiagnosticsRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试小组件诊断'**
  String get widgetDiagnosticsRetry;

  /// No description provided for @widgetConfiguredCount.
  ///
  /// In zh, this message translates to:
  /// **'已配置：{count}'**
  String widgetConfiguredCount(int count);

  /// No description provided for @widgetLiveTodayCount.
  ///
  /// In zh, this message translates to:
  /// **'Today 在线：{count}'**
  String widgetLiveTodayCount(int count);

  /// No description provided for @widgetLiveSingleCount.
  ///
  /// In zh, this message translates to:
  /// **'单习惯在线：{count}'**
  String widgetLiveSingleCount(int count);

  /// No description provided for @widgetStaleBindingCount.
  ///
  /// In zh, this message translates to:
  /// **'陈旧绑定：{count}'**
  String widgetStaleBindingCount(int count);

  /// No description provided for @widgetLastResultSuccess.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：成功'**
  String get widgetLastResultSuccess;

  /// No description provided for @widgetLastResultBusy.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：数据库繁忙'**
  String get widgetLastResultBusy;

  /// No description provided for @widgetLastResultDatabaseMissing.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：数据库不可用'**
  String get widgetLastResultDatabaseMissing;

  /// No description provided for @widgetLastResultUpgradeRequired.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：需要升级应用'**
  String get widgetLastResultUpgradeRequired;

  /// No description provided for @widgetLastResultError.
  ///
  /// In zh, this message translates to:
  /// **'最近结果：失败'**
  String get widgetLastResultError;

  /// No description provided for @widgetLastUpdatedAt.
  ///
  /// In zh, this message translates to:
  /// **'最近刷新：{time}'**
  String widgetLastUpdatedAt(String time);

  /// No description provided for @anniversaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'纪念日'**
  String get anniversaryTitle;

  /// No description provided for @anniversaryCreateTitle.
  ///
  /// In zh, this message translates to:
  /// **'创建纪念日'**
  String get anniversaryCreateTitle;

  /// No description provided for @anniversaryEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑纪念日'**
  String get anniversaryEditTitle;

  /// No description provided for @anniversaryActiveSection.
  ///
  /// In zh, this message translates to:
  /// **'进行中'**
  String get anniversaryActiveSection;

  /// No description provided for @anniversaryArchivedSection.
  ///
  /// In zh, this message translates to:
  /// **'已归档'**
  String get anniversaryArchivedSection;

  /// No description provided for @anniversaryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有纪念日'**
  String get anniversaryEmpty;

  /// No description provided for @anniversaryReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取纪念日，请重试'**
  String get anniversaryReadFailed;

  /// No description provided for @anniversaryNotFound.
  ///
  /// In zh, this message translates to:
  /// **'未找到这个纪念日'**
  String get anniversaryNotFound;

  /// No description provided for @anniversaryOperationFailed.
  ///
  /// In zh, this message translates to:
  /// **'纪念日操作失败，请重试'**
  String get anniversaryOperationFailed;

  /// No description provided for @anniversaryOperationBusy.
  ///
  /// In zh, this message translates to:
  /// **'正在处理上一个操作'**
  String get anniversaryOperationBusy;

  /// No description provided for @anniversaryNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'纪念日名称'**
  String get anniversaryNameLabel;

  /// No description provided for @anniversaryNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入名称'**
  String get anniversaryNameRequired;

  /// No description provided for @anniversaryCalendarLabel.
  ///
  /// In zh, this message translates to:
  /// **'日历类型'**
  String get anniversaryCalendarLabel;

  /// No description provided for @anniversaryGregorian.
  ///
  /// In zh, this message translates to:
  /// **'公历'**
  String get anniversaryGregorian;

  /// No description provided for @anniversaryLunar.
  ///
  /// In zh, this message translates to:
  /// **'农历'**
  String get anniversaryLunar;

  /// No description provided for @anniversaryRecurrenceLabel.
  ///
  /// In zh, this message translates to:
  /// **'重复方式'**
  String get anniversaryRecurrenceLabel;

  /// No description provided for @anniversaryOnce.
  ///
  /// In zh, this message translates to:
  /// **'单次'**
  String get anniversaryOnce;

  /// No description provided for @anniversaryYearly.
  ///
  /// In zh, this message translates to:
  /// **'每年'**
  String get anniversaryYearly;

  /// No description provided for @anniversaryYearLabel.
  ///
  /// In zh, this message translates to:
  /// **'年份'**
  String get anniversaryYearLabel;

  /// No description provided for @anniversaryMonthLabel.
  ///
  /// In zh, this message translates to:
  /// **'月份'**
  String get anniversaryMonthLabel;

  /// No description provided for @anniversaryDayLabel.
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get anniversaryDayLabel;

  /// No description provided for @anniversaryChooseDate.
  ///
  /// In zh, this message translates to:
  /// **'选择日期'**
  String get anniversaryChooseDate;

  /// No description provided for @anniversaryNoYear.
  ///
  /// In zh, this message translates to:
  /// **'不指定年份'**
  String get anniversaryNoYear;

  /// No description provided for @anniversaryYearRequired.
  ///
  /// In zh, this message translates to:
  /// **'请选择年份'**
  String get anniversaryYearRequired;

  /// No description provided for @anniversaryDateInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请选择有效日期'**
  String get anniversaryDateInvalid;

  /// No description provided for @anniversaryLeapMonth.
  ///
  /// In zh, this message translates to:
  /// **'闰月'**
  String get anniversaryLeapMonth;

  /// No description provided for @anniversaryColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'颜色标识'**
  String get anniversaryColorLabel;

  /// No description provided for @anniversaryColorRose.
  ///
  /// In zh, this message translates to:
  /// **'玫瑰'**
  String get anniversaryColorRose;

  /// No description provided for @anniversaryArchivedRemindersInactive.
  ///
  /// In zh, this message translates to:
  /// **'已归档，提醒不再生效'**
  String get anniversaryArchivedRemindersInactive;

  /// No description provided for @anniversaryReminderDisabled.
  ///
  /// In zh, this message translates to:
  /// **'未启用'**
  String get anniversaryReminderDisabled;

  /// No description provided for @anniversaryRemindersLabel.
  ///
  /// In zh, this message translates to:
  /// **'提醒'**
  String get anniversaryRemindersLabel;

  /// No description provided for @anniversaryAddReminder.
  ///
  /// In zh, this message translates to:
  /// **'添加提醒'**
  String get anniversaryAddReminder;

  /// No description provided for @anniversaryArchiveAction.
  ///
  /// In zh, this message translates to:
  /// **'归档'**
  String get anniversaryArchiveAction;

  /// No description provided for @anniversaryRestoreAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get anniversaryRestoreAction;

  /// No description provided for @anniversaryDeleteAction.
  ///
  /// In zh, this message translates to:
  /// **'永久删除'**
  String get anniversaryDeleteAction;

  /// No description provided for @anniversaryDeleteConfirmation.
  ///
  /// In zh, this message translates to:
  /// **'永久删除后无法恢复，是否继续？'**
  String get anniversaryDeleteConfirmation;

  /// No description provided for @anniversaryEditAction.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get anniversaryEditAction;

  /// No description provided for @anniversaryToday.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get anniversaryToday;

  /// No description provided for @anniversaryUpcomingDays.
  ///
  /// In zh, this message translates to:
  /// **'还有 {days} 天'**
  String anniversaryUpcomingDays(int days);

  /// No description provided for @anniversaryElapsedDays.
  ///
  /// In zh, this message translates to:
  /// **'已经过 {days} 天'**
  String anniversaryElapsedDays(int days);

  /// No description provided for @anniversaryUnsupportedLunar.
  ///
  /// In zh, this message translates to:
  /// **'不支持该农历年份'**
  String get anniversaryUnsupportedLunar;

  /// No description provided for @anniversaryNextDate.
  ///
  /// In zh, this message translates to:
  /// **'下次：{date}'**
  String anniversaryNextDate(String date);

  /// No description provided for @anniversaryPreviousDate.
  ///
  /// In zh, this message translates to:
  /// **'上次：{date}'**
  String anniversaryPreviousDate(String date);

  /// No description provided for @anniversaryReminderSummary.
  ///
  /// In zh, this message translates to:
  /// **'提前 {days} 天 · {time}'**
  String anniversaryReminderSummary(int days, String time);

  /// No description provided for @anniversaryNoReminders.
  ///
  /// In zh, this message translates to:
  /// **'未设置提醒'**
  String get anniversaryNoReminders;

  /// No description provided for @anniversaryRuleGregorianYearly.
  ///
  /// In zh, this message translates to:
  /// **'公历 · 每年'**
  String get anniversaryRuleGregorianYearly;

  /// No description provided for @anniversaryRuleGregorianOnce.
  ///
  /// In zh, this message translates to:
  /// **'公历 · 单次'**
  String get anniversaryRuleGregorianOnce;

  /// No description provided for @anniversaryRuleLunarYearly.
  ///
  /// In zh, this message translates to:
  /// **'农历 · 每年'**
  String get anniversaryRuleLunarYearly;

  /// No description provided for @anniversaryRuleLunarOnce.
  ///
  /// In zh, this message translates to:
  /// **'农历 · 单次'**
  String get anniversaryRuleLunarOnce;

  /// No description provided for @todayAnniversariesTitle.
  ///
  /// In zh, this message translates to:
  /// **'最近纪念日'**
  String get todayAnniversariesTitle;

  /// No description provided for @todayAddAnniversary.
  ///
  /// In zh, this message translates to:
  /// **'添加纪念日'**
  String get todayAddAnniversary;

  /// No description provided for @todayOpenAnniversaries.
  ///
  /// In zh, this message translates to:
  /// **'全部纪念日'**
  String get todayOpenAnniversaries;

  /// No description provided for @calendarPreviousMonth.
  ///
  /// In zh, this message translates to:
  /// **'上个月'**
  String get calendarPreviousMonth;

  /// No description provided for @calendarNextMonth.
  ///
  /// In zh, this message translates to:
  /// **'下个月'**
  String get calendarNextMonth;

  /// No description provided for @calendarMonthTitle.
  ///
  /// In zh, this message translates to:
  /// **'{year} 年 {month} 月'**
  String calendarMonthTitle(int year, int month);

  /// No description provided for @calendarOutsideMonth.
  ///
  /// In zh, this message translates to:
  /// **'非当月'**
  String get calendarOutsideMonth;

  /// No description provided for @calendarSelectDate.
  ///
  /// In zh, this message translates to:
  /// **'选择日期查看明细'**
  String get calendarSelectDate;

  /// No description provided for @calendarReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取月历，请重试'**
  String get calendarReadFailed;

  /// No description provided for @calendarNoHabitData.
  ///
  /// In zh, this message translates to:
  /// **'当日没有习惯数据'**
  String get calendarNoHabitData;

  /// No description provided for @calendarNoDailyGoal.
  ///
  /// In zh, this message translates to:
  /// **'无每日必做目标'**
  String get calendarNoDailyGoal;

  /// No description provided for @calendarCompletedRecords.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条记录已达标'**
  String calendarCompletedRecords(int count);

  /// No description provided for @calendarWeekProgress.
  ///
  /// In zh, this message translates to:
  /// **'本周 {completed}/{target} 天'**
  String calendarWeekProgress(int completed, int target);

  /// No description provided for @calendarBackfill.
  ///
  /// In zh, this message translates to:
  /// **'补录'**
  String get calendarBackfill;

  /// No description provided for @calendarFuture.
  ///
  /// In zh, this message translates to:
  /// **'未来日期'**
  String get calendarFuture;

  /// No description provided for @calendarDailyGoalComplete.
  ///
  /// In zh, this message translates to:
  /// **'每日必做目标已完成'**
  String get calendarDailyGoalComplete;

  /// No description provided for @calendarDailyGoalPartial.
  ///
  /// In zh, this message translates to:
  /// **'每日必做目标部分完成'**
  String get calendarDailyGoalPartial;

  /// No description provided for @calendarDailyGoalMissed.
  ///
  /// In zh, this message translates to:
  /// **'每日必做目标未完成'**
  String get calendarDailyGoalMissed;

  /// No description provided for @calendarHabitComplete.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get calendarHabitComplete;

  /// No description provided for @calendarHabitIncomplete.
  ///
  /// In zh, this message translates to:
  /// **'未完成'**
  String get calendarHabitIncomplete;

  /// No description provided for @calendarHabitPaused.
  ///
  /// In zh, this message translates to:
  /// **'已暂停'**
  String get calendarHabitPaused;

  /// No description provided for @calendarHabitOffSchedule.
  ///
  /// In zh, this message translates to:
  /// **'当日不执行'**
  String get calendarHabitOffSchedule;

  /// No description provided for @calendarHabitBeforeStart.
  ///
  /// In zh, this message translates to:
  /// **'习惯开始前'**
  String get calendarHabitBeforeStart;

  /// No description provided for @calendarActualAndTarget.
  ///
  /// In zh, this message translates to:
  /// **'实际 {actual}，目标 {target}'**
  String calendarActualAndTarget(String actual, String target);

  /// No description provided for @calendarNoRecordWithTarget.
  ///
  /// In zh, this message translates to:
  /// **'无记录，目标 {target}'**
  String calendarNoRecordWithTarget(String target);

  /// No description provided for @statisticsWeekPeriod.
  ///
  /// In zh, this message translates to:
  /// **'周'**
  String get statisticsWeekPeriod;

  /// No description provided for @statisticsMonthPeriod.
  ///
  /// In zh, this message translates to:
  /// **'月'**
  String get statisticsMonthPeriod;

  /// No description provided for @statisticsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取统计，请重试'**
  String get statisticsReadFailed;

  /// No description provided for @statisticsDataInsufficient.
  ///
  /// In zh, this message translates to:
  /// **'数据不足'**
  String get statisticsDataInsufficient;

  /// No description provided for @statisticsTrendInsufficient.
  ///
  /// In zh, this message translates to:
  /// **'趋势数据不足'**
  String get statisticsTrendInsufficient;

  /// No description provided for @statisticsNotApplicable.
  ///
  /// In zh, this message translates to:
  /// **'不适用'**
  String get statisticsNotApplicable;

  /// No description provided for @statisticsNoHabits.
  ///
  /// In zh, this message translates to:
  /// **'还没有可查看的习惯'**
  String get statisticsNoHabits;

  /// No description provided for @statisticsCompletionRate.
  ///
  /// In zh, this message translates to:
  /// **'完成率'**
  String get statisticsCompletionRate;

  /// No description provided for @statisticsCompletedUnits.
  ///
  /// In zh, this message translates to:
  /// **'{completed}/{target} 个目标单位'**
  String statisticsCompletedUnits(int completed, int target);

  /// No description provided for @statisticsEligibleHabits.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个有效习惯'**
  String statisticsEligibleHabits(int count);

  /// No description provided for @statisticsProvisional.
  ///
  /// In zh, this message translates to:
  /// **'当前周期仍在进行'**
  String get statisticsProvisional;

  /// No description provided for @statisticsProvisionalShort.
  ///
  /// In zh, this message translates to:
  /// **'暂定'**
  String get statisticsProvisionalShort;

  /// No description provided for @statisticsHabitListTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择习惯查看趋势'**
  String get statisticsHabitListTitle;

  /// No description provided for @statisticsHabitSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{status} · {recordType}'**
  String statisticsHabitSubtitle(String status, String recordType);

  /// No description provided for @statisticsCumulativeHabitDays.
  ///
  /// In zh, this message translates to:
  /// **'累计达标习惯日'**
  String get statisticsCumulativeHabitDays;

  /// No description provided for @statisticsCurrentContinuity.
  ///
  /// In zh, this message translates to:
  /// **'当前连续'**
  String get statisticsCurrentContinuity;

  /// No description provided for @statisticsLongestContinuity.
  ///
  /// In zh, this message translates to:
  /// **'最长连续'**
  String get statisticsLongestContinuity;

  /// No description provided for @statisticsDays.
  ///
  /// In zh, this message translates to:
  /// **'{count} 天'**
  String statisticsDays(int count);

  /// No description provided for @statisticsWeeks.
  ///
  /// In zh, this message translates to:
  /// **'{count} 周'**
  String statisticsWeeks(int count);

  /// No description provided for @statisticsTrendTitle.
  ///
  /// In zh, this message translates to:
  /// **'趋势'**
  String get statisticsTrendTitle;

  /// No description provided for @statisticsTrendSummary.
  ///
  /// In zh, this message translates to:
  /// **'趋势图，{count} 个数据点，{completed} 个已达标'**
  String statisticsTrendSummary(int count, int completed);

  /// No description provided for @statisticsPointValue.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日，实际 {actual}，目标 {target}，{status}'**
  String statisticsPointValue(
    int month,
    int day,
    String actual,
    String target,
    String status,
  );

  /// No description provided for @statisticsPointBoolean.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日，{status}'**
  String statisticsPointBoolean(int month, int day, String status);

  /// No description provided for @statisticsPointNoRecord.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日，无记录，目标 {target}，{status}'**
  String statisticsPointNoRecord(
    int month,
    int day,
    String target,
    String status,
  );

  /// No description provided for @statisticsPointNotApplicable.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日，不适用'**
  String statisticsPointNotApplicable(int month, int day);

  /// No description provided for @statisticsPointFuture.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日，未来日期'**
  String statisticsPointFuture(int month, int day);

  /// No description provided for @statisticsAchieved.
  ///
  /// In zh, this message translates to:
  /// **'已达标'**
  String get statisticsAchieved;

  /// No description provided for @statisticsNotAchieved.
  ///
  /// In zh, this message translates to:
  /// **'未达标'**
  String get statisticsNotAchieved;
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
      <String>['zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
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
