package com.dailygram.reminder.widget

import com.dailygram.reminder.storage.StrictJson
import com.dailygram.reminder.storage.requiredArray
import com.dailygram.reminder.storage.requiredLong
import com.dailygram.reminder.storage.requiredObject
import com.dailygram.reminder.storage.requiredString

object WidgetBusinessDateJvmTest {
    @JvmStatic
    fun main(args: Array<String>) {
        val fixture = StrictJson.parseObject(resource("widget_rules_v1.json"))

        fixture.requiredArray("business_date_cases").forEach { rawCase ->
            val case = rawCase.requiredObject()
            val actual = WidgetBusinessDate.resolve(
                nowUtcMillis = case.requiredLong("now_utc_millis"),
                timezoneId = case.requiredString("timezone_id"),
                rolloverMinute = case.requiredLong("rollover_minute"),
            )
            check(actual == case.requiredString("expected_business_date")) {
                "${case.requiredString("id")}: expected " +
                    "${case.requiredString("expected_business_date")}, got $actual"
            }
        }

        val expectedCapacities = mapOf("small" to 0L, "medium" to 3L, "large" to 50L)
        fixture.requiredArray("projection_cases").forEach { rawCase ->
            val case = rawCase.requiredObject()
            val sizeClass = case.requiredString("size_class")
            check(case.requiredLong("capacity") == expectedCapacities.getValue(sizeClass)) {
                "${case.requiredString("id")}: capacity does not match $sizeClass"
            }
        }

        invalidInputsFailClosed()
    }

    private fun invalidInputsFailClosed() {
        val invalidInputs = listOf<() -> Unit>(
            { WidgetBusinessDate.resolve(0L, "", 0L) },
            { WidgetBusinessDate.resolve(0L, "Not/A_Real_Zone", 0L) },
            { WidgetBusinessDate.resolve(0L, "UTC", -1L) },
            { WidgetBusinessDate.resolve(0L, "UTC", 1440L) },
            { WidgetBusinessDate.resolve(Long.MAX_VALUE, "UTC", 0L) },
            { WidgetBusinessDate.resolve(Long.MIN_VALUE, "UTC", 0L) },
        )
        invalidInputs.forEachIndexed { index, operation ->
            check(runCatching(operation).isFailure) {
                "Invalid business-date input $index was accepted."
            }
        }
    }

    private fun resource(name: String): String =
        checkNotNull(WidgetBusinessDateJvmTest::class.java.classLoader?.getResource(name)) {
            "Missing test resource: $name"
        }.readText()
}
