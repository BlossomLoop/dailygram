package com.dailygram.reminder.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.LayoutInflater
import android.view.View
import android.widget.Button
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.TextView
import com.dailygram.reminder.R
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

internal data class WidgetConfigureActivityResult(
    val code: Int,
    val data: Intent,
)

internal enum class WidgetConfigurationFinalizeResult {
    SUCCESS,
    STALE,
    ERROR,
    CLEANUP_PENDING,
}

internal class WidgetConfigurationSaveFinalizer(
    private val gateway: WidgetDatabaseGateway,
    private val ownsWidget: () -> Boolean,
    private val refresh: () -> WidgetProviderRefreshResult,
    private val nowUtc: () -> Long = System::currentTimeMillis,
    private val scheduleRollback: (WidgetConfigurationRollbackDebt) -> Boolean = { false },
    private val onRollbackCompleted: () -> Unit = {},
) {
    fun finish(
        platformWidgetId: Int,
        expectedHabitId: String,
        expectedSizeClass: WidgetSizeClass,
        originalBinding: WidgetConfigurationOriginalBinding?,
        appliedEpoch: Long,
    ): WidgetConfigurationFinalizeResult {
        if (!ownsWidget()) {
            return if (rollback(platformWidgetId, originalBinding, appliedEpoch)) {
                WidgetConfigurationFinalizeResult.STALE
            } else {
                WidgetConfigurationFinalizeResult.CLEANUP_PENDING
            }
        }
        val refreshResult = runCatching(refresh).getOrNull()
        if (refreshResult == WidgetProviderRefreshResult.SUCCESS && ownsWidget()) {
            return when (val current = gateway.readSingleHabitConfiguration(platformWidgetId)) {
                is WidgetConfigurationResult.Success -> {
                    val snapshot = current.snapshot
                    if (
                        snapshot.selectedHabitId == expectedHabitId &&
                        snapshot.selectedSizeClass == expectedSizeClass &&
                        snapshot.bindingEpoch == appliedEpoch
                    ) {
                        WidgetConfigurationFinalizeResult.SUCCESS
                    } else {
                        WidgetConfigurationFinalizeResult.STALE
                    }
                }
                is WidgetConfigurationResult.Unavailable -> {
                    if (rollback(platformWidgetId, originalBinding, appliedEpoch)) {
                        WidgetConfigurationFinalizeResult.ERROR
                    } else {
                        WidgetConfigurationFinalizeResult.CLEANUP_PENDING
                    }
                }
            }
        }
        if (!rollback(platformWidgetId, originalBinding, appliedEpoch)) {
            return WidgetConfigurationFinalizeResult.CLEANUP_PENDING
        }
        return if (ownsWidget()) {
            WidgetConfigurationFinalizeResult.ERROR
        } else {
            WidgetConfigurationFinalizeResult.STALE
        }
    }

    private fun rollback(
        platformWidgetId: Int,
        originalBinding: WidgetConfigurationOriginalBinding?,
        appliedEpoch: Long,
    ): Boolean {
        val requestedNowUtc = nowUtc()
        return try {
            gateway.rollbackSingleHabitConfiguration(
                platformWidgetId = platformWidgetId,
                expectedAppliedEpoch = appliedEpoch,
                originalBinding = originalBinding,
                requestedNowUtc = requestedNowUtc,
            )
            runCatching(onRollbackCompleted)
            true
        } catch (_: RuntimeException) {
            runCatching {
                scheduleRollback(
                    WidgetConfigurationRollbackDebt(
                        platformWidgetId = platformWidgetId,
                        expectedAppliedEpoch = appliedEpoch,
                        originalBinding = originalBinding,
                        requestedNowUtc = requestedNowUtc,
                    ),
                )
            }
            false
        }
    }
}

class SingleHabitWidgetConfigureActivity : Activity() {
    private lateinit var appWidgetManager: AppWidgetManager
    private lateinit var gateway: WidgetDatabaseGateway
    private lateinit var statusView: TextView
    private lateinit var habitsView: RadioGroup
    private lateinit var saveButton: Button
    private lateinit var cancelButton: Button
    private lateinit var rollbackScheduler: WidgetConfigurationRollbackRetryScheduler
    private var platformWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var selectedHabitId: String? = null
    private var bindingEpoch: Long? = null
    private var originalBinding: WidgetConfigurationOriginalBinding? = null
    private var generation = 0
    private var saving = false
    private var awaitingRollback = false
    @Volatile
    private var pendingRollbackDebt: WidgetConfigurationRollbackDebt? = null
    @Volatile
    private var rollbackDebtPersisted = false
    private var destroyed = false
    private val mainHandler = Handler(Looper.getMainLooper())
    private val rollbackPoll = object : Runnable {
        override fun run() {
            if (destroyed || isFinishing || !awaitingRollback) return
            if (!rollbackDebtPersisted) {
                pendingRollbackDebt?.let { debt ->
                    runCatching { rollbackScheduler.persistAndSchedule(debt) }
                    rollbackDebtPersisted = rollbackScheduler.isPending(platformWidgetId)
                }
            }
            if (!rollbackDebtPersisted || rollbackScheduler.isPending(platformWidgetId)) {
                mainHandler.postDelayed(this, ROLLBACK_POLL_MILLIS)
            } else {
                awaitingRollback = false
                saving = false
                pendingRollbackDebt = null
                rollbackDebtPersisted = false
                loadConfiguration()
            }
        }
    }

    private val executor = ThreadPoolExecutor(
        1,
        1,
        0L,
        TimeUnit.MILLISECONDS,
        SynchronousQueue(),
        { task -> Thread(task, "dailygram-widget-config").apply { isDaemon = true } },
        ThreadPoolExecutor.AbortPolicy(),
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        appWidgetManager = AppWidgetManager.getInstance(applicationContext)
        platformWidgetId = parseRequest(applicationContext, appWidgetManager, intent)
            ?: run {
                setResult(RESULT_CANCELED)
                finish()
                return
            }
        applyResult(result(platformWidgetId, saved = false))
        setContentView(R.layout.dailygram_widget_configure)
        statusView = findViewById(R.id.dailygram_widget_configure_status)
        habitsView = findViewById(R.id.dailygram_widget_configure_habits)
        saveButton = findViewById(R.id.dailygram_widget_configure_save)
        cancelButton = findViewById(R.id.dailygram_widget_configure_cancel)
        gateway = WidgetDatabaseGateway(applicationContext)
        rollbackScheduler = WidgetConfigurationRollbackRetryScheduler(applicationContext)

        cancelButton.setOnClickListener {
            if (!saving && !rollbackScheduler.isPending(platformWidgetId)) finish()
        }
        saveButton.setOnClickListener { saveSelection() }
        if (rollbackScheduler.isPending(platformWidgetId)) {
            awaitRollbackResolution()
        } else {
            loadConfiguration()
        }
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        if (
            ::rollbackScheduler.isInitialized &&
            (saving || rollbackScheduler.isPending(platformWidgetId))
        ) {
            return
        }
        super.onBackPressed()
    }

    override fun onDestroy() {
        destroyed = true
        generation++
        mainHandler.removeCallbacks(rollbackPoll)
        executor.shutdownNow()
        super.onDestroy()
    }

    private fun loadConfiguration() {
        val requestGeneration = ++generation
        saving = false
        cancelButton.isEnabled = true
        saveButton.isEnabled = false
        statusView.setText(R.string.dailygram_widget_configure_loading)
        val readerOverride = configurationReaderOverrideForTests
        dispatch(
            work = {
                readerOverride?.invoke(platformWidgetId)
                    ?: gateway.readSingleHabitConfiguration(platformWidgetId)
            },
            deliver = { delivered ->
                if (!accepts(requestGeneration)) return@dispatch
                val result = delivered.getOrElse {
                    renderUnavailable(WidgetProjectionUnavailableReason.ERROR)
                    return@dispatch
                }
                when (result) {
                    is WidgetConfigurationResult.Success -> render(result.snapshot)
                    is WidgetConfigurationResult.Unavailable -> renderUnavailable(result.reason)
                }
            },
        )
    }

    private fun render(snapshot: WidgetConfigurationSnapshot) {
        bindingEpoch = snapshot.bindingEpoch
        selectedHabitId = snapshot.selectedHabitId
        originalBinding = if (
            snapshot.selectedHabitId != null &&
            snapshot.selectedSizeClass != null &&
            snapshot.bindingEpoch != null
        ) {
            WidgetConfigurationOriginalBinding(
                habitId = snapshot.selectedHabitId,
                sizeClass = snapshot.selectedSizeClass,
                epoch = snapshot.bindingEpoch,
            )
        } else {
            null
        }
        habitsView.removeAllViews()
        snapshot.habits.forEach { habit ->
            val button = LayoutInflater.from(this)
                .inflate(
                    R.layout.dailygram_widget_configure_row,
                    habitsView,
                    false,
                ) as RadioButton
            button.id = View.generateViewId()
            button.text = habit.name
            button.contentDescription = getString(
                R.string.dailygram_widget_configure_habit_description,
                habit.name,
            )
            button.tag = habit.id
            button.isChecked = habit.id == selectedHabitId
            button.setOnClickListener {
                selectedHabitId = habit.id
                saveButton.isEnabled = true
            }
            habitsView.addView(button)
        }
        if (snapshot.habits.isEmpty()) {
            statusView.setText(R.string.dailygram_widget_configure_empty)
            saveButton.isEnabled = false
        } else {
            statusView.setText(R.string.dailygram_widget_configure_choose)
            saveButton.isEnabled = selectedHabitId != null
        }
    }

    private fun renderUnavailable(reason: WidgetProjectionUnavailableReason) {
        habitsView.removeAllViews()
        saveButton.isEnabled = false
        statusView.setText(
            when (reason) {
                WidgetProjectionUnavailableReason.DATABASE_MISSING -> {
                    R.string.dailygram_widget_configure_database_missing
                }
                WidgetProjectionUnavailableReason.DATABASE_BUSY -> {
                    R.string.dailygram_widget_configure_database_busy
                }
                WidgetProjectionUnavailableReason.UPGRADE_REQUIRED -> {
                    R.string.dailygram_widget_upgrade
                }
                WidgetProjectionUnavailableReason.ERROR -> R.string.dailygram_widget_error
            },
        )
    }

    private fun saveSelection() {
        val habitId = selectedHabitId ?: return
        if (saving || !ownsWidget()) return
        saving = true
        saveButton.isEnabled = false
        statusView.setText(R.string.dailygram_widget_configure_saving)
        val requestGeneration = ++generation
        val expectedEpoch = bindingEpoch
        val options = appWidgetManager.getAppWidgetOptions(platformWidgetId)
        val sizeClass = WidgetSizeClassifier.classify(
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0),
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0),
        )
        dispatch(
            work = {
                if (!ownsWidget()) return@dispatch SaveOutcome.STALE
                when (val saveResult =
                    gateway.saveSingleHabitConfiguration(
                        platformWidgetId = platformWidgetId,
                        habitId = habitId,
                        sizeClass = sizeClass,
                        updatedAtUtc = System.currentTimeMillis(),
                        expectedBindingEpoch = expectedEpoch,
                    )
                ) {
                    WidgetConfigurationSaveResult.Stale -> SaveOutcome.STALE
                    is WidgetConfigurationSaveResult.Applied -> {
                        finishSaveAfterOwnershipCheck(
                            habitId = habitId,
                            sizeClass = sizeClass,
                            appliedEpoch = saveResult.bindingEpoch,
                        )
                    }
                }
            },
            deliver = { delivered ->
                if (!accepts(requestGeneration)) return@dispatch
                val outcome = delivered.getOrElse { SaveOutcome.ERROR }
                saving = outcome == SaveOutcome.CLEANUP_PENDING
                when (outcome) {
                    SaveOutcome.SUCCESS -> {
                        applyResult(result(platformWidgetId, saved = true))
                        finish()
                    }
                    SaveOutcome.STALE -> {
                        statusView.setText(R.string.dailygram_widget_configure_stale)
                        loadConfiguration()
                    }
                    SaveOutcome.ERROR -> {
                        statusView.setText(R.string.dailygram_widget_error)
                        saveButton.isEnabled = selectedHabitId != null
                    }
                    SaveOutcome.CLEANUP_PENDING -> awaitRollbackResolution()
                }
            },
        )
    }

    private fun finishSaveAfterOwnershipCheck(
        habitId: String,
        sizeClass: WidgetSizeClass,
        appliedEpoch: Long,
    ): SaveOutcome {
        val finalizer = WidgetConfigurationSaveFinalizer(
            gateway = gateway,
            ownsWidget = ::ownsWidget,
            refresh = {
                when (WidgetRefreshCoordinator.refreshBlocking(applicationContext)) {
                    WidgetRefreshResultCode.SUCCESS -> WidgetProviderRefreshResult.SUCCESS
                    WidgetRefreshResultCode.DATABASE_BUSY ->
                        WidgetProviderRefreshResult.DATABASE_BUSY
                    else -> WidgetProviderRefreshResult.TERMINAL
                }
            },
            onRollbackCompleted = {
                WidgetRefreshCoordinator.refreshBlocking(applicationContext)
            },
            scheduleRollback = { debt ->
                pendingRollbackDebt = debt
                val scheduled = rollbackScheduler.persistAndSchedule(debt)
                rollbackDebtPersisted = rollbackScheduler.isPending(platformWidgetId)
                scheduled
            },
        )
        return when (
            finalizer.finish(
                platformWidgetId = platformWidgetId,
                expectedHabitId = habitId,
                expectedSizeClass = sizeClass,
                originalBinding = originalBinding,
                appliedEpoch = appliedEpoch,
            )
        ) {
            WidgetConfigurationFinalizeResult.SUCCESS -> SaveOutcome.SUCCESS
            WidgetConfigurationFinalizeResult.STALE -> SaveOutcome.STALE
            WidgetConfigurationFinalizeResult.ERROR -> SaveOutcome.ERROR
            WidgetConfigurationFinalizeResult.CLEANUP_PENDING -> SaveOutcome.CLEANUP_PENDING
        }
    }

    private fun awaitRollbackResolution() {
        awaitingRollback = true
        saving = true
        habitsView.removeAllViews()
        saveButton.isEnabled = false
        cancelButton.isEnabled = false
        statusView.setText(R.string.dailygram_widget_configure_rollback_pending)
        rollbackDebtPersisted = rollbackScheduler.isPending(platformWidgetId)
        rollbackScheduler.ensureScheduled(platformWidgetId)
        mainHandler.removeCallbacks(rollbackPoll)
        mainHandler.postDelayed(rollbackPoll, ROLLBACK_POLL_MILLIS)
    }

    private fun ownsWidget(): Boolean = SingleHabitWidgetProvider.ownsWidgetId(
        applicationContext,
        appWidgetManager,
        platformWidgetId,
    )

    private fun <T> dispatch(work: () -> T, deliver: (Result<T>) -> Unit) {
        try {
            executor.execute {
                val result = runCatching(work)
                runOnUiThread {
                    if (!destroyed) deliver(result)
                }
            }
        } catch (_: RejectedExecutionException) {
            statusView.setText(R.string.dailygram_widget_error)
            saveButton.isEnabled = false
        }
    }

    private fun accepts(requestGeneration: Int): Boolean =
        !destroyed && !isFinishing && requestGeneration == generation

    private fun applyResult(result: WidgetConfigureActivityResult) {
        setResult(result.code, result.data)
    }

    private enum class SaveOutcome {
        SUCCESS,
        STALE,
        ERROR,
        CLEANUP_PENDING,
    }

    companion object {
        private const val ROLLBACK_POLL_MILLIS = 250L
        @Volatile
        internal var configurationReaderOverrideForTests:
            ((Int) -> WidgetConfigurationResult)? = null

        internal fun result(
            platformWidgetId: Int,
            saved: Boolean,
        ): WidgetConfigureActivityResult {
            require(platformWidgetId > 0)
            return WidgetConfigureActivityResult(
                code = if (saved) RESULT_OK else RESULT_CANCELED,
                data = Intent().putExtra(
                    AppWidgetManager.EXTRA_APPWIDGET_ID,
                    platformWidgetId,
                ),
            )
        }

        internal fun parseRequest(
            context: Context,
            appWidgetManager: AppWidgetManager,
            intent: Intent,
        ): Int? {
            val extras = intent.extras ?: return null
            val widgetId = if (
                intent.action == AppWidgetManager.ACTION_APPWIDGET_CONFIGURE &&
                (intent.`package` == null || intent.`package` == context.packageName) &&
                intent.component == ComponentName(
                    context,
                    SingleHabitWidgetConfigureActivity::class.java,
                ) &&
                intent.data == null &&
                intent.type == null &&
                intent.categories.isNullOrEmpty() &&
                intent.clipData == null &&
                intent.selector == null &&
                extras.keySet() == setOf(AppWidgetManager.EXTRA_APPWIDGET_ID)
            ) {
                intent.getIntExtra(
                    AppWidgetManager.EXTRA_APPWIDGET_ID,
                    AppWidgetManager.INVALID_APPWIDGET_ID,
                )
            } else {
                AppWidgetManager.INVALID_APPWIDGET_ID
            }
            return widgetId.takeIf {
                SingleHabitWidgetProvider.ownsWidgetId(context, appWidgetManager, it)
            }
        }
    }
}
