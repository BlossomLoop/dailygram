# DailyGram 需求与交付追踪矩阵

> 本文件回答“每项需求在哪个工作包设计、实施和验收”。  
> 需求当前状态和证据仍以 [`DELIVERY_STATUS.md`](DELIVERY_STATUS.md) 为唯一事实来源，
> 本文件不重复维护完成数量。

## 1. 文档职责

| 文档 | 唯一职责 | 不承担 |
|---|---|---|
| [`PRD.md`](PRD.md) | 产品目标、功能语义、权限和明确不做 | 代码文件和任务拆分 |
| [`PAGES.md`](PAGES.md) | 导航、页面内容、交互和用户可见状态 | 平台 API 和数据库结构 |
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | 跨里程碑技术边界、数据流和平台分工 | 任务进度 |
| [`DATA_MODEL.md`](DATA_MODEL.md) | 目标数据模型、约束、迁移和备份边界 | 当前代码完成状态 |
| [`IMPLEMENTATION_PLAN.md`](IMPLEMENTATION_PLAN.md) | 里程碑依赖、进入条件、退出门禁和工作包 | 逐条完成证据 |
| `docs/superpowers/plans/*-design.md` | 单个里程碑的已确认设计和取舍 | 全项目状态 |
| `docs/superpowers/plans/*.md` | 可执行任务、测试命令和任务状态 | 修改产品需求 |
| [`DELIVERY_STATUS.md`](DELIVERY_STATUS.md) | 需求、页面、自动化、设备和发布证据 | 重新定义需求 |
| [`README.md`](../README.md) | 当前安装包真实可见能力 | 内部规划细节 |

若阶段设计产生新的产品规则，必须先同步 `PRD.md`/`PAGES.md`；若改变跨阶段结构或
数据模型，必须同步 `ARCHITECTURE.md`/`DATA_MODEL.md`。完成同步后才能冻结执行计划。

## 2. 固定阶段门禁

```text
G0 全局基线覆盖
  ↓ 需求、页面、平台边界和目标里程碑均有归属
G1 阶段设计批准
  ↓ 只澄清原基线未定义的行为，并把新决策回写全局文档
G2 工程评审通过
  ↓ 架构、失败路径、测试、性能和设备边界无未决阻断项
G3 执行计划冻结
  ↓ 任务、依赖、测试命令、设备路径和状态刷新点完整
G4 TDD 实施与自动化门禁
  ↓ 每个任务红灯→实现→绿灯→回归，并刷新计划状态
G5 设备与发布闭环
  ↓ 安装真实产物走查要求的模拟器/真机矩阵，刷新交付证据
完成
```

硬规则：

- G0～G3 未关闭时不得开始该工作包业务编码；
- 新问题若改变产品语义，退回 G0/G1，而不是在代码中临时决定；
- 自动化通过不等于用户可达，模拟器通过不等于 Xiaomi 真机通过；
- 每完成一个执行任务，同步详细计划；每关闭一个工作包，同步本矩阵链接和
  `DELIVERY_STATUS.md`；
- 只有 G5 全部证据存在，里程碑总体状态才能记为完成。

## 3. 里程碑依赖

```text
准入工具链 → M1 → M2A → M2B → M2C → M3A → M3B → M3C
                                                   │
                                                   ▼
                                      M4A → M4B → M4C
                                                   │
                                 ┌─────────────────┼──────────────┐
                                 ▼                 ▼              ▼
                                M5                M6             M7
                                 └────────────┬────┴──────┬───────┘
                                              ▼           ▼
                                             M8 ────────→ M9
```

路线按里程碑顺序实施；图中的分支只表示能力依赖，不授权并行修改共享数据库和组合根。

## 4. 工作包追踪

最后一列是便于导航的门禁镜像，必须与 `DELIVERY_STATUS.md` 同次更新；两者冲突时以
`DELIVERY_STATUS.md` 为准。状态值：`完成 / 设计已批 / 工程评审中 / 概要基线 / 未开始`。

| 工作包 | 依赖 | 需求与页面 | 设计来源 | 执行计划 | 自动化门禁 | 设备/发布门禁 | 状态 |
|---|---|---|---|---|---|---|---|
| 准入工具链 | — | Android/iOS/Xiaomi 环境 | `IMPLEMENTATION_PLAN.md` §2 | 总计划 §2 | `flutter doctor -v`、smoke build | API 36 AVD；Xiaomi/iOS 待补 | 部分完成 |
| M1 工程骨架 | 准入 | FR-PRIVACY-001～003、FR-UI-001～002、FR-I18N-001～002；P-018 基础 | `ARCHITECTURE.md` §1～4、§9～10 | [`M1`](superpowers/plans/2026-07-31-m1-foundation.md) | format/analyze/unit/widget/manifest | Android 模拟器 | Android 范围完成 |
| M2A 领域与 schema v1 | M1 | 习惯、排期、记录、设置和契约前置 | `DATA_MODEL.md`、`ARCHITECTURE.md` §5 | [`M2A`](superpowers/plans/2026-07-31-m2a-domain-database-foundation.md) | domain/schema/migration | 不要求业务设备 | 完成 |
| M2B 持久化与事务 | M2A | FR-HABIT/RECORD 的数据前置 | `DATA_MODEL.md` §4～6 | [`M2B`](superpowers/plans/2026-07-31-m2b-habit-persistence.md) | repository/transaction/真实文件库 | Android 构建门禁 | 完成 |
| M2C 派生规则与契约 | M2B | FR-STATS-001～003、005～006 前置；业务日/达标/连续性 | `DATA_MODEL.md` §6、`ARCHITECTURE.md` §10 | [`M2C`](superpowers/plans/2026-07-31-m2c-derived-rules-contract.md) | 规则、fixture、契约、迁移 | Android 构建门禁 | 完成 |
| M3A 组合根与本地设置 | M2C | P-002、P-014、P-018；主题/换日/引导 | `PAGES.md`、`ARCHITECTURE.md` §4 | [`M3A`](superpowers/plans/2026-08-01-m3a-runtime-settings.md) | provider/router/settings/widget | API 36 模拟器 | 完成 |
| M3B 习惯管理 | M3A | FR-HABIT-001～006 的非提醒部分；P-004、P-005、P-007 | `PRD.md` §5.2、`PAGES.md` §4 | [`M3B`](superpowers/plans/2026-08-01-m3b-habit-management.md) | controller/form/repository/integration | API 36 管理路径 | 完成 |
| M3C 今天与历史记录 | M3B | FR-TODAY-001～003、005、006 习惯部分；FR-RECORD-001～005；P-003、P-006 | `PRD.md` §5.1/5.3、`PAGES.md` §3 | [`M3C`](superpowers/plans/2026-08-01-m3c-today-recording.md) | projection/controller/page/full regression | API 36 用户闭环 | 完成 |
| M4A 提醒规则与 schema v3 | M3C | FR-REMINDER-001～005；FR-HABIT-002/003/005 提醒部分 | [`M4 设计`](superpowers/plans/2026-08-03-m4-local-reminders-design.md) §3～6 | [`M4A`](superpowers/plans/2026-08-03-m4a-reminder-rules-schema-v3.md)，Task 1～6 已完成 | planner/reconciler/schema/migration/fixture；全仓 800/800 | 不单独宣称设备完成 | 完成 |
| M4B Android 调度与恢复 | M4A | FR-REMINDER-006～008；P-015、P-019 平台能力 | `M4 设计` §4/6/8/9/14 | [`M4B`](superpowers/plans/2026-08-03-m4b-android-reminder-runtime.md)，Task 0～6 完成 | 全仓 882/882、API 36 plugin 59/59、App 默认安全门禁 7/7、显式 chain phase suite 5/5（其中 2 条真实链）、通知 cold/hot/Recents 与完整系统外路径矩阵 | headless、数据库、Alarm/渠道、Receiver CAS、真实通知、系统恢复、WorkManager 收敛、通知一次性导航与正式 APK 通过 | 完成；C1～C4 已关闭 |
| M4C 页面、诊断与提醒验收 | M4B | FR-TODAY-001 提醒优先级；P-003、P-004、P-005、P-014、P-015、P-019 提醒部分 | `M4 设计` §7/10 | [`M4C`](superpowers/plans/2026-08-03-m4c-reminder-ui-device-acceptance.md)，Task 1～3 已完成 | Task 3：Flutter 940/940、analyze 0、格式 195/195、500 习惯固定 6 SELECT、Debug/Release APK 构建 | Xiaomi 真机矩阵仍待 | 进行中；详细状态以 M4C 计划为准 |
| M5 Android 小组件 | M4C | FR-WIDGET-001～007；系统桌面入口 | [`M5 设计`](superpowers/specs/2026-08-10-m5-android-widget-design.md) | [`M5 计划`](superpowers/plans/2026-08-10-m5-android-widget.md)；Task 1～8 完成 | Flutter 984/984、plugin API 28/36 179/179、App 默认 10/10、性能/视觉宿主/冷进程/产物隔离 | API 28/36 子门 GREEN；真实 Launcher/TalkBack 与 Xiaomi 按计划留到 M9 | 完成 |
| M6 纪念日 | M4C | FR-ANNIV-001～006、FR-TODAY-004/006 纪念日部分；P-011、P-012、P-013 | [`M6 设计`](superpowers/specs/2026-08-13-m6-anniversaries-design.md) | [`M6 计划`](superpowers/plans/2026-08-13-m6-anniversaries.md)；Task 1～10 完成 | Flutter 1052/1052、authority v4、500×5 性能、产物隔离 | API 28/36 plugin 180/180、App 13/13；独立双评审 P0/P1/P2=0 | 完成 / GO |
| M7 日历与统计 | M3C；M6 | FR-STATS-001～006、FR-RECORD-004 可见闭环；P-005、P-008、P-009、P-010 | `PRD.md` §5.7、`DATA_MODEL.md` §6 | [`M7 计划`](superpowers/plans/2026-08-14-m7-calendar-statistics.md)；Task 1～11 完成 | schema v5、线性投影、固定四查询、精确失效、P-008～P-010、Flutter 1231/1231 | API 28/36 plugin 180/180、App 16/16；性能/视觉/进程恢复/evidence GREEN | 完成 / GO |
| M8 隐私、应用锁与备份 | M4/M5/M6 | FR-PRIVACY-004～006、FR-BACKUP-001～007；P-001、P-014、P-016、P-017、P-019 | `PRD.md` §5.8/5.9、`ARCHITECTURE.md` §8/9 | 阶段开始前建立 | 密码学容器、临时库、原子恢复、失败回滚 | Android/iOS fixture 互导；Xiaomi | 概要基线 |
| M9 Beta 硬化 | M5～M8 | 全部持续门禁与发布闭环 | 全局基线 + 所有冻结计划 | 阶段开始前建立 | 全回归、升级、Release manifest | Xiaomi 14 天；iOS Simulator 预览 | 概要基线 |

## 5. 阶段设计规则

每个阶段只允许产生两份核心文档：

1. `*-design.md`：记录该阶段新增的行为决策、架构、数据流、失败边界和验收设计；
2. `*.md`：工程评审通过后生成的执行计划，包含任务、文件范围、测试命令、设备步骤和
   状态勾选。

若阶段足够大，可像 M3/M4 一样拆成 A/B/C 三个执行计划；拆分单位必须是可独立验证的
工作包，而不是随意按文件数量切割。产品需求不在每个执行计划中重新访谈，只引用全局
需求 ID；发现缺口时退回并修订全局基线。

阶段设计必须包含：

- 覆盖和不覆盖的需求/页面 ID；
- 复用的既有能力与新增边界；
- 用户行为、数据模型、数据流和平台差异；
- 权限、失败、恢复、安全和性能边界；
- 自动化、设备矩阵和完成门槛；
- 需要同步的全局文档，以及明确延期项。

执行计划必须包含：

- 有序任务、依赖关系、精确文件范围和每项状态；
- 每个行为先写失败测试、再最小实现、再回归的 TDD 步骤；
- 每项任务的目标测试、相关回归、全仓门禁和构建命令；
- 模拟器/真机用户路径、产物哈希和平台限制记录；
- `DELIVERY_STATUS.md`、README、追踪矩阵和设计文档的刷新点；
- 未获用户明确确认时不得执行的 commit、push、安装或破坏性操作。

## 6. M4 历史执行记录

M4 产品与技术设计已由用户确认，G2 工程评审、G3 三份执行计划冻结和 M4A Task 1～6
均已完成。M4B Task 0～6 已通过 headless/plugin/真实数据库阻断门、Kotlin 严格契约与投影网关、
AlarmManager/固定渠道、Receiver CAS/真实通知、系统事件恢复、WorkManager 冷/热进程链、API 36
矩阵及独立规格与代码质量复审；Task 6 已以 882/882、plugin 59/59、App 默认 7/7、显式
chain phase suite 5/5（其中 2 条真实链）和完整 API 36
外路径矩阵关闭。Task 5 已以严格 API 36 冷通知 ActivityRecord → HOME → `am kill` → 真实最近
任务恢复链关闭。M4C Task 1～3 的既有证据保留于 M4C 计划和 `DELIVERY_STATUS.md`；本节
不再作为当前执行门。M4 是否关闭仍只按 M4C 页面和设备矩阵的实际证据判断。

M4A Task 1～6 与 M4B Task 0～1 已随 `ecdda74` 推送至 `origin/main`，计划与交付状态已随
`7f623c2` 推送，Task 2 开发检查点重置已随 `778d4d2` 推送。Task 2 已以 `f0feefe` 推送至
远端任务分支；当前分支为 `codex/m4c-reminder-ui-device-acceptance`，M4C Task 1～2 本地检查点
为 `46a7c35`、`e268b32`，Task 3 尚未 commit/push。

## 7. M5 当前执行门

M5 已完成 G1 设计、G2 工程评审、G3 详细计划以及 Task 1～8。authority/shared fixture、
projection/binding、原子记录、RemoteViews、配置/安全导航以及刷新/诊断功能代码完成。API 36
证据子门为 GREEN，原始矩阵见
[`m5-api36-widget-matrix.md`](evidence/m5-api36-widget-matrix.md)；API 28 fresh closed matrix 见
[`m5-api28-widget-matrix.md`](evidence/m5-api28-widget-matrix.md)。两端自动化子门均为 GREEN。
真实 Launcher、实际 TalkBack 和 Xiaomi 真机按计划保留到 M9，不作为 M5 完成门。

## 8. M6 当前执行门

M6 G1 设计、G2 工程评审、G3 详细计划以及 Task 1～10 已完成；Task 10 已完成逐需求自审、
农历写前校验缺口 RED→GREEN、文档同步与 fresh 最终质量门。FR-ANNIV-001～006、
FR-TODAY-004/006 纪念日部分及 P-011～P-013 均可追踪到 schema v4、领域/仓储、页面、
提醒 authority/runtime、strict launch、API 28/36 和正式产物证据。原始矩阵见
[`m6-api28-anniversary-matrix.md`](evidence/m6-api28-anniversary-matrix.md) 与
[`m6-api36-anniversary-matrix.md`](evidence/m6-api36-anniversary-matrix.md)。

独立只读规格与质量双评审最终均为 P0/P1/P2=0、GO；带 API 28/36 evidence 目录的完整门禁
exit 0。M6 总体 **GO**；iOS/Xiaomi/真实 Launcher/TalkBack 仍按设计留到 M9，不构成 M6 缺口。

## 9. M7 当前执行门

M7 Task 1～11 已完成。schema v5 生命周期边界、历史/统计线性投影、固定四查询同事务快照、
月段摘要与精确失效、四类 Riverpod family、P-008 月历、P-009 总览和 P-010 可访问趋势图均已
闭环。最终 build id 为 [`20260814T095601Z-m7-v1`](evidence/m7/20260814T095601Z-m7-v1/metadata.json)：
API 28/36 plugin 180/180、App 16/16、显式 fixture 1/1；Flutter 1231/1231、analyze 0，
Debug/Release APK+AAR、视觉、性能、冷进程恢复、闭合 inventory/hash 与 fail-closed 负向门均 GREEN。
独立规格与架构复核最终为 P0/P1/P2=0、GO。
