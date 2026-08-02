# DailyGram M3C 今天打卡与历史记录实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 交付今天页、四种快捷记录、周目标进度和任意历史日期编辑，使用户从创建习惯到重启后保留记录形成完整 Android 本地闭环。

**Architecture:** 今天页使用专用 read model，一次加载习惯及当周 schedule/pause/record 范围，禁止逐习惯 N+1。写入继续通过 `HabitTransactionService`，controller 对单习惯动作串行化，并在成功后失效今天、详情和历史投影。统计不持久化，历史修改后由权威记录重新投影。

**Tech Stack:** Flutter、Riverpod、GoRouter、Drift、UUID、flutter_test、Android ADB。

**前置：** M3A、M3B 完成并提交；生产依赖、习惯管理、设备时间上下文可用。

**范围：** FR-TODAY-001～003、005，以及 FR-TODAY-006 的习惯空状态；FR-RECORD-001～005、P-003、P-006。FR-TODAY-001 的“已到提醒时间优先”依赖 M4；FR-TODAY-004 和“创建纪念日”入口依赖 M6，不在 M3C 中伪装完成。

---

## 1. 数据流与文件结构

```text
TodayPage
  -> todayControllerProvider
      -> TodayReadRepository.loadWeek(today)
          -> habits                  1 query
          -> schedule versions       1 query
          -> pauses                  1 query
          -> records                 1 query
      -> TodayProjectionService (pure composition + stable sorting)

tap/check/increment
  -> TodayRecordController (per-habit serialized)
      -> HabitTransactionService.recordToday()
          -> one SQLite transaction + operation receipt
      -> invalidate today/detail/history providers
```

| 文件 | 职责 |
|---|---|
| `lib/features/today/domain/today_habit_item.dart` | 今天卡片所需的不可变 read model |
| `lib/features/today/domain/today_read_repository.dart` | 当周批量读取接口 |
| `lib/features/today/data/drift_today_read_repository.dart` | 有界四查询 Drift 实现 |
| `lib/features/today/application/today_projection_service.dart` | 执行日、周进度、完成状态和稳定排序 |
| `lib/features/today/application/today_record_controller.dart` | 单习惯串行写入和刷新 |
| `lib/features/today/presentation/today_page.dart` | P-003 今天页 |
| `lib/features/records/presentation/historical_record_page.dart` | P-006 历史记录编辑 |

## 2. 实施任务

### Task 1：建立无 N+1 的今天 read model

**状态：已完成。** 2026-08-02 按 TDD 交付四次上限批量读取、同一 SQLite 快照、纯投影和 Provider 接线；目标测试 12/12、相关回归 63/63、静态分析 0 问题，规格与代码质量复审通过。

**Files:**
- Create: `lib/features/today/domain/today_habit_item.dart`
- Create: `lib/features/today/domain/today_read_repository.dart`
- Create: `lib/features/today/data/drift_today_read_repository.dart`
- Create: `lib/features/today/application/today_projection_service.dart`
- Modify: `lib/app/providers/app_providers.dart`
- Create: `test/features/today/data/drift_today_read_repository_test.dart`
- Create: `test/features/today/application/today_projection_service_test.dart`

- [x] **Step 1：写 read model 与投影失败测试**

覆盖：固定星期只显示执行日；weekly quota 每天显示但周进度正确；暂停/未开始/归档隐藏；无记录值为 0；超目标保留原值；完成项排在未完成项后；同组保持 `sortOrder/id`；10 年历史不影响今天查询范围；每次刷新最多四次业务查询。

```dart
test('projects today and weekly progress with stable ordering', () {
  final result = service.project(
    businessDate: BusinessDate(2026, 8, 3),
    habits: [lateHabit, firstHabit],
    schedules: schedules,
    pauses: const [],
    records: records,
  );
  expect(result.map((item) => item.habit.id), ['first', 'late']);
  expect(result.first.weeklyCompletedDays, 2);
});
```

- [x] **Step 2：运行目标测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/today
```

Expected: 因今天 read model 和 repository 不存在而失败。

- [x] **Step 3：定义封闭 read model**

```dart
final class TodayHabitItem {
  const TodayHabitItem({
    required this.habit,
    required this.valueMilli,
    required this.targetValueMilli,
    required this.isComplete,
    required this.weeklyCompletedDays,
    required this.weeklyTargetDays,
  });
  final Habit habit;
  final int valueMilli;
  final int targetValueMilli;
  final bool isComplete;
  final int weeklyCompletedDays;
  final int weeklyTargetDays;
}

final class TodayReadSlice {
  const TodayReadSlice({
    required this.habits,
    required this.schedules,
    required this.pauses,
    required this.records,
  });
  final List<Habit> habits;
  final List<HabitScheduleVersion> schedules;
  final List<HabitPause> pauses;
  final List<HabitRecord> records;
}

abstract interface class TodayReadRepository {
  Future<TodayReadSlice> loadWeek({
    required BusinessDate weekStartsOn,
    required BusinessDate weekEndsOn,
  });
}
```

- [x] **Step 4：实现有界 Drift 读取**

`DriftTodayReadRepository` 依次批量读取：非归档且 `starts_on <= weekEndsOn` 的 habits；与 habit IDs 交叠当周的 schedule versions；当周 pause；当周 records。空 habit 集合立即返回空 slice，不构造非法 `IN ()`。所有行经既有 mapper/领域构造校验，损坏行转换为 `AppFailure.storage(code: 'today_read_failed')`。

- [x] **Step 5：实现纯投影与排序**

投影复用 `DailyRequirementProjector` 和 `WeeklyQuotaCalculator`，不得在 UI 复制达标规则。排序键固定为 `(isComplete ? 1 : 0, habit.sortOrder, habit.id)`；M4 接入提醒后只在最前增加 `isReminderDue` 键，不改变用户基础顺序。

- [x] **Step 6：运行 read model 测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/today
```

Expected: 规则、边界、错误和查询次数测试全部通过。

### Task 2：实现单习惯串行的今天记录控制器

**状态：已完成。** 2026-08-02 按 TDD 交付四种快捷动作、任意值设置、按习惯串行写入和 Provider 刷新；复审修复了“刷新异常误报写失败”和 nullable replay 不刷新问题。目标测试 16/16、相关回归 116/116、静态分析 0 问题，规格与代码质量复审通过。

**Files:**
- Create: `lib/features/today/application/today_record_controller.dart`
- Modify: `lib/app/providers/app_providers.dart`
- Create: `test/features/today/application/today_record_controller_test.dart`

- [x] **Step 1：写动作和重复点击失败测试**

覆盖 boolean toggle、count +1、number 自定义步长、duration 预设时长、任意值设置；同习惯第二次点击在首个写入完成前被忽略；不同习惯可独立写入；operation ID 每次接受的用户动作唯一；成功刷新 read providers；失败恢复按钮并保留旧值。

- [x] **Step 2：运行控制器测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/today/application/today_record_controller_test.dart
```

Expected: 因 controller 不存在而失败。

- [x] **Step 3：实现动作映射**

```dart
TodayRecordAction actionFor(TodayHabitItem item) => switch (item.habit.recordType) {
  RecordType.boolean => TodayToggleValue(operationId: nextId()),
  RecordType.count => TodayIncrementValue(
      operationId: nextId(), incrementMilli: 1000),
  RecordType.number || RecordType.duration => TodayIncrementValue(
      operationId: nextId(), incrementMilli: item.habit.widgetStepMilli),
};
```

controller 从 `DeviceTimeContextSource.current()` 获取 IANA ID/offset，以 `WriteSource.app` 调用 `recordToday`。使用 `Set<String> _pendingHabitIds` 保证同习惯串行；`finally` 必须移除 pending。成功 invalidate `todayItemsProvider`、`habitByIdProvider(id)` 和相关 history provider。

- [x] **Step 4：运行控制器测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/today/application/today_record_controller_test.dart
```

Expected: 四种动作、并发、失败恢复和 provider 刷新全部通过。

### Task 3：替换今天占位页

**状态：已完成。** 2026-08-02 按 TDD 交付加载、空、部分/全部完成、读写失败、四种主动作和无障碍响应式页面；系统化调试修复了旧路由测试误入生产数据库导致的超时，复审又补齐了不同习惯并发时的错误隔离。页面目标测试 11/11、全仓回归 565/565、静态分析 0 问题，规格与代码质量复审通过。

**Files:**
- Modify: `lib/features/today/presentation/today_page.dart`
- Create: `lib/features/today/presentation/widgets/today_habit_card.dart`
- Create: `lib/features/today/presentation/widgets/today_empty_state.dart`
- Modify: `lib/l10n/app_zh.arb`
- Modify: `test/app/app_shell_test.dart`
- Create: `test/features/today/presentation/today_page_test.dart`

- [x] **Step 1：写今天页状态失败测试**

覆盖 loading、空、数据、部分完成、全部完成、读取失败/重试；四种主动作；周目标文字；快速双击只写一次；“创建第一个习惯”和“全部习惯”入口；大字体 2.0、窄屏和深色主题；不出现“功能将在后续里程碑中实现”。

- [x] **Step 2：运行 widget test 并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/app/app_shell_test.dart test/features/today/presentation/today_page_test.dart
```

Expected: 因今天页仍使用 M1 `FoundationPlaceholderPage` 而失败。

- [x] **Step 3：实现页面状态**

`TodayPage` 使用 `AsyncValue.when` 完整渲染：加载用带语义标签的进度；空状态提供 `/habits/new`；错误只显示 `AppFailure.userMessage` 和重试；数据使用 `CustomScrollView`，每张卡展示名称、当前值/目标、完成文本和周进度。状态不能只依赖颜色。

四种主按钮标签固定为：完成型“完成/撤销”，计次型“+1”，数值型“+{格式化步长} {单位}”，时长型“+{格式化时长}”。按钮 pending 时禁用并保留当前显示值，不做乐观写入，避免失败回滚闪烁。

- [x] **Step 4：运行今天页测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/app/app_shell_test.dart test/features/today/presentation/today_page_test.dart
```

Expected: 所有页面状态、动作和可访问性用例通过。

### Task 4：交付历史记录编辑

**状态：已完成。** 2026-08-02 按 TDD 交付单日读取、历史值设置/归零/删除、严格日期路由和详情日期入口；归档习惯历史可编辑，未来日期仍由事务层拒绝，非执行日记录保持未完成。`gstack-review` 发现并修复了页面复用时跨日期残留输入的问题。历史记录目标测试 19/19、全仓回归 589/589、静态分析 0 问题，格式差异检查通过。

**Files:**
- Modify: `lib/features/habits/domain/record_repository.dart`
- Modify: `lib/features/habits/data/drift_record_repository.dart`
- Modify: `lib/features/habits/application/habit_transaction_service.dart`
- Modify: `test/features/habits/application/habit_transaction_service_test.dart`
- Create: `lib/features/records/application/historical_record_controller.dart`
- Create: `lib/features/records/presentation/historical_record_page.dart`
- Modify: `lib/features/habits/presentation/habit_detail_page.dart`
- Modify: `lib/app/routing/app_router.dart`
- Modify: `lib/l10n/app_zh.arb`
- Create: `test/features/records/application/historical_record_controller_test.dart`
- Create: `test/features/records/presentation/historical_record_page_test.dart`

- [x] **Step 1：写 Repository、controller 和页面失败测试**

覆盖无记录、有记录、设置 0、任意非负值、删除、未来日期拒绝、归档习惯历史仍可编辑、非执行日可保存但不计完成、保存后今天/历史投影刷新、失败保留输入、删除二次确认。

- [x] **Step 2：运行目标测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/records
```

Expected: 因单日读取和历史页面不存在而失败。

- [x] **Step 3：增加单日读取契约**

```dart
abstract interface class RecordRepository {
  Future<HabitRecord?> getByDate({
    required String habitId,
    required BusinessDate businessDate,
  });
  // existing methods remain unchanged
}
```

Drift 使用复合主键等值查询，0 行返回 null，多行由数据库主键保证不可能；损坏行转 storage failure。

- [x] **Step 4：实现 controller 和页面**

路由 `/habits/:habitId/history/:businessDate`，严格解析 `YYYY-MM-DD`，非法 path 显示 not-found 页面。详情页通过日期选择器进入。页面展示日期、类型、单位、原值；保存构造 `HistoricalSetValue`，删除构造 `HistoricalDelete`。不显示“补录”标签。将 `recordHistorical` 的归档限制改为只禁止未来日期，不禁止编辑已有归档习惯历史；今天快捷动作仍只允许 active habit。先修改既有事务测试，再验证归档历史编辑和删除保持原子。

- [x] **Step 5：运行历史记录测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/records
```

Expected: 单日读取、编辑、删除、边界和错误恢复全部通过。

### Task 5：建立真实数据库用户闭环回归

**状态：已完成。** 2026-08-02 新增真实 SQLite 文件数据库闭环：四类习惯创建、今天写入、UUID 重放幂等、历史修改、设置保存、关闭重开、今天/历史投影和永久删除级联均通过；质量门禁显式执行 `test/integration/`。集成测试 1/1、全仓回归 590/590、静态分析 0 问题，M3 已交付目录占位扫描为 0。

**Files:**
- Create: `test/integration/m3_habit_recording_flow_test.dart`
- Modify: `test/app/app_shell_test.dart`
- Modify: `tool/quality_gate.sh`（仅增加已存在测试目录的显式覆盖，不引入第二套门禁）

- [x] **Step 1：写文件数据库集成测试**

测试使用临时文件数据库而非 fake：完成引导→创建四种习惯→今天写入→历史修改→关闭数据库→重新打开→断言 habit、schedule、record、设置和投影一致；重复 operation ID 不二次累计；删除习惯级联清除记录。

- [x] **Step 2：运行集成测试并确认通过**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/integration/m3_habit_recording_flow_test.dart
```

Expected: 完整用户数据流通过，数据库关闭重开后值保持。

- [x] **Step 3：运行全仓测试并检查占位边界**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub
rg -n "FoundationPlaceholderPage" lib/features/today lib/features/habits lib/features/records lib/features/settings
```

Expected: 全仓测试通过；rg 在 M3 已交付 feature 中无匹配。Calendar/Statistics 可继续占位到 M7。

### Task 6：M3 发布门禁、模拟器验收和状态刷新

**Files:**
- Modify: `README.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`
- Modify: `docs/TOOLCHAIN.md`

- [x] **Step 1：运行 M3 完整质量门禁**

Run:

```bash
bash tool/quality_gate.sh
```

Expected: format、analyze、全仓 test、Debug APK、Release Manifest、schema v1→v2、contract 和集成测试全部退出 0。

- [x] **Step 2：安装到 Android 模拟器执行验收脚本**

验收顺序：清数据→引导→创建四种习惯→今天主动作→快速双击→强停重开→历史改值→归零→删除记录→暂停/恢复→归档/恢复→永久删除→主题和换日设置→大字体检查。保存关键页面截图、APK SHA-256、AVD/API 和执行日期。

- [x] **Step 3：按证据刷新 61 FR/19 页面台账**

将 FR-HABIT-001～006、FR-RECORD-001～005、FR-TODAY-001～003/005 和习惯空状态更新为完成或设备验证状态；P-002～P-007、P-014、P-018 按证据更新。FR-TODAY-004、纪念日空状态入口继续标记 M6 未完成；M3 总体说明必须保留该跨阶段边界。

**状态：已完成。** 2026-08-02 最终门禁通过：格式 128/128、静态分析 0 问题、
契约 10/10、迁移 11/11、真实文件数据库集成 1/1、全仓测试 592/592、Debug APK
和 Release Manifest。`DailyGram_API_36`（Android 16/API 36、ARM64、1080×2400、
420 dpi）已覆盖 M3B 管理路径以及 M3C 四类主动作、详情入口、历史改值/归零/删除、
覆盖安装、强停冷启动和虚拟机内部并发双击。设备走查发现并修复卡片无详情入口及快速写入后
重复点击累计两个缺口；最终 APK SHA-256 为
`99174b4e2e2ee171cad0ed145c52d25a32c58c51c24ea91b7edc934fb979a55a`。

- [x] **Step 4：经用户明确确认后提交**

```bash
git add README.md docs lib test tool
git commit -m "feat: add M3C today and historical recording" \
  -m "Co-authored-by: codex"
```

未经用户明确确认不得执行本步骤，不 push。

## 3. M3C 完成条件

- 用户可从首次引导创建四种习惯并在今天页写入有效记录；
- 今天列表和周进度使用批量查询，无逐习惯 N+1；
- 快速重复点击、写失败和读取失败均可恢复；
- 任意非未来历史日期可设置、归零或删除，统计投影随权威记录刷新；
- 文件数据库关闭重开后数据保持；
- Android 完整门禁和模拟器真实路径通过；
- M3 用户闭环可宣称完成，但 FR-TODAY-004 和纪念日入口仍明确归 M6。
