# M4 本地提醒设计

> 状态：G1/G2/G3、M4A 与 M4B Task 0～6 已完成；当前进入 M4C 页面与设备验收
> 日期：2026-08-03  
> 里程碑：M4 本地提醒  
> 覆盖：FR-REMINDER-001～008、P-015、P-019 的提醒诊断部分，以及
> FR-TODAY-001 的“已到提醒时间优先”

工作包归属见
[`REQUIREMENTS_TRACEABILITY.md`](../../REQUIREMENTS_TRACEABILITY.md) 的 M4A～M4C；
本文件只记录 M4 设计，不作为任务完成状态来源。

## 1. 背景与目标

M3 已完成习惯创建、管理、今天打卡和历史记录闭环，但提醒配置、系统调度、
权限诊断和提醒优先级仍不可达。M4 要在不引入云端服务、不声明网络权限的前提下，
完成 Android 本地提醒闭环，并保持 Dart 业务核心可供后续 iOS 适配器复用。

本设计坚持“计划与执行分离”：Dart 是提醒业务规则的唯一权威来源，平台原生层只
执行具体系统通知、报告系统能力并响应系统生命周期事件。

## 2. 范围

### 2.1 本阶段交付

- 创建和编辑习惯时配置最多 3 个普通提醒时间；
- 每个习惯独立配置 0～3 次追提醒及其间隔；
- 达标、撤销达标、暂停、恢复、归档、删除、周期编辑、换日和时区变化后的协调；
- Android 普通闹钟、可选精确闹钟、通知点击深链和权限降级；
- Android 进程回收、任务划除、设备重启和权限变化后的恢复；
- 提醒与权限页面、提醒诊断及测试通知；
- 今天页“已到提醒时间且未完成”的排序优先级；
- 跨平台调度抽象以及 iOS 可复用的 Dart 规则契约；
- schema v2 到 schema v3 的迁移和回归 fixture。

### 2.2 明确不交付

- 纪念日及纪念日提前提醒，统一留在 M6；
- Android 桌面小组件，留在 M5；
- 通知栏直接完成或增加记录；
- iOS Swift 调度实现及 iOS 设备验收；
- M8 的通知内容隐藏、应用锁和诊断导出；
- 绕过 Xiaomi 或其他厂商省电限制的非官方方案；
- 云端推送、账号、同步、统计或崩溃上报服务。

## 3. 已确认的产品规则

### 3.1 普通提醒

- 提醒默认关闭；用户主动开启时必须确认第一个时间；
- 时间选择器初始显示 20:00，但未确认前不保存、不申请权限；
- 每个习惯最多 3 个普通提醒时间，自动升序、禁止重复；
- 固定星期和每周目标两种周期均支持多提醒；
- 每周目标未完成时，在每个未暂停日正常提醒；达到本周目标后取消本周剩余提醒，
  下周自动恢复；
- 当习惯达到当前业务日目标时，取消当天所有未触发的普通提醒和追提醒；
- 撤销或降低记录导致重新未达标时，只恢复尚未过期的提醒，不补发已经错过的提醒。

### 3.2 追提醒

- 追提醒只挂在当天最后一个普通提醒之后；
- 次数范围 0～3，默认 2；0 等价于关闭；
- 间隔按习惯独立配置，可选 10、30、60、120 分钟，默认 30 分钟；
- 应用级默认值只用于新建习惯，不回写已有习惯；
- 追提醒不得跨越当前业务日边界，也不顺延到下一业务日。

### 3.3 权限与精度

- 仅在用户首次主动开启提醒时请求通知权限；
- 权限拒绝后保留配置，不重复弹框，并提供系统设置入口；
- 重新授权后自动协调所有有效提醒；
- 默认使用普通系统闹钟；“尽量准点”是应用级可选增强；
- 精确闹钟能力不可用时自动降级为普通闹钟，提醒配置继续有效；
- 对 Xiaomi 后台限制只展示诊断和官方系统入口，不宣称已经绕过。

### 3.4 通知交互

- 通知显示习惯名称以及普通提醒或追提醒文案；
- 点击通知进入对应习惯详情；
- M4 不提供通知栏写入记录的动作；
- M8 增加“隐藏通知名称”后，通过载荷版本升级和重新协调替换现有通知内容。

底层既有 `notification_privacy=true` 时，M4 已生成不含习惯名称的通用快照；M8 负责提供
设置界面，而不是到 M8 才开始执行已有隐私值。

## 4. 总体架构

```text
Flutter 页面 / ViewModel
        │
        ▼
ReminderConfigRepository ──► SQLite 用户配置
        │
        ▼
ReminderPlanner（纯 Dart 规则）
        │ 期望的具体通知
        ▼
ReminderReconciler ────────► scheduled_notifications 投影
        │ 差异集合
        ▼
LocalNotificationScheduler（Dart 抽象）
        ├── AndroidSchedulerBridge ──► Kotlin / AlarmManager / NotificationManager
        └── IOSNotificationScheduler ─► Swift / UNUserNotificationCenter（M4 不实现）
```

### 4.1 Dart 组件

- `ReminderPlanner`：根据业务日、习惯周期、暂停、完成状态、提醒时间和权限能力生成
  有界的期望计划；不访问 Flutter UI 或平台 API；
- `ReminderReconciler`：比较期望计划和现有投影，生成新增、更新、取消集合；相同输入
  重复执行不得产生额外副作用；
- `ReminderConfigRepository`：在单事务中保存配置和时间，负责数量、唯一性和枚举校验；
- `ReminderDiagnosticsRepository`：保存最近协调结果和最近系统恢复事件，不保存习惯名称；
- `LocalNotificationScheduler`：调度、取消、权限查询、精确闹钟能力查询、打开系统设置和
  测试提醒的跨平台接口。

### 4.2 Android 组件

- `DailygramReminderScheduler`：把具体计划映射为普通或精确的一次性闹钟；
- `ReminderAlarmReceiver`：校验载荷版本和稳定 ID，展示通知，并请求补齐滚动窗口；
- `ReminderSystemEventReceiver`：接收开机、时间、时区和精确闹钟授权事件；权限撤销在
  下次应用启动或恢复前台时检测；
- `ReminderRefreshWorker`：在后台启动受约束的 Dart 协调入口，复用同一 Planner；
- `ReminderInvalidationTriggers`：只把受业务写入影响的 `scheduled` 投影转为
  `cancel_pending` 并推进协调 generation，不复制周期或达标规则；
- `ReminderNotificationFactory`：创建稳定通知渠道和版本化通知载荷；
- `ReminderPlatformGateway`：对提醒运行时投影实施最小读写，不在 Kotlin 复制完整习惯规则，
  也不得修改习惯、提醒配置或打卡记录等业务源数据。

Android 和 Dart 对稳定 ID、业务日期、UTC 时间及载荷格式使用同一组 fixture 契约测试。

M4B Task 0 精确锁定 `workmanager: 0.9.0+3`，使用 `@pragma('vm:entry-point')` 的后台 dispatcher
和独立 headless composition root；不从后台 isolate 读取前台 Riverpod 容器。平台 Scheduler
通过仓库内 Android-only 本地 Flutter plugin 注册，使 GeneratedPluginRegistrant 在前台与
headless engine 都安装同一 MethodChannel；不得只在 `MainActivity` 注册。该版本已有稳定
使用窗口，避免直接采用评审当天刚发布的 0.10.x。只有真实 schema v3 数据库、重复任务、
进程回收和重启验证通过后才保留依赖；失败则删除依赖并停止 M4B 重新设计。

## 5. schema v3

M4 从当前 schema v2 升级到 schema v3。用户配置和运行时投影严格分离。

### 5.1 `habit_reminder_configs`

每个习惯最多一行，是追提醒和总开关的用户配置源。

| 字段 | 类型 | 约束 |
|---|---|---|
| `habit_id` | TEXT | PK，FK → `habits.id`，级联删除 |
| `enabled` | INTEGER | 0/1 |
| `follow_up_count` | INTEGER | 0～3，默认 2 |
| `follow_up_interval_minutes` | INTEGER | 10/30/60/120，默认 30 |
| `created_at_utc` | INTEGER | 非空 |
| `updated_at_utc` | INTEGER | 非空 |

### 5.2 `habit_reminder_times`

每行代表一个普通提醒时间。

| 字段 | 类型 | 约束 |
|---|---|---|
| `id` | TEXT | PK |
| `habit_id` | TEXT | FK → `habits.id`，级联删除 |
| `minute_of_day` | INTEGER | 0～1439 |
| `created_at_utc` | INTEGER | 非空 |
| `updated_at_utc` | INTEGER | 非空 |

同一习惯的 `(habit_id, minute_of_day)` 唯一。最多 3 行由仓储事务校验，迁移、导入和
契约测试必须拒绝超过上限的数据。配置开启时必须至少存在一行时间。`minute_of_day` 表示
设备当前 IANA 时区中的本地墙上时间，不是固定 UTC 时刻。

### 5.3 `scheduled_notifications`

该表是可重建投影，不进入备份，也不作为用户配置来源。

| 字段 | 类型 | 约束 |
|---|---|---|
| `id` | TEXT | PK，跨平台稳定 ID |
| `owner_type` | TEXT | M4 只写 `habit`；结构允许 M6 扩展 |
| `owner_id` | TEXT | 习惯 ID |
| `source_time_id` | TEXT | 普通提醒时间 ID |
| `business_date` | TEXT | ISO 本地业务日期 |
| `fire_at_utc` | INTEGER | 非空 |
| `expires_at_utc` | INTEGER | 非空且大于触发时间；超时后不展示 |
| `kind` | TEXT | `primary/follow_up`；M6 扩展 `anniversary` |
| `sequence` | INTEGER | 普通提醒为 0，追提醒为 1～3 |
| `status` | TEXT | `planned/scheduled/cancel_pending/cancelled/fired/suppressed` |
| `schedule_revision` | INTEGER | 从 1 开始；每次重排同一稳定 ID 时递增 |
| `terminal_reason` | TEXT | 可空；`suppressed` 时为封闭原因码 |
| `scheduled_mode` | TEXT | 可空；实际注册为 `ordinary/exact` |
| `payload_version` | INTEGER | 非空 |
| `payload` | TEXT | 最小版本化通知快照 JSON，不写入日志 |
| `updated_at_utc` | INTEGER | 非空 |

索引覆盖 `(owner_type, owner_id)`、`(status, fire_at_utc)` 和
`(source_time_id, fire_at_utc)`。稳定文本 ID 由 `owner_type`、`owner_id`、稳定的
`source_time_id`、业务日期、类型和序号共同确定；普通提醒的序号仍固定为 0，多普通时间依靠
`source_time_id` 区分。配置连续保存时，同一 `minute_of_day` 必须保留原 time ID 与创建时间；
只有新增分钟生成新 ID，删除分钟移除对应 ID。
Android 闹钟身份使用完整稳定 ID 与 `schedule_revision` 组成的显式 data URI；PendingIntent
extras 不参与身份判断。通知使用完整稳定 ID 作为 tag，因此不需要把易碰撞的 Android 整数
ID 持久化为跨平台投影字段。

M4 `payload` 只允许稳定 ID、习惯 ID、最长 60 字的名称快照、提醒类型、业务日期、
`payload_version` 和 `schedule_revision`；不得携带任意路由、任意动作或完整习惯对象。Kotlin
只校验并展示快照，不在触发时读取业务规则。习惯名称、归档状态、应用语言或后续通知隐私
策略变化时，Reconciler 必须递增 revision 并替换所有未来快照。

删除习惯时，提醒配置和时间由外键级联删除；调度投影不得立即删除，而是在同一事务中转为
`cancel_pending`，保留完整 PendingIntent 身份供 Worker 取消系统闹钟。取消完成后才进入
`cancelled` 并按保留策略清理。残留广播会因状态不匹配而拒绝展示。

### 5.4 `reminder_runtime_state`

单例设备运行状态，不进入备份：

- 最近协调时间、结果和脱敏错误码；
- 最近系统恢复事件及时间；
- 最近成功注册、取消和待重试数量；
- 当前投影载荷版本。
- 已请求和已完成的协调 generation；重复触发只推进 generation，不并行执行协调器。

通知权限和精确闹钟能力始终实时查询系统，不把过期权限快照当作权威状态。`fired` 仅表示
Receiver 已取得单次展示权并把请求交给系统，不表示用户实际看到；`suppressed` 表示该次
提醒因已知阻断原因终止，且不得补发。

### 5.5 应用设置

`app_settings` 的封闭键集合增加：

- `reminder_precision_mode`：`ordinary/exact_preferred`；
- 复用现有 `follow_up_default` 复合键作为新习惯的追提醒默认值，不新增重复次数/间隔键；
- 复用现有 `notification_privacy`；值为 `true` 时 M4 直接生成匿名通知快照，M8 只补 UI。

schema v3 对现有 `follow_up_default` 做兼容归一化：缺失时写入默认
`{"enabled":true,"interval_minutes":30,"count":2}`；遗留的非 10/30/60/120 间隔归一到
30 分钟。`notification_privacy` 缺失时写入 `false`，不得覆盖已有 `true`。

## 6. 调度与协调

### 6.1 有界滚动窗口

Dart Planner 以快照时设备本地自然日为基准，生成本地 today 到 today+6 七个自然日内的具体
候选计划；窗口上界是本地 today+7 的首个有效午夜 instant。为覆盖换日前时段，Planner 可多
评估相邻业务日，但最终只保留 `fire_at_utc > captured_at_utc` 且严格早于窗口上界的候选。
平台只接收一次性闹钟，不接收无限
重复规则。Android M4 的全局注册预算为 128 个系统闹钟：先按每个启用习惯的最近一次
未来提醒进行公平保底，再把剩余候选按 `fire_at_utc`、稳定 ID 排序填满预算。超过预算的
候选保留为 `planned`，不得删除配置或假装已经注册。

若启用提醒的习惯本身超过平台预算，仍按最近触发时间和稳定 ID 确定性选择，并在诊断页
明确显示容量不足；不得通过无限增加系统闹钟掩盖问题。Scheduler 通过跨平台接口报告容量，
后续 iOS 可使用自己的预算，不复制 Planner 规则。M4B Task 0 可依据 API 36 与 Xiaomi
实测下调 Android 预算，但不得取消容量保护或在无证据时扩大预算。

每次闹钟触发后，Receiver 请求 `ReminderRefreshWorker` 补齐下一批；应用启动、恢复
前台、配置变化和系统事件也会触发补齐。后台协调仍进入 Dart Planner，不在 Kotlin
重新判断固定星期、周目标、暂停和达标规则。

### 6.2 时间与业务日映射

对业务日 `B`、换日分钟 `R` 和普通提醒分钟 `M`：`M >= R` 时使用日历日期 `B`，
`M < R` 时使用日历日期 `B + 1`，但投影仍归属业务日 `B`。提醒跟随设备当前 IANA 时区的
本地墙上时间；旅行切换时区后仍在新时区的相同本地时间触发，不固定原 UTC 时刻。

夏令时开始造成目标本地时间不存在时，顺延到跳变后的第一个有效时刻；夏令时结束造成
目标时间重复时，只选择较早 offset 的实例。追提醒从最后一次普通提醒的实际触发 instant
增加真实经过分钟，再用业务日计算器核对归属；跨业务日则不生成。系统时间、时区或换日
设置变化时只重建未来项并递增 revision，不补发过去项。

每项候选同时计算 `expires_at_utc`：取“同一习惯、同一业务日的下一项严格更晚触发时间”、
“本项触发后 120 分钟”和“业务日结束 instant”三者最早值。Receiver 因系统延迟同时看到
多项已到期计划时，只展示最新且尚未过期的一项；更早项转为 `suppressed/superseded`，已过期
项转为 `suppressed/stale`，避免解锁后通知风暴。

### 6.3 协调顺序

1. 在一致性读取中取得习惯、周期版本、暂停、记录、提醒配置、换日设置和当前时区；
2. Planner 生成期望计划；
3. Reconciler 与投影比较，先确定取消、再确定新增或更新；
4. 新增项先保持 `planned`，平台注册成功后再标记 `scheduled`；若进程在两步间退出，
   Receiver 会保守拒绝，后续协调以相同 PendingIntent 幂等修复；
5. 取消项先以事务从 `scheduled` 转为 `cancel_pending`，立即封锁展示权，再调用平台取消；
   成功后标记 `cancelled`，失败则保留 `cancel_pending` 待重试；
6. 同一稳定 ID 因时间、时区或配置变化重排时递增 `schedule_revision`，旧广播不可取得展示权；
7. 写入脱敏运行诊断；
8. 下一次协调再次收敛，不依赖上一次调用恰好完整成功。

每周目标按候选业务日所在的周一至周日独立计算：先解析该业务日生效的 schedule version，
再统计同周已达标业务日。当前周达标只抑制当前周余下候选；跨入下一周时完成数从该周真实
记录重新计算，通常为 0，不继承上一周结果。暂停日不生成提醒，也不计为完成日；历史记录
更正会使受影响习惯的未来投影先失效再重算。

用户配置事务不与不可回滚的系统 API 假装组成分布式事务。系统调度失败时，用户配置
仍成功保存，页面显示“配置已保存，但系统调度需要重试”。

所有会改变提醒有效性的业务写入，包括记录、习惯、周期版本、暂停、提醒配置和相关全局
设置，必须在同一 SQLite 事务中通过轻量触发器把受影响的 `scheduled` 行转为
`cancel_pending` 并递增 `requested_generation`。触发器不判断每周目标等业务规则，只负责
立即封锁旧广播；事务提交后再请求唯一后台协调任务。即使提交后进程崩溃，旧提醒也无法
展示，周期性恢复任务会完成取消和重建。

Android 不允许前台与后台各自直接运行 Reconciler。所有入口只推进 generation，并以唯一
WorkManager 名称 `dailygram-reminder-reconcile`、`ExistingWorkPolicy.update` 合并；锁定版插件
在 Android 映射为 `APPEND_OR_REPLACE`，因此运行中任务不会被取消，新请求也不会在任务退出
竞态中丢失。Worker 处理捕获的 generation 后再次检查；若 requested 已前进则继续收敛，
后继任务发现 `completed_generation == requested_generation` 时立即成功退出。测试通知不经过
该业务队列。

### 6.4 触发协调的事件

- 应用启动、恢复前台；
- 提醒触发后的窗口补齐；
- 设备启动完成；
- 系统时间、时区变化；
- 精确闹钟授权广播、应用启动时检测到能力撤销、通知权限重新获得；
- 习惯名称、提醒配置、周期、暂停、状态或删除变化；
- 应用语言变化，以及 M8 引入后的通知隐私策略变化；
- 记录达到目标或撤销达标；
- 换日时间变化。

系统事件并发或重复到达时，使用唯一 WorkManager、协调 generation 和稳定计划 ID 合并，
不依赖单个 Dart isolate 内的内存锁。

### 6.5 权限拒绝与恢复

通知权限不可用时保留用户配置和 `planned` 投影，但不注册无法展示的系统通知。
应用恢复前台时实时重新查询权限；权限可用后自动协调。拒绝后不循环请求权限，只展示
状态和“前往系统设置”。若权限是在系统已有闹钟后被关闭，Receiver 实时检查权限，并通过
带 ID、`scheduled` 状态和 revision 前置条件的更新把本次计划转为 `suppressed`，原因码为
`permission_blocked`，随后请求协调剩余未来计划。权限恢复后只重排未来项，不补发过去项。

“尽量准点”开启但系统能力不可用时，Scheduler 使用普通闹钟并返回降级状态；诊断页
展示降级，不把它视为配置丢失。

有效通知能力要求应用级通知权限、应用整体通知开关和固定提醒渠道同时可用。任一层被关闭
都不得伪装为正常；渠道关闭时，本次计划转为 `suppressed`，原因码为 `channel_blocked`，
未来计划由 Reconciler 取消，配置继续保留。能力恢复后只重排未来项。

## 7. 页面与交互

### 7.1 习惯表单和详情

- 表单提醒区默认关闭；开启后立即选择第一个时间；
- 时间以升序标签展示，可修改和删除；达到 3 个后隐藏添加按钮并说明上限；
- 追提醒区展示次数、间隔和“从最后一个普通提醒开始”的说明；
- 权限受限时允许保存，但明确区分“已保存”和“已生效”；
- 习惯详情展示提醒摘要，例如“08:00、18:00 · 追提醒 2 次，每 30 分钟”。

### 7.2 提醒与权限页

设置首页增加 `/settings/reminders` 入口，页面包含：

- 通知权限及申请/系统设置入口；
- “尽量准点”开关和精确闹钟能力；
- 已启用提醒的习惯数量；
- 最近协调结果；
- Xiaomi/系统省电限制说明和系统入口；
- 用户主动触发的“10 秒后发送测试提醒”。

### 7.3 本地诊断页

新增 `/settings/diagnostics`。M4 只展示已实现的提醒诊断；M5 和 M8 后续追加小组件、
数据库健康和脱敏导出。页面不放置不可操作的未来模块。

### 7.4 今天页与深链

排序键调整为：

```text
(是否已完成, 未完成且是否已经到过普通提醒时间, 用户 sort_order, habit_id)
```

其中未完成且已到提醒时间的习惯优先，已完成习惯仍在最后。提醒是否“已到”由当前
业务日期和用户配置计算，不依赖系统通知是否因权限原因实际展示。页面必须复用共享
`ReminderEligibilityEvaluator`，包含周期版本、暂停、周目标、换日和本地时间，不得在 UI
层复制一套简化判断。

点击通知进入 `/habits/:habitId`。目标不存在、已归档或载荷版本不支持时安全回到今天页，
不得崩溃或展示已删除名称。

冷启动通知不得直接绕过 `/startup`：Android 只传 `habitId` 和 `payloadVersion`，Dart
暂存一次性启动目标；启动门完成本地设置读取后优先消费有效目标，再构造内部详情路由。
热启动直接消费，同一 Intent 不得重复导航。首次引导未完成时先完成引导，再处理仍有效
的待启动目标。

## 8. Android 平台细节

- 使用固定通知渠道 ID；渠道名称可本地化，ID 永不随文案变化；
- 固定 ID 为 `habit_reminders_v1`，初始 `IMPORTANCE_DEFAULT`、类别为 `CATEGORY_REMINDER`；
  应用不得创建新渠道绕过用户设置，只能更新名称和说明；
- 有效能力同时检查运行时权限、应用整体开关和渠道 `importance != NONE`；诊断页分别展示
  应用权限与渠道阻断，并提供对应系统设置入口；
- 普通模式使用非精确一次性闹钟；精确模式仅在系统能力允许时使用精确 API；
- minSdk 28 下，普通模式使用 `setAndAllowWhileIdle(RTC_WAKEUP, ...)`，精确模式在能力允许
  时使用 `setExactAndAllowWhileIdle(RTC_WAKEUP, ...)`；每次平台返回实际 `scheduled_mode`；
- 使用 `SCHEDULE_EXACT_ALARM`；每次精确调度前检查 `canScheduleExactAlarms()`，不声明
  受发布政策限制更严的 `USE_EXACT_ALARM`；
- 闹钟 PendingIntent 使用显式 Receiver、包名、固定 action，以及包含完整稳定 ID 与 revision
  的 data URI；extras 不参与身份，使用 `FLAG_IMMUTABLE | FLAG_UPDATE_CURRENT`；
- Receiver 在展示前实时检查通知能力，并在一个短事务内处理同习惯、同业务日所有
  `fire_at_utc <= now` 的 `scheduled` 行：过期项标为 `suppressed/stale`，尚有效时只把最新
  一项转为 `fired`，其余转为 `suppressed/superseded`；仅该事务选中的一项取得展示权；
- 权限不可用时以相同前置条件执行 `scheduled → suppressed`，写入封闭
  `terminal_reason = permission_blocked`，不调用通知接口，也不补发；
- `BOOT_COMPLETED` 在用户解锁后的凭据存储可用阶段，通过 schema gate 幂等恢复仍为
  `scheduled` 的未来项，再请求唯一 Worker 补齐；不声明 Direct Boot；
- `MY_PACKAGE_REPLACED`、时间和时区变化只推进 generation 并请求 Worker；若 schema 仍为
  v2，原生端不迁移，Worker 通过 Drift 升级到 v3 后协调；
- 增加一个无网络约束的 12 小时周期性安全网；所有一次性触发仍合并到同一唯一工作；
- 时间跳变后取消旧计划并只重建未来项，不补发过去项；
- 精确调度检查与系统调用间若发生权限竞态并抛出 `SecurityException`，该项立即降级为普通
  模式并记录封闭诊断码，不让单项失败中断整批；
- 用户手动“强行停止”后，系统可能阻止闹钟、广播和 Worker，必须再次打开应用；
- Manifest 不声明 `INTERNET`，新增权限和 Receiver 必须保持最小暴露面；
- 外部不可伪造内部提醒广播，导出组件必须有明确理由和权限边界。

原生数据库连接必须先通过 schema v3 与 minimum-reader gate，沿用外键、WAL 和 3 秒
`busy_timeout`。数据库繁忙、版本不兼容或载荷非法时安全拒绝展示，不读取或记录可能过期的
通知正文；平台层只记录封闭诊断码，并交由后续 Reconciler 收敛。

## 9. 错误处理与诊断

- 平台调用按项返回成功、已存在、权限受限、能力降级或可重试失败；
- 单项失败不回滚其他已成功调度项；
- 诊断只记录稳定 ID、计数、时间、系统能力和封闭错误码，不记录习惯名称或通知正文；
- 载荷解析、所有者缺失、版本不支持和数据库升级中均安全拒绝执行；
- 载荷拒绝任意路由、未知提醒类型、超长展示字段和与投影不一致的 revision；
- 测试通知与正式提醒使用可区分的稳定 ID，测试不得污染正式投影；
- 测试通知使用同一正式渠道和独立测试 ID，才能验证真实渠道能力；
- Xiaomi 诊断只描述当前可观察状态、可能影响和修复入口，不承诺送达时间。
- 达到平台容量时记录已注册数、等待数和封闭结果码；不记录习惯名称，并在诊断页说明
  较远提醒正在等待调度。
- `fired` 只表示展示权已被消费，不作为系统送达或用户已读证据；通知接口异常写入脱敏
  运行诊断，过去提醒不自动重试，防止重复通知。
- 每次协调把已过期 `planned` 转为 `suppressed/past_due`；`fired/suppressed/cancelled` 保留
  14 天后批量清理，`cancel_pending` 未完成平台取消前不得清理。

## 10. 测试策略

### 10.1 自动化测试

- Dart 规则：固定星期、每周目标、暂停、换日、时区、多个提醒、追提醒、达标与撤销；
- 每周窗口：周日跨周、未来 schedule version、历史记录更正、暂停与下周计数重置；
- 边界：重复时间、超过上限、追提醒跨业务日、过期提醒不补发；
- 时间：上海 00:00/04:00 换日、纽约 DST 缺失/重复时刻、跨午夜追提醒和手动切换时区；
- 延迟投递：同习惯多项合并、120 分钟上限、下一提醒截断、业务日结束和终态清理；
- 数据库：v2→v3、约束、级联、事务回滚、孤儿清理、投影重建；
- Reconciler：新增、取消、部分失败、权限变化、幂等和并发合并；
- Flutter：提醒表单、权限状态、设置/诊断、今天排序和通知深链；
- Kotlin：载荷拒绝、稳定 ID、重复广播、开机恢复和普通/精确降级；
- 跨端 fixture：业务日期、UTC、通知 ID 和载荷解析一致。
- 通知快照：改名前后 revision、未知类型、超长字段、旧载荷版本和恶意路由字段拒绝。

### 10.2 API 36 模拟器

安装真实 APK 验证权限允许/拒绝/撤销/恢复、多提醒、追提醒、达标取消、撤销恢复、
进程划除、重启、时间和时区变化、通知点击、测试提醒及诊断状态。

### 10.3 Xiaomi 真机

记录机型、系统版本和省电状态，在默认省电与允许后台两种状态下验证锁屏、进程回收、
重启、权限诊断和提醒延迟。用户主动强行停止作为系统边界单独记录。

### 10.4 完成门槛

必须通过：格式化、静态分析、完整 Flutter 测试、Android 测试、Debug APK、发布清单
检查、API 36 模拟器路径和 Xiaomi 真机矩阵。若 Xiaomi 未连接，只能标记为
“功能完成、真机验收待完成”，不能把 M4 记为完成。

M4 仅验证 iOS 调度接口和纯 Dart 可复用规则，不宣称 iOS 通知已交付；
`IMPLEMENTATION_PLAN.md` 中原有的 iOS Simulator 验收表述需要据此修正。

## 11. 文档与状态闭环

实施过程中按任务刷新本详细计划；每个任务记录代码、测试、设备证据和遗留项。M4
结束时同步更新：

- `PRD.md` 的需求完成证据；
- `DATA_MODEL.md` 的 schema v3；
- `ARCHITECTURE.md` 的平台执行细节；
- `PAGES.md` 的新入口和页面状态；
- `IMPLEMENTATION_PLAN.md` 的验收边界；
- `DELIVERY_STATUS.md` 的功能、测试、设备和发布结论。
- `REQUIREMENTS_TRACEABILITY.md` 的设计、执行计划和门禁链接。

## 12. 主要风险与控制

| 风险 | 控制 |
|---|---|
| 系统调度与数据库事务不能原子提交 | `cancel_pending`、schedule revision、可重建投影和幂等重试 |
| Android 后台限制导致补齐延迟 | 7 天候选窗口、128 个全局预算、多个恢复触发点和可见诊断 |
| 大量习惯耗尽系统调度容量 | 每习惯最近一次公平保底、确定性排序和容量诊断 |
| Kotlin 与 Dart 契约漂移 | 共享 fixture，只在 Kotlin 保留平台执行逻辑 |
| 通知 ID 冲突或无法精确取消 | PendingIntent data URI 使用完整稳定 ID + revision；通知 tag 仅使用完整稳定 ID |
| 业务写入后协调前旧提醒触发 | 同事务 invalidation trigger 先转 `cancel_pending` |
| 多 isolate/重复系统事件并发协调 | 唯一 WorkManager + generation 合并，不直接并行运行 Reconciler |
| 时间/时区/换日变化导致旧提醒 | 系统事件触发全量协调，只保留未来项 |
| 用户误以为强行停止后仍能提醒 | 权限页和诊断页明确说明系统边界 |
| 后续 M6/M8 扩展破坏现有提醒 | owner/kind 和 payload 版本化，投影可全量重建 |

## 13. 设计结论

M4 采用“共享 Dart 计划器与协调器 + Android Kotlin 原生执行适配器”的方案。
它在 Android 上提供可验证的系统生命周期恢复，同时把跨平台业务规则、用户配置和
调度投影保留在共享层。iOS 后续只需实现同一 Scheduler 接口和平台窗口策略，不需要
重写习惯提醒规则。

## 14. G2 工程评审决策

### 14.1 后台补齐阻断性 Task 0（已确认）

M4B 的第一项必须先证明后台补齐技术闭环，不与页面开发并行：

1. 前台 Flutter 进程不存在时，Android 后台任务能启动受约束的 Dart 入口；
2. 后台入口能打开真实 schema v3 数据库并执行一次幂等协调；
3. API 36 验证任务重复触发、数据库忙、载荷版本错误、任务划除、系统回收进程和重启；
4. 失败时记录封闭错误码并安全重试，不清空用户配置或已有有效闹钟；
5. 任一核心路径无法证明时，停止 M4B 后续实现并重新评估滚动窗口与后台执行策略，
   不继续开发页面掩盖架构失败。

该 Task 0 只验证平台到 Dart、数据库和协调器的最小闭环，不提前实现完整提醒页面。

### 14.2 精确闹钟权限撤销边界（已确认）

- 获得 `SCHEDULE_EXACT_ALARM` 授权广播后立即重新协调；
- 每次精确调度前重新检查 `canScheduleExactAlarms()`；
- 权限被撤销时，Android 会停止应用并取消未来精确闹钟，M4 不承诺此刻在后台自动改排；
- 用户下次启动或恢复应用时检测撤销状态，自动降级为普通闹钟并重建提醒；
- 提醒与权限页展示真实恢复状态，不把系统停止边界伪装为应用已即时处理。

### 14.3 通知冷启动目标保留（已确认）

- Android 通知 Intent 只携带 `habitId` 和 `payloadVersion`，不接受任意路由字符串；
- Dart 使用一次性待处理启动目标穿过现有 `/startup` gate；
- 首次引导完成后优先消费有效目标；热启动直接处理，重复 Intent 只消费一次；
- 目标已删除、已归档或载荷版本不支持时回到今天页并显示安全提示；
- M4C 自动化覆盖冷启动、热启动、重复点击、目标失效和首次引导未完成。

### 14.4 原生提醒投影最小写入（已确认）

- Kotlin 只读取 schema 元数据、目标提醒投影及必要运行状态；
- Kotlin 的常规投影写入仅限 `scheduled → fired`；通知权限不可用时可按相同条件执行
  `scheduled → suppressed` 并写入封闭原因码；
- Kotlin 不得写入习惯、提醒配置、提醒时间或打卡记录等业务源数据；
- 原生连接沿用 schema/minimum-reader gate、外键、WAL、3 秒 `busy_timeout` 和短事务；
- 数据库繁忙、版本不兼容、载荷非法或状态已变化时拒绝展示，由后续协调恢复；
- Dart 与 Kotlin 共享 fixture，覆盖合法触发、重复广播、已取消、版本错误和数据库繁忙。

### 14.5 全局调度容量与公平性（已确认）

- Planner 生成设备本地 today 到 today+6 七个自然日窗口内的候选，Android M4 最多注册
  128 个系统闹钟；
- 先为每个启用提醒的习惯选择最近一次未来提醒，再按时间和稳定 ID 填充剩余预算；
- 超额候选保留 `planned`，触发、启动、恢复、配置变化和系统事件后继续补齐；
- 容量不足必须进入脱敏诊断并在页面可见，不得丢弃配置或标记为已注册；
- Task 0 可根据 API 36 与 Xiaomi 证据下调预算，但不得取消全局预算；
- 平台适配器报告容量，后续 iOS 使用自己的预算而不复制共享选择规则。

### 14.6 取消竞态与调度 revision（已确认）

- 投影状态增加 `cancel_pending`，字段增加从 1 开始的 `schedule_revision`；
- 取消时先提交 `scheduled → cancel_pending` 封锁展示权，再取消系统闹钟；成功后进入
  `cancelled`，失败保留待取消状态并重试；
- 注册成功后才从 `planned` 进入 `scheduled`；中途崩溃时保守拒绝展示，后续幂等修复；
- 时间、时区或配置变化导致同一稳定 ID 重排时递增 revision；
- Receiver 仅在 ID、`scheduled` 状态和 revision 全部匹配时执行 `scheduled → fired`；
- 自动化覆盖取消并发广播、重排旧广播、注册后崩溃、取消失败和重复协调。

### 14.7 通知权限撤销后的终态（已确认）

- Receiver 每次触发实时检查通知权限，不把数据库权限快照当作权威；
- 权限不可用时，以稳定 ID、`scheduled` 状态和 revision 为条件转为 `suppressed`，原因码为
  `permission_blocked`，且不调用通知接口；
- Reconciler 取消其他已注册未来项并保留用户配置；权限恢复后只重排未来项；
- `suppressed` 及过去提醒不得补发；`fired` 仅表示已取得展示权并交给系统，不代表已送达；
- 通知接口异常只写脱敏诊断，不重试过去通知，避免重复展示。

### 14.8 最小通知快照与内容重排（已确认）

- `payload` 只包含习惯 ID、最长 60 字名称快照、提醒类型、业务日期、载荷版本、调度 revision
  和稳定标识所需字段；
- 载荷不得包含任意路由、任意操作或完整习惯对象；Kotlin 不在触发时读取业务规则；
- 名称、归档状态、应用语言或后续通知隐私策略变化时递增 revision 并重排未来项；
- 删除习惯后，残留广播因投影不存在或状态/revision 不匹配而安全拒绝；
- M8 隐藏名称只替换为匿名快照，不改变 Receiver 业务边界；
- 共享 fixture 覆盖字段上限、未知类型、旧版本、改名前旧 revision 和恶意路由字段。

### 14.9 本地墙上时间与 DST（已确认）

- 普通提醒时间跟随设备当前 IANA 时区的本地墙上时间，不固定原 UTC instant；
- `M >= rollover` 时归属业务日同名日历日期，`M < rollover` 时发生在下一日历日期；
- DST 缺失本地时间顺延到第一个有效时刻，重复本地时间只取较早 offset 的一次；
- 追提醒按真实经过分钟从普通提醒 instant 计算，再核对业务日，跨业务日即抑制；
- 时间、时区或换日变化后只重排未来项并递增 revision，不补发过去项；
- Dart/Kotlin fixture 覆盖上海换日、纽约 DST、跨午夜和手动时区切换。

### 14.10 固定通知渠道与分层能力（已确认）

- 使用固定 `habit_reminders_v1`，初始 `IMPORTANCE_DEFAULT`，类别 `CATEGORY_REMINDER`；
- 有效通知能力要求运行时权限、应用整体通知开关、渠道未关闭三项同时成立；
- 渠道关闭时转为 `suppressed/channel_blocked`，取消未来注册项但保留配置；
- 设置页区分权限和渠道问题，并打开对应系统设置；
- 测试提醒复用正式渠道但使用独立 ID，不污染正式投影；
- 不通过新建渠道绕过用户选择；只允许本地化更新渠道名称和说明。

### 14.11 延迟投递合并与过期策略（工程建议已采用）

- 每项过期时间取同习惯同业务日下一项严格更晚提醒、触发后 120 分钟、业务日结束三者最早值；
- DST 顺延后处于同一 instant 的多项互不作为彼此的过期上界；
- DST 解析后若触发 instant 与业务日结束重合或不存在正展示窗口，只跳过该候选，不延长到
  业务日之外，其他候选继续规划；
- Receiver 在单事务中只选择同习惯、同业务日最新且未过期的一项展示；
- 更早到期项进入 `suppressed/superseded`，过期项进入 `suppressed/stale`；
- 过期 `planned` 进入 `suppressed/past_due`，不补发；
- 终态保留 14 天后清理，`cancel_pending` 在平台取消完成前禁止清理；
- 自动化模拟 Doze/OEM 批量延迟，验证不会出现同一习惯通知风暴。

### 14.12 每周窗口与页面规则复用（工程建议已采用）

- 每周始终按业务日的周一至周日划分，并使用候选日实际生效的 schedule version；
- 每周目标只抑制达标周余下项，不把完成数继承到下一周；
- 暂停日不提醒且不计完成，历史记录更正触发未来计划重算；
- 今天页到期优先级复用 `ReminderEligibilityEvaluator`，不依赖系统是否实际展示通知；
- 自动化覆盖周日跨周、下周版本、撤销达标和页面/Planner 一致性。

### 14.13 既有设置键与隐私值（工程建议已采用）

- 保留现有 `follow_up_default` 复合键，不新增重复次数和间隔键；
- schema v3 补齐缺失默认值，并把遗留非预设间隔确定性归一为 30 分钟；
- 保留现有 `notification_privacy`，已有 `true` 从 M4 起生成匿名通知快照；
- M8 负责暴露通知隐私 UI，不得覆盖或延迟执行底层已有隐私值；
- 迁移测试覆盖缺失键、已有 true、遗留间隔和重复迁移。

### 14.14 事务失效与唯一协调通道（工程建议已采用）

- 业务写事务通过轻量 trigger 先把受影响 `scheduled` 行转为 `cancel_pending` 并推进 generation；
- trigger 不复制周期、暂停、周目标或达标算法；
- Android 前台、Receiver 和系统事件只请求唯一 WorkManager，不直接并行运行 Reconciler；
- Worker 循环至 `completed_generation == requested_generation`，重复事件自然合并；
- one-off work 使用 `ExistingWorkPolicy.update`/Android `APPEND_OR_REPLACE`，避免 KEEP 退出竞态
  吞掉最后一次 generation；
- 删除所有者时保留投影直至平台取消完成，残留广播因状态不匹配而拒绝；
- 12 小时周期任务作为进程崩溃后的安全网，强行停止仍按系统边界处理。

### 14.15 后台 Dart 依赖与阻断门（工程建议已采用）

- Task 0 精确锁定 `workmanager: 0.9.0+3`，不自动漂移到刚发布的 0.10.x；
- dispatcher 使用 VM entry-point，并创建独立 headless composition root；
- Scheduler MethodChannel 由本地 Android-only Flutter plugin 注册，前台和 headless engine
  都必须通过 GeneratedPluginRegistrant 获得；禁止只绑定 `MainActivity`；
- 后台入口只依赖数据库、时间、Planner、Reconciler 和平台 Scheduler，不依赖页面或前台 ref；
- API 36 必须证明前台进程不存在时打开真实 schema v3、幂等协调、重复任务和重启恢复；
- 任一核心路径失败即移除该依赖并停止 M4B，不用页面实现掩盖后台链路失败。

## 15. What already exists

- schema v2、Drift 迁移快照、`schema_metadata` 版本门、WAL、外键和 3 秒 busy timeout；
- IANA 时区、业务日、换日时间、DST 测试基础和设备时间 MethodChannel；
- 固定星期/每周目标 schedule version、暂停、达标、周目标与历史记录规则；
- 记录幂等写入、真实数据库事务、习惯 CRUD、归档/删除和 Riverpod 组合根；
- `/startup`、首次引导、习惯表单/详情、今天页、设置页与 go_router；
- `notification_privacy`、`follow_up_default` 两个既有设置契约；
- 592 项 M3 回归基线、数据库 fixture 生成器和 `tool/quality_gate.sh`。

当前不存在提醒 schema、Planner、Reconciler、后台 dispatcher、AlarmManager/Notification
代码、Android Receiver、提醒页面、Kotlin 测试或设备提醒证据。M4 不得把上述既有基础误记为
提醒功能已部分完成。

## 16. NOT in scope

- M5 Android 桌面小组件和原生打卡写入；
- M6 纪念日模型、页面及纪念日通知；
- M8 应用锁、通知隐私设置 UI、加密备份与诊断导出；
- iOS/鸿蒙通知执行器；M4 只交付共享 Scheduler 抽象和纯 Dart 规则；
- 通知栏完成、增加数值等业务写入动作；
- 云端同步、账号、推送服务、统计 SDK、远程配置和网络权限；
- 绕过 Xiaomi 强行停止、省电策略或 Android 系统限制；
- 自定义铃声、按习惯独立渠道和无限期精确闹钟。

## 17. 失败模式与恢复

| 失败模式 | 用户结果 | 安全行为 | 恢复入口 |
|---|---|---|---|
| schema v2 尚未迁移 | 原生端不读提醒表 | Receiver 拒绝，Worker 用 Drift 迁移 | 唯一 Worker/下次启动 |
| schema 更新于当前程序 | 不展示未知载荷 | minimum-reader gate 拒绝读写 | 安装兼容版本 |
| SQLite busy/损坏 | 本次不展示或不协调 | 3 秒超时、短事务、封闭错误码 | WorkManager 退避/诊断 |
| 重复广播/旧 revision | 不重复通知 | 条件终态转换影响 0 行 | 无需用户处理 |
| 记录达标后进程崩溃 | 旧提醒不展示 | 同事务先转 `cancel_pending` | 周期安全网完成取消 |
| 平台注册部分成功 | 部分未来项暂未生效 | 逐项结果，未确认项保持 `planned` | 下一 generation 重试 |
| 平台取消失败 | 系统项可能仍唤醒 | `cancel_pending` 已封锁展示 | 下一 generation 重试 |
| 通知权限/应用/渠道关闭 | 配置保存但不展示 | `suppressed`，不补发过去项 | 对应系统设置入口 |
| 精确能力撤销 | 精确项被系统取消 | 下次启动检测并降级普通模式 | 启动/恢复前台 |
| 时区、时间或换日变化 | 旧 UTC 计划失效 | revision 重排，仅保留未来项 | 系统事件 Worker |
| 多项被系统延迟 | 最多显示一条最新有效提醒 | `stale/superseded` 合并 | 自动完成 |
| 超过 128 系统预算 | 较远项等待 | 公平保底、容量诊断 | 触发后补齐 |
| 设备重启/应用升级 | 系统闹钟可能清空或 schema 旧 | schema gate、幂等恢复 | BOOT/REPLACED + Worker |
| WorkManager 回调未注册 | 窗口无法补齐 | Task 0 阻断后续实现 | 停止 M4B 重设方案 |
| Xiaomi 后台限制 | 提醒可能延迟 | 不虚假承诺，不引导绕过安全机制 | 诊断与系统入口 |
| 用户强行停止 | 所有后台能力可能停止 | 明确系统边界 | 用户再次打开应用 |

## 18. 实施工作包

### 18.1 M4A：提醒规则与 schema v3

1. 冻结 schema v3、迁移快照、设置归一化、约束、索引和 invalidation triggers；
2. 实现提醒配置领域模型、仓储和事务校验；
3. TDD 实现 `ReminderEligibilityEvaluator`、Planner、稳定 ID、DST、跨周与过期规则；
4. 以 fake Scheduler TDD 实现 Reconciler 状态机、容量、公平性、revision 和 generation；
5. 建立 Dart/Kotlin JSON fixture schema，完成迁移、规则、并发和性能回归。

### 18.2 M4B：Android 调度与恢复

0. 阻断性 Task 0：精确锁定 `workmanager: 0.9.0+3`，证明 headless Dart + schema v3；
1. 实现 Kotlin 载荷 codec、schema gate、最小投影网关和共享 fixture 测试；
2. 实现 AlarmManager 调度/取消、固定渠道、分层能力、稳定身份和 actual mode；
3. 实现 AlarmReceiver 的权限检查、批量延迟合并、终态 CAS 和 NotificationFactory；
4. 实现 BOOT/REPLACED/TIME/TIMEZONE/精确授权事件、唯一 Worker 和 12 小时安全网；
5. 实现通知冷/热启动目标桥接、深链去重、Android 单元与 instrumentation 测试；
6. 完成 API 36 进程回收、重启、权限与延迟矩阵，刷新工程证据。

### 18.3 M4C：页面、诊断与设备验收

1. 扩展习惯表单/详情的提醒配置、确认语义、错误定位和摘要；
2. 实现提醒与权限页、渠道/精确能力、测试提醒和修复入口；
3. 实现本地诊断页，展示 generation、容量、降级和脱敏错误码；
4. 今天页复用 eligibility evaluator 完成到期优先级；
5. 覆盖冷/热启动导航、首次引导、目标失效与页面状态；
6. 运行全仓门禁、真实 APK API 36 路径和 Xiaomi 真机矩阵，按证据关闭 M4。

## 19. 代码质量设计

- `lib/features/reminders/domain/` 只放纯模型、Planner 和 eligibility；不得依赖 Flutter；
- `application/` 放 Reconciler、协调 generation、headless composition root 和用例；
- `data/` 放 Drift 表、仓储、投影 DAO 和迁移；`presentation/` 放页面、控制器和 provider；
- Android 原生实现放在仓库内 `packages/dailygram_reminder_android` 本地 plugin，按
  scheduler/receiver/storage/notification 分责；`MainActivity` 保持无提醒业务；
- 新 provider 放独立 `reminder_providers.dart`，避免继续扩大现有 `app_providers.dart`；
- 平台结果使用封闭枚举/数据类，不传播裸字符串和任意异常；
- Dart 与 Kotlin 只共享版本化 fixture 和稳定值，不各自复制业务判断；
- 唯一新增运行时依赖暂定精确版本 `workmanager: 0.9.0+3`；Task 0 失败即移除；
- 本地 Android plugin 是仓库源码 path dependency，不引入第二个远程通知库；
- payload 上限 1 KiB、名称最多 60 Unicode code points；日志不含名称、正文或任意路径；
- Manifest 组件最小导出，PendingIntent immutable，不声明 `INTERNET`。

## 20. 测试覆盖设计

```text
纯 Dart 规则
  ├─ eligibility / 周目标 / 暂停 / DST / 换日
  └─ Planner / 稳定 ID / 过期 / 容量公平
             │
             ▼
schema v3 + Repository + invalidation triggers
             │
             ▼
Reconciler + fake platform + generation/失败注入
             │
       ┌─────┴─────┐
       ▼           ▼
Kotlin fixture   Flutter widget/UI
CAS/Receiver     表单/诊断/深链/排序
       └─────┬─────┘
             ▼
API 36 instrumentation + 真 APK
             │
             ▼
Xiaomi 锁屏/省电/重启/进程回收矩阵
```

自动化最低集合：

- Dart 单元：产品规则、边界、DST、跨周、容量、revision、过期和隐私快照；
- 数据库：v2→v3、重复迁移、旧设置归一化、CHECK、索引、trigger、终态清理；
- 应用：逐项平台失败、注册/取消崩溃点、generation 前进、重复 Worker、权限变化；
- Kotlin JVM：codec、Intent identity、稳定 tag、schema gate SQL 和结果映射；
- Android instrumentation：Receiver CAS、渠道、通知点击、系统事件和真实文件数据库竞争；
- Flutter widget/integration：开启确认、最多 3 项、权限受限、诊断、今天排序和启动目标；
- 性能：500 个启用习惯、21,000 个 7 日候选、128 个平台注册预算与终态清理。

持续门禁在现有 `tool/quality_gate.sh` 基础上加入 `:app:testDebugUnitTest`；设备阶段另跑
`:app:connectedDebugAndroidTest`。最终仍需格式、analyze、contract、迁移、integration、全量
Flutter test、Debug APK、Release merged manifest 和 APK 哈希。

## 21. 性能预算

| 路径 | 数据规模 | 预算 | 失败处理 |
|---|---:|---:|---|
| Planner 纯计算 | 500 习惯/21,000 候选 | 中位数 ≤250 ms，P95 ≤500 ms | 性能测试失败阻断 M4A |
| 快照批量读取 | 500 习惯/7 日数据 | ≤500 ms，固定查询数、禁止 N+1 | 增加索引/批量查询 |
| Reconciler diff | 21,000 候选 | ≤500 ms，不含系统 API | 哈希映射与批处理 |
| 平台注册/取消 | 最多 128 项 | 每批 32 项，后台总计 <10 分钟 | 逐项结果、退避重试 |
| Receiver DB 事务 | 同习惯同业务日最多 6 项 | P95 ≤50 ms，硬上限 3 秒 busy timeout | 拒绝展示并诊断 |
| 通知载荷 | 单项 | ≤1 KiB | 超限拒绝并 `payload_invalid` |
| 投影保留 | 终态 14 天 | 协调时分批清理，每批 ≤500 行 | 下次协调继续 |

性能数据必须使用 profile/debug 可复现基准分别标注；不能用单次热缓存结果宣称达标。

## 22. 串并行与 worktree 策略

- M4A → M4B Task 0 → M4B 其余任务 → M4C 为硬依赖链，禁止并行修改共享 schema/契约；
- M4B Task 0 未通过时，M4B 其余代码和 M4C 页面均不得开始；
- 同一工作包内按 TDD 顺序串行实现；独立只读评审可并行，但修改必须由主执行线整合；
- 当前远端基线为 `origin/main@778d4d2`；Task 2 已以 `f0feefe` 推送至
  `origin/codex/m4b-task2-alarm-scheduler`，当前 `codex/m4b-task4-system-recovery` 已完成
  M4B Task 4～6，下一执行门为 M4C；后续每个交付检查点从已验证基线创建 `codex/` 前缀任务分支，
  不直接在 `main` 上编码，也不跨检查点复用脏工作区；
- 每个工作包独立运行目标测试和相关回归，M4C 最终运行全仓及设备门禁；
- 未获明确确认，不执行 commit、push、全局安装、删除或其他高风险操作。

## 23. GSTACK REVIEW REPORT

| Review | Trigger | Why | Runs | Status | Findings |
|---|---|---|---:|---|---|
| CEO Review | `/plan-ceo-review` | Scope & strategy | 0 | NOT RUN | 产品行为由本轮逐项确认，未产生独立 CEO 日志 |
| Codex Review | `/codex review` | Independent 2nd opinion | 1 | CLEAR | 既有规划问题已解决，无当前未决项 |
| Eng Review | `/plan-eng-review` | Architecture & tests | 3 | CLEAR | 最新一轮 17 项问题全部折入设计，0 critical gaps |
| Design Review | `/plan-design-review` | UI/UX gaps | 0 | NOT RUN | 可操作 APK 产出后执行真机视觉评审 |
| DX Review | `/plan-devex-review` | Developer experience gaps | 0 | NOT RUN | M4A～M4C 实施中仅在开发体验出现问题时运行 |

**评审范围：** 已确认的 M4 产品行为、schema v3、共享 Planner/Reconciler、Android
AlarmManager/Notification/WorkManager、页面可达性、测试、性能、安全与恢复。

**主要修正：** 后台 Dart Task 0、headless plugin 注册、无丢唤醒的 WorkManager 链、精确权限
撤销、冷启动目标、原生最小写入、全局容量、取消 revision、权限/渠道终态、最小快照、DST、
延迟合并、既有设置复用、事务失效 trigger、唯一协调 generation、完整 Android 身份和 14 天
终态清理均已进入冻结设计。

**代码质量结论：** 采用 domain/application/data/presentation 分层，Android 原生组件分责；
拒绝 UI 复制业务规则、Kotlin 复制 Planner、重复设置键、整数哈希唯一身份和并行协调器。

**测试结论：** 规则、数据库、Reconciler、Kotlin、Flutter、instrumentation、API 36 和 Xiaomi
形成闭环。M4B Task 0 与 Xiaomi 真机是不可跳过的完成门；只有模拟器不能关闭 M4。

**性能结论：** 候选窗口 7 天、Android 预算 128、批量查询/差异计算、Receiver 小事务和
14 天清理均有明确上限；不允许 N+1 或无限系统闹钟。

**VERDICT:** CODEX + ENG CLEARED — G2 与 G3 已通过，M4A～M4C 三份详细计划已冻结；
M4A Task 1～6 与 M4B Task 0～6 已通过各自规格、代码质量和主流程门禁。Receiver、Android
正式通知、系统恢复、通知一次性导航与 API 36 外路径矩阵已完成；当前进入 M4C 页面和 Xiaomi
真机验收，M4 尚未关闭。

NO UNRESOLVED DECISIONS
