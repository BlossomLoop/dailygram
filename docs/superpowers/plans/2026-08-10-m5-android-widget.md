# DailyGram M5 Android 桌面小组件实施计划

> **For Codex:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans`、
> `superpowers:test-driven-development`、`superpowers:systematic-debugging`（仅在出现异常时）和
> `superpowers:verification-before-completion`。每个 Git commit 必须单独取得用户明确确认。

**Goal:** 交付“今日列表”和“单习惯”两类 Android RemoteViews 桌面小组件，使 Flutter
进程未运行时仍能读取并原子写入权威 SQLite；开发阶段关闭 API 28/36 自动化与正式产物门禁，
Xiaomi 启动器真机验收统一留到 M9。

**Architecture:** 复用 schema v3 的 `widget_bindings`、`habit_record_operations`、
`habit_records` 和 reminder generation triggers。Kotlin 只能经冻结 authority 中的固定 SQL
读取 projection、保存绑定或执行 `record_write` 短事务。RemoteViews 只消费不可变 projection；
私有 action receiver 完成严格 Intent 校验、写入、刷新和 reminder WorkManager 入队。Flutter
通过现有插件 MethodChannel 请求刷新并一次性领取小组件启动目标，平台输入不得直接提供路由。

**Tech Stack:** Flutter 3.44.8、Dart/Riverpod/GoRouter/Drift、Android RemoteViews、
AppWidgetProvider、RemoteViewsService、Kotlin、SQLiteDatabase、WorkManager 0.9.3、API 28～36。

**Approved design:**
`docs/superpowers/specs/2026-08-10-m5-android-widget-design.md`

**Requirements:** FR-WIDGET-001～007；`PAGES.md` §6；`ARCHITECTURE.md` 小组件数据库边界。

**Existing foundations:** schema v3 已包含 `widget_bindings`、`habit_record_operations`、
`habit_records` 与 reminder generation triggers；现有 `ReminderDatabaseGateway` 已有数据库头、版本、
integrity、busy/corrupt 的 fail-closed 处理；现有 P-019 本地诊断页已展示提醒运行状态。本阶段扩展这些
边界，不复制数据库协议、generation 协调器或诊断入口。

**Out of scope:** iOS WidgetKit、HarmonyOS 卡片、任意值输入、实时计时、M6 纪念日、M8
备份业务和 Xiaomi 真机验收。

---

## 1. 硬依赖链

```text
Task 1 authority + shared fixtures
  -> Task 2 Kotlin projection/binding gateway
    -> Task 3 atomic widget record write
      -> Task 4 RemoteViews rendering
        -> Task 5 configuration + launch navigation
          -> Task 6 refresh wiring
            -> Task 7 API 28/36 acceptance + artifact isolation
              -> Task 8 docs/status closure
```

### 1.1 What already exists

| 现有能力 | M5 用法 | 处理方式 |
|---|---|---|
| schema v3 `widget_bindings` | 保存 Launcher 实例与单习惯绑定 | 直接复用，不升库 |
| `habit_record_operations` + `record_write` | widget 点击防重和原子记录 | 扩展固定校验读取，不另建 receipt 表 |
| reminder generation triggers | widget 写入后推进提醒重算 | 直接复用，不由 widget 手工改 generation |
| `ReminderDatabaseGateway` 的 DB 防护 | header/schema/integrity/busy/corrupt | 抽取共享 `ValidatedDatabaseAccess`，不复制实现 |
| `ReminderWorkEnqueuer` | 提交后最终协调提醒 | 直接复用；enqueue 失败走同 operation 私有重试 |
| notification launch 一次消费模式 | widget 打开 today/habit | 复用模式但保留独立 trust boundary，不强行合并 store |
| `/settings/diagnostics` | P-019 本地诊断入口 | 增加 widget 健康分组，不创建第二诊断页 |

### 1.2 当前执行状态（2026-08-11）

| 任务 | 状态 | 当前证据与边界 |
|---|---|---|
| Task 1 authority + shared fixtures | 完成 | Dart/Kotlin structure-only validator、共享 widget 规则 fixture；authority SHA-256 `5eb758066fdb32f366069dc3a1ff06b6fa6e791838dcb850d289530518fce6f1` |
| Task 2 projection + binding | 完成 | 受限数据库访问、批量 projection/binding、future/corrupt/busy fail-closed |
| Task 3 atomic widget record | 完成 | 四类动作、operation receipt、防重、generation/Work enqueue 与有界私有重试 |
| Task 4 RemoteViews | 完成 | Today/Single、small/medium/large、集合缓存、稳定 PendingIntent 与 provider 生命周期 |
| Task 5 configuration + launch | 完成 | 严格配置 Activity、binding rollback、closed launch target 与 Dart generation fence |
| Task 6 refresh + diagnostics | 完成 | app/system/lifecycle 刷新、live ID 对账、换日调度与 P-019 脱敏诊断 |
| Task 7 acceptance + artifacts | 完成 | API 28/36 自动化、性能、视觉宿主、冷进程、正式产物与证据门禁 GREEN；真实 Launcher/TalkBack/Xiaomi 按计划留到 M9 |
| Task 8 docs/status closure | 完成 | 文档、追踪矩阵、双端证据 checker 与独立只读复核完成；缺失的可选 review 工具依赖不再作为产品门冒充 |

API 36 原始矩阵见 [`m5-api36-widget-matrix.md`](../../evidence/m5-api36-widget-matrix.md)，
API 28 fresh 记录见 [`m5-api28-widget-matrix.md`](../../evidence/m5-api28-widget-matrix.md)。
当前 M5 结论是 Task 1～8 完成、API 28/36 自动化子门 GREEN，总体 **GO**。

## 2. 冻结身份与边界

- Widget kinds：`today_list`、`single_habit`；
- Size classes：`small`、`medium`、`large`；
- Record actions：`toggle`、`increment`；number/duration 均使用 `increment` 与
  `widget_step_milli`；
- Record source：固定 `widget`；
- Today provider：`com.dailygram.reminder.widget.TodayWidgetProvider`；
- Single provider：`com.dailygram.reminder.widget.SingleHabitWidgetProvider`；
- Action receiver：`com.dailygram.reminder.widget.WidgetActionReceiver`，`exported=false`；
- System receiver：`com.dailygram.reminder.widget.WidgetSystemEventReceiver`，只接收冻结系统事件；
- Configuration activity：按 Launcher 协议 `exported=true`，只接受标准
  `android.appwidget.action.APPWIDGET_CONFIGURE` 并严格校验 `EXTRA_APPWIDGET_ID`；
- 两个 AppWidgetProvider：`exported=true`，只声明标准 `APPWIDGET_UPDATE`；
- `TodayWidgetRemoteViewsService`：声明 `android.permission.BIND_REMOTEVIEWS`，禁止普通应用自由读取
  集合数据；
- Record/Retry Receiver：`exported=false`；System Receiver 只开放冻结系统 action；
- Open actions：`com.dailygram.widget.OPEN_TODAY`、`com.dailygram.widget.OPEN_HABIT`；
- Record action：`com.dailygram.widget.RECORD`；
- 普通动作和启动 PendingIntent 使用显式 component、immutable flag 和 data URI 身份；集合行点击
  仅允许 PendingIntent template 最小 mutable，template 必须预填 package/component/action；
- 普通动作的 PendingIntent 身份固定为 provider/widget/habit/businessDate/action，operation ID 仅作为
  由创建方用 `FLAG_UPDATE_CURRENT` 更新的严格 extra；集合只保留每个 widget/action 的稳定 template，
  避免每次刷新创建不可回收 token；
- large collection 最多渲染 50 行，超出部分只显示脱敏的“还有 N 项”；`onDataSetChanged` 一次批量读取
  不可变 projection，`getViewAt` 禁止访问数据库；
- production 日志不得包含 habit ID、名称、数值、数据库路径、payload 或原始异常。

## 3. 实施任务

### Task 1：冻结 widget authority、规则 fixture 与 structure-only validator

**Files:**
- Modify: `docs/contracts/database-contract-v3.json`
- Modify: `docs/contracts/DATABASE_CONTRACT.md`
- Modify: `lib/core/database/database_contract.dart`
- Modify: `test/contract/database_contract_test.dart`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/DatabaseContract.kt`
- Modify: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/storage/DatabaseContractTest.kt`
- Create: `test/fixtures/widgets/widget_rules_v1.json`
- Create: `test/fixtures/widgets/widget_rules_loader.dart`
- Create: `test/fixtures/widgets/widget_rules_loader_test.dart`
- Modify: `packages/dailygram_reminder_android/android/build.gradle`

**Step 1：写 Dart authority RED**

新增精确断言，要求现有只读操作保留，并补齐：

- `read_widget_bindings`；
- `upsert_widget_binding`；
- `delete_widget_binding`；
- widget projection 所需的 reminder config/times 固定读取；
- `read_widget_week_records`，按单一 habit 与闭合周区间读取整周记录；
- 单习惯周进度所需的有效 schedule/pause 固定范围读取；
- `read_widget_record_habit`、`read_widget_record_schedule`、
  `read_widget_record_pause`、`read_widget_record_current` 四个 `record_write` 事务专属读取；
- `widget_binding_upsert` 与 `widget_binding_delete` 两个短事务 exact shape；upsert 必须影响 1 行，
  delete 允许 0/1 行以支持 Launcher 重复删除；
- `record_write` 固定为 receipt -> validation reads -> record upsert；duplicate receipt 允许整事务
  短路，不把 generation 再写一遍；提醒 generation 由 schema v3 已安装 trigger 推进。

对每个新增 operation/transaction 做 missing、extra、duplicate、字段、谓词、参数、顺序、行数和
rollback 单字段变异，确保 structure-only validator 不依赖 SHA；禁止用“可选 operation”把 upsert
和 delete 塞进同一个 ordered transaction。

**Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/contract/database_contract_test.dart \
  test/fixtures/widgets/widget_rules_loader_test.dart
```

预期：缺少 widget operations/transactions 或 fixture loader，测试失败。

**Step 3：最小更新 authority 与 Dart validator**

只增加 M5 所需闭合 surface；不改变 schemaVersion、不新增表、不放宽 denied capabilities。更新
authority SHA，并验证 v1/v2 contract 与 schema fixture 未变化。

**Step 4：写 Kotlin structure-only RED，再实现 GREEN**

先在 `DatabaseContractTest.kt` 加与 Dart 同形的 mutation matrix，确认 Kotlin 当前错误接受；再
更新 `DatabaseContract.kt` 的固定 operation 集、transaction exact shape 和 authority SHA。

```bash
cd android
./gradlew :dailygram_reminder_android:databaseContractJvmTest --rerun-tasks
```

**Step 5：冻结共享规则 fixture**

fixture 至少覆盖 business date 换日前后、UTC/Asia/Shanghai/DST gap+overlap、四种记录类型、
weekly weekdays/quota、暂停、达标、overflow、today 排序和 size class。Dart loader 必须严格拒绝
未知字段、重复 key、非法 Int64 和未知枚举；Kotlin 测试资源复制由 Gradle 固定接入。

**Checkpoint:** Dart contract/fixture GREEN；Kotlin authority GREEN；JSON parse、LF 和 SHA 校验通过。

---

### Task 2：实现受限 projection 与 binding 网关

**Files:**
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetModels.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetBusinessDate.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetDatabaseGateway.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/ValidatedDatabaseAccess.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/ReminderDatabaseGateway.kt`
- Create: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/widget/WidgetBusinessDateJvmTest.kt`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/widget/WidgetDatabaseGatewayTest.kt`
- Modify: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/storage/ReminderDatabaseGatewayTest.kt`
- Modify: `packages/dailygram_reminder_android/android/build.gradle`

**Step 1：写 business-date 与 projection RED**

JVM 先锁定 shared fixture 的时区/换日结果；instrumentation 使用真实 schema v3 fixture，要求：

- small today 只返回 completed/total；
- medium 最多 3 项，large 返回完整有界列表；
- 暂停、归档、未开始、非执行日排除；
- 未完成且普通提醒已到优先，其次 `sort_order/id`，已完成最后；
- single projection 返回名称、值、目标、本周进度、record type、step；
- 单习惯本周进度只使用一次固定周记录查询和固定 schedule/pause 查询，不允许按天执行 7 次
  today 查询；
- binding 不存在、habit 删除/归档、future schema、corrupt、busy 都返回封闭结果。

**Step 2：运行并确认 RED**

```bash
cd android
./gradlew \
  :dailygram_reminder_android:compileDebugUnitTestKotlin \
  :dailygram_reminder_android:compileDebugAndroidTestKotlin
```

预期：`WidgetBusinessDate`、`WidgetDatabaseGateway` 和 projection 类型不存在，编译失败。

**Step 3：先提取共享数据库访问边界**

先用现有 `ReminderDatabaseGatewayTest` 锁定 invalid-header、valid-header corruption、future schema、
busy、read/write flags、sidecar 非破坏和错误码；再从 private `withValidatedDatabase` 提取内部
`ValidatedDatabaseAccess`。它只负责路径、header、open flags、schema/integrity、busy/corrupt 映射和
关闭连接，不包含 reminder/widget SQL。重构后先让完整 reminder gateway 回归保持 GREEN。

**Step 4：实现 KISS projection 网关**

- 数据库路径只经 `DatabaseContract.databaseFile(context)`；
- 通过 `ValidatedDatabaseAccess` 复用 SQLite header/schema/integrity preflight 与 non-destructive
  corruption handler，禁止复制该逻辑；
- 每次 projection 使用短只读连接和固定参数绑定 SQL；
- 先完整解析全部行，再构造不可变 projection；
- 所有 Int64 用 `Long`，不得 `toInt()` 截断；
- today 与 single 共享同一 eligibility/schedule helper，不复制两套业务判断。

**Step 5：实现 binding 写入**

`upsertBinding`/`deleteBinding` 严格校验 Android widget ID、kind、size class 和 habit 状态。写入影响
行数必须为 1；单习惯不能绑定不存在/归档 habit；失败不部分保存。

**Step 6：运行 focused GREEN**

```bash
cd android
./gradlew :dailygram_reminder_android:testDebugUnitTest --rerun-tasks
./gradlew :dailygram_reminder_android:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.dailygram.reminder.widget.WidgetDatabaseGatewayTest
```

**Checkpoint:** fixture 全矩阵一致；真实 SQLite projection/binding 全 GREEN；主库与 sidecar 的
future/corrupt 非破坏断言通过。

---

### Task 3：实现严格 action identity 与原子记录写入

**Files:**
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetActionIdentity.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetRecordWriter.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetActionRetryScheduler.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetActionReceiver.kt`
- Create: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/widget/WidgetActionIdentityJvmTest.kt`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/widget/WidgetActionReceiverTest.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/AndroidManifest.xml`

**Step 1：写 identity/transaction RED**

覆盖 action/component/data/extras exact shape、URI percent encoding、widget/habit/date/action/operation
identity、普通 PendingIntent immutable、collection template 仅最小 mutable、同 hash stable ID 不碰撞。
mutable template 必须固定 package/component/action，Receiver 对 fill-in 全字段重新核对。真实 DB 覆盖 toggle、count +1000、
number/duration +step、达标、未达标、Long overflow、重复 operation、跨 habit/date 复用 operation、
暂停/归档/非执行日和 schema/busy/corrupt。另覆盖渲染后发生换日、时区变化或 wall clock 回拨：
Receiver 必须重算当前业务日，与 Intent 业务日不一致时不插 receipt、不写记录，只触发刷新。

**Step 2：运行并确认 RED**

```bash
cd android
./gradlew \
  :dailygram_reminder_android:compileDebugUnitTestKotlin \
  :dailygram_reminder_android:compileDebugAndroidTestKotlin
```

**Step 3：实现原子 writer**

事务顺序固定为：

1. 使用与 projection 相同的 `WidgetBusinessDate` 重算点击时业务日；
2. 与 Intent 业务日不一致时事务外 `NO_OP + refresh`；
3. 插入 `habit_record_operations` receipt；
4. duplicate 时核对完整 receipt identity 并整事务 no-op；
5. 通过 `record_write` 专属固定 operation 读取 habit/schedule/pause/current record；
6. 计算新值和 `is_complete`；
7. UPSERT 单行 `habit_records`，`write_source='widget'`；
8. 由既有 DB trigger 推进 reminder requested generation；
9. 提交后才读取 generation 并 enqueue `ReminderWorkEnqueuer`。

任一步失败整体回滚；平台刷新/Work enqueue 失败不得回滚已提交记录。Work enqueue 失败时，
`WidgetActionRetryScheduler` 以同一 operation ID、同一显式私有 Receiver 和闭合 retry URI 做短延迟
Alarm 重放；receipt duplicate 不重复写记录，但重放必须重新读取最新 generation 并 enqueue，成功后
取消 retry。不得只依赖 12 小时 periodic，也不得新增 schema retry 表。
上述 validation reads 与 upsert 必须处于同一 SQLite transaction/snapshot，禁止先在事务外读取再写。

**Step 4：实现 Receiver 生命周期**

严格 parse 在 `goAsync()` 前完成；使用 2 个固定 worker + `SynchronousQueue` 零等待，忙时不得持有
长队列。所有 accepted/rejected/exception 路径 `PendingResult.finish()` exactly once。永久错误 no-op，
DB busy 或提交后 Work enqueue 失败使用有界私有 retry identity，不能复用受保护系统 action；
retry 只接受原始严格 trigger 的完整重放，任何字段漂移均拒绝。

**Step 5：运行 focused GREEN**

```bash
cd android
./gradlew :dailygram_reminder_android:testDebugUnitTest --rerun-tasks
./gradlew :dailygram_reminder_android:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.dailygram.reminder.widget.WidgetActionReceiverTest
```

**Checkpoint:** 四类动作、幂等、overflow、回滚、receiver deadline 和 reminder generation 都有真实
API 36 DB 证据。

---

### Task 4：实现今日列表与单习惯 RemoteViews

**Files:**
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetSizeClassifier.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetRemoteViewsFactory.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/TodayWidgetProvider.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/TodayWidgetRemoteViewsService.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/SingleHabitWidgetProvider.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/res/xml/dailygram_today_widget_info.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/xml/dailygram_single_habit_widget_info.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/layout/dailygram_widget_today_small.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/layout/dailygram_widget_today_list.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/layout/dailygram_widget_today_row.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/layout/dailygram_widget_single_habit.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/layout/dailygram_widget_unavailable.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/drawable/dailygram_widget_background.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/values/widget_colors.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/values-night/widget_colors.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/values/widget_dimens.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/values/widget_strings.xml`
- Create: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/widget/WidgetRenderingJvmTest.kt`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/widget/WidgetProviderTest.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/AndroidManifest.xml`

**Step 1：写 size/rendering RED**

冻结 small/medium/large option thresholds，覆盖 compact 降级、大字体、dark/night、0/1/3/4+ 项、
“还有 N 项”、完成/未完成、四类动作、loading/error/upgrade/reconfigure 状态和 contentDescription。

**Step 2：运行并确认 RED**

```bash
cd android
./gradlew \
  :dailygram_reminder_android:compileDebugUnitTestKotlin \
  :dailygram_reminder_android:compileDebugAndroidTestKotlin
```

**Step 3：实现纯 projection -> RemoteViews 映射**

render factory 不开数据库、不持有 Context 生命周期状态；small today 无记录按钮，medium 最多 3
项，large 使用 `RemoteViewsService` 且最多渲染 50 行，超出部分显示“还有 N 项”。
`onDataSetChanged` 只执行一次批量 projection 读取并替换不可变快照，`getCount/getItemId/getViewAt`
只读内存，禁止 N+1 SQL。单习惯只给一个动作；paused/invalid binding 不附 record PendingIntent。
刷新中先保留旧视图，成功后原子 updateAppWidget。

**Step 4：实现 provider/collection 生命周期**

处理 onUpdate/onAppWidgetOptionsChanged/onDeleted/onDisabled；collection 使用稳定 item ID，fill-in
intent 只提供冻结 identity；只有 collection template 可 mutable，普通 action/open PendingIntent 必须
immutable。删除实例必须幂等删除 binding，但不得影响 habit/record；DB busy 时以固定私有 Alarm
重试删除，future/corrupt 时保持文件不动。每次数据库恢复后的 refresh 必须将 binding 与两个
Provider 的真实 `AppWidgetManager.getAppWidgetIds()` 对账并清理陈旧 ID；任何实例渲染前都要确认
ID 当前属于对应 Provider，覆盖重复删除、恢复后清理、ID 重用和跨 Provider ID。manifest 明确冻结：
两个 provider `exported=true + APPWIDGET_UPDATE only`；collection service 使用
`BIND_REMOTEVIEWS`；动作/重试 receiver `exported=false`。普通点击 token 身份不包含随机 operation ID，
由创建方以 `FLAG_UPDATE_CURRENT` 更新 extra；collection 每个 widget/action 只维护一个稳定 mutable
template，其余 PendingIntent 全部 immutable。测试须证明连续 1,000 次刷新后 PendingIntent 身份数量
仍由 widget/动作数量决定，而不是随刷新次数增长。

**Step 5：运行 focused GREEN**

```bash
cd android
./gradlew :dailygram_reminder_android:testDebugUnitTest --rerun-tasks
./gradlew :dailygram_reminder_android:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.dailygram.reminder.widget.WidgetProviderTest
```

---

### Task 5：实现单习惯配置与安全启动导航

**Files:**
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/SingleHabitWidgetConfigureActivity.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetLaunchIdentity.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetLaunchDelivery.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/DailygramReminderPlugin.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/AndroidManifest.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/layout/dailygram_widget_configure.xml`
- Create: `packages/dailygram_reminder_android/android/src/main/res/layout/dailygram_widget_configure_row.xml`
- Create: `lib/features/widgets/domain/widget_launch_target.dart`
- Create: `lib/features/widgets/data/method_channel_widget_gateway.dart`
- Create: `lib/features/widgets/application/pending_widget_launch_target.dart`
- Create: `lib/app/providers/widget_providers.dart`
- Modify: `lib/app/routing/app_router.dart`
- Create: `test/features/widgets/data/method_channel_widget_gateway_test.dart`
- Create: `test/features/widgets/application/pending_widget_launch_target_test.dart`
- Create: `test/features/widgets/presentation/widget_launch_flow_test.dart`
- Create: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/widget/WidgetLaunchIdentityJvmTest.kt`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/widget/WidgetConfigureActivityTest.kt`

**Step 1：写配置/启动 RED**

配置只列未归档 habit；Activity 只接受标准 configure action 和有效 `EXTRA_APPWIDGET_ID`；取消返回
`RESULT_CANCELED` 且无 binding；保存后 binding/result/provider 刷新全部成功；删除/归档后显示
重新配置。启动 payload 只能是 closed `today` 或 `{habitId}`，不得含 route。

Dart 覆盖 cold/hot/rebuild、startup/onboarding gate、habit active/paused、missing/archived、重复 signal、
旧异步查询被新 target 取代；路由只能由 Dart 内部构造。

**Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/widgets/data/method_channel_widget_gateway_test.dart \
  test/features/widgets/application/pending_widget_launch_target_test.dart \
  test/features/widgets/presentation/widget_launch_flow_test.dart

cd android
./gradlew \
  :dailygram_reminder_android:compileDebugUnitTestKotlin \
  :dailygram_reminder_android:compileDebugAndroidTestKotlin
```

**Step 3：实现 native trust boundary**

插件缓存一次性 launch target，Dart `takeWidgetLaunchTarget` 原子取走；合法 Intent 立即中和 Activity
本地 intent，并保存有界 fingerprint history 防重放。attach/reattach/onNewIntent/save/restore/detach 顺序
沿用已验证 notification launch 模式，但状态与 MethodChannel method 独立，避免互相消费。
配置 Activity 保持 `exported=true` 以允许 Launcher 调用，但只声明标准 configure action，并在任何
数据库访问前验证 action、有效 widget ID、provider kind 和当前 binding。

**Step 4：实现 Dart generation fence 与 router 协调**

统一顶层协调器只保留最新 target；startup/onboarding 未完成时保留 pending；habit 查询后 active/paused
进入内部 named route，missing/archived 安全回 today 并显示固定脱敏提示。任何平台字符串不得作为 path。

**Step 5：运行 focused GREEN**

执行 Step 2 全部命令，并追加现有 notification launch tests，证明两条 launch source 不互相回归。

---

### Task 6：接入应用内与系统刷新来源

**Files:**
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetRefreshCoordinator.kt`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetSystemEventReceiver.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/DailygramReminderPlugin.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/AndroidManifest.xml`
- Create: `lib/features/widgets/application/widget_refresh_gateway.dart`
- Create: `lib/features/widgets/data/method_channel_widget_refresh_gateway.dart`
- Create: `lib/features/widgets/domain/widget_diagnostics.dart`
- Create: `lib/features/widgets/data/method_channel_widget_diagnostics_reader.dart`
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetDiagnosticsStore.kt`
- Modify: `lib/app/providers/widget_providers.dart`
- Modify: `lib/app/providers/app_providers.dart`
- Modify: `lib/app/app.dart`
- Modify: `lib/features/reminders/presentation/reminder_diagnostics_page.dart`
- Modify: `lib/l10n/app_zh.arb`
- Modify: `lib/features/settings/presentation/rollover_settings_page.dart`
- Modify: `test/app/app_providers_test.dart`
- Modify: `test/app/app_lifecycle_test.dart`
- Modify: `test/features/settings/presentation/settings_pages_test.dart`
- Create: `test/features/widgets/data/method_channel_widget_refresh_gateway_test.dart`
- Create: `test/features/widgets/data/method_channel_widget_diagnostics_reader_test.dart`
- Modify: `test/features/reminders/presentation/reminder_settings_pages_test.dart`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/widget/WidgetRefreshCoordinatorTest.kt`

**Step 1：写刷新 RED**

覆盖 app record create/update/delete、habit create/edit/reorder/pause/resume/archive/restore/delete、rollover
保存、app resumed、BOOT/TIME_SET/TIMEZONE_CHANGED/MY_PACKAGE_REPLACED、widget resize/reconfigure。平台
MethodChannel 失败不得把已提交业务写标为失败。另覆盖 onDeleted 删除 busy 后重试、future schema
恢复后 binding/live IDs 对账、重复删除和 Android widget ID 重用。P-019 本地诊断还必须覆盖 configured、
live today、live single、stale binding 数量，以及最后一次封闭 widget 结果码和本地化时间；禁止返回
habit ID、名称、数值、数据库路径、payload 或原始异常。

**Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/app/app_providers_test.dart \
  test/app/app_lifecycle_test.dart \
  test/features/settings/presentation/settings_pages_test.dart \
  test/features/widgets/data/method_channel_widget_refresh_gateway_test.dart \
  test/features/widgets/data/method_channel_widget_diagnostics_reader_test.dart
```

**Step 3：实现单一 refresh gateway**

所有 Dart durable write 的既有 refresh callback 在失效 Riverpod provider 后 fire-and-forget 调用同一
`WidgetRefreshGateway`；不得在 repository 内调用平台，也不得创建第二套 controller。调用异常只经
`FlutterError.reportError` 封闭报告，不改变 durable write 返回值。

**Step 4：实现 native refresh coordinator**

按绑定读取实际 widget IDs，再分别 `updateAppWidget`/`notifyAppWidgetViewDataChanged`。系统 Receiver
严格按 action-specific extras/data/categories 校验；DB busy 有界重试，future/corrupt 不触碰文件。
每次成功打开数据库后先用 AppWidgetManager 对账 today/single 的 live IDs，再幂等清理陈旧 binding；
不得将一个 Provider 的 ID 解释为另一个 kind。刷新必须一次读取全部 binding 与所需习惯集合，再按
provider/widget 分组渲染；禁止每个 widget 重开数据库。平台只在私有 SharedPreferences 记录封闭的
widget 结果码和 UTC 时间，SQLite 仍是 binding/业务状态唯一权威；诊断快照通过新的 closed
MethodChannel 方法读取，不新增 schema v4。

**Step 5：扩展 P-019 本地诊断**

在现有 `/settings/diagnostics` 页面增加“小组件健康”分组，展示 configured/live/stale 计数、最后结果和
本地化时间；读取失败只显示固定安全文案和重试，不影响提醒诊断区。新增 2x 字体、窄屏、深色、
TalkBack 顺序测试，以及包含 habitId/名称/payload/raw exception 的恶意 native 响应脱敏测试。

**Step 6：运行 focused GREEN**

执行 Step 2，并运行 `WidgetRefreshCoordinatorTest`。确认 M6/M8 只需调用公开 refresh gateway，M5
不预建其业务。

---

### Task 7：关闭 API 28/36 自动化、真 APK 走查与产物隔离

**Files:**
- Create: `android/app/src/androidTest/kotlin/com/dailygram/app/WidgetAppChainTest.kt`
- Modify: `android/app/src/androidTest/AndroidManifest.xml`
- Modify: `android/app/build.gradle.kts`
- Modify: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/receiver/PermissionIsolatingInstrumentationTestRunner.kt`
- Modify: `tool/quality_gate.sh`
- Create: `docs/evidence/m5-api36-widget-matrix.md`
- Create: `docs/evidence/m5-api28-widget-matrix.md`

**Step 1：建立非破坏测试隔离**

所有会覆盖 DB、取消 Work 或修改 widget binding 的 app instrumentation 必须由精确 instrumentation
argument opt-in；默认 connected run 在任何 Context/DB/WorkManager 访问前 return，并用 helper 计数
证明没有副作用。fixture phase 前 host 需确认目标 PID 为空。

**Step 2：API 36 真实链 RED→GREEN**

覆盖：

- Flutter 未启动，explicit record broadcast -> SQLite 写入 -> widget 刷新；
- 启动 Flutter 后立即读取同一值；
- medium/large collection 点击、重复 operation、四种动作；
- API 28/31+/36 的真实 collection fill-in 点击，证明最小 mutable template 可用且任意字段篡改均
  被 Receiver 拒绝；
- single configure/invalid/reconfigure；
- DB busy retry、future/corrupt/overflow 非破坏；
- time/timezone/boot/package refresh；
- notification reconcile generation 最终收敛。
- 冷进程 host 链：fixture 安装必须显式 opt-in，runner 退出且 `pidof` 为空后，由真实 AppWidget/
  manifest receiver 唤起进程完成 SQLite 写、widget refresh 和 reminder generation 收敛，再启动
  Flutter 验证同一值；禁止用 `Activity.finish()` 或直接调用 helper 冒充进程死亡；
- 小组件打开详情后 HOME -> `am kill` -> same-task 恢复，不得重复交付旧 widget launch target；
- `TIMEZONE_CHANGED` 合法 `EXTRA_TIMEZONE`、`TIME_SET` action-specific extras 与非法 extra/data/
  category 的完整系统 Intent 矩阵；
- options malformed、min/max 边界、config cancel/invalid ID/provider membership/reconfigure；
- `goAsync` 正常、拒绝、重试耗尽都 exactly-once finish，cleanup 与 action retry 不泄漏 Alarm token。

不要用直接调用 receiver/helper 冒充系统链；至少一条使用真实 manifest broadcast 和 AppWidgetManager。

**Step 3：API 28 兼容门**

创建/启动 API 28 本地虚拟器，运行同一 closed matrix；Android 13 通知权限分支不应影响 widget。
若环境未安装 API 28 system image，记录为基础设施阻断，不以 API 36 外推兼容结果。

**Step 4：构建和隔离**

```bash
bash tool/quality_gate.sh
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter build apk --debug --no-pub
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter build apk --release --no-pub
cd android
./gradlew :dailygram_reminder_android:assembleDebug \
  :dailygram_reminder_android:assembleRelease --rerun-tasks
```

扫描 Debug/Release APK 与 AAR，禁止 androidTest runner、fixture、test-only receiver/service/class/resource
进入正式产物；同时精确检查 Debug/Release merged manifest 的 provider/config/service/receiver
`exported`、permission 和 intent-filter 矩阵；记录 SHA256、大小、设备 API、测试数和失败/跳过数。

**Step 5：视觉/可访问性走查**

API 36 使用真实 launcher 或 AppWidget host 检查 small/medium/large、2x 字体、深色、文字截断、触控
尺寸和 TalkBack 内容描述。Xiaomi 添加/缩放/移除/后台/省电矩阵明确保持 `待 M9 真机验收`。

**Step 6：性能与资源上界**

在 0/1/50/51/500 habits、1/10/50 widget instances 上记录 projection 查询数、渲染时间和内存。
要求 SQL 次数不随 widget × habit 成乘积增长；large 只构建 50 行；`getViewAt` 为纯内存映射；
1,000 次刷新后 PendingIntent/Alarm 身份数量保持有界。性能门禁使用同模拟器 fresh baseline，任何
p95 超过已记录 baseline 的 2 倍或出现主线程 I/O 都视为回归，不用任意绝对毫秒数掩盖设备差异。

---

### Task 8：需求追踪、状态刷新与独立复审

**Files:**
- Modify: `README.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`
- Modify: `docs/REQUIREMENTS_TRACEABILITY.md`
- Modify: `docs/PAGES.md`
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/TOOLCHAIN.md`

**Step 1：运行 completion verification**

使用 `superpowers:verification-before-completion`，只引用 fresh 命令结果。不得把旧 APK、旧 XML、API
36 或模拟器结果写成 API 28/Xiaomi 证据。

**Step 2：执行 pre-landing review**

使用 `gstack-review` 检查 SQL/transaction safety、Intent trust boundary、PendingIntent identity、
goAsync deadline、test isolation、PII 日志、manifest exported/permission 和正式产物泄漏。任何 P0/P1
先按 `superpowers:receiving-code-review` + TDD 修复并重跑受影响门禁。

**Step 3：刷新状态台账**

FR-WIDGET-001～007 逐条链接到测试和 evidence；M5 状态只能写：

- 功能代码完成；
- API 28/36 自动化状态；
- Xiaomi 真机仍待 M9；
- iOS/Harmony 未开始。

不得写“全平台完成”或“真机验收完成”。

**Step 4：最终 diff 与提交边界**

```bash
git diff --check
git status --short
```

核对无 `.gradle/`、临时 DB、截图、测试安装包或不在计划内文件。只有在用户逐次明确确认后才允许
stage/commit；不得 push，除非用户另行明确授权。

---

## 4. 工程复审补充

### 4.1 覆盖图

```text
CODE PATHS                                             USER FLOWS
[PLANNED ★★★] authority exact shape                    [+] Add Today widget [→E2E]
  ├── missing/extra/duplicate/field mutation             ├── small display/open
  └── v1/v2/schema-v3 SHA regression                     ├── medium quick record
[PLANNED ★★★] validated DB access                        └── large collection click
  ├── valid/header/future/corrupt/busy                  [+] Add Single widget [→E2E]
  └── open/query/mutate + sidecar non-destruction        ├── cancel/invalid/configure/reconfigure
[PLANNED ★★★] projection/binding gateway                 └── open/record/pause/archive/delete
  ├── today/single/week/rollover/schedule/pause         [+] Record while Flutter dead [→E2E]
  ├── empty/1/50/51/500 habits                           ├── manifest receiver -> SQLite receipt/write
  └── upsert/delete/repeat/delete-ID-reuse               ├── RemoteViews refresh
[PLANNED ★★★] action receiver                            ├── generation -> WorkManager convergence
  ├── exact intent/date/binding/record validation        └── Flutter later reads same value
  ├── duplicate/overflow/busy/CAS/future/corrupt        [+] Lifecycle/recovery [→E2E]
  └── commit/enqueue failure/private retry               ├── boot/time/timezone/package/resize
[PLANNED ★★★] RemoteViews/provider                       ├── delete busy/retry/stale-ID cleanup
  ├── small/medium/large + dark/2x/narrow                └── HOME -> am kill -> same-task restore
  ├── immutable token/minimal mutable template          [+] Diagnose widget health
  └── bounded collection/no getViewAt I/O                ├── healthy/stale/error/retry
[PLANNED ★★★] launch coordinator                         └── privacy-safe exported snapshot
  ├── cold/hot/duplicate/onboarding/stale query
  └── missing/archived/old version safe fallback
[PLANNED ★★★] artifact/manifest isolation
  ├── default connected no destructive side effect
  └── debug/release APK+AAR no test-only content

COVERAGE TARGET: 18/18 behavior groups planned at ★★★ quality
E2E: API28 + API36 emulator; Xiaomi launcher remains M9 physical-device gate
```

### 4.2 故障模式与恢复边界

| 故障 | 测试 | 处理 | 用户可见结果 |
|---|---|---|---|
| DB busy / CAS conflict | API36 锁库 + retry E2E | 同 operation ID 私有 Alarm 重试 | 保留旧视图，稍后自动刷新 |
| future schema / corrupt | 主库与 sidecar 逐字节断言 | 文件不变，不删除/恢复/覆盖 | 安全升级/错误视图，可进诊断 |
| generation 已提交、enqueue 失败 | 注入 enqueue failure 后真实 Alarm | 私有 Alarm 重读 generation 并 enqueue | 记录已成功，提醒稍后收敛 |
| Launcher 重复删除 / ID 重用 | repeat delete + cross-provider ID | live-ID 对账后幂等重建/清理 | 无幽灵 widget、无跨绑 |
| collection fill-in 篡改 | action/data/extras 单字段变异 | `NO_OP`，不打开写事务 | 视图不变，无错误数据 |
| projection 读取失败 | open/query/busy/future/corrupt | 保留旧视图或安全 error view | 可重试，不出现半新半旧 |
| process death | host `pidof` 为空后的系统链 | SQLite/AppWidgetManager/WorkManager 重建 | 点击仍生效，稍后打开应用一致 |
| 诊断桥返回敏感字段 | 恶意 native payload 测试 | closed decoder + 固定文案 | 只显示计数/结果码/本地时间 |

### 4.3 实施与并行策略

Task 1～8 按硬依赖链串行推进。authority、共享数据库访问、record write、RemoteViews 和刷新协调器都
修改同一插件与同一 contract，不适合并行写入；独立复审只能在每个 task GREEN 后只读执行，避免
共享工作树互相覆盖。实现坚持单一数据库权威、单一 refresh gateway、单一 launch coordinator，
不为了未来平台预建抽象。

### 4.4 明确不在 M5

- iOS WidgetKit、HarmonyOS 卡片；
- 任意数值输入、实时计时、锁屏组件；
- M6 纪念日、M7 日历统计、M8 隐私锁和本地备份业务；
- Xiaomi 真机启动器/省电验收与商店发布（统一在 M9）；
- schema v4、云端服务、账号与网络权限。

### 4.5 复审结论

- 架构：继续复用 schema v3 与现有 reminder generation，不引入第二权威；
- 安全：只有 collection template 最小 mutable，其余 token immutable，所有平台输入重校验；
- 质量：数据库验证抽为共享基础设施，业务 gateway 不互相调用；
- 测试：补齐 P-019、冷进程、same-task restore、默认非破坏隔离和系统 Intent exact shape；
- 性能：批量 projection、50 行上限、稳定 token 身份、无 `getViewAt` I/O；
- 剩余产品决策：0；剩余未建模技术决策：0。

## 5. Implementation Tasks

Synthesized from this review's findings. 每项均已映射到 Task 1～8，执行时按 TDD 逐项关闭。

- [x] **T1 (P1, human: ~1d / CC: ~45min)** — Database contract — 冻结 widget authority 与双端 structure-only validator
  - Surfaced by: Architecture — Kotlin 不能通过未建模 SQL 读取 Flutter 权威库
  - Files: `docs/contracts/`、`lib/core/database/`、plugin storage contract
  - Verify: Dart contract tests + Kotlin databaseContractJvmTest
- [x] **T2 (P1, human: ~1d / CC: ~45min)** — Storage — 抽取共享 DB 防护并实现批量 projection/binding gateway
  - Surfaced by: Code Quality — 复制 reminder DB 防护会产生双实现漂移
  - Files: plugin storage/widget gateways
  - Verify: reminder gateway regression + widget real-SQL instrumentation
- [x] **T3 (P1, human: ~1d / CC: ~45min)** — Record write — 实现 admission 后原子记录、防重和 enqueue 重试
  - Surfaced by: Architecture — click identity、业务日和 binding 都可能在点击前变陈旧
  - Files: widget action identity/writer/receiver/retry
  - Verify: receiver JVM + API36 busy/CAS/duplicate/cold-process E2E
- [x] **T4 (P1, human: ~2d / CC: ~1h)** — RemoteViews — 实现两类三尺寸视图与有界 PendingIntent/collection
  - Surfaced by: Performance — N+1 SQL、无界行与随机 token 会随刷新累积
  - Files: widget providers/service/layout/resources
  - Verify: rendering tests + API28/36 provider tests + 1,000-refresh resource test
- [x] **T5 (P1, human: ~1d / CC: ~45min)** — Configuration/navigation — 实现严格配置和一次性安全启动目标
  - Surfaced by: Architecture — exported config 与 ActivityRecord 恢复是平台 trust boundary
  - Files: configure activity、plugin delivery、Dart pending target/router
  - Verify: invalid/config/reconfigure + cold/hot/restore flow
- [x] **T6 (P1, human: ~1d / CC: ~45min)** — Refresh/recovery — 统一刷新来源并对账 live widget IDs
  - Surfaced by: Test Review — delete busy、ID 重用与系统恢复会留下 stale binding
  - Files: native refresh coordinator/system receiver、Dart refresh gateway
  - Verify: lifecycle matrix + action-specific system Intent tests
- [x] **T7 (P2, human: ~4h / CC: ~25min)** — Diagnostics — 扩展 P-019 widget 健康摘要且保持脱敏
  - Surfaced by: Test Review — `PAGES.md` 已要求 M5 扩展，但原计划未交付用户入口
  - Files: widget diagnostics store/bridge、existing diagnostics page/l10n/tests
  - Verify: healthy/stale/error/retry/privacy + 2x/narrow/dark/TalkBack
- [x] **T8 (P1, human: ~1d / CC: ~45min)** — Acceptance — 关闭 API28/36、冷进程和正式产物门禁
  - Surfaced by: Test Review — helper 调用无法证明 Launcher/AMS/进程恢复真实链
  - Files: app/plugin instrumentation、quality gate、evidence docs
  - Verify: full Flutter/Kotlin/device/build/artifact matrix
- [x] **T9 (P2, human: ~3h / CC: ~20min)** — Performance — 建立 500 habits/50 widgets baseline
  - Surfaced by: Performance — RemoteViews 有系统时限且每实例重读会放大成本
  - Files: widget performance tests/evidence
  - Verify: fixed-query count、50-row cap、2x p95 regression gate、bounded tokens
- [x] **T10 (P2, human: ~3h / CC: ~20min)** — Documentation — 刷新需求追踪、架构与交付状态
  - Surfaced by: Scope — M5 证据必须和 M9 Xiaomi/iOS/Harmony 状态分开
  - Files: README + delivery/implementation/traceability/pages/architecture/toolchain docs
  - Verify: stale scan + diff check + evidence link audit

## 6. M5 完成门

- FR-WIDGET-001～007 全部有 production 实现和测试证据；
- Flutter 不运行时四类动作真实写入同一 schema v3 数据库；
- today/single 两类 widget、small/medium/large、配置/重配置和安全导航可用；
- operation receipt、防重、overflow、DB busy、future/corrupt、归档/删除全部 fail-closed；
- 应用 durable write、系统事件和 widget 生命周期都能刷新；
- reminder generation/WorkManager 在 widget 写后最终收敛；
- Dart/Kotlin authority 独立 structure-only validator 一致；
- Flutter full、analyze、Kotlin JVM、API 28/36 instrumentation、Debug/Release APK+AAR 和产物隔离
  全部 fresh GREEN；
- P0/P1 为 0；
- Xiaomi 状态明确为“待 M9 真机验收”，不冒充已完成。

## GSTACK REVIEW REPORT

| Review | Trigger | Why | Runs | Status | Findings |
|--------|---------|-----|------|--------|----------|
| CEO Review | `/plan-ceo-review` | Scope & strategy | 0 | NOT RUN | — |
| Codex Review | `/codex review` | Independent 2nd opinion | 0 | NOT RUN | — |
| Eng Review | `/plan-eng-review` | Architecture & tests (required) | 1 | CLEAR | 12 issues, 0 critical gaps; all folded into Tasks 1～10 |
| Design Review | `/plan-design-review` | UI/UX gaps | 0 | NOT RUN | — |
| DX Review | `/plan-devex-review` | Developer experience gaps | 0 | NOT RUN | — |

**VERDICT:** ENG CLEARED — M5 plan is ready to implement; M9 Xiaomi physical-device acceptance remains explicitly deferred.

NO UNRESOLVED DECISIONS
