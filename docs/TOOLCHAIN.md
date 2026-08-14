# DailyGram 开发工具链

本文记录截至 2026-08-13 在当前 macOS Apple Silicon 开发机上实际验证过的
工具版本、固定路径和验证结果。未列为“通过”的项目不得视为已验证。

## 1. Flutter

| 项目 | 值 |
|---|---|
| Flutter | 3.44.8 stable |
| Dart | 3.12.2 |
| DevTools | 2.57.0 |
| SDK 路径 | `/Users/DG39XCTVJV/work/tools/flutter/3.44.8` |
| CLI 遥测 | 已关闭 |
| 全局 PATH | 未修改 |

当前终端可直接使用固定路径：

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter --version
```

## 2. Android

| 项目 | 值 |
|---|---|
| Android SDK | `/Users/DG39XCTVJV/Library/Android/sdk` |
| Command-line Tools | 22.0 |
| Platform | Android API 35 Revision 2、Android 16 / API 36 Revision 2 |
| Platform Tools | 37.0.0 |
| Build Tools | 36.0.0、36.1.0 |
| Emulator | 36.6.11.0 |
| NDK | 28.2.13676358 / r28c |
| CMake | 3.22.1 |
| JDK | Android Studio JBR 21.0.6 |
| Gradle | 9.1.0 |
| Android Gradle Plugin | 9.0.1 |
| Kotlin | 2.3.20 |

Android Command-line Tools 的官方 ARM64 压缩包已经过 SHA-256 校验：

```text
835b62a26162b229b441d1f6d4680383815a270809eb33522c0d480fa5002c4e
```

### 虚拟设备

| 项目 | 值 |
|---|---|
| AVD | `DailyGram_API_36` |
| 设备模板 | Pixel 7 |
| 系统镜像 | Google APIs ARM64 Revision 7 |
| Android | 16 / API 36 |
| ABI | `arm64-v8a` |
| 分辨率 | 1080 × 2400 |
| ADB 序列号 | `emulator-5554`，每次启动可能变化 |

首次开机已经验证：

- `sys.boot_completed=1`；
- Flutter 能识别为 Android 移动设备；
- CPU 使用 macOS Hypervisor Framework 硬件加速；
- 当前开发机内存压力较高时会自动使用软件图形渲染，功能可用但性能较慢。

## 3. Flutter 依赖

### 运行时依赖

| 依赖 | 版本 | 用途 |
|---|---|---|
| `flutter` | SDK | Material 应用与跨平台运行时 |
| `flutter_localizations` | SDK | Flutter 中文本地化支持 |
| `flutter_riverpod` | `^3.4.2` | 依赖注入与状态管理基础 |
| `go_router` | `^17.3.0` | 声明式路由与四个主目的地切换 |
| `intl` | `^0.20.2` | 本地化消息与区域格式支持 |
| `drift` | `2.34.0` | SQLite 类型安全查询、schema 与迁移 |
| `drift_flutter` | `^0.3.1` | Flutter 平台数据库连接 |
| `path_provider_android` | `2.2.23` | 最后一个非 JNI Android 实现，控制本地数据库路径依赖链 |
| `sqlite3` | `3.5.0` | Android/iOS 随包 SQLite 原生库 |
| `timezone` | `^0.11.1` | IANA 时区与业务日期换日计算 |
| `uuid` | `^4.6.0` | 本地实体与操作回执标识 |

### 开发依赖

| 依赖 | 版本 | 用途 |
|---|---|---|
| `flutter_test` | SDK | Widget 与单元测试 |
| `flutter_lints` | `^6.0.0` | Flutter/Dart 静态分析规则 |
| `drift_dev` | `2.34.0` | Drift 代码、schema 快照与迁移辅助生成 |
| `build_runner` | `^2.15.1` | Dart 代码生成入口 |

`pubspec.yaml` 未引入 HTTP、Dio 或 Analytics 依赖。

## 4. 工程平台约束

| 项目 | 值 |
|---|---|
| Dart 包名 | `dailygram` |
| Android application ID | `com.dailygram.app` |
| Android 最低版本 | API 28 / Android 9 |
| Android 目标版本 | API 36 |
| iOS bundle ID | `com.dailygram.app` |
| iOS 最低版本 | 16.0 |

Android 主 Manifest 不声明 `INTERNET` 权限。Debug Manifest 包含 Flutter
调试、热重载所需的 `INTERNET` 权限，因此 Debug APK 的合并权限清单包含
`INTERNET`。这不作为 Release 离线门禁的失败依据；产品“完全离线”的最终
门禁检查 Release variant 的合并 Manifest，不能用 Debug APK 代替。主
Manifest 同时设置 `android:allowBackup="false"`，并通过 API 31+ 与旧版两套
XML 规则排除云端备份和设备迁移。

## 5. M1～M3 质量门禁

仓库脚本：

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter pub get
bash tool/quality_gate.sh
```

依赖获取是质量门禁的明确前置步骤；门禁内的 analyze、test 和 build 均使用
`--no-pub`，不会隐式修改依赖解析结果。

脚本可从任意工作目录调用，并按以下顺序执行：

1. 切换到脚本所在仓库根目录；
2. 检查 Android 主 Manifest 不包含 `android.permission.INTERNET`，且禁用
   系统备份并引用两套数据提取规则；
3. 运行 `flutter gen-l10n` 更新本地化生成文件；
4. 校验 v1/v2 数据库 fixture 与 schema JSON 一致；
5. 运行 Dart 格式检查；
6. 运行 Flutter 静态分析；
7. 独立运行数据库契约、v1→v2 迁移和真实文件数据库集成测试，再运行全部测试；
8. 构建 Debug APK；
9. 以 Gradle offline 模式生成 Release 合并 Manifest，并再次检查无网络权限、
   禁用系统备份和数据迁移。

如设置了 `FLUTTER_BIN`，脚本使用显式路径；否则优先使用 PATH 中的 Flutter，
最后回退到本机固定 Flutter 3.44.8 路径。未设置 `DART_BIN` 时，脚本从所选
Flutter 的 `bin` 目录派生 Dart，确保两者属于同一 SDK。工具不存在或不可执行
时，脚本会输出明确错误并退出。

## 6. 已通过的验证

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart \
  format --output=none --set-exit-if-changed lib test

/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter gen-l10n
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter analyze --no-pub
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter test --no-pub
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter build apk --debug --no-pub
cd android && ./gradlew --offline :app:processReleaseMainManifest
```

结果：

- `dart format` 检查 128 个文件，0 个文件变化；
- `flutter analyze` 通过，0 问题；
- 数据库契约测试通过，10/10；v1→v2 迁移测试通过，11/11；M3 真实文件数据库集成测试通过，1/1；
- `flutter test` 通过，592/592 测试成功；
- `flutter build apk --debug` 通过；
- `flutter gen-l10n` 通过，未出现 `synthetic-package` 废弃警告，重复生成
  后两个生成文件的 SHA-256 保持一致；
- Android 主 Manifest 的 `INTERNET` 权限检查无匹配；
- Debug APK 权限清单包含 `INTERNET`，来源为 Flutter Debug Manifest，
  不作为 Release 离线门禁；
- Release 合并 Manifest 无 `INTERNET`，且包含 `allowBackup=false`、
  `dataExtractionRules` 与 `fullBackupContent`。
- `DailyGram_API_36`（Android 16/API 36、ARM64、1080×2400、420 dpi）覆盖安装并清除
  `com.dailygram.app` 测试数据后，已验证首次引导、四种记录类型、固定星期与 weekly quota、
  编辑、同组拖动排序、暂停/恢复、归档/恢复、取消/确认永久删除，以及删除后返回“今天”；
  M3C 继续实测四类今天主动作（完成/撤销、+1 次、+1 单位、+5 分钟）、卡片进入详情、
  日期选择、历史记录改值/归零/删除，以及覆盖安装和 `am force-stop` 冷启动后的数据保持；
  虚拟机内部并发注入两次点击只应用一次，覆盖写入快速完成后的重复点击窗口。
- 该 API 36 镜像执行 `monkey -p com.dailygram.app 1` 返回 251 且未注入事件；
  包管理器成功解析 `com.dailygram.app/.MainActivity`，改用 `am start -W` 完成
  等价冷启动验证。

当前 Debug APK：

```text
build/app/outputs/flutter-apk/app-debug.apk
SHA-256: f48aae926045a696162c3016f67851013f026bf36030bc8aec912eaf08423c30
大小: 189235610 bytes（约 180 MiB）
```

### M4 API 36 提醒验收

2026-08-10 使用隔离 ADB server（端口 `5038`）完成当前提醒版本验收：

- `tool/quality_gate.sh` 通过，Flutter 全量 948/948、analyze 0；
- App instrumentation 7/7，提醒插件 instrumentation 67/67；
- 真实 Debug APK 覆盖安装后完成创建提醒、首次通知权限请求、拒绝后数据保持、
  设置页再次请求、授权后状态刷新，以及 10 秒测试提醒；
- NotificationManager 实测测试提醒使用正式渠道 `habit_reminders_v1`、固定 ID
  `44001` 和 tag `dailygram-reminder-test-v1`。

完整矩阵和未覆盖边界见
[`docs/evidence/m4-api36-reminder-matrix.md`](evidence/m4-api36-reminder-matrix.md)。

### M5 API 36 小组件验收

2026-08-11 在 `DailyGram_API_36`（Android 16 / API 36、ARM64）完成 M5 当前代码的
自动化、性能、视觉宿主、冷进程和正式产物子门：

- `tool/quality_gate.sh` 通过，Flutter 全量 984/984、analyze 0、格式 217/0；
- 小组件插件 API 36 instrumentation 179/179，App 默认安全矩阵 10/10；
- 性能矩阵覆盖 0/1/50/51/500 habits 与 1/10/50 widget instances，非空 snapshot 固定
  8 条 SQL，50 个 collection factory 发布后只读不可变缓存；
- 1,000 次显式 Alarm 测试的 retry identity 仅 1 个，清理后为 0；
- test-only `AppWidgetHostView` 保存 day/night、2x 字体和窄宽四组截图；该证据不等于
  真实 Launcher picker/resize/remove 或实际 TalkBack 遍历；
- Debug/Release APK 与 AAR 均构建并通过精确 Manifest、test fixture 和测试类隔离门禁。

当前正式产物：

| 产物 | 大小（bytes） | SHA-256 |
|---|---:|---|
| Debug APK | 205424266 | `244add5044a98f21d19227924a1d8fb32d14acdbf1941806d52175253bef00a4` |
| Release APK | 69211774 | `2870134cc6204e302466148f626632b3a6545555c77ded1d4ac3aed748924750` |
| Debug AAR | 741577 | `8d4de949048e89b71451d87db8cad1c36a41c122b7aedc3db189d35b05565de0` |
| Release AAR | 706197 | `b853446a5c80d9c60edc18547f96d86b288e07a80b88cd24f88012600ba852a1` |

数据库 authority SHA-256 为
`5eb758066fdb32f366069dc3a1ff06b6fa6e791838dcb850d289530518fce6f1`。原始结果、截图、
性能 baseline 和逐项 hash 见
[`m5-api36-widget-matrix.md`](evidence/m5-api36-widget-matrix.md)。API 28 已在现有 ARM64 AVD
fresh 通过 plugin 179/179、App 默认 10/10 与显式 fixture 3/3，详见
[`m5-api28-widget-matrix.md`](evidence/m5-api28-widget-matrix.md)。

### M6 API 28/36 纪念日验收

2026-08-13 使用既有 ARM64 AVD 完成 M6 Task 9；未连接物理设备、未创建或 wipe AVD：

- `DailyGram_API_28`：plugin 180/180、App 默认 13/13、显式 schema v4 fixture 1/1，strict
  cold/hot 周年纪念日启动 GREEN；
- `DailyGram_API_36`：plugin 180/180、App 默认 13/13、显式 fixture 1/1，并覆盖 strict
  cold/hot、HOME → `am kill` → Recents 新 PID 不重放、BOOT/timezone/通知与 2x/240dp/深色/
  semantics；
- 设备证据采集源提交为 `8e27d59`，原始证据提交为 `cedff0d`；矩阵见
  [`m6-api28-anniversary-matrix.md`](evidence/m6-api28-anniversary-matrix.md) 与
  [`m6-api36-anniversary-matrix.md`](evidence/m6-api36-anniversary-matrix.md)；
- Task 10 最终边界修复 `2db9856` 后 fresh 质量门：格式 250/0、Flutter 1052/1052、
  Flutter/package analyze 0、Debug/Release APK+AAR、JVM 契约/身份、Manifest/权限/测试内容
  隔离全部 GREEN；
- 最终 APK：Debug 205424266 bytes，SHA-256
  `9ff92cbce680fc2879139b55c45e5f323087579c236d9f253678d9cdfa8b40d7`；Release
  70424626 bytes，SHA-256
  `26d4a495ac45cda994a5c3eb0856aab42ce22d2b55933bfa40c7178af3181303`；
- 插件 AAR 未被 Dart-only 修复改变：Debug 755733 bytes，SHA-256
  `18c1cceb964f5458b40e3f51b3ce21c34bbcb3f70e873f54cc0ff61333a4d63f`；Release
  719452 bytes，SHA-256
  `a0a1796b1bc929bff8e8aefd49d0a605f57647d3ff2db82bc62dd7a479fcb807`。

当前 M6 功能、两个 Android API 子门、最终 evidence 门禁与独立双评审均为 GREEN，里程碑
总体 GO。真实 iOS、Xiaomi、Launcher/TalkBack 继续留在 M9。

### M7 API 28/36 日历与统计验收

2026-08-14 使用既有 `DailyGram_API_28` 与 `DailyGram_API_36` ARM64 AVD 完成 M7 Task 11；
未连接物理设备、未执行 `pm clear`、未下载/创建/wipe AVD：

- 两端 plugin instrumentation 180/180、App 默认 inventory 16/16，显式 schema v5 fixture 1/1；
- API 36 保存 P-008～P-010 day/night、2x 字体、240dp PNG/XML，并验证编辑后趋势 4→3 点即时
  失效，以及 HOME→后台降级→kill→Recents 新 PID、同 task、月周期恢复和单次 Back；
- 最终 Flutter 1231/1231、analyze 0，JVM/数据库契约与完整 `tool/quality_gate.sh` exit 0；
- evidence 使用 frozen inventory、逐文件 SHA-256、固定产物 path/size/hash和正负向 fail-closed checker，
  build id 为 [`20260814T095601Z-m7-v1`](evidence/m7/20260814T095601Z-m7-v1/metadata.json)；
- Debug APK 170861283 bytes，SHA-256
  `04349519f98ef532c86709dcbca58258b4a726089e9683fce22ca6d009e1a1be`；Release APK
  70965558 bytes，SHA-256 `eb2587b2315bb18d3ec4b6b4ec7b4b936f937ca94c4747990ea5bf48ba48477d`；
- Debug AAR 755737 bytes，SHA-256 `76825c6f6819b26a18034d721b9ff15aa889fb33dd6f11b316d698e88566e4bc`；
  Release AAR 719454 bytes，SHA-256 `2bff463c64ffd87ae571d4dc56df23998dc6f9319509c4d58f1b7f298096dd51`。

## 7. 未完成项

- 完整 Xcode 尚未安装；
- iOS Simulator runtime 尚未安装；
- CocoaPods 尚未安装；
- iOS 构建尚未验证；
- Xiaomi 真机尚未连接，型号、系统版本和 Android API 未记录；
- M5 Release APK 已完成构建与产物隔离验证；最终发布签名、商店和 M9 Release 门禁仍未开始；
- 真实 Launcher picker/resize/remove、实际 TalkBack 焦点遍历和 Xiaomi 真机矩阵尚未验证。
