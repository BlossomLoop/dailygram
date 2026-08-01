# DailyGram

DailyGram 是一个完全离线的日常打卡与纪念日应用方案，第一阶段目标为：

- Android 9+ 真机 Beta；
- iOS 16+ Simulator 预览版；
- Android 交互式桌面小组件；
- 所有业务数据只保存在设备本地；
- 支持 Android 与 iOS 之间的手动加密备份迁移。

当前仓库已完成产品与技术方案、M1 Flutter 工程骨架，以及 M2A-M2C
领域、SQLite、习惯事务、派生规则与共享数据库契约。下一阶段为 M3
今日与习惯闭环。

## 方案文档

- [产品需求文档](docs/PRD.md)
- [页面与交互清单](docs/PAGES.md)
- [数据模型](docs/DATA_MODEL.md)
- [技术架构](docs/ARCHITECTURE.md)
- [实施与验收计划](docs/IMPLEMENTATION_PLAN.md)
- [共享数据库契约](docs/contracts/DATABASE_CONTRACT.md)
- [数据库契约 v1（JSON）](docs/contracts/database-contract-v1.json)
- [开发工具链与验证记录](docs/TOOLCHAIN.md)
- [可交互架构图](docs/diagrams/dailygram-architecture.html)
- [架构图源文件](docs/diagrams/dailygram.architecture.json)
- [架构图验证记录](docs/diagrams/VALIDATION.md)

## 当前状态

1. `/grilling` 需求访谈已完成，Beta 范围已冻结。
2. 产品与技术方案已获确认。
3. 架构图已通过 `archify` Showcase 确定性门禁并交付。
4. Flutter 3.44.8 与 Android API 36 开发环境已就绪。
5. Android 16 ARM64 模拟器已通过首次开机验证。
6. 工程骨架使用 `com.dailygram.app`，Android 最低 API 28，iOS 最低 16.0。
7. M1 已接入 Riverpod、GoRouter、中文本地化、明暗主题、统一错误模型和
   `tool/quality_gate.sh` 质量门禁。
8. M2A 已交付业务日期、习惯/排期/记录/暂停领域模型，以及包含八张表、
   WAL、有限 busy timeout、严格 CHECK/FK/索引和 v1 迁移快照的 Drift 数据库。
9. M2B 已交付 Habit、Schedule、Pause、Record 四个 Drift Repository，以及
   创建、编辑、排期、暂停/恢复、今日记录、历史补录、归档和删除事务用例。
   非幂等记录使用 operation ID 回执实现精确一次语义；删除依赖 SQLite FK
   cascade，跨表失败均由真实数据库测试验证回滚。
10. M2B 完整质量门禁已通过：63 个 Dart 文件格式无漂移、Flutter 静态分析
    0 问题、习惯模块测试 194/194、全仓测试 246/246 通过、Debug APK 构建
    成功，Release 合并 Manifest 已确认无网络权限并禁用系统云备份与设备迁移。
11. 当前 Debug APK SHA-256 为
    `6725df5d4cc97f80497f2b78357fb646936daadf94c08006853bdc1baccfe067`。
12. M2C 已交付跨时区 fixture、每日需求投影、周目标、连续性、批量历史投影、
    10 年性能回归，以及 Flutter/Kotlin 共享的数据库 v1 契约。
13. 冻结的 v1/future SQLite fixture 已覆盖全表数据保持、未来版本零写入拒绝、
    metadata 缺失、非法 singleton 与损坏版本门禁。
14. M2C 完整质量门禁已通过：77 个 Dart 文件格式无漂移、静态分析 0 问题、
    M2C 目标测试 268/268、全仓测试 338/338、fixture 字节一致性、Debug APK、
    Release 合并 Manifest 离线与备份限制均通过。
15. 完整 Xcode、iOS Simulator、Xiaomi 真机和 Release APK 验证尚未完成。
