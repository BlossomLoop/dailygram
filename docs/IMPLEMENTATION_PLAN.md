# DailyGram 分阶段实施与验收计划

需求、页面、代码、自动化和设备验证的实时状态统一记录在
[`DELIVERY_STATUS.md`](DELIVERY_STATUS.md)。本文件定义阶段范围与验收条件；
`DELIVERY_STATUS.md` 是完成状态的唯一事实来源。

需求到阶段设计、执行计划、自动化和设备门禁的归属统一记录在
[`REQUIREMENTS_TRACEABILITY.md`](REQUIREMENTS_TRACEABILITY.md)。三份文档职责不得
互换：本文件管路线，追踪矩阵管归属，交付状态管事实证据。

## 1. 执行约束

- 全局产品基线由 `PRD.md`、`PAGES.md`、`ARCHITECTURE.md` 和
  `DATA_MODEL.md` 共同组成；阶段计划只能引用或修订基线，不能另起一套需求；
- 每个里程碑固定经过 G0 基线覆盖、G1 设计批准、G2 工程评审、G3 执行计划冻结、
  G4 TDD 与自动化、G5 设备与发布闭环；前一门禁未关闭不得进入后一门禁；
- 每个阶段做一次设计和一次执行计划，不重新进行完整需求访谈；只有基线中未定义且
  会改变用户行为的事项才逐项确认，并在同一文档变更中回写全局基线；
- 大里程碑允许拆成 A/B/C 工作包，但每个工作包必须有独立产出、依赖和验证门槛；
- 每个环节只使用确实匹配任务的 Skill，并提前说明用途；
- 仅在用户明确要求并确认后创建 Git 分支或 commit；未经要求不 push；
- 涉及 Flutter/Xcode/依赖安装时，先按高风险操作格式请求明确确认；
- 未经真机或自动化验证的能力必须标记为未验证。
- 只有概要计划的里程碑，在开始编码前必须先建立包含任务勾选、测试命令和
  验收证据的详细计划；
- 每次交付必须同步详细计划勾选、`DELIVERY_STATUS.md`、README 和验证证据。

阶段状态按以下顺序推进：

```text
概要基线 → 设计中 → 设计已批 → 工程评审中 → 计划已冻结
        → 实施中 → 自动化通过 → 设备待验 → 完成
```

状态不得跨级。完整门禁、文档职责和工作包映射见
[`REQUIREMENTS_TRACEABILITY.md`](REQUIREMENTS_TRACEABILITY.md)。

### 1.1 路线依赖

```text
准入 → M1 → M2 → M3 → M4
                    ├──→ M5 Android 小组件
                    ├──→ M6 纪念日
                    └──→ M7 日历与统计
                         M5 + M6 + M7 → M8 → M9
```

当前按 M1～M9 顺序交付。依赖图用于防止后续阶段绕过前置契约，不表示已授权并行开发。

## 2. 准入阶段：工具链

### 目标

建立可重复的 Android 与 iOS 开发环境。

### 工作

- 安装并锁定 Flutter stable SDK；
- 配置 Android SDK、platform tools、必要 API 与模拟器；
- 安装完整 Xcode 和至少一个 iOS 16+ Simulator runtime；
- 运行 `flutter doctor -v`；
- 连接 Xiaomi 真机并记录型号、系统版本和 Android API；
- 创建不含业务代码的最小 smoke app，验证 Android 真机和 iOS Simulator。

### 退出条件

- `flutter doctor -v` 的 Android 项通过；
- iOS Simulator 可启动 Flutter smoke app；
- Xiaomi 真机可通过 `adb devices` 稳定识别；
- 工具版本和安装步骤写入仓库。

## 3. M1：工程骨架与质量门禁

**需求与页面覆盖：** FR-PRIVACY-001～003、FR-UI-001～002、
FR-I18N-001～002 的基础与持续门禁；P-018 的主题基础，不代表设置页面完成。

### 交付

- Flutter 工程；
- feature-first 目录；
- 国际化、主题、路由、错误模型；
- Riverpod 依赖边界；
- lint、format、unit/widget test；
- Android 9 / iOS 16 最低版本；
- 无联网依赖和 Android `INTERNET` 权限检查。

### 验收

- Android 与 iOS smoke build 通过；
- 浅色、深色、简体中文切换通过；
- CI 等价本地命令可一键执行；
- 依赖清单有用途说明。

## 4. M2：领域模型与 SQLite

**需求与页面覆盖：** 本阶段提供 M3、M5、M7 的数据和纯规则前置，不独立
关闭用户可见 FR 或页面；Repository/Service 存在不代表生产页面已经接入。

### 交付

- habits、schedule versions、records、record operation receipts、pauses；
- schema v1 中的 app settings 与 widget bindings 基础表；
- repositories 与 transaction service；
- 业务日、达标、周目标、连续性算法；
- schema v1、迁移框架和 fixture；
- 数据库契约文档与 Kotlin 可访问表白名单。

### 验收

- 数据模型单元测试通过；
- 换日、时区、跨周样例通过；
- 历史编辑后统计重算正确；
- schema/外键/级联测试通过。

## 5. M3：今日与习惯闭环

**需求与页面覆盖：** FR-TODAY-001～003、005、FR-TODAY-006 的习惯入口、
FR-HABIT-001～006、FR-RECORD-001～005；P-002～P-007、P-014 基础入口和
P-018。FR-TODAY-001 的提醒优先级、FR-HABIT-002/003/005 的提醒部分在 M4
关闭；FR-TODAY-004 与 FR-TODAY-006 的纪念日入口在 M6 关闭。

**详细执行计划（按顺序）：**

1. [M3A 生产组合根与本地设置](superpowers/plans/2026-08-01-m3a-runtime-settings.md)；
2. [M3B 习惯管理闭环](superpowers/plans/2026-08-01-m3b-habit-management.md)；
3. [M3C 今天打卡与历史记录](superpowers/plans/2026-08-01-m3c-today-recording.md)。

**状态：已完成。** 2026-08-02 M3A～M3C 已通过完整质量门禁和 Android API 36
模拟器用户闭环；提醒优先级、纪念日入口及其余跨阶段能力继续按 M4/M6 边界交付。

### 交付

- 首次引导；
- 今天页；
- 创建/编辑习惯；
- 完成、计次、数值、时长记录；
- 暂停、归档、恢复和删除；
- 历史补录与编辑。
- 全部习惯、习惯详情和基础设置入口；
- 生产数据库、Repository 与事务服务的 Riverpod 依赖注入。

### 验收

- 四种习惯均可从创建走到统计所需的有效记录；
- 进程重启后数据保持；
- 快速重复点击不产生错误累计；
- 大字体、空状态和错误状态可用。

## 6. M4：本地提醒

**需求与页面覆盖：** FR-REMINDER-001～008、FR-TODAY-001 的提醒优先级、
FR-HABIT-002/003/005 的提醒部分；P-003/004/005/014 的提醒部分、P-015，以及
P-019 的提醒诊断部分。

**阶段设计：**
[`M4 本地提醒设计`](superpowers/plans/2026-08-03-m4-local-reminders-design.md)。
产品行为和总体设计已逐段确认，G2 工程评审已通过且无未决决策；G3 已拆为三份详细执行
计划并冻结。M4A Task 1～6 已完成 schema v3、迁移/数据库契约、提醒配置领域模型、设置扩展、
Drift 仓储、新习惯默认值事务接线、eligibility、Planner、稳定 ID、Reconciler、generation
CAS、取消债务投影、封闭诊断码、fake Scheduler、真实文件数据库闭环与 500 习惯/21,000
候选性能门禁，并通过独立规格、代码质量及主流程全量门禁。M4B Task 0 原为后台 Dart 入口
阻断性验证；该任务已于 2026-08-06 通过 headless engine、本地 plugin、真实 schema v3
数据库、WorkManager 重试状态机和 API 36 进程外矩阵。M4B Task 1 已于 2026-08-07 完成
Kotlin 严格契约、schema gate、最小投影网关、条件 CAS 与非破坏性 corruption 处理。M4B Task 2
已完成 AlarmManager 普通/精确调度、固定渠道、四层能力查询和生产 MethodChannel 接线；Task 3
已完成 Receiver 原子终态、延迟合并、真实通知展示与安全 content Intent；Task 4 已完成五类
系统事件、BOOT 恢复、唯一 WorkManager、12 小时安全网和冷/热进程 generation 收敛。该段保留
当时进入 Task 5 的历史记录；M4 的页面和完整设备验收状态以 M4C 计划与交付台账为准。

**固定工作包（按顺序）：**

1. **[M4A 提醒规则与 schema v3](superpowers/plans/2026-08-03-m4a-reminder-rules-schema-v3.md)**：
   提醒配置、多个时间、追提醒、Planner、Reconciler、可重建投影、迁移和跨端 fixture；
2. **[M4B Android 调度与恢复](superpowers/plans/2026-08-03-m4b-android-reminder-runtime.md)**：
   普通/精确闹钟、权限、通知、系统事件、后台补齐、开机恢复和原生契约；
3. **[M4C 页面、诊断与设备验收](superpowers/plans/2026-08-03-m4c-reminder-ui-device-acceptance.md)**：
   习惯表单/详情、提醒与权限页、今天页提醒优先级、本地诊断、通知深链、模拟器和 Xiaomi
   真机矩阵。

M4A/M4B/M4C 的详细执行计划以已通过的 G2 结论为前置。后台 Dart 补齐、冷启动深链、
原生 SQLite 状态写入、权限撤销、容量、revision、WorkManager generation 和延迟合并均已
冻结，执行计划不得在编码时改写其语义。

### 交付

- 通知权限引导；
- 多提醒、追提醒；
- 完成后取消追提醒；
- 换日、时区、编辑后的幂等协调；
- Android 开机/权限变化恢复；
- 本地提醒诊断页。

### 验收

- Android 模拟器与 Xiaomi 真机矩阵通过；
- 应用被杀死后通知由系统交付；
- 重启后计划恢复；
- 权限拒绝和撤销均有明确状态；
- iOS 仅验证 Scheduler 抽象和纯 Dart 规则可复用；本阶段不宣称 iOS 通知已实现。

## 7. M5：Android 小组件

**需求与页面覆盖：** FR-WIDGET-001～007；Android 系统桌面入口和单习惯配置页。

**阶段设计与详细计划：**
[`M5 Android 小组件设计`](superpowers/specs/2026-08-10-m5-android-widget-design.md)；
[`M5 Android 小组件实施计划`](superpowers/plans/2026-08-10-m5-android-widget.md)。

**当前状态：完成。** Task 1～8 已完成；API 28/36 自动化、性能、视觉宿主、冷进程和
Debug/Release APK+AAR 子门均通过。真实 Launcher、实际 TalkBack 和 Xiaomi 真机按冻结范围
留到 M9 最终设备阶段，不作为 M5 完成门。

### 交付

- 今日列表组件；
- 单习惯组件与配置页；
- Kotlin 数据库网关；
- 四种类型的快捷动作；
- 换日、归档、删除、schema 不兼容处理；
- Flutter/Kotlin 共享 fixture 契约测试。

### 验收

- Flutter 进程未运行时可写入记录；
- API 28/36 closed matrix 通过；若 API 28 system image 缺失，必须记录为基础设施阻断，
  不得用 API 36 外推；
- 快速连点保持正确；
- 数据库忙和升级中不损坏数据；
- 应用打开后立即看到小组件写入结果。
- Xiaomi 启动器的添加、缩放、移除、重配置、后台和省电矩阵统一进入 M9 最终真机门；
  M5 只记录待验，不冒充真机完成。

## 8. M6：纪念日

**需求与页面覆盖：** FR-ANNIV-001～006，以及 FR-TODAY-004 的纪念日数据；
P-011～P-013。

**设计与计划：**
[`M6 纪念日设计`](superpowers/specs/2026-08-13-m6-anniversaries-design.md)；
[`M6 纪念日实施计划`](superpowers/plans/2026-08-13-m6-anniversaries.md)。

**当前状态：完成 / GO。** Task 1～10、API 28/36、fresh evidence 门禁和独立只读规格/质量
双评审均已完成。两端均通过 plugin 180/180、App 默认 13/13，API 36 另有 strict cold/hot、
进程恢复、系统事件和视觉语义证据；最终双评审 P0/P1/P2=0。

### 交付

- 公历/农历创建与编辑；
- 单次/年度重复；
- 倒数与累计天数；
- 提前提醒；
- 闰月与无效日期规则。
- 创建、编辑、排序、归档、恢复和删除；
- 纪念日列表与详情。

### 验收

- 公历闰年、农历闰月和月末 fixture 通过；
- 跨年下次日期正确；
- 修改/归档后旧提醒被取消；
- Android/iOS 计算结果一致。

## 9. M7：日历与统计

**需求与页面覆盖：** FR-STATS-001～006、FR-RECORD-004 的可见统计闭环；
P-008～P-010。

**当前状态：完成 / GO。** 详细设计、Task 1～11、schema v5、生命周期线性投影、固定四查询
仓储、月段缓存/精确失效、P-008～P-010、API 28/36、性能/视觉/进程恢复、产物和 evidence
门禁均已关闭；独立规格与架构复核 P0/P1/P2=0。

### 交付

- 月历；
- 连续天数、最长连续、累计；
- 周/月完成率；
- 计次/数值/时长趋势图；
- 暂停日期和 schedule version 处理。

### 验收

- 统计结果由原始记录可重复计算；
- 历史编辑只重算必要范围；
- 图表同时提供文字摘要；
- 大数据量基准下滚动和查询达到可接受水平。

## 10. M8：隐私、应用锁与备份

**需求与页面覆盖：** FR-PRIVACY-004～006、FR-BACKUP-001～007；
P-001、P-014、P-016～P-017，以及 P-019 的数据库健康和脱敏导出部分。

### 交付

- 生物识别/设备凭据应用锁；
- 通知内容隐藏；
- 加密导出；
- 临时库验证和原子导入；
- Android/iOS 互导 fixture；
- 脱敏诊断导出。

### 验收

- 错误密码、损坏文件和未来版本均不修改当前数据；
- 正确导入后实体计数、抽样记录和统计一致；
- 备份文件中搜索不到明文名称；
- 应用锁密钥不进入 SQLite 或备份；
- 导入后提醒和小组件正确重建。

## 11. M9：Beta 硬化

**覆盖范围：** 对 M1～M8 的全部 FR、19 个页面和平台门禁做发布闭环，
不新增业务功能。

### 交付

- Android release APK；
- iOS Simulator 安装构建；
- Xiaomi 14 天稳定性验证记录；
- 性能、可访问性和隐私检查；
- 已知限制与恢复手册；
- Beta 数据升级演练。

### 发布门禁

| 门禁 | Android | iOS |
|---|---|---|
| 构建 | Release APK 通过 | Simulator build 通过 |
| 设备 | Xiaomi 真机 | 无真机，明确未验证 |
| 数据 | 14 天无丢失 | 主流程 fixture |
| 提醒 | 重启/杀进程/权限矩阵 | Simulator 接口验证 |
| 小组件 | 两类均通过 | 不在范围 |
| 备份 | 导出、损坏拒绝、恢复通过 | 导入 Android fixture 通过 |
| 网络 | 无运行时请求 | 无运行时请求 |
| 自动化 | unit/widget/instrumentation 通过 | unit/widget 通过 |

## 12. 建议的 Skill 使用

| 环节 | Skill | 用途 |
|---|---|---|
| 需求澄清 | `grill-me` | 逐项冻结范围 |
| 架构方案 | `archify` | 生成并验证跨端架构图 |
| 视觉设计阶段 | `design-taste-frontend`（需先验证其移动端适用性） | 约束视觉方向，若不适配则不用 |
| 图标/启动视觉 | `imagegen` | 仅在确认需要位图资产后生成 |
| 应用可用性验收 | `ux-audit`（仅当可操作应用已就绪且适配移动端测试） | 真实交互式走查 |
| 分阶段编码 | `superpowers` | 计划执行、TDD、子任务复审和完成前验证 |
| 数据安全复审 | `gstack-cso` | 审查本地数据、SQLite 契约与跨语言写入边界 |

Skill 负责约束工作流和复审；具体 Flutter、SQLite、Kotlin 实现仍遵循仓库工程规范，不强行套用不相关能力。

## 13. 当前执行门

总计划不维护阶段完成状态；实时状态和证据只查看
[`DELIVERY_STATUS.md`](DELIVERY_STATUS.md)。

M5 设备兼容性门已关闭：Task 1～8 完成，API 28/36 closed matrix 均为 GREEN。M6 Task 1～10、
API 28/36、最终 evidence 门禁及独立双评审均已完成。真实 Launcher、
实际 TalkBack、Xiaomi 真机和 iOS 留到 M9 最终设备阶段，不得反向计入 M5/M6。

### 13.1 当前开发迭代与远端基线

当前分支为 `codex/m7-calendar-statistics`；M7 最终受评审源码提交为
`c2662a805615dac1593c9679240b0818e35bf0df`，API 28/36 与 evidence 均绑定该提交，未 push。
历史 M4～M6 基线和验证数据保留在下文，仅作为既有证据，不代表当前 M7 门禁状态。

M7 已完成，下一开发目标按路线进入 **M8 隐私、应用锁与备份设计门**。真实
Launcher、TalkBack、Xiaomi 与 iOS 验收仍按计划留到 M9，不提前实现 M8～M9。
进入条件已满足：Task 4 的系统恢复与 Task 5 的通知冷/热启动一次消费、真实最近任务进程恢复、
正式产物隔离与独立双复审均通过。Task 4 authority SHA-256 为
`5b50803ef31e014077a31ecf8b8eb2ed9e59defda647b19db08af2af6d73bd08`；全仓 859/859、
plugin API 36 56/56、静态分析 0。App connected 报告 4/4，但其中两个 host-phase 方法在默认
phase 下直接返回；冷进程完成证据来自独立 prepare → `am kill` → assert 两阶段链。Task 5
focused Flutter 32/32、native JVM/API 36 与严格 cold OPEN_REMINDER → HOME → `am kill` → Recents
恢复链均通过，规格与质量复审 GO。质量复审保留 exported Launcher 可伪造结构化 Intent、saved-state
原始 stableId 应改摘要两个非阻断 P2；二者不阻断 M4C，也不扩大当前范围。Task 6 fresh
证据为全仓 882/882、plugin API 36 59/59、App 默认安全门禁 7/7、显式 chain phase suite 5/5
（其中 2 条真实链）
和完整系统外路径矩阵。

M4C Task 1 已以习惯提醒表单、同事务保存、详情摘要和真实数据库回归关闭；Task 2 已以提醒/权限
与诊断页面、固定 10 秒测试通知、Flutter 全仓 932/932、静态分析 0、native JVM、API 36 8/8、
Debug/Release APK+AAR 构建及独立复审 GO 关闭。Task 2 保留一个非阻断 P2：自动化尚未直接
断言 TalkBack Semantics 遍历树。该 P2 不替代 Task 5 的 Xiaomi 真机验收。

M4C Task 3 已以共享 eligibility、单一业务时间快照、固定 6 SELECT 周快照、到期语义提示和稳定
排序关闭；fresh 门禁为 Flutter 940/940、静态分析 0、格式 195/195、Debug/Release APK 构建。
500 习惯快照中位数 275.797 ms、p95 286.987 ms。`gstack-review` 发现的日切双时钟竞态已通过
RED→GREEN 回归关闭。

### 13.2 后续交付检查点

| 检查点 | 范围 | 进入条件 | 退出条件 |
|---|---|---|---|
| C1 | M4B Task 2：Alarm/渠道/能力 | 计划调整已推送；基线为 `778d4d2`；Task 1 已关闭 | 已关闭；`f0feefe` 已推送远端任务分支 |
| C2 | M4B Task 3：Receiver/通知/CAS | C1 已验证并形成干净基线 | 已关闭；机器契约、真实 Receiver/通知链、35/35 instrumentation 与双复审通过 |
| C3 | M4B Task 4～5：系统恢复/通知导航 | C2 已关闭；Task 4～5 已关闭 | 已关闭；BOOT/TIME/PACKAGE 恢复、WorkManager 链、通知目标、冷/热启动及进程恢复一次消费通过 |
| C4 | M4B Task 6：完整 Android 门禁 | C3 已关闭 | 已关闭；882/882、plugin 59/59、App 默认 7/7、显式 chain phase suite 5/5（其中 2 条真实链）、完整 API 36 外路径和正式 APK 通过 |
| C5 | M4C Task 1～6：页面与设备闭环 | M4B 全部完成 | 本表保留 M4 历史检查点；其最终状态仍以 `DELIVERY_STATUS.md` 和 M4C 计划的实际证据为准 |

每个检查点先刷新对应计划和 `DELIVERY_STATUS.md`，再展示拟提交文件与新鲜验证证据；未经用户
明确确认不得 commit/push。检查点之间禁止复用脏工作区或把后续任务代码提前混入当前提交。

M5 已完成设计、实现、API 28/36 自动化与证据收口。M6 已完成设计、Task 1～10、API 28/36
设备子门、最终门禁和独立双评审，总体 GO。M7 已完成 Task 1～11、API 28/36、性能、视觉、
进程恢复、产物和 evidence 闭环。M8～M9 继续保持概要基线，
只有轮到对应阶段时才进入 G1 设计；不得把概要范围描述为已完成方案或可执行任务。
