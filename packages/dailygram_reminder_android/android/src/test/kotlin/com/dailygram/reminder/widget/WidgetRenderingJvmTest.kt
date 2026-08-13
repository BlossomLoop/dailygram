package com.dailygram.reminder.widget

object WidgetRenderingJvmTest {
    @JvmStatic
    fun main(args: Array<String>) {
        classifiesFrozenSizeThresholdsAndCompactTypography()
        rendersZeroOneThreeAndOverflowingTodayItems()
        mapsCompletionAndAllFourRecordTypesToOneChineseAction()
        exposesClosedLoadingErrorUpgradeAndReconfigureCopy()
    }

    private fun classifiesFrozenSizeThresholdsAndCompactTypography() {
        check(WidgetSizeClassifier.classify(179, 300) == WidgetSizeClass.SMALL)
        check(WidgetSizeClassifier.classify(300, 99) == WidgetSizeClass.SMALL)
        check(WidgetSizeClassifier.classify(180, 100) == WidgetSizeClass.MEDIUM)
        check(WidgetSizeClassifier.classify(300, 179) == WidgetSizeClass.MEDIUM)
        check(WidgetSizeClassifier.classify(180, 180) == WidgetSizeClass.LARGE)
        check(!WidgetSizeClassifier.isCompact(fontScale = 1.49f, minHeightDp = 180))
        check(WidgetSizeClassifier.isCompact(fontScale = 1.5f, minHeightDp = 180))
        check(WidgetSizeClassifier.isCompact(fontScale = 1.0f, minHeightDp = 119))
    }

    private fun rendersZeroOneThreeAndOverflowingTodayItems() {
        val empty = WidgetRenderingPolicy.today(
            projection = todayProjection(emptyList()),
            sizeClass = WidgetSizeClass.MEDIUM,
        )
        check(empty.rows.isEmpty())
        check(empty.emptyText == "今天没有待记录习惯")
        check(empty.overflowText == null)

        val one = WidgetRenderingPolicy.today(
            projection = todayProjection(listOf(item("one", WidgetRecordType.BOOLEAN))),
            sizeClass = WidgetSizeClass.MEDIUM,
        )
        check(one.rows.map { it.habitId } == listOf("one"))
        check(one.overflowText == null)

        val three = WidgetRenderingPolicy.today(
            projection = todayProjection(
                listOf(
                    item("one", WidgetRecordType.BOOLEAN),
                    item("two", WidgetRecordType.COUNT),
                    item("three", WidgetRecordType.NUMBER),
                ),
            ),
            sizeClass = WidgetSizeClass.MEDIUM,
        )
        check(three.rows.size == 3)
        check(three.overflowText == null)

        val four = WidgetRenderingPolicy.today(
            projection = todayProjection(
                listOf(
                    item("one", WidgetRecordType.BOOLEAN),
                    item("two", WidgetRecordType.COUNT),
                    item("three", WidgetRecordType.NUMBER),
                    item("four", WidgetRecordType.DURATION),
                ),
            ),
            sizeClass = WidgetSizeClass.MEDIUM,
        )
        check(four.rows.map { it.habitId } == listOf("one", "two", "three"))
        check(four.overflowText == "还有 1 项")

        val small = WidgetRenderingPolicy.today(
            projection = todayProjection(listOf(item("one", WidgetRecordType.BOOLEAN))),
            sizeClass = WidgetSizeClass.SMALL,
        )
        check(small.rows.isEmpty())
        check(!small.hasRecordAction)

        val large = WidgetRenderingPolicy.today(
            projection = todayProjection(
                (1..51).map { item("habit-$it", WidgetRecordType.COUNT) },
            ),
            sizeClass = WidgetSizeClass.LARGE,
        )
        check(large.rows.size == 50)
        check(large.overflowText == "还有 1 项")
        check(large.usesCollection)
    }

    private fun mapsCompletionAndAllFourRecordTypesToOneChineseAction() {
        val booleanOpen = WidgetRenderingPolicy.row(item("boolean", WidgetRecordType.BOOLEAN))
        check(booleanOpen.valueText == "未完成")
        check(booleanOpen.action.recordAction == WidgetRecordAction.TOGGLE)
        check(booleanOpen.action.label == "完成")
        check(booleanOpen.action.contentDescription == "记录 布尔习惯：标记完成")

        val booleanDone = WidgetRenderingPolicy.row(
            item("boolean", WidgetRecordType.BOOLEAN).copy(isComplete = true, valueMilli = 1_000L),
        )
        check(booleanDone.valueText == "已完成")
        check(booleanDone.action.label == "撤销")
        check(booleanDone.action.contentDescription == "记录 布尔习惯：标记未完成")

        val count = WidgetRenderingPolicy.row(item("count", WidgetRecordType.COUNT))
        check(count.valueText == "0 / 1")
        check(count.action.recordAction == WidgetRecordAction.INCREMENT)
        check(count.action.label == "+1")
        check(count.action.operandMilli == 1_000L)

        val number = WidgetRenderingPolicy.row(
            item("number", WidgetRecordType.NUMBER).copy(stepMilli = 250L),
        )
        check(number.valueText == "0 / 1")
        check(number.action.label == "+0.25")
        check(number.action.operandMilli == 250L)

        val duration = WidgetRenderingPolicy.row(
            item("duration", WidgetRecordType.DURATION).copy(
                targetValueMilli = 3_600_000L,
                stepMilli = 300_000L,
            ),
        )
        check(duration.valueText == "0 / 60 分钟")
        check(duration.action.label == "+5 分钟")
        check(duration.action.operandMilli == 300_000L)
    }

    private fun exposesClosedLoadingErrorUpgradeAndReconfigureCopy() {
        check(WidgetRenderingPolicy.status(WidgetRenderStatus.LOADING).message == "正在刷新")
        check(WidgetRenderingPolicy.status(WidgetRenderStatus.ERROR).message == "暂时无法读取")
        check(WidgetRenderingPolicy.status(WidgetRenderStatus.UPGRADE).message == "打开应用完成升级")
        check(WidgetRenderingPolicy.status(WidgetRenderStatus.RECONFIGURE).message == "请重新配置")
        WidgetRenderStatus.entries.forEach { status ->
            check(WidgetRenderingPolicy.status(status).contentDescription.isNotBlank())
        }
    }

    private fun todayProjection(items: List<WidgetTodayItem>) = WidgetTodayProjection(
        businessDate = "2026-08-11",
        completed = items.count { it.isComplete }.toLong(),
        total = items.size.toLong(),
        items = items,
        overflowCount = 0L,
    )

    private fun item(id: String, type: WidgetRecordType) = WidgetTodayItem(
        habitId = id,
        name = when (id) {
            "boolean" -> "布尔习惯"
            else -> "习惯 $id"
        },
        valueMilli = 0L,
        targetValueMilli = 1_000L,
        isComplete = false,
        recordType = type,
        stepMilli = 1_000L,
    )
}
