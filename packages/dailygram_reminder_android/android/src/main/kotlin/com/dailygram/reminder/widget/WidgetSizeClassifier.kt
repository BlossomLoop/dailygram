package com.dailygram.reminder.widget

internal object WidgetSizeClassifier {
    fun classify(minWidthDp: Int, minHeightDp: Int): WidgetSizeClass {
        require(minWidthDp >= 0)
        require(minHeightDp >= 0)
        return when {
            minWidthDp < MEDIUM_MIN_WIDTH_DP || minHeightDp < MEDIUM_MIN_HEIGHT_DP -> {
                WidgetSizeClass.SMALL
            }
            minHeightDp < LARGE_MIN_HEIGHT_DP -> WidgetSizeClass.MEDIUM
            else -> WidgetSizeClass.LARGE
        }
    }

    fun isCompact(fontScale: Float, minHeightDp: Int): Boolean {
        require(fontScale.isFinite() && fontScale > 0f)
        require(minHeightDp >= 0)
        return fontScale >= COMPACT_FONT_SCALE || minHeightDp < COMPACT_MIN_HEIGHT_DP
    }

    private const val MEDIUM_MIN_WIDTH_DP = 180
    private const val MEDIUM_MIN_HEIGHT_DP = 100
    private const val LARGE_MIN_HEIGHT_DP = 180
    private const val COMPACT_MIN_HEIGHT_DP = 120
    private const val COMPACT_FONT_SCALE = 1.5f
}
