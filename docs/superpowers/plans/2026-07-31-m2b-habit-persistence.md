# M2B 习惯持久化与事务实施计划

> **执行要求：** M2A 提交并验证通过后执行。使用 `superpowers:test-driven-development`；每个仓储或事务行为必须先由失败测试定义。

**目标：** 在 schema v1 上实现习惯、计划版本、暂停和记录的 Repository，以及保证原子性、幂等性和历史语义的事务服务。

**架构：** Domain 定义 Repository 接口和命令；Data 层用 Drift 实现。跨表写入只经过 `HabitTransactionService`，从而集中管理计划区间、暂停区间、当日目标解析、记录 UPSERT 和删除级联。

**执行状态：** 已完成（2026-08-01，`66096a9`）。Repository、事务服务、
回滚测试和 Android 门禁证据已同步到 `README.md` 与 `docs/DELIVERY_STATUS.md`。

---

## 1. 范围边界

### What already exists

- M2A 的领域实体和编码器：直接复用，不让 Drift 数据类泄漏到 Domain。
- M2A 的 `AppDatabase`、约束、索引和连接配置：Repository 只注入数据库实例。
- `AppFailure`：已有 validation/storage 等 UI 安全失败边界；本阶段补充 notFound/conflict，并在事务退出后统一转换。

### NOT in scope

- 页面、ViewModel 和 Riverpod provider：M3 才接入 UI。
- 周目标完成度与连续性统计：M2C 交付。
- Kotlin 小组件写入：M5 复用本阶段定义的 UPSERT 语义。
- 提醒副作用：M4 才在事务成功后协调本地通知。
- 软删除或撤销栈：首版按已确认的 archive/delete 语义实现，不增加未要求的历史系统。

## 2. 数据流

```text
Command
  |
  v
HabitTransactionService
  ├── validate domain invariants
  ├── begin SQLite transaction
  │     ├── HabitRepository
  │     ├── ScheduleRepository
  │     ├── PauseRepository
  │     └── RecordRepository
  ├── commit or throw typed internal failure -> rollback
  └── outside transaction: map once -> AppFailure

Record command
  ├── today quick action
  │     ├── resolve business date and effective schedule
  │     ├── reject paused/archived/not-required date
  │     └── atomic set/toggle/increment
  └── history edit
        ├── accept any historical business date
        ├── upsert/edit/zero/delete record
        └── keep non-required/paused records out of statistics
```

## 3. 失败模式

| 路径 | 现实故障 | 测试 | 用户可见语义 |
|---|---|---|---|
| 创建习惯 | habit 成功、首个 schedule 失败 | 强制第二步失败并断言回滚 | 明确存储失败，无半成品 |
| 错误传播 | Repository 吞掉异常导致半事务提交 | 每个跨表动作注入中途失败 | 内部异常触发回滚，边界统一映射 |
| 修改计划 | 新区间与旧区间重叠 | 边界/重叠矩阵 | 明确冲突，原计划不变 |
| 修改 quota | 周中生效造成一周两个目标 | 周一/周中/已有记录测试 | 归一到合法周一或明确冲突 |
| 暂停 | 开放区间与后续区间重叠 | 开放/闭合区间矩阵 | 明确冲突 |
| 历史记录 | 非执行日/暂停日补录被误拒绝 | 任意历史日期 upsert/edit/delete | 保留记录，由统计投影排除 |
| 记录动作 | 相同 Android Intent 被系统重投 | operation ID 重投与双连接测试 | 回执去重，记录值只改变一次 |
| 当日目标解析 | schema 有缺口/多条生效 | 缺失和重复 fixture | 拒绝写入，不猜目标 |
| 删除 | 子表残留 | 级联集成测试 | 单事务完成或完全回滚 |
| SQLite busy | 小组件同时持锁 | busy/locked 映射测试 | 可重试存储失败，不吞错 |

## 4. 测试覆盖图

```text
[HabitRepository]
  ├── create/get/list/update/archive/delete -------- [INTEGRATION ★★★]
  ├── duplicate/missing/invalid -------------------- [INTEGRATION ★★★]
  └── stable sort order ---------------------------- [INTEGRATION ★★★]
[ScheduleRepository]
  ├── active schedule at boundary ------------------ [INTEGRATION ★★★]
  ├── close previous + add future ------------------ [INTEGRATION ★★★]
  └── overlap/gap/multiple active ------------------ [INTEGRATION ★★★]
[PauseRepository]
  ├── closed/open pause ---------------------------- [INTEGRATION ★★★]
  └── overlap/adjacent boundary -------------------- [INTEGRATION ★★★]
[RecordRepository]
  ├── insert/update/delete/read range -------------- [INTEGRATION ★★★]
  ├── idempotent UPSERT ---------------------------- [INTEGRATION ★★★]
  ├── idempotent operation receipt ---------------- [INTEGRATION ★★★]
  ├── two-connection atomic increment -------------- [INTEGRATION ★★★]
  ├── historical non-required/paused date ---------- [INTEGRATION ★★★]
  └── source/timezone/audit fields ----------------- [INTEGRATION ★★★]
[HabitTransactionService]
  ├── create habit + initial schedule -------------- [INTEGRATION ★★★]
  ├── edit future schedule atomically -------------- [INTEGRATION ★★★]
  ├── record + recompute completion ---------------- [INTEGRATION ★★★]
  ├── pause/resume --------------------------------- [INTEGRATION ★★★]
  └── archive/delete + rollback -------------------- [INTEGRATION ★★★]
```

## 5. 实施任务

### Task 1：定义 Repository 契约

**Files**

- Create: `test/features/habits/domain/habit_repository_contract_test.dart`
- Modify: `test/core/errors/app_failure_test.dart`
- Modify: `lib/core/errors/app_failure.dart`
- Create: `lib/core/errors/transaction_failure.dart`
- Create: `lib/features/habits/domain/habit_repository.dart`
- Create: `lib/features/habits/domain/schedule_repository.dart`
- Create: `lib/features/habits/domain/pause_repository.dart`
- Create: `lib/features/habits/domain/record_repository.dart`

**RED**

1. 用内存 fake 验证接口可表达 create/get/list/update/archive/delete、按日期解析计划、暂停判断、按日期范围取记录。
2. 测试 `AppFailure.notFound` 与 `AppFailure.conflict` 保持稳定 code 和 UI 安全文案。
3. 测试内部 validation/notFound/conflict/storage 异常只在事务退出后映射。

**GREEN**

1. 接口只暴露领域类型。
2. 写入 API 接收明确命令对象，不用可空参数堆叠表达多种动作。
3. Repository 失败时抛封闭的 `TransactionFailure`，不返回部分成功、不在内部转换为 `AppFailure`。
4. Application Service 用单一 mapper 在 `AppDatabase.transaction` 退出后转换失败。
5. 不加入当前 UI 未使用的分页、搜索和标签接口。

### Task 2：实现映射器与 Habit Repository

**Files**

- Create: `test/features/habits/data/drift_habit_repository_test.dart`
- Create: `lib/features/habits/data/habit_row_mapper.dart`
- Create: `lib/features/habits/data/drift_habit_repository.dart`

**RED**

1. CRUD、稳定排序、状态变更、重复 ID、缺失 ID。
2. 非法数据库编码通过 fixture 触发映射失败。

**GREEN**

1. 映射集中在单一 mapper，不在查询方法重复 switch。
2. Drift 异常统一转为内部 `TransactionFailure.storage` 并继续抛出，以保证外层事务回滚；仅 Application Service 转为 `AppFailure`。

### Task 3：实现 Schedule Repository

**Files**

- Create: `test/features/habits/data/drift_schedule_repository_test.dart`
- Create: `lib/features/habits/data/drift_schedule_repository.dart`

**RED**

1. `effective_from` 含、`effective_until` 不含的边界。
2. weekdays/quota 两类数据校验。
3. 完全重叠、部分重叠、包围、开放结尾和合法相邻区间。
4. 解析到 0 条或多条计划时显式失败。
5. weekly quota 只允许周一边界；weekdays 允许任意未来业务日。

**GREEN**

1. 用单一 overlap 查询实现区间验证。
2. 修改未来计划在同一事务中关闭旧区间并插入新区间。
3. quota 修改默认从下一个周一生效；若当前业务日是周一且本周无记录，允许当天生效。

### Task 4：实现 Pause Repository

**Files**

- Create: `test/features/habits/data/drift_pause_repository_test.dart`
- Create: `lib/features/habits/data/drift_pause_repository.dart`

**RED**

1. `starts_on`/`ends_on` 都包含的边界。
2. 开放暂停、闭合暂停、相邻但不重叠、所有重叠形态。
3. 某业务日是否暂停。
4. 查询指定周内未暂停且位于习惯有效期内的可用天数。

**GREEN**

1. 复用通用日期区间比较辅助函数，避免与 schedule 复制逻辑。
2. Repository 不自行改变 habit status；跨表状态由事务服务协调。

### Task 5：实现 Record Repository 与 UPSERT

**Files**

- Create: `test/features/habits/data/drift_record_repository_test.dart`
- Create: `lib/features/habits/data/drift_record_repository.dart`

**RED**

1. 同一 `(habit_id,business_date)` 首次插入和重复更新。
2. 验证 `created_at_utc` 保持、`updated_at_utc` 更新。
3. 验证 app/widget/import 编码、时区 ID、offset、非负值。
4. 按日期范围排序读取和按主键删除。
5. 固定星期非执行日和暂停日允许保存、修改、归零及删除历史记录。
6. 同一 `operation_id` 重投不改变数值，两个不同 ID 各应用一次。
7. 两个独立 SQLite 连接并发增量不丢更新、不重复应用。

**GREEN**

1. 使用 SQLite 原子 UPSERT，不先查后写。
2. 保持主键和 created timestamp，更新值、完成状态、时区、offset、来源和 updated timestamp。

### Task 6：以 TDD 实现创建/编辑事务

**Files**

- Create: `test/features/habits/application/habit_transaction_service_test.dart`
- Create: `lib/features/habits/application/habit_commands.dart`
- Create: `lib/features/habits/application/habit_transaction_service.dart`

**RED**

1. 创建 habit + 初始 schedule 全部成功。
2. 第二次写入失败时 habit 和 schedule 都不存在。
3. 编辑名称/样式不改历史 schedule。
4. weekdays 修改从指定未来业务日起生效；quota 修改遵循周一边界。
5. 分别注入 validation/notFound/conflict/storage，验证事务完全回滚且返回对应 `AppFailure`。
6. 周一无记录可当天修改 quota；周一已有记录或周中修改只能选择下周一。

**GREEN**

1. 所有跨表动作包在 `AppDatabase.transaction`。
2. `try/catch` 包围整个 transaction 调用，而不是放在事务闭包内部；映射前必须先完成回滚。
3. 时间和 ID 通过依赖注入提供，测试不得依赖系统时钟或随机值。

### Task 7：以 TDD 实现暂停/恢复事务

**Files**

- Modify: `test/features/habits/application/habit_transaction_service_test.dart`
- Modify: `lib/features/habits/application/habit_commands.dart`
- Modify: `lib/features/habits/application/habit_transaction_service.dart`

**RED**

1. 暂停写入区间并把 habit 状态设为 paused。
2. 恢复关闭唯一开放暂停并把状态设为 active。
3. 无开放暂停、多个开放暂停、区间冲突全部拒绝且回滚。

**GREEN**

1. 状态与 pause 区间在同一事务修改。
2. archived habit 不允许暂停、恢复或记录。

### Task 8：以 TDD 实现今日快捷动作与历史记录事务

**Files**

- Modify: `test/features/habits/application/habit_transaction_service_test.dart`
- Modify: `lib/features/habits/application/habit_commands.dart`
- Modify: `lib/features/habits/application/habit_transaction_service.dart`

**RED**

1. 今日快捷动作解析 schedule；paused、archived、未开始、非执行日和计划缺失/重复时拒绝。
2. 历史编辑允许任意已过去或当前业务日，包括固定星期非执行日和暂停日。
3. 历史编辑支持 upsert、修改、归零和删除；未来业务日仍拒绝。
4. 非执行日/暂停日记录正常保存，但完成状态为 false，M2C 统计投影必须排除。
5. set 命令按绝对值天然幂等；toggle/increment 必须携带 UUID `operation_id`。
6. 同一 operation 重投返回已提交结果，不再次改变数值；不同 operation 各应用一次。
7. 失败时操作回执和记录值都不改变。

**GREEN**

1. `TodayRecordCommand` 与 `HistoricalRecordCommand` 分开建模，避免把排期限制错误施加到补录。
2. `setValue`、`incrementValue` 与 `deleteHistoricalRecord` 使用明确命令。
3. toggle/increment 在同一 SQLite 事务中先 `INSERT` operation receipt，再使用原子 SQL 更新；回执冲突立即返回当前记录。
4. 不执行应用层先读后写；Flutter 与未来 Kotlin 使用相同 SQL 语义。
5. 持久化使用 M2A 的达标规则；非 required 日期固定写入 `is_complete=false`。

### Task 9：以 TDD 实现 archive/delete

**Files**

- Modify: `test/features/habits/application/habit_transaction_service_test.dart`
- Modify: `lib/features/habits/application/habit_transaction_service.dart`

**RED**

1. archive 保留 schedule/records/pauses 且拒绝后续记录。
2. delete 级联删除所有子行。
3. 注入中途失败后全部恢复。

**GREEN**

1. archive 只更新状态。
2. delete 使用单事务和 FK cascade，不手写四套循环删除。

### Task 10：M2B 完整门禁

**Files**

- Modify: `README.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`

**验证**

```bash
dart run build_runner build --delete-conflicting-outputs
flutter test test/features/habits/
tool/quality_gate.sh
git diff --check
```

## 6. 执行策略

Sequential implementation, no parallelization opportunity。四个 Repository 共享 `AppDatabase`、映射器和生成代码，事务服务依赖全部 Repository；串行执行能维持小步红绿重构并避免 schema/生成文件冲突。

## 7. Implementation Tasks

- [x] **T1 (P1, human: ~2h / Codex: ~20min)** — Contracts — 定义最小 Repository 与错误契约
- [x] **T2 (P1, human: ~5h / Codex: ~60min)** — Persistence — 实现四个 Drift Repository 和边界测试
- [x] **T3 (P1, human: ~5h / Codex: ~70min)** — Transactions — 实现创建、编辑、暂停、记录、归档和删除原子语义
- [x] **T4 (P1, human: ~1h / Codex: ~15min)** — Verification — 运行生成器、Repository 测试和完整 Android 门禁

## GSTACK REVIEW REPORT

| Review | Trigger | Why | Runs | Status | Findings |
|---|---|---|---:|---|---|
| CEO Review | scope challenge | 控制 M2 规模 | 1 | CLEAR | 持久化与派生统计分阶段 |
| Outside Voice | independent plan challenge | 独立检查遗漏 | 1 | CLEAR | 补录、重投、事务和 quota 问题均已折入 |
| Eng Review | `gstack-plan-eng-review` | 架构、代码、测试、性能 | 1 | CLEAR | 8 个问题，0 个未解决，0 个静默失败 |
| Design Review | — | 本阶段无 UI | 0 | NOT REQUIRED | — |
| DX Review | — | 无外部开发者接口 | 0 | NOT REQUIRED | — |

- **Architecture:** 今日快捷动作与历史编辑分流；非幂等动作使用 operation ID；事务外统一映射失败。
- **Code Quality:** Repository 只暴露领域类型，内部异常封闭，跨表写入只经过 transaction service。
- **Tests:** 增加历史 upsert/edit/delete、双连接并发、广播重投、回滚和 quota 周一边界测试。
- **Failure modes:** 所有跨表失败均有回滚测试；无未测试且静默的失败路径。
- **Parallelization:** 串行；四个 Repository 共享数据库和生成文件，transaction service 依赖它们。
- **NOT in scope:** UI、提醒副作用和 Kotlin 网关继续留在 M3/M4/M5。
- **VERDICT:** ENG CLEARED — ready after M2A passes.

NO UNRESOLVED DECISIONS
