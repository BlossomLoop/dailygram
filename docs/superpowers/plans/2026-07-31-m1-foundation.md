# DailyGram M1 工程骨架与质量门禁实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 建立可运行、可测试的 Flutter 应用骨架，完成 Riverpod、声明式路由、简体中文国际化、浅深色主题、封闭错误模型和 Android 质量门禁。

**Architecture:** `main.dart` 只负责启动和注入根 `ProviderScope`；`app/` 负责应用级主题、路由和导航壳；`core/` 放置跨功能错误契约；各 `features/*/presentation` 只提供 M1 页面占位。应用不引入网络、统计、数据库或业务功能。

**Tech Stack:** Flutter 3.44.8、Dart 3.12.2、flutter_riverpod、go_router、Flutter gen-l10n、flutter_test。

**Execution constraints:** 当前目录不是 Git 仓库，不执行 commit、分支或 worktree 操作。完整 Xcode 尚未安装，因此 Android 构建是本轮可执行门禁，iOS 构建继续标记为未验证。

**执行状态：** 本计划定义的 Android 范围已完成（2026-07-31，`4a0acfb`）。
由于主实施计划还要求 iOS smoke build，而完整 iOS 环境尚未就绪，M1 里程碑
总体状态仍为“部分完成”。

---

### Task 1: 安装并配置应用级依赖

**Files:**
- Modify: `pubspec.yaml`
- Modify: `pubspec.lock`
- Create: `l10n.yaml`
- Create: `lib/l10n/app_zh.arb`

- [x] **Step 1: 安装兼容当前 Flutter SDK 的依赖**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter pub add flutter_riverpod go_router intl
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter pub add flutter_localizations --sdk=flutter
```

Expected: 依赖解析成功，`pubspec.lock` 更新。

- [x] **Step 2: 启用 Flutter 国际化代码生成**

在 `pubspec.yaml` 的 `flutter` 节点加入：

```yaml
flutter:
  uses-material-design: true
  generate: true
```

创建 `l10n.yaml`：

```yaml
arb-dir: lib/l10n
template-arb-file: app_zh.arb
output-localization-file: app_localizations.dart
output-class: AppLocalizations
synthetic-package: false
nullable-getter: false
```

创建 `lib/l10n/app_zh.arb`：

```json
{
  "@@locale": "zh",
  "appName": "DailyGram",
  "todayTab": "今天",
  "calendarTab": "日历",
  "statisticsTab": "统计",
  "settingsTab": "设置",
  "foundationPlaceholder": "功能将在后续里程碑中实现"
}
```

- [x] **Step 3: 生成国际化代码**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter gen-l10n
```

Expected: `lib/l10n/app_localizations.dart` 生成成功。

### Task 2: 用失败测试定义应用壳行为

**Files:**
- Create: `test/app/app_shell_test.dart`
- Create: `lib/app/app.dart`
- Create: `lib/app/routing/app_router.dart`
- Create: `lib/app/theme/app_theme.dart`
- Create: `lib/app/view/app_shell.dart`
- Create: `lib/features/today/presentation/today_page.dart`
- Create: `lib/features/calendar/presentation/calendar_page.dart`
- Create: `lib/features/statistics/presentation/statistics_page.dart`
- Create: `lib/features/settings/presentation/settings_page.dart`
- Modify: `lib/main.dart`
- Delete: `test/smoke_test.dart`

- [x] **Step 1: 写应用壳失败测试**

测试必须验证：

```dart
testWidgets('starts in Chinese with four primary destinations', (tester) async {
  await tester.pumpWidget(const ProviderScope(child: DailyGramApp()));
  await tester.pumpAndSettle();

  expect(find.text('今天'), findsWidgets);
  expect(find.text('日历'), findsOneWidget);
  expect(find.text('统计'), findsOneWidget);
  expect(find.text('设置'), findsOneWidget);
  expect(find.text('功能将在后续里程碑中实现'), findsOneWidget);
});

testWidgets('switches primary destination without stacking routes', (tester) async {
  await tester.pumpWidget(const ProviderScope(child: DailyGramApp()));
  await tester.pumpAndSettle();

  await tester.tap(find.text('设置'));
  await tester.pumpAndSettle();

  expect(find.text('设置'), findsWidgets);
  expect(find.text('功能将在后续里程碑中实现'), findsOneWidget);
});
```

- [x] **Step 2: 运行测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test test/app/app_shell_test.dart
```

Expected: 因 `DailyGramApp` 或相关文件尚不存在而失败。

- [x] **Step 3: 实现最小应用壳**

实现要求：

```dart
void main() {
  runApp(const ProviderScope(child: DailyGramApp()));
}
```

`DailyGramApp` 使用 `MaterialApp.router`，配置生成的本地化 delegate、仅简体中文 locale、`AppTheme.light()`、`AppTheme.dark()` 和 `ThemeMode.system`。

`appRouter` 使用 `StatefulShellRoute.indexedStack` 定义四个分支：`/today`、`/calendar`、`/statistics`、`/settings`。`AppShell` 使用 Material 3 `NavigationBar`，点击后通过 `navigationShell.goBranch(index, initialLocation: index == currentIndex)` 切换。

四个页面均为无业务状态的 `Scaffold`，标题和占位文案只能从 `AppLocalizations` 获取。

- [x] **Step 4: 运行测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test test/app/app_shell_test.dart
```

Expected: 全部通过且无 warning。

- [x] **Step 5: 重构重复页面结构**

仅在四个页面存在完全相同结构时提取私有或共享的最小占位组件，不加入 M2 之后才需要的抽象。重构后重复运行该测试。

### Task 3: 用失败测试定义主题和错误契约

**Files:**
- Create: `test/app/app_theme_test.dart`
- Create: `test/core/errors/app_failure_test.dart`
- Modify: `lib/app/theme/app_theme.dart`
- Create: `lib/core/errors/app_failure.dart`

- [x] **Step 1: 写主题失败测试**

```dart
test('provides Material 3 light and dark themes', () {
  expect(AppTheme.light().useMaterial3, isTrue);
  expect(AppTheme.light().brightness, Brightness.light);
  expect(AppTheme.dark().useMaterial3, isTrue);
  expect(AppTheme.dark().brightness, Brightness.dark);
});
```

- [x] **Step 2: 写错误模型失败测试**

```dart
test('keeps user-safe failures independent from infrastructure exceptions', () {
  const failure = AppFailure.storage(
    code: 'storage_unavailable',
    userMessage: '暂时无法读取本地数据',
  );

  expect(failure.code, 'storage_unavailable');
  expect(failure.userMessage, '暂时无法读取本地数据');
  expect(failure.cause, isNull);
});
```

- [x] **Step 3: 运行测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test test/app/app_theme_test.dart test/core/errors/app_failure_test.dart
```

Expected: 因主题或错误契约缺失而失败。

- [x] **Step 4: 实现最小主题和封闭错误类型**

`AppTheme` 使用低饱和绿色种子色、Material 3、非纯黑深色背景和至少 48dp 的交互尺寸。`AppFailure` 使用 Dart `sealed class`，仅暴露稳定 `code`、安全 `userMessage` 和可选 `cause`，首版包含 `validation`、`storage`、`permission`、`platform`、`unexpected` 五个具名工厂。

- [x] **Step 5: 运行测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test test/app/app_theme_test.dart test/core/errors/app_failure_test.dart
```

Expected: 全部通过。

### Task 4: 建立并执行本地质量门禁

**Files:**
- Create: `tool/quality_gate.sh`
- Modify: `README.md`
- Modify: `docs/TOOLCHAIN.md`

- [x] **Step 1: 创建单入口门禁脚本**

```bash
#!/usr/bin/env bash
set -euo pipefail

FLUTTER_BIN="${FLUTTER_BIN:-/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter}"
DART_BIN="${DART_BIN:-/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart}"

"$DART_BIN" format --output=none --set-exit-if-changed lib test
"$FLUTTER_BIN" analyze
"$FLUTTER_BIN" test
"$FLUTTER_BIN" build apk --debug
```

- [x] **Step 2: 执行格式化，再运行质量门禁**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart format lib test
bash tool/quality_gate.sh
```

Expected: format、analyze、test、debug APK 全部退出 0。

- [x] **Step 3: 验证主 Manifest 和 APK 权限边界**

Run:

```bash
rg -n "android.permission.INTERNET" android/app/src/main/AndroidManifest.xml
/Users/DG39XCTVJV/Library/Android/sdk/build-tools/36.1.0/aapt dump permissions build/app/outputs/flutter-apk/app-debug.apk
```

Expected: 主 Manifest 不包含 `INTERNET`。Debug APK 可因 Flutter 调试能力包含 `INTERNET`，不得把 Debug APK 当作 Release 离线门禁。

- [x] **Step 4: 更新状态文档**

README 和 TOOLCHAIN 记录 M1 已完成项、依赖用途、实际测试数量、APK 路径与哈希；继续明确 iOS、Xiaomi 真机、Release APK 未验证，不虚构结果。

## 自审结果

- M1 的工程结构、Riverpod、路由、国际化、主题、错误模型、测试和 Android 构建均有对应任务。
- 未引入数据库、通知、小组件、联网、统计 SDK 或后续里程碑抽象。
- 所有业务行为先由失败测试定义；配置和生成文件按 TDD 技能允许的配置例外处理。
- 当前仓库无 Git，因此没有 commit 步骤；符合项目“不主动初始化或提交 Git”的明确约束。
