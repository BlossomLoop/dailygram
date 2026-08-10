# DailyGram M5 Android 桌面小组件设计

> 状态：产品交互与技术架构已确认；真机启动器验收统一延后到最终设备阶段。

## 1. 目标

在不启动 Flutter 进程、不依赖网络服务的前提下，提供“今日列表”和“单习惯”两类
Android 桌面小组件。用户可从支持动作的尺寸直接写入权威 SQLite，应用再次打开时
立即读取同一结果。

M5 交付 FR-WIDGET-001～007，只实现 Android 小组件。iOS 小组件、HarmonyOS NEXT
卡片、任意数值输入和实时后台计时不在本阶段范围内。

## 2. 已确认的产品行为

### 2.1 今日列表

- 小尺寸只显示今日完成数/总数，点击进入应用今天页；
- 中尺寸最多展示 3 个当前应执行习惯及其快捷动作，溢出时显示“还有 N 项”；
- 大尺寸展示更多当前应执行习惯，使用 Android 集合型 RemoteViews；
- 列表顺序复用应用今天页顺序：未完成且普通提醒已到者优先，其次按用户排序，
  已完成者最后；
- 暂停、未开始、已归档、当天不执行的固定星期习惯不进入列表。

### 2.2 单习惯

- 配置时只能选择未归档习惯；
- 展示名称、今日值、每日目标和本周进度；
- 只提供一个主要记录动作；
- 习惯归档或删除后显示“需要重新配置”，不得自动绑定其他习惯；
- 点击非动作区域进入对应习惯详情。

### 2.3 四种记录动作

- 完成型：在完成和未完成之间切换；
- 计次型：每次增加 1；
- 数值型：增加习惯中保存的 `widget_step_milli`；
- 时长型：增加习惯中保存的 `widget_step_milli`，UI 使用分钟展示；
- 首版不提供任意数值输入、长按连续增加或实时计时。

## 3. 架构选择

采用 Android 原生 RemoteViews、AppWidgetProvider、私有 BroadcastReceiver 和 Kotlin
受限 SQLite 网关，不引入 Jetpack Glance 或第三方 Flutter 小组件插件。

选择原因：

- 小组件在 Flutter 进程未运行时仍需读取和写入权威数据库；
- 现有提醒插件已建立严格数据库契约、schema gate、短事务和封闭错误码模式；
- RemoteViews 覆盖 API 28～36，依赖和 APK 体积变化最小；
- 原生实现可以精确限制 SQL、Intent、PendingIntent 和日志边界。

### 3.1 组件边界

| 单元 | 职责 | 禁止事项 |
|---|---|---|
| Widget database contract | 冻结固定 SELECT/UPSERT/CAS 和事务顺序 | 运行时拼 SQL、读取未授权列 |
| Widget projection gateway | 读取设置、绑定、习惯、周期和当日记录 | 修改习惯定义或计划版本 |
| Widget record gateway | 原子写一条当日记录并返回结果投影 | 统计重算、批量业务写入 |
| Today AppWidgetProvider | 小/中/大尺寸渲染与打开今天页 | 持有业务状态 |
| Single AppWidgetProvider | 单习惯渲染与配置失效状态 | 自动改绑习惯 |
| Widget action receiver | 严格解析点击身份并调用写网关 | 接受隐式广播或任意 extras |
| Widget refresh coordinator | 刷新受影响实例并推进提醒协调 | 将 SQLite 之外的数据作为权威 |
| Configuration activity | 选择习惯、保存/删除绑定 | 执行业务记录写入 |

## 4. 数据契约

SQLite 继续是唯一权威来源。Android 侧只允许以下固定操作：

1. 读取 singleton app settings 中的换日分钟；
2. 读取指定 widget 绑定；
3. 读取所有 widget 绑定用于刷新；
4. 读取指定业务日的 today projection；
5. 读取单习惯 projection；
6. UPSERT 指定 `(habit_id, business_date)` 的一条 `habit_records`；
7. 向现有 `habit_record_operations` 插入一次小组件 operation receipt；
8. 创建、更新或删除一条 `widget_bindings`；
9. 成功写记录后推进 reminder requested generation。

所有操作进入数据库 authority JSON，并由 Dart 与 Kotlin structure-only validator 独立
校验，不以 SHA 摘要代替语义校验。

### 4.1 业务日

Kotlin 使用设备 IANA 时区、当前 wall clock 和 `rollover_minute` 计算业务日。算法只重复
Flutter 业务日规则中无法避免的最小部分，并通过同一组固定 fixture 覆盖：

- 换日前后边界；
- DST 缺失/重复时段；
- UTC、Asia/Shanghai 及带夏令时区域；
- 无效时区和 Int64 时间边界。

### 4.2 达标判定

写入事务根据习惯 `record_type`、`daily_target_value_milli` 和新值计算
`is_complete`。计次、数值和时长值必须为非负有符号 64 位整数；加法溢出时整体拒绝，
不得截断或环绕。

### 4.3 幂等身份

每次点击包含固定 action、显式 receiver component、widget ID、habit ID、业务日、动作类型
和 operation ID。Receiver 先完成完整结构/类型/范围校验，再开启数据库事务。operation
receipt 已存在时返回重复结果，不再次修改记录。

## 5. 写入与刷新流程

```text
RemoteViews click
  -> explicit immutable PendingIntent
  -> private WidgetActionReceiver
  -> strict trigger parsing
  -> schema/integrity preflight
  -> short SQLite transaction
       insert habit_record_operations receipt
       read habit + schedule + current record
       compute next value + completion
       upsert one habit_record
       advance reminder generation
  -> commit
  -> refresh every binding for the affected habit and today list
  -> enqueue existing reminder reconciliation work
```

数据库提交是动作成功的边界。RemoteViews 刷新或 WorkManager 入队失败不回滚已提交记录；
后续系统刷新、应用 resumed 协调或周期安全网恢复派生状态。

## 6. 刷新来源

小组件必须在以下事件后刷新：

- 小组件动作成功；
- 应用内记录新增、修改、归零或删除；
- 习惯创建、编辑、排序、暂停、恢复、归档或删除；
- 周期版本生效；
- 换日时间、系统时间或时区变化；
- 应用升级、数据库迁移完成、设备重启；
- 小组件增加、删除、尺寸变化或重新配置；
- 备份恢复成功（M8 接线）。

M5 只建立刷新接口和当前已存在事件的接线；M6/M8 在各自实现时调用同一接口，不在 M5
预建纪念日或备份业务。

## 7. 错误处理与安全

| 场景 | 行为 |
|---|---|
| 数据库 busy/locked | 有界短重试；失败保留旧显示并记录 `DATABASE_BUSY` |
| schema 未来版本 | 禁止读写，显示“打开应用完成升级” |
| 数据库损坏/完整性失败 | 禁止写入，不删除或替换数据库/sidecar |
| widget/habit/action 身份不匹配 | `NO_OP`，不打开数据库写事务 |
| 习惯归档、删除或当天不可执行 | 刷新为不可用/无动作状态 |
| 值溢出、配置非法 | 整体回滚并返回封闭错误码 |
| 写入成功、刷新失败 | 保留记录，等待下一刷新来源恢复 |
| 重复 operation ID | 返回既有结果，不重复写入 |

生产日志只允许封闭错误码、操作类别和平台 widget ID；不得记录习惯名称、habit ID、记录
值、数据库路径、payload 或原始异常文本。

Receiver、Service 和 Provider 使用显式 component。普通动作和打开应用 PendingIntent 使用
immutable 标志；集合行点击因 Android `fillInIntent` 协议只允许 template 最小 mutable，template
预先固定 package、显式 receiver component 和 action，所有 fill-in 字段仍由 Receiver 作为不可信
输入重新核对。身份字段进入 data URI，extras 只保留固定闭合字段。记录动作 Receiver 保持
`exported=false`；
配置 Activity 因 Android Launcher 协议必须 `exported=true`，但只声明标准
`android.appwidget.action.APPWIDGET_CONFIGURE`，并在访问数据库前严格校验
`EXTRA_APPWIDGET_ID`、widget kind 和当前绑定。

## 8. UI 与可访问性

- 使用现有低饱和绿色和中性色，不增加独立品牌主题；
- 状态同时使用文字/图标，不只依赖颜色；
- 所有动作满足 Android 小组件推荐触控尺寸；
- 支持系统大字体；空间不足时优先保留名称、当前值和主动作；
- 错误状态给出“打开应用”或“重新配置”的明确下一步；
- 小尺寸不放置直接打卡动作，避免拥挤和误触；
- 深色模式使用 Android night 资源，不用纯黑背景或低对比度灰字。

## 9. 测试策略

### 9.1 Dart/Kotlin 共享契约

- 业务日与 DST fixture；
- 四种记录类型、步长、达标和溢出；
- today/single projection 固定字段和排序；
- authority operation/transaction exact shape；
- schema v1/v2/v3 与 future/corrupt fixture。

### 9.2 Kotlin JVM

- trigger/PendingIntent 严格身份；
- 复用 `habit_record_operations` 的 operation receipt 幂等；
- SQL 参数绑定与 transaction 顺序；
- widget 尺寸分类和 RemoteViews 状态映射；
- 所有封闭错误码。

### 9.3 Android instrumentation

- Flutter 进程未运行时完成写入；
- 四种记录动作和 Flutter 重新打开后的即时可见性；
- 快速重复点击只应用一次；
- 数据库 busy、future schema、corrupt、归档/删除和溢出；
- 小/中/大尺寸、配置、重新配置、删除和刷新；
- 换日、时间、时区、重启和升级广播；
- 正式 APK/AAR 不包含 androidTest fixture、runner 或测试资源。

### 9.4 设备边界

开发阶段在 API 36 完成自动化和真实 APK 走查，并建立 API 28 自动化兼容门。Xiaomi
启动器的添加、缩放、移除、重新配置、锁屏/省电和后台对照矩阵统一延后到 M9 最终真机
验收，不阻塞 M5 功能代码进入完成状态，但 M5 设备状态保持“待真机验收”。

## 10. 交付切片

1. 冻结 widget authority、共享规则 fixture 和 Kotlin validator；
2. 实现 projection/record/binding 三个受限数据库网关；
3. 实现 action receiver、幂等写入和提醒 generation 接线；
4. 实现今日列表 RemoteViews 与尺寸适配；
5. 实现单习惯 RemoteViews 和配置 Activity；
6. 接入应用内变化、系统事件和生命周期刷新；
7. 完成 API 36/API 28 自动化、真实 APK 走查和产物隔离；
8. 刷新需求追踪，记录“小组件功能完成、Xiaomi 真机验收待 M9”。

每个切片严格按 RED → GREEN → 相关回归 → 独立复审执行，不提前实现 M6 纪念日、
M7 统计或 M8 备份。

## 11. 完成条件

- 两类小组件和冻结的尺寸行为全部实现；
- Flutter 未运行时四类记录动作可直接写入 SQLite；
- 快速重复、数据库忙、future/corrupt、归档/删除和溢出全部 fail-closed；
- 应用重新打开立即看到同一权威记录；
- 当前业务变化和系统事件可以刷新所有相关实例；
- API 36 和 API 28 自动化、Debug/Release 构建、产物隔离及全仓回归通过；
- 需求台账明确区分功能完成与 Xiaomi 真机待验收；
- 无新增网络依赖、无 PII 日志、无未决 P0/P1。
