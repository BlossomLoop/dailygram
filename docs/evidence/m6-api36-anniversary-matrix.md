# M6 API 36 周年纪念日验收矩阵

结论：**GREEN**。本轮仅使用既有 `DailyGram_API_36` AVD（`emulator-5554`），未连接物理设备。

| 门禁 | 结果 | 原始证据 |
| --- | --- | --- |
| build id | `20260813T203000-m6-api36-v1` | `docs/evidence/m6-task9/20260813T203000-m6-api36-v1/` |
| plugin 全量 | 180/180，0 failed/skipped | `plugin-full-result.xml` |
| app 默认零副作用清单 | 13/13，0 failed/skipped | `app-default-result.xml` |
| strict cold/hot launch | cold 进入周年纪念日详情；热投递同 PID、同 UI SHA | `anniversary-cold-ui.xml`、`anniversary-hot-ui.xml`、`anniversary-cold.png` |
| 进程死亡/Recents | task `#132` 保持；PID `4374`→空→`4638`；恢复为今天页，未重放旧详情 | `cold-process-logcat.txt`、`restored-activities.txt`、`restored-ui.xml` |
| BOOT/timezone/通知 | 周年纪念日 v2 payload、非 BOOT 映射、BOOT 恢复三个 exact instrumentation case 通过 | `anniversary-system-recovery-cases.txt` |
| 2x/240dp/深色/semantics | Flutter Widget focused 5/5；未修改模拟器全局显示设置 | `anniversary-visual-semantics-stdout.txt` |
| 全仓与正式产物 | format 250/0、analyze 0、Flutter 1035/1035、Debug/Release APK+AAR、manifest/fixture 隔离 GREEN | `quality-gate-final-stdout.txt`、`evidence-metadata.json` |
| 清理 | app/test 包路径为空，`/sdcard` 无 M6 临时文件 | `cleanup.txt` |

本矩阵的替代视觉配置来自设计要求指定的 Flutter Widget 层；API36 设备证据保留默认配置真实截图和完整 UI semantics，不冒充修改过系统字体或夜间模式。
