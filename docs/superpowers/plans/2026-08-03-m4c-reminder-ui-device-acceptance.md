# DailyGram M4C 提醒页面、诊断与设备验收实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans` or
> `superpowers:subagent-driven-development`, `superpowers:test-driven-development` for behavior, and
> `gstack-design-review`/`ux-audit` only after an operable APK exists.

**Goal:** 让提醒配置、权限、渠道、精确模式、诊断、今天页优先级和通知导航全部用户可达，
并以 API 36 与 Xiaomi 真机证据关闭 M4。

**Architecture:** Flutter 页面只编辑领域 draft 并读取共享状态；保存事务先持久化习惯与提醒
配置，成功后才请求 Android 权限和 enqueue 协调。页面区分“配置已保存”“系统已注册”“能力
受限”，今天页复用 `ReminderEligibilityEvaluator`，不根据通知是否送达排序。

**Tech Stack:** Flutter、Riverpod、GoRouter、Drift、Material 3、flutter_test、Android ADB、
M4B 本地 plugin。

**计划状态：** G3 已冻结；M4B Task 0～6 已完成并通过独立复审；M4C Task 1～3 已完成，
当前执行 Task 4。

**前置：** M4A 完成；M4B Task 0 与全部 Android 执行/恢复路径、API 36 外路径矩阵和正式
产物门禁已通过，页面实现前置已满足。Xiaomi 真机仍是 Task 5/M4 关闭门，不前置阻塞 Task 1。

**范围：** FR-REMINDER-001～008、FR-TODAY-001 提醒优先级、FR-HABIT-002/003/005 提醒部分；
P-003/004/005/014/015/019 提醒部分。M8 通知隐私 UI、M5 小组件、M6 纪念日不在本计划。

---

## 1. 目标文件结构

| 文件 | 职责 |
|---|---|
| `lib/features/reminders/application/reminder_form_draft.dart` | 表单提醒配置、确认和校验 |
| `lib/features/reminders/application/reminder_settings_controller.dart` | 权限/精确模式/测试通知动作 |
| `lib/features/reminders/application/reminder_diagnostics_controller.dart` | 脱敏运行状态和修复入口 |
| `lib/features/reminders/presentation/widgets/reminder_form_section.dart` | 习惯表单提醒区 |
| `lib/features/reminders/presentation/reminder_settings_page.dart` | P-015 提醒与权限 |
| `lib/features/reminders/presentation/reminder_diagnostics_page.dart` | P-019 提醒诊断部分 |
| `lib/app/providers/reminder_providers.dart` | 独立提醒组合根与状态 Provider |

## 2. 硬依赖链

```text
Task 1 表单/事务
   -> Task 2 权限与诊断页面
      -> Task 3 今天页 due priority
         -> Task 4 完整 UI/导航回归
            -> Task 5 API 36 + Xiaomi
               -> Task 6 M4 关闭与状态刷新
```

## 3. 实施任务

### Task 1：在习惯创建、编辑和详情中交付提醒配置

**状态：已完成（2026-08-10）。**

**Files:**
- Create: `lib/features/reminders/application/reminder_form_draft.dart`
- Create: `lib/features/reminders/presentation/widgets/reminder_form_section.dart`
- Modify: `lib/features/habits/application/habit_form_draft.dart`
- Modify: `lib/features/habits/application/habit_commands.dart`
- Modify: `lib/features/habits/application/habit_transaction_service.dart`
- Modify: `lib/features/habits/application/habit_management_controller.dart`
- Modify: `lib/features/habits/presentation/habit_form_page.dart`
- Modify: `lib/features/habits/presentation/habit_detail_page.dart`
- Create: `lib/app/providers/reminder_providers.dart`
- Modify: `lib/l10n/app_zh.arb`
- Create: `test/features/reminders/application/reminder_form_draft_test.dart`
- Create: `test/features/reminders/presentation/reminder_form_section_test.dart`
- Modify: `test/features/habits/application/habit_transaction_service_test.dart`
- Modify: `test/features/habits/presentation/habit_form_page_test.dart`
- Modify: `test/features/habits/presentation/habit_detail_page_test.dart`

- [x] **Step 1：写表单与事务 RED 测试**

覆盖默认关闭；开启立即弹首个时间且初始 20:00；取消 picker 后仍关闭；确认后才进入 draft；
最多三个、排序、重复；删除最后一个普通时间时，draft 自动关闭提醒并同时关闭追提醒，页面立即
给出“已关闭提醒”的可访问提示，不再弹第二次确认；编辑不被全局默认回写；权限受限仍保存；
习惯+schedule+reminder 任一 SQL 失败全事务回滚。

- [x] **Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/application/reminder_form_draft_test.dart \
  test/features/reminders/presentation/reminder_form_section_test.dart \
  test/features/habits/application/habit_transaction_service_test.dart \
  test/features/habits/presentation/habit_form_page_test.dart
```

- [x] **Step 3：实现 draft 与原子保存**

新增/编辑 request 携带已校验 reminder draft；事务服务在同一 AppDatabase transaction 内保存
habit、schedule、config/times。保存完成后 controller 返回 `shouldRequestNotificationPermission`
和 generation；权限请求不在数据库事务中，不因拒绝回滚配置。

- [x] **Step 4：实现可访问表单区**

时间使用升序 chips/list tiles，明确“从最后一次普通提醒后开始”；三项后禁用添加并显示原因；
错误聚焦具体控件。覆盖 2.0 字体、窄屏、深色、键盘和语义标签。

- [x] **Step 5：实现详情摘要并运行 GREEN**

详情显示“08:00、18:00 · 追提醒 2 次，每 30 分钟”或“提醒未开启”，并提供编辑入口。运行
Step 2 命令和完整 `test/features/habits/`。

### Task 2：实现提醒与权限页、诊断页和测试提醒

**状态：已完成（2026-08-10）。**

**Files:**
- Create: `lib/features/reminders/application/reminder_settings_controller.dart`
- Create: `lib/features/reminders/application/reminder_diagnostics_controller.dart`
- Create: `lib/features/reminders/domain/reminder_diagnostics.dart`
- Create: `lib/features/reminders/presentation/reminder_settings_page.dart`
- Create: `lib/features/reminders/presentation/reminder_diagnostics_page.dart`
- Modify: `lib/features/settings/presentation/settings_page.dart`
- Modify: `lib/app/routing/app_router.dart`
- Modify: `lib/app/providers/reminder_providers.dart`
- Modify: `lib/l10n/app_zh.arb`
- Create: `test/features/reminders/application/reminder_settings_controller_test.dart`
- Create: `test/features/reminders/presentation/reminder_settings_page_test.dart`
- Create: `test/features/reminders/presentation/reminder_diagnostics_page_test.dart`
- Modify: `test/app/app_shell_test.dart`

- [x] **Step 1：写页面状态 RED 测试**

覆盖权限允许/拒绝/永久拒绝、app overall 关闭、channel 关闭、exact 可用/降级、capacity waiting、
最近 generation/恢复事件/错误码、无诊断数据、读取失败/重试、Xiaomi 说明、系统设置入口。

- [x] **Step 2：写测试提醒语义**

用户点击后显示“10 秒后”；使用正式渠道与独立 ID；权限/渠道阻断时不假装已发送并给修复入口；
重复点击只保留一个 canary；结果不写正式投影、不改变 generation 计数。

- [x] **Step 3：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders/application/reminder_settings_controller_test.dart \
  test/features/reminders/presentation/reminder_settings_page_test.dart \
  test/features/reminders/presentation/reminder_diagnostics_page_test.dart \
  test/app/app_shell_test.dart
```

- [x] **Step 4：实现 controller 与页面**

设置页展示用户可行动状态，不显示原始异常或习惯名称。exact 开关保存后 enqueue；请求特殊权限
使用系统页，返回前台时重新查询。诊断页只展示封闭码的本地化解释、数量和时间；M5/M8 未实现
模块不显示占位。

- [x] **Step 5：运行 GREEN 与可访问性回归**

使用 Step 3 命令；额外覆盖大字体 2.0、窄屏、TalkBack 顺序、深色和无颜色依赖状态。

完成证据：设置/诊断 focused 16/16、Flutter 全仓 932/932、静态分析 0、native JVM 门禁通过、
API 36 instrumentation 8/8；Debug/Release APK 与插件 Debug/Release AAR 均构建通过且无测试类
泄漏。独立复审结论为 GO（P0/P1=0）；保留一个非阻断 P2：当前自动化验证的是单列文本顺序，
尚未直接断言 TalkBack Semantics 遍历树。Xiaomi 真机仍由 Task 5 验收。

### Task 3：实现今天页提醒到期优先级

**状态：已完成。**

**Files:**
- Modify: `lib/features/today/domain/today_habit_item.dart`
- Modify: `lib/features/today/domain/today_read_repository.dart`
- Modify: `lib/features/today/data/drift_today_read_repository.dart`
- Modify: `lib/features/today/application/today_projection_service.dart`
- Modify: `lib/app/providers/app_providers.dart`
- Modify: `lib/features/today/presentation/widgets/today_habit_card.dart`
- Modify: `lib/l10n/app_zh.arb`
- Modify: `test/features/today/data/drift_today_read_repository_test.dart`
- Modify: `test/features/today/application/today_projection_service_test.dart`
- Modify: `test/features/today/application/today_providers_test.dart`
- Modify: `test/features/today/presentation/today_page_test.dart`

- [x] **Step 1：写排序 RED 测试**

固定排序键：已完成最后；未完成中已到普通提醒时间优先；再按 sortOrder/id。覆盖权限关闭但时间
已到仍优先、weekly 已达标不算 due、暂停/非执行日不显示、换日前提醒、多个时间和精确降级。

- [x] **Step 2：运行并确认 RED**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/features/today
```

- [x] **Step 3：扩展批量 read slice**

在既有固定查询模式中批量读取 reminder config/times；允许增加固定数量查询，不得逐习惯查询。
ProjectionService 注入共享 `ReminderEligibilityEvaluator` 和明确 now/timezone，不读取系统通知状态。

- [x] **Step 4：实现页面提示并运行 GREEN**

可显示轻量“已到提醒时间”语义但不依赖颜色；不得显示“通知已送达”。运行完整 today 回归和
500 习惯查询次数/性能测试。

完成证据：今天页与共享 provider 回归 54/54、Flutter 全仓 940/940、静态分析 0、Dart 格式
195/195；500 习惯保持单事务 6 个固定 SELECT，快照中位数 275.797 ms、p95 286.987 ms。
Debug/Release APK 构建通过。`gstack-review` 发现并以 RED→GREEN 关闭日切边界的双时钟快照竞态；
今天页只显示“已到提醒时间”，不读取权限、精确模式或通知送达状态。

### Task 4：完成权限生命周期、启动目标与 UI 集成回归

**状态：已完成。**

**Files:**
- Modify: `lib/app/app.dart`
- Modify: `lib/features/onboarding/presentation/startup_gate_page.dart`
- Modify: `lib/app/providers/reminder_providers.dart`
- Modify: `test/features/onboarding/presentation/onboarding_flow_test.dart`
- Modify: `test/features/reminders/presentation/notification_launch_flow_test.dart`
- Create: `test/integration/m4_reminder_user_flow_test.dart`

- [x] **Step 1：写 lifecycle/集成 RED 测试**

AppLifecycle resumed 重新查询权限/渠道/exact，但相同状态不重复 enqueue；权限恢复只重排未来。
文件数据库用户流：创建→开启→拒绝权限→配置保留→授权→计划注册 fake→达标失效→撤销未来
恢复→冷启动通知→目标删除安全回今天。

- [x] **Step 2：实现最小生命周期协调**

应用层只比较前后 capability snapshot 并推进 generation；不在 widget build 中直接调用系统 API。
启动目标消费与 onboarding 状态保持单一入口，重复 Intent 一次消费。

- [x] **Step 3：运行 GREEN**

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub \
  test/features/reminders test/features/today test/features/onboarding \
  test/integration/m4_reminder_user_flow_test.dart
```

完成证据：生命周期协调与 App observer focused 6/6；真实文件数据库用户流 1/1；Task 4
冻结范围 281/281；Flutter 全仓 947/947；静态分析 0；Dart 格式 199/199；Debug/Release APK
构建通过。能力快照只在变化时原子推进 generation，相同状态不重复 enqueue，enqueue 失败复用同一
generation；数据库延迟到确需推进时才打开，避免启动/测试无条件创建第二连接。文件库流程验证拒权
不丢配置、授权后只注册未来提醒、达标取消、撤销恢复，以及通知目标删除后安全回今天页。
`gstack-review` 对当前 Task 4 差异复审未发现 P0/P1/P2。

### Task 5：API 36 与 Xiaomi 真机验收

**状态：当前执行。**

**Files:**
- Create: `docs/evidence/m4-api36-reminder-matrix.md`
- Create: `docs/evidence/m4-xiaomi-reminder-matrix.md`
- Modify: `docs/TOOLCHAIN.md`

- [ ] **Step 1：运行完整自动化与构建门禁**

```bash
bash tool/quality_gate.sh
cd android
./gradlew :app:connectedDebugAndroidTest
```

- [ ] **Step 2：API 36 真实 APK 矩阵**

清数据→开启/拒绝/授权→普通多提醒→追提醒→达标取消→撤销未来恢复→channel 关闭→exact
允许/撤销→杀进程→冷/热点击→时间/时区→任务划除→重启→覆盖安装→容量/延迟合并。记录每项
expected/actual、截图、日志封闭码、DB 投影、APK SHA-256。

- [ ] **Step 3：Xiaomi 默认省电矩阵**

记录机型、MIUI/HyperOS、Android 版本、通知/渠道/exact/自启动/省电可观察状态。在默认省电下
验证前台、锁屏、划除、系统回收、重启和延迟；不得修改隐藏设置或声称绕过 OEM。

- [ ] **Step 4：Xiaomi 允许后台矩阵**

只通过用户可见系统入口调整允许后台，再重复同矩阵并记录差异。用户主动强行停止单列为系统
边界，必须再次打开应用，不记为应用 bug 已修复。

- [ ] **Step 5：可用性与设计复审**

在可操作 APK 上运行 `gstack-design-review`，并在工具适配移动端时运行 `ux-audit`；修复后重跑
相关 widget、API36 与必要真机用例。只读评审可并行，修改由主执行线整合。

### Task 6：M4 关闭、文档与提交门

**状态：未开始。**

**Files:**
- Modify: `README.md`
- Modify: `docs/PRD.md`
- Modify: `docs/PAGES.md`
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/DATA_MODEL.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/REQUIREMENTS_TRACEABILITY.md`
- Modify: `docs/superpowers/plans/2026-08-03-m4-local-reminders-design.md`
- Modify: 本 M4A/M4B/M4C 三份执行计划状态

- [ ] **Step 1：使用完成前验证 skill**

运行 `superpowers:verification-before-completion`，逐条读取最新测试、构建、API36、Xiaomi 和
工作树证据。不得引用旧一次运行代替当前状态。

- [ ] **Step 2：刷新 59 FR/19 页面台账**

按代码、用户可达、自动化、设备五维分别更新。若 Xiaomi 未完成，M4 最多写“功能完成、真机
验收待完成”，总体不得标完成。iOS 仍明确未实现。

- [ ] **Step 3：记录产物与边界**

记录 APK 路径/大小/SHA-256、merged Release Manifest 无 INTERNET、AVD/Xiaomi 信息、未决 OEM
限制和 workmanager 版本。核对 `.gstack/` 仍为无关未跟踪内容。

- [ ] **Step 4：等待用户确认提交**

先展示拟暂存文件、验证结果和不包含项。未经明确确认不 commit/push；获确认后提交 trailer
包含 `Co-authored-by: codex`。

## 4. M4C/M4 完成条件

- 所有提醒入口真实可达，配置保存与系统生效状态清晰分离；
- 今天页、权限/渠道/exact、诊断、测试通知和冷/热启动有自动化及真实 APK 证据；
- API 36 全矩阵通过，Xiaomi 两种省电状态矩阵完成；
- 59 FR、19 页面、三份计划和全局文档状态一致；
- 全门禁与发布 Manifest 通过，无网络权限、无 PII 日志、无未决阻断项；
- 只有满足以上全部条件才将 M4 标为完成。
