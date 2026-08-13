# M6 API 28 周年纪念日验收矩阵

结论：**GREEN**。本轮仅使用既有 `DailyGram_API_28` AVD（`emulator-5554`），未创建、下载或 wipe 镜像，未连接物理设备。

| 门禁 | 结果 | 原始证据 |
| --- | --- | --- |
| build id | `20260813T172019-m6-api28-v1` | `docs/evidence/m6-task9/20260813T172019-m6-api28-v1/` |
| plugin 全量 | 180/180，0 failed/skipped | `plugin-full-result.xml` |
| app 默认零副作用清单 | 13/13，0 failed/skipped | `app-default-final-result.xml` |
| 显式 schema v4 fixture | 1/1；回传 `fixture-anniversary` | `anniversary-fixture-result.xml`、`anniversary-fixture-result.textproto` |
| strict cold/hot launch | 详情显示 `Fixture anniversary`、农历规则；重复投递 UI SHA 相同 | `anniversary-cold-ui.xml`、`anniversary-hot-ui.xml`、`anniversary-cold.png` |
| API 兼容修复门 | 首轮仅 3 条 schema v3 旧断言失败；改为当前 contract v4 后 focused 25/25、full 180/180 | `plugin-full-red-stdout.txt`、`plugin-full-stdout.txt` |

边界：本矩阵不把 API36 的进程死亡/Recents 与视觉语义证据复制为 API28 证据；API28 只声明实际执行过的 full suites、显式 fixture 与 cold/hot strict launch。
