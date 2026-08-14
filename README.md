# DailyGram

DailyGram 是一个完全离线的日常打卡与纪念日应用方案，第一阶段目标为：

- Android 9+ 真机 Beta；
- iOS 16+ Simulator 预览版；
- Android 交互式桌面小组件；
- 所有业务数据只保存在设备本地；
- 支持 Android 与 iOS 之间的手动加密备份迁移。

当前仓库已完成 Android 工程骨架、M2A～M2C 数据/规则基础，以及 M3A～M3C 的生产组合根、
本地设置、首次引导、习惯管理、今天打卡和历史记录闭环，以及 M4A 提醒规则、M4B Task 0～6
后台运行与 M4C Task 1～3 的提醒配置、权限、本地诊断和今天页提醒优先级。M5 Android 小组件
Task 1～8 已完成，并通过 API 28/36 自动化、性能、视觉宿主和正式产物门禁。M6 纪念日
Task 1～9 已完成，公历/农历、单次/年度重复、列表/详情/今天页、提醒与严格启动链均已通过
API 28/36 自动化验收；Task 10 的需求审计、边界修复、最终门禁及独立规格/质量双评审均已完成。
M7 日历与统计 Task 1～11 已完成，P-008～P-010、生命周期统计、固定查询、精确失效、可访问
趋势图以及 API 28/36 证据门均已闭环。
Android 安装包已可创建四种习惯，
支持固定星期与每周目标，并可编辑、排序、暂停、恢复、归档、永久删除、打卡、撤销和历史改值。
M1 因 iOS smoke build 未验证仍为部分完成；真实 Launcher、TalkBack 和 Xiaomi 真机验证按计划
保留到最终设备/M9 阶段。备份和应用锁仍由 M8～M9 交付。当前仍是工程预览，
不是可用 Beta。

## 方案文档

- [产品需求文档](docs/PRD.md)
- [页面与交互清单](docs/PAGES.md)
- [数据模型](docs/DATA_MODEL.md)
- [技术架构](docs/ARCHITECTURE.md)
- [实施与验收计划](docs/IMPLEMENTATION_PLAN.md)
- [交付状态与需求追踪](docs/DELIVERY_STATUS.md)
- [共享数据库契约](docs/contracts/DATABASE_CONTRACT.md)
- [数据库契约 v1（JSON）](docs/contracts/database-contract-v1.json)
- [开发工具链与验证记录](docs/TOOLCHAIN.md)
- [可交互架构图](docs/diagrams/dailygram-architecture.html)
- [架构图源文件](docs/diagrams/dailygram.architecture.json)
- [架构图验证记录](docs/diagrams/VALIDATION.md)

## 当前状态

| 阶段 | 状态 | 当前事实 |
|---|---|---|
| 产品与架构 | 已确认 | Android 优先的 Beta 范围、页面、数据模型和架构已建立 |
| 工具链 | 部分完成 | Flutter 3.44.8、Android API 28/36 ARM64 AVD 可用；完整 iOS 环境和 Xiaomi 真机未完成 |
| M1 | 部分完成 | Riverpod、GoRouter、中文资源、主题和 Android 质量门禁已接入；iOS smoke build 未验证 |
| M2A | 完成 | 业务日、习惯领域、Drift schema v1、数据库约束和迁移快照 |
| M2B | 完成 | Repository、事务服务、精确一次记录语义和真实数据库回滚测试 |
| M2C | 完成 | 派生规则、历史投影、共享数据库契约、迁移 fixture 和 10 年性能回归 |
| M3 | 完成 | M3A～M3C 功能、完整门禁和 Android API 36 模拟器用户闭环均已完成 |
| M4 | 进行中 | M4A、M4B Task 0～6、M4C Task 1～3 的既有证据已记录；生命周期整体验收与 Xiaomi 真机仍待完成 |
| M5 | 完成 | Task 1～8 完成；API 28/36 自动化、性能、产物与证据门禁通过；真实 Launcher/TalkBack 与 Xiaomi 真机按计划留到 M9 |
| M6 | 完成 | Task 1～10、API 28/36 设备子门、最终 evidence 门禁及独立规格/质量双评审均为 GREEN |
| M7 | 完成 | Task 1～11、P-008～P-010、API 28/36、性能/视觉/进程恢复、产物与证据门禁均为 GREEN |
| M8～M9 | 未开始 | 备份/应用锁与 Beta 硬化尚未形成用户闭环 |

最近一次 M3 完整门禁记录：契约 10/10、迁移 11/11、集成测试 1/1、全仓测试 592/592、
静态分析 0 问题、Debug APK 与 Release Manifest 门禁通过；APK SHA-256 为
`99174b4e2e2ee171cad0ed145c52d25a32c58c51c24ea91b7edc934fb979a55a`。API 36 ARM64
模拟器 `DailyGram_API_36` 已验证首次引导、四种习惯及今天主动作、历史改值、卡片详情入口、
编辑与状态管理，以及覆盖安装和强停冷启动后的本地数据保持。完整证据、61 条 FR、19 个页面和状态刷新规则见
[`docs/DELIVERY_STATUS.md`](docs/DELIVERY_STATUS.md)。

最近一次 M4B Task 4 门禁记录：五类受保护系统事件、BOOT 闹钟恢复、私有重试 Receiver、
唯一 WorkManager、12 小时安全网、generation 最终检查与有界收敛已实现；全仓测试 859/859、
静态分析 0，API 36 plugin 矩阵 56/56。App connected 报告 4/4，其中两条 host-phase 用例在
默认 phase 下直接返回；真实证据是两条前台/后台 engine 链，以及独立的 prepare → `am kill`
确认 PID 为空 → Alarm 拉起 → assert 两阶段冷进程链。Debug/Release APK 与 AAR 构建和测试类
隔离检查通过，数据库 authority SHA-256 为
`5b50803ef31e014077a31ecf8b8eb2ed9e59defda647b19db08af2af6d73bd08`，独立规格与代码质量复审
均为 GO。Task 5 另以 API 36 严格冷启动、HOME、`am kill`、真实最近任务恢复链验证通知目标只消费一次，
规格复审 P0/P1/P2 为 0/0/0，质量复审为 GO（保留 2 个非阻断 P2）。

M4B Task 6 已完成总门禁与 API 36 系统矩阵：格式 179/0、静态分析 0、契约 27/27、迁移
15/15、集成 21/21、全仓 882/882、plugin API 36 59/59、App 默认安全门禁 7/7、显式 chain
phase suite 5/5（其中 2 条真实链）。真实 APK 已覆盖
通知拒绝/授权/撤销、渠道关闭/恢复、普通/精确切换、精确权限撤销/恢复、通知冷启动点击、
TIME_SET、TIMEZONE_CHANGED、任务划除、覆盖安装与重启；最终 runtime generation 为 15/15，
18 条 future alarm 均恢复为 exact。Debug/Release APK SHA-256 分别为
`2492fb6b350bedd33031f18dab57bc6a39b724bd4c1981727f8936564b3a9a81` 和
`9b344ce822621f149c0ebc1c98da6515652828c9970099807fb9f68fb77e518d`。该证据不代表 M4C
提醒页面或 Xiaomi 真机完成。

M4C Task 1～2 已完成习惯创建/编辑/详情中的提醒配置，以及提醒权限、渠道、精确模式、本地诊断
和固定 10 秒测试通知页面。Task 2 最新证据为设置/诊断 focused 16/16、Flutter 全仓 932/932、
静态分析 0、native JVM 门禁与 API 36 instrumentation 8/8；Debug/Release APK 和插件 AAR 均
构建通过且测试类隔离检查为 0。独立复审为 GO（P0/P1=0），保留一个 TalkBack Semantics 树
未被自动化直接断言的非阻断 P2。

M4C Task 3 已完成今天页提醒到期优先级：未完成且普通提醒时间已到的习惯优先，其次保持
`sortOrder/id`，已完成习惯仍排最后；判断复用 eligibility、业务日、时区和日切规则，不读取通知
权限、精确模式或送达状态。最新证据为 Flutter 全仓 940/940、静态分析 0、格式 195/195、
500 习惯固定 6 次查询，以及 Debug/Release APK 构建通过。当前进入 Task 4；上述证据不代表
M4C、M4 或 Xiaomi 真机完成。

M5 当前 authority SHA-256 为
`5eb758066fdb32f366069dc3a1ff06b6fa6e791838dcb850d289530518fce6f1`。API 36 证据为
Flutter 984/984、API 28/36 插件 instrumentation 179/179、App 默认 instrumentation 10/10，并包含
0/1/50/51/500 habits、1/10/50 widget instances、1,000 次 Alarm 身份上界、四组视觉宿主、
冷进程/最近任务恢复以及 Debug/Release APK+AAR 隔离门禁。完整事实与未关闭边界见
[`docs/evidence/m5-api36-widget-matrix.md`](docs/evidence/m5-api36-widget-matrix.md) 和
[`docs/evidence/m5-api28-widget-matrix.md`](docs/evidence/m5-api28-widget-matrix.md)。

M6 当前数据库 authority SHA-256 为
`cbf716335a5e3aa9793919f91fd219f05f44a04df672303fc9d404e49e2ce0df`。API 28 与 API 36
均通过 plugin 180/180、App 默认 13/13；API 36 另覆盖 strict cold/hot、进程死亡/Recents、
BOOT/timezone、2x/240dp/深色/semantics。Task 10 修复后的 fresh 质量门为 Flutter 1052/1052、
analyze 0、Debug/Release APK+AAR 与产物隔离 GREEN。设备原始事实见
[`docs/evidence/m6-api28-anniversary-matrix.md`](docs/evidence/m6-api28-anniversary-matrix.md) 和
[`docs/evidence/m6-api36-anniversary-matrix.md`](docs/evidence/m6-api36-anniversary-matrix.md)。
独立规格与质量复核均为 P0/P1/P2=0、GO；M6 总体完成，并已由后续 M7 继承。

M7 最终证据 build id 为 [`20260814T095601Z-m7-v1`](docs/evidence/m7/20260814T095601Z-m7-v1/metadata.json)，
来源提交 `c2662a805615dac1593c9679240b0818e35bf0df`。API 28/36 均通过 plugin 180/180、
App 默认 16/16 与显式 schema v5 fixture 1/1；API 36 另覆盖 day/night、2x 字体、240dp、
历史编辑 4→3 点即时失效，以及 HOME→kill→Recents 新 PID、同 task、月周期恢复和单次 Back。
最终质量门为 Flutter 1231/1231、analyze 0、JVM/数据库契约及 Debug/Release APK+AAR GREEN。
Debug/Release APK SHA-256 分别为 `04349519f98ef532c86709dcbca58258b4a726089e9683fce22ca6d009e1a1be`
和 `eb2587b2315bb18d3ec4b6b4ec7b4b936f937ca94c4747990ea5bf48ba48477d`；完整闭合清单与
逐文件哈希见同一 evidence 目录。M7 独立规格/架构复核最终均为 P0/P1/P2=0、GO。
