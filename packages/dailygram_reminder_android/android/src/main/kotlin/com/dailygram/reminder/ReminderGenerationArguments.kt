package com.dailygram.reminder

internal object ReminderGenerationArguments {
    private const val GENERATION_KEY = "generation"

    fun parse(arguments: Any?): Long? {
        val values = arguments as? Map<*, *> ?: return null
        if (values.keys != setOf(GENERATION_KEY)) {
            return null
        }
        val generation =
            when (val value = values[GENERATION_KEY]) {
                is Int -> value.toLong()
                is Long -> value
                else -> return null
            }
        return generation.takeIf { it >= 0L }
    }

    fun dispatch(
        arguments: Any?,
        onInvalid: () -> Unit,
        operation: (Long) -> Unit,
    ) {
        val generation = parse(arguments)
        if (generation == null) {
            onInvalid()
            return
        }
        operation(generation)
    }
}
