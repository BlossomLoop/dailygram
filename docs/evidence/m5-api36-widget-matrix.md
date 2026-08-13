# M5 API 36 小组件自动化验收矩阵

验收日期：2026-08-11（Asia/Shanghai）

本记录只陈述 `DailyGram_API_36` 模拟器上本轮实际执行并固化的结果。API 28 结果另见独立矩阵，
Xiaomi 真机和真实 launcher 走查均不在本记录的通过范围内；test-only Activity 中承载真实
`AppWidgetHostView`/production `RemoteViews` 的视觉验收已执行。

## 1. 环境与证据边界

| 项目 | 实测值 |
|---|---|
| Android | Android 16 / API 36 |
| 设备 | `sdk_gphone64_arm64`，1080 × 2400，420 dpi |
| ADB 序列号 | `emulator-5554` |
| Thermal | status 0；skin 30.1 C；battery 30.2 C |
| evidence build-id | `20260811T151800-api36-cache-v1` |
| 原始证据目录 | `docs/evidence/m5-task7/20260811T151800-api36-cache-v1/` |

所有 instrumentation fixture 与权限 mutation 都要求精确 argument opt-in，并且仅允许
`emulator-*`。默认 connected run 的 mutation 计数为 0；测试 runner 不启动后台 revoke shell，
不修改 `com.dailygram.app` 或个人/真机数据。

## 2. Fresh 自动化结果

| 验证 | 结果 | 固化证据 SHA-256 |
|---|---|---|
| plugin full instrumentation | 176/176，失败 0，跳过 0 | `plugin-full-final-result.xml`: `dbd9b0fdceeb41a94f807564d1e5e7be558127ce7d6754dcb12913d206c76a50` |
| app default full instrumentation | 10/10，失败 0，跳过 0；runner inventory 与源码动态清单精确一致 | `app-full-final-result.xml`: `0f11450e9870b1006293c45943dcfd5d53e190b9e87b034fb69138708ef30066` |
| performance default / explicit | 默认 2/2、显式 2/2；15 cells × 3 verification | `performance-explicit-focused-logcat.txt`: `fd73d5ce30a0061b7d9645eb04a3e62b8f181ae513a0a3c6bcc266dd54f49093` |
| 1,000 次 Alarm default / explicit | 默认 1/1 不启用；显式 1/1，Alarm tag 数量为 1，finally 后为 0 | `alarm-explicit-focused-logcat.txt`: `b52af5ffa570ff887b46f948f39b151b473ed7795b602e6b4e233e6e277d6892` |
| AppWidgetHostView 视觉 | 默认 2/2 不写 fixture；显式 1/1；day/night/font 2x/narrow 四场景 | 本节下方截图 hash |
| cold process / Recents | 同 task `125`；PID `13904` → 空三次 → `14107`；恢复 Today 且 Single 不二次消费 | `identity-after-restore.txt`: `0da185e67b57c66210653dcd7edf2c9b79846be8ceb79c80f7dc944f854a6467` |
| Flutter/构建/隔离质量门禁 | 984/984；analyze 0；Debug/Release APK+AAR、精确 manifest、test fixture 扫描通过 | 本节下方产物 hash |

性能门禁读取版本化 baseline，不在 verification 中学习或覆盖 baseline。每个 cell 预热 2 次、
采样 5 次，记录 median/P95/PSS；只有同一 cell 同一指标在 3 个独立 verification 中至少 2 次
超过已记录 baseline 的 2 倍才判定为回归。首轮及第二轮失败证据均保留，不以重录 baseline
消除失败。最终轮的 SQL 序列硬断言为：0 habits 固定 3 条，非空固定 8 条；1/10/50 widget
instances 不增加查询数，50 个真实 collection factory 在 publish 后只读进程内 immutable cache。

最终轮代表值：

| cell | snapshot P95 | render P95 | PSS |
|---|---:|---:|---:|
| 1 habit x 1 widget | 4.026 ms | 1.774 ms | 约 40–41 MB |
| 50 habits x 50 widgets | 10.127 ms | 278.519 ms | 约 40–41 MB |
| 500 habits x 50 widgets | 38.531 ms | 339.684 ms | 约 40–42 MB |

baseline 固化文件 `widget-performance-api36-baseline.json` SHA-256：
`b7cb630214d4f1bd637afd0840d14b4ab34991332d5177574e53d76d7feca59a`。

视觉截图固化值：

| 场景 | PNG SHA-256 |
|---|---|
| Today / day / large | `24eff07e9ba44a93a65ec57aa6face6660266001159456c63b2d7065d2797806` |
| Today / night / large | `60b495e9d3ad7ee8173407886b0c1d55c898f3ec2b3bfdfa9c9a85c5e8435cc8` |
| Today / font 2x / medium | `547c467eab593f7ea282d73a2400ef61430f34f729b41af6732df712948afa63` |
| Single / narrow | `34759d908b51ffda90182e235a53602d7877608df25809e4d5b4dbaa4a8744fa` |

视觉 fixture 仅存在于 androidTest APK，bind 权限以 numeric user 0 显式授权并在 trap 中撤销；
最终 `cleanup-pm-path.txt` 为空。cold-process 对照链先从 Single cold/hot 进入详情，再以不同
launchId 合法进入 Today；HOME 后将进程降为 cached，`am kill` 产生三次空 PID 样本，Recents
恢复保持同 task/new PID，`restored-ui.xml` SHA-256 为
`098b69df3d429f6868643b7011f6090994bad98a69350c819d6eb7329a809a59`。

## 3. 正式产物

| 产物 | 大小（bytes） | SHA-256 |
|---|---:|---|
| `app-debug.apk` | 205424266 | `244add5044a98f21d19227924a1d8fb32d14acdbf1941806d52175253bef00a4` |
| `app-release.apk` | 69211774 | `2870134cc6204e302466148f626632b3a6545555c77ded1d4ac3aed748924750` |
| `dailygram_reminder_android-debug.aar` | 741577 | `8d4de949048e89b71451d87db8cad1c36a41c122b7aedc3db189d35b05565de0` |
| `dailygram_reminder_android-release.aar` | 706197 | `b853446a5c80d9c60edc18547f96d86b288e07a80b88cd24f88012600ba852a1` |

质量门禁以 fail-closed 方式校验 ZIP 可读性、APK dex/AAR classes.jar、全部 androidTest
class/resource/asset 名称，并对 Debug/Release app/plugin merged manifest 校验精确 widget component
集合、每项恰好一次、exported、permission 与 intent-filter。正式产物未发现 instrumentation runner、
fixture、test-only receiver/service/class/resource 或 `INTERNET` 权限泄漏。

`evidence-metadata.json` 使用 `m5-task7-evidence-v1` schema；`evidence-sha256.txt` 对本轮关键原始
证据逐项固化。`tool/check_m5_task7_evidence.sh` 会 fail-closed 校验 schema、测试计数、性能 45 条
测量、SQL 3/8、Alarm 清理、四组视觉文件、cold task/PID/UI 与全部 hash。

## 4. 未关闭项与结论

- API 28 closed matrix 已在独立 ARM64 AVD fresh 通过，详见 `m5-api28-widget-matrix.md`；两端结果互不外推。
- TalkBack 实际焦点遍历与真实 launcher picker/resize/remove 尚未执行；本轮已保存语义 XML，不能
  等同于真实 TalkBack 操作。
- Xiaomi launcher/缩放/移除/后台/省电矩阵按计划留到 M9 真机验收。

因此，本轮 API 36 自动化、性能和正式产物子门为 GREEN；结合独立 API 28 矩阵，M5 Task 7
自动化验收门为 **GREEN**。真实 Launcher/TalkBack/Xiaomi 仍按计划留到 M9。
