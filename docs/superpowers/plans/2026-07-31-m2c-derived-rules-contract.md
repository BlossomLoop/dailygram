# M2C 派生规则、迁移与共享契约实施计划

> **执行要求：** M2B 提交并验证通过后执行。使用 `superpowers:test-driven-development` 完成纯规则、fixture 和契约门禁，最后运行 `superpowers:verification-before-completion`。

**目标：** 完成周目标、连续性和历史重算规则，固化可供 Flutter 与未来 Kotlin 网关共享的 schema v1 白名单与金丝雀 fixture，并证明 schema 快照可迁移验证。schema v1 已包含换日配置与小组件绑定，M5 无需先升级数据库。

**架构：** 统计是权威记录与计划的确定性投影，不增加统计表。纯规则接收领域数据，不访问数据库；查询适配器只负责批量取数。共享契约以版本化 JSON 为机器可读权威，Dart 常量由其映射，M5 的 Kotlin 网关必须通过相同 fixture。

**执行状态：** 已完成（2026-08-01，`8669f0d`）。最终门禁为目标测试
268/268、全仓测试 338/338，并通过 Debug APK、契约、fixture、迁移和
Release 合并 Manifest 检查。

---

## 1. 范围边界

### What already exists

- M2A：业务日、单日达标、四表 schema v1、v1 snapshot。
- M2B：按范围读取 schedule/pause/record 的 Repository 和原子写入语义。
- `docs/DATA_MODEL.md`：已确认固定星期只统计应执行日；weekly quota 用连续达标周表达，不伪装成自然日 streak。
- `docs/ARCHITECTURE.md`：已确认统计不维护第二套表，Kotlin 只能访问白名单表/列。

### NOT in scope

- 统计页面和图表：M3/M8 才消费本阶段结果。
- Kotlin SQLite 实现与 AppWidget：M5 交付；本阶段提供其必须遵循的契约和 fixture。
- 提醒重排：M4。
- 纪念日/农历：M6。
- schema v2：没有真实新需求时不制造迁移；只验证 v1 快照和未来迁移入口。
- 缓存统计结果：首版数据量先采用按范围批量读取与内存计算，性能测试不达标再引入缓存。

## 2. 数据流

```text
date range
   |
   v
HabitHistoryReader  -- one batched read per table
   |
   +--> schedule versions
   +--> pauses
   +--> records
   |
   v
DailyRequirementProjector
   |
   +--> weekdays: required-day sequence --> daily streak
   |
   +--> weekly_quota: ISO-like Monday week buckets
                         |
                         v
                 completed-day count
                         |
                         v
                  consecutive weeks

schema v1 ------------> database-contract-v1.json
                              |
                 +------------+------------+
                 v                         v
          Dart contract test       Kotlin M5 contract test
```

## 3. 失败模式

| 路径 | 现实故障 | 测试 | 处理 |
|---|---|---|---|
| 周分桶 | 周日/周一落入错误周 | 跨周 fixture | 固定周一为周起点 |
| quota | 同一天多次写被算多次 | 聚合记录 fixture | 每业务日最多计 1 |
| 连续性 | 未排期/暂停日错误断 streak | 稀疏排期 fixture | 先投影 required dates |
| 历史计划 | 用当前目标重算旧记录 | 多 schedule version fixture | 按业务日解析历史版本 |
| 开放暂停 | 无限展开导致内存问题 | 有界范围测试 | 只投影请求区间 |
| 大历史 | 每天单独 SQL 查询 | 查询计数与 10 年结果测试 | 每表一次范围查询；耗时仅诊断 |
| 契约漂移 | Dart schema 改了但白名单未改 | contract test | CI 失败 |
| 未来 schema | 旧 reader 尝试写入 | future-version fixture | 明确拒绝 |

## 4. 测试覆盖图

```text
[DailyRequirementProjector]
  ├── weekdays selected/unselected ---------------- [UNIT ★★★]
  ├── paused/open pause ---------------------------- [UNIT ★★★]
  ├── preserve but exclude off-schedule records ---- [UNIT ★★★]
  ├── schedule version boundary -------------------- [UNIT ★★★]
  └── bounded empty range -------------------------- [UNIT ★★★]
[WeeklyQuotaCalculator]
  ├── 0/target/over-target completed days ---------- [UNIT ★★★]
  ├── duplicate same-day source rows --------------- [UNIT ★★★]
  ├── Sunday -> Monday boundary -------------------- [UNIT ★★★]
  ├── one target version per Monday week ----------- [UNIT ★★★]
  ├── effective target reduced by paused days ------- [UNIT ★★★]
  ├── fully paused week is skipped ----------------- [UNIT ★★★]
  └── partial current week -------------------------- [UNIT ★★★]
[ContinuityCalculator]
  ├── fixed weekdays streak ------------------------ [UNIT ★★★]
  ├── skip non-required/paused --------------------- [UNIT ★★★]
  ├── weekly quota streak -------------------------- [UNIT ★★★]
  ├── failure resets sequence ---------------------- [UNIT ★★★]
  └── historical target change --------------------- [UNIT ★★★]
[HistoryProjectionService]
  ├── empty history -------------------------------- [INTEGRATION ★★★]
  ├── batched table reads -------------------------- [INTEGRATION ★★★]
  └── recompute affected bounded range ------------- [INTEGRATION ★★★]
[Database contract]
  ├── schema v1 tables/columns/types/PK ------------ [CONTRACT ★★★]
  ├── whitelist excludes destructive access -------- [CONTRACT ★★★]
  ├── golden fixture parity ------------------------ [CONTRACT ★★★]
  └── current/future schema gate ------------------- [CONTRACT ★★★]
```

## 5. 实施任务

### Task 1：建立版本化金丝雀 fixture

**Files**

- Create: `test/fixtures/habits/history_cases_v1.json`
- Create: `test/fixtures/habits/history_cases_loader.dart`
- Create: `test/fixtures/habits/history_cases_loader_test.dart`

**RED**

1. 定义并加载上海 00:00、上海 04:00、纽约 DST、手动换时区、周日跨周一案例。
2. 包含 weekdays/quota、目标版本切换、闭合/开放暂停、同日重复输入。
3. 非法或未来 fixture version 必须拒绝。

**GREEN**

1. fixture 使用稳定字段、UTC 毫秒字符串和明确 IANA/offset。
2. loader 只负责格式校验与领域对象映射，不包含计算规则。

### Task 2：以 TDD 实现每日要求投影

**Files**

- Create: `test/features/habits/domain/daily_requirement_projector_test.dart`
- Create: `lib/features/habits/domain/daily_requirement_projector.dart`

**RED**

1. 固定星期、未选日期、暂停日期、计划版本边界。
2. 空范围、单日范围、开放 pause 在有界查询内的行为。
3. 非执行日和暂停日即使存在历史记录，也不进入完成率、连续性或 quota。
4. 计划缺口和重叠显式失败。

**GREEN**

1. 投影器为纯函数，只在传入范围内生成结果。
2. 输出包含业务日、是否 required、目标和解释来源，便于测试与未来 UI。

### Task 3：以 TDD 实现 Weekly Quota

**Files**

- Create: `test/features/habits/domain/weekly_quota_calculator_test.dart`
- Create: `lib/features/habits/domain/weekly_quota_calculator.dart`

**RED**

1. target 1/7、刚好、超额、未达标。
2. 同一天最多计一次。
3. 周一开始、周日结束和跨年周边界。
4. 当前未结束周明确标记 provisional，不提前判定 streak 失败。
5. quota 版本只能在周一切换，同周解析出多个目标时视为数据损坏。
6. 有效目标为配置目标与本周可用天数的较小值；整周暂停输出 skipped。

**GREEN**

1. 周 key 使用 `BusinessDate` 的周一日期，不依赖 locale。
2. 输出完成天数、目标天数、是否达标、是否完整周。

### Task 4：以 TDD 实现连续性

**Files**

- Create: `test/features/habits/domain/continuity_calculator_test.dart`
- Create: `lib/features/habits/domain/continuity_calculator.dart`

**RED**

1. weekdays 连续 required-day streak，跳过未排期和暂停。
2. quota 连续达标周，不用自然日表示。
3. 缺失/未达标断开，未来日期不参与。
4. 历史 schedule 版本切换后使用当时目标。
5. quota 整周暂停时跳过该周，不增加也不断开连续周。

**GREEN**

1. 用 `DailyRequirementProjector` 输出作为唯一输入，避免重复 schedule/pause 判断。
2. weekdays 和 quota 结果用不同类型表达，禁止混淆单位。

### Task 5：实现批量历史读取与重算服务

**Files**

- Create: `test/features/habits/application/history_projection_service_test.dart`
- Create: `lib/features/habits/application/history_projection_service.dart`
- Modify: `lib/features/habits/domain/schedule_repository.dart`
- Modify: `lib/features/habits/domain/pause_repository.dart`
- Modify: `lib/features/habits/domain/record_repository.dart`
- Modify: corresponding Drift repository files under `lib/features/habits/data/`

**RED**

1. 空历史、单计划、多计划、暂停和记录组合。
2. 验证一次计算每张表最多一次范围查询，禁止逐日 N+1。
3. 修改某日起的 schedule 后只重算调用方请求的受影响范围。

**GREEN**

1. Repository 提供最小批量 range API。
2. 服务一次取数后按日期归并并调用纯规则。
3. 不存统计表，不加入缓存。

### Task 6：固化共享数据库契约

**Files**

- Create: `docs/contracts/database-contract-v1.json`
- Create: `docs/contracts/DATABASE_CONTRACT.md`
- Create: `test/contract/database_contract_test.dart`
- Create: `lib/core/database/database_contract.dart`

**RED**

1. JSON 声明 schema version、minimum reader、metadata singleton ID、数据库文件名、busy timeout、允许的表/列/动作。
2. Dart 测试把真实 Drift schema 与 JSON 的表、字段、类型、PK、nullable 对比。
3. 验证 Kotlin 白名单只允许：
   - 查询今日习惯投影所需字段；
   - 查询单习惯当前记录；
   - 在同一事务中登记 `habit_record_operations` 并原子 UPSERT `habit_records`；
   - 读取 `app_settings` 的换日分钟；
   - 读取对应 `widget_bindings`；
   - 读取 schema metadata。
4. 验证禁止修改 habit/schedule/pause、批量删除和迁移。

**GREEN**

1. `database_contract.dart` 只暴露版本和白名单常量，不复制完整 schema。
2. JSON 是跨语言测试输入；M5 Kotlin 网关必须加载同一 fixture 做 instrumentation contract test。
3. 文档写清 `effective_until` 不含、pause ends_on 含、operation ID 去重、UPSERT 字段与 schema mismatch 行为。

### Task 7：完成 migration 与 future-version 门禁

**Files**

- Modify: `test/core/database/migration_test.dart`
- Create: `test/fixtures/database/schema_v1.sqlite`
- Create: `test/fixtures/database/future_schema.sqlite`
- Modify: `docs/contracts/DATABASE_CONTRACT.md`

**RED**

1. 从冻结的 v1 SQLite fixture 打开并验证所有数据保持。
2. current reader 打开 future schema fixture 时拒绝业务写入。
3. schema metadata 缺失、`singleton_id != 1` 或版本损坏时明确失败。

**GREEN**

1. fixture 由确定性工具脚本生成，不包含个人数据。
2. v1 当前无迁移 SQL；测试框架为未来 v1 → v2 保留真实入口。
3. 不在 Kotlin 侧执行迁移。

### Task 8：性能与回归门禁

**Files**

- Create: `test/features/habits/application/history_projection_performance_test.dart`
- Modify: `tool/quality_gate.sh`
- Modify: `README.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`

**RED**

1. 生成单习惯 10 年、每日一条记录的本地测试数据。
2. 硬断言每张表最多一次范围查询，禁止逐日 SQL，并验证 10 年结果正确。
3. 记录预热后的墙钟耗时作为诊断信息，但不设置跨机器硬阈值。

**GREEN**

1. 如实现已达标，不加入缓存。
2. 将 contract/migration 测试纳入质量门禁。
3. 性能测试只以查询次数、算法规模和结果正确性阻断提交，耗时退化先作为人工诊断。
4. 更新 M2 完成状态和后续 M3/M5 消费边界。

**验证**

```bash
flutter test test/features/habits/
flutter test test/contract/
flutter test test/core/database/migration_test.dart
tool/quality_gate.sh
git diff --check
```

## 6. 执行策略

```text
Lane A: fixtures -> pure projection -> quota -> continuity
Lane B: contract JSON -> schema contract test
                 \       /
                  \     /
           history service + migration gate
```

逻辑上 A/B 可并行，但两条线都会修改共享测试 fixture、Repository 接口和文档。当前单工作区执行采用串行顺序，避免契约尚未稳定时产生合并冲突。

## 7. Implementation Tasks

- [x] **T1 (P1, human: ~2h / Codex: ~25min)** — Fixtures — 建立跨时区、跨周和历史版本金丝雀样例
- [x] **T2 (P1, human: ~4h / Codex: ~50min)** — Domain — 完成每日投影、quota 和连续性纯规则
- [x] **T3 (P1, human: ~3h / Codex: ~40min)** — Application — 实现无 N+1 的批量历史投影服务
- [x] **T4 (P1, human: ~3h / Codex: ~40min)** — Contract — 固化 schema v1 机器契约和 future-version gate
- [x] **T5 (P1, human: ~1h / Codex: ~15min)** — Verification — 运行性能、迁移、契约和 Android 全量门禁

## GSTACK REVIEW REPORT

| Review | Trigger | Why | Runs | Status | Findings |
|---|---|---|---:|---|---|
| CEO Review | scope challenge | 控制 M2 规模 | 1 | CLEAR | 派生统计与基础持久化分离 |
| Outside Voice | independent plan challenge | 独立检查遗漏 | 1 | CLEAR | quota、暂停、契约和性能问题均已折入 |
| Eng Review | `gstack-plan-eng-review` | 架构、代码、测试、性能 | 1 | CLEAR | 8 个问题，0 个未解决，0 个静默失败 |
| Design Review | — | 本阶段无 UI | 0 | NOT REQUIRED | — |
| DX Review | — | 无外部开发者接口 | 0 | NOT REQUIRED | — |

- **Architecture:** quota 每周只有一个周一版本；暂停缩减可用目标；整周暂停从连续周中跳过。
- **Code Quality:** 统计只由权威表投影，不引入统计表或缓存；共享 JSON 契约保持跨语言边界显式。
- **Tests:** 覆盖历史非执行日、暂停、周边界、版本切换、future schema 和 Kotlin 白名单。
- **Performance:** 查询次数与 10 年结果为硬门禁，墙钟耗时只作诊断。
- **Parallelization:** 逻辑上 fixture/规则和契约可并行；当前单工作区串行以避免共享接口冲突。
- **NOT in scope:** UI、Kotlin SQLite 实现、提醒、纪念日、真实 schema v2。
- **VERDICT:** ENG CLEARED — ready after M2B passes.

NO UNRESOLVED DECISIONS
