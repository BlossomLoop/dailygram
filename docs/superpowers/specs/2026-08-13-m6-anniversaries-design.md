# M6 纪念日设计

> 状态：设计冻结候选。M6 只交付纪念日，不提前实现 M7 日历统计、M8 备份隐私或 M9 真机硬化。

## 1. 目标与范围

M6 关闭 `FR-ANNIV-001～006`、`FR-TODAY-004` 的纪念日部分和页面 `P-011～P-013`：

- 创建、编辑、排序、归档、恢复和永久删除纪念日；
- 公历与中国农历日期，单次与每年重复；
- 当天及多个提前天数提醒；
- 列表、详情以及今天页最近纪念日；
- 上次、下次、已经过和还有多少自然日；
- 农历闰月、月末收敛、跨年和时区变化的确定性规则；
- 纯本地运行，并由同一套 Dart fixture 证明跨平台计算一致。

本阶段不提供法定节假日、调休、工作日顺延、农历黄历、节气、云同步、桌面纪念日小组件或任意提醒动作。
真实 iOS Simulator 构建和安装属于 M9；M6 的跨平台证据来自平台无关 Dart 实现和固定 fixture，Android 设备门覆盖 API 28/36。

## 2. 技术选型

### 2.1 方案对比

1. **固定 `lunar 1.7.8` 并封装窄适配器（采用）**：MIT、纯本地、无额外运行依赖，支持 Flutter 多平台。DailyGram 仅调用日期换算能力，避免第三方模型进入领域层。
2. **项目内维护 1900～2100 位表算法**：二进制依赖最小，但历法正确性、闰月表和维护责任全部落到本项目，不采用。
3. **Android/iOS 分别调用原生日历**：平台差异和测试面最大，也不利于 Android/iOS fixture 一致，不采用。

`pubspec.yaml` 精确固定 `lunar: 1.7.8`，不使用浮动约束。`LunarCalendarAdapter` 是唯一接触该包的文件；领域、数据库、提醒和 UI 只依赖 DailyGram 自有值类型。

### 2.2 支持边界

- 公历持久化范围继续使用 SQLite/Drift 支持的 `0001-01-01`～`9999-12-31`；
- 农历创建年份限制为 `1900～2100`，年度重复的下一次计算也只在该窗口内承诺；越界时显示封闭的“不支持该农历年份”，不猜测结果；
- 没有起始年份时可以显示未来倒数，但不能显示“已经过 N 天”；单次日期必须有年份；
- 日期差按设备当前本地自然日计算，不使用业务日换日分钟；提醒同样按纪念日自然日的本地墙上时间生成 UTC 时刻。

## 3. 数据与迁移

数据库从 schema v3 升到 v4，新增两张权威业务表，不修改既有习惯、记录、小组件或提醒表的语义。

### 3.1 `anniversaries`

字段与约束：

- `id TEXT PRIMARY KEY`，非空白；
- `name TEXT`，trim 后 1～60；
- `calendar_type TEXT`，仅 `gregorian/lunar`；
- `year INTEGER NULL`；单次必填，重复可空；农历非空年份限制 1900～2100；
- `month INTEGER`、`day INTEGER`；公历按实际日期校验，农历月 1～12、日 1～30；
- `is_leap_month INTEGER`，仅 0/1，公历必须为 0；
- `repeat_yearly INTEGER`，仅 0/1；
- `color_token TEXT`，使用既有封闭设计 token；
- `sort_order INTEGER`，非负；
- `status TEXT`，仅 `active/archived`；
- `created_at_utc/updated_at_utc INTEGER`，非负且 updated 不早于 created。

数据库负责可表达的结构约束；公历月末、农历闰月存在性等需要历法知识的校验由事务服务在写入前完成。

### 3.2 `anniversary_reminders`

- `id TEXT PRIMARY KEY`；
- `anniversary_id TEXT` 外键，删除纪念日时级联删除；
- `days_before INTEGER`，0～365；
- `minute_of_day INTEGER`，0～1439；
- `enabled INTEGER`，仅 0/1；
- `(anniversary_id, days_before, minute_of_day)` 唯一。

每个纪念日最多 5 条启用提醒。编辑时按 `(days_before, minute_of_day)` 保留稳定 ID；新增组合生成 ID，删除组合移除旧行。

### 3.3 schema v4 迁移

迁移顺序固定为：验证 v3 metadata → 创建两张表及索引 → 将 metadata 更新为 `4/4` → 安装 v4 trigger/seed → 提交。v1/v2/v3 均支持直接升级到 v4，且保留现有 fixture 的原始业务数据。

数据库 contract 新增纪念日读取、提醒规划快照和通知目标解析所需的封闭 operation；Kotlin 仍不得临时读取业务表拼通知名称。authority JSON、Dart/Kotlin validator、SHA 和 fixture 必须同步修改。

## 4. 领域模型与日期规则

### 4.1 值类型

- `AnniversaryCalendarType { gregorian, lunar }`
- `AnniversaryStatus { active, archived }`
- `AnniversaryRecurrence { once, yearly }`
- `AnniversaryDateSpec`：calendar、可空 year、month、day、leapMonth；
- `AnniversaryOccurrence`：本地公历日期、来源农历年份、是否由闰月/月底规则收敛；
- `AnniversaryReminderSpec`：daysBefore、minuteOfDay、enabled。

所有实体构造器都执行封闭校验，字符串 trim 后保存；第三方 `Lunar`/`Solar` 类型不能越过适配器边界。

### 4.2 occurrence 规则

`AnniversaryOccurrenceService` 接收 `AnniversaryDateSpec` 和本地 today，返回上一次、下一次及日期差：

- 公历年度重复：当年日期不存在时收敛到当月最后一天，例如 2 月 29 日在平年为 2 月 28 日；
- 农历年度重复：先尝试同农历年同月同闰月；没有对应闰月时退回同月非闰月；目标日不存在时收敛到该农历月最后一天；
- 单次：只产生保存年份对应的一次 occurrence；未来只显示倒数，过去只显示累计；当天差值为 0；
- 年度重复：`previous <= today <= next`，当天 previous 与 next 都可指向同一天；
- 计算最多检查当前公历年附近的有限农历年集合，不做无界搜索；
- 所有输入/输出是无时区的本地日期值，DST 只在提醒墙上时间转换 UTC 时处理。

固定 fixture 必须覆盖 2000/2100 公历闰年边界、2 月 29 日、农历大小月、闰月存在/缺失、腊月跨公历年、当天、跨年和窗口边界。

## 5. 持久化与事务

`AnniversaryRepository` 只负责查询；所有写入进入 `AnniversaryTransactionService`：

1. 校验领域对象和提醒集合；
2. 在单个 Drift transaction 内写 anniversary、稳定合并 reminder rows、规范化 sort order；
3. 递增现有 reminder generation；
4. 提交后依次 invalidate Riverpod 读模型、enqueue reminder reconcile；
5. enqueue 失败不回滚已提交业务数据，由既有 generation/Work 恢复；
6. 归档与删除会使后续 reconcile 取消旧 scheduled notification；恢复会重新规划未来项。

排序只更新 active 或 archived 分组内的连续 `sort_order`，不能跨组隐式恢复。永久删除要求实体已归档，避免误触直接删除活跃纪念日。

## 6. 提醒扩展

M6 复用 M4 的 `scheduled_notifications`、generation、WorkManager、AlarmManager、Receiver、通知渠道和容量公平性，不创建第二套调度器。

### 6.1 规划

- reminder planning snapshot 一次读取活跃纪念日及启用提醒；
- 每条提醒按下一次 occurrence 的 `days_before + minute_of_day` 生成候选；
- 已过期候选不补发，最多规划本地 today 起未来 366 天；
- 稳定 ID 包含 `owner_type=anniversary`、anniversary ID、reminder ID 和 occurrence 公历日期；
- payload 只含版本、owner type/id、名称快照、occurrence date、revision，不含任意 route 或完整对象；
- 习惯和纪念日共同进入现有 128 项公平选择，至少保证每个 owner 最近一项优先，再按 fire time 和稳定 ID 排序。

### 6.2 展示与打开

- 使用现有正式提醒渠道；标题为纪念日名称，正文按“今天 / 还有 N 天”封闭模板；
- 点击通知只产生严格的 `anniversaryId` 启动目标并打开 P-013；
- 目标缺失、归档、载荷漂移或 lookup 失败时安全回到今天页并显示固定警告；
- 现有习惯通知身份和打开行为保持不变；M8 再接入通知名称隐藏开关。

Kotlin 只消费 `scheduled_notifications.payload` 快照，不读取 `anniversaries` 业务表。API 28/36 都要覆盖调度、取消、冷/热启动和进程恢复。

## 7. 页面与导航

### 7.1 P-011 纪念日列表

从今天页 app bar 和最近纪念日区进入 `/anniversaries`。页面按 active/archived 分组：

- active 按 `sort_order`，卡片显示名称、格式化日期和“今天/还有 N 天/已经过 N 天”；
- 支持拖动排序、归档；
- archived 支持恢复和永久删除；
- 空状态提供“创建纪念日”；
- loading/error/retry 使用现有固定模式，不把底层异常回显给用户。

### 7.2 P-012 创建/编辑

路由 `/anniversaries/new`、`/anniversaries/:id/edit`。表单包含名称、日历类型、年份可选性、月日、闰月、单次/每年、颜色和最多 5 个提醒。

- 切换单次时年份变为必填；
- 公历使用日期选择器；农历使用受支持范围内的年/月/日选择器，并只在该年存在闰月时开放闰月项；
- 提醒行编辑 `daysBefore` 和时间，默认新建不启用提醒；
- 保存期间按钮禁用；校验失败定位到字段；存储或协调失败使用固定可恢复文案；
- 编辑页提供归档；永久删除只在归档列表提供，避免表单内危险动作过多。

### 7.3 P-013 详情

路由 `/anniversaries/:id`。展示名称、原始公历/农历规则、上次/下次公历日期、日期差、提醒摘要；提供编辑入口。归档对象可查看但不显示未来提醒为生效状态。

### 7.4 今天页

今天习惯主列表结构保持不变，在摘要与习惯列表之间增加独立“最近纪念日”区，最多展示 3 个活跃项，按下一次 occurrence、sort order、ID 排序；不会混进习惯完成统计。

- 有习惯无纪念日：显示轻量“添加纪念日”入口，不占大面积空状态；
- 两者都为空：同时提供创建习惯和创建纪念日；
- occurrence 计算失败只让纪念日区显示固定错误/重试，不能阻断今天习惯打卡。

所有页面支持 2x 字体、240dp 窄宽、深色主题、48dp 触控和真实 semantics 顺序。

## 8. 错误与恢复

- 领域输入错误：表单内封闭校验，不触发数据库写入；
- 数据库 busy：写操作保持原数据并允许重试；读操作显示固定错误，不泄漏 SQL；
- future/corrupt schema：沿用现有 fail-closed，不创建或改写主库；
- 农历 unsupported：保留实体原数据，明确显示受支持年份范围，不回退为公历；
- reminder enqueue/调度失败：业务提交保留，generation 债务与 WorkManager 重试恢复；
- 时区、TIME_SET、BOOT、升级：进入现有系统恢复入口，重新计算未来 UTC fire time；
- 删除/归档与调度并发：revision/generation 使旧 PendingIntent 终止，不允许旧通知打开已删除目标。

## 9. 测试与验收

### 9.1 自动化层次

- 纯 Dart：领域校验、occurrence fixture、repository/transaction、reminder candidate、Riverpod controller；
- Drift：schema v4、v1/v2/v3→v4、约束、rollback、future/corrupt、真实文件 reopen；
- Widget：P-011～P-013、今天页区块、2x/窄宽/深色/semantics；
- 集成：创建→今天→详情→编辑→归档/恢复/删除；提醒修改后旧项取消；
- Android plugin API 28/36：anniversary payload、Alarm/Receiver/notification、冷热启动、BOOT/timezone 恢复；
- 产物：Debug/Release APK、AAR、Manifest、无测试 fixture 泄漏、Release 无 INTERNET。

### 9.2 性能与上限

- 今天页和列表一次批量读取，不能按纪念日逐项 SQL；
- occurrence 批量 500 项的查询与计算建立固定基线；
- reminder planning 对 owner 数量线性增长，SQL 次数固定；
- UI 只展示最多 3 个最近项，不计算无界未来年份。

### 9.3 完成门

M6 完成必须同时具备：需求/页面逐项证据、schema v4 migration fixture、固定农历 fixture、全仓测试与 analyze 通过、API 28/36 设备矩阵、正式产物隔离和独立只读复审。iOS Simulator、真实 Launcher/TalkBack、Xiaomi 真机仍按路线留到 M9，不得冒充 M6 已验收。

## 10. 文件边界

- `lib/features/anniversaries/domain/`：实体、值类型、occurrence 端口；
- `lib/features/anniversaries/data/`：lunar 适配器、Drift repository；
- `lib/features/anniversaries/application/`：事务、投影、管理 controller；
- `lib/features/anniversaries/presentation/`：P-011～P-013；
- `lib/core/database/tables/`：两张新表；
- `lib/features/reminders/`：扩展共享 planner/reconciler/launch union，不复制调度器；
- `packages/dailygram_reminder_android/`：只扩展严格 payload/launch 目标，不读取业务表；
- `test/fixtures/anniversaries/`：跨平台固定 JSON fixture。

每个单元只承担一个职责；不为了 M7/M8 预建统计表、备份容器或应用锁接口。

## 11. 依赖依据

- [`lunar 1.7.8`](https://pub.dev/packages/lunar)：发布页声明 Flutter 多平台、MIT、仅依赖 Flutter SDK；
- [`6tail/lunar-flutter`](https://github.com/6tail/lunar-flutter)：上游源码与测试仓库。

依赖页面只用于选型依据；DailyGram 的业务语义、支持范围和完成门以本设计及仓库 fixture 为准。
