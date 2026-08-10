# DailyGram 共享数据库契约 v3

`database-contract-v3.json` 是 Flutter 与 Kotlin 数据库网关当前共同使用的机器可读权威。v1/v2 JSON 作为历史契约永久冻结。Dart 文件只映射版本、数据库文件、busy timeout 和操作 ID 白名单，不维护第二份 schema。任何表、列、类型、可空性或主键位置变化，都必须先更新当前 JSON，并通过真实 Drift `PRAGMA table_info` 契约测试。

## 版本与打开规则

- 当前 contract version、schema version 和 minimum reader version 均为 `3`。
- `schema_metadata.singleton_id` 固定为 `1`。
- 生产数据库名为 `dailygram`，文件名为 `dailygram.sqlite`，busy timeout 为 `3000 ms`。
- Kotlin 必须先读取 `schema_metadata`；schema 或 minimum reader 不匹配时拒绝读写，并提示用户打开 Flutter 应用处理升级。
- Kotlin 必须直接加载同一个当前 `database-contract-v3.json` 执行 instrumentation contract test，不复制或手写另一份表结构。v1/v2 文件不得作为新网关实现的当前契约。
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
- 按固定 `scheduled` 状态与 UTC 边界读取到期或未来提醒投影；系统恢复专用读取只返回 `fire_at_utc > now_utc`，等于当前时刻的提醒不纳入 BOOT 恢复；
- Receiver 仅在 `receiver_delivery_claim` 短事务中，按触发稳定 ID/revision 读取锚点，并按同一 `owner_type + owner_id + business_date` 读取已经到期的 `scheduled` 候选；
- 按 singleton `1` 读取脱敏 reminder runtime 状态。

`equals`、`in`、`less_than`、`less_than_or_equal`、`greater_than`、`greater_than_or_equal`、`is_null_or_greater_than` 和 `is_null_or_greater_than_or_equal` 是封闭的 predicate operator 集合。`greater_than` 仅表达系统恢复的严格未来边界；`less_than` 用于 generation overflow 门和 `completed_generation < processed_generation` 的单调完成门；后两个 nullable operator 分别表达上界的“为空或严格大于”和“为空或大于等于”，对应 schedule 结束日不含、pause 结束日包含。`many`、`zero_or_one`、`exactly_one` 是封闭的结果基数集合；写操作的结果基数表示该步骤实际执行时允许影响的行数。

网关不得接受表名、列名、WHERE 字段、operator、literal 或 SQL 片段作为外部参数。未列出的 SELECT、predicate、operand source 和结果基数同样拒绝。`read_rollover_setting` 的 literal 必须固定为 `rollover_minute`，`read_schema_metadata` 的 literal 必须固定为 singleton `1`，不能用同一 operation ID 查询其他 key 或 metadata 行。

## 原生写能力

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

M4 原生提醒只有以下额外写能力：

- `mark_scheduled_notification_fired` 必须同时匹配稳定 ID、literal `scheduled` 和 revision；其 `assignments` 固定把 `status` 写为 literal `fired`，并从参数写入 `updated_at_utc`；
- `suppress_scheduled_notification` 使用相同前置条件；其 `assignments` 固定把 `status` 写为 literal `suppressed`，从参数写入 `updated_at_utc`，并把 `terminal_reason` 参数限制为 `permission_blocked` 或 `channel_blocked`；
- `receiver_delivery_claim` 是固定 `short + atomic` 事务，顺序只能是触发锚点读取、同组候选读取、批量 suppression、唯一 fired。候选必须与锚点同 `owner_type + owner_id + business_date` 且 `fire_at_utc <= now_utc`；所有候选 payload 必须在任何终态写之前完成严格解析；
- Receiver 将 `expires_at_utc <= now_utc` 的候选原子写为 `suppressed/stale`，将剩余有效项按 `fire_at_utc DESC, id ASC` 选出唯一项写为 `fired`，其余写为 `suppressed/superseded`。每次写仍须匹配稳定 ID、literal `scheduled` 和 revision，影响行数必须恰好为 `1`，否则整个事务回滚且不展示；
- 通知权限、应用通知或渠道不可用时仍必须进入 `receiver_delivery_claim`，先按广播中的 ID、revision、fire/expires、payload version 和 payload 全量交叉验证已到期的 `scheduled` 锚点，再仅将该锚点写为 `suppressed/permission_blocked` 或 `suppressed/channel_blocked`；缺失、未到期、旧 revision、重复广播、快照不匹配或 CAS 未应用均为无写 `no-op`；
- `update_reminder_runtime_state` 只匹配 singleton `1`，且必须满足 `requested_generation >= processed_generation`、`completed_generation = expected_completed_generation` 和 `completed_generation < processed_generation`；`completed_generation` assignment 必须直接绑定同一个 `processed_generation` 参数，调用方不能另传目标完成代。operation 只写脱敏结果码、恢复事件、诊断计数和本次处理代，`requested_generation` 由 SQLite trigger 独占写入。
- BOOT、时间变化、时区变化或 exact alarm 权限变化完成平台调度尝试后，网关执行唯一的 `system_recovery_record_and_advance` 短原子事务：先对 `0..128` 个失败 identity 逐个按 ID、literal `scheduled` 和 revision CAS 降回 `planned`，同时清空 `scheduled_mode` 并写 `updated_at_utc`；再把对应的四种封闭恢复事件、恢复时间和下一代写入 runtime singleton。任一 reset 或 runtime write 影响行数不为 `1` 时整笔回滚。
- `system_recovery_record_and_advance` 必须先执行固定 `read_system_recovery_generation`，`system_generation_advance` 必须先执行固定 `read_system_generation`；两者都只投影 singleton `1` 的 `singleton_id + requested_generation`，并在各自事务内位于任何写操作之前。随后 `record_system_recovery_and_advance_generation` 与 `advance_system_generation` 只按同一 expected generation 执行 CAS，并把值精确写为 `expected + 1`。`Long.MAX_VALUE` 必须在任何写入前拒绝，不能依赖 SQLite 数值提升或溢出行为。
- `package_replaced` 不属于恢复事件 allowlist，只执行 `system_generation_advance`；该事务仅推进 generation，不修改 `last_recovery_event` 或 `last_recovery_at_utc`。重复失败 identity、超过 `128` 项、CAS 冲突或 busy 都必须以封闭错误失败且不得留下部分写。

这些 operation ID 由网关映射到固定 SQL；调用方不能提供目标表、列、operator、状态 literal 或 SQL 片段。所有 `update_conditional` operation 都必须声明完整的 typed `parameters` 和 `assignments`；字段缺失、参数未声明、类型不匹配、列集合不闭合或不满足 `allowedValues` 时，网关必须拒绝加载契约。影响行数不满足契约时必须拒绝展示或更新。

Receiver 广播必须同时匹配固定 action、data URI、稳定 ID、revision、fire/expires UTC、payload version 和 payload JSON extras；extras 只用于触发身份交叉验证，不得替代数据库 payload 快照。重复广播、旧 revision、`cancel_pending`、缺失锚点或尚未到期均为无展示 no-op。通知权限或 app overall 关闭时只允许对触发行执行既有 `permission_blocked` suppression；固定渠道关闭时只允许写 `channel_blocked`。数据库或 payload 契约错误不得展示；通知平台调用在 fired 提交后失败时不回滚、不补发，只记录不含通知正文或习惯名称的封闭错误码。

Receiver 必须在调用 `goAsync` 前完成严格广播解析。异步处理固定使用 2 个工作线程和零等待交接队列；仅当任务能立即开始时才接收，工作线程均忙时立刻对尚未过期的触发，以相同显式 action、component、data URI 和 extras 通过 `AlarmManager.setAndAllowWhileIdle` 短延迟重排并结束当前广播。重排失败只记录封闭错误码，不引入 Worker。

通知内容只取已提交的数据库 payload 快照。渠道固定为 `habit_reminders_v1`，category 固定为 `CATEGORY_REMINDER`，tag 使用完整稳定 ID；`habit_name = null` 时标题固定为“习惯提醒”，正文不得泄漏名称。普通提醒正文固定为“该打卡了”，follow-up 固定为“还没有完成，记得打卡”。content Intent 必须显式指向 `${applicationId}.MainActivity`，仅携带 `habitId`、`payloadVersion`、`stableId`、`revision`，使用 immutable flag，不接受任意 route 或完成动作。

## 明确禁止

Kotlin 不得修改 `habits`、`habit_schedule_versions`、`habit_pauses`、`habit_reminder_configs`、`habit_reminder_times`、`notification_cancellation_debts`、`widget_bindings`、`app_settings` 或 `schema_metadata`；不得无条件写 `scheduled_notifications`、写入敏感 runtime 数据、删除 record/operation 历史、批量删除、执行迁移、修改 `PRAGMA user_version`、执行任意 SQL，或绕过 operation receipt 单独写 record。

JSON 白名单是封闭集合。未知字段、重复 object key、重复表/列/operation ID 或未声明能力都视为契约损坏，测试和网关加载必须失败。

## 迁移与未来版本门禁

- 当前 schema v3 尚未发布；`notification_cancellation_debts` 直接纳入原始 v2 → v3
  迁移、v3 snapshot 与 fixture，不新增虚构的 v3 → v3 路径，也不提升版本号。
- `test/fixtures/database/schema_v1.sqlite` 和 `schema_v2.sqlite` 是冻结的真实历史数据库。当前 v3 reader 必须严格按 v1 → v2 → v3 或 v2 → v3 路径升级；除 schema metadata 的版本和迁移时间外，所有既有行字段必须逐值保持，新增默认设置不得覆盖既有值。
- `test/fixtures/database/schema_v3.sqlite` 是当前真实 v3 数据库，包含五张提醒表（含独立取消债务投影）、runtime singleton、提醒默认设置和非个人 canary。其真实 `PRAGMA table_info` 必须与 `database-contract-v3.json` 一致。
- `test/fixtures/database/future_schema.sqlite` 将 SQLite `user_version`、schema metadata 和 canary schema 提升到版本 `4`。v3 reader 必须在任何业务写入发生前拒绝它；拒绝前后数据库文件须逐字节一致，且不得残留 `-wal`、`-shm` 或 `-journal` sidecar。
- `foreign_keys` 和 busy timeout 可在版本门禁前作为连接级配置启用；`journal_mode = WAL` 等会持久化到数据库文件的配置，只能在 SQLite schema version 与 schema metadata 全部验证通过后执行。有效数据库完成打开后仍必须处于 WAL 模式。
- 已有数据库缺少 metadata、metadata 不恰好包含一条 `singleton_id = 1` 的记录、版本小于 `1`、minimum reader 小于 `1` 或 minimum reader 大于 schema version 时，均视为损坏并明确拒绝打开。
- metadata 内部版本关系合法时，schema version 或 minimum reader 高于当前 reader 才按未来版本拒绝；Kotlin 仍不得迁移或修改 `PRAGMA user_version`，只能提示用户通过 Flutter 应用升级。
- 四份 fixture 由 `tool/generate_database_fixtures.dart` 分别从冻结的 v1/v2 snapshot 和当前 `test/drift/drift_schema_v3.json` 确定性生成，使用固定 ID、固定 UTC 毫秒值和虚构 canary 文本，不读取设备或用户数据。
- schema v3 保留 v1/v2 snapshot、契约和 fixture，并在 Flutter/Drift 中提供唯一顺序迁移及数据保持断言；不得用仅从最新 schema 新建数据库的测试替代真实升级入口。
