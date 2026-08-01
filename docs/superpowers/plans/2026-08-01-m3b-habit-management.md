# DailyGram M3B 习惯管理闭环实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 交付首次引导、习惯创建/编辑、全部习惯、详情、暂停/恢复、归档/恢复、排序和永久删除，使用户可以在安装包内建立并维护四种本地习惯。

**Architecture:** 页面只提交类型安全的 form draft，不直接调用 Drift。`HabitTransactionService` 继续拥有跨表原子语义；Riverpod read providers 负责查询，mutation controller 负责串行写入、错误呈现和失效刷新。记录类型创建后不可变；名称、单位、颜色和快捷步长立即生效，目标与周期通过 schedule version 按明确展示的日期生效。

**Tech Stack:** Flutter、Riverpod、GoRouter、Drift、UUID、flutter_test。

**前置：** M3A 完成并提交；生产数据库、设置 Repository、时间上下文和组合根可用。

**范围：** FR-HABIT-001～006 的习惯、周期和记录管理部分，P-002、P-004、P-005、P-007；P-014/P-018 已由 M3A 完成。FR-HABIT-002/003/005 的提醒配置、取消和清理在 M4 关闭；提醒字段在 M4 实现前不显示，不提供无效开关。

---

## 1. 文件结构

| 文件 | 职责 |
|---|---|
| `lib/features/habits/application/habit_form_draft.dart` | 创建/编辑表单的类型安全输入与校验 |
| `lib/features/habits/application/habit_management_controller.dart` | 写操作串行化、错误状态和 provider 刷新 |
| `lib/features/habits/presentation/habit_form_page.dart` | P-004 单页分区表单 |
| `lib/features/habits/presentation/habit_detail_page.dart` | P-005 详情及状态操作 |
| `lib/features/habits/presentation/habits_page.dart` | P-007 活跃/暂停/归档分组和排序 |
| `lib/features/onboarding/presentation/onboarding_page.dart` | P-002 首次引导 |
| `lib/features/onboarding/presentation/startup_gate_page.dart` | 启动时只做引导/今天路由决策 |

## 2. 路由与状态

```text
/startup
  ├── onboarding_complete=false -> /onboarding
  │                                 └── 开始使用 -> /habits/new
  └── onboarding_complete=true  -> /today

/habits                 全部习惯
/habits/new             创建
/habits/:habitId        详情
/habits/:habitId/edit   编辑
```

```text
active --pause--> paused --resume--> active
   |                  |
   +-----archive------+----archive----> archived --restore--> active
                                                |
                                                +--delete(confirm twice)--> removed
```

## 3. 实施任务

### Task 1：补齐 M3 所需事务契约

**状态：已完成。** 2026-08-02 已按 TDD 交付 weekly quota 创建、详情编辑、暂停归档、归档恢复与同状态完整排序；通过 80/80 目标测试、407/407 全仓回归、静态分析及独立规格/代码质量复审。质量复审发现的排序请求可变列表别名已通过防御性不可变副本及回归测试关闭。

**Files:**
- Modify: `lib/features/habits/application/habit_commands.dart`
- Modify: `lib/features/habits/application/habit_transaction_service.dart`
- Modify: `lib/features/habits/domain/habit_repository.dart`
- Modify: `lib/features/habits/data/drift_habit_repository.dart`
- Modify: `test/features/habits/application/habit_transaction_service_test.dart`
- Modify: `test/features/habits/data/drift_habit_repository_test.dart`

- [x] **Step 1：写缺失行为的失败测试**

新增测试覆盖：创建 weekly quota；编辑名称/单位/颜色/步长但不改记录类型；归档 paused habit 时关闭开放 pause；恢复 archived habit 为 active；重排同一状态分组；重复 ID、遗漏 ID、跨状态 ID、写入中途失败全部回滚。

```dart
test('creates a weekly quota habit and Monday-based schedule atomically', () async {
  await service.createHabit(CreateHabitRequest(
    name: '每周跑步',
    recordType: RecordType.number,
    unit: 'km',
    targetValueMilli: 5000,
    widgetStepMilli: 1000,
    colorToken: 'sage',
    sortOrder: 0,
    startsOn: BusinessDate(2026, 8, 5),
    initialSchedule: const WeeklyQuotaScheduleDraft(
      weeklyTargetDays: 3,
      dailyTargetValueMilli: 5000,
    ),
  ));
  expect((await habitRepository.list()).single.startsOn,
      BusinessDate(2026, 8, 5));
});
```

- [x] **Step 2：运行事务测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/habits/application/habit_transaction_service_test.dart test/features/habits/data/drift_habit_repository_test.dart
```

Expected: 因 weekly quota draft、restore 和 reorder 能力不存在而失败。

- [x] **Step 3：把初始周期改为封闭类型**

```dart
sealed class InitialScheduleDraft {
  const InitialScheduleDraft({required this.dailyTargetValueMilli});
  final int dailyTargetValueMilli;
}

final class WeekdaysScheduleDraft extends InitialScheduleDraft {
  const WeekdaysScheduleDraft({
    required this.weekdaysMask,
    required super.dailyTargetValueMilli,
  });
  final int weekdaysMask;
}

final class WeeklyQuotaScheduleDraft extends InitialScheduleDraft {
  const WeeklyQuotaScheduleDraft({
    required this.weeklyTargetDays,
    required super.dailyTargetValueMilli,
  });
  final int weeklyTargetDays;
}
```

`createHabit` 使用 exhaustive switch 创建 schedule；weekly quota 的 schedule `effectiveFrom` 是 `startsOn` 所在周一，`Habit.startsOn` 保持用户选择的实际日期，防止周一至开始日前生成待办。

- [x] **Step 4：补齐编辑、恢复和排序请求**

```dart
final class EditHabitDetailsRequest {
  const EditHabitDetailsRequest({
    required this.habitId,
    required this.name,
    required this.unit,
    required this.widgetStepMilli,
    required this.colorToken,
  });
  final String habitId;
  final String name;
  final String unit;
  final int widgetStepMilli;
  final String colorToken;
}

final class RestoreHabitRequest {
  const RestoreHabitRequest({required this.habitId});
  final String habitId;
}

final class ReorderHabitsRequest {
  const ReorderHabitsRequest({
    required this.status,
    required this.orderedHabitIds,
  });
  final HabitStatus status;
  final List<String> orderedHabitIds;
}
```

`reorderHabits` 在一个数据库事务中校验 ID 唯一、与目标状态分组完全一致，然后按 index 更新 `sortOrder`。任何缺失、重复、跨状态或写失败均整体回滚。`restoreHabit` 只接受 archived；归档 paused habit 时先关闭开放 pause，再更新 archived。

- [x] **Step 5：运行事务测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/habits/application/habit_transaction_service_test.dart test/features/habits/data/drift_habit_repository_test.dart
```

Expected: 新旧事务、幂等和回滚测试全部通过。

### Task 2：建立表单 draft 与 Riverpod 管理控制器

**状态：已完成。** 2026-08-02 已按 TDD 交付不可变表单 draft、四种记录类型校验、习惯查询 Provider 与串行写控制器；通过 23/23 目标测试、76/76 Provider/事务回归、431/431 全仓回归、静态分析及独立规格/代码质量复审。规格复审发现的 duration 非整秒精度缺口，以及质量复审发现的 Today 刷新标记与真实 Provider 失效覆盖缺口均已关闭。

**Files:**
- Create: `lib/features/habits/application/habit_form_draft.dart`
- Create: `lib/features/habits/application/habit_management_controller.dart`
- Modify: `lib/app/providers/app_providers.dart`
- Create: `test/features/habits/application/habit_form_draft_test.dart`
- Create: `test/features/habits/application/habit_management_controller_test.dart`

- [x] **Step 1：写表单和控制器失败测试**

覆盖四种记录类型默认单位/目标、名称 1～60 字、非负/正目标、星期至少一天、weekly quota 1～7、步长大于 0、保存中禁止重复提交、失败保留 draft、成功刷新 list/detail provider。

- [x] **Step 2：运行测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/habits/application/habit_form_draft_test.dart test/features/habits/application/habit_management_controller_test.dart
```

Expected: 因 draft 和 controller 不存在而失败。

- [x] **Step 3：实现不可变 draft**

```dart
enum HabitScheduleDraftKind { weekdays, weeklyQuota }

final class HabitFormDraft {
  const HabitFormDraft({
    required this.name,
    required this.recordType,
    required this.unit,
    required this.targetValueMilli,
    required this.widgetStepMilli,
    required this.colorToken,
    required this.scheduleKind,
    required this.weekdaysMask,
    required this.weeklyTargetDays,
    required this.startsOn,
  });

  Map<String, String> validate();
  CreateHabitRequest toCreateRequest({required int sortOrder});
}
```

`validate()` 返回字段 key 到国际化错误 key 的封闭 Map，不返回异常原文。boolean 固定 target/step 为 1000；count 只接受 1000 的整数倍；number 使用 milli；duration 使用秒×1000 的既有固定精度约定。

- [x] **Step 4：实现查询和 mutation providers**

```dart
final allHabitsProvider = FutureProvider(
  (ref) => ref.watch(habitRepositoryProvider).list(),
);

final habitByIdProvider = FutureProvider.family<Habit?, String>(
  (ref, id) => ref.watch(habitRepositoryProvider).getById(id),
);
```

`HabitManagementController` 的公开方法为 `create`、`editDetails`、`replaceSchedule`、`pause`、`resume`、`archive`、`restore`、`reorder`、`delete`。同一 controller 写入期间拒绝第二次提交；成功后 invalidate `allHabitsProvider`、目标 `habitByIdProvider` 和后续 M3C 的 today provider；失败暴露 `AppFailure`，不清空表单。

- [x] **Step 5：运行控制器测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/habits/application/habit_form_draft_test.dart test/features/habits/application/habit_management_controller_test.dart
```

Expected: 校验、串行化、成功刷新和错误保持全部通过。

### Task 3：交付创建/编辑习惯页面

**状态：已完成。** 2026-08-02 已按 TDD 交付创建/编辑路由、单页五分区表单、四种记录类型、两种周期、精确生效日预览及无障碍交互；通过 31/31 页面测试、127/127 相关回归、466/466 全仓回归、静态分析、格式检查及独立规格/代码质量复审。复审发现并已关闭未来习惯周期边界、本地化、Provider 异常导致半保存/按钮锁死、页面销毁、键盘假绿、错误滚动锚点与深链成功返回问题。

**Files:**
- Create: `lib/features/habits/presentation/habit_form_page.dart`
- Create: `lib/features/habits/presentation/widgets/record_type_selector.dart`
- Create: `lib/features/habits/presentation/widgets/schedule_editor.dart`
- Modify: `lib/app/routing/app_router.dart`
- Modify: `lib/l10n/app_zh.arb`
- Create: `test/features/habits/presentation/habit_form_page_test.dart`

- [x] **Step 1：写表单 widget 失败测试**

测试创建四种类型、固定星期、weekly quota、字段校验、保存中禁用、错误恢复、编辑时记录类型锁定、实际生效日提示、系统字体 2.0 和键盘遮挡下保存可达。

- [x] **Step 2：运行页面测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/habits/presentation/habit_form_page_test.dart
```

Expected: 因页面和路由不存在而失败。

- [x] **Step 3：实现单页分区表单**

页面分区固定为：名称/颜色、记录类型/单位/目标、周期、快捷步长、首次生效日期。创建路由 `/habits/new`；编辑路由 `/habits/:habitId/edit`。提醒分区在 M4 前完全不显示。保存失败在表单顶部显示用户安全消息并聚焦首个非法字段。

周期修改必须展示服务计算的实际生效日：固定星期最早下一业务日；weekly quota 在本周无记录且今天为周一时本周生效，否则下周一生效。将 `docs/PAGES.md` 中绝对的“从今天开始生效”改为“明确显示实际生效日期”，避免与已经验证的 schedule version 语义冲突。

- [x] **Step 4：运行页面测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/habits/presentation/habit_form_page_test.dart
```

Expected: 创建/编辑、校验、错误和可访问性测试全部通过。

### Task 4：交付全部习惯和习惯详情

**状态：已完成。** 2026-08-02 已按 TDD 交付三状态习惯列表、同组排序、详情、状态流转、危险删除和 Today 管理入口；通过 56/56 页面测试、152/152 关联回归、491/491 全仓回归、静态分析、格式检查及独立规格/代码质量复审。复审发现并已关闭全局写锁误判成功、前向路由丢失返回栈、列表陈旧目标、固定星期摘要、本地化、真实状态刷新与失败提示可见性问题。

**Files:**
- Create: `lib/features/habits/presentation/habits_page.dart`
- Create: `lib/features/habits/presentation/habit_detail_page.dart`
- Create: `lib/features/habits/presentation/widgets/habit_status_section.dart`
- Modify: `lib/features/today/presentation/today_page.dart`（只加入“全部习惯”和创建入口，M3C 再替换主体）
- Modify: `lib/app/routing/app_router.dart`
- Modify: `lib/l10n/app_zh.arb`
- Create: `test/features/habits/presentation/habits_page_test.dart`
- Create: `test/features/habits/presentation/habit_detail_page_test.dart`

- [x] **Step 1：写列表、详情和危险操作失败测试**

覆盖 active/paused/archived 分组、空分组不占位、同组拖动排序、暂停/恢复、归档/恢复、永久删除二次确认、删除取消不写库、失败后列表恢复、详情数据不存在可返回。

- [x] **Step 2：运行测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/habits/presentation/habits_page_test.dart test/features/habits/presentation/habit_detail_page_test.dart
```

Expected: 因管理页面不存在而失败。

- [x] **Step 3：实现页面和操作反馈**

`/habits` 使用三个明确标题分组；仅 active 分组默认展开，paused/archived 可折叠。`ReorderableListView` 只允许同组排序。详情页展示类型、目标、单位、周期、生效日和状态；暂停/恢复/归档操作使用一次确认，永久删除必须先显示将删除记录的说明，再由红色“永久删除”按钮二次确认。

- [x] **Step 4：运行页面测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/habits/presentation/habits_page_test.dart test/features/habits/presentation/habit_detail_page_test.dart
```

Expected: 列表、状态流转、排序、删除确认和错误恢复全部通过。

### Task 5：交付首次引导和启动决策

**状态：已完成。** 2026-08-02 已按 TDD 交付首次启动 gate、本地优先引导和完成状态持久化；通过 13/13 引导测试、46/46 引导与表单回归、静态分析、格式检查及独立规格/代码质量复审。质量复审发现并已关闭未交付提醒/导出能力的文案误导、直达创建页缺少返回路径，以及保存 pending 时“稍后创建”仍可点击的竞态。

**Files:**
- Create: `lib/features/onboarding/presentation/startup_gate_page.dart`
- Create: `lib/features/onboarding/presentation/onboarding_page.dart`
- Modify: `lib/app/routing/app_router.dart`
- Modify: `lib/l10n/app_zh.arb`
- Create: `test/features/onboarding/presentation/onboarding_flow_test.dart`

- [x] **Step 1：写引导流程失败测试**

测试首次安装进入引导；说明本地数据、提醒价值和备份提示；点击“开始使用”原子写入完成标记并进入创建页；写入失败留在当前页；重启后直接进入今天；删除所有习惯后不重复显示引导。

- [x] **Step 2：运行测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/onboarding/presentation/onboarding_flow_test.dart
```

Expected: 因启动 gate 和引导页不存在而失败。

- [x] **Step 3：实现无循环重定向的启动页**

`GoRouter.initialLocation` 改为 `/startup`。`StartupGatePage` 只等待 `AppPreferences`：加载显示语义化进度；失败显示重试；未完成进入 `/onboarding`；已完成进入 `/today`。导航使用一次 `addPostFrameCallback` 并以当前 URI 防重入，不在 build 中直接反复 `go()`。

- [x] **Step 4：实现引导页并确认 GREEN**

点击“开始使用”时先 `setOnboardingComplete(true)`，成功后 `context.go('/habits/new')`；失败时按钮恢复且显示安全错误。运行：

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/onboarding/presentation/onboarding_flow_test.dart
```

Expected: 首次、失败、重启和清空习惯用例全部通过。

### Task 6：M3B 完整门禁、模拟器验收和状态刷新

**状态：实现、验收及提交确认完成。** 2026-08-02 已修复最终独立审查发现的组合编辑原子性、删除返回栈、删除状态约束、创建日期回退和极大数解析边界；复审无 P0/P1/P2 遗留。完整门禁为契约 10/10、迁移 11/11、全仓回归 531/531、静态分析 0 问题，最新 APK 已在 API 36 模拟器重新走查受影响路径与完整主流程；用户已明确选择 A 确认创建本地提交。

**Files:**
- Modify: `README.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/PAGES.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`

- [x] **Step 1：运行完整质量门禁**

Run:

```bash
bash tool/quality_gate.sh
```

Expected: format、analyze、全仓 test、Debug APK 和 Release Manifest 退出 0。

- [x] **Step 2：安装到 Android 模拟器走查主流程**

依次验证：清数据→引导→创建四种习惯→组合编辑→排序→暂停/恢复→归档/恢复→取消删除→确认删除→返回“今天”→强停重开数据与排序保持。APK SHA-256 为 `f705cbc712c2a7533a536ad8964541186847561a35be735c6f9dc2d9337bba13`；AVD 为 `DailyGram_API_36`（Android 16 / API 36、ARM64、1080×2400、420 dpi）。

- [x] **Step 3：刷新台账**

将 FR-HABIT-001～006、P-002/P-004/P-005/P-007 按真实证据更新；M3 总体仍为“进行中”，因为今天打卡和历史记录需 M3C。

- [x] **Step 4：经用户明确确认后提交**

```bash
git add README.md docs lib test
git commit -m "feat: add M3B habit management flow" \
  -m "Co-authored-by: codex"
```

未经用户明确确认不得执行本步骤，不 push。

## 4. M3B 完成条件

- 四种习惯均可创建，固定星期与 weekly quota 可选择；
- 创建、编辑、排序、暂停、恢复、归档、恢复和永久删除均用户可达；
- 所有跨表写入保持原子，重复提交被阻止；
- 首次引导只在未完成时出现，错误可恢复；
- 全部文案国际化，大字体下关键操作可达；
- Android 完整门禁和模拟器主流程通过；
- M3 保持“进行中”，不提前宣称打卡闭环完成。
- FR-HABIT-002/003/005 的提醒部分继续标记为 M4 未完成。
