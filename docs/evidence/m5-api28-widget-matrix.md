# M5 API 28 小组件自动化验收矩阵

验收日期：2026-08-13（Asia/Shanghai）

## 当前状态

**GREEN：现有 `DailyGram_API_28` AVD 已在最新代码上完成 fresh 自动化验收。**

## 环境与证据边界

| 项目 | 实测值 |
|---|---|
| Android | Android 9 / API 28 |
| AVD | `DailyGram_API_28` |
| 模型 / ABI | `Android SDK built for arm64` / `arm64-v8a` |
| 屏幕 | 1080 x 2400，420 dpi |
| ADB 序列号 | `emulator-5554` |
| source commit | `db7e39667179beeeba78edd03645352125696833` |
| evidence build-id | `20260813T120015-api28-bundled-v1` |
| 原始证据目录 | `docs/evidence/m5-task7/20260813T120015-api28-bundled-v1/` |

本轮复用已有 AVD；未创建、下载或清空 system image/AVD，未连接真机。

## Fresh 自动化结果

| 验证 | 结果 | 原始证据 SHA-256 |
|---|---|---|
| plugin full instrumentation | 179/179，失败 0，错误 0，跳过 0 | `plugin-full-result.xml`: `e503fb649a9c2b79b82dcf60d67f259f052087bfe4d98c301f1b6fd899fdaf7b` |
| app default instrumentation | 10/10，失败 0，错误 0，跳过 0 | `app-default-result.xml`: `ac94cbb8c78292aeb9dfb3ce0ee4eba5386a3ebc31c08690956794856583094a` |
| app Widget host fixture | 3/3，失败 0，错误 0，跳过 0 | `app-widget-fixture-result.xml`: `2e731c05b9a3257881a8bfa805e2bbfbb5fc5498238511eebc098ea1d1f1f9fe` |

插件全量覆盖数据库契约、记录写入、Provider/RemoteViews、配置、action、retry、全局 refresh、
diagnostics、PendingIntent 身份和 Android 版本分支；App 默认运行验证 fixture 零副作用，显式 fixture
验证真实 onboarding、Single binding 与 App 启动链。179 项全部实际执行，无 skip。

API 28 framework SQLite 3.22 不支持 schema v3 使用的 JSON/UPSERT 语义；本轮通过同一 bundled
SQLite 运行时关闭兼容缺口，未降低 schema、SQL authority 或校验强度。API 36 同一适配层已另行
完成 179/179 回归，不能用任一平台结果外推另一平台。

## 结论

API 28 自动化兼容子门为 **GREEN**。真实 Launcher picker/resize/remove、实际 TalkBack 与 Xiaomi
真机仍属于最终人工/真机验收范围，不由本矩阵代替。
