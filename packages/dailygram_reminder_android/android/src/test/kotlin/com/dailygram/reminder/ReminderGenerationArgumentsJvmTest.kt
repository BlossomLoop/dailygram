package com.dailygram.reminder

object ReminderGenerationArgumentsJvmTest {
    @JvmStatic
    fun main(args: Array<String>) {
        expectAccepted(mapOf("generation" to 0), 0L)
        expectAccepted(mapOf("generation" to Int.MAX_VALUE), Int.MAX_VALUE.toLong())
        expectAccepted(mapOf("generation" to Int.MAX_VALUE.toLong() + 1L), Int.MAX_VALUE.toLong() + 1L)
        expectAccepted(mapOf("generation" to Long.MAX_VALUE), Long.MAX_VALUE)

        val rejected = listOf(
            null,
            emptyMap<String, Any?>(),
            mapOf("generation" to null),
            mapOf("generation" to -1),
            mapOf("generation" to -1L),
            mapOf("generation" to 1.0),
            mapOf("generation" to 1.0f),
            mapOf("generation" to "1"),
            mapOf("generation" to true),
            mapOf("generation" to 1, "extra" to true),
            mapOf(1 to 1),
            listOf("generation", 1),
        )
        rejected.forEach(::expectRejected)
        rejected.forEach(::expectSingleInvalidResultWithoutOperation)
    }

    private fun expectAccepted(arguments: Any?, expected: Long) {
        check(ReminderGenerationArguments.parse(arguments) == expected) {
            "Expected $arguments to parse as $expected."
        }
    }

    private fun expectRejected(arguments: Any?) {
        check(ReminderGenerationArguments.parse(arguments) == null) {
            "Expected $arguments to be rejected."
        }
    }

    private fun expectSingleInvalidResultWithoutOperation(arguments: Any?) {
        var invalidResults = 0
        var operations = 0
        ReminderGenerationArguments.dispatch(
            arguments = arguments,
            onInvalid = { invalidResults++ },
            operation = { operations++ },
        )
        check(invalidResults == 1) {
            "Expected one invalid result for $arguments, got $invalidResults."
        }
        check(operations == 0) {
            "Expected no operation for invalid $arguments, got $operations."
        }
    }
}
