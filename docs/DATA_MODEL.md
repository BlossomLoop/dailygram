# DailyGram 数据模型

## 1. 设计原则

- SQLite 是业务数据的唯一权威来源；
- Flutter 应用和 Android 小组件共享明确、版本化的数据库契约；
- 记录按业务日聚合，避免同一天的快捷操作产生难以解释的多条日志；
- 时间戳保存为 UTC，业务日保存为本地日期字符串；
- 所有导入先进入临时库并通过约束检查，不直接覆盖当前数据；
- 不为首版未包含的账号、同步、附件和标签预留空表。

## 2. 标识、时间与数值

| 概念 | 存储方式 |
|---|---|
| 主键 | 应用生成的 UUID 字符串 |
| 时间戳 | UTC Unix milliseconds |
| 业务日 | `YYYY-MM-DD` |
| 时区 | IANA timezone ID，加当时 UTC offset |
| 数值 | `value_milli`，真实值乘以 1000 后存 64 位整数 |
| 时长 | 秒，写入 `value_milli` 时乘以 1000 |
| 布尔值 | SQLite integer `0/1` |

固定精度整数避免 Flutter、Kotlin 和备份 JSON 之间出现浮点误差。

## 3. 实体关系

```mermaid
erDiagram
    habits ||--o{ habit_schedule_versions : owns
    habits ||--o| habit_reminder_configs : configures
    habits ||--o{ habit_reminder_times : owns
    habits ||--o{ habit_pauses : owns
    habits ||--o{ habit_records : records
    anniversaries ||--o{ anniversary_reminders : owns
    habits ||--o{ widget_bindings : selected_by
    scheduled_notifications }o--|| habits : may_target
    scheduled_notifications }o--|| anniversaries : may_target
```

`scheduled_notifications` 的目标二选一；图中两条关系表示联合约束，不表示一条通知必须同时指向两者。

## 4. 表定义

本节描述冻结或已确认的目标模型。仓库当前运行 schema 版本和各表实现状态以
[`DELIVERY_STATUS.md`](DELIVERY_STATUS.md) 为准：M4A 已将实际 schema 升级为 v3，并以
v1/v2/v3 fixture、迁移回滚和数据库契约测试冻结提醒相关表；Android 平台执行仍属于 M4B。

### 4.1 `habits`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `name` | TEXT | 非空，去除首尾空格后长度 1～60 |
| `record_type` | TEXT | `boolean/count/number/duration` |
| `unit` | TEXT | 数值型可配置；其他类型使用系统单位 |
| `target_value_milli` | INTEGER | 完成型固定为 1000，其他类型 > 0 |
| `widget_step_milli` | INTEGER | > 0 |
| `color_token` | TEXT | 仅保存设计系统 token，不保存任意 CSS |
| `sort_order` | INTEGER | 非负 |
| `status` | TEXT | `active/paused/archived` |
| `starts_on` | TEXT | 业务日 |
| `created_at_utc` | INTEGER | 非空 |
| `updated_at_utc` | INTEGER | 非空 |

### 4.2 `habit_schedule_versions`

用于保证目标修改只影响未来。

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `habit_id` | TEXT | FK → `habits.id` |
| `kind` | TEXT | `weekdays/weekly_quota` |
| `weekdays_mask` | INTEGER | bit 0～6 表示周一至周日；quota 模式为 0 |
| `weekly_target_days` | INTEGER | weekdays 模式可由 mask 推导；quota 模式 1～7 |
| `daily_target_value_milli` | INTEGER | > 0 |
| `effective_from` | TEXT | 业务日，含 |
| `effective_until` | TEXT | 可空，日期不含 |
| `created_at_utc` | INTEGER | 非空 |

同一习惯的有效区间不得重叠。
`weekly_quota` 的目标版本只能从周一生效，保证一个自然周只有一个 quota。
周一当天仅在本周尚无记录时允许立即切换；其他时间修改从下一个周一生效。
`weekdays` 版本仍可从任意未来业务日生效。

### 4.3 `habit_records`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `habit_id` | TEXT | 联合 PK、FK |
| `business_date` | TEXT | 联合 PK |
| `value_milli` | INTEGER | >= 0 |
| `is_complete` | INTEGER | 由该日目标判定后持久化，便于原生小组件读取 |
| `timezone_id` | TEXT | 创建/修改记录时的设备时区 |
| `utc_offset_minutes` | INTEGER | 创建/修改时 offset |
| `created_at_utc` | INTEGER | 非空 |
| `updated_at_utc` | INTEGER | 非空 |
| `write_source` | TEXT | `app/widget/import`，仅供诊断，不在 UI 标记补录 |

主键保证每天一条聚合记录。Flutter 与 Kotlin 必须使用同一条 UPSERT 契约。
记录本身不受排期限制：用户可以补录任意历史业务日。固定星期的非执行日和
暂停日记录会保留，但不进入完成率、连续性或每周目标。

#### `habit_record_operations`

非幂等快捷动作的本地操作回执，用于抵御 Android 广播重投和进程重试。

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `operation_id` | TEXT | PK，由动作发起方生成 UUID |
| `habit_id` | TEXT | FK → `habits.id` |
| `business_date` | TEXT | 动作归属业务日 |
| `operation_type` | TEXT | `toggle/increment` |
| `operand_milli` | INTEGER | toggle 固定为 1000；increment > 0 |
| `applied_at_utc` | INTEGER | 非空 |
| `write_source` | TEXT | `app/widget` |

登记回执与更新 `habit_records` 必须处于同一事务。若 `operation_id` 已存在，
整个动作不得再次改变记录。回执属于设备运行状态，不进入备份。

### 4.4 `habit_reminder_configs`

每个习惯最多一行，保存提醒总开关和不随普通提醒时间重复的追提醒配置。

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `habit_id` | TEXT | PK，FK → `habits.id`，级联删除 |
| `enabled` | INTEGER | 0/1；开启时必须至少有一个提醒时间 |
| `follow_up_count` | INTEGER | 0～3；默认 2，0 等价于关闭 |
| `follow_up_interval_minutes` | INTEGER | `10/30/60/120`，默认 30 |
| `created_at_utc` | INTEGER | 非空 |
| `updated_at_utc` | INTEGER | 非空 |

### 4.5 `habit_reminder_times`

每行表示一个普通提醒时间；追提醒只从同一习惯当天最后一个普通提醒派生，不在每个时间
行重复保存追提醒参数。

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `habit_id` | TEXT | FK → `habits.id`，级联删除 |
| `minute_of_day` | INTEGER | 0～1439 |
| `created_at_utc` | INTEGER | 非空 |
| `updated_at_utc` | INTEGER | 非空 |

同一习惯的 `(habit_id, minute_of_day)` 唯一，业务契约最多允许 3 行。仓储写入、迁移、
导入和 fixture 都必须拒绝超过上限或重复的时间。该字段表示设备当前 IANA 时区的本地
墙上时间，不是固定 UTC 时刻；Planner 根据换日分钟、时区和 DST 规则生成 `fire_at_utc`。
连续保存配置时，同一 `minute_of_day` 必须保留原 `id` 和 `created_at_utc`；新增分钟生成新
ID，删除分钟只移除对应行，使投影稳定身份不因无关保存而漂移。

### 4.6 `habit_pauses`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `habit_id` | TEXT | FK |
| `starts_on` | TEXT | 含 |
| `ends_on` | TEXT | 可空，含 |
| `created_at_utc` | INTEGER | 非空 |

暂停区间不得互相重叠。

### 4.7 `anniversaries`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `name` | TEXT | 1～60 |
| `calendar_type` | TEXT | `gregorian/lunar` |
| `year` | INTEGER | 可空；需要累计天数时必填 |
| `month` | INTEGER | 按日历类型校验 |
| `day` | INTEGER | 按日历类型校验 |
| `is_leap_month` | INTEGER | 农历使用 |
| `repeat_yearly` | INTEGER | 0/1 |
| `color_token` | TEXT | 设计系统 token |
| `sort_order` | INTEGER | 非负 |
| `status` | TEXT | `active/archived` |
| `created_at_utc` | INTEGER | 非空 |
| `updated_at_utc` | INTEGER | 非空 |

### 4.8 `anniversary_reminders`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `anniversary_id` | TEXT | FK |
| `days_before` | INTEGER | >= 0 |
| `minute_of_day` | INTEGER | 0～1439 |
| `enabled` | INTEGER | 0/1 |

同一纪念日的 `(days_before, minute_of_day)` 唯一。
每个纪念日最多 5 条启用提醒；事务服务在单事务中写入实体与提醒集合。数据库负责结构约束，
公历实际月长、农历 1900～2100、闰月存在性与农历月长由 `LunarCalendarPort` 在任何持久化前
校验。单次纪念日必须有年份；年度重复可以省略年份。

### 4.9 `scheduled_notifications`

这是提醒协调器与原生调度器之间的可重建投影，不是用户业务源数据。

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK，跨平台稳定通知 ID |
| `owner_type` | TEXT | M4 写 `habit`；M6 扩展 `anniversary` |
| `owner_id` | TEXT | 对应实体 ID |
| `source_time_id` | TEXT | 普通提醒时间 ID；纪念日提醒可空 |
| `business_date` | TEXT | 计划归属的 ISO 业务日期 |
| `fire_at_utc` | INTEGER | 非空 |
| `expires_at_utc` | INTEGER | 非空且大于触发时间；超时后不展示 |
| `kind` | TEXT | `primary/follow_up/anniversary` |
| `sequence` | INTEGER | 普通提醒为 0；追提醒为 1～3 |
| `status` | TEXT | `planned/scheduled/cancel_pending/cancelled/fired/suppressed` |
| `schedule_revision` | INTEGER | 正整数；同一稳定 ID 每次重排递增 |
| `terminal_reason` | TEXT | 可空；`suppressed` 时保存封闭原因码 |
| `scheduled_mode` | TEXT | 可空；实际注册的 `ordinary/exact` |
| `payload_version` | INTEGER | 非空 |
| `payload` | TEXT | 最小版本化通知快照 JSON，不写入日志 |
| `updated_at_utc` | INTEGER | 非空 |

该表可以从业务表完全重建。导入备份时不信任旧调度状态，而是清空后重新生成。
稳定文本 ID 由 `owner_type`、`owner_id`、稳定 `source_time_id`、业务日期、提醒类型和序号
共同确定；普通提醒序号固定为 0，多普通时间由 `source_time_id` 区分。Android PendingIntent 的显式 data
URI 使用完整稳定 ID 与 `schedule_revision`，通知使用完整稳定 ID 作为 tag；不把易碰撞的
Android 整数 ID 持久化为跨平台身份。

M4 payload schema 只允许习惯 ID、最长 60 字的名称快照、提醒类型、业务日期、
`payload_version`、`schedule_revision` 和稳定标识所需字段；不得保存任意路由、任意动作或
完整习惯对象。展示内容变化时，Dart 递增 revision 并重排未来项；Kotlin 不读取习惯业务表
来临时拼装通知。

Planner 可以写入快照时设备本地 today 到 today+6 七个自然日窗口内的候选；为覆盖换日前
时段可以评估相邻业务日，但只保留严格晚于快照时间且早于本地 today+7 首个有效午夜的项。
Android M4 只把公平选择后的最多 128 项推进到
`scheduled`。因容量等待的候选保持 `planned`，并由 `(status, fire_at_utc)` 索引支持后续
补齐。选择顺序必须确定：每个启用习惯的最近一次未来提醒优先，其余按触发时间和稳定 ID。

Android Receiver 对该表只有最小运行时写权限：以短事务同时匹配稳定 ID、`scheduled`
状态和 `schedule_revision` 后执行 `scheduled → fired`，只有影响 1 行时才能展示通知；通知
权限不可用时可按相同条件执行 `scheduled → suppressed`，并写入封闭原因
`permission_blocked`。Kotlin 不得修改提醒配置、提醒时间、习惯或打卡记录；重复广播、
`cancel_pending`、已取消、旧 revision、schema/minimum-reader 不兼容、数据库繁忙或载荷
非法时均拒绝展示并等待 Dart Reconciler 后续收敛。

Dart 取消流程先提交 `scheduled → cancel_pending`，再调用平台取消；成功后进入 `cancelled`，
失败则保留待取消状态重试。若平台注册成功但 generation-fenced 数据库确认失败，Dart 立即
补偿取消；补偿失败时把 `(stable_id, schedule_revision)` 写入独立取消债务表，不能覆盖同一
稳定 ID 的较高 revision 当前投影。注册成功后才从 `planned` 进入 `scheduled`。同一稳定 ID
因时间、时区或配置变化重排时递增 revision，使已入队旧广播无法取得展示权。

`suppressed` 是不补发的终态；当前原因至少包括 `permission_blocked` 和 `channel_blocked`。
`fired` 只表示 Receiver
取得展示权并把请求交给系统，不是系统送达或用户已读证据。通知调用异常进入脱敏运行诊断，
不得为过去时间自动重试以免重复展示。

`terminal_reason` 的 M4 封闭集合还包括 `stale`、`superseded`、`past_due` 和
`payload_invalid`。`expires_at_utc` 取下一项触发、本项后 120 分钟和业务日结束三者最早值。
Receiver 同事务只展示最新未过期项；终态保留 14 天后清理，`cancel_pending` 不得提前清理。

习惯、周期、暂停、记录、提醒配置及相关全局设置的写事务通过轻量 invalidation trigger：
只把受影响 `scheduled` 行转为 `cancel_pending` 并递增 `requested_generation`，不在触发器中
复制周期、周目标或达标计算。删除所有者时投影必须保留到平台取消完成，不能通过级联提前
丢失 PendingIntent 身份。

### 4.10 `notification_cancellation_debts`

仅保存平台取消所需的最小本地身份，不进入备份：

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `stable_id` | TEXT | 复合 PK，非空 |
| `schedule_revision` | INTEGER | 复合 PK，正整数 |
| `created_at_utc` | INTEGER | 非负 |
| `updated_at_utc` | INTEGER | 不早于创建时间 |

债务不外键关联 `scheduled_notifications`，因此 rev1 债务可以与同 stable ID 的 rev2 当前投影
并存。取消成功或平台返回 not found 后按完整复合身份删除；终态清理不得删除债务。

### 4.11 `reminder_runtime_state`

设备运行状态单例，不进入备份：

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `singleton_id` | INTEGER | PK，固定为 1 |
| `last_reconciled_at_utc` | INTEGER | 可空 |
| `last_result` | TEXT | 封闭结果码 |
| `last_error_code` | TEXT | 可空，仅允许 `reconcile_retry/permission_blocked/channel_blocked/payload_invalid/capacity_waiting`，不含习惯名称或通知正文 |
| `last_recovery_event` | TEXT | 可空，封闭事件码 |
| `last_recovery_at_utc` | INTEGER | 可空 |
| `scheduled_count` | INTEGER | 非负 |
| `retry_count` | INTEGER | 非负 |
| `capacity_waiting_count` | INTEGER | 非负，因平台预算等待的候选数 |
| `payload_version` | INTEGER | 非空 |
| `requested_generation` | INTEGER | 非负；任一失效事件递增 |
| `completed_generation` | INTEGER | 非负且不大于 requested |

通知权限和精确闹钟能力实时查询系统，不把权限快照写成数据库权威状态。

### 4.12 `widget_bindings`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `platform_widget_id` | INTEGER | PK，Android 分配，范围 1～2147483647 |
| `kind` | TEXT | `today_list/single_habit` |
| `habit_id` | TEXT | 单习惯组件必填 |
| `size_class` | TEXT | 当前尺寸投影 |
| `updated_at_utc` | INTEGER | 非空 |

此表是 Android 设备专属状态，不进入跨端备份。
表使用 `WITHOUT ROWID`，调用方必须显式传入有效的 Android widget ID，禁止
SQLite 通过 rowid 别名自动生成主键。

### 4.13 `app_settings`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `key` | TEXT | PK |
| `value_json` | TEXT | 通过键级 schema 校验 |
| `updated_at_utc` | INTEGER | 非空 |

允许的键是封闭集合：主题、语言、换日分钟、通知隐私、提醒精度模式、现有
`follow_up_default` 复合默认值和首次引导完成状态。不得再增加重复的次数或间隔键。
`onboarding_complete` 必须是严格 JSON boolean，
不接受整数、字符串或 `null`。应用锁密钥不进入此表。

schema v2 的业务 schema 只扩展 `app_settings` 的封闭键和键级 `CHECK`，加入 `onboarding_complete`；同时把 `schema_metadata` 自身的版本标记约束推进到 2。它不新增表或列，也不放宽任何 v1 键的值约束。

schema v3 只新增提醒精度键，并复用既有 `notification_privacy` 与
`follow_up_default`。缺失默认值时补齐；遗留非 10/30/60/120 间隔归一为 30 分钟，但不得
覆盖已有 `notification_privacy=true`。同时新增提醒配置、时间、调度投影和运行状态表。
v2 → v3 的实际 SQL、Drift 快照和 minimum reader version 已由 M4A 执行计划、共享 fixture、
迁移测试和 `database-contract-v3.json` 冻结；本段说明不替代这些可执行证据。

schema v4 新增 `anniversaries`、`anniversary_reminders` 及对应索引，并把
`scheduled_notifications.owner_type` 从仅 `habit` 扩展为封闭 union `habit/anniversary`。
v1/v2/v3 均按顺序迁移到 v4，metadata 推进为 `4/4`；既有习惯、记录、小组件 binding 和提醒
投影语义不变。共享 authority、Dart/Kotlin validator 和 fixture 的当前 SHA-256 为
`cbf716335a5e3aa9793919f91fd219f05f44a04df672303fc9d404e49e2ce0df`。

### 4.14 `schema_metadata`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `singleton_id` | INTEGER | PK，固定为 1 |
| `schema_version` | INTEGER | 单行 |
| `minimum_reader_version` | INTEGER | 备份兼容判断 |
| `migrated_at_utc` | INTEGER | 非空 |

`CHECK(singleton_id = 1)` 从数据库层保证 metadata 只有一行。

## 5. 索引与约束

- `habit_records(business_date)`；
- `habit_records(habit_id, business_date)` 由主键覆盖；
- `habit_record_operations(habit_id, business_date)`；
- `habit_schedule_versions(habit_id, effective_from)`；
- `habit_reminder_times(habit_id, minute_of_day)` 唯一；
- `scheduled_notifications(owner_type, owner_id)`；
- `scheduled_notifications(status, fire_at_utc)`；
- `scheduled_notifications(source_time_id, fire_at_utc)`；
- `scheduled_notifications(owner_id, business_date, status, fire_at_utc)`，供 Receiver 合并到期项；
- `anniversaries(status, sort_order)`；
- 所有外键启用 `PRAGMA foreign_keys = ON`；
- 数据库启用 WAL，并为 Flutter、Android 小组件和提醒 Receiver 设置 3 秒 busy timeout；
- 删除习惯和纪念日时使用单事务级联；
- 小组件写入事务只触碰单条记录，禁止在广播接收器中执行统计重算。

## 6. 核心计算

### 6.1 业务日

```text
local = utcTimestamp 转设备当前时区
if local.minuteOfDay < rolloverMinute:
    businessDate = local.calendarDate - 1 day
else:
    businessDate = local.calendarDate
```

Flutter 与 Kotlin 使用同一组金丝雀样例验证：

- 00:00 换日；
- 04:00 换日前后；
- 夏令时跳变；
- 手动改时区；
- 周日跨周一。

### 6.2 达标

- 完成型：`value_milli >= 1000`；
- 其他类型：`value_milli >= 当日生效 schedule.daily_target_value_milli`；
- 暂停日期不生成达标要求；
- 固定星期的非执行日和暂停日即使存在记录，也不计为达标日；
- 每周 quota 按一周内达标业务日数量计算；
- quota 的本周有效目标为 `min(配置目标, 本周未暂停且在习惯有效期内的天数)`；
- 若整周都无可用日期，该周既不成功也不失败，连续周统计跳过。

### 6.3 连续天数

仅对“当天应执行”的日期判断：

- 固定星期：跳过未选中的日期和暂停日期；
- 每周目标：连续性以“连续达标周”表达，不伪装成连续自然日；
- 历史修改后从受影响日期向前后重新计算。

### 6.4 M7 生命周期与统计快照

- schema v5 将习惯 `starts_on` 与归档/恢复形成的 pause 边界纳入生命周期投影；开始日前、暂停日和
  归档区间保留异常历史记录，但不贡献目标、完成率或连续性；
- 周统计固定 Monday～Sunday；月 quota 周归属 `weekStart` 所在自然月，未闭合周不进入 continuity；
- Calendar 使用自然月日期归属，Statistics month 同时包含本月拥有的 quota 周；跨月 schedule、
  pause、record 和 lifecycle 写入按实际变化日与 Monday owner 精确失效；
- 统计读取快照必须显式携带闭合 coverage，拒绝重复身份、孤儿 schedule/pause/record 与 schedule gap；
- 投影和月段缓存均为可重建派生数据，不写入 SQLite，不进入备份。

## 7. 备份格式

备份是版本化二进制容器：

```text
magic | format_version | kdf_params | salt | nonce | encrypted_payload | auth_tag
```

明文 payload 为规范化 JSON：

- 使用稳定字段名和排序；
- 64 位整数以 JSON 字符串编码，避免平台精度损失；
- 包含提醒用户配置，但不包含 `scheduled_notifications`、
  `notification_cancellation_debts`、`reminder_runtime_state`、`widget_bindings` 和应用锁密钥；
- 包含导出应用版本、schema 版本、导出时间和记录计数；
- 加密使用 AES-256-GCM；
- 密钥由用户密码通过带随机盐、可版本化参数的 KDF 派生；
- KDF 成本在目标设备上基准测试后确定，并写入文件头，目标耗时约 250～500ms。

## 8. 迁移规则

1. schema 迁移只能逐版本前进；
2. 每次迁移必须有旧版本 fixture；
3. Flutter 和 Kotlin 共同使用的表变更必须同步更新契约测试；
4. 新应用可读取当前版本及至少前一个 Beta 备份版本；
5. 不支持的未来版本必须拒绝导入，不尝试猜测字段。
6. schema v4 → v5 只迁移生命周期所需字段/约束；Android authority、Drift schema JSON、fixture
   与数据库契约哈希必须在同一提交同步，API 28/36 均以真实 v5 fixture 验证。

### 8.1 Drift schema 快照

schema v1 是首个正式数据库版本，不存在也不伪造 v0 → v1 迁移。使用项目
锁定的 Drift 工具生成和验证 v1 快照：

```bash
dart run drift_dev schema dump \
  lib/core/database/app_database.dart \
  test/drift
dart run drift_dev schema generate \
  test/drift \
  test/core/database/generated
flutter test test/core/database/migration_test.dart
```

schema v2 保留冻结的 `test/drift/drift_schema_v1.json`，当前快照为
`test/drift/drift_schema_v2.json`，生成的迁移 helper 同时包含版本 1 和 2。
v1 → v2 迁移重建 `app_settings` 的键级 `CHECK` 和 `schema_metadata` 的版本
标记约束，再更新 schema metadata；必须通过冻结 v1 fixture 的逐值数据完整性
测试。禁止用当前 schema 反向构造虚假的历史版本。
