package com.dailygram.reminder.widget

import android.app.PendingIntent

object WidgetActionIdentityJvmTest {
    @JvmStatic
    fun main(args: Array<String>) {
        encodesEveryIdentityFieldAndClosesExtras()
        usesImmutableOrdinaryAndMinimallyMutableCollectionFlags()
        keepsKnownJavaHashCollisionsDistinct()
        lengthPrefixesRetryDigestFields()
        rejectsInvalidIdentityFields()
    }

    private fun encodesEveryIdentityFieldAndClosesExtras() {
        val identity = WidgetActionIdentity(
            providerClassName = WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
            platformWidgetId = 41,
            habitId = "habit /汉字?x",
            businessDate = "2026-08-11",
            recordAction = WidgetRecordAction.INCREMENT,
            operandMilli = 2_500L,
            operationId = "op /汉字?#",
        )

        check(identity.actionName == "com.dailygram.widget.RECORD")
        check(
            identity.receiverClassName ==
                "com.dailygram.reminder.widget.WidgetActionReceiver",
        )
        check(
            identity.dataUri ==
                "dailygram://widget-record/" +
                "com.dailygram.reminder.widget.TodayWidgetProvider/41/" +
                "habit%20%2F%E6%B1%89%E5%AD%97%3Fx/2026-08-11/" +
                "increment",
        )
        check(
            identity.extraValues == linkedMapOf(
                WidgetActionIdentity.EXTRA_PROVIDER_CLASS to
                    WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
                WidgetActionIdentity.EXTRA_WIDGET_ID to 41,
                WidgetActionIdentity.EXTRA_HABIT_ID to "habit /汉字?x",
                WidgetActionIdentity.EXTRA_BUSINESS_DATE to "2026-08-11",
                WidgetActionIdentity.EXTRA_RECORD_ACTION to "increment",
                WidgetActionIdentity.EXTRA_OPERAND_MILLI to 2_500L,
                WidgetActionIdentity.EXTRA_OPERATION_ID to "op /汉字?#",
            ),
        )
        check(identity.extraValues.keys == WidgetActionIdentity.EXTRA_FIELDS)
    }

    private fun usesImmutableOrdinaryAndMinimallyMutableCollectionFlags() {
        val identity = validIdentity()
        check(identity.pendingIntentFlags and PendingIntent.FLAG_IMMUTABLE != 0)
        check(identity.pendingIntentFlags and PendingIntent.FLAG_MUTABLE == 0)
        check(identity.pendingIntentFlags and PendingIntent.FLAG_UPDATE_CURRENT != 0)

        val template = WidgetCollectionTemplateIdentity(platformWidgetId = 7)
        check(template.actionName == identity.actionName)
        check(template.receiverClassName == identity.receiverClassName)
        check(template.pendingIntentFlags and PendingIntent.FLAG_MUTABLE != 0)
        check(template.pendingIntentFlags and PendingIntent.FLAG_IMMUTABLE == 0)
        check(template.pendingIntentFlags and PendingIntent.FLAG_UPDATE_CURRENT != 0)
        check(template.extraValues.isEmpty())
        check(template.dataUri == null)
        check(template.requestCode == 7)
        check(template == WidgetCollectionTemplateIdentity(platformWidgetId = 7))
    }

    private fun keepsKnownJavaHashCollisionsDistinct() {
        check("Aa".hashCode() == "BB".hashCode())
        val first = validIdentity().copy(
            habitId = "Aa",
            recordAction = WidgetRecordAction.INCREMENT,
        )
        val second = validIdentity().copy(
            habitId = "BB",
            recordAction = WidgetRecordAction.INCREMENT,
        )

        check(first.dataUri != second.dataUri)
        check(first.requestCode != second.requestCode)
        check(first.requestCode == first.copy().requestCode)

        val replayVariant = first.copy(
            operationId = "operation-2",
            operandMilli = 2_000L,
        )
        check(first.dataUri == replayVariant.dataUri)
        check(first.requestCode == replayVariant.requestCode)
        check(first.extraValues != replayVariant.extraValues)
    }

    private fun rejectsInvalidIdentityFields() {
        val invalid = listOf<() -> Unit>(
            { validIdentity().copy(providerClassName = "other.Provider") },
            { validIdentity().copy(platformWidgetId = 0) },
            { validIdentity().copy(habitId = "") },
            { validIdentity().copy(businessDate = "2026-8-11") },
            { validIdentity().copy(businessDate = "2026-02-30") },
            { validIdentity().copy(operationId = "") },
            { validIdentity().copy(operationId = "x".repeat(129)) },
            { validIdentity().copy(operandMilli = 999L) },
            {
                validIdentity().copy(
                    recordAction = WidgetRecordAction.INCREMENT,
                    operandMilli = 0L,
                )
            },
        )
        invalid.forEachIndexed { index, operation ->
            check(runCatching(operation).isFailure) { "Invalid identity $index was accepted." }
        }
    }

    private fun lengthPrefixesRetryDigestFields() {
        val first = canonicalFieldsSha256(listOf("a\u0000", "b"))
        val second = canonicalFieldsSha256(listOf("a", "\u0000b"))
        check(first != second)
        check(first.length == 64)
        check(first.all { it in '0'..'9' || it in 'a'..'f' })
    }

    private fun validIdentity() = WidgetActionIdentity(
        providerClassName = WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME,
        platformWidgetId = 9,
        habitId = "habit-1",
        businessDate = "2026-08-11",
        recordAction = WidgetRecordAction.TOGGLE,
        operandMilli = 1_000L,
        operationId = "operation-1",
    )
}
