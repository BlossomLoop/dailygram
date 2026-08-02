# DailyGram 分阶段实施与验收计划

需求、页面、代码、自动化和设备验证的实时状态统一记录在
[`DELIVERY_STATUS.md`](DELIVERY_STATUS.md)。本文件定义阶段范围与验收条件；
`DELIVERY_STATUS.md` 是完成状态的唯一事实来源。

## 1. 执行约束

- 按用户已确认的里程碑计划实施应用代码；
- 每个里程碑开始前由用户确认；
- 每个环节只使用确实匹配任务的 Skill，并提前说明用途；
- 仅在用户明确要求并确认后创建 Git 分支或 commit；未经要求不 push；
- 涉及 Flutter/Xcode/依赖安装时，先按高风险操作格式请求明确确认；
- 未经真机或自动化验证的能力必须标记为未验证。
- 只有概要计划的里程碑，在开始编码前必须先建立包含任务勾选、测试命令和
  验收证据的详细计划；
- 每次交付必须同步详细计划勾选、`DELIVERY_STATUS.md`、README 和验证证据。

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

**需求与页面覆盖：** FR-REMINDER-001～008；P-015，以及 P-019 的提醒诊断部分。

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
- iOS Simulator 完成调度接口验证，但不宣称真机可靠性。

## 7. M5：Android 小组件

**需求与页面覆盖：** FR-WIDGET-001～007；Android 系统桌面入口和单习惯配置页。

### 交付

- 今日列表组件；
- 单习惯组件与配置页；
- Kotlin 数据库网关；
- 四种类型的快捷动作；
- 换日、归档、删除、schema 不兼容处理；
- Flutter/Kotlin 共享 fixture 契约测试。

### 验收

- Flutter 进程未运行时可写入记录；
- Xiaomi 启动器上可添加、缩放、移除和重新配置；
- 快速连点保持正确；
- 数据库忙和升级中不损坏数据；
- 应用打开后立即看到小组件写入结果。

## 8. M6：纪念日

**需求与页面覆盖：** FR-ANNIV-001～006，以及 FR-TODAY-004 的纪念日数据；
P-011～P-013。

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

## 13. 当前状态与剩余阻断项

| 阶段 | 当前状态 | 说明 |
|---|---|---|
| 准入工具链 | 部分完成 | Android 环境和 API 36 AVD 可用；Xcode、iOS Simulator、CocoaPods、Xiaomi 真机和 API 28 模拟器未完成 |
| M1 | 部分完成 | Android 工程骨架与门禁完成；主计划要求的 iOS smoke build 仍未验证 |
| M2A | 完成 | `c59d017`：领域模型、Drift schema v1、迁移和数据库约束 |
| M2B | 完成 | `66096a9`：Repository、事务用例、真实数据库回滚与 Android 门禁 |
| M2C | 完成 | `8669f0d`：派生规则、共享契约、迁移 fixture、338/338 全仓测试与 Android 门禁 |
| M3 | 完成 | M3A～M3C 功能、592/592 全仓测试、集成测试、Android 构建与 API 36 模拟器闭环已完成 |
| M4～M9 | 未开始 | 仅有概要范围，编码前需逐阶段建立详细执行计划 |

当前安装包是工程预览，不是可用 Beta。M2 的习惯能力已通过 M3 接入生产页面；
新增、修改、排序、暂停/恢复、归档/恢复、永久删除、今天打卡和历史记录编辑已形成用户可操作闭环。
提醒、小组件、纪念日、统计、备份和应用锁仍未形成闭环。
完整逐项状态和证据见 [`DELIVERY_STATUS.md`](DELIVERY_STATUS.md)。
