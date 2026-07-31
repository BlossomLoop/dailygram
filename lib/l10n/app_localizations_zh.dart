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
}
