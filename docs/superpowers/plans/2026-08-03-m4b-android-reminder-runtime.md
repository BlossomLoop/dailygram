# DailyGram M4B Android 提醒执行与恢复实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans` or
> `superpowers:subagent-driven-development`; use `superpowers:test-driven-development` for each task and
> `superpowers:systematic-debugging` for any device/background failure. Task 0 is blocking.

**Goal:** 在 Android 上交付进程外可用的本地提醒执行器、通知 Receiver、系统恢复、权限/渠道
诊断和通知启动目标，使共享 Dart 计划在应用前台不存在时仍能由系统交付。

**Architecture:** `workmanager: 0.9.0+3` 启动 headless Dart composition root；仓库内
`dailygram_reminder_android` 本地 Flutter plugin 通过 GeneratedPluginRegistrant 同时注册到
前台和后台 engine。Dart 是唯一 Planner/Reconciler；Kotlin 只执行具体计划、最小投影 CAS、
通知展示和系统生命周期恢复。

**Tech Stack:** Flutter/Dart、workmanager 0.9.0+3、AndroidX WorkManager、Kotlin/JVM 17、
AlarmManager、NotificationManager、SQLiteDatabase、Android API 28～36。

**计划状态：** 已完成（2026-08-10）；Task 0～6 的代码、自动化、API 36 与独立复审已完成，
C1～C4 均已关闭；下一执行门为 M4C。

**远端基线：** `main` 与 `origin/main` 均为 `778d4d2`；M4 基础代码位于 `ecdda74`，计划与
交付状态位于 `7f623c2`，Task 2 开发检查点重置位于 `778d4d2`。Task 2 已以 `f0feefe`
推送至 `origin/codex/m4b-task2-alarm-scheduler`；当前任务分支为
`codex/m4b-task4-system-recovery`；Task 4 与 Task 5～6 代码已分别形成 `c551456`、`276c9a3`
检查点，门禁与文档已完成，尚未 push。

**前置：** M4A 完成且 schema v3/contract v3/共享 fixture 已冻结；用户明确授权项目依赖下载
后才能执行 Task 0。该授权和 Task 0 阻断门已关闭；Task 1～6 已按硬依赖链完成，M4C 前置已满足。

**范围：** FR-REMINDER-006～008，以及 FR-REMINDER-004/005 的 Android 执行部分；P-015、
P-019 的平台能力前置。无页面、不实现 iOS、不增加通知栏打卡动作。

---

## 1. 目标文件结构

| 文件/目录 | 职责 |
|---|---|
| `packages/dailygram_reminder_android/` | 仓库内 Android-only Flutter plugin |
| `.../scheduler/` | AlarmManager 注册、取消、容量与 actual mode |
| `.../storage/` | schema gate、contract codec、投影最小读写 |
| `.../receiver/` | Alarm、BOOT、TIME、PACKAGE、精确权限事件 |
| `.../notification/` | 固定渠道、通知构建、能力查询 |
| `lib/features/reminders/application/reminder_background_dispatcher.dart` | VM entry-point 与 headless root |
| `lib/features/reminders/data/method_channel_notification_scheduler.dart` | Dart 平台适配器 |
| `lib/features/reminders/application/pending_notification_target.dart` | 冷/热启动一次性目标 |

## 2. 硬依赖链

```text
Task 0 headless spike (BLOCKING)
   -> Task 1 Kotlin contract/storage
      -> Task 2 Alarm/channel scheduler
         -> Task 3 Receiver/CAS/coalescing
            -> Task 4 system events/WorkManager recovery
               -> Task 5 notification target bridge
                  -> Task 6 Android gates/API 36 evidence
```

## 3. 实施任务

### Task 0：证明 headless Dart、plugin 注册和真实数据库闭环

**状态：已完成（2026-08-06）；阻断门已关闭。**

**Files:**
- Modify: `android/build.gradle.kts`
- Modify: `pubspec.yaml`
- Modify: `pubspec.lock`
- Create: `lib/app/app_bootstrap.dart`
- Create: `packages/dailygram_reminder_android/pubspec.yaml`
- Create: `packages/dailygram_reminder_android/lib/dailygram_reminder_android.dart`
- Create: `packages/dailygram_reminder_android/android/build.gradle`
- Create: `packages/dailygram_reminder_android/android/src/main/AndroidManifest.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/DailygramReminderPlugin.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/ReminderGenerationArguments.kt`
- Create: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/ReminderGenerationArgumentsJvmTest.kt`
- Create: `lib/features/reminders/application/reminder_background_dispatcher.dart`
- Create: `lib/features/reminders/application/reminder_generation.dart`
- Create: `lib/features/reminders/application/reminder_headless_composition_root.dart`
- Modify: `lib/main.dart`
- Create: `test/app/app_bootstrap_test.dart`
- Create: `test/features/reminders/application/reminder_background_dispatcher_test.dart`
- Create: `test/integration/m4_background_reconcile_test.dart`

- [x] **Step 0：依赖操作确认**

在编辑依赖并执行网络解析前，明确向用户说明：新增精确版本 `workmanager: 0.9.0+3` 和本地 path
plugin，不做全局安装、不增加网络运行时权限。未确认则暂停 Task 0。

- [x] **Step 1：写 RED 测试与探针契约**

定义后台任务名、唯一工作名、generation 输入和 plugin `probe` 方法。测试必须断言 dispatcher
有 VM entry-point、headless root 不读取 Riverpod UI provider、重复 generation 幂等、异常返回
retry/failure 的封闭映射。

- [x] **Step 2：精确安装依赖并确认 lockfile**

手工在 `pubspec.yaml` 使用精确 `workmanager: 0.9.0+3`，本地 plugin 使用 path dependency；
不得使用 caret。经用户确认后运行：

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter pub get
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter pub deps
```

检查依赖树不含 HTTP、统计、广告、推送或远程配置 SDK；merged Release Manifest 不含 INTERNET。

- [x] **Step 3：实现最小本地 plugin 和 headless root**

plugin 只提供 probe/capacity 和一组可立即取消的 canary schedule/cancel；必须由
GeneratedPluginRegistrant 注册，不在 `MainActivity` 手工注册。dispatcher 调用
`DartPluginRegistrant.ensureInitialized()`，打开真实 schema v3 文件数据库，运行一次
Reconciler，再关闭数据库。

- [x] **Step 4：运行自动化并确认 GREEN**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/application/reminder_background_dispatcher_test.dart \
  test/integration/m4_background_reconcile_test.dart
```

- [x] **Step 5：API 36 阻断矩阵**

安装真实 APK，在 Flutter 前台进程不存在时依次验证：首次 one-off、重复请求、generation 前进、
数据库 busy、旧 payload、任务划除、系统进程回收、重启。读取数据库确认 completed generation
追上 requested；canary 闹钟均已取消且无用户通知。

- [x] **Step 6：Task 0 裁决**

全部通过才标记 Task 0 完成并保留依赖。任一核心路径无法稳定复现：停止 M4B，删除未采用的
依赖/探针代码，记录证据并退回 G2；禁止继续写页面。

**完成证据：** 精确依赖 `workmanager: 0.9.0+3` 与仓库内 Android plugin 已保留；headless
engine、GeneratedPluginRegistrant、真实 schema v3 数据库、generation CAS、重试/永久失败
分类及 fail-open 启动已闭环。API 36 覆盖首次、重复、旧 payload、busy retry、任务划除、重启、
取消债务和同一 WorkSpec 连续内部代际；第二次 CAS 后的确定性瞬态故障仍由同一 raw payload
恢复，无丢唤醒。最终全仓测试 831/831、静态分析 0、原生 JVM 测试和 Debug APK 通过；正常
APK 与设备安装包 SHA-256 均为
`317de236ba4be63d9c55b68d9461c27996272ed12543d87893d2e355e4880710`。Release merged
manifest 不含 `INTERNET`。规格复审通过，质量复审为 `Assessment Ready to merge: Yes`。
本结论只关闭 Task 0，不代表正式业务 Alarm/Receiver、提醒页面、Release APK 或 Xiaomi 真机完成。
当前为兼容 AGP 9/`android.builtInKotlin=false`，根工程只对 `workmanager_android` 应用窄范围
Kotlin plugin 补丁；AGP 10/built-in Kotlin 迁移警告属于后续构建技术债，不在 Task 0 内扩改。

### Task 1：实现 Kotlin contract codec、schema gate 与最小投影网关

**状态：已完成（2026-08-07）；Task 2 前置已关闭。**

**Files:**
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/DatabaseContract.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/ReminderDatabaseGateway.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/ReminderProjection.kt`
- Modify: `packages/dailygram_reminder_android/android/build.gradle`
- Create: `.gitattributes`
- Create: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/storage/DatabaseContractTest.kt`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/AndroidManifest.xml`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/storage/DatabaseLockService.kt`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/storage/ReminderDatabaseGatewayTest.kt`

- [x] **Step 1：写 codec/schema/CAS 失败测试**

从仓库权威 `database-contract-v3.json` 和 `reminder_contract_v1.json` 生成 test resource，测试严格
字段、重复 key、未知 operation、schema/minimum reader、WAL、busy timeout、合法 fired、
suppressed、revision mismatch、重复广播、channel/permission/stale/superseded。Task 1 的原生
suppressed 写入只允许机器契约已声明的 `permission_blocked/channel_blocked`；CAS 影响 0 行时
统一返回封闭 `not_applied`，不得通过未声明 SELECT 猜测 revision/status/terminal reason。
`stale/superseded` 在本任务只验证既有终态保持不变，精细分类留到 Task 3 的原子机器契约事务。

- [x] **Step 2：运行并确认 RED**

```bash
cd android
./gradlew :dailygram_reminder_android:testDebugUnitTest
```

- [x] **Step 3：实现内置 SQLite 网关**

使用 `DatabaseContract.databaseFile(context)` 解析与 Drift 相同的 `app_flutter/dailygram.sqlite`，
并由 Android `SQLiteDatabase` 打开；先只读 metadata，匹配 schema/minReader=3 后才启用 WAL/写入。
每个事务设置 foreign keys、3000ms busy timeout。
只允许 contract 声明的 SELECT 与条件终态更新；禁止接收运行时 SQL、表名或列名。

- [x] **Step 4：运行 JVM 与 instrumentation GREEN**

```bash
cd android
./gradlew :dailygram_reminder_android:testDebugUnitTest :app:connectedDebugAndroidTest
```

**完成证据：** Kotlin 严格 contract codec、schema/minimum-reader gate、固定 due/future 投影、
封闭 suppression allowlist 和单 SQL CAS 已实现；未知字段、重复 key、整数溢出、SQLite 类型
强制转换、孤立 UTF-16 surrogate、future/corrupt schema 均失败关闭。两处数据库打开均显式使用
非破坏性 corruption handler；非法文件头三类操作保持主库及全部 sidecar 逐字节不变，有效文件头
损坏覆盖 open/query × verify/read/mutate 六种组合并确认 handler 实际触发、主库/WAL/journal 不变、
SHM 不被删除或截断。authority JSON 由 `.gitattributes` 固定 LF，SHA-256 为
`5dd67af65e9048f91dd6e8809da7642e39be682b18011bd2942d91c1379ce19b`。

最终全仓 Flutter 测试 831/831、静态分析 0；Gradle/JVM/AndroidTest/Release AAR 89/89 任务
实际执行通过；API 36 framework instrumentation 13/13。因离线环境未缓存 UTP 依赖，设备门禁
使用 SDK 自带 `android.test.InstrumentationTestRunner` 通过 ADB 直跑，不把 Gradle connected
任务的依赖下载失败记为代码失败。Debug/Release APK 与 Release AAR 构建成功，正式产物未混入
测试类、测试服务或数据库 fixture。规格复审 `Spec compliant`，质量复审
`Assessment Ready to merge: Yes`。本结论只关闭 Task 1；尚无正式 AlarmManager、通知渠道、
Receiver、提醒页面或 Xiaomi 真机闭环。

### Task 2：实现 AlarmManager、固定渠道与能力适配器

**状态：已完成；`f0feefe` 已推送远端任务分支，C1 已关闭。**

**Files:**
- Modify: `lib/features/reminders/application/local_notification_scheduler.dart`
- Modify: `lib/features/reminders/application/reminder_headless_composition_root.dart`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/scheduler/AlarmIdentity.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/scheduler/DailygramAlarmScheduler.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/scheduler/ReminderScheduleArguments.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/notification/ReminderNotificationChannels.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/notification/ReminderCapabilities.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/DailygramReminderPlugin.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/AndroidManifest.xml`
- Modify: `packages/dailygram_reminder_android/android/build.gradle`
- Create: `lib/features/reminders/data/method_channel_notification_scheduler.dart`
- Create: `test/features/reminders/data/method_channel_notification_scheduler_test.dart`
- Create: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/scheduler/AlarmIdentityTest.kt`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/scheduler/DailygramAlarmSchedulerTest.kt`

- [x] **Step 1：写平台接口失败测试**

覆盖完整 stable ID+revision data URI、immutable/update flags、通知 tag、128 capacity、普通/精确
API、运行时权限/应用整体开关/渠道三层状态、权限检查后 SecurityException 降级、actual mode、
幂等 schedule/cancel、非法 payload 拒绝，以及 MethodChannel 未知字段/未知枚举/错误类型失败关闭。

- [x] **Step 2：实现普通与精确调度**

普通使用 `setAndAllowWhileIdle(RTC_WAKEUP)`；exact_preferred 每项先检查
`canScheduleExactAlarms()`，允许时 `setExactAndAllowWhileIdle`，竞态异常立即降级普通。取消必须
使用同 action/class/data/revision 重建 PendingIntent。Task 2 只固定未来 Receiver 的显式类名和
PendingIntent 身份，不实现或注册 Receiver；Manifest 仅加入 `POST_NOTIFICATIONS` 与
`SCHEDULE_EXACT_ALARM`，Receiver/BOOT 权限继续留在 Task 3～4。

- [x] **Step 3：实现固定渠道和三层能力**

创建 `habit_reminders_v1`、IMPORTANCE_DEFAULT、CATEGORY_REMINDER；查询 runtime permission、
app overall 和 channel importance。只更新渠道名称/说明，不新建绕过渠道。测试通知使用同渠道
独立 tag。扩展 `NotificationSchedulerCapabilities` 为四个明确事实：runtime permission、app
overall、channel、exact；`canDisplay` 只在前三层同时允许时为 true。

- [x] **Step 4：接入前台/后台 MethodChannel 调度器**

插件新增封闭的 `capabilities/schedule/cancel` 方法与严格参数/结果枚举；Dart adapter 实现
`LocalNotificationScheduler`，并替换 headless composition root 中仅供 Task 0 使用的失败 stub。
不得传递运行时 SQL、任意 Receiver 类名、任意 action 或任意 route。

- [x] **Step 5：运行 GREEN**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/data/method_channel_notification_scheduler_test.dart
cd android
./gradlew :dailygram_reminder_android:testDebugUnitTest
```

- [x] **Step 6：完成 Task 2 独立门禁并形成 C1 检查点**

运行 Task 2 定向 Flutter/Kotlin 测试、`flutter analyze --no-pub`、Debug/Release 构建、正式
APK/AAR 测试代码隔离检查和 `git diff --check`。使用 `superpowers:requesting-code-review`
分别执行规格与代码质量复审；有 P0/P1 时不得进入 Task 3。刷新本计划、总计划、
`DELIVERY_STATUS.md` 和必要的追踪矩阵后，展示拟提交文件与新鲜证据，等待用户明确确认
commit/push。该确认已完成，`f0feefe` 已推送至远端任务分支。

**完成边界：** Dart 已以严格 MethodChannel 适配器接入生产 headless composition root，并从
本地设置读取 `reminder_precision_mode`；Android 已实现显式 Alarm identity、普通/精确调度、
`SecurityException` 降级、幂等更新/取消、固定渠道和四层能力查询。全局 128 容量由共享
Planner/Reconciler 在调用平台前确定性截断，Android 不维护无法可靠与 AlarmManager 对账的本地
计数器。PendingIntent data URI 包含完整 stable ID 与 revision；通知 tag 只使用完整 stable ID。
Task 2 仅固定未来 Receiver 的显式身份，不注册 Receiver、不展示通知；完整系统交付属于 Task 3，
系统恢复和通知导航属于 Task 4～5，完整 Android 矩阵属于 Task 6。

**TDD 与复审证据：** Dart adapter、Kotlin Alarm identity 与 API 36 instrumentation 均先取得
缺失实现的 RED；生产 headless 对 exact 设置的集成测试亦先以 ordinary 假绿失败，再完成接线。
API 36 原生矩阵覆盖固定渠道、用户降级后的渠道不被抬高、四层真实能力、PendingIntent flags、
显式身份、重复调度、存在性与取消。最终格式检查 170 个文件 0 变化，静态分析 0 问题，全仓
Flutter 测试 837/837；Gradle/JVM/API 36/Release AAR fresh 门禁 91/91 任务实际执行，API 36
18/18。Debug/Release APK 与 Release AAR 构建成功，正式产物未混入测试类、测试服务或 fixture；
Release APK 不含 `INTERNET`、`USE_EXACT_ALARM` 或 Task 3 Receiver。最终 Debug APK 为
189235492 bytes，SHA-256 `e3b31e56fe170617e77a58341d36b2745f1e36145e4aa3d0373b5aa698b49607`；
Release APK 为 64601693 bytes，SHA-256
`2d1cb4fe534ca8e96ec51be470233393a5e9d1f80e4eca0d7f3b2c04faeaa703`。最新 Debug APK 已覆盖安装
至 API 36 AVD，强停后冷启动 `Status: ok`，`MainActivity` 为 top resumed。独立规格复审和代码
质量复审均为 GO，无 P0/P1/P2。

### Task 3：实现 AlarmReceiver、批量延迟合并与通知展示

**状态：已完成（2026-08-09）；C2 已关闭。**

**Files:**
- Modify: `docs/contracts/database-contract-v3.json`
- Modify: `docs/contracts/DATABASE_CONTRACT.md`
- Modify: `test/contract/database_contract_test.dart`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/receiver/ReminderAlarmReceiver.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/notification/ReminderNotificationFactory.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/AndroidManifest.xml`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/receiver/ReminderAlarmReceiverTest.kt`

- [x] **Step 1：写 Receiver 失败矩阵**

先用失败测试证明机器契约缺少 Receiver 批量选择事务，再显式加入固定 operation/transaction；
禁止用未声明 SQL 绕过 allowlist。真实文件 DB 覆盖：合法单项、重复广播、旧 revision、
cancel_pending、权限/渠道关闭、payload 非法、DB busy、过期、同习惯三项延迟合并、不同习惯
独立展示、NotificationManager 异常。

- [x] **Step 2：实现单事务选择**

Receiver 使用 `goAsync` 和有界 executor；事务中读取同 owner/businessDate 已到期 scheduled：
expired→stale，选择最新有效→fired，其余→superseded。事务提交后只展示选中快照；DB 错误时
不展示。上述 `stale/superseded/fired` 必须由 Task 3 新增的固定机器契约事务授权并原子执行；
Receiver 不读取 habits/config/records，不执行 Planner。

- [x] **Step 3：实现通知内容与安全点击**

通知只使用严格快照；隐私 true 时不含名称。content Intent 只携带 habitId/payloadVersion/
stableId/revision，显式 MainActivity、immutable；无任意 route、无完成动作。

- [x] **Step 4：运行 instrumentation GREEN**

```bash
cd android
./gradlew :app:connectedDebugAndroidTest
```

**完成边界：** Manifest 已注册 `exported=false` 的 `ReminderAlarmReceiver`。Receiver 在
`goAsync` 前严格解析封闭 action/data/extras；两个 worker 使用 `SynchronousQueue` 零等待交接，
忙时仅对未过期合法 trigger 以相同显式身份短延迟重排，避免持有 `PendingResult` 排队超时。
原子 claim 在同一 SQLite 事务中核对完整锚点和 due 状态，按 `fire_at DESC, id ASC` 合并，
所有 stale/superseded/fired/blocked 终态均要求 CAS 恰好写一行，否则全事务回滚。通知只使用
提交后的数据库快照，固定渠道/category/中文文案；content Intent 为显式、immutable，data URI
包含完整 stable ID 与 revision，不接受任意 route 或通知栏完成动作。Task 3 提交不包含后续的
Task 4 Worker/系统事件 Receiver 或 Task 5 导航。

**TDD 与复审证据：** RED 覆盖缺失 Receiver 事务、PendingIntent 哈希碰撞、契约结构绕过、
blocked 分支错误终态、executor rejected/accepted 丢交付以及真实 AlarmManager 链；最终格式
170 个文件 0 变化、静态分析 0、Flutter 840/840、Kotlin JVM/契约任务通过，API 36 原生矩阵
35/35。真实设备链验证 `AlarmManager → manifest Receiver → goAsync → SQLite fired →
NotificationManager`，并覆盖权限/渠道阻断、重复/旧 revision、DB busy、延迟合并、CAS 回滚、
worker 忙时重排和正式产物隔离。Debug APK 189235551 bytes，SHA-256
`d3d6134dd60c5345c70b6aa227638698d76ecfc3d742fab06e0d9219e4a4a5bc`；Release APK
64618125 bytes，SHA-256 `3851f25a00ea9d906e905aebda1b8bb240c4a8249deb930909befbab5eacdbed`；
Release AAR 129110 bytes，SHA-256 `d1cd5c4756e6380d1bbf360d002e101b4026317e576f485074122b08cdab1637`。
最新 Debug APK 已覆盖安装至 API 36 AVD并强停冷启动成功。规格复审 GO（P0/P1/P2=0）；质量
复审 GO（P0/P1=0），保留一项非阻断测试边界：脱离 UTP 直接 ADB 运行时，runner 的异步权限
恢复需由 host 另行验证；正式 connected/UTP 门禁结束后卸载测试包，无权限残留。

### Task 4：实现系统事件、唯一 WorkManager 与恢复

**状态：已完成（2026-08-10）。**

**Files:**
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/receiver/ReminderSystemEventReceiver.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/receiver/ReminderSystemEventRetryReceiver.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/receiver/SystemEventRetryScheduler.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/work/ReminderWorkEnqueuer.kt`
- Create: `lib/features/reminders/application/reminder_work_request_service.dart`
- Modify: `lib/features/reminders/application/reminder_background_dispatcher.dart`
- Modify: `lib/features/reminders/application/reminder_headless_composition_root.dart`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/DatabaseContract.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/ReminderDatabaseGateway.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/AndroidManifest.xml`
- Create: `test/features/reminders/application/reminder_work_request_service_test.dart`
- Create: `test/features/reminders/application/reminder_headless_composition_root_test.dart`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/receiver/ReminderSystemEventReceiverTest.kt`
- Create: `android/app/src/androidTest/kotlin/com/dailygram/app/ReminderWorkAppChainTest.kt`

- [x] **Step 1：写无丢唤醒失败测试**

覆盖任务运行中 generation 前进、最后检查竞态、多个后继、失败链、退避、12 小时周期任务、
BOOT 恢复、PACKAGE_REPLACED、TIME_SET、TIMEZONE_CHANGED、精确授权获得。

- [x] **Step 2：实现 one-off chain**

固定 unique name，使用 `ExistingWorkPolicy.update`（Android APPEND_OR_REPLACE）。每个 Worker
捕获 generation、运行 Reconciler、再次检查；无新 generation 即成功。失败仅对可重试错误
返回 retry，数据损坏/未来 schema 返回 failure 并诊断。

- [x] **Step 3：实现系统 Receiver**

BOOT 在凭据存储可用后 schema gate 幂等恢复 future scheduled，再 enqueue；不 Direct Boot。
其他系统事件只推进 generation/enqueue。所有 Receiver 最小导出、拒绝自定义外部广播；强行
停止边界只记录说明，不尝试绕过。

- [x] **Step 4：运行自动化与 API 36 恢复矩阵**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/application/reminder_work_request_service_test.dart
cd android
./gradlew :dailygram_reminder_android:testDebugUnitTest :app:connectedDebugAndroidTest
```

**完成边界：** Manifest 只导出系统保护的 BOOT_COMPLETED、MY_PACKAGE_REPLACED、TIME_SET、
TIMEZONE_CHANGED 和 exact alarm 权限状态变化入口；内部 Alarm 重试使用无 intent-filter、
`exported=false` 的独立 Receiver 和封闭 URI。BOOT 经 schema gate 读取 future scheduled 快照，按
已存 mode 恢复；平台失败项与 recovery event、generation 在机器契约短事务中原子提交。其他
系统事件不读取业务表，只推进 generation 并 enqueue。原生 one-off 固定
`dailygram-reminder-reconcile`，通过锁定的 workmanager_android 0.9.3 wrapper 使用
APPEND_OR_REPLACE 语义和指数退避；periodic 固定 12 小时 frequency 与 12 小时 initial delay，
只推进 generation 后 enqueue one-off。root 保留首次 payload admission，并在合法运行后最多
8 轮追赶；one-off success 后复读 runtime，发现 `requested > completed` 时补发 latest，入队失败
返回 retry。

**TDD 与门禁证据：** authority/gateway、Receiver、private retry、periodic、BOOT 部分失败、
enqueue 丢唤醒、generation 运行中前进和 stale payload 边界均先取得 RED。最终全仓 Flutter
859/859、静态分析 0、Kotlin/JVM 门禁通过、API 36 plugin 56/56。App connected 报告 4/4，
其中两个 host-phase 方法在默认 phase 下直接返回；有效 app 证据是前台/后台 engine 两条真实
WorkManager 链。冷进程以独立两阶段 host 命令验证：prepare `OK (1 test)`、PID `4522`，执行
非 force-stop 的 `am kill` 后 PID 为空，Alarm 到时后 assert `OK (1 test)`，数据库收敛到
`baseline + 1` 且 unique Work 全部成功。

Debug/Release APK 与 AAR 均构建成功且未混入测试类。数据库 authority SHA-256 为
`5b50803ef31e014077a31ecf8b8eb2ed9e59defda647b19db08af2af6d73bd08`。Debug APK SHA-256
`41920e041a4bcabc00b68ffdd81c0aa05b2bfc2bff5c8fa364e705ff5ccfbe30`，Release APK SHA-256
`9ea92f0b77c424a1e0eae458367b8bbd14fae96418fdd8c5a49d5063fd11f539`，Debug AAR SHA-256
`c165e081332811d4350a47d238db1e3cd6092ffccbb2df5c325060c3507e897b`，Release AAR SHA-256
`02c535b5de0b618fa260009d29849bc9618aa3f70a534a2a705c5a49f08ae25c`。规格复审 GO
（P0/P1/P2=0），质量复审 GO（P0/P1=0）。保留两个非阻断 P2：host-only 方法在默认 connected
报告中显示 pass 而非 skipped；生产 Receiver 保留 internal 可变 operations factory 测试注入点。
Task 4 不实现 Task 5 导航，也不代表 M4C 页面或 Xiaomi 真机完成。

### Task 5：实现通知冷/热启动一次性目标

**状态：已完成（2026-08-10）；规格与质量复审 GO。**

**Files:**
- Create: `lib/features/reminders/application/pending_notification_target.dart`
- Create: `lib/features/reminders/data/method_channel_notification_launch_source.dart`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/DailygramReminderPlugin.kt`
- Modify: `lib/features/onboarding/presentation/startup_gate_page.dart`
- Modify: `lib/app/routing/app_router.dart`
- Create: `test/features/reminders/application/pending_notification_target_test.dart`
- Modify: `test/features/onboarding/presentation/onboarding_flow_test.dart`
- Create: `test/features/reminders/presentation/notification_launch_flow_test.dart`

- [x] **Step 1：写导航失败测试**

覆盖冷启动穿过 `/startup`、热启动、重复 Intent 一次消费、首次引导未完成、目标删除/归档、
旧 payload、进程恢复后过期目标。不得用任意 route 字符串。

- [x] **Step 2：实现 ActivityAware 启动源**

本地 plugin 缓存 initial Intent，并监听 `onNewIntent`；只解析封闭字段。Dart pending target 在
startup gate 完成后查询真实 habit 状态，再内部构造 `/habits/:id`；无效目标回今天页并显示
安全提示。

- [x] **Step 3：运行 GREEN**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/application/pending_notification_target_test.dart \
  test/features/reminders/presentation/notification_launch_flow_test.dart \
  test/features/onboarding/presentation/onboarding_flow_test.dart
```

结果：focused Flutter 32/32、native JVM 与 API 36 Intent/saved-state 边界通过；真实 API 36
严格链验证 cold `OPEN_REMINDER` ActivityRecord、HOME 保存、`am kill` 后进程为空、Recents
创建新 PID，恢复后立即与延迟 3 秒均保持 Today 且不重复详情/安全提示。规格复审 P0/P1/P2
为 0/0/0；质量复审 GO，保留两个非阻断 P2（exported Launcher 结构化 Intent、saved-state
stableId 摘要化）。

### Task 6：M4B 完整门禁与 API 36 证据

**状态：已完成（2026-08-10）。**

**Files:**
- Modify: `tool/quality_gate.sh`
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/REQUIREMENTS_TRACEABILITY.md`
- Modify: `docs/superpowers/plans/2026-08-03-m4-local-reminders-design.md`

- [x] **Step 1：扩展门禁**

将 `packages/` 纳入 format/analyze，并加入 plugin Kotlin unit test；保留 contract、migration、
integration、全量 Flutter test、Debug APK 和 Release merged manifest 检查。若正式 worker 不使用
foreground execution，通过 manifest merger 移除 Workmanager 合并但未使用的 FGS 类型权限，
并复验保留 `POST_NOTIFICATIONS`、`WAKE_LOCK`、`RECEIVE_BOOT_COMPLETED` 等实际需要项。
同时复核 Workmanager/Flutter 对 built-in Kotlin 的兼容版本；若上游已支持则移除 Task 0 的窄范围
AGP 9 补丁，否则保留警告与明确升级边界，不在发布门禁中静默忽略。

- [x] **Step 2：运行全门禁**

```bash
bash tool/quality_gate.sh
cd android
./gradlew :app:connectedDebugAndroidTest
```

- [x] **Step 3：真实 APK API 36 用户外路径**

清数据/安装→创建数据 fixture→普通/精确→拒绝/授权/撤销→渠道关闭/恢复→杀前台→通知→点击
冷启动→时间/时区变化→任务划除→重启→覆盖安装。记录 AVD/API、命令、截图、数据库状态、
延迟和 APK SHA-256。

- [x] **Step 4：复审与状态刷新**

使用 `superpowers:requesting-code-review`，重点审 exported、PendingIntent、schema gate、CAS、
后台注册和无丢唤醒。M4B 可标代码/自动化/API36 完成，但 M4 总体仍等待 M4C 页面和 Xiaomi。

- [x] **Step 5：创建 M4B 收口提交**

Task 4 与 Task 5～6 代码已分别提交为 `c551456`、`276c9a3`，文档由当前收口提交刷新；三个
提交均包含 `Co-authored-by: codex`，未暂存构建目录或其他无关内容。

**Task 6 证据：** `tool/quality_gate.sh` fresh GREEN：格式 179/0、静态分析 0、契约 27/27、
迁移 15/15、集成 21/21、全仓 882/882；plugin API 36 59/59，App 默认安全门禁 7/7、显式
chain phase suite 5/5（其中 2 条真实链）。真实 APK
覆盖通知拒绝/授权/撤销、渠道关闭/恢复、普通/精确、精确权限撤销/恢复、通知点击冷启动、
TIME_SET、TIMEZONE_CHANGED、任务划除、覆盖安装与 reboot，最终 generation 15/15、18 条 exact
future alarm。Debug/Release APK SHA-256 为 `2492fb6b350bedd33031f18dab57bc6a39b724bd4c1981727f8936564b3a9a81`、
`9b344ce822621f149c0ebc1c98da6515652828c9970099807fb9f68fb77e518d`。

## 4. M4B 完成条件

- Task 0 在前台进程不存在时稳定通过，headless engine 能调用本地 plugin；
- Android 普通/精确、权限/渠道、Receiver CAS、重启/升级/时间恢复均有自动化与 API36 证据；
- 无重复通知、旧 revision 展示、任意路由、业务表原生写入或 INTERNET 权限；
- 全门禁通过，M4B 状态与证据刷新；
- 尚不以 M4B 代替页面与 Xiaomi 真机闭环。
