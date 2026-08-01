# DailyGram M3A 生产组合根与本地设置实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 让安装包首次真正打开生产 SQLite，建立可替换的 Riverpod 组合根，并交付可持久化主题、换日时间和首次引导状态的本地设置基础。

**Architecture:** `app/providers/` 是唯一生产依赖组合根，负责数据库生命周期、Repository 和 Service；Domain 不依赖 Riverpod。设置继续存入 `app_settings`，为首次引导新增真实 schema v2 和 v1→v2 迁移，不引入第二套键值存储。设备时区通过一个窄平台通道读取 IANA ID，业务日仍由既有 `BusinessDateCalculator` 计算。

**Tech Stack:** Flutter 3.44.8、Dart 3.12.2、Riverpod 3、Drift 2.34、GoRouter、Kotlin、Swift、flutter_test。

**范围：** P-014 设置首页、P-018 外观与语言；FR-UI-001、FR-I18N-001～002，以及 M3 后续页面所需的生产数据库、业务日和首次引导状态。P-002 的可见引导页在 M3B 交付。

---

## 1. 文件结构

| 文件 | 职责 |
|---|---|
| `lib/core/settings/app_preferences.dart` | 主题、换日分钟、引导完成状态的不可变领域值 |
| `lib/core/settings/app_settings_repository.dart` | 设置读取、监听和更新接口 |
| `lib/core/settings/drift_app_settings_repository.dart` | `app_settings` 的唯一 Drift 适配器 |
| `lib/core/time/device_time_context.dart` | IANA 时区、UTC offset 和业务日上下文 |
| `lib/app/providers/app_providers.dart` | 数据库、Repository、Service、时钟和设置 Provider |
| `lib/features/settings/presentation/settings_page.dart` | 设置入口、主题与换日时间界面 |
| `lib/features/settings/presentation/appearance_settings_page.dart` | P-018 外观页 |
| `lib/features/settings/presentation/rollover_settings_page.dart` | 换日时间页 |

## 2. 数据流

```text
main
  -> ProviderScope
      -> appDatabaseProvider (open once, close on dispose)
          -> DriftAppSettingsRepository
          -> Habit/Schedule/Pause/Record repositories
      -> appPreferencesProvider.watch()
          -> DailyGramApp.themeMode
          -> Settings pages
      -> deviceTimeContextProvider
          -> BusinessDateCalculator
          -> currentBusinessDateProvider
```

## 3. 实施任务

### Task 1：建立 schema v2 与首次引导设置键

**状态：已完成。** 2026-08-01 已通过 47/47 Task 1 回归、348/348 全仓回归、fixture 可重复生成校验、静态分析，以及独立规格/代码质量复审；2026-08-02 已纳入 M3A 本地提交。

**Files:**
- Modify: `lib/core/database/tables/app_settings_table.dart`
- Modify: `lib/core/database/tables/schema_metadata_table.dart`
- Modify: `lib/core/database/app_database.dart`
- Modify: `lib/core/database/database_contract.dart`
- Create: `docs/contracts/database-contract-v2.json`
- Modify: `docs/contracts/DATABASE_CONTRACT.md`
- Modify: `docs/DATA_MODEL.md`
- Create: `test/drift/drift_schema_v2.json`
- Create: `test/fixtures/database/schema_v2.sqlite`
- Modify: `tool/generate_database_fixtures.dart`
- Modify: `test/core/database/migration_test.dart`
- Modify: `test/core/database/app_database_schema_test.dart`
- Modify: `test/core/database/database_configuration_test.dart`
- Modify: `test/contract/database_contract_test.dart`
- Create: `test/tool/generate_database_fixtures_test.dart`

- [x] **Step 1：写 v1→v2 失败测试**

测试必须先证明：v1 fixture 升级后八张表数据逐值保持；`app_settings` 接受布尔键 `onboarding_complete`；metadata 更新为 schema 2、minimum reader 1；非法 JSON、非布尔值和未知 key 被 SQLite 拒绝。

```dart
test('migrates v1 settings to v2 without changing existing values', () async {
  final database = AppDatabase(await openCopiedV1Fixture());
  await database.customSelect('SELECT 1').getSingle();
  expect(database.schemaVersion, 2);
  expect(
    await database.customSelect(
      'SELECT schema_version, minimum_reader_version FROM schema_metadata',
    ).getSingle(),
    predicate((row) =>
        row.read<int>('schema_version') == 2 &&
        row.read<int>('minimum_reader_version') == 1),
  );
});
```

- [x] **Step 2：运行迁移测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/core/database/migration_test.dart test/core/database/app_database_schema_test.dart
```

Expected: 因 schema 仍为 1、`onboarding_complete` 不在封闭键集合而失败。

- [x] **Step 3：实现最小 schema v2**

将设置键约束扩展为以下封闭集合，并为新键增加严格布尔校验：

```dart
const allowedAppSettingKeys = {
  'theme_mode',
  'language',
  'rollover_minute',
  'notification_privacy',
  'follow_up_default',
  'onboarding_complete',
};
```

`AppDatabase.schemaVersion` 改为 2。`onUpgrade` 只接受 `from == 1 && to == 2`。校验 metadata、使用 Drift `TableMigration(appSettings)` 重建设置表、使用带 `Constant(2)` column transformer 的 `TableMigration(schemaMetadata)` 推进 metadata 约束，以及最终 metadata UPDATE，必须位于同一个显式 Drift transaction 中：

```dart
if (from == 1 && to == 2) {
  await transaction(() async {
    final metadataRows = await _readMetadataRows();
    _validateMetadataRows(metadataRows);
    await migrator.alterTable(TableMigration(appSettings));
    await migrator.alterTable(
      TableMigration(
        schemaMetadata,
        columnTransformer: {
          schemaMetadata.schemaVersion: const Constant(2),
        },
      ),
    );
    await customStatement(
      'UPDATE schema_metadata SET schema_version = 2, '
      'minimum_reader_version = 1, migrated_at_utc = ? '
      'WHERE singleton_id = 1',
      [DateTime.now().toUtc().millisecondsSinceEpoch],
    );
  });
  return;
}
```

`onCreate/beforeOpen` 写入新库 metadata 时使用 `(schema_version=2, minimum_reader_version=1)`。新库在 `beforeOpen` 中 `INSERT OR IGNORE` 三个 M3 默认值：`rollover_minute=0`、`theme_mode="system"`、`onboarding_complete=false`。不得改写已有用户值。

- [x] **Step 4：生成 v2 schema 与迁移辅助代码**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run build_runner build --delete-conflicting-outputs
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run drift_dev schema dump lib/core/database/app_database.dart test/drift/drift_schema_v2.json
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run drift_dev schema generate test/drift/ test/core/database/generated
```

Expected: 生成 schema v2、`schema.dart` 同时包含版本 1 和 2；冻结的 v1 snapshot 不被覆盖。

- [x] **Step 5：建立 database-contract-v2**

复制 v1 契约的全部 Kotlin 白名单能力，仅更新 `contractVersion/schemaVersion` 为 2；表列不变。v1 文件保持不可变。fixture 生成器增加确定性的 `schema_v2.sqlite`，保留同一组非个人 canary 数据并加入三个 M3 设置值。契约测试必须同时验证 v1 fixture 可迁移、v2 fixture 与 v2 JSON 一致，以及未来版本仍在零写入前拒绝。`DATA_MODEL.md` 记录 schema v2 只扩展设置键约束，不新增表列。

- [x] **Step 6：运行 schema/迁移/契约测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/core/database test/contract/database_contract_test.dart
```

Expected: 全部通过，v1 fixture 数据保持、v2 设置约束和 future-version gate 均有测试证据。

### Task 2：实现类型安全的设置 Repository

**状态：已完成。** 2026-08-01 已通过 31/31 Task 2 目标测试、380/380 全仓回归、静态分析，以及独立规格/代码质量复审；2026-08-02 已纳入 M3A 本地提交。

**Files:**
- Create: `lib/core/settings/app_preferences.dart`
- Create: `lib/core/settings/app_settings_repository.dart`
- Create: `lib/core/settings/drift_app_settings_repository.dart`
- Create: `test/core/settings/drift_app_settings_repository_test.dart`

- [x] **Step 1：写 Repository 失败测试**

覆盖默认值、持续监听、主题三态、0/1439 换日边界、引导布尔值、损坏 JSON 转换为 `AppFailure.storage`，以及写入失败不发出伪成功状态。

```dart
expect(await repository.load(), const AppPreferences.defaults());
await repository.setThemeMode(AppThemePreference.dark);
expect((await repository.load()).themeMode, AppThemePreference.dark);
await repository.setRolloverMinute(1439);
expect((await repository.load()).rolloverMinute, 1439);
```

- [x] **Step 2：运行测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/core/settings/drift_app_settings_repository_test.dart
```

Expected: 因设置领域类型和 Repository 不存在而失败。

- [x] **Step 3：实现领域契约**

```dart
enum AppThemePreference { system, light, dark }

final class AppPreferences {
  const AppPreferences({
    required this.themeMode,
    required this.rolloverMinute,
    required this.onboardingComplete,
  });

  const AppPreferences.defaults()
      : themeMode = AppThemePreference.system,
        rolloverMinute = 0,
        onboardingComplete = false;

  final AppThemePreference themeMode;
  final int rolloverMinute;
  final bool onboardingComplete;
}

abstract interface class AppSettingsRepository {
  Future<AppPreferences> load();
  Stream<AppPreferences> watch();
  Future<void> setThemeMode(AppThemePreference value);
  Future<void> setRolloverMinute(int minuteOfDay);
  Future<void> setOnboardingComplete(bool value);
}
```

- [x] **Step 4：实现 Drift 适配器**

适配器一次事务读取三个 key，缺失时使用领域默认值；写入统一经过私有 `_upsertJson`，以 UTC 毫秒更新时间。只捕获 Drift/SQLite/格式异常并转换为用户安全的 `AppFailure.storage(code: 'settings_read_failed'|'settings_write_failed')`，不得把原异常文案显示给用户。

- [x] **Step 5：运行 Repository 测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/core/settings/drift_app_settings_repository_test.dart
```

Expected: 所有默认、边界、watch 和错误路径通过。

### Task 3：建立设备时间上下文与生产 Provider

**状态：已完成。** 2026-08-01 已通过 11/11 Task 3 时间与 Provider 目标测试、68/68 Provider 与事务服务回归、392/392 全仓回归、静态分析、Android Debug APK 构建，以及独立规格/代码质量复审；2026-08-02 已纳入 M3A 本地提交。质量复审发现并已修复冷启动同步读取业务日及跨换日缓存问题，事务服务现在每次异步解析业务日，响应式 Provider 在设置变化和分钟边界自动重算。

**Files:**
- Create: `lib/core/time/device_time_context.dart`
- Create: `lib/core/time/method_channel_device_time_context_source.dart`
- Modify: `android/app/src/main/kotlin/com/dailygram/app/MainActivity.kt`
- Modify: `ios/Runner/AppDelegate.swift`
- Create: `lib/app/providers/app_providers.dart`
- Modify: `lib/main.dart`
- Create: `test/core/time/device_time_context_test.dart`
- Create: `test/app/app_providers_test.dart`

- [x] **Step 1：写时间上下文和 Provider 失败测试**

测试固定 `Asia/Shanghai`、UTC+480、rollover 240，断言 UTC `2026-08-01T19:00:00Z` 属于业务日 `2026-08-01`；ProviderContainer dispose 后数据库只关闭一次；四个 Drift Repository 和 `HabitTransactionService` 共享同一个数据库实例。

- [x] **Step 2：运行目标测试并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/core/time/device_time_context_test.dart test/app/app_providers_test.dart
```

Expected: 因时间源和生产 Provider 不存在而失败。

- [x] **Step 3：实现窄时间平台契约**

```dart
final class DeviceTimeContext {
  const DeviceTimeContext({
    required this.timezoneId,
    required this.utcOffsetMinutes,
  });
  final String timezoneId;
  final int utcOffsetMinutes;
}

abstract interface class DeviceTimeContextSource {
  Future<DeviceTimeContext> current();
}
```

MethodChannel 固定为 `com.dailygram.app/device_time`，唯一方法 `current` 返回 `timezoneId` 和 `utcOffsetMinutes`。Android 使用 `TimeZone.getDefault().id`；Swift 使用 `TimeZone.current.identifier`。缺字段、空 ID 或 offset 超出 -840～840 时抛出 `AppFailure.platform(code: 'device_time_unavailable')`。

- [x] **Step 4：实现唯一组合根**

`app_providers.dart` 必须提供并复用：

```dart
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase.production();
  ref.onDispose(database.close);
  return database;
});

final appSettingsRepositoryProvider = Provider<AppSettingsRepository>(
  (ref) => DriftAppSettingsRepository(ref.watch(appDatabaseProvider)),
);

final appPreferencesProvider = StreamProvider<AppPreferences>(
  (ref) => ref.watch(appSettingsRepositoryProvider).watch(),
);
```

同文件建立 Habit/Schedule/Pause/Record Repository、`HabitTransactionService`、`HistoryProjectionService`、`DeviceTimeContextSource`、当前 UTC 和 UUID Provider。`main()` 在 `runApp` 前调用 `WidgetsFlutterBinding.ensureInitialized()` 与 `initializeTimezoneData()`。

- [x] **Step 5：运行 Provider 和现有事务测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/app/app_providers_test.dart test/features/habits/application/habit_transaction_service_test.dart
```

Expected: Provider 生命周期和既有事务行为全部通过。

### Task 4：交付设置首页、外观与换日页面

**状态：已完成。** 2026-08-01 已通过 10/10 Task 4 widget 目标测试、400/400 全仓回归、静态分析、Android Debug APK 构建，以及独立规格/代码质量复审；2026-08-02 已纳入 M3A 本地提交。主题持久化由真实内存 SQLite、两个独立 Drift Repository 和两次 ProviderScope 重建验证；主题与换日写失败路径均验证了本地化安全提示、旧值保持和重试恢复。

**Files:**
- Modify: `lib/app/app.dart`
- Modify: `lib/app/routing/app_router.dart`
- Modify: `lib/features/settings/presentation/settings_page.dart`
- Create: `lib/features/settings/presentation/appearance_settings_page.dart`
- Create: `lib/features/settings/presentation/rollover_settings_page.dart`
- Modify: `lib/l10n/app_zh.arb`
- Modify: `test/app/app_shell_test.dart`
- Create: `test/features/settings/presentation/settings_pages_test.dart`

- [x] **Step 1：写页面失败测试**

覆盖：设置页不再显示 M1 占位文案；显示“外观与语言”和“换日时间”；主题选择立即改变 `MaterialApp`；重建 ProviderScope 后仍保持；换日支持 00:00 和 23:59；写入失败展示可恢复错误且保留原值；系统字体 2.0 下保存操作仍可达。

- [x] **Step 2：运行 widget test 并确认 RED**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/app/app_shell_test.dart test/features/settings/presentation/settings_pages_test.dart
```

Expected: 因设置页面仍使用 M1 `FoundationPlaceholderPage` 而失败。

- [x] **Step 3：让应用主题由设置驱动**

将 `DailyGramApp` 改为 `ConsumerWidget`。preferences 加载中和失败时使用 `ThemeMode.system`，成功时做封闭映射：

```dart
ThemeMode toFlutterThemeMode(AppThemePreference value) => switch (value) {
  AppThemePreference.system => ThemeMode.system,
  AppThemePreference.light => ThemeMode.light,
  AppThemePreference.dark => ThemeMode.dark,
};
```

- [x] **Step 4：实现三页路由和交互**

新增 `/settings/appearance`、`/settings/rollover`。设置首页只展示已实现入口；提醒、隐私和备份入口保持不显示，避免不可操作占位。外观页用 Radio/SegmentedButton 选择系统、浅色、深色；换日页用 `showTimePicker`，保存前转换为 `hour * 60 + minute`。所有可见文案进入 `app_zh.arb`。

- [x] **Step 5：运行页面测试并确认 GREEN**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub test/app/app_shell_test.dart test/features/settings/presentation/settings_pages_test.dart
```

Expected: 设置入口、持久化、错误恢复和大字体用例全部通过。

### Task 5：M3A 完整门禁与状态刷新

**状态：已完成。** 2026-08-01 完整质量门禁退出 0；API 36 ARM64 模拟器安装成功，生产 SQLite 已创建，深色主题与 20:00 换日时间在强停冷启动后保持。计划中的 `monkey` 在该 API 36 镜像返回 251，已通过包管理器解析 Launcher 后使用 `am start -W` 完成等价冷启动验证。2026-08-02 经用户明确确认后完成本地提交，不 push。

**Files:**
- Modify: `README.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`
- Modify: `docs/TOOLCHAIN.md`
- Modify: `tool/quality_gate.sh`（仅当 v2 schema/contract 检查尚未被现有门禁覆盖）

- [x] **Step 1：运行生成、格式和完整质量门禁**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run build_runner build --delete-conflicting-outputs
bash tool/quality_gate.sh
```

Expected: format、analyze、全仓 test、Debug APK、Release Manifest 和 v1→v2 migration/contract 均退出 0。

- [x] **Step 2：安装到 Android 模拟器并走查设置**

Run:

```bash
/Users/DG39XCTVJV/Library/Android/sdk/platform-tools/adb install -r build/app/outputs/flutter-apk/app-debug.apk
/Users/DG39XCTVJV/Library/Android/sdk/platform-tools/adb shell am force-stop com.dailygram.app
/Users/DG39XCTVJV/Library/Android/sdk/platform-tools/adb shell monkey -p com.dailygram.app 1
```

Expected: 应用启动后创建 `dailygram.sqlite`；设置页可改变主题和换日时间；强停重开后保持；今天/日历/统计仍明确处于后续阶段，不伪装完成。

- [x] **Step 3：刷新交付记录**

将 M3 计划状态改为“详细”；M3A 代码、用户可达、自动化和模拟器状态按真实证据更新。M1 仍因 iOS smoke build 保持“部分完成”。记录测试数量、APK SHA-256、模拟器信息和未验证项。

- [x] **Step 4：经用户明确确认后提交**

```bash
git add README.md docs lib test android ios tool pubspec.yaml pubspec.lock
git commit -m "feat: add M3A runtime composition and local settings" \
  -m "Co-authored-by: codex"
```

未经用户明确确认不得执行本步骤，不 push。

## 4. M3A 完成条件

- schema v1→v2 迁移和数据保持有真实测试；
- 安装包实际打开生产数据库，Provider dispose 正确关闭；
- 设置页、主题和换日时间可操作并持久化；
- Android/IANA 时区上下文可用，iOS 实现存在但在完整 Xcode 就绪前标记未验证；
- 所有新增文案国际化；
- 完整 Android 门禁和模拟器走查通过；
- 状态台账同步，不能把 M3A 完成写成整个 M3 完成。
