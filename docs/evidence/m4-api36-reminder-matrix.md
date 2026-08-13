# M4 API 36 提醒验收矩阵

验收日期：2026-08-10（Asia/Shanghai）

本记录只陈述在 `DailyGram_API_36` 模拟器上实际执行并观察到的结果。小米
真机不在本记录的通过范围内，单独列为待验证项。

## 1. 环境与产物

| 项目 | 实测值 |
|---|---|
| Android | Android 16 / API 36 |
| 设备 | `sdk_gphone64_arm64`，1080 × 2400 |
| ADB 序列号 | `emulator-5554` |
| 隔离 ADB server | TCP 端口 `5038` |
| application ID | `com.dailygram.app` |
| Debug APK | `build/app/outputs/flutter-apk/app-debug.apk` |
| APK SHA-256 | `f48aae926045a696162c3016f67851013f026bf36030bc8aec912eaf08423c30` |
| APK 大小 | 189235610 bytes |

## 2. 自动化门禁

| 验证 | 结果 |
|---|---|
| `bash tool/quality_gate.sh` | 通过；Flutter 全量 948/948，analyze 0，Debug APK 与 Release Manifest 门禁通过 |
| `:app:connectedDebugAndroidTest` | 7/7 通过 |
| `:dailygram_reminder_android:connectedDebugAndroidTest` | 67/67 通过 |
| 表单与首次引导定点回归 | 73/73 通过 |

## 3. 真实 APK 用户链路

| 场景 | 观察结果 | 结论 |
|---|---|---|
| 覆盖安装后冷启动 | 原有 `API36_habit` 仍显示 | 本地数据保持通过 |
| 创建第二个习惯并确认首个提醒时间 | 时间选择器默认 20:00；确认后保存成功 | 创建与提醒配置通过 |
| 首次启用提醒时通知权限未授予 | Android 系统弹出 “Allow DailyGram to send you notifications?” | 首次权限请求通过 |
| 选择 “Don’t allow” | 返回今天页，两条习惯仍存在；设置页显示“通知权限：未允许”“应用通知：已关闭” | 拒绝不回滚本地提交，通过 |
| 点击“请求通知权限” | 系统权限弹窗再次出现 | 修复入口通过 |
| 选择 “Allow” | `dumpsys package` 显示 `POST_NOTIFICATIONS: granted=true`；页面刷新为“已允许/已开启” | 授权与恢复刷新通过 |
| 点击“发送测试提醒（10 秒）” | 约 10 秒后 NotificationManager 出现正式通知 | AlarmManager → Receiver → Notification 通过 |

测试通知的系统侧实测身份：

```text
package: com.dailygram.app
id: 44001
tag: dailygram-reminder-test-v1
channel: habit_reminders_v1
category: reminder
title: 测试提醒
body: 提醒功能工作正常
```

## 4. 本轮发现并修复的问题

### 引导页文案与能力不一致

首次真实安装仍显示“提醒功能将在后续版本提供”。该文案会让用户误以为当前
版本没有提醒功能。现已改为说明本地提醒、权限与精确模式，并由首次引导测试
覆盖。

### 保存提醒后没有请求通知权限

事务层已经返回 `shouldRequestNotificationPermission`，但表单提交后的协调代码
没有消费该信号。现已在本地提交和 generation 入队完成后调用原生权限桥；权限
请求异常被独立封闭，不回滚已提交的习惯与提醒配置，也不影响后台协调。API 36
系统权限弹窗和拒绝后数据保持均已实测。

## 5. 只读视觉检查

- 今天页的页面标题、完成汇总、习惯状态与主操作层级明确；底部四目的地状态清楚。
- 提醒设置页按“权限、应用通知、渠道、精确能力、容量、操作入口”的顺序展示，
  扫描路径稳定。
- 主操作与系统设置入口触控区域均明显大于 44 dp；1080 × 2400 单屏内可到达
  权限修复、测试提醒和诊断入口。
- 未发现阻断验收的布局溢出、遮挡或不可达控件。

## 6. 尚未覆盖

- 小米真机默认省电策略下的到点提醒；
- 小米真机允许自启动、后台无限制后的对照结果；
- Android API 28 最低版本兼容性；
- iOS 构建与提醒链路。
