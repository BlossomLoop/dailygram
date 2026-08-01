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
