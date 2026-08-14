# M7 日历与统计设计

> 状态：设计已批准。M7 只交付日历、统计总览和单习惯趋势，不提前实现 M8 应用锁/备份或 M9 真机发布硬化。

## 1. 目标与范围

M7 关闭 `FR-STATS-001～006`、`FR-RECORD-004` 的可见统计闭环，以及页面 `P-005`、`P-008～P-010`：

- 月历标识每日记录达标和固定星期硬性目标状态；
- 选择业务日查看习惯明细并进入现有历史补录；
- 展示全部活跃习惯的本周、本月有界汇总；
- 展示单习惯累计达标、当前/最长连续和周/月趋势；
- 为完成型、计次型、数值型、时长型提供一致的目标与实际值表达；
- 正确处理开始日期、暂停、归档、排期版本、周配额和当前开放周期；
- 历史修改只重读受影响的统计分段，并由权威原始记录完全重建。

本阶段不提供云端统计、排行榜、社交比较、任意自定义报表、年度热力图、导出报表、持久化统计汇总表或统计 SDK。真实 iOS、Launcher、TalkBack 和 Xiaomi 验收仍属于 M9。

## 2. 技术选型

### 2.1 方案对比

1. **单事务批量读取 + 纯领域投影 + 进程内月分段（采用）**：查询数与习惯数量解耦；统计仍由权威习惯、排期、暂停和记录重建；历史编辑只重读局部分段。
2. **逐习惯复用三个既有 Repository**：实现最少，但总览会产生 `habitCount × 3` 查询，无法通过 500 habits 验收，不采用。
3. **持久化统计汇总表**：页面读取快，但形成第二套可漂移数据，需要复杂迁移、失效和修复，不采用。

M7 新增窄接口 `StatisticsReadRepository` 和 `HabitStatisticsStore`。Repository 只提供一致快照；Store 只管理进程内分段和失效；纯规则不访问数据库或 Riverpod。

### 2.2 架构边界

- `StatisticsReadRepository` 在一个 Drift 只读事务中批量读取 habits、schedule versions、pauses 和 records；
- 原始行先按 habit/date 排序和分组，再交给投影器；
- 日级投影、周配额、完成率、连续性、图表点和月段折叠均为确定性纯函数；
- 不新增持久化统计缓存，不以 UI 状态作为权威来源；
- 任意页面丢失进程内缓存后都能从 schema v5 权威表重建同一结果；
- Android Widget 只负责记录写入和刷新信号，不在广播线程计算统计。

## 3. 生命周期与 schema v5

### 3.1 开始日期

统计投影必须携带 `Habit.startsOn`。完整周计算仍覆盖周一至周日，但 `businessDate < startsOn` 的日期标记为 `lifecycleExcluded`，具有以下语义：

- `eligibleForProgress=false`；
- 不进入固定星期或周配额分母；
- 已存在的异常历史记录保留并可在明细查看，但不贡献完成率、累计或连续性；
- 月历显示“不适用”，不能补造 schedule 或把开始日前日期算作缺卡。

周三创建目标 7 天的 weekly quota 时，该周最多只有周三至周日 5 个有效日期，有效目标为 5。

### 3.2 归档与恢复

归档期间不产生目标，不进入完成率或连续性。M7 复用 `habit_pauses` 表达生命周期排除区间，不增加第二张生命周期表：

- active 习惯归档：以当前业务日创建开放 pause；
- paused 习惯归档：保留原开放 pause，不重复写入；
- archived 习惯恢复：关闭唯一开放 pause，再切换为 active；
- 重复归档/恢复保持幂等，多个开放 pause 视为契约错误并 fail closed；
- 归档日已有记录仍保留，但因 pause 排除而不贡献统计。

schema 从 v4 升到 v5，执行一次数据兼容迁移。既有 archived 习惯保留唯一开放 pause；若没有开放 pause，则使用其 `updated_at_utc` 按迁移时设备时区和换日设置推导归档业务日：优先重新开放唯一覆盖该日期的已关闭 pause，否则插入确定性 ID 的新开放 pause。多个开放 pause、多个覆盖 pause，或仍存在 `scheduled` 通知投影的 archived 习惯均视为无法无损迁移并 fail closed。迁移期间暂停 pause 触发的提醒失效副作用，除 metadata 与上述 pause 兼容变更外不得修改其他业务行；任一步失败必须连同触发器变更一起回滚。该推导是旧数据缺少归档业务日时唯一可重放的兼容口径；新写入始终使用当时精确业务日。迁移必须同步 Flutter schema、Android reader contract、metadata、fixture 和双端验证器，不能只在读路径临时修补。

### 3.3 排期类型切换

新写入的 schedule version 遵守：

- `weekdays → weekdays` 可从任意合法未来业务日生效；
- 只要当前或目标类型为 `weeklyQuota`，新版本统一从下一个周一生效；
- 预览、表单文案、事务服务和数据库验证使用同一个 effective-date 规则。

既有 v1～v4 数据可能含同一周内 quota/weekday 混合，读取时不得崩溃：

- quota 日期作为该周 quota 子区间，availableDays 只统计 quota 且非生命周期排除/暂停的日期；
- weekdays 日期继续作为独立必做日；
- quota 配置目标仍由该周 quota 子区间首个有效版本提供，若同一 quota 子区间存在冲突目标则 fail closed；
- 新写路径阻止继续产生混合周，兼容读只为历史数据服务。

## 4. 日级投影

### 4.1 生命周期来源

`DailyRequirementSource` 扩展为闭合来源：

- `scheduled`
- `paused`
- `offSchedule`
- `lifecycleExcluded`

优先级固定为 lifecycle excluded → paused → schedule eligibility。开始日前和兼容迁移确定的归档期使用 lifecycle/paused 排除；非执行星期使用 offSchedule。

### 4.2 线性投影

现有逐日 `pauses.any` 和逐日遍历全部 schedule versions 的实现不用于 M7 大范围统计。新投影输入按日期排序后使用游标：

- schedule 游标只向前推进；
- pause 游标只向前推进；
- record 以日期 map 或游标读取；
- 总复杂度为 `O(D + S + P + R)`，不允许 `O(D × (S + P))`。

旧 `HistoryProjectionService` 的公开语义保持；内部可委托新的线性投影器，避免维护两套规则。

### 4.3 每日达标与硬性目标

月历同时维护两个维度：

1. **每日记录达标**：所有 eligible 习惯均可贡献，包括 weekly quota；记录值达到该日有效 target 即为达标。
2. **硬性目标完成**：只统计 weekdays 的 required 日期；weekly quota 不伪装成每日必做。

硬性目标状态闭合为：

- `future`：晚于当前业务日；
- `noGoal`：无有效硬性目标；
- `complete`：所有硬性目标完成；
- `partial`：存在已达标项但仍有未完成硬性目标；
- `missed`：过去/今天存在硬性目标但尚无达标项。

quota 与其他非 required 记录不改变硬性目标状态；月历单独显示
`completedEligibleRecordCount`，使只有 quota 的日期可以显示真实达标记录，同时保持
`noGoal` 而不是伪造每日必做。日期语义会同时朗读硬性目标状态和已达标记录数量。

今天尚未结束时可以显示当前进度，但统计连续性不得提前把今天判为中断。

## 5. 周配额、完成率与连续性

### 5.1 固定星期

- 周/月完成率：`completedRequiredDays / effectiveRequiredDays`；
- paused、offSchedule、lifecycleExcluded、future 不进入分母；
- 累计达标为 eligible 且达到日目标的业务日数；
- 今天未完成时当前连续保持到昨天，今天完成后再增加；
- 到下一个业务日才把昨天的未完成判为中断；
- 最长连续只跨 required 日期，暂停和非执行日跳过，schedule kind 切换会结束对应连续段。

### 5.2 周配额

完整周结果保留 `provisional/skipped/achieved/missed`：

- `availableDays`：该周 quota 子区间内 eligible 日期数；
- `effectiveTargetDays = min(configuredTargetDays, availableDays)`；
- `completedDays`：截至 asOf 达到日目标的 eligible 日期数；
- 单周分子为 `min(completedDays, effectiveTargetDays)`；
- `effectiveTargetDays=0` 为 skipped/不适用，不显示 0%；
- 当前未结束周为 provisional，可展示进度，不标记失败；
- 连续性只计算最终 achieved 周；skipped 和 provisional 不增加也不中断，missed 中断。

### 5.3 月完成率

quota 周按“周一所属月份”唯一归属，避免跨月重复：

- 月分子：归属该月的各周 capped numerator 之和；
- 月分母：归属该月且非 skipped 周的 effectiveTargetDays 之和；
- provisional 周参与当前进度，但不得显示为失败；
- UI 使用“本月开始的周”文案，并在文字摘要列出跨月周范围。

跨月、跨年、月初周日、月底周一、整周暂停和 schedule version 边界必须有固定 fixture。

### 5.4 累计单位

“累计达标”统一表示 eligible 且达到当日目标的**习惯日**：一个习惯在一个业务日最多贡献 1。weekly quota 超额完成日仍计入累计习惯日，但 quota 连续性独立显示“连续达标周”。总览和趋势不得把天与周合并为无单位数字。

## 6. 页面与导航

### 6.1 P-008 月历 `/calendar`

- 默认当前业务月，可切换月份；
- 六行月历网格展示日期、每日记录达标和硬性目标状态；
- future、noGoal、complete、partial、missed 使用图标、文本语义和颜色组合，不只依赖颜色；
- 选择日期后在同页下方显示习惯明细：名称、实际值、有效目标、完成状态、暂停/非执行/开始前原因，以及 quota 当周进度；
- 非未来且不早于 habit.startsOn 的日期可进入既有 `/habits/:habitId/history/:businessDate`；
- 当月没有记录仍显示排期目标和明确空状态；
- 月查询扩展到 quota 完整周所需的最小前后边界，不读取无关历史。

### 6.2 P-009 统计总览 `/statistics`

采用已批准的默认信息架构：

- 首屏展示全部 active 习惯的本周/本月有界汇总；
- 顶部周/月切换；
- 汇总显示完成率、完成单位/目标单位、有效习惯数量和无目标/数据不足状态；
- 不在首屏同步扫描 500 个习惯的完整生命周期；
- 习惯选择列表包含 active、paused、archived，显示所选周期摘要；
- 选择习惯进入单习惯趋势；归档习惯可查看历史但不进入默认 active 汇总。

### 6.3 P-010 单习惯趋势 `/statistics/:habitId`

- 展示习惯名称、状态和记录类型；
- 展示累计达标习惯日、当前连续和最长连续；quota 使用“周”，weekdays 使用“天”；
- 周视图展示 7 个业务日；月视图展示自然月每日点；
- boolean 展示达标/未达标柱；count、number、duration 展示实际值柱和有效目标线；
- 超目标原值完整保留，完成判定仍使用当日有效 target；
- 图表下提供同等信息的文字摘要和逐点列表；
- loading、missing、insufficient、error、normal 状态闭合，错误不回显 SQL、路径或原始异常。

### 6.4 P-005 习惯详情

习惯详情增加“查看统计”入口，导航到 `/statistics/:habitId`。现有历史补录、编辑、提醒和状态操作保持不变。

## 7. 数据读取与内存分段

### 7.1 快照接口

`StatisticsReadRepository` 提供两个有界入口：

- `loadPeriod(habitIds, from, to)`：月历和总览；
- `loadHabitHistory(habitId, from, to)`：单习惯趋势和首次 lifetime 建立。

每次调用在同一 Drift transaction 中执行固定查询：

1. habits；
2. overlapping schedule versions；
3. overlapping pauses；
4. records in range。

所有集合不可变，按 habit ID、日期和稳定 ID 排序。空 habit 集合不得生成非法 `IN ()`；范围倒置本地返回空，不打开事务。

### 7.2 `HabitStatisticsStore`

Store 是进程内可丢弃投影缓存，不是权威数据：

- 首次打开单习惯趋势时一次读取该习惯 `startsOn...today`，按月建立不可变 segment；
- 每个 segment 保存 period totals、累计习惯日、weekday/quota 连续前缀/后缀/最长值及边界 kind；
- lifetime 结果通过有序 segment 折叠得到；
- 单条历史修改只重读其月份以及 quota 完整周跨越的相邻月份；
- record 修改不重读无关月份；
- schedule/pause/lifecycle 修改从 effective boundary 起失效；
- app 重启或内存回收后重新从原始表构建，结果必须一致。

Store 不跨 habit 共享可变 segment，不持有 Widget/BuildContext，不自行监听数据库。

## 8. 统一失效

新增 `HabitProjectionInvalidator`，使用稳定 key：

- `CalendarMonthKey(year, month)`
- `StatisticsPeriodKey(period, anchorBusinessDate)`
- `HabitTrendKey(habitId, period, anchorBusinessDate)`
- `HabitLifetimeKey(habitId)`

失效矩阵：

| mutation | 月历 | 总览 | 单习惯趋势 | lifetime |
| --- | --- | --- | --- | --- |
| Today/历史 record 写 | 记录所在月 | 落在当前周期时 | 所在周/月 | 对应月段 |
| schedule replace | 生效月起 | 影响当前周期时 | 生效边界起 | 生效边界起 |
| pause/open/close | 覆盖月份 | 影响当前周期时 | 覆盖范围 | 覆盖范围 |
| archive/restore | 当前月起 | 当前周期 | 当前月起 | 当前月起 |
| delete | 所有观察中的相关 key | 当前周期 | 全部该 habit key | 删除 store |
| app resumed 外部写入 | 当前月 | 当前周/月 | 已观察当前趋势 | 已观察 habit 当前段 |

Today 页面写、历史页写、习惯管理、Widget 外部写和 app resume 都调用同一 invalidator。外部连接不会依赖 Drift 自动通知；resume 至少重新读取当前月、当前统计周期和正在观察的单习惯数据。

## 9. 可访问性与视觉

- 每个图表数据点提供“日期、实际值、目标、达标状态”Semantics；
- 图表整体摘要位于逐点列表之前，装饰性 painter 从语义树排除；
- complete/partial/missed 同时使用形状、图标、文本和颜色；
- 2× 字号下摘要纵向展开，图表可横向滚动；
- 240dp 宽度不截断主要数值和周期切换；
- 所有交互目标至少 48dp；
- 深色模式保持文本/目标线/状态对比度；
- 真实 Semantics traversal 验证月份控制、摘要、图表、逐点列表和日明细顺序。

## 10. 错误与恢复

- domain contradiction（重叠 schedule、多个开放 pause、重复 record）fail closed，并显示固定读取失败；
- database busy 显示可重试状态，保留上一次成功页面快照；
- future/corrupt schema 沿用现有封闭错误，不创建或改写数据库；
- 单个习惯投影失败不得静默污染聚合结果；总览整体显示失败并允许重试；
- provider 被淘汰或页面离开时丢弃晚到结果，不能覆盖更新 generation；
- 历史写提交成功但刷新失败时权威记录仍保留，下次进入或 resume 必须重建；
- schema v5 生命周期迁移在一个事务内完成，失败保留 v4 原库。

## 11. 测试与验收

### 11.1 纯规则

- 周三创建 quota、目标大于剩余日期；
- startsOn 前记录排除；
- paused/offSchedule/lifecycleExcluded；
- today 开放周期不提前清零；
- quota provisional/skipped/achieved/missed；
- quota/weekday 旧混合周兼容；
- schedule version、跨月/跨年 Monday ownership；
- 四种记录类型、超目标原值、累计习惯日；
- segment 折叠与完整重算逐项相等。

### 11.2 数据与迁移

- schema v1/v2/v3/v4 → v5；
- legacy archived pause 补齐、恢复关闭、重复操作幂等；
- 单事务固定四查询、同一快照；
- 1/50/51/500 habits 查询数恒定；
- busy、rollback、future schema、corrupt、真实文件 reopen；
- Android reader contract、fixture、SHA 与 v5 metadata 同步。

### 11.3 页面与集成

- 月历切月、选日、quota 双维状态、补录；
- 总览 active 聚合、paused/archived 选择；
- 单习惯周/月趋势、四记录类型、文字摘要；
- 习惯详情进入统计；
- 历史编辑只触发对应 segment/query；
- Widget 写入后 resume 刷新；
- loading/missing/insufficient/error/normal；
- 240dp、2×、深色、48dp、真实 Semantics 顺序。

### 11.4 性能

- 500 habits 月范围：固定查询数、记录 P50/P95/峰值内存；
- 单习惯 10 年：密集 schedule、pause、record，验证线性投影；
- 历史单日编辑：只重读目标月和必要跨周边界；
- 首屏总览不得读取全部习惯完整历史；
- 图表只构建当前 7 天或当月数据点，不一次渲染全历史。

性能门使用版本化 baseline 和多轮 quorum，不从同轮结果自学习；SQL operation 序列使用硬断言，不能只比较查询数量。

### 11.5 完成门

M7 完成必须同时具备：FR/PAGES 逐项证据、schema v5 迁移与双端 contract、纯规则 fixture、全仓 tests/analyze、API 28/36 Android 设备路径、统计性能矩阵、Debug/Release APK/AAR 隔离、视觉/语义证据和两路独立只读复审。

API 28 若环境缺失不能伪装为通过；M7 只能在已有受控 AVD 上运行，不下载镜像或触碰真机。真实 iOS、Launcher、TalkBack、Xiaomi 仍留在 M9。

## 12. 文件边界

- `lib/features/statistics/domain/`：统计结果、完成率、连续段和趋势点；
- `lib/features/statistics/data/`：Drift 批量快照；
- `lib/features/statistics/application/`：投影、月段 store、失效接口；
- `lib/features/statistics/presentation/`：P-009、P-010；
- `lib/features/calendar/`：P-008 月历投影与页面；
- `lib/features/habits/domain/`：只扩展共享生命周期/线性投影规则；
- `lib/features/habits/application/`：archive/restore pause 与 quota effective-date 规则；
- `lib/core/database/`：schema v5 数据迁移，不增加统计表；
- `packages/dailygram_reminder_android/`：只同步 v5 metadata/contract，不实现统计；
- `test/fixtures/statistics/`：跨平台规则和性能 fixture。

M7 不创建 M8 备份容器、加密接口、应用锁状态或 M9 真机脚本。所有新增接口保持单一职责，优先复用现有 BusinessDate、记录写入、错误映射和页面状态模式。
