# DailyGram M4A 提醒规则与 schema v3 实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans` or
> `superpowers:subagent-driven-development` task-by-task, and use
> `superpowers:test-driven-development` for every behavior. Checkboxes are the execution status source.

**Goal:** 建立可迁移、可重建、可跨端验证的提醒数据与纯 Dart 规则层，为 Android 执行器提供
稳定计划、状态机和失效契约，但不在本工作包交付系统通知或页面。

**Architecture:** schema v3 保存用户提醒配置、七日候选投影和协调 generation；业务写入通过
SQLite trigger 先封锁旧投影。`ReminderEligibilityEvaluator` 与 `ReminderPlanner` 是唯一业务
规则源，`ReminderReconciler` 只做期望/实际差异收敛。平台通过窄 Scheduler 接口返回逐项结果。

**Tech Stack:** Flutter 3.44.8、Dart 3.12.2、Drift 2.34、SQLite、timezone 0.11.1、flutter_test。

**计划状态：** 已完成。Task 1～6 均通过实现、规格复审、代码质量复审和主流程质量门禁，
并已随 `ecdda74` 推送至 `origin/main`；M4A 不包含 Android 系统通知、页面或设备验收。

**前置：** M3C 提交 `b95b5b3`；M4 设计 G2 已通过；用户已于 2026-08-03 确认按推荐方案推进。

**范围：** FR-REMINDER-001～005、FR-HABIT-002/003/005 的提醒数据部分；不宣称 Android
提醒可用，不修改 Manifest，不安装 `workmanager`，不交付提醒页面。

---

## 1. 目标文件结构

| 文件/目录 | 职责 |
|---|---|
| `lib/core/database/tables/habit_reminder_configs_table.dart` | 每习惯提醒总开关与追提醒配置 |
| `lib/core/database/tables/habit_reminder_times_table.dart` | 最多三个本地墙上时间 |
| `lib/core/database/tables/scheduled_notifications_table.dart` | 七日可重建计划投影与终态 |
| `lib/core/database/tables/notification_cancellation_debts_table.dart` | 按稳定 ID 与 revision 独立保存待取消系统身份 |
| `lib/core/database/tables/reminder_runtime_state_table.dart` | generation、计数和脱敏诊断 |
| `lib/features/reminders/domain/` | 配置、计划、eligibility、Planner、稳定 ID |
| `lib/features/reminders/application/` | Scheduler 接口、Reconciler、协调用例 |
| `lib/features/reminders/data/` | Drift 配置仓储、快照读取、投影 DAO |
| `test/fixtures/reminders/reminder_contract_v1.json` | Dart/Kotlin 共享规则与载荷 fixture |
| `docs/contracts/database-contract-v3.json` | schema v3 与原生白名单权威契约 |

## 2. 固定依赖关系

```text
Task 1 schema v3
   -> Task 2 配置领域与仓储
      -> Task 3 eligibility + Planner
         -> Task 4 Reconciler + generation
            -> Task 5 trigger/集成/性能
               -> Task 6 M4A 门禁与状态刷新
```

## 3. 实施任务

### Task 1：建立 schema v3、迁移与数据库契约

**状态：已完成。**

**Files:**
- Create: `lib/core/database/tables/habit_reminder_configs_table.dart`
- Create: `lib/core/database/tables/habit_reminder_times_table.dart`
- Create: `lib/core/database/tables/scheduled_notifications_table.dart`
- Create: `lib/core/database/tables/notification_cancellation_debts_table.dart`
- Create: `lib/core/database/tables/reminder_runtime_state_table.dart`
- Modify: `lib/core/database/tables/app_settings_table.dart`
- Modify: `lib/core/database/app_database.dart`
- Modify: `lib/core/database/database_contract.dart`
- Create: `docs/contracts/database-contract-v3.json`
- Modify: `docs/contracts/DATABASE_CONTRACT.md`
- Modify: `tool/generate_database_fixtures.dart`
- Create: `test/drift/drift_schema_v3.json`
- Create: `test/fixtures/database/schema_v3.sqlite`
- Modify: `test/core/database/migration_test.dart`
- Modify: `test/core/database/app_database_schema_test.dart`
- Modify: `test/contract/database_contract_test.dart`
- Modify: `test/tool/generate_database_fixtures_test.dart`

- [x] **Step 1：先写 schema/迁移失败测试**

覆盖新建 v3、v2→v3、v1→v3 顺序升级、失败回滚、重复打开幂等、metadata `(3,3)`、五张新表、
索引、CHECK、trigger、默认设置和现有 canary 逐值保持。明确断言：

- `follow_up_default` 仍是唯一复合键，缺失补 `enabled=true/count=2/interval=30`；
- 遗留非 10/30/60/120 间隔归一到 30；已有 `notification_privacy=true` 保持；
- `scheduled_notifications` 不对 owner/source 建级联 FK，删除后仍保留取消身份；
- `notification_cancellation_debts` 使用 `(stable_id, schedule_revision)` 复合主键，旧 revision
  取消债务可与同一 stable ID 的更高 revision 当前投影共存，并由 v2→v3 迁移创建；
- `expires_at_utc > fire_at_utc`、revision > 0、状态/原因/mode 组合受 CHECK 限制；
- future schema 4 在任何业务写入前拒绝，文件与 sidecar 保持不变。

- [x] **Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/core/database/migration_test.dart \
  test/core/database/app_database_schema_test.dart \
  test/contract/database_contract_test.dart
```

Expected: schemaVersion 仍为 2、新表/契约 v3 不存在而失败。

- [x] **Step 3：实现顺序迁移和约束**

将迁移拆成可复用 `_migrateV1ToV2` 与 `_migrateV2ToV3`；`from=1,to=3` 必须顺序执行，禁止复制
一份“直接迁移”SQL。v3 在单事务中：重建设置表并归一旧值、创建五表/索引、插入 runtime
singleton、创建 invalidation triggers、显式更新 contract metadata；`user_version` 只由 Drift
migration lifecycle 推进，业务迁移 SQL 不直接写 PRAGMA。minimum reader 提升到 3。

五张提醒表包括 `habit_reminder_configs`、`habit_reminder_times`、`scheduled_notifications`、
`notification_cancellation_debts` 和 `reminder_runtime_state`；其中取消债务表必须在 v2→v3
迁移中创建。

trigger 只做两件事：受影响 `scheduled → cancel_pending`；递增 `requested_generation`。覆盖
habits、schedule versions、pauses、records、reminder configs/times，以及 rollover/language/
notification_privacy/reminder_precision_mode/follow_up_default 设置。不得在 trigger 中计算周目标。

- [x] **Step 4：生成 Drift 代码、快照和 fixture**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run build_runner build --delete-conflicting-outputs
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run drift_dev schema dump \
  lib/core/database/app_database.dart test/drift/drift_schema_v3.json
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run drift_dev schema generate \
  test/drift/ test/core/database/generated
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run tool/generate_database_fixtures.dart
```

Expected: v1/v2 快照和 fixture 不被覆盖；v3 fixture 包含五张提醒表并可重复生成。

- [x] **Step 5：冻结 contract v3**

v3 保留 v2 的全部 M5 操作声明，并新增 M4 原生最小能力：读取 metadata/到期投影/未来
scheduled 行、条件 `scheduled→fired|suppressed`、读取/更新脱敏 runtime。契约禁止任意 SQL、
业务表写入、任意列/operator 和 schema 迁移。

- [x] **Step 6：运行 Task 1 GREEN**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/core/database test/contract test/tool/generate_database_fixtures_test.dart
```

### Task 2：实现提醒配置领域模型与 Drift 仓储

**状态：已完成。**

**Files:**
- Create: `lib/features/reminders/domain/reminder_config.dart`
- Create: `lib/features/reminders/domain/reminder_config_repository.dart`
- Create: `lib/features/reminders/data/drift_reminder_config_repository.dart`
- Modify: `lib/core/settings/app_preferences.dart`
- Modify: `lib/core/settings/app_settings_repository.dart`
- Modify: `lib/core/settings/drift_app_settings_repository.dart`
- Create: `test/features/reminders/domain/reminder_config_test.dart`
- Create: `test/features/reminders/data/drift_reminder_config_repository_test.dart`
- Modify: `test/core/settings/drift_app_settings_repository_test.dart`

- [x] **Step 1：写配置失败测试**

覆盖默认关闭、开启至少一个时间、1～3 个时间、自动排序、重复/越界拒绝、追提醒 0～3、间隔
10/30/60/120、全局默认只种子新习惯、事务失败不产生半配置、删除时间后的最少一项约束。

- [x] **Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/domain/reminder_config_test.dart \
  test/features/reminders/data/drift_reminder_config_repository_test.dart \
  test/core/settings/drift_app_settings_repository_test.dart
```

- [x] **Step 3：实现最小领域契约**

领域模型必须不可变；时间用 `minuteOfDay`，不提前转 UTC。Repository 的 `save` 在单事务中
校验并替换 config/times；读取损坏行转换为 `AppFailure.storage`，不静默修复用户配置。

- [x] **Step 4：扩展现有设置 Repository**

`AppPreferences` 增加 `notificationPrivacy`、`followUpDefault`、`reminderPrecisionMode`。保持旧
theme/rollover/onboarding 行为和测试；不得新建第二个设置仓储。

- [x] **Step 5：运行 Task 2 GREEN**

使用 Step 2 同一命令，随后运行 `test/features/habits/` 防止表单/事务回归。

### Task 3：实现共享 eligibility、Planner 与 fixture

**状态：已完成。**

**Files:**
- Create: `lib/features/reminders/domain/reminder_plan.dart`
- Create: `lib/features/reminders/domain/reminder_eligibility_evaluator.dart`
- Create: `lib/features/reminders/domain/reminder_planner.dart`
- Create: `lib/features/reminders/domain/stable_reminder_id.dart`
- Create: `test/fixtures/reminders/reminder_contract_v1.json`
- Create: `test/fixtures/reminders/reminder_contract_loader.dart`
- Create: `test/features/reminders/domain/reminder_eligibility_evaluator_test.dart`
- Create: `test/features/reminders/domain/reminder_planner_test.dart`
- Create: `test/contract/reminder_contract_test.dart`

- [x] **Step 1：写规则矩阵失败测试**

覆盖固定星期、weekly quota、周一边界、未来 schedule version、暂停、当天达标/撤销、最多三个
普通时间、只从最后时间追提醒、业务日边界、七日窗口、稳定 ID、expiry、匿名快照和容量排序。

fixture 至少包含上海 00:00/04:00、纽约 DST 缺失/重复、本地时区切换、跨午夜追提醒、周日
跨周、旧 revision、恶意 payload 字段与 Unicode 60/61 code point。

- [x] **Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/domain test/contract/reminder_contract_test.dart
```

- [x] **Step 3：实现纯 Dart evaluator/Planner**

禁止依赖 Flutter、Riverpod、Drift 或 MethodChannel。输入是一次一致性快照和明确 IANA 时区；
输出按稳定 ID 排序的不可变计划。`expiresAt` 取同习惯同业务日下一项严格更晚提醒、本项
触发后 120 分钟、业务日结束三者最早；同 instant 项互不作为彼此的过期上界。候选选择先每习惯
最近一项，再全局按 fire/id 填满容量。DST 解析后若触发 instant 与业务日结束重合或不存在
正展示窗口，只跳过该候选，不延长到业务日之外，其他候选继续规划。

- [x] **Step 4：实现严格 fixture loader**

拒绝未知字段、重复 ID、未知 enum、非 IANA 时区、非 canonical UTC 和载荷 >1 KiB。fixture
loader 只校验结构与规范格式；fixture 的期望值由人工冻结，测试不得调用被测 Planner 生成
expected，墙上时间与期望 UTC 的语义不一致由契约测试调用 Planner 比对后检出。

- [x] **Step 5：运行 Task 3 GREEN**

使用 Step 2 命令，并运行既有 `test/core/time/` 与 `test/features/habits/domain/`。

### Task 4：实现 Reconciler 状态机与 fake Scheduler

**状态：已完成。** Task 4 只完成状态机与持久化正确性；500 习惯/21,000 候选性能预算仍是
紧随其后的 Task 5 硬门，本任务不得以批处理重写提前扩散范围，也不得删除或弱化该性能要求。

**Files:**
- Create: `lib/features/reminders/application/local_notification_scheduler.dart`
- Create: `lib/features/reminders/application/reminder_reconciler.dart`
- Create: `lib/features/reminders/application/reminder_coordination_service.dart`
- Create: `lib/features/reminders/data/drift_reminder_planning_repository.dart`
- Create: `test/features/reminders/application/fake_local_notification_scheduler.dart`
- Create: `test/features/reminders/application/reminder_reconciler_test.dart`
- Create: `test/features/reminders/data/drift_reminder_planning_repository_test.dart`

- [x] **Step 1：写状态机失败测试**

覆盖 planned→scheduled、scheduled→cancel_pending→cancelled、scheduled→fired/suppressed、
注册成功后 DB 写失败、取消失败、旧 revision、逐项失败、exact 降级、128 容量、公平保底、
过期 planned、相同 stable ID 多 revision 取消债务、14 天清理和相同输入零副作用。迁移与
fixture 测试必须断言 v3 包含五张提醒表。

- [x] **Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/application test/features/reminders/data
```

- [x] **Step 3：实现窄 Scheduler 与逐项结果**

接口只接受具体 UTC 计划并提供 capacity、capabilities、schedule、cancel；返回封闭结果码和
actual mode。不得传领域仓储、任意路由或任意 SQL 给平台。

- [x] **Step 4：实现可重入 Reconciler**

每轮捕获 requested generation；先处理 cancel_pending，再生成/比较期望项，再注册预算内项，
最后写 completed generation 和计数。任何平台调用都在 DB 事务外；状态转换在短事务内并带
revision 前置条件。

补偿取消必须先在短事务内按 `(stable_id, schedule_revision)` 写入独立取消债务、把匹配的
当前 `scheduled` 锁为 `cancel_pending`，并原子推进 requested generation，随后才在事务外调用
平台。旧 revision 债务不得覆盖同一 stable ID 的更高 revision 当前投影。平台取消失败或抛错
时保留债务和锁；取消成功或返回 notFound 后由 `markCancelled` 原子删除债务并把匹配投影转为
`cancelled`，数据库失败不得吞掉。`retry_count` 必须同时统计待处理投影和取消债务，按稳定 ID
与 revision 去重。

初始 capability 不可展示或 schedule 期间发生权限/渠道竞态时，本轮必须记录 `partial`，保持
未注册候选为 `planned`，并继续取消已有未来注册。`last_error_code` 只允许
`reconcile_retry/permission_blocked/channel_blocked/payload_invalid/capacity_waiting`，优先级依次为
可重试失败、权限/渠道、非法载荷、容量等待；通知权限关闭优先于渠道关闭。

终态清理仅针对 `scheduled_notifications` 中超过 14 天的历史终态，每批最多 500 条；不得把
`notification_cancellation_debts` 当作历史终态清理。取消债务只允许在平台取消成功或返回
notFound 后删除。

- [x] **Step 5：运行 Task 4 GREEN**

使用 Step 2 命令，并运行 `test/core/database/`。

主流程独立验证：Task 4 application/data 75/75，数据库、合同、迁移和 fixture 104/104，
Task 2 与习惯模块交叉回归 468/468，Task 3、时间和习惯领域交叉回归 171/171；
`flutter analyze --no-pub` 为 0 问题，157 个 Dart 文件格式检查 0 变化，
`git diff --check` 通过。独立规格复审为 `Spec compliant`，代码质量复审未发现新的
P0/P1/P2，Task 4 结论为 `Assessment Ready to merge: Yes`。21,000 候选批量写和性能预算
未在本任务伪装为完成，继续作为 Task 5 的硬门。

### Task 5：验证 trigger、真实数据库闭环与性能预算

**状态：已完成。**

**Files:**
- Create: `test/integration/m4_reminder_planning_flow_test.dart`
- Create: `test/features/reminders/application/reminder_planner_performance_test.dart`
- Modify: `test/features/habits/data/drift_record_repository_test.dart`
- Modify: `test/features/habits/application/habit_transaction_service_test.dart`

- [x] **Step 1：写真实文件数据库集成测试**

从 v2 fixture 升级→保存提醒→规划七日→fake 平台注册→记录达标→断言同事务
cancel_pending→模拟进程重开→取消/重建→撤销仅恢复未来项→删除 owner 后仍可取消系统身份。

- [x] **Step 2：写性能测试**

生成 500 个启用习惯和 21,000 候选；固定查询次数，Planner median ≤250 ms/P95 ≤500 ms，
snapshot ≤500 ms，diff ≤500 ms。测试输出样本数和 profile/debug 环境，禁止只测一次热缓存。

- [x] **Step 3：运行并确认 RED，再最小修复**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/integration/m4_reminder_planning_flow_test.dart \
  test/features/reminders/application/reminder_planner_performance_test.dart
```

- [x] **Step 4：运行相关全回归**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/core/database test/core/settings test/core/time \
  test/features/habits test/features/reminders test/contract test/integration
```

**完成证据：** 真实 v2 文件迁移覆盖配置保存、七日规划、fake 平台注册、达标失效、进程重开、
取消/重建、撤销仅恢复未来项、owner 删除与取消债务重试；跨时区和持久化时钟不前进时，
同 stable ID 的语义变化仍严格递增 revision。快照在一个事务内固定 6 次 SELECT；500 个启用
习惯生成 21,000 候选，主流程复测 Planner P95、snapshot P95、cold diff P95 和预载 21,000
投影的 mixed-state diff P95 均低于 500 ms，diff 固定 3 次 SELECT 且无逐行写。独立复审还发现
并修复了末候选周周日 eligibility 输入缺口，以及 `suppressed/past_due` 吞掉未来高 revision
替代项的问题；最终规格复审为 `Spec compliant`，代码质量复审为
`Assessment Ready to merge: Yes`。

### Task 6：M4A 门禁、复审与状态刷新

**状态：已完成。**

**Files:**
- Modify: `docs/DATA_MODEL.md`
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/REQUIREMENTS_TRACEABILITY.md`
- Modify: `docs/superpowers/plans/2026-08-03-m4-local-reminders-design.md`
- Modify: `tool/quality_gate.sh`（仅在新增测试未被现有门禁覆盖时）

- [x] **Step 1：运行格式、分析和全仓测试**

```bash
bash tool/quality_gate.sh
```

- [x] **Step 2：执行独立规格与代码复审**

使用 `superpowers:requesting-code-review`；重点审迁移回滚、trigger 副作用、状态机竞态、隐私
快照、N+1 和性能证据。修复后重新运行目标与全仓门禁。

- [x] **Step 3：刷新状态但不夸大完成度**

只把 M4A 的计划/代码/自动化按证据更新；M4 总体仍不可达、设备未验证。记录测试数量、命令
和迁移 fixture；不得把 fake Scheduler 记为 Android 通知完成。

- [x] **Step 4：等待用户确认提交**

未经用户明确确认，不执行 `git add`、`git commit` 或 push。若获确认，提交信息必须包含
`Co-authored-by: codex`，且不得暂存无关 `.gstack/`。

**完成证据：** 2026-08-04 主流程运行 `bash tool/quality_gate.sh`，数据库 fixture check、
161 个 Dart 文件格式检查、静态分析、契约 21/21、迁移 15/15、集成 4/4、全仓 800/800、
Debug APK 与 Release Manifest 离线门禁全部通过；`git diff --check` 和纯提醒领域禁用依赖
扫描通过。Debug APK 为 189234619 bytes，SHA-256
`83a0bf1448e5ad689d7bcd844d73030a9a49e04fd2926d2b6f021a7fdf7e26e4`。用户确认后，M4A 与
M4B Task 0～1 的基础实现已统一进入 `ecdda74` 并推送至 `origin/main`；计划与状态随后进入
`7f623c2`。该合并方式不改变 M4A 的独立验证边界。

## 4. M4A 完成条件

- schema v1/v2 均能唯一升级到 v3，失败全回滚，future schema 零写入拒绝；
- 配置、Planner、Reconciler、trigger、generation 和共享 fixture 均有 TDD 证据；
- 500 习惯性能预算通过，无 N+1、无限闹钟或重复设置来源；
- 全仓门禁通过且文档状态准确；
- 尚不宣称系统通知、页面或 Xiaomi 验收完成。
