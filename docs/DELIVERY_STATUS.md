# DailyGram 交付状态与需求追踪

> 最后更新：2026-08-14
> 当前分支：`codex/m7-calendar-statistics`；M7 Task 1～11 的最终受评审源码提交为
> `c2662a8`，API 28/36、质量门和 evidence 已闭合，尚未 push。
> M4～M6 历史基线与既有检查点保留在本文后续记录中。M7 总体 GO，下一执行门为 M8。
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
| 准入工具链 | 详细 | 部分完成 | 不适用 | 部分通过 | Android API 28/36 模拟器通过 | **部分完成** | Flutter 3.44.8、Android API 28/36 ARM64 AVD 可用；Xcode、iOS Simulator、CocoaPods 和 Xiaomi 真机未完成 |
| M1 工程骨架 | 详细 | Android 范围完成 | 仅四个占位页 | Android 门禁通过 | Android 模拟器通过 | **部分完成** | `4a0acfb`；主计划要求 iOS smoke build，但尚未验证 |
| M2A 领域/数据库 | 详细 | 完成 | 不直接提供页面 | 通过 | 不要求业务设备验收 | **完成** | `c59d017`；领域模型、Drift schema v1、迁移快照和数据库约束 |
| M2B 持久化/事务 | 详细 | 完成 | 未接入生产页面 | 通过 | 不要求业务设备验收 | **完成** | `66096a9`；Repository、事务服务及真实数据库回滚测试 |
| M2C 派生规则/契约 | 详细 | 完成 | 未接入生产页面 | 通过 | 不要求业务设备验收 | **完成** | `8669f0d`；目标测试 268/268、全仓测试 338/338、Debug APK 和 Release Manifest 门禁 |
| M3 今日与习惯闭环 | 已冻结（M3A～M3C） | 完成 | 首次引导、设置、习惯管理、今天打卡和历史记录可达 | 通过（592/592） | API 36 模拟器通过 | **完成** | M3A～M3C 已闭环；提醒优先级、纪念日入口和统计图仍按 M4/M6/M7 交付 |
| M4 本地提醒 | 已冻结（M4A～M4C） | M4A、M4B Task 0～6、M4C Task 1～3 完成 | 通知点击、提醒配置、权限、本地诊断和今天页到期优先级可达 | Task 3：Flutter 940/940、analyze 0、格式 195/195、500 习惯固定 6 SELECT、Debug/Release APK 构建 | API 36 已验证后台完整链和 Task 2 平台桥；Task 3 为共享 Dart/UI 逻辑，Xiaomi 未验证 | **进行中** | M4C 生命周期整体验收和 Xiaomi 真机仍未完成；详细状态以 M4C 计划为准 |
| M5 Android 小组件 | 已冻结 | Task 1～8 完成 | production provider/config/launch 可达；真实 Launcher 人工走查留到 M9 | API 28/36、性能、产物与证据门禁 GREEN | API 28/36 ARM64 AVD 通过；真实 Launcher/TalkBack/Xiaomi 留到 M9 | **完成** | authority `5eb758…`；Flutter 984/984、两端 plugin 179/179、App 10/10；API 28 显式 fixture 3/3 |
| M6 纪念日 | 已冻结 | Task 1～10 完成 | 列表、创建/编辑、详情、今天页入口及通知启动可达 | API 28/36、全仓 1052/1052、性能、产物与证据门禁 GREEN | API 28/36 ARM64 AVD 通过 | **完成 / GO** | authority `cbf716…`；plugin 180/180、App 13/13；独立双评审 P0/P1/P2=0 |
| M7 日历与统计 | 已冻结 | Task 1～11 完成 | P-008～P-010 可达 | Flutter 1231/1231、性能、产物与 evidence 门禁 GREEN | API 28/36 ARM64 AVD 通过 | **完成 / GO** | plugin 180/180、App 16/16；视觉/进程恢复与独立双评审 P0/P1/P2=0 |
| M8 隐私/应用锁/备份 | 概要 | 仅离线 Manifest 前置完成 | 不可达 | 部分门禁通过 | 未验证 | **未开始** | 尚无应用锁、通知隐私、加密导入导出和诊断页面 |
| M9 Beta 硬化 | 概要 | 未开始 | 不可达 | 未运行 | 未验证 | **未开始** | Release APK、Xiaomi 14 天、iOS Simulator 和升级演练均未完成 |

当前可交付结论：仓库完成了 Android 工程骨架、M2 数据/规则基础，以及 M3A～M3C 的数据库升级、生产组合根、本地设置、首次引导、习惯管理、今天打卡和历史记录闭环。用户可创建四种习惯，执行今天主动作，从卡片进入详情并编辑、归零或删除记录，也可完成排序、暂停、恢复、归档和永久删除。M4A 已完成 schema v3、提醒配置、Planner/Reconciler、可重建投影和真实数据库/性能门禁；M4B Task 0～6 已完成 Android 后台提醒完整链；M4C Task 1～3 已交付习惯提醒配置、提醒与权限页面、本地诊断、固定 10 秒测试通知和今天页提醒到期优先级。M5 Task 1～8 已完成 Android 小组件功能代码及 API 28/36 自动化证据门；真实 Launcher/TalkBack 与 Xiaomi 真机矩阵按计划留到 M9。M6 Task 1～10 已交付纪念日 schema v4、领域/持久化、页面、今天投影、提醒与严格启动链。M7 Task 1～11 已交付 schema v5、生命周期统计、月历、统计总览和单习惯趋势，并通过 API 28/36、性能、视觉、进程恢复、产物与 evidence 门禁。备份和应用锁仍属于 M8～M9，当前安装包仍不是可用 Beta。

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
| FR-TODAY-001 | M3 + M4 | 完成 | 今天页批量展示应处理习惯；未完成且普通提醒已到者优先，再按用户排序，已完成者最后 |
| FR-TODAY-002 | M3 | 完成 | 卡片展示当前值、目标值、完成状态和进度，并通过 API 36 模拟器验证 |
| FR-TODAY-003 | M3 | 完成 | 完成型支持完成/撤销，其他类型支持快捷增加，卡片可进入详情；四类动作均已设备验证 |
| FR-TODAY-004 | M3 + M6 | 完成 | 今天页独立加载最近纪念日，按 occurrence 排序且纪念日读取失败不阻断习惯列表 |
| FR-TODAY-005 | M3 | 完成 | 固定星期和 weekly quota 均展示本周完成天数与目标天数，批量投影有自动化覆盖 |
| FR-TODAY-006 | M3 + M6 | 完成 | 无今日习惯/纪念日时分别提供对应创建入口，两个数据域独立失败与恢复 |
| FR-HABIT-001 | M3 | 完成 | 四种习惯的创建、编辑、同状态排序和管理入口均已实现，并通过 API 36 模拟器主流程 |
| FR-HABIT-002 | M3 + M4 | 部分完成 | 名称、记录类型、目标、单位、周期和颜色表单已完成；提醒配置仍在 M4 |
| FR-HABIT-003 | M3 + M4 | 部分完成 | 暂停、恢复和状态展示已完成；提醒取消/恢复协调仍在 M4 |
| FR-HABIT-004 | M3 + M7 | 完成 | 归档、恢复、归档分组与生命周期历史统计均已闭环 |
| FR-HABIT-005 | M3 + M4 | 部分完成 | 永久删除二次确认和 SQLite 级联已完成；提醒清理仍在 M4 |
| FR-HABIT-006 | M3 | 完成 | 周期版本编辑与实际生效日提示已实现，并覆盖固定星期和 weekly quota |
| FR-RECORD-001 | M3 | 完成 | 每日聚合唯一约束、幂等 UUID 写入、今天与历史入口均已实现并由真实文件数据库验证 |
| FR-RECORD-002 | M3 | 完成 | 详情页可选择任意非未来有效日期，支持创建、修改、归零和删除记录 |
| FR-RECORD-003 | M3 | 完成 | 页面仅显示业务日期和值，不标记“补录”；内部时间戳保留在数据层 |
| FR-RECORD-004 | M3 + M7 | 完成 | committed write 精确失效 calendar/period/trend/lifetime；失败和 rollback 零失效 |
| FR-RECORD-005 | M3 | 完成 | 页面与事务均拒绝负数，支持保存 0 和删除；边界与错误恢复有自动化覆盖 |

### 3.2 提醒与 Android 小组件

| 需求 | 目标里程碑 | 当前状态 | 当前证据或缺口 |
|---|---|---|---|
| FR-REMINDER-001 | M4A/M4C | 完成 | schema、领域不变量、仓储、Planner 与创建/编辑/详情页面已支持 1～3 个普通提醒 |
| FR-REMINDER-002 | M4A/M4C | 完成 | 0～3 次追提醒、跨业务日规则与页面配置已闭环 |
| FR-REMINDER-003 | M4A/M4C | 完成 | 默认 2 次、全局默认仅种子新习惯及编辑不覆盖现有配置均已闭环 |
| FR-REMINDER-004 | M4A/M4B | 部分完成 | eligibility、trigger、Reconciler、Android 调度/通知与用户配置入口已完成；Task 4 生命周期整体验收仍待完成 |
| FR-REMINDER-005 | M4A/M4B | 部分完成 | 周期/暂停规则、generation、平台调度、恢复、安全网、一次性导航、配置页面和今天页优先级已完成；Task 4 整体验收仍待完成 |
| FR-REMINDER-006 | M4B | 完成 | 无前台进程 headless、真实 Alarm→Receiver→通知、系统恢复、死进程 WorkManager 收敛、冷/热通知导航及 API 36 系统外路径矩阵均已验证 |
| FR-REMINDER-007 | M4B/M4C | 部分完成 | 页面已区分权限/渠道/精确能力和保存状态并提供修复入口；resumed 后自动重查与协调由 Task 4 完成 |
| FR-REMINDER-008 | M4B/M4C | 未开始 | Xiaomi 只诊断不绕过的边界已确认；真机尚未连接和验证 |
| FR-WIDGET-001 | M5 | 完成 | Today/Single production provider、三尺寸、配置与重新配置完成；API 28/36 closed matrix 通过 |
| FR-WIDGET-002 | M5 | 完成 | boolean toggle 与 count increment 的严格 identity、receipt、防重和两端真实 SQLite 证据齐全 |
| FR-WIDGET-003 | M5 | 完成 | number/duration 按 `widget_step_milli` 增加并覆盖达标/overflow |
| FR-WIDGET-004 | M5 | 完成 | Flutter 未运行时 Kotlin 经冻结 authority 读写同一 schema v3 bundled SQLite；API 28/36 通过 |
| FR-WIDGET-005 | M5 | 完成 | 写事务整体回滚，提交后 refresh/enqueue 有界恢复，P-019 展示封闭健康码 |
| FR-WIDGET-006 | M5 | 完成 | app durable write、system events、resize/reconfigure、换日 Alarm 和 live ID 对账接入并通过自动化 |
| FR-WIDGET-007 | M5 | 完成 | 首版按冻结范围只提供 toggle/预设步长，不含任意值输入、实时计时或跨端 widget |

### 3.3 纪念日与统计

| 需求 | 目标里程碑 | 当前状态 | 当前证据或缺口 |
|---|---|---|---|
| FR-ANNIV-001 | M6 | 完成 | 创建、编辑、稳定排序、归档、恢复和永久删除均通过真实数据库与页面测试 |
| FR-ANNIV-002 | M6 | 完成 | 公历与农历输入、1900～2100 支持边界、实际闰月存在性及月长在写前校验 |
| FR-ANNIV-003 | M6 | 完成 | 单次必须有年份，年度重复支持无年份；跨年与缺失闰月规则有固定 fixture |
| FR-ANNIV-004 | M6 + M4 | 完成 | 每纪念日最多 5 条启用提醒，复用同一 Planner/Reconciler/Android 调度链和稳定 owner identity |
| FR-ANNIV-005 | M6 | 完成 | 列表/详情展示上次、下次、已经过/还有自然日并提供编辑入口 |
| FR-ANNIV-006 | M6 | 完成 | 固定 `lunar 1.7.8` 窄适配器及平台无关 fixture 覆盖公历闰年、农历闰月/月末和越界失败 |
| FR-STATS-001 | M7 | 完成 | P-008 42 格月历展示五态、选中日明细、实际/有效目标与 quota 周进度 |
| FR-STATS-002 | M7 | 完成 | P-009/P-010 展示完成率、lifetime、weekday 日连续与 quota 周连续 |
| FR-STATS-003 | M7 | 完成 | 周/月 period key、active overview、单习惯摘要和 natural-month/quota-owner 口径闭合 |
| FR-STATS-004 | M7 | 完成 | boolean/count/number/duration 趋势图具备精确数值、图形区分和逐点文本语义 |
| FR-STATS-005 | M7 | 完成 | 开始日前、暂停、归档与无目标日不计统计，异常历史记录保留但不贡献进度 |
| FR-STATS-006 | M7 | 完成 | schedule version、mixed week、历史改值和 committed-write 精确失效闭环 |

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
| P-005 习惯详情 | M3 + M7 | 完成 | 基础详情、历史入口、编辑、状态管理及单习惯趋势入口均可达 |
| P-006 历史记录编辑 | M3 | 完成 | 日期选择、原值展示、保存、归零和删除均已实现；API 36 已实测从 1 改为 2 |
| P-007 全部习惯 | M3 | 完成 | 进行中/暂停/归档分组、同组排序、恢复和永久删除均可达 |
| P-008 日历 | M7 | 完成 | 第二主导航可达，42 格月历、选中日明细、补录入口和安全重试闭环 |
| P-009 统计总览 | M7 | 完成 | 第三主导航可达，周/月聚合与 active habit 摘要懒构建 |
| P-010 单习惯趋势 | M7 | 完成 | `/statistics/:habitId?period=week|month` 可达，lifetime 与四类型趋势闭环 |
| P-011 纪念日列表 | M6 | 完成 | 今天页入口可达，active/archived 分组、排序、恢复和删除闭环 |
| P-012 创建/编辑纪念日 | M6 | 完成 | 公历/农历、单次/年度、闰月、颜色与最多 5 条提醒均可编辑并安全校验 |
| P-013 纪念日详情 | M6 | 完成 | occurrence/自然日差/提醒摘要可见，严格通知目标可冷/热进入，失效目标回今天页 |
| P-014 设置首页 | M3 + M8 | 部分完成 | 外观与换日入口已实现并通过 API 36 模拟器走查；提醒、隐私、备份等后续里程碑入口暂不显示 |
| P-015 提醒与权限 | M4C | 完成 | 提醒配置、权限/渠道/精确模式、系统设置入口和固定 10 秒测试通知均已接入路由并通过 API 36 验证 |
| P-016 隐私设置 | M8 | 未开始 | 无路由和页面 |
| P-017 备份与恢复 | M8 | 未开始 | 无路由和页面 |
| P-018 外观与语言 | M3 | 完成 | 跟随系统、浅色、深色可切换并由本地 SQLite 持久化；深色主题强停冷启动保持已在 API 36 模拟器验证，当前语言为简体中文 |
| P-019 本地诊断 | M4C + M5 + M8 | 部分完成 | M4 提醒诊断与 M5 widget configured/live/stale/最后封闭结果和本地时间已接入；M8 数据库健康/脱敏导出待后续阶段 |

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
M4B Task 6 已完成；该条历史记录的后继门为 M4C 页面、诊断与设备验收，Xiaomi 真机仍未完成。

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

### M5 Android 小组件当前证据

M5 Task 1～8 完成，当前数据库 authority SHA-256 为
`5eb758066fdb32f366069dc3a1ff06b6fa6e791838dcb850d289530518fce6f1`。API 36 子门记录：

- Flutter 全仓 984/984、静态分析 0、格式 217/0；
- API 36 plugin full instrumentation 179/179，App 默认 full instrumentation 10/10；
- 0/1/50/51/500 habits × 1/10/50 widget instances 性能矩阵，非空 snapshot 固定 8 条 SQL；
- 1,000 次 Alarm identity 数量为 1，清理后为 0；
- day/night/font 2x/narrow 四组 test-only `AppWidgetHostView` 视觉证据；
- HOME → `am kill` → Recents 同 task/new PID 恢复且 launch target 不二次消费；
- Debug APK `244add5044a98f21d19227924a1d8fb32d14acdbf1941806d52175253bef00a4`；
  Release APK `2870134cc6204e302466148f626632b3a6545555c77ded1d4ac3aed748924750`；
  Debug AAR `8d4de949048e89b71451d87db8cad1c36a41c122b7aedc3db189d35b05565de0`；
  Release AAR `b853446a5c80d9c60edc18547f96d86b288e07a80b88cd24f88012600ba852a1`。

完整原始事实见 [`m5-api36-widget-matrix.md`](evidence/m5-api36-widget-matrix.md)。API 28
plugin 179/179、App 默认 10/10、显式 fixture 3/3，见
[`m5-api28-widget-matrix.md`](evidence/m5-api28-widget-matrix.md)。真实 Launcher picker/resize/
remove、实际 TalkBack 焦点遍历和 Xiaomi 启动器/后台/省电矩阵按冻结范围保持 **M9 PENDING**。
M5 当前结论是 **Task 1～8 完成、API 28/36 子门 GREEN、总体 GO**。

### M6 纪念日当前证据

M6 Task 1～9 已完成，数据库 schema/authority 升至 v4，authority SHA-256 为
`cbf716335a5e3aa9793919f91fd219f05f44a04df672303fc9d404e49e2ce0df`。设备证据采集于
`8e27d59`，原始包随 `cedff0d` 入库：

- API 28：plugin 180/180、App 默认 13/13、显式 schema v4 fixture 1/1、strict cold/hot
  周年纪念日启动 GREEN；
- API 36：plugin 180/180、App 默认 13/13、显式 fixture 1/1、strict cold/hot、
  HOME → `am kill` → Recents 新 PID 不重放旧目标、BOOT/timezone/通知、2x/240dp/深色/
  semantics 5/5 GREEN；
- 500 anniversaries × 5 reminders 的快照固定 8 SELECT/1 transaction，P95 采用冻结基线
  与 3-run/quorum 规则验证；
- Task 10 自审与双评审修复农历写前校验、年度起始年、日历/重复切换、旧 v4 颜色兼容与
  240dp/2x 语义边界；前台读取和后台提醒规划均兼容旧自由颜色；
- 修复后的 fresh 最终门禁：格式 250/0、Flutter 1052/1052、双 analyze 0、Debug/Release
  APK+AAR、JVM contract/identity、Manifest/权限/测试内容隔离全部 GREEN。最终 APK SHA-256：
  Debug `9ff92cbce680fc2879139b55c45e5f323087579c236d9f253678d9cdfa8b40d7`，Release
  `26d4a495ac45cda994a5c3eb0856aab42ce22d2b55933bfa40c7178af3181303`；AAR 与 Task 9
  相同，Debug `18c1cceb964f5458b40e3f51b3ce21c34bbcb3f70e873f54cc0ff61333a4d63f`，Release
  `a0a1796b1bc929bff8e8aefd49d0a605f57647d3ff2db82bc62dd7a479fcb807`。

完整设备事实见 [`m6-api28-anniversary-matrix.md`](evidence/m6-api28-anniversary-matrix.md) 与
[`m6-api36-anniversary-matrix.md`](evidence/m6-api36-anniversary-matrix.md)。真实 iOS、Xiaomi、
Launcher/TalkBack 按冻结设计留在 M9，不是 M6 完成门。最终独立规格与质量双评审均为
P0/P1/P2=0、GO；带 API 28/36 evidence 目录的完整质量门 exit 0。因此 M6 状态是
**Task 1～10 完成、总体验收 GO**；M7 已在后续完成并单独记录如下。

### M7 日历与统计最终证据

M7 Task 1～11 已完成。最终 build id
[`20260814T095601Z-m7-v1`](evidence/m7/20260814T095601Z-m7-v1/metadata.json) 绑定来源提交
`c2662a805615dac1593c9679240b0818e35bf0df`：API 28/36 plugin 180/180、App 16/16、显式
schema v5 fixture 1/1；API 36 day/night、2x、240dp、4→3 点失效和 HOME→kill→Recents
新 PID/同 task/月周期/单 Back 均 GREEN。最终 Flutter 1231/1231、analyze 0，JVM/契约、
Debug/Release APK+AAR、冻结 inventory/hash、正向 checker 与 fail-closed 负向套件均 GREEN。
独立规格与架构复核最终 P0/P1/P2=0、GO。

由于备份、应用锁、Xiaomi 真机与 iOS 环境仍未完成，
安装包继续标记为“工程预览”，不能描述为可用 Beta。
