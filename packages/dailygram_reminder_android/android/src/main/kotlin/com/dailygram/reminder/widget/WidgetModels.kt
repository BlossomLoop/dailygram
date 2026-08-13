package com.dailygram.reminder.widget

enum class WidgetKind(val databaseValue: String) {
    TODAY_LIST("today_list"),
    SINGLE_HABIT("single_habit"),
}

enum class WidgetSizeClass(val databaseValue: String, val itemCapacity: Int) {
    SMALL("small", 0),
    MEDIUM("medium", 3),
    LARGE("large", 50),
}

enum class WidgetRecordType(val databaseValue: String) {
    BOOLEAN("boolean"),
    COUNT("count"),
    NUMBER("number"),
    DURATION("duration"),
}

data class WidgetTodayItem(
    val habitId: String,
    val name: String,
    val valueMilli: Long,
    val targetValueMilli: Long,
    val isComplete: Boolean,
    val recordType: WidgetRecordType,
    val stepMilli: Long,
)

data class WidgetTodayProjection(
    val businessDate: String,
    val completed: Long,
    val total: Long,
    val items: List<WidgetTodayItem>,
    val overflowCount: Long,
)

data class WidgetSingleHabitProjection(
    val businessDate: String,
    val habitId: String,
    val name: String,
    val valueMilli: Long,
    val targetValueMilli: Long,
    val isComplete: Boolean,
    val weeklyCompletedDays: Long,
    val weeklyTargetDays: Long,
    val recordType: WidgetRecordType,
    val stepMilli: Long,
    val availability: WidgetSingleHabitAvailability,
)

enum class WidgetSingleHabitAvailability {
    RECORDABLE,
    PAUSED,
    NOT_SCHEDULED,
}

sealed interface WidgetProjectionResult {
    data class Today(val projection: WidgetTodayProjection) : WidgetProjectionResult

    data class SingleHabit(val projection: WidgetSingleHabitProjection) : WidgetProjectionResult

    data object NeedsConfiguration : WidgetProjectionResult

    data class Unavailable(
        val reason: WidgetProjectionUnavailableReason,
    ) : WidgetProjectionResult
}

enum class WidgetProjectionUnavailableReason {
    DATABASE_MISSING,
    DATABASE_BUSY,
    UPGRADE_REQUIRED,
    ERROR,
}

data class WidgetBindingSnapshot(
    val platformWidgetId: Int,
    val kind: WidgetKind,
    val habitId: String?,
    val sizeClass: WidgetSizeClass,
    val updatedAtUtc: Long,
)

data class WidgetBindingDeleteIdentity(
    val platformWidgetId: Int,
    val kind: WidgetKind,
    val updatedAtUtc: Long,
) {
    init {
        require(platformWidgetId > 0)
        require(updatedAtUtc >= 0)
    }
}

sealed interface WidgetBindingsResult {
    data class Success(
        val bindings: List<WidgetBindingSnapshot>,
    ) : WidgetBindingsResult

    data class Failure(
        val reason: WidgetProjectionUnavailableReason,
    ) : WidgetBindingsResult
}

sealed interface WidgetRefreshSnapshotResult {
    data class Success(
        val bindings: List<WidgetBindingSnapshot>,
        val projections: Map<Int, WidgetProjectionResult>,
        val businessDate: String,
        val rolloverMinute: Long,
    ) : WidgetRefreshSnapshotResult

    data class Failure(
        val reason: WidgetProjectionUnavailableReason,
        val retryable: Boolean = false,
    ) : WidgetRefreshSnapshotResult
}

enum class WidgetBindingMutationResult {
    APPLIED,
    NOT_FOUND,
}

enum class WidgetBindingCasResult {
    APPLIED,
    STALE,
}

data class WidgetConfigurationHabit(
    val id: String,
    val name: String,
)

data class WidgetConfigurationSnapshot(
    val habits: List<WidgetConfigurationHabit>,
    val selectedHabitId: String?,
    val selectedSizeClass: WidgetSizeClass?,
    val bindingEpoch: Long?,
)

sealed interface WidgetConfigurationResult {
    data class Success(
        val snapshot: WidgetConfigurationSnapshot,
    ) : WidgetConfigurationResult

    data class Unavailable(
        val reason: WidgetProjectionUnavailableReason,
    ) : WidgetConfigurationResult
}

sealed interface WidgetConfigurationSaveResult {
    data class Applied(
        val bindingEpoch: Long,
    ) : WidgetConfigurationSaveResult {
        init {
            require(bindingEpoch >= 0)
        }
    }

    data object Stale : WidgetConfigurationSaveResult
}

internal data class WidgetConfigurationOriginalBinding(
    val habitId: String,
    val sizeClass: WidgetSizeClass,
    val epoch: Long,
) {
    init {
        require(habitId.isNotBlank())
        require(epoch >= 0)
    }
}

internal sealed interface WidgetConfigurationRollbackResult {
    data class Applied(
        val bindingEpoch: Long?,
    ) : WidgetConfigurationRollbackResult {
        init {
            require(bindingEpoch == null || bindingEpoch >= 0)
        }
    }

    data object Stale : WidgetConfigurationRollbackResult
}
