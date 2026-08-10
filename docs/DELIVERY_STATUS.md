# DailyGram 交付状态与需求追踪

> 最后更新：2026-08-10
> 当前远端基线：`main` / `origin/main` 均为 `778d4d2`；M4 基础代码提交为 `ecdda74`，
> M4 计划与交付状态提交为 `7f623c2`，Task 2 开发检查点重置提交为 `778d4d2`。Task 2 已以
> `f0feefe` 推送至远端任务分支；当前分支为 `codex/m4b-task4-system-recovery`，基于
> Task 4 与 Task 5～6 代码已分别形成 `c551456`、`276c9a3` 检查点；自动化、API 36 和独立
> 复审已完成，尚未 push，下一执行门为 M4C。
> 状态事实来源：仓库代码、自动化测试、构建产物和设备验证记录。未经证据验证的能力不得标记为完成。

需求与工作包的设计、执行计划和门禁归属见
[`REQUIREMENTS_TRACEABILITY.md`](REQUIREMENTS_TRACEABILITY.md)；该矩阵不改变本文件作为
完成状态唯一事实来源的职责。

## 1. 状态定义

里程碑不能只用一个“完成”概括。每次刷新必须分别记录以下五个维度：

| 维度 | 可用状态 | 判定规则 |
|---|---|---|
| 计划 | 概要基线 / 设计中 / 设计已批 / 工程评审中 / 详细 / 已冻结 | 有需求基线或设计不等于有可执行任务；详细计划必须包含任务、验收和验证命令，已冻结还要求评审无未决阻断项 |
| 代码 | 未开始 / 前置完成 / 部分完成 / 完成 | 仅按仓库中实际存在且可调用的代码判断 |
| 用户可达 | 不可达 / 部分可达 / 可达 | 必须能从已安装应用的页面或系统入口完成操作 |
| 自动化 | 未运行 / 部分通过 / 通过 | 必须记录命令、测试数量或其他可复核结果 |
| 设备 | 未验证 / 模拟器通过 / 真机通过 | 模拟器、Xiaomi 真机和 iOS Simulator 分开记录 |

只有计划中的全部交付、验收条件、用户入口和要求的设备矩阵都有证据时，里程碑才可标记为“完成”。后端服务或数据库契约完成时，只能标记对应前置能力完成，不能据此宣称用户功能完成。

## 2. 当前里程碑总览

| 阶段 | 计划 | 代码 | 用户可达 | 自动化 | 设备 | 总体状态 | 证据与边界 |
|---|---|---|---|---|---|---|---|
| 准入工具链 | 详细 | 部分完成 | 不适用 | 部分通过 | Android 模拟器通过 | **部分完成** | Flutter 3.44.8、Android API 36、AVD 可用；Xcode、iOS Simulator、CocoaPods、Xiaomi 真机和 API 28 模拟器未完成 |
| M1 工程骨架 | 详细 | Android 范围完成 | 仅四个占位页 | Android 门禁通过 | Android 模拟器通过 | **部分完成** | `4a0acfb`；主计划要求 iOS smoke build，但尚未验证 |
| M2A 领域/数据库 | 详细 | 完成 | 不直接提供页面 | 通过 | 不要求业务设备验收 | **完成** | `c59d017`；领域模型、Drift schema v1、迁移快照和数据库约束 |
| M2B 持久化/事务 | 详细 | 完成 | 未接入生产页面 | 通过 | 不要求业务设备验收 | **完成** | `66096a9`；Repository、事务服务及真实数据库回滚测试 |
| M2C 派生规则/契约 | 详细 | 完成 | 未接入生产页面 | 通过 | 不要求业务设备验收 | **完成** | `8669f0d`；目标测试 268/268、全仓测试 338/338、Debug APK 和 Release Manifest 门禁 |
| M3 今日与习惯闭环 | 已冻结（M3A～M3C） | 完成 | 首次引导、设置、习惯管理、今天打卡和历史记录可达 | 通过（592/592） | API 36 模拟器通过 | **完成** | M3A～M3C 已闭环；提醒优先级、纪念日入口和统计图仍按 M4/M6/M7 交付 |
| M4 本地提醒 | 已冻结（M4A～M4C） | M4A、M4B Task 0～6 完成；M4C 未开始 | 通知点击可达；提醒配置页不可达 | 全仓 882/882、plugin API 36 59/59、App 默认安全门禁 7/7、显式 chain phase suite 5/5（其中 2 条真实链）、总门禁与独立复审 GO | API 36 已验证 headless、数据库、Alarm/渠道、Receiver CAS、真实通知、系统恢复、冷进程链、通知一次消费及系统外路径矩阵 | **进行中** | M4B 已完成；M4C 权限/提醒/诊断页面和 Xiaomi 真机验收仍未完成 |
| M5 Android 小组件 | 概要 | 仅数据库契约前置完成 | 不可达 | 仅契约测试通过 | 未验证 | **未开始** | 尚无 AppWidget、配置页、Kotlin 数据库网关和启动器验证 |
| M6 纪念日 | 概要 | 未开始 | 不可达 | 未运行 | 未验证 | **未开始** | 尚无纪念日领域、持久化、页面和提醒实现 |
| M7 日历与统计 | 概要 | 仅部分纯规则前置完成 | 不可达 | 规则测试通过 | 未验证 | **未开始** | 尚无月历、统计页面和趋势图；M2C 只提供部分计算前置 |
| M8 隐私/应用锁/备份 | 概要 | 仅离线 Manifest 前置完成 | 不可达 | 部分门禁通过 | 未验证 | **未开始** | 尚无应用锁、通知隐私、加密导入导出和诊断页面 |
| M9 Beta 硬化 | 概要 | 未开始 | 不可达 | 未运行 | 未验证 | **未开始** | Release APK、Xiaomi 14 天、iOS Simulator 和升级演练均未完成 |

当前可交付结论：仓库完成了 Android 工程骨架、M2 数据/规则基础，以及 M3A～M3C 的数据库升级、生产组合根、本地设置、首次引导、习惯管理、今天打卡和历史记录闭环。用户可创建四种习惯，执行今天主动作，从卡片进入详情并编辑、归零或删除记录，也可完成排序、暂停、恢复、归档和永久删除。M4A 已完成 schema v3、提醒配置、Planner/Reconciler、可重建投影和真实数据库/性能门禁；M4B Task 0～6 已完成 Android headless、原生数据库网关、AlarmManager 普通/精确调度、Receiver 原子终态、真实通知、系统事件恢复、WorkManager 安全网、通知冷/热启动一次消费及完整 API 36 外路径矩阵，但 M4C 的提醒页面尚未完成，因此提醒仍不可从页面配置。小组件、纪念日、日历、统计、备份和应用锁仍属于 M5～M9，当前安装包仍不是可用 Beta。

## 3. 功能需求追踪（59 条）

状态说明：

- **完成**：该条需求的用户功能和当前阶段要求的验证均已闭环；
- **部分完成**：跨里程碑需求的当前阶段部分已交付，但后续里程碑能力仍未闭环；
- **前置完成**：底层能力存在，但用户入口或跨模块闭环未完成；
- **未开始**：尚无可交付实现；
- **持续门禁**：已有基础实现，但后续所有功能仍必须持续满足。

### 3.1 今日、习惯与记录

| 需求 | 目标里程碑 | 当前状态 | 当前证据或缺口 |
|---|---|---|---|
| FR-TODAY-001 | M3 + M4 | 部分完成 | 今天页按用户排序批量展示应处理习惯；“已到提醒时间优先”依赖 M4 |
| FR-TODAY-002 | M3 | 完成 | 卡片展示当前值、目标值、完成状态和进度，并通过 API 36 模拟器验证 |
| FR-TODAY-003 | M3 | 完成 | 完成型支持完成/撤销，其他类型支持快捷增加，卡片可进入详情；四类动作均已设备验证 |
| FR-TODAY-004 | M3 + M6 | 未开始 | 最近纪念日依赖 M6 |
| FR-TODAY-005 | M3 | 完成 | 固定星期和 weekly quota 均展示本周完成天数与目标天数，批量投影有自动化覆盖 |
| FR-TODAY-006 | M3 + M6 | 部分完成 | 无今日习惯时提供创建第一个习惯和全部习惯入口；创建纪念日入口依赖 M6 |
| FR-HABIT-001 | M3 | 完成 | 四种习惯的创建、编辑、同状态排序和管理入口均已实现，并通过 API 36 模拟器主流程 |
| FR-HABIT-002 | M3 + M4 | 部分完成 | 名称、记录类型、目标、单位、周期和颜色表单已完成；提醒配置仍在 M4 |
| FR-HABIT-003 | M3 + M4 | 部分完成 | 暂停、恢复和状态展示已完成；提醒取消/恢复协调仍在 M4 |
| FR-HABIT-004 | M3 + M7 | 部分完成 | 归档、恢复及归档分组已完成；完整历史统计仍在 M7 |
| FR-HABIT-005 | M3 + M4 | 部分完成 | 永久删除二次确认和 SQLite 级联已完成；提醒清理仍在 M4 |
| FR-HABIT-006 | M3 | 完成 | 周期版本编辑与实际生效日提示已实现，并覆盖固定星期和 weekly quota |
| FR-RECORD-001 | M3 | 完成 | 每日聚合唯一约束、幂等 UUID 写入、今天与历史入口均已实现并由真实文件数据库验证 |
| FR-RECORD-002 | M3 | 完成 | 详情页可选择任意非未来有效日期，支持创建、修改、归零和删除记录 |
| FR-RECORD-003 | M3 | 完成 | 页面仅显示业务日期和值，不标记“补录”；内部时间戳保留在数据层 |
| FR-RECORD-004 | M3 + M7 | 部分完成 | 写入后会失效并重算日/周/月投影；M7 仍需交付可见日历和统计图表 |
| FR-RECORD-005 | M3 | 完成 | 页面与事务均拒绝负数，支持保存 0 和删除；边界与错误恢复有自动化覆盖 |

### 3.2 提醒与 Android 小组件

| 需求 | 目标里程碑 | 当前状态 | 当前证据或缺口 |
|---|---|---|---|
| FR-REMINDER-001 | M4A/M4C | 部分完成 | schema、领域不变量、仓储和 Planner 已支持 1～3 个普通提醒；表单入口尚未实现 |
| FR-REMINDER-002 | M4A/M4C | 部分完成 | Planner 已从实际最后普通提醒派生 0～3 次追提醒并处理跨业务日；页面入口尚未实现 |
| FR-REMINDER-003 | M4A/M4C | 部分完成 | 默认 2 次与全局默认只种子新习惯已在创建事务中实现；页面配置尚未实现 |
| FR-REMINDER-004 | M4A/M4B | 部分完成 | eligibility、trigger、Reconciler、取消债务、Android 幂等 schedule/cancel、Receiver 原子终态、系统恢复、通知点击与完整 M4B 门禁已完成；用户配置入口仍待 M4C |
| FR-REMINDER-005 | M4A/M4B | 部分完成 | 固定星期、周目标、暂停、跨周 eligibility、generation CAS、普通/精确平台调度、延迟合并、真实通知、BOOT/时间/能力恢复、12 小时安全网与一次性导航已通过 API 36 矩阵；页面仍待 M4C |
| FR-REMINDER-006 | M4B | 完成 | 无前台进程 headless、真实 Alarm→Receiver→通知、系统恢复、死进程 WorkManager 收敛、冷/热通知导航及 API 36 系统外路径矩阵均已验证 |
| FR-REMINDER-007 | M4B/M4C | 未开始 | 保存配置但明确未生效、重新授权后协调已确认；尚未实现 |
| FR-REMINDER-008 | M4B/M4C | 未开始 | Xiaomi 只诊断不绕过的边界已确认；真机尚未连接和验证 |
| FR-WIDGET-001 | M5 | 前置完成 | schema 和绑定契约存在；两类 AppWidget 尚未实现 |
| FR-WIDGET-002 | M5 | 前置完成 | 记录事务存在；原生点击动作尚未实现 |
| FR-WIDGET-003 | M5 | 前置完成 | 数据契约前置存在；步长配置和原生动作尚未实现 |
| FR-WIDGET-004 | M5 | 前置完成 | 权威 SQLite 契约已冻结；Kotlin 网关尚未实现 |
| FR-WIDGET-005 | M5 | 未开始 | 原生刷新、失败回滚和诊断尚未实现 |
| FR-WIDGET-006 | M5 | 未开始 | 换日和业务变化刷新链路尚未实现 |
| FR-WIDGET-007 | M5 | 未开始 | 产品限制已记录，仍需在配置和交互中落实 |

### 3.3 纪念日与统计

| 需求 | 目标里程碑 | 当前状态 | 当前证据或缺口 |
|---|---|---|---|
| FR-ANNIV-001 | M6 | 未开始 | 纪念日 CRUD、排序和归档尚未实现 |
| FR-ANNIV-002 | M6 | 未开始 | 公历/农历输入尚未实现 |
| FR-ANNIV-003 | M6 | 未开始 | 单次/年度重复尚未实现 |
| FR-ANNIV-004 | M6 + M4 | 未开始 | 多提前提醒尚未实现 |
| FR-ANNIV-005 | M6 | 未开始 | 详情页和日期差尚未实现 |
| FR-ANNIV-006 | M6 | 未开始 | 跨平台日期算法和 fixture 尚未实现 |
| FR-STATS-001 | M7 | 前置完成 | M2C 有每日投影；月历标记尚未实现 |
| FR-STATS-002 | M7 | 前置完成 | 连续性纯规则已实现；统计页面尚未实现 |
| FR-STATS-003 | M7 | 前置完成 | 周目标和历史投影前置存在；周/月页面尚未实现 |
| FR-STATS-004 | M7 | 未开始 | 三类趋势图尚未实现 |
| FR-STATS-005 | M7 | 前置完成 | M2C 已覆盖暂停日排除规则；页面尚未实现 |
| FR-STATS-006 | M7 | 前置完成 | schedule version 投影已实现；完整统计闭环未实现 |

### 3.4 隐私、备份、主题与语言

| 需求 | 目标里程碑 | 当前状态 | 当前证据或缺口 |
|---|---|---|---|
| FR-PRIVACY-001 | M1 + 持续门禁 | 持续门禁 | 当前依赖无 HTTP、广告、统计和崩溃上报 SDK |
| FR-PRIVACY-002 | M1 + M9 | 前置完成 | Release 合并 Manifest 无 `INTERNET`；最终 Release APK 仍待 M9 验证 |
| FR-PRIVACY-003 | M1 | 完成 | 当前数据库位于系统应用沙箱 |
| FR-PRIVACY-004 | M8 | 未开始 | 生物识别/设备凭据应用锁尚未实现 |
| FR-PRIVACY-005 | M8 | 未开始 | 通知内容隐藏尚未实现 |
| FR-PRIVACY-006 | M8 | 未开始 | 主动导出和脱敏诊断尚未实现 |
| FR-BACKUP-001 | M8 | 未开始 | 加密导出尚未实现 |
| FR-BACKUP-002 | M8 | 未开始 | 备份实体选择和容器尚未实现 |
| FR-BACKUP-003 | M8 | 未开始 | 版本、完整性和密码校验尚未实现 |
| FR-BACKUP-004 | M8 | 未开始 | 临时库验证和原子替换尚未实现 |
| FR-BACKUP-005 | M8 | 未开始 | Android/iOS 互导尚未实现 |
| FR-BACKUP-006 | M8 | 未开始 | 密码不落盘策略尚未实现 |
| FR-BACKUP-007 | M8 | 未开始 | 导入后提醒和小组件重建尚未实现 |
| FR-UI-001 | M1 + 持续门禁 | 完成 | 浅色、深色和跟随系统均可从设置入口切换并写入本地 SQLite；API 36 模拟器已验证深色主题在强停冷启动后保持 |
| FR-UI-002 | M1～M9 | 持续门禁 | M3 业务页面已完成 API 36 设备走查和 2 倍字体测试；后续页面继续纳入门禁 |
| FR-I18N-001 | M1 + 持续门禁 | 持续门禁 | 简体中文资源和生成链路已建立 |
| FR-I18N-002 | M1 + 持续门禁 | 持续门禁 | 当前可见文案使用资源；后续页面必须继续通过门禁 |

## 4. 页面追踪（19 个）

| 页面 | 目标里程碑 | 当前状态 | 当前入口或缺口 |
|---|---|---|---|
| P-001 启动与应用锁 | M8 | 未开始 | 当前直接进入应用壳，无锁定流程 |
| P-002 首次引导 | M3 | 完成 | 首次启动显示本地数据与能力边界，完成状态写入 SQLite；强停冷启动后不重复出现 |
| P-003 今天 | M3 + M4 + M6 | 部分完成 | M3 习惯列表与记录闭环可达；提醒优先级/受限状态由 M4、最近纪念日由 M6 完成 |
| P-004 创建/编辑习惯 | M3 + M4 | 部分完成 | M3 类型、周期、校验和保存已完成；提醒配置区由 M4 完成 |
| P-005 习惯详情 | M3 + M7 | 部分完成 | 基础详情、历史记录入口、编辑和状态管理已完成；趋势摘要仍由 M7 完成 |
| P-006 历史记录编辑 | M3 | 完成 | 日期选择、原值展示、保存、归零和删除均已实现；API 36 已实测从 1 改为 2 |
| P-007 全部习惯 | M3 | 完成 | 进行中/暂停/归档分组、同组排序、恢复和永久删除均可达 |
| P-008 日历 | M7 | 未开始 | 当前为占位页 |
| P-009 统计总览 | M7 | 未开始 | 当前为占位页 |
| P-010 单习惯趋势 | M7 | 未开始 | 无路由和页面 |
| P-011 纪念日列表 | M6 | 未开始 | 无路由和页面 |
| P-012 创建/编辑纪念日 | M6 | 未开始 | 无路由和页面 |
| P-013 纪念日详情 | M6 | 未开始 | 无路由和页面 |
| P-014 设置首页 | M3 + M8 | 部分完成 | 外观与换日入口已实现并通过 API 36 模拟器走查；提醒、隐私、备份等后续里程碑入口暂不显示 |
| P-015 提醒与权限 | M4C | 未开始 | 页面内容已在 M4 设计确认，仍无路由和页面代码 |
| P-016 隐私设置 | M8 | 未开始 | 无路由和页面 |
| P-017 备份与恢复 | M8 | 未开始 | 无路由和页面 |
| P-018 外观与语言 | M3 | 完成 | 跟随系统、浅色、深色可切换并由本地 SQLite 持久化；深色主题强停冷启动保持已在 API 36 模拟器验证，当前语言为简体中文 |
| P-019 本地诊断 | M4C + M5 + M8 | 未开始 | M4 接入提醒诊断，M5 追加小组件，M8 补齐数据库健康和脱敏导出 |

## 5. 平台范围与完整路线

当前冻结的 Beta 范围是 Android 9+ 真机 Beta 和 iOS 16+ Simulator 预览。Android 交互式桌面小组件在 M5；iOS 小组件和 HarmonyOS NEXT 明确不在当前 Beta 范围。

这意味着当前 M1～M9 不是最初 Android、iOS、HarmonyOS 完整愿景的全部路线。后续若恢复完整跨平台目标，必须在 M9 之后分别建立：

1. iOS 真机与发布阶段：真机提醒、应用锁、文件导入导出、签名和商店交付；
2. iOS 小组件阶段：WidgetKit 展示、交互能力和共享数据边界；
3. HarmonyOS 适配阶段：先验证 Flutter/鸿蒙技术路线，再单独定义通知、桌面卡片、本地存储和备份兼容方案。

上述三项当前均为**明确延期范围**，不能计入 M1～M9 完成率，也不能在没有新方案确认时直接实施。

## 6. 状态刷新规则

每次完成任务、阶段门禁或设备验证后，必须在同一次变更中更新：

1. 对应 `docs/superpowers/plans/` 详细计划的任务勾选；
2. 本文件的里程碑五维状态；
3. 本文件对应 FR 和页面行；
4. `README.md` 的当前用户可见状态；
5. 验证证据：命令、通过数量、commit、APK 哈希、模拟器或真机信息；
6. 本文件顶部“最后更新”和“分支基线”。
7. 若设计、执行计划或门禁链接变化，同步 `REQUIREMENTS_TRACEABILITY.md`；仅任务勾选
   变化时不重复改矩阵。

状态刷新时遵守以下硬规则：

- “代码完成”不自动提升为“用户可达”；
- Widget test 不能替代 Android 小组件 instrumentation 或 Xiaomi 启动器验证；
- Android 模拟器不能替代 Xiaomi 真机；
- iOS Simulator 不能替代 iPhone 真机；
- Debug APK 不能替代 Release APK 发布门禁；
- 只有概要计划的阶段，在编码前必须先补充详细执行计划；
- 若主计划验收仍有一项未通过，总体状态必须保持“部分完成”或“未完成”。

## 7. 下一执行门

M3“今日与习惯闭环”已按三个详细计划完成：

1. [`M3A 生产组合根与本地设置`](superpowers/plans/2026-08-01-m3a-runtime-settings.md)；
2. [`M3B 习惯管理闭环`](superpowers/plans/2026-08-01-m3b-habit-management.md)；
3. [`M3C 今天打卡与历史记录`](superpowers/plans/2026-08-01-m3c-today-recording.md)。

三个计划按顺序逐项覆盖：

- FR-TODAY-001～006；
- FR-HABIT-001～006；
- FR-RECORD-001～005；
- P-002～P-007、P-014 和 P-018；
- 生产数据库与 Repository 的 Riverpod 依赖注入；
- 创建、编辑、删除、空状态、错误恢复、快速重复点击、进程重启和大字体测试；
- Android 模拟器安装后的真实用户路径验收。

M3 完整门禁证据为格式 128/128、静态分析 0 问题、契约 10/10、迁移 11/11、真实文件数据库集成 1/1、全仓回归 592/592、Debug APK 和 Release Manifest；APK SHA-256 为 `99174b4e2e2ee171cad0ed145c52d25a32c58c51c24ea91b7edc934fb979a55a`，大小 189234619 bytes。`DailyGram_API_36`（Android 16 / API 36、ARM64、1080×2400、420 dpi）在既有 M3B 管理路径基础上，继续实测清数据后的首次引导、四种记录类型、完成/撤销、+1 次、+1 单位、+5 分钟、卡片进入详情、日期选择、历史记录改值、归零和删除，以及覆盖安装和强停冷启动后的数据保持。设备验收发现并修复了今天卡片缺少详情入口，以及写入已快速完成时第二击仍会累计的问题；虚拟机内部并发注入两次点击只应用一次，两个新增回归使全仓测试由 590 增至 592。

M4 已完成 G1 设计确认、G2 工程评审和 G3 计划冻结，三份执行计划为：

1. [`M4A 提醒规则与 schema v3`](superpowers/plans/2026-08-03-m4a-reminder-rules-schema-v3.md)；
2. [`M4B Android 提醒执行与恢复`](superpowers/plans/2026-08-03-m4b-android-reminder-runtime.md)；
3. [`M4C 提醒页面、诊断与设备验收`](superpowers/plans/2026-08-03-m4c-reminder-ui-device-acceptance.md)。

M4A Task 1～6 已完成。Task 1 的独立验证为 95/95；Task 2 的主流程验证为提醒/设置
85/85、habits 382/382、生产 Provider 与 M3 文件数据库集成 11/11；Task 3 的主流程验证为
领域/契约 46/46、Task 2 仓储/初始化/设置回归 73/73、时间与习惯领域 125/125。Task 4
完成 Reconciler、generation CAS、独立取消债务投影、封闭调度结果与诊断码；主流程独立
验证为 Task 4 75/75、数据库/合同/迁移/fixture 104/104、Task 2/习惯 468/468、
Task 3/时间/习惯领域 171/171，规格复审 `Spec compliant`，代码质量复审
`Assessment Ready to merge: Yes`。Task 5 的真实 v2 文件数据库闭环、固定 6 SELECT 事务快照、
500 习惯/21,000 候选以及 cold/non-empty diff 性能预算均已通过；Task 6 主流程运行完整
`tool/quality_gate.sh`，契约 21/21、迁移 15/15、集成 4/4、全仓 800/800、静态分析 0 问题、
161 个 Dart 文件格式检查 0 变化、Debug APK 和 Release Manifest 门禁通过。纯提醒领域禁用
依赖扫描 0 命中，`git diff --check` 通过。

M4B Task 0 已完成精确依赖解析、Android-only 本地 plugin、VM entry-point、真实 schema v3
headless composition root、strict signed-64 generation、fail-open App 启动和 WorkManager 唯一任务。
API 36 覆盖首次、重复、旧 payload、busy retry、任务划除、重启、取消债务，以及同一 WorkSpec
连续内部推进时第二次 CAS 后瞬态故障；同一 raw payload 能恢复下一代且最终数据库收敛。
最终全仓 831/831、静态分析 0、原生 JVM 测试与 Debug APK 通过，正常 APK 与设备安装包
SHA-256 均为 `317de236ba4be63d9c55b68d9461c27996272ed12543d87893d2e355e4880710`；
Release merged manifest 不含 `INTERNET`。规格复审通过，代码质量复审为
`Assessment Ready to merge: Yes`。未使用的 FGS 类型权限列为 Task 6 非阻断 P2；完整 Release APK
仍不是本 Task 0 的完成证据。

M4B Task 1 已完成 Kotlin 严格 contract codec、schema/minimum-reader gate、固定 due/future 投影、
封闭 suppression allowlist 与单 SQL CAS。有效文件头损坏的 open/query × verify/read/mutate 六组合
均在 API 36 实际触发非破坏性 handler 并返回 `SCHEMA_CORRUPT`；非法文件头路径保持主库和全部
sidecar 逐字节不变。最终全仓 831/831、静态分析 0、Gradle/JVM/AndroidTest/Release AAR
89/89、API 36 13/13，Debug/Release APK 与 Release AAR 隔离检查通过；规格复审
`Spec compliant`，质量复审 `Assessment Ready to merge: Yes`。

M4B Task 2 已完成严格 Dart MethodChannel adapter、生产 headless scheduler 接线、设置中的
普通/尽量准点模式映射、显式 Alarm identity、普通/精确 AlarmManager 调度、精确权限竞态降级、
幂等更新/取消、固定渠道和 runtime/app/channel/exact 四层能力查询。128 容量仍由共享
Planner/Reconciler 在平台调用前确定性截断；Android 不引入会与系统状态漂移的本地计数器。
最终格式检查 170 个文件 0 变化，静态分析 0 问题，全仓 Flutter 测试 837/837；
Gradle/JVM/API 36/Release AAR fresh 门禁 91/91 任务实际执行，API 36 原生矩阵 18/18。
Debug/Release APK 与 Release AAR 构建和测试代码隔离检查通过；Release APK 不含 `INTERNET`、
`USE_EXACT_ALARM` 或 Task 3 Receiver。Debug APK 为 189235492 bytes，SHA-256
`e3b31e56fe170617e77a58341d36b2745f1e36145e4aa3d0373b5aa698b49607`；Release APK 为
64601693 bytes，SHA-256 `2d1cb4fe534ca8e96ec51be470233393a5e9d1f80e4eca0d7f3b2c04faeaa703`。
最新 Debug APK 已覆盖安装到 API 36 AVD，并通过强停冷启动。独立规格与代码质量复审均为
GO，无 P0/P1/P2。Task 2 已以 `f0feefe` 推送至远端任务分支，C1 已关闭。

M4B Task 3 已完成固定 Receiver 机器契约事务、完整 trigger 快照核验、stale/superseded/fired/
blocked 原子 CAS、延迟合并、显式 immutable content Intent、固定通知内容和能力阻断。Receiver 在
`goAsync` 前严格解析，两个 worker 使用 `SynchronousQueue` 零等待交接；忙时合法未过期触发
立即以同一 Alarm identity 重排，避免 accepted `PendingResult` 超时。主代理独立验证为格式
170/0、静态分析 0、Flutter 840/840、API 36 native 35/35、Kotlin JVM/契约任务通过，Debug/
Release APK 与 Release AAR 构建和测试代码隔离通过。真实 AlarmManager 已进入 manifest Receiver、
提交数据库 fired 并产生 active notification。Debug APK 189235551 bytes，SHA-256
`d3d6134dd60c5345c70b6aa227638698d76ecfc3d742fab06e0d9219e4a4a5bc`；Release APK
64618125 bytes，SHA-256 `3851f25a00ea9d906e905aebda1b8bb240c4a8249deb930909befbab5eacdbed`；
Release AAR 129110 bytes，SHA-256 `d1cd5c4756e6380d1bbf360d002e101b4026317e576f485074122b08cdab1637`。
最新 Debug APK 已覆盖安装至 API 36 AVD并强停冷启动成功。规格复审 GO（P0/P1/P2=0），
质量复审 GO（P0/P1=0）；保留非阻断测试边界：若绕过 UTP 直接 ADB 运行，异步通知权限恢复需
由 host 另行验证。Task 3 已关闭；M4 用户入口、通知导航和 Xiaomi 真机验证尚未完成。

M4B Task 4 已完成五类受保护系统事件 Receiver、BOOT future alarm 恢复、显式私有 retry
Receiver、固定 unique one-off、12 小时 periodic 安全网、generation 原子推进、one-off 最终检查
与最多 8 轮的运行中收敛。BOOT 只恢复数据库中存储的 scheduled mode；exact 恢复失败的投影
原子降回 planned，再由唯一 Dart Planner/Reconciler 重建。系统事件提交 generation 后若
WorkManager 入队失败，会安排同事件私有 Alarm 重试，不留下无后继唤醒窗口。

最终全仓 Flutter 测试 859/859，静态分析 0；Kotlin/JVM 门禁与 API 36 plugin 矩阵 56/56，
App connected 报告 4/4。该 4/4 中两个 host-phase 方法在默认 phase 下直接返回，不能当成四条
真实链；有效 app 证据是前台 MainActivity 保持活动和无前台 Activity 两条 BackgroundWorker →
Dart dispatcher → generation 收敛链。冷进程另以两阶段 host 命令验证：prepare `OK (1 test)`
并记录 PID `4522`，执行非 force-stop 的 `am kill` 后 PID 为空，等待私有 Alarm 后 assert
`OK (1 test)`，数据库达到 `requested = completed = baseline + 1` 且 unique Work 全部成功。

Debug APK 189235610 bytes，SHA-256
`41920e041a4bcabc00b68ffdd81c0aa05b2bfc2bff5c8fa364e705ff5ccfbe30`；Release APK
64831305 bytes，SHA-256 `9ea92f0b77c424a1e0eae458367b8bbd14fae96418fdd8c5a49d5063fd11f539`；
Debug AAR 183969 bytes，SHA-256 `c165e081332811d4350a47d238db1e3cd6092ffccbb2df5c325060c3507e897b`；
Release AAR 175499 bytes，SHA-256 `02c535b5de0b618fa260009d29849bc9618aa3f70a534a2a705c5a49f08ae25c`。
四个正式产物均通过测试类隔离检查。数据库 authority SHA-256 为
`5b50803ef31e014077a31ecf8b8eb2ed9e59defda647b19db08af2af6d73bd08`，与 Kotlin authority
常量一致。规格复审 GO（P0/P1/P2=0），质量复审 GO（P0/P1=0）。保留两个非阻断 P2：
host-only 方法在默认 connected 报告中显示 pass 而非 skipped；生产 Receiver 保留 internal 可变
operations factory 作为测试注入点。两者均未进入正式 APK/AAR 的测试类或外部安全边界。
M4B Task 6 已完成；当前执行门为 M4C 页面、诊断与设备验收，Xiaomi 真机仍未完成。

M4B Task 6 fresh 门禁为格式 179/0、静态分析 0、契约 27/27、迁移 15/15、集成 21/21、
全仓 882/882、plugin API 36 59/59、App 默认安全门禁 7/7、显式 chain phase suite 5/5
（其中 2 条真实链）。真实 APK
矩阵覆盖通知拒绝/授权/撤销、
渠道关闭/恢复、普通/精确、精确权限撤销/恢复、通知点击冷启动、TIME_SET、TIMEZONE_CHANGED、
任务划除、覆盖安装和 reboot；最终 runtime generation 15/15，future alarm 18 条且全部 exact。
过程中修复启动只补发旧 generation、scheduled mode 漂移、系统广播 `user_handle`、前台重复数据库
实例和相邻 headless FlutterEngine 销毁窗口。最终复审又将 mode mismatch 更新收进 generation
校验后的同一事务，并把 App 真链 fixture 改为仅显式 `dailygram_host_phase=chain` 才可重置，默认
connected 在任何 Work/数据库变更前返回。Debug/Release APK SHA-256 分别为
`2492fb6b350bedd33031f18dab57bc6a39b724bd4c1981727f8936564b3a9a81`、
`9b344ce822621f149c0ebc1c98da6515652828c9970099807fb9f68fb77e518d`，测试类隔离通过。

由于提醒、小组件、纪念日、统计、备份、应用锁、Xiaomi 真机与 iOS 环境仍未完成，
安装包继续标记为“工程预览”，不能描述为可用 Beta。
