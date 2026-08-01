# DailyGram 共享数据库契约 v2

`database-contract-v2.json` 是 Flutter 与未来 Kotlin 数据库网关当前共同使用的机器可读权威。`database-contract-v1.json` 作为历史契约永久冻结，只用于验证 v1 fixture 和 v1 → v2 兼容性。Dart 文件只映射版本、数据库文件、busy timeout 和操作 ID 白名单，不维护第二份 schema。任何表、列、类型、可空性或主键位置变化，都必须先更新当前 JSON，并通过真实 Drift `PRAGMA table_info` 契约测试。

## 版本与打开规则

- 当前 contract version 和 schema version 均为 `2`，minimum reader version 仍为 `1`。
- `schema_metadata.singleton_id` 固定为 `1`。
- 生产数据库名为 `dailygram`，文件名为 `dailygram.sqlite`，busy timeout 为 `3000 ms`。
- Kotlin 必须先读取 `schema_metadata`；schema 或 minimum reader 不匹配时拒绝读写，并提示用户打开 Flutter 应用处理升级。
- Kotlin M5 必须直接加载同一个当前 `database-contract-v2.json` 执行 instrumentation contract test，不复制或手写另一份表结构。v1 文件不得作为新网关实现的当前契约。
- Kotlin 不创建表、不迁移、不修改 `PRAGMA user_version`。迁移只由 Flutter/Drift 管理。

## 日期区间语义

- `habit_schedule_versions.effective_from` 包含当天，`effective_until` 不包含当天，即 `[effective_from, effective_until)`。
- `habit_pauses.starts_on` 和 `ends_on` 都包含当天，即闭区间 `[starts_on, ends_on]`；`ends_on = null` 表示开放暂停。
- 所有业务日使用严格 `YYYY-MM-DD`，不得按 UTC 日期替代设备业务日。

## Kotlin 读取白名单

Kotlin 只能执行 JSON `allowedOperations` 中 action、table、columns、predicates、resultCardinality、updateColumns 和 transaction 完全匹配的操作。每个 predicate 都由 `column`、`operator` 和 `operand` 组成；operand 只能来自 JSON 固定 `literal` 或命名 `parameter`，不得把运算符、列名或 SQL 片段作为运行时输入：

- 读取今日习惯投影所需的 `habits`、当前 schedule version、pause 和当天聚合 record 字段；
- 按 `(habit_id, business_date)` 读取单习惯当前 record；
- 只读取 `app_settings.key = rollover_minute`；
- 按 `platform_widget_id` 读取对应 widget binding；
- 按 singleton `1` 读取 schema metadata。

`equals`、`in`、`less_than_or_equal`、`is_null_or_greater_than` 和 `is_null_or_greater_than_or_equal` 是封闭的 predicate operator 集合。后两者分别表达 nullable 上界的“为空或严格大于”和“为空或大于等于”，对应 schedule 结束日不含、pause 结束日包含。`many`、`zero_or_one`、`exactly_one` 是封闭的结果基数集合；写操作的结果基数表示该步骤实际执行时允许影响的行数。

网关不得接受表名、列名、WHERE 字段、operator、literal 或 SQL 片段作为外部参数。未列出的 SELECT、predicate、operand source 和结果基数同样拒绝。`read_rollover_setting` 的 literal 必须固定为 `rollover_minute`，`read_schema_metadata` 的 literal 必须固定为 singleton `1`，不能用同一 operation ID 查询其他 key 或 metadata 行。

## 唯一写能力

原生快捷动作只能执行 `record_write` 短原子事务，且顺序固定：

1. 以 `operation_id` 向 `habit_record_operations` 执行 insert-if-absent；
2. 仅当第一步成功登记新 operation ID 时，按 `(habit_id, business_date)` UPSERT 一条 `habit_records` 聚合记录。

重复 `operation_id` 使整个动作 no-op，不得再次修改聚合记录。事务最多影响一条 `habit_records`。UPSERT 插入字段必须与 JSON 中 `upsert_habit_record.columns` 完全一致；冲突更新只允许：

- `value_milli`
- `is_complete`
- `timezone_id`
- `utc_offset_minutes`
- `updated_at_utc`
- `write_source`

`habit_id`、`business_date` 和 `created_at_utc` 不得在冲突更新中被覆盖。任何 UPSERT 字段、类型、主键或 schema mismatch 都必须拒绝整个事务，不得降级为部分写入。

`record_write.sameSourceBindings` 是可执行契约的一部分：`habit_id`、`business_date`、`write_source` 各自只能来自一个同名 transaction parameter，并必须把同一个值同时绑定到 register 与 upsert 两步的同名列。网关不得为两步分别接收或改写这三个值。

## 明确禁止

Kotlin 不得修改 `habits`、`habit_schedule_versions`、`habit_pauses`、`widget_bindings`、`app_settings` 或 `schema_metadata`；不得删除 record/operation 历史、批量删除、执行迁移、修改 `PRAGMA user_version`、执行任意 SQL，或绕过 operation receipt 单独写 record。

JSON 白名单是封闭集合。未知字段、重复 object key、重复表/列/operation ID 或未声明能力都视为契约损坏，测试和网关加载必须失败。

## 迁移与未来版本门禁

- `test/fixtures/database/schema_v1.sqlite` 是冻结的真实 v1 数据库，包含每张 v1 表的一组非个人 canary 数据。当前 v2 reader 必须通过唯一的 v1 → v2 路径升级它；除 schema metadata 的版本和迁移时间外，所有既有行字段必须逐值保持，新增默认设置不得覆盖既有值。
- `test/fixtures/database/schema_v2.sqlite` 是当前真实 v2 数据库，保留同一组非个人 canary 数据，并包含 `rollover_minute=0`、`theme_mode="system"` 和 `onboarding_complete=false`。其真实 `PRAGMA table_info` 必须与 `database-contract-v2.json` 一致。
- `test/fixtures/database/future_schema.sqlite` 将 SQLite `user_version`、schema metadata 和 canary schema 提升到版本 `3`。v2 reader 必须在任何业务写入发生前拒绝它；拒绝前后数据库文件须逐字节一致，且不得残留 `-wal`、`-shm` 或 `-journal` sidecar。
- `foreign_keys` 和 busy timeout 可在版本门禁前作为连接级配置启用；`journal_mode = WAL` 等会持久化到数据库文件的配置，只能在 SQLite schema version 与 schema metadata 全部验证通过后执行。有效数据库完成打开后仍必须处于 WAL 模式。
- 已有数据库缺少 metadata、metadata 不恰好包含一条 `singleton_id = 1` 的记录、版本小于 `1`、minimum reader 小于 `1` 或 minimum reader 大于 schema version 时，均视为损坏并明确拒绝打开。
- metadata 内部版本关系合法时，schema version 或 minimum reader 高于当前 reader 才按未来版本拒绝；Kotlin 仍不得迁移或修改 `PRAGMA user_version`，只能提示用户通过 Flutter 应用升级。
- 三份 fixture 由 `tool/generate_database_fixtures.dart` 分别从冻结的 `test/drift/drift_schema_v1.json` 和当前 `test/drift/drift_schema_v2.json` 确定性生成，使用固定 ID、固定 UTC 毫秒值和虚构 canary 文本，不读取设备或用户数据。
- schema v2 保留 v1 snapshot、契约和 fixture，并在 Flutter/Drift 中提供唯一的 v1 → v2 迁移及数据保持断言；不得用仅从最新 schema 新建数据库的测试替代真实升级入口。
