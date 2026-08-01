// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'DailyGram';

  @override
  String get todayTab => '今天';

  @override
  String get calendarTab => '日历';

  @override
  String get statisticsTab => '统计';

  @override
  String get settingsTab => '设置';

  @override
  String get foundationPlaceholder => '功能将在后续里程碑中实现';

  @override
  String get appearanceSettingsTitle => '外观与语言';

  @override
  String get rolloverSettingsTitle => '换日时间';

  @override
  String get themeSettingsLabel => '主题';

  @override
  String get themeSystemLabel => '跟随系统';

  @override
  String get themeLightLabel => '浅色';

  @override
  String get themeDarkLabel => '深色';

  @override
  String get languageSettingsLabel => '语言';

  @override
  String get simplifiedChineseLabel => '简体中文';

  @override
  String get rolloverSettingsDescription => '在这个时间之前的记录归入前一个记录日。';

  @override
  String get rolloverTimeLabel => '每天换日时间';

  @override
  String get rolloverTimePickerHelp => '选择换日时间';

  @override
  String get saveAction => '保存';

  @override
  String get cancelAction => '取消';

  @override
  String get confirmAction => '确定';

  @override
  String get settingsReadFailedMessage => '暂时无法读取应用设置，请稍后重试';

  @override
  String get settingsWriteFailedMessage => '暂时无法保存应用设置，请稍后重试';
}
