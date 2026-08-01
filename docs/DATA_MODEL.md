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
    habits ||--o{ habit_reminders : owns
    habits ||--o{ habit_pauses : owns
    habits ||--o{ habit_records : records
    anniversaries ||--o{ anniversary_reminders : owns
    habits ||--o{ widget_bindings : selected_by
    scheduled_notifications }o--|| habits : may_target
    scheduled_notifications }o--|| anniversaries : may_target
```

`scheduled_notifications` 的目标二选一；图中两条关系表示联合约束，不表示一条通知必须同时指向两者。

## 4. 表定义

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

### 4.4 `habit_reminders`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `habit_id` | TEXT | FK |
| `minute_of_day` | INTEGER | 0～1439 |
| `follow_up_enabled` | INTEGER | 0/1 |
| `follow_up_interval_minutes` | INTEGER | 开启时 > 0 |
| `follow_up_count` | INTEGER | 0～3 |
| `enabled` | INTEGER | 0/1 |

### 4.5 `habit_pauses`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `habit_id` | TEXT | FK |
| `starts_on` | TEXT | 含 |
| `ends_on` | TEXT | 可空，含 |
| `created_at_utc` | INTEGER | 非空 |

暂停区间不得互相重叠。

### 4.6 `anniversaries`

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

### 4.7 `anniversary_reminders`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK |
| `anniversary_id` | TEXT | FK |
| `days_before` | INTEGER | >= 0 |
| `minute_of_day` | INTEGER | 0～1439 |
| `enabled` | INTEGER | 0/1 |

同一纪念日的 `(days_before, minute_of_day)` 唯一。

### 4.8 `scheduled_notifications`

这是提醒协调器与原生调度器之间的可重建投影，不是用户业务源数据。

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `id` | TEXT | PK，稳定平台通知 ID |
| `owner_type` | TEXT | `habit/anniversary` |
| `owner_id` | TEXT | 对应实体 ID |
| `fire_at_utc` | INTEGER | 非空 |
| `kind` | TEXT | `primary/follow_up/anniversary` |
| `status` | TEXT | `planned/scheduled/cancelled/fired` |
| `payload_version` | INTEGER | 非空 |
| `updated_at_utc` | INTEGER | 非空 |

该表可以从业务表完全重建。导入备份时不信任旧调度状态，而是清空后重新生成。

### 4.9 `widget_bindings`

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

### 4.10 `app_settings`

| 字段 | 类型 | 约束/说明 |
|---|---|---|
| `key` | TEXT | PK |
| `value_json` | TEXT | 通过键级 schema 校验 |
| `updated_at_utc` | INTEGER | 非空 |

允许的键是封闭集合：主题、语言、换日分钟、通知隐私、追提醒默认值和首次引导完成状态。`onboarding_complete` 必须是严格 JSON boolean，不接受整数、字符串或 `null`。应用锁密钥不进入此表。

schema v2 的业务 schema 只扩展 `app_settings` 的封闭键和键级 `CHECK`，加入 `onboarding_complete`；同时把 `schema_metadata` 自身的版本标记约束推进到 2。它不新增表或列，也不放宽任何 v1 键的值约束。

### 4.11 `schema_metadata`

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
- `scheduled_notifications(status, fire_at_utc)`；
- `anniversaries(status, sort_order)`；
- 所有外键启用 `PRAGMA foreign_keys = ON`；
- 数据库启用 WAL，并为 Flutter 与 Android 小组件设置有限 busy timeout；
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

## 7. 备份格式

备份是版本化二进制容器：

```text
magic | format_version | kdf_params | salt | nonce | encrypted_payload | auth_tag
```

明文 payload 为规范化 JSON：

- 使用稳定字段名和排序；
- 64 位整数以 JSON 字符串编码，避免平台精度损失；
- 不包含 `scheduled_notifications`、`widget_bindings` 和应用锁密钥；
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
