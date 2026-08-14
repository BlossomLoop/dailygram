package com.dailygram.reminder.widget

import android.os.Build
import android.os.Debug
import android.os.Looper
import android.os.SystemClock
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.test.InstrumentationTestCase
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.receiver.PermissionIsolatingInstrumentationTestRunner
import java.io.File
import java.time.Instant
import java.time.ZoneId
import java.util.Locale
import kotlin.math.ceil
import org.json.JSONObject

@Suppress("DEPRECATION")
class WidgetPerformanceAcceptanceTest : InstrumentationTestCase() {
    fun testPerformanceFixtureRequiresExactOptInAndEmulatorIdentity() {
        assertFalse(
            WidgetPerformanceAuthorization.isAuthorized(
                optIn = null,
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
        assertFalse(
            WidgetPerformanceAuthorization.isAuthorized(
                optIn = "true",
                fingerprint = "vendor/physical/product:16/release-keys",
                hardware = "tensor",
                product = "komodo",
            ),
        )
        assertTrue(
            WidgetPerformanceAuthorization.isAuthorized(
                optIn = "true",
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
    }

    fun testWidgetPerformanceMatrix() {
        if (!WidgetPerformanceAuthorization.isAuthorized(
                optIn = PermissionIsolatingInstrumentationTestRunner.arguments.getString(
                    "dailygram_widget_performance",
                ),
                fingerprint = Build.FINGERPRINT,
                hardware = Build.HARDWARE,
                product = Build.PRODUCT,
            )
        ) return
        assertNotSame(Looper.getMainLooper(), Looper.myLooper())
        val recordingBaseline =
            PermissionIsolatingInstrumentationTestRunner.arguments.getString(
                "dailygram_widget_performance_baseline",
            ) == "record"
        val baselineSpec = if (recordingBaseline) {
            RecordedBaselineSpec(emptyMap(), verificationRuns = 1, regressionQuorum = 1)
        } else {
            loadRecordedBaselineSpec()
        }
        val regressionDetails = linkedMapOf<String, MutableList<String>>()
        try {
            repeat(baselineSpec.verificationRuns) { runIndex ->
                HABIT_COUNTS.forEach { habitCount ->
                    WIDGET_COUNTS.forEach { widgetCount ->
                        installFixture(habitCount, widgetCount)
                        val measurement = measureMatrixCell(habitCount, widgetCount)
                        val key = MatrixKey(habitCount, widgetCount)
                        if (!recordingBaseline) {
                            val baseline = requireNotNull(baselineSpec.cells[key]) {
                                "Missing recorded performance baseline for $key"
                            }
                            if (measurement.snapshotP95Nanos > baseline.snapshotP95Nanos * 2L) {
                                regressionDetails.getOrPut("snapshot:$key") { mutableListOf() } +=
                                    "run=${runIndex + 1} baseline=${baseline.snapshotP95Nanos} " +
                                    "actual=${measurement.snapshotP95Nanos}"
                            }
                            if (measurement.renderP95Nanos > baseline.renderP95Nanos * 2L) {
                                regressionDetails.getOrPut("render:$key") { mutableListOf() } +=
                                    "run=${runIndex + 1} baseline=${baseline.renderP95Nanos} " +
                                    "actual=${measurement.renderP95Nanos}"
                            }
                        }
                        println(
                            "WIDGET_PERF mode=${if (recordingBaseline) "baseline" else "verify"} " +
                                "run=${runIndex + 1}/${baselineSpec.verificationRuns} " +
                                "api=${Build.VERSION.SDK_INT} habits=$habitCount " +
                                "widgets=$widgetCount queries=${measurement.queryCount} " +
                                "snapshot_median_ms=${measurement.snapshotMedianNanos.ms()} " +
                                "snapshot_p95_ms=${measurement.snapshotP95Nanos.ms()} " +
                                "render_median_ms=${measurement.renderMedianNanos.ms()} " +
                                "render_p95_ms=${measurement.renderP95Nanos.ms()} " +
                                "pss_median_kb=${measurement.pssMedianKb} " +
                                "pss_p95_kb=${measurement.pssP95Kb}",
                        )
                    }
                }
            }
            val confirmedRegressions = regressionDetails.filterValues {
                it.size >= baselineSpec.regressionQuorum
            }
            assertTrue(
                confirmedRegressions.entries.joinToString("\n") { (identity, details) ->
                    "$identity exceeded 2x in ${details.size}/${baselineSpec.verificationRuns} runs: " +
                        details.joinToString()
                },
                confirmedRegressions.isEmpty(),
            )
        } finally {
            deleteDatabaseAndSidecars()
        }
    }

    private fun measureMatrixCell(
        habitCount: Int,
        widgetCount: Int,
    ): MatrixMeasurement {
        repeat(WARMUP_ROUNDS) { measureSample(habitCount, widgetCount) }
        val samples = List(SAMPLE_ROUNDS) {
            measureSample(habitCount, widgetCount)
        }
        return MatrixMeasurement(
            snapshotMedianNanos = samples.map(Sample::snapshotNanos).percentile(0.50),
            snapshotP95Nanos = samples.map(Sample::snapshotNanos).percentile(0.95),
            renderMedianNanos = samples.map(Sample::renderNanos).percentile(0.50),
            renderP95Nanos = samples.map(Sample::renderNanos).percentile(0.95),
            pssMedianKb = samples.map(Sample::pssKb).percentile(0.50),
            pssP95Kb = samples.map(Sample::pssKb).percentile(0.95),
            queryCount = samples.first().queryCount,
        )
    }

    private fun measureSample(
        habitCount: Int,
        widgetCount: Int,
    ): Sample {
        val operations = mutableListOf<String>()
        val databaseIdentities = mutableSetOf<Int>()
        val gateway = WidgetDatabaseGateway(targetContext) { operation, database ->
            operations += operation
            databaseIdentities += System.identityHashCode(database)
        }
        val liveKinds = (0 until widgetCount).associate { index ->
            WIDGET_ID_BASE + index to WidgetKind.TODAY_LIST
        }
        val snapshotStarted = SystemClock.elapsedRealtimeNanos()
        val timezoneId = ZoneId.systemDefault().id
        val result = gateway.readRefreshSnapshot(liveKinds, NOW, timezoneId)
        val snapshotNanos = SystemClock.elapsedRealtimeNanos() - snapshotStarted
        assertTrue(result.toString(), result is WidgetRefreshSnapshotResult.Success)
        result as WidgetRefreshSnapshotResult.Success
        assertEquals(1, databaseIdentities.size)
        assertEquals(widgetCount, result.projections.size)
        val first = result.projections.getValue(WIDGET_ID_BASE) as WidgetProjectionResult.Today
        assertEquals(habitCount.toLong(), first.projection.total)
        assertEquals(minOf(habitCount, LARGE_CAPACITY), first.projection.items.size)
        assertEquals(maxOf(habitCount - LARGE_CAPACITY, 0).toLong(), first.projection.overflowCount)
        assertTrue(result.projections.values.all { it === first })
        val expectedOperations = expectedSnapshotOperations(habitCount)
        assertEquals(
            "SQL operation set must remain fixed for habits=$habitCount widgets=$widgetCount",
            expectedOperations,
            operations,
        )
        WidgetTodayProjectionCache.publish(
            result.projections,
            result.businessDate,
            timezoneId,
            result.rolloverMinute,
        )
        val refreshRequestsBeforeRender = WidgetTodayProjectionCache.refreshRequestCount()

        val renderStarted = SystemClock.elapsedRealtimeNanos()
        result.projections.forEach { (platformWidgetId, projection) ->
            WidgetRemoteViewsFactory.today(
                targetContext,
                platformWidgetId,
                WidgetSizeClass.LARGE,
                (projection as WidgetProjectionResult.Today).projection,
                compact = false,
            )
        }
        val collections = result.projections.keys.map { platformWidgetId ->
            TodayWidgetCollectionFactory(
                context = targetContext,
                platformWidgetId = platformWidgetId,
                ownsWidget = { true },
            )
        }
        collections.forEach { collection ->
            collection.onDataSetChanged()
            assertEquals(minOf(habitCount, LARGE_CAPACITY), collection.count)
        }
        val operationsBeforeRows = operations.toList()
        collections.forEach { collection ->
            repeat(collection.count) { index -> assertNotNull(collection.getViewAt(index)) }
            collection.onDestroy()
        }
        assertEquals(expectedOperations, operationsBeforeRows)
        assertEquals(expectedOperations, operations)
        assertEquals(refreshRequestsBeforeRender, WidgetTodayProjectionCache.refreshRequestCount())
        val renderNanos = SystemClock.elapsedRealtimeNanos() - renderStarted
        return Sample(
            snapshotNanos = snapshotNanos,
            renderNanos = renderNanos,
            pssKb = Debug.getPss().toLong(),
            queryCount = expectedOperations.size,
        )
    }

    private fun expectedSnapshotOperations(habitCount: Int): List<String> = buildList {
        add("read_widget_refresh_bindings")
        add("read_widget_refresh_rollover_setting")
        add("read_widget_refresh_today_habits")
        if (habitCount > 0) {
            add("read_widget_refresh_today_schedule_versions")
            add("read_widget_refresh_today_pauses")
            add("read_widget_refresh_today_records")
            add("read_widget_refresh_reminder_configs")
            add("read_widget_refresh_reminder_times")
        }
    }

    private fun loadRecordedBaselineSpec(): RecordedBaselineSpec {
        val root = instrumentation.context.assets.open(BASELINE_ASSET).bufferedReader().use {
            JSONObject(it.readText())
        }
        check(root.getInt("schema_version") == 1)
        check(root.getInt("api") == Build.VERSION.SDK_INT)
        check(root.getInt("warmup_rounds") == WARMUP_ROUNDS)
        check(root.getInt("sample_rounds") == SAMPLE_ROUNDS)
        val verificationRuns = root.getInt("verification_runs")
        val regressionQuorum = root.getInt("regression_quorum")
        check(verificationRuns == VERIFICATION_RUNS)
        check(regressionQuorum == REGRESSION_QUORUM)
        check(regressionQuorum in 1..verificationRuns)
        val cells = root.getJSONObject("cells")
        val recordedCells = HABIT_COUNTS.flatMap { habits ->
            WIDGET_COUNTS.map { widgets ->
                val key = MatrixKey(habits, widgets)
                val cell = cells.getJSONObject("${habits}x$widgets")
                key to RecordedBaseline(
                    snapshotP95Nanos = cell.getLong("snapshot_p95_ns"),
                    renderP95Nanos = cell.getLong("render_p95_ns"),
                )
            }
        }.toMap().also { check(it.size == HABIT_COUNTS.size * WIDGET_COUNTS.size) }
        return RecordedBaselineSpec(recordedCells, verificationRuns, regressionQuorum)
    }

    private fun installFixture(habitCount: Int, widgetCount: Int) {
        deleteDatabaseAndSidecars()
        databaseFile.parentFile?.mkdirs()
        instrumentation.context.assets.open("schema_v5.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
        SQLiteDatabase.openDatabase(
            databaseFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        ).use { database ->
            database.beginTransaction()
            try {
                database.execSQL("DELETE FROM widget_bindings")
                database.execSQL(
                    "UPDATE habits SET status = ? WHERE id = 'fixture-habit'",
                    arrayOf(if (habitCount == 0) "archived" else "active"),
                )
                repeat(maxOf(habitCount - 1, 0)) { index ->
                    val habitId = "performance-habit-$index"
                    database.execSQL(
                        "INSERT INTO habits " +
                            "(id,name,record_type,unit,target_value_milli,widget_step_milli," +
                            "color_token,sort_order,status,starts_on,created_at_utc,updated_at_utc) " +
                            "VALUES (?,?,'boolean','done',1000,1000,'green',?,'active'," +
                            "'2026-01-01',?,?)",
                        arrayOf<Any>(habitId, habitId, index + 10, NOW, NOW),
                    )
                    database.execSQL(
                        "INSERT INTO habit_schedule_versions " +
                            "(id,habit_id,kind,weekdays_mask,weekly_target_days," +
                            "daily_target_value_milli,effective_from,effective_until," +
                            "created_at_utc) VALUES (?,?,'weekdays',127,7,1000," +
                            "'2026-01-01',NULL,?)",
                        arrayOf<Any>("performance-schedule-$index", habitId, NOW),
                    )
                }
                repeat(widgetCount) { index ->
                    database.execSQL(
                        "INSERT INTO widget_bindings " +
                            "(platform_widget_id,kind,habit_id,size_class,updated_at_utc) " +
                            "VALUES (?,'today_list',NULL,'large',?)",
                        arrayOf<Any>(WIDGET_ID_BASE + index, NOW + index),
                    )
                }
                database.setTransactionSuccessful()
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun deleteDatabaseAndSidecars() {
        listOf(
            databaseFile,
            File(databaseFile.path + "-wal"),
            File(databaseFile.path + "-shm"),
            File(databaseFile.path + "-journal"),
        ).forEach { file ->
            check(!file.exists() || file.delete()) { "Unable to delete test database file: $file" }
        }
    }

    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)

    private data class Sample(
        val snapshotNanos: Long,
        val renderNanos: Long,
        val pssKb: Long,
        val queryCount: Int,
    )

    private data class MatrixMeasurement(
        val snapshotMedianNanos: Long,
        val snapshotP95Nanos: Long,
        val renderMedianNanos: Long,
        val renderP95Nanos: Long,
        val pssMedianKb: Long,
        val pssP95Kb: Long,
        val queryCount: Int,
    )

    private data class MatrixKey(val habits: Int, val widgets: Int)

    private data class RecordedBaseline(
        val snapshotP95Nanos: Long,
        val renderP95Nanos: Long,
    )

    private data class RecordedBaselineSpec(
        val cells: Map<MatrixKey, RecordedBaseline>,
        val verificationRuns: Int,
        val regressionQuorum: Int,
    )

    private companion object {
        val NOW = Instant.parse("2026-08-11T12:00:00Z").toEpochMilli()
        val HABIT_COUNTS = listOf(0, 1, 50, 51, 500)
        val WIDGET_COUNTS = listOf(1, 10, 50)
        const val WIDGET_ID_BASE = 20_000
        const val LARGE_CAPACITY = 50
        const val WARMUP_ROUNDS = 2
        const val SAMPLE_ROUNDS = 5
        const val VERIFICATION_RUNS = 3
        const val REGRESSION_QUORUM = 2
        const val BASELINE_ASSET = "widget_performance_api36_baseline.json"
    }
}

internal object WidgetPerformanceAuthorization {
    fun isAuthorized(
        optIn: String?,
        fingerprint: String,
        hardware: String,
        product: String,
    ): Boolean {
        if (optIn != "true") return false
        val normalizedFingerprint = fingerprint.lowercase()
        val normalizedHardware = hardware.lowercase()
        val normalizedProduct = product.lowercase()
        val emulatorHardware = normalizedHardware in setOf("goldfish", "ranchu", "cuttlefish")
        val emulatorProduct = normalizedProduct.startsWith("sdk_") ||
            normalizedProduct.contains("emulator") ||
            normalizedProduct.contains("generic")
        val emulatorBuild = normalizedFingerprint.contains("sdk_gphone") ||
            normalizedFingerprint.contains("emulator") ||
            normalizedFingerprint.startsWith("generic")
        return emulatorHardware && emulatorProduct && emulatorBuild
    }
}

private fun List<Long>.percentile(fraction: Double): Long {
    require(isNotEmpty())
    require(fraction in 0.0..1.0)
    val sorted = sorted()
    val index = (ceil(fraction * sorted.size).toInt() - 1).coerceIn(sorted.indices)
    return sorted[index]
}

private fun Long.ms(): String = String.format(Locale.US, "%.3f", this / 1_000_000.0)
