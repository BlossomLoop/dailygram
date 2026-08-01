# M2A 领域与数据库基础实施计划

> **执行要求：** 使用 `superpowers:test-driven-development` 按任务逐项执行；每个行为先写失败测试，再写最小实现。完成后使用 `superpowers:verification-before-completion` 跑完整门禁。

**目标：** 建立习惯领域模型、业务日/达标纯规则和 SQLite schema v1，为后续仓储与 Android 小组件共享数据库契约提供唯一、可测试的基础。

**架构：** Domain 只包含普通 Dart 类型和纯规则，不依赖 Drift、Riverpod 或平台插件。Data 层使用 Drift 管理 SQLite schema，移动端连接配置集中在一个工厂中。M2A 建立四个 M2 业务核心表、非幂等动作回执表、app settings、widget bindings 和 schema 元数据，不提前实现仓储或 UI。

**依赖：** Flutter 3.44.8、Dart 3.12.2、Drift、drift_flutter、timezone、uuid；开发依赖 drift_dev、build_runner。

**执行状态：** 已完成（2026-07-31，`c59d017`）。领域、数据库、迁移和
Android 门禁证据已同步到 `README.md` 与 `docs/DELIVERY_STATUS.md`。

---

## 1. 范围边界

### What already exists

- `lib/core/errors/app_failure.dart`：已有用户安全的错误边界，数据库初始化失败继续复用该类型，不新增第二套错误体系。
- `docs/DATA_MODEL.md`：已确认 ID、时间、数值精度、四张核心表及约束，是本计划的 schema 权威输入。
- `docs/ARCHITECTURE.md`：已确认 Domain → Data → Service 分层、SQLite 唯一权威来源、WAL/短事务/有限 busy timeout。
- `tool/quality_gate.sh`：已有格式化、分析、测试、Android Debug 构建门禁；M2A 直接扩展，不重建脚本。

### NOT in scope

- Repository、事务用例和 CRUD：属于 M2B，避免 schema 与业务编排同时膨胀。
- 周目标与连续性统计：属于 M2C，M2A 只提供单日达标规则。
- Android 小组件数据库网关和 UI：属于 M5；本阶段建立 `app_settings`、`widget_bindings` 基础表并固定可共享 schema。
- 提醒、纪念日、备份、应用锁和 UI：分别由后续里程碑交付。
- 人造 v0 → v1 迁移：v1 是首个正式 schema；本阶段生成 v1 快照和迁移测试框架，不伪造不存在的历史版本。

## 2. 目标结构

```text
DateTime(UTC) + IANA timezone + rollover minute
                    |
                    v
         BusinessDateCalculator
                    |
                    v
        BusinessDate(YYYY-MM-DD)
                    |
         +----------+----------+
         |                     |
         v                     v
 HabitScheduleVersion      HabitPause
         |                     |
         +----------+----------+
                    |
                    v
            AttainmentRule

Domain types/rules                Data
-----------------                ----------------------
no Drift imports        -------> Drift tables + AppDatabase
no plugin imports                schema v1 + PRAGMAs
```

依赖方向固定为 `data -> domain`；领域层不得导入 `package:drift`。

## 3. 失败模式

| 路径 | 现实故障 | 测试 | 处理 |
|---|---|---|---|
| 业务日计算 | 04:00 前错误归到当天 | DST/边界参数化测试 | 纯函数返回明确日期 |
| 时区解析 | IANA ID 不存在 | 非法时区测试 | 返回 `AppFailure.validation`，不静默退回 UTC |
| schema 创建 | 外键未启用 | PRAGMA 集成测试 | 打开数据库时强制设置 |
| 并发准备 | journal mode 不是 WAL | 文件数据库 PRAGMA 测试 | 初始化失败，不以 DELETE 模式继续 |
| 广播重投 | 同一 increment/toggle 被应用两次 | operation ID 重投测试 | 回执插入与记录更新同事务 |
| 约束写入 | 非法状态或负数进入表 | 每项 CHECK 约束测试 | SQLite 拒绝写入并由 Data 层转换错误 |
| 生成代码漂移 | 修改表后未运行 build_runner | `dart run build_runner build --delete-conflicting-outputs` + analyze | 门禁失败 |

## 4. 测试覆盖图

```text
CODE PATHS                                         TEST TYPE
[BusinessDate.parse]
  ├── valid YYYY-MM-DD -------------------------- [UNIT ★★★]
  ├── invalid format/date ------------------------ [UNIT ★★★]
  └── compare/addDays ---------------------------- [UNIT ★★★]
[BusinessDateCalculator.fromUtc]
  ├── rollover 00:00 ----------------------------- [UNIT ★★★]
  ├── before/at/after 04:00 ---------------------- [UNIT ★★★]
  ├── DST spring/fall ---------------------------- [UNIT ★★★]
  ├── timezone change ---------------------------- [UNIT ★★★]
  └── invalid timezone/minute -------------------- [UNIT ★★★]
[AttainmentRule]
  ├── paused date -------------------------------- [UNIT ★★★]
  ├── boolean threshold -------------------------- [UNIT ★★★]
  └── count/number/duration threshold ------------ [UNIT ★★★]
[AppDatabase.open]
  ├── creates schema v1 -------------------------- [INTEGRATION ★★★]
  ├── foreign_keys/WAL/busy_timeout -------------- [INTEGRATION ★★★]
  ├── all CHECK/FK/cascade constraints ----------- [INTEGRATION ★★★]
  ├── operation receipt uniqueness --------------- [INTEGRATION ★★★]
  ├── default rollover setting -------------------- [INTEGRATION ★★★]
  ├── widget binding kind/habit constraints ------- [INTEGRATION ★★★]
  └── indexes/schema_metadata -------------------- [INTEGRATION ★★★]

COVERAGE TARGET: every branch above has happy, boundary and error assertions.
```

## 5. 实施任务

### Task 1：锁定依赖与生成流程

**Files**

- Modify: `pubspec.yaml`
- Modify: `pubspec.lock`
- Modify: `.gitignore`

**步骤**

1. 运行 `flutter pub add drift drift_flutter timezone uuid`。
2. 运行 `flutter pub add --dev drift_dev build_runner`。
3. 确认依赖解析未引入网络、统计或广告 SDK。
4. 仅在 Drift 生成物需要时调整 `.gitignore`；`app_database.g.dart` 纳入版本控制。
5. 运行 `flutter pub get`，记录实际锁定版本，不在计划中猜版本。

**验证**

```bash
flutter pub deps
flutter analyze --no-pub
```

### Task 2：以 TDD 建立业务日期值对象

**Files**

- Create: `test/core/time/business_date_test.dart`
- Create: `lib/core/time/business_date.dart`

**RED**

1. 测试合法解析、闰年、非法格式、非法日期。
2. 测试比较、相等、hash、`addDays` 和稳定 `YYYY-MM-DD` 序列化。
3. 运行 `flutter test test/core/time/business_date_test.dart`，确认因实现缺失而失败。

**GREEN**

1. 实现不可变 `BusinessDate`，构造时完成日历合法性验证。
2. 不接受隐式本地 `DateTime`；所有转换必须由调用方明确。
3. 仅实现测试要求的 API。

**验证**

```bash
flutter test test/core/time/business_date_test.dart
```

### Task 3：以 TDD 建立业务日计算

**Files**

- Create: `test/core/time/business_date_calculator_test.dart`
- Create: `lib/core/time/business_date_calculator.dart`
- Modify: `lib/main.dart`

**RED**

1. 覆盖换日分钟 `0`、`239/240/241`、非法 `<0`/`>1439`。
2. 使用固定 UTC 输入与 IANA 时区覆盖 `Asia/Shanghai`、`America/New_York` 的 DST 跳变。
3. 覆盖同一 UTC 时间在切换时区后的业务日差异和周日跨周一。

**GREEN**

1. App 启动时只初始化一次 timezone 数据。
2. 计算器接收 UTC 时间、IANA ID 和换日分钟，返回 `BusinessDate`。
3. 非法时区/参数走显式失败，不回退系统默认时区。

**验证**

```bash
flutter test test/core/time/business_date_calculator_test.dart
```

### Task 4：以 TDD 建立领域枚举与实体

**Files**

- Create: `test/features/habits/domain/habit_models_test.dart`
- Create: `lib/features/habits/domain/habit.dart`
- Create: `lib/features/habits/domain/habit_schedule_version.dart`
- Create: `lib/features/habits/domain/habit_record.dart`
- Create: `lib/features/habits/domain/habit_pause.dart`

**RED**

1. 覆盖 `recordType`、`status`、`scheduleKind`、`writeSource` 的稳定数据库编码。
2. 覆盖名称、目标、步长、排序、日期区间、weekday mask 和 quota 的边界。
3. 覆盖值对象相等性和不可变更新。

**GREEN**

1. 使用显式枚举编解码，不依赖 `enum.name` 作为持久化契约。
2. 实体构造器只维护领域不变量，不包含 Drift 类型。
3. 复用 `BusinessDate`，所有 milli 数值使用 Dart `int`。

**验证**

```bash
flutter test test/features/habits/domain/habit_models_test.dart
```

### Task 5：以 TDD 建立单日达标规则

**Files**

- Create: `test/features/habits/domain/attainment_rule_test.dart`
- Create: `lib/features/habits/domain/attainment_rule.dart`

**RED**

1. 覆盖完成型阈值 1000。
2. 覆盖 count/number/duration 使用当日计划目标。
3. 覆盖暂停日无要求、负值拒绝、刚好达标和超额达标。

**GREEN**

1. 实现无 I/O 的纯函数。
2. 返回包含 `isRequired` 与 `isComplete` 的明确结果，避免用 `null` 表达暂停。

**验证**

```bash
flutter test test/features/habits/domain/attainment_rule_test.dart
```

### Task 6：以 TDD 建立 Drift schema v1

**Files**

- Create: `test/core/database/app_database_schema_test.dart`
- Create: `lib/core/database/tables/habits_table.dart`
- Create: `lib/core/database/tables/habit_schedule_versions_table.dart`
- Create: `lib/core/database/tables/habit_records_table.dart`
- Create: `lib/core/database/tables/habit_record_operations_table.dart`
- Create: `lib/core/database/tables/habit_pauses_table.dart`
- Create: `lib/core/database/tables/app_settings_table.dart`
- Create: `lib/core/database/tables/widget_bindings_table.dart`
- Create: `lib/core/database/tables/schema_metadata_table.dart`
- Create: `lib/core/database/app_database.dart`
- Generate: `lib/core/database/app_database.g.dart`

**RED**

1. 打开内存数据库并验证表、字段、PK、FK、索引和 schema version。
2. 对每个枚举、日期、数值、区间和布尔 CHECK 约束写非法插入测试。
3. 验证 `operation_id` 唯一、动作编码和正 operand 约束。
4. 验证 settings 键为封闭集合，默认 `rollover_minute` 为 0。
5. 验证 today-list binding 不带 habit、single-habit binding 必须带有效 habit。
6. 验证删除 habit 级联删除全部子记录、操作回执和单习惯 binding。
7. 验证 `schema_metadata.singleton_id` 只能为 1，第二行无法插入，schema version 为 1。

**GREEN**

1. 用 Drift 表声明实现 `docs/DATA_MODEL.md` 的四张核心表、operation receipts、app settings、widget bindings 和 metadata。
2. 对 SQLite 可表达的不变量使用 CHECK/FK/UNIQUE；区间重叠留给 M2B 事务服务。
3. 添加 `habit_records(business_date)`、`habit_record_operations(habit_id,business_date)`、`habit_schedule_versions(habit_id,effective_from)`、`habit_pauses(habit_id,starts_on)` 索引。
4. 运行生成器并纳入生成文件。

**验证**

```bash
dart run build_runner build --delete-conflicting-outputs
flutter test test/core/database/app_database_schema_test.dart
```

### Task 7：配置真实数据库连接与 PRAGMA

**Files**

- Create: `test/core/database/database_configuration_test.dart`
- Create: `lib/core/database/database_connection.dart`
- Modify: `lib/core/database/app_database.dart`

**RED**

1. 使用临时文件数据库验证 `foreign_keys=1`、`journal_mode=wal`、有限 `busy_timeout`。
2. 验证二次打开不重复破坏 metadata。
3. 验证连接初始化异常转换为 `AppFailure.storage`。

**GREEN**

1. 移动端路径由 `drift_flutter` 获取，不把绝对路径散落在业务代码。
2. 在连接 setup 中显式设置 PRAGMA；busy timeout 使用单一常量。
3. 初始化固定 `singleton_id=1` 的 metadata 与默认 `rollover_minute=0` 使用幂等插入。

**验证**

```bash
flutter test test/core/database/database_configuration_test.dart
```

### Task 8：建立 schema v1 快照与迁移测试入口

**Files**

- Create: `test/drift/schema_v1.json`
- Create: `test/core/database/migration_test.dart`
- Modify: `docs/DATA_MODEL.md`

**RED**

1. 先运行实际锁定版本的 `dart run drift_dev --help`，确认 schema 子命令与参数，再生成 v1 schema snapshot。
2. 测试 snapshot 可由当前数据库读取且 schema version 为 1。
3. 测试未来版本 metadata 被识别为不兼容，而不是猜测读取。

**GREEN**

1. 记录生成 snapshot 的确定性命令。
2. 在 `AppDatabase` 中保留显式 migration strategy；v1 仅执行创建与 metadata 初始化。
3. 文档明确：第一个真实升级在 schema v2 出现时增加 v1 → v2 fixture。

**验证**

```bash
dart run drift_dev --help
# 按锁定版本 help 显示的 schema dump 命令生成 test/drift/schema_v1.json
flutter test test/core/database/migration_test.dart
```

### Task 9：M2A 完整门禁

**Files**

- Modify: `README.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`

**步骤**

1. 更新 M2A 状态和数据库测试命令。
2. 运行生成器后确认 `git diff --check`。
3. 执行完整门禁。

**验证**

```bash
tool/quality_gate.sh
git diff --check
```

## 6. 执行策略

Sequential implementation, no parallelization opportunity。领域编码、Drift 表和迁移快照共同决定持久化契约；为避免两个实现者同时修改生成文件、`pubspec.lock` 和 schema，M2A 严格串行。

## 7. Implementation Tasks

- [x] **T1 (P1, human: ~1h / Codex: ~10min)** — Dependencies — 锁定 Drift/timezone/UUID 和生成工具
- [x] **T2 (P1, human: ~3h / Codex: ~35min)** — Domain — 完成业务日、模型和达标规则的测试先行实现
- [x] **T3 (P1, human: ~4h / Codex: ~50min)** — Database — 建立 schema v1、约束、索引和 PRAGMA
- [x] **T4 (P1, human: ~2h / Codex: ~25min)** — Migration — 生成 v1 快照并建立未来迁移门禁
- [x] **T5 (P1, human: ~1h / Codex: ~15min)** — Verification — 通过全量 Flutter/Android 门禁

## GSTACK REVIEW REPORT

| Review | Trigger | Why | Runs | Status | Findings |
|---|---|---|---:|---|---|
| CEO Review | scope challenge | 控制 M2 规模 | 1 | CLEAR | M2 拆为 M2A/M2B/M2C |
| Outside Voice | independent plan challenge | 独立检查遗漏 | 1 | CLEAR | schema、幂等和 metadata 问题均已折入 |
| Eng Review | `gstack-plan-eng-review` | 架构、代码、测试、性能 | 1 | CLEAR | 8 个问题，0 个未解决，0 个静默失败 |
| Design Review | — | 本阶段无 UI | 0 | NOT REQUIRED | — |
| DX Review | — | 无外部开发者接口 | 0 | NOT REQUIRED | — |

- **Architecture:** schema v1 同时覆盖核心业务表、operation receipts、换日设置和 widget bindings。
- **Code Quality:** metadata 使用固定 singleton 主键；领域层不依赖 Drift。
- **Tests:** 业务日、约束、PRAGMA、幂等回执、schema snapshot 和 future-version gate 全部进入计划。
- **Performance:** M2A 只执行有界初始化和索引验证，无逐日查询。
- **Parallelization:** 串行；schema、生成代码与锁文件共享，避免并行冲突。
- **NOT in scope:** Repository/UI/Kotlin 网关仍按 M2B、M3、M5 边界交付。
- **VERDICT:** ENG CLEARED — ready to implement M2A.

NO UNRESOLVED DECISIONS
