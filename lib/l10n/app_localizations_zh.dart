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
  String get todayLoadingLabel => '正在读取今天的习惯';

  @override
  String get todayEmptyTitle => '从第一个习惯开始';

  @override
  String get todayEmptyBody => '创建一个想坚持的习惯，今天就能开始记录。';

  @override
  String get todayCreateFirstHabit => '创建第一个习惯';

  @override
  String todayCompletedSummary(int completed, int total) {
    return '$completed/$total 已完成';
  }

  @override
  String get todayAllComplete => '今天全部完成';

  @override
  String get todayKeepGoing => '按自己的节奏继续';

  @override
  String get todayCompleteStatus => '已完成';

  @override
  String get todayIncompleteStatus => '待完成';

  @override
  String todayWeeklyProgress(int completed, int target) {
    return '本周 $completed/$target 天';
  }

  @override
  String todayValueProgress(String current, String target, String unit) {
    return '$current / $target $unit';
  }

  @override
  String get todayBooleanCompleteAction => '完成';

  @override
  String get todayBooleanUndoAction => '撤销';

  @override
  String get todayCountAction => '+1';

  @override
  String todayIncrementAction(String amount, String unit) {
    return '+$amount $unit';
  }

  @override
  String get todaySavingAction => '正在保存…';

  @override
  String get todayUnknownReadFailure => '暂时无法读取今天的数据，请重试';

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

  @override
  String get startupLoadingLabel => '正在读取本地设置';

  @override
  String get startupReadFailedMessage => '暂时无法读取启动设置，请重试';

  @override
  String get onboardingTitle => '欢迎使用 DailyGram';

  @override
  String get onboardingIntroduction => '从一个习惯开始，把值得坚持的日常留在身边。';

  @override
  String get onboardingLocalDataTitle => '数据只保存在这台设备';

  @override
  String get onboardingLocalDataBody => '无需账号和云端服务，你的习惯与记录默认不会离开设备。';

  @override
  String get onboardingReminderTitle => '让提醒帮你记住重要的事';

  @override
  String get onboardingReminderBody => '提醒功能将在后续版本提供，当前版本尚不支持设置提醒。';

  @override
  String get onboardingBackupTitle => '定期备份，换机也更安心';

  @override
  String get onboardingBackupBody => '当前版本尚不支持导出备份。数据仅保存在本机，请勿卸载应用或清除应用数据。';

  @override
  String get onboardingStartAction => '开始使用';

  @override
  String get onboardingStartingAction => '正在准备…';

  @override
  String get onboardingWriteFailedMessage => '暂时无法保存引导状态，请重试';

  @override
  String get createHabitTitle => '创建习惯';

  @override
  String get editHabitTitle => '编辑习惯';

  @override
  String get habitNameSection => '名称与颜色';

  @override
  String get habitNameLabel => '习惯名称';

  @override
  String get habitColorLabel => '颜色';

  @override
  String get habitRecordSection => '记录类型、单位与目标';

  @override
  String get habitRecordTypeLabel => '记录类型';

  @override
  String get habitRecordTypeLocked => '创建后不可修改';

  @override
  String get habitRecordBoolean => '完成型';

  @override
  String get habitRecordCount => '计次型';

  @override
  String get habitRecordNumber => '数值型';

  @override
  String get habitRecordDuration => '时长型';

  @override
  String get habitUnitLabel => '单位';

  @override
  String get habitDefaultUnitBoolean => '次';

  @override
  String get habitDefaultUnitCount => '次';

  @override
  String get habitDefaultUnitNumber => '单位';

  @override
  String get habitDefaultUnitDuration => '分钟';

  @override
  String get habitTargetLabel => '每日目标';

  @override
  String get habitScheduleSection => '周期';

  @override
  String get habitScheduleWeekdays => '固定星期';

  @override
  String habitScheduleWeekdaysSummary(String weekdays) {
    return '固定星期：$weekdays';
  }

  @override
  String get habitScheduleWeeklyQuota => '每周目标';

  @override
  String habitScheduleWeeklyQuotaSummary(int days) {
    return '每周完成 $days 天';
  }

  @override
  String get habitWeeklyTargetDays => '每周完成天数';

  @override
  String get habitWeekMonday => '周一';

  @override
  String get habitWeekTuesday => '周二';

  @override
  String get habitWeekWednesday => '周三';

  @override
  String get habitWeekThursday => '周四';

  @override
  String get habitWeekFriday => '周五';

  @override
  String get habitWeekSaturday => '周六';

  @override
  String get habitWeekSunday => '周日';

  @override
  String get habitWeekdaySeparator => '、';

  @override
  String get habitWidgetStepSection => '快捷步长';

  @override
  String get habitWidgetStepLabel => '小组件快捷步长';

  @override
  String get habitStartsOnSection => '首次生效日期';

  @override
  String get habitStartsOnLabel => '生效日期';

  @override
  String habitEffectiveDateHint(String date) {
    return '本次周期修改将于 $date 生效';
  }

  @override
  String habitEffectiveThisMonday(String date) {
    return '本周一（$date）生效';
  }

  @override
  String habitEffectiveNextMonday(String date) {
    return '下周一（$date）生效';
  }

  @override
  String get habitFormInvalidSummary => '请检查输入内容';

  @override
  String get habitFormWriteInvalidMessage => '表单内容有误，请检查后重试';

  @override
  String get habitManagementUnexpectedMessage => '操作未完成，请重试';

  @override
  String get habitNameRequired => '请输入习惯名称';

  @override
  String get habitNameTooLong => '名称最多 60 个字';

  @override
  String get habitUnitRequired => '请输入单位';

  @override
  String get habitTargetPositive => '目标必须大于 0';

  @override
  String get habitStepPositive => '快捷步长必须大于 0';

  @override
  String get habitWeekdayRequired => '请至少选择一天';

  @override
  String get habitWeeklyTargetRange => '每周完成天数须为 1 至 7 天';

  @override
  String get habitNumberInvalid => '请输入有效数值';

  @override
  String get habitDateLoading => '正在计算日期…';

  @override
  String get habitReadFailed => '暂时无法读取习惯，请稍后重试';

  @override
  String get habitNotFound => '没有找到这个习惯';

  @override
  String get backAction => '返回';

  @override
  String get habitSaveAction => '保存习惯';

  @override
  String get habitSavingAction => '正在保存…';

  @override
  String get habitSkipCreateAction => '稍后创建，返回今天';

  @override
  String get habitColorBlue => '蓝色';

  @override
  String get habitColorGreen => '绿色';

  @override
  String get habitColorOrange => '橙色';

  @override
  String get habitColorPurple => '紫色';

  @override
  String get habitsTitle => '全部习惯';

  @override
  String get habitsEmpty => '还没有习惯，从创建第一个习惯开始吧';

  @override
  String get habitDetailTitle => '习惯详情';

  @override
  String get habitStatusActive => '进行中';

  @override
  String get habitStatusPaused => '已暂停';

  @override
  String get habitStatusArchived => '已归档';

  @override
  String get habitDetailType => '类型';

  @override
  String get habitDetailTarget => '目标';

  @override
  String get habitDetailUnit => '单位';

  @override
  String get habitDetailSchedule => '周期';

  @override
  String get habitDetailEffectiveDate => '生效日';

  @override
  String get habitDetailStatus => '状态';

  @override
  String get pauseHabitAction => '暂停习惯';

  @override
  String get resumeHabitAction => '恢复习惯';

  @override
  String get archiveHabitAction => '归档习惯';

  @override
  String get restoreHabitAction => '恢复习惯';

  @override
  String get habitOperationConfirmMessage => '确定执行这个操作吗？';

  @override
  String get deleteHabitPermanentlyAction => '永久删除';

  @override
  String get deleteHabitPermanentlyTitle => '永久删除习惯？';

  @override
  String get deleteHabitPermanentlyMessage => '该习惯的历史记录也会被删除，且无法恢复。';

  @override
  String get habitOperationFailed => '操作未完成，请重试';

  @override
  String get habitOperationBusy => '已有操作正在处理中，请稍后再试';

  @override
  String get retryAction => '重试';

  @override
  String get backToHabitsAction => '返回全部习惯';

  @override
  String get historicalRecordTitle => '编辑历史记录';

  @override
  String get historicalRecordLoading => '正在读取历史记录';

  @override
  String get historicalRecordDate => '日期';

  @override
  String get historicalRecordValueLabel => '记录值';

  @override
  String historicalRecordOriginalValue(String value, String unit) {
    return '原值：$value $unit';
  }

  @override
  String get historicalRecordInvalidValue => '请输入大于或等于 0 的有效数值';

  @override
  String get historicalRecordSaving => '正在保存…';

  @override
  String get historicalRecordWriteFailed => '无法保存这一天的记录，请重试';

  @override
  String get historicalRecordDeleteAction => '删除记录';

  @override
  String get historicalRecordDeleteTitle => '删除这一天的记录？';

  @override
  String get historicalRecordDeleteMessage => '删除后，这一天将恢复为未记录状态。';

  @override
  String get historicalRecordDeleteConfirm => '删除';

  @override
  String get historicalRecordReadFailed => '暂时无法读取这一天的记录，请重试';

  @override
  String get historicalRecordInvalidDate => '日期无效';

  @override
  String get habitNotStartedYet => '这个习惯尚未生效，暂时没有可编辑的日期';

  @override
  String get notificationLaunchUnavailableMessage => '无法打开这条提醒，已返回今天。';

  @override
  String get reminderFormTitle => '提醒';

  @override
  String get reminderEnabledLabel => '已开启';

  @override
  String get reminderDisabledLabel => '未开启';

  @override
  String get reminderAddTimeAction => '添加普通提醒时间';

  @override
  String get reminderTimeLimitHint => '最多添加 3 个普通提醒时间';

  @override
  String get reminderFollowUpStartHint => '从最后一次普通提醒后开始';

  @override
  String get reminderFollowUpCountLabel => '追提醒次数';

  @override
  String reminderFollowUpCountValue(int count) {
    return '$count 次';
  }

  @override
  String get reminderFollowUpIntervalLabel => '追提醒间隔';

  @override
  String reminderMinuteValue(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get reminderTimePickerHelp => '选择提醒时间';

  @override
  String reminderDeleteTimeTooltip(String time) {
    return '删除 $time';
  }

  @override
  String get reminderClosedAnnouncement => '已关闭提醒';

  @override
  String get reminderDuplicateTimeMessage => '这个时间已经添加';

  @override
  String get reminderInvalidTimeMessage => '提醒时间无效，请重试';

  @override
  String get habitDetailReminder => '提醒';

  @override
  String get habitReminderDisabledSummary => '提醒未开启';

  @override
  String habitReminderEnabledSummary(String times, int count, int minutes) {
    return '$times · 追提醒 $count 次，每 $minutes 分钟';
  }
}
