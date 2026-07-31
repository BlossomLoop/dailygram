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
- 表单未保存离开时需要确认；
- 失败通过封闭的领域错误类型传递，不向 UI 暴露 SQLite/平台异常。

依赖版本在工程初始化阶段基于实际 Flutter SDK 锁定，本方案不虚构版本号。

## 5. 本地数据库

Flutter 侧使用 Drift 管理 schema、迁移和类型安全查询；底层仍为 SQLite。Android 小组件使用 Kotlin 的受限数据库网关访问同一个 SQLite 文件。

共享契约只允许：

- 查询今日可展示习惯；
- 按 `(habit_id, business_date)` UPSERT 一条 `habit_records`；
- 查询单习惯当前值；
- 读取换日配置；
- 读取小组件绑定。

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

## 6. Android 小组件

Android 官方把可勾选集合项归为集合/控制型小组件。DailyGram 采用“展示投影 + 直接写权威记录”的方式，避免要求 Flutter 进程常驻。参考 [Android App widgets overview](https://developer.android.com/develop/ui/views/appwidgets/overview)。

动作流程：

1. 用户点击小组件动作；
2. Kotlin `BroadcastReceiver` 验证 widget、habit 和 schema；
3. 根据当前时区与换日分钟计算业务日；
4. 在短事务中 UPSERT 当日记录；
5. 读取写入结果并刷新关联小组件；
6. 通知提醒协调器取消已完成任务的追提醒；
7. 下次 Flutter 启动时从 SQLite 自然读取最新数据，不做二次同步。

小组件只重复两条不可避免的纯规则：业务日计算和达标判断。两端使用同一份 fixture 契约测试，防止漂移。

## 7. 提醒架构

### 7.1 计划与执行分离

- Dart `ReminderPlanner`：根据习惯、纪念日、业务日和权限生成未来提醒计划；
- `scheduled_notifications`：可重建的本地投影；
- Android Scheduler：把计划映射到 AlarmManager/本地通知，并在重启后恢复；
- iOS Scheduler：把计划映射到 `UNUserNotificationCenter`；
- Reconciler：比较期望计划与系统已安排项，幂等增删。

Apple 的本地通知由系统在应用未运行时交付；任务完成后应按标识取消尚未触发请求。参考 [Scheduling a notification locally](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app)。

### 7.2 Android 准点策略

默认采用普通本地提醒。只有用户明确选择“尽量准点”时才请求系统允许的精确闹钟能力；权限不可用时降级并显示状态。Android 官方说明精确闹钟受特殊权限和省电策略约束，权限变化后需重新安排。参考 [Android Schedule alarms](https://developer.android.com/develop/background-work/services/alarms)。

不承诺绕过 Xiaomi 或其他厂商的后台限制。Beta 必须记录：

- 通知权限；
- 精确闹钟能力；
- 省电策略提示是否完成；
- 最近一次协调结果；
- 最近一次系统恢复事件。

### 7.3 iOS 有界调度

iOS 采用滚动窗口安排未来提醒，不一次展开无限重复：

- 优先安排最近触发项；
- 应用启动、恢复前台、数据变化和时区变化时补齐；
- 提醒 ID 稳定，可精确取消；
- 超出窗口的计划仍保留在数据库，可在后续协调时进入系统队列。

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

2026-07-31 检查结果：

- Java 21 可用；
- Flutter 3.44.8、Dart 3.12.2 已安装，CLI 遥测已关闭；
- Android SDK、Command-line Tools、API 36 与 ARM64 模拟器可用；
- Android 16 / API 36 模拟器已完成首次开机和 ADB 验证；
- 当前 `xcode-select` 指向 Command Line Tools；
- `simctl` 不可用，说明完整 Xcode/iOS Simulator 尚未就绪。

Android 工程初始化条件已满足。iOS 构建仍需完整 Xcode、iOS Simulator
和 CocoaPods；Xiaomi 真机连接与系统版本仍待验证。
