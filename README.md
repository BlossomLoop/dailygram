# DailyGram

DailyGram 是一个完全离线的日常打卡与纪念日应用方案，第一阶段目标为：

- Android 9+ 真机 Beta；
- iOS 16+ Simulator 预览版；
- Android 交互式桌面小组件；
- 所有业务数据只保存在设备本地；
- 支持 Android 与 iOS 之间的手动加密备份迁移。

当前仓库已完成 Android 工程骨架、M2A～M2C 数据/规则基础，以及 M3A～M3B 的生产组合根、
本地设置、首次引导和习惯管理闭环。Android 安装包已可创建四种习惯，支持固定星期与每周目标，
并可编辑、排序、暂停、恢复、归档和永久删除。M1 因 iOS smoke build 未验证仍为部分完成；
M3C 的今天打卡与历史记录仍待实现，日历和统计仍为占位页。当前仍是工程预览，不是可用 Beta。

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
| 工具链 | 部分完成 | Flutter 3.44.8、Android API 36 和 ARM64 AVD 可用；完整 iOS 环境、Xiaomi 真机和 API 28 AVD 未完成 |
| M1 | 部分完成 | Riverpod、GoRouter、中文资源、主题和 Android 质量门禁已接入；iOS smoke build 未验证 |
| M2A | 完成 | 业务日、习惯领域、Drift schema v1、数据库约束和迁移快照 |
| M2B | 完成 | Repository、事务服务、精确一次记录语义和真实数据库回滚测试 |
| M2C | 完成 | 派生规则、历史投影、共享数据库契约、迁移 fixture 和 10 年性能回归 |
| M3 | 部分完成 | M3A、M3B 功能与 Android 模拟器验收已完成；M3C 今天打卡和历史记录尚未实现 |
| M4～M9 | 未开始 | 提醒、小组件、纪念日、统计、备份、应用锁和 Beta 硬化均未形成用户闭环 |

最近一次 M3B 完整门禁记录：契约 10/10、迁移 11/11、全仓测试 531/531、
静态分析 0 问题、Debug APK 与 Release Manifest 门禁通过；APK SHA-256 为
`f705cbc712c2a7533a536ad8964541186847561a35be735c6f9dc2d9337bba13`。API 36 ARM64
模拟器 `DailyGram_API_36` 已验证首次引导、四种习惯、编辑、排序、暂停/恢复、归档/恢复、
取消/确认删除、删除后的返回栈，以及强停冷启动后的本地数据与排序保持。完整证据、61 条 FR、19 个页面和状态刷新规则见
[`docs/DELIVERY_STATUS.md`](docs/DELIVERY_STATUS.md)。
