# DailyGram 技术架构

## 1. 架构结论

DailyGram 采用 Flutter 共享应用主体，加少量平台适配：

- Flutter/Dart：界面、业务规则、仓储、统计、备份和跨端提醒计划；
- Kotlin：Android App Widget、桌面动作接收、开机/时区/权限变化后的提醒恢复；
- Swift：仅封装 iOS 必需的平台能力；
- SQLite：业务数据唯一权威来源；
- 系统安全存储：应用锁相关密钥和开关；
- 系统本地通知：不依赖服务器。

可交互架构图：[dailygram-architecture.html](diagrams/dailygram-architecture.html)。
对应源文件为 [dailygram.architecture.json](diagrams/dailygram.architecture.json)，
确定性门禁和视觉检查结果见[验证记录](diagrams/VALIDATION.md)。

## 2. 分层

```text
Presentation
  View + ViewModel
        ↓
Domain
  Use Cases + pure rules
        ↓
Data
  Repository interfaces + implementations
        ↓
Services
  SQLite / local notifications / files / secure storage / native bridge
```

采用 Flutter 官方架构指南中 View、ViewModel、Repository、Service 的职责划分，并只在跨多个仓储的复杂规则中增加 Use Case。参考：

- [Flutter Guide to app architecture](https://docs.flutter.dev/app-architecture/guide)
- [Flutter SQL persistent storage architecture](https://docs.flutter.dev/app-architecture/design-patterns/sql)
- [Flutter platform channels](https://docs.flutter.dev/resources/architectural-overview#platform-channels)

## 3. 模块边界

```text
lib/
  app/                 # 启动、路由、主题、国际化
  core/                # 时间、错误、结果类型、数据库契约
  features/
    today/
    habits/
    calendar/
    statistics/
    anniversaries/
    reminders/
    backup/
    settings/
  platform/            # Dart 侧平台接口，不放业务规则

android/
  widget/              # AppWidget UI 与动作
  reminders/           # Boot/Timezone/Exact-alarm receivers
  database_contract/   # 受限的 SQLite UPSERT 与查询

ios/
  Runner/              # 最薄的平台适配
```

模块依赖规则：

1. Feature 之间不直接访问对方数据库表；
2. View 不直接调用数据库或平台插件；
3. Repository 是业务数据的 source of truth；
4. Android 原生代码只能通过公开数据库契约访问允许的表和列；
5. 平台插件封装在 Service 后，领域规则不得依赖插件类型；
6. 统计只读权威数据，不维护第二套可漂移的统计表。

## 4. 状态管理与导航

- 状态管理：Riverpod，只负责依赖注入、异步状态和页面状态；
- 领域模型保持普通 Dart 类型，不继承 Riverpod 类型；
- 导航：声明式路由，深链只覆盖今天、习惯详情和纪念日详情；
- 平台通知不得传入任意路由字符串，只传版本化目标类型和实体 ID；冷启动时由 Dart
  暂存一次性启动目标，启动门完成本地状态检查后再构造并消费内部路由；
- 表单未保存离开时需要确认；
- 失败通过封闭的领域错误类型传递，不向 UI 暴露 SQLite/平台异常。

依赖版本在工程初始化阶段基于实际 Flutter SDK 锁定，本方案不虚构版本号。

## 5. 本地数据库

Flutter 侧使用 Drift 管理 schema、迁移和类型安全查询；底层仍为 SQLite。Android 小组件使用 Kotlin 的受限数据库网关访问同一个 SQLite 文件。

共享契约对 Android 小组件只开放固定、可枚举的 surface：

- 在 `widget_refresh_snapshot` 短只读事务中批量读取 binding、换日设置、active habits、
  Today/Single 所需排期、暂停、记录和提醒投影；非空 habit ID 集合去重且最多 500 项；
- 通过独立 `widget_binding_upsert`、`widget_binding_reconcile`、`widget_binding_delete` 和
  `widget_binding_rollback` 短事务保存、对账、删除或补偿单条 binding；
- 通过 `record_write` 事务登记 operation receipt、回读并核对完整身份、读取 habit/schedule/
  pause/current/generation，再按 `(habit_id, business_date)` UPSERT 一条 `habit_records`；
- 记录提交后只读最新 reminder requested generation，并进入既有 WorkManager 协调；
- 所有 SQL、列、谓词、参数、顺序、结果基数和影响行数均由当前 schema v5 authority 冻结，调用方
  不能传入任意 SQL 或列名。

原生模块不得：

- 修改习惯定义或计划版本；
- 执行批量迁移；
- 删除历史；
- 计算完整统计。

并发策略：

- SQLite WAL；
- 短事务；
- 有界 busy timeout；
- 记录 UPSERT 幂等；
- schema 版本不匹配时小组件拒绝写入并提示打开应用完成升级。

### 5.1 M7 统计读取与失效

- schema v5 为习惯生命周期增加可迁移边界；统计不新增持久化汇总表，权威数据仍是 habit、
  schedule version、pause 与 record；
- `StatisticsReadRepository` 在单个 SQLite 事务内以固定四次批量查询读取 habits、schedules、
  pauses、records；空集合或倒置范围在本地返回空快照且零 SQL；
- 纯投影使用固定宽度日期 radix 与单向游标，保持 `O(D+S+P+R)`；周 quota 归属周一所在月；
  legacy mixed week 按 quota/weekday 子区间兼容投影，仅冲突 quota target、重叠等领域矛盾
  fail closed，暂停和 lifecycle exclusion 日期从目标分母与连续性中排除；
- lifetime store 以不可变月段摘要和 generation fence 合并，写提交后由唯一
  `HabitProjectionInvalidator` 精确失效 calendar/period/trend/lifetime；失败或 rollback 不失效；
- Riverpod family 使用 family+key generation identity、引用计数观察和 autoDispose，晚到结果、
  dispose ABA 与外部 resume 均不能覆盖新快照或泄漏 key。

## 6. Android 小组件

Android 官方把可勾选集合项归为集合/控制型小组件。DailyGram 采用“展示投影 + 直接写权威记录”的方式，避免要求 Flutter 进程常驻。参考 [Android App widgets overview](https://developer.android.com/develop/ui/views/appwidgets/overview)。

动作流程：

1. 用户点击显式 PendingIntent；普通动作 immutable，集合 template 仅保留 Android 协议要求的
   最小 mutable，并由行 fill-in 提供完整冻结身份；
2. 私有 `WidgetActionReceiver` 在 `goAsync()` 前严格验证 action、package、component、data URI、
   extras、provider/widget/habit/date/action/operation；
3. Kotlin 使用当前 IANA 时区与换日分钟重算业务日，不接受渲染时旧日期直接写入；
4. 在 `record_write` 短事务中登记并回读 receipt，核对 habit/schedule/pause/current/generation，
   再原子 UPSERT 当日记录；duplicate 不重复写记录或推进 generation；
5. 提交后刷新全部 live binding，并读取最新 reminder generation 进入既有 WorkManager；数据库
   busy 或 enqueue 失败使用同 operation 的私有有界 Alarm 重试；
6. Flutter 重新启动时从同一 SQLite 自然读取最新数据；平台 launch payload 只允许 closed
   `today`/`habitId`，由 Dart 校验目标后构造内部路由。

小组件只重复两条不可避免的纯规则：业务日计算和达标判断。两端使用同一份 fixture 契约测试，防止漂移。

## 7. 提醒架构

### 7.1 计划与执行分离

实现状态边界：M4A 已落地以下 Dart/SQLite 部分并通过真实文件与性能门禁：提醒配置、
`ReminderEligibilityEvaluator`、`ReminderPlanner`、`ReminderReconciler`、generation CAS、
取消债务和 invalidation trigger。Android Scheduler、Receiver、WorkManager、权限/通知通道、
系统恢复与通知一次性启动目标已由 M4B 落地并通过 API 36 完整矩阵；页面、诊断和 Xiaomi
真机验收仍是 M4C 目标。

- 用户配置由提醒配置表保存，是业务源数据；`scheduled_notifications` 只是可清空重建的
  本地调度投影；
- Dart `ReminderPlanner`：根据习惯、排期版本、暂停、记录、业务日和设备时间生成有界
  的未来 7 个自然日习惯候选，并从同一 schema v5 快照生成纪念日候选；owner union 与公平选择
  保证两类提醒共享容量但身份互不混淆；
- Dart `ReminderReconciler`：比较期望计划与调度投影，按稳定 ID 幂等新增、取消和重试；
- Dart `LocalNotificationScheduler`：封装调度、取消、权限、平台能力和诊断的跨平台接口；
- Android Scheduler：通过 Kotlin 把具体计划映射到 AlarmManager 和 NotificationManager，
  并响应重启、时间/时区和权限能力变化；
- Android Receiver：只对提醒运行时投影执行受限读写；通过 `scheduled → fired` 条件更新
  取得单次展示权，或在通知权限不可用时执行 `scheduled → suppressed`；不得修改习惯、
  提醒配置或打卡记录等业务源数据；
- iOS Scheduler：后续通过 Swift 把同一计划映射到 `UNUserNotificationCenter`。

习惯达标时取消当前业务日所有未触发的普通提醒和追提醒；撤销达标时只恢复未来计划。
追提醒只挂在当天最后一个普通提醒后，Planner 不允许追提醒跨业务日。相同业务输入产生
相同稳定计划 ID，平台调用失败后由下一次协调继续收敛。

### 7.2 M6 纪念日提醒扩展

- schema v4 新增 `anniversaries` 与 `anniversary_reminders` 权威表，`scheduled_notifications`
  继续是可重建投影；
- `lunar 1.7.8` 只通过 `LunarCalendarAdapter` 使用；事务服务在写入前验证 1900～2100、实际
  闰月存在性与农历月长，第三方类型不越过适配器边界；
- occurrence 使用设备当前本地自然日而非习惯业务日；年度缺失闰月按冻结规则回落，单次不存在
  闰月或越界直接封闭失败；
- anniversary payload v2 只含 owner identity 与最小名称快照。Kotlin 从冻结调度投影消费，
  不临时读取纪念日业务表拼通知；
- 通知启动目标是版本化 `anniversaryId`，Android 与 Dart 都执行 exact-shape/owner 校验和
  generation fence；删除、归档或过期目标安全回今天页，不接受任意 route。

业务写入不能等待系统 API，但必须先在同一 SQLite 事务中通过轻量 invalidation trigger 把
受影响的 `scheduled` 投影转为 `cancel_pending` 并推进协调 generation。触发器不复制每周
目标等业务规则，只负责立即封锁旧广播。Android 所有协调入口统一进入唯一 WorkManager
任务；前台和后台不得各自直接运行 Reconciler。one-off work 使用锁定版插件的
`ExistingWorkPolicy.update`，在 Android 映射到 `APPEND_OR_REPLACE`，避免 KEEP 在任务退出
竞态中吞掉新请求。Worker 循环处理 generation，直至已完成 generation 追上已请求 generation；
多余后继任务检测到无新 generation 后立即退出。

Android Scheduler MethodChannel 由仓库内 Android-only 本地 Flutter plugin 提供，作为 path
dependency 进入 GeneratedPluginRegistrant；因此前台 engine 与 WorkManager headless engine
注册同一桥接。不得把提醒通道只挂在 `MainActivity`，否则后台 Dart 无法调用平台执行器。

取消采用数据库优先的状态机：先提交 `scheduled → cancel_pending` 封锁展示权，再调用平台
取消，成功后进入 `cancelled`，失败则重试。注册项在平台成功后才从 `planned` 进入
`scheduled`。同一稳定 ID 重排时递增 `schedule_revision`；Receiver 必须同时匹配稳定 ID、
`scheduled` 状态和 revision，防止取消并发或已经入队的旧广播误展示。

通知载荷采用最小展示快照，只允许习惯 ID、最长 60 字名称、提醒类型、业务日期、载荷版本、
调度 revision 和稳定标识所需字段；不接受任意路由、动作或完整习惯对象。Kotlin 只校验并
展示快照，不读取业务规则。习惯名称、归档状态、应用语言或后续通知隐私策略变化时，Dart
递增 revision 并重排未来项；删除后的残留广播因投影不存在而拒绝。

提醒时间采用设备当前 IANA 时区的本地墙上时间。对业务日 `B`、换日分钟 `R` 和提醒分钟
`M`，`M >= R` 时使用日历日期 `B`，否则使用 `B + 1`，但业务归属仍为 `B`。DST 缺失时间
顺延到第一个有效时刻，重复时间只取较早 offset 的实例；追提醒按真实经过时长计算并重新
核对业务日，跨业务日即抑制。时间、时区或换日变化只重排未来项，不补发过去项。

每项计划的过期时间取同习惯同业务日下一项严格更晚提醒、本项后 120 分钟和业务日结束
三者最早值；DST 顺延后处于同一 instant 的多项互不作为彼此的过期上界。
DST 解析后若触发 instant 与业务日结束重合或不存在正展示窗口，只跳过该候选，不延长到
业务日之外，也不影响其他候选继续规划。
系统延迟造成多项同时到达时，Receiver 在单事务中只展示最新且未过期的一项；更早项进入
`superseded`，过期项进入 `stale`。终态保留 14 天后清理，尚未完成平台取消的
`cancel_pending` 不得清理。

每周目标按候选业务日所在的周一至周日独立计算，并解析该日生效的 schedule version；
本周达标只抑制本周余下项，下周从该周真实记录重新计数。今天页到期优先级必须复用共享
`ReminderEligibilityEvaluator`，不得根据通知是否实际送达或在 UI 层复制周期规则。

平台 Scheduler 必须报告可注册容量。Android M4 使用 128 个全局系统闹钟预算：先为每个
启用提醒的习惯公平保留最近一次未来提醒，再按触发时间和稳定 ID 填满剩余预算；超额候选
保留为 `planned`。若启用习惯本身超过预算，也必须确定性选择并显示容量诊断。后续 iOS
通过同一容量接口使用自己的预算，不复制候选选择规则。

Apple 的本地通知由系统在应用未运行时交付；任务完成后应按标识取消尚未触发请求。参考 [Scheduling a notification locally](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app)。

### 7.2 Android 准点策略

默认采用普通本地提醒。只有用户明确选择“尽量准点”时才请求系统允许的精确闹钟能力；权限不可用时降级并显示状态。Android 官方说明精确闹钟受特殊权限和省电策略约束，权限变化后需重新安排。参考 [Android Schedule alarms](https://developer.android.com/develop/background-work/services/alarms)。

Android minSdk 28 下，普通模式使用 `setAndAllowWhileIdle(RTC_WAKEUP, ...)`，精确模式在能力
允许时使用 `setExactAndAllowWhileIdle(RTC_WAKEUP, ...)`。检查后若因权限竞态抛出
`SecurityException`，单项降级为普通模式并记录实际 `scheduled_mode`，不终止整批协调。

Android 使用可由用户授予和撤销的 `SCHEDULE_EXACT_ALARM`，不使用受发布政策限制更严的
`USE_EXACT_ALARM`。每次安排精确闹钟前调用 `canScheduleExactAlarms()`：授权广播到达时
立即协调；撤销权限会导致系统停止应用并取消未来精确闹钟，因此只能在用户下次启动或
恢复应用时检测、降级并重建普通提醒，不承诺撤销瞬间自动恢复。

通知权限只在用户首次主动开启提醒时请求。拒绝后继续保存用户配置，但不注册无法展示的
正式通知；应用恢复前台并检测到权限重新可用后自动协调。通知点击只负责打开对应习惯
详情，M4 不在广播接收器中直接写入打卡记录。

若用户在系统已有闹钟后关闭通知权限，Receiver 触发时必须实时检查：匹配稳定 ID、
`scheduled` 状态和 revision 后转为 `suppressed`，记录封闭原因 `permission_blocked`，不调用
通知接口，并请求协调剩余未来项。权限恢复后只安排未来提醒，不补发过去项。`fired` 仅表示
展示权已消费并把请求交给系统，不是送达或用户已读回执。

Android 使用固定渠道 `habit_reminders_v1`，初始 `IMPORTANCE_DEFAULT`，类别
`CATEGORY_REMINDER`。有效通知能力要求运行时权限、应用整体通知开关和渠道重要级别非
`NONE` 同时成立；渠道关闭使用 `suppressed/channel_blocked`，并在设置页提供渠道级系统
入口。测试提醒复用正式渠道但使用独立 ID。应用不得新建渠道绕过用户设置，只能更新渠道
名称和说明。

Android Receiver 打开数据库时必须通过 schema 与 minimum-reader gate，并沿用外键、WAL、
3 秒 `busy_timeout` 和短事务。通知展示前执行同时带 `status = 'scheduled'` 与
`schedule_revision` 前置条件的原子更新；只有影响 1 行才能展示。重复广播、待取消或已取消
状态、旧 revision、数据库繁忙、版本不兼容或非法载荷均安全拒绝展示，等待后续
Reconciler 收敛。

闹钟 PendingIntent 以显式 Receiver、固定 action、完整稳定 ID 与 revision data URI 作为
身份，extras 不参与匹配；使用 immutable flag。通知以完整稳定 ID 为 tag，因此 Android
整数哈希不承担唯一身份。`BOOT_COMPLETED` 仅在凭据存储可用后恢复已确认的未来投影，
`MY_PACKAGE_REPLACED`、时间/时区变化和 12 小时周期安全网统一请求唯一协调 Worker；原生
Receiver 不执行 schema 迁移。

不承诺绕过 Xiaomi 或其他厂商的后台限制。Beta 必须记录：

- 通知权限；
- 精确闹钟能力；
- 省电策略提示是否完成；
- 最近一次协调结果；
- 最近一次系统恢复事件。
- 当前已注册数量及等待容量数量。

### 7.3 iOS 有界调度

iOS 采用滚动窗口安排未来提醒，不一次展开无限重复：

- 优先安排最近触发项；
- 应用启动、恢复前台、数据变化和时区变化时补齐；
- 提醒 ID 稳定，可精确取消；
- 超出窗口的计划仍保留在数据库，可在后续协调时进入系统队列。

M4 只交付共享 Dart 规则、Scheduler 抽象和 Android 实现，不宣称 iOS 通知已经交付。
iOS 实现进入后续跨平台阶段时必须复用稳定 ID、达标取消和追提醒规则，不另写一套业务
语义。

## 8. 备份与恢复

备份服务只依赖 Repository 和文件 Service：

1. 开启一致性读事务；
2. 导出规范化 DTO；
3. 写入临时明文缓冲；
4. 使用密码派生密钥并执行认证加密；
5. 只把加密容器交给系统文件保存界面；
6. 及时清理临时缓冲。

恢复流程：

1. 读取容器头并拒绝未知版本；
2. 验证密码和认证标签；
3. 解析到临时数据库；
4. 执行 schema、外键、计数和业务约束检查；
5. 在保留旧库回滚点的前提下原子替换；
6. 重建提醒投影；
7. Android 刷新全部小组件；
8. 成功后删除回滚临时文件。

## 9. 安全边界

- 无账号、无服务器、无远程配置；
- Android manifest 不声明网络权限；
- Android 禁用系统 Auto Backup，并排除云端备份与设备迁移；只有用户主动生成的
  加密备份可离开应用沙箱；
- iOS/Flutter 代码不包含网络 client 和联网 SDK；
- 数据库默认由 OS sandbox 保护；
- 应用锁密钥进入系统安全存储，不进入 SQLite 或备份；
- 备份使用认证加密，密码不落盘；
- 日志默认不记录习惯名称、纪念日名称和备份路径；
- 依赖审计阻止意外引入统计、广告或联网 SDK。

## 10. 测试结构

| 层级 | 重点 |
|---|---|
| Dart 单元测试 | 业务日、周期、达标、连续性、农历、提醒计划、统计 |
| Repository 测试 | CRUD、事务、迁移、级联、导入失败回滚 |
| Widget 契约测试 | Kotlin 与 Dart fixture 一致、UPSERT 幂等、schema 不匹配 |
| Flutter widget test | 页面状态、表单、主题、大字体、错误恢复 |
| Android instrumentation | AppWidget 点击、重启恢复、权限变化 |
| iOS Simulator | 主流程、通知调度接口、文件导入导出 |
| Golden test | 公历/农历边界、时区、换日、周跨界 |

## 11. 技术风险

| 风险 | 影响 | 控制措施 |
|---|---|---|
| Flutter 与 Kotlin 同库写入 | 记录冲突或锁等待 | WAL、短事务、契约测试、schema gate |
| Xiaomi 后台限制 | 提醒延迟或丢失 | 真机矩阵、权限诊断、明确降级 |
| iOS 无真机 | Beta 结论不完整 | 标记 Simulator 预览，不宣称真机通过 |
| 农历边界差异 | 提醒日期错误 | 纯 Dart 算法、固定 fixture、闰月规则 |
| 备份密码遗忘 | 无法恢复 | 导出前明确提示，不保存弱恢复通道 |
| 无在线崩溃上报 | 难以远程定位 | 本地脱敏诊断导出 |

## 12. 当前环境事实

2026-08-14 检查结果：

- Java 21 可用；
- Flutter 3.44.8、Dart 3.12.2 已安装，CLI 遥测已关闭；
- Android SDK、Command-line Tools、API 28/36 与 ARM64 模拟器可用；
- Android 9 / API 28 与 Android 16 / API 36 模拟器均已完成 ADB 和 closed matrix 验证；
- M5 小组件 Task 1～8 完成，API 36 自动化、性能、视觉宿主、冷进程和正式 APK/AAR
  子门通过；API 28/36 closed matrix 均已在 ARM64 AVD 通过；
- M7 Task 1～11 完成，API 28/36 plugin 180/180、App 16/16；P-008～P-010、500 习惯、
  10 年 dense history、视觉/进程恢复、Debug/Release 产物与 evidence fail-closed 门均 GREEN；
- 当前 `xcode-select` 指向 Command Line Tools；
- `simctl` 不可用，说明完整 Xcode/iOS Simulator 尚未就绪。

Android 工程初始化条件已满足。iOS 构建仍需完整 Xcode、iOS Simulator
和 CocoaPods；真实 Launcher/TalkBack 以及 Xiaomi 真机连接、系统版本和最终矩阵按计划留到 M9。
