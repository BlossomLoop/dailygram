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
  String get todayReminderDueHint => '已到提醒时间';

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
  String get onboardingReminderBody => '为习惯设置本地提醒，在合适的时间收到通知；权限与精确模式由你决定。';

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

  @override
  String get reminderSettingsTitle => '提醒设置';

  @override
  String get reminderSettingsEntry => '提醒与通知';

  @override
  String get reminderDiagnosticsTitle => '提醒诊断';

  @override
  String get reminderPermissionAllowed => '通知权限：已允许';

  @override
  String get reminderPermissionDenied => '通知权限：未允许';

  @override
  String get reminderPermissionPermanentlyDenied => '通知权限：已永久拒绝';

  @override
  String get reminderAppNotificationsEnabled => '应用通知：已开启';

  @override
  String get reminderAppNotificationsDisabled => '应用通知：已关闭';

  @override
  String get reminderChannelEnabled => '提醒渠道：已开启';

  @override
  String get reminderChannelDisabled => '提醒渠道：已关闭';

  @override
  String get reminderExactAvailable => '精确提醒：可用';

  @override
  String get reminderExactUnavailable => '精确提醒：不可用';

  @override
  String reminderCapacitySummary(int enabled, int capacity) {
    return '已启用提醒 $enabled / 容量 $capacity';
  }

  @override
  String get reminderPrecisionSection => '提醒精度';

  @override
  String get reminderPrecisionOrdinary => '普通模式';

  @override
  String get reminderPrecisionExactPreferred => '尽量准点';

  @override
  String get reminderRequestPermission => '请求通知权限';

  @override
  String get reminderOpenAppSettings => '打开通知设置';

  @override
  String get reminderOpenChannelSettings => '提醒渠道设置';

  @override
  String get reminderOpenExactSettings => '精确提醒设置';

  @override
  String get reminderOpenBatterySettings => '电池与后台设置';

  @override
  String get reminderXiaomiGuidance => '小米手机可能限制后台提醒。若提醒延迟，请允许自启动，并将省电策略设为无限制。';

  @override
  String get reminderSendTestNotification => '发送测试提醒（10 秒）';

  @override
  String get reminderTestScheduled => '测试提醒已安排，将在约 10 秒后出现';

  @override
  String get reminderTestPermissionBlocked => '测试提醒未安排：请先允许通知权限';

  @override
  String get reminderTestAppBlocked => '测试提醒未安排：应用通知已关闭';

  @override
  String get reminderTestChannelBlocked => '测试提醒未安排：提醒渠道已关闭';

  @override
  String get reminderTestPlatformFailure => '暂时无法安排测试提醒，请重试';

  @override
  String get reminderSettingsReadFailed => '暂时无法读取提醒设置，请重试';

  @override
  String get reminderSettingsActionFailed => '系统操作未完成，请重试';

  @override
  String get reminderSettingsCoordinationDeferred => '设置已保存，提醒将在后台继续同步';

  @override
  String get reminderDiagnosticsReadFailed => '暂时无法读取提醒诊断，请重试';

  @override
  String get reminderDiagnosticsNoData => '暂无运行数据';

  @override
  String reminderRequestedGeneration(int generation) {
    return '请求代际：$generation';
  }

  @override
  String reminderCompletedGeneration(int generation) {
    return '完成代际：$generation';
  }

  @override
  String reminderScheduledCount(int count) {
    return '已调度：$count';
  }

  @override
  String reminderRetryCount(int count) {
    return '待重试：$count';
  }

  @override
  String reminderCapacityWaitingCount(int count) {
    return '容量等待：$count';
  }

  @override
  String get reminderLastResultIdle => '最近结果：暂无';

  @override
  String get reminderLastResultSuccess => '最近结果：成功';

  @override
  String get reminderLastResultPartial => '最近结果：部分完成';

  @override
  String get reminderLastResultFailure => '最近结果：失败';

  @override
  String get reminderLastErrorNone => '最近错误：无';

  @override
  String get reminderLastErrorRetry => '最近错误：等待重试';

  @override
  String get reminderLastErrorPermission => '最近错误：通知权限受限';

  @override
  String get reminderLastErrorChannel => '最近错误：提醒渠道受限';

  @override
  String get reminderLastErrorPayload => '最近错误：提醒数据无效';

  @override
  String get reminderLastErrorCapacity => '最近错误：容量不足';

  @override
  String get reminderLastRecoveryNone => '最近系统恢复：无';

  @override
  String get reminderLastRecoveryBoot => '最近系统恢复：设备启动';

  @override
  String get reminderLastRecoveryTime => '最近系统恢复：系统时间变化';

  @override
  String get reminderLastRecoveryTimezone => '最近系统恢复：时区变化';

  @override
  String get reminderLastRecoveryExact => '最近系统恢复：精确提醒权限变化';

  @override
  String reminderLastReconciledAt(String time) {
    return '最近协调时间：$time';
  }

  @override
  String reminderLastRecoveryAt(String time) {
    return '最近恢复时间：$time';
  }

  @override
  String get widgetDiagnosticsSectionTitle => '小组件健康';

  @override
  String get widgetDiagnosticsReadFailed => '暂时无法读取小组件诊断，请重试';

  @override
  String get widgetDiagnosticsRetry => '重试小组件诊断';

  @override
  String widgetConfiguredCount(int count) {
    return '已配置：$count';
  }

  @override
  String widgetLiveTodayCount(int count) {
    return 'Today 在线：$count';
  }

  @override
  String widgetLiveSingleCount(int count) {
    return '单习惯在线：$count';
  }

  @override
  String widgetStaleBindingCount(int count) {
    return '陈旧绑定：$count';
  }

  @override
  String get widgetLastResultSuccess => '最近结果：成功';

  @override
  String get widgetLastResultBusy => '最近结果：数据库繁忙';

  @override
  String get widgetLastResultDatabaseMissing => '最近结果：数据库不可用';

  @override
  String get widgetLastResultUpgradeRequired => '最近结果：需要升级应用';

  @override
  String get widgetLastResultError => '最近结果：失败';

  @override
  String widgetLastUpdatedAt(String time) {
    return '最近刷新：$time';
  }

  @override
  String get anniversaryTitle => '纪念日';

  @override
  String get anniversaryCreateTitle => '创建纪念日';

  @override
  String get anniversaryEditTitle => '编辑纪念日';

  @override
  String get anniversaryActiveSection => '进行中';

  @override
  String get anniversaryArchivedSection => '已归档';

  @override
  String get anniversaryEmpty => '还没有纪念日';

  @override
  String get anniversaryReadFailed => '暂时无法读取纪念日，请重试';

  @override
  String get anniversaryNotFound => '未找到这个纪念日';

  @override
  String get anniversaryOperationFailed => '纪念日操作失败，请重试';

  @override
  String get anniversaryOperationBusy => '正在处理上一个操作';

  @override
  String get anniversaryNameLabel => '纪念日名称';

  @override
  String get anniversaryNameRequired => '请输入名称';

  @override
  String get anniversaryCalendarLabel => '日历类型';

  @override
  String get anniversaryGregorian => '公历';

  @override
  String get anniversaryLunar => '农历';

  @override
  String get anniversaryRecurrenceLabel => '重复方式';

  @override
  String get anniversaryOnce => '单次';

  @override
  String get anniversaryYearly => '每年';

  @override
  String get anniversaryYearLabel => '年份';

  @override
  String get anniversaryMonthLabel => '月份';

  @override
  String get anniversaryDayLabel => '日期';

  @override
  String get anniversaryChooseDate => '选择日期';

  @override
  String get anniversaryNoYear => '不指定年份';

  @override
  String get anniversaryYearRequired => '请选择年份';

  @override
  String get anniversaryDateInvalid => '请选择有效日期';

  @override
  String get anniversaryLeapMonth => '闰月';

  @override
  String get anniversaryColorLabel => '颜色标识';

  @override
  String get anniversaryColorRose => '玫瑰';

  @override
  String get anniversaryArchivedRemindersInactive => '已归档，提醒不再生效';

  @override
  String get anniversaryReminderDisabled => '未启用';

  @override
  String get anniversaryRemindersLabel => '提醒';

  @override
  String get anniversaryAddReminder => '添加提醒';

  @override
  String get anniversaryArchiveAction => '归档';

  @override
  String get anniversaryRestoreAction => '恢复';

  @override
  String get anniversaryDeleteAction => '永久删除';

  @override
  String get anniversaryDeleteConfirmation => '永久删除后无法恢复，是否继续？';

  @override
  String get anniversaryEditAction => '编辑';

  @override
  String get anniversaryToday => '今天';

  @override
  String anniversaryUpcomingDays(int days) {
    return '还有 $days 天';
  }

  @override
  String anniversaryElapsedDays(int days) {
    return '已经过 $days 天';
  }

  @override
  String get anniversaryUnsupportedLunar => '不支持该农历年份';

  @override
  String anniversaryNextDate(String date) {
    return '下次：$date';
  }

  @override
  String anniversaryPreviousDate(String date) {
    return '上次：$date';
  }

  @override
  String anniversaryReminderSummary(int days, String time) {
    return '提前 $days 天 · $time';
  }

  @override
  String get anniversaryNoReminders => '未设置提醒';

  @override
  String get anniversaryRuleGregorianYearly => '公历 · 每年';

  @override
  String get anniversaryRuleGregorianOnce => '公历 · 单次';

  @override
  String get anniversaryRuleLunarYearly => '农历 · 每年';

  @override
  String get anniversaryRuleLunarOnce => '农历 · 单次';

  @override
  String get todayAnniversariesTitle => '最近纪念日';

  @override
  String get todayAddAnniversary => '添加纪念日';

  @override
  String get todayOpenAnniversaries => '全部纪念日';

  @override
  String get calendarPreviousMonth => '上个月';

  @override
  String get calendarNextMonth => '下个月';

  @override
  String calendarMonthTitle(int year, int month) {
    return '$year 年 $month 月';
  }

  @override
  String get calendarOutsideMonth => '非当月';

  @override
  String get calendarSelectDate => '选择日期查看明细';

  @override
  String get calendarReadFailed => '无法读取月历，请重试';

  @override
  String get calendarNoHabitData => '当日没有习惯数据';

  @override
  String get calendarNoDailyGoal => '无每日必做目标';

  @override
  String calendarCompletedRecords(int count) {
    return '$count 条记录已达标';
  }

  @override
  String calendarWeekProgress(int completed, int target) {
    return '本周 $completed/$target 天';
  }

  @override
  String get calendarBackfill => '补录';

  @override
  String get calendarFuture => '未来日期';

  @override
  String get calendarDailyGoalComplete => '每日必做目标已完成';

  @override
  String get calendarDailyGoalPartial => '每日必做目标部分完成';

  @override
  String get calendarDailyGoalMissed => '每日必做目标未完成';

  @override
  String get calendarHabitComplete => '已完成';

  @override
  String get calendarHabitIncomplete => '未完成';

  @override
  String get calendarHabitPaused => '已暂停';

  @override
  String get calendarHabitOffSchedule => '当日不执行';

  @override
  String get calendarHabitBeforeStart => '习惯开始前';

  @override
  String calendarActualAndTarget(String actual, String target) {
    return '实际 $actual，目标 $target';
  }

  @override
  String calendarNoRecordWithTarget(String target) {
    return '无记录，目标 $target';
  }

  @override
  String get statisticsWeekPeriod => '周';

  @override
  String get statisticsMonthPeriod => '月';

  @override
  String get statisticsReadFailed => '无法读取统计，请重试';

  @override
  String get statisticsDataInsufficient => '数据不足';

  @override
  String get statisticsTrendInsufficient => '趋势数据不足';

  @override
  String get statisticsNotApplicable => '不适用';

  @override
  String get statisticsNoHabits => '还没有可查看的习惯';

  @override
  String get statisticsCompletionRate => '完成率';

  @override
  String statisticsCompletedUnits(int completed, int target) {
    return '$completed/$target 个目标单位';
  }

  @override
  String statisticsEligibleHabits(int count) {
    return '$count 个有效习惯';
  }

  @override
  String get statisticsProvisional => '当前周期仍在进行';

  @override
  String get statisticsProvisionalShort => '暂定';

  @override
  String get statisticsHabitListTitle => '选择习惯查看趋势';

  @override
  String statisticsHabitSubtitle(String status, String recordType) {
    return '$status · $recordType';
  }

  @override
  String get statisticsCumulativeHabitDays => '累计达标习惯日';

  @override
  String get statisticsCurrentContinuity => '当前连续';

  @override
  String get statisticsLongestContinuity => '最长连续';

  @override
  String statisticsDays(int count) {
    return '$count 天';
  }

  @override
  String statisticsWeeks(int count) {
    return '$count 周';
  }

  @override
  String get statisticsTrendTitle => '趋势';

  @override
  String statisticsTrendSummary(int count, int completed) {
    return '趋势图，$count 个数据点，$completed 个已达标';
  }

  @override
  String statisticsPointValue(
    int month,
    int day,
    String actual,
    String target,
    String status,
  ) {
    return '$month月$day日，实际 $actual，目标 $target，$status';
  }

  @override
  String statisticsPointBoolean(int month, int day, String status) {
    return '$month月$day日，$status';
  }

  @override
  String statisticsPointNoRecord(
    int month,
    int day,
    String target,
    String status,
  ) {
    return '$month月$day日，无记录，目标 $target，$status';
  }

  @override
  String statisticsPointNotApplicable(int month, int day) {
    return '$month月$day日，不适用';
  }

  @override
  String statisticsPointFuture(int month, int day) {
    return '$month月$day日，未来日期';
  }

  @override
  String get statisticsAchieved => '已达标';

  @override
  String get statisticsNotAchieved => '未达标';
}
