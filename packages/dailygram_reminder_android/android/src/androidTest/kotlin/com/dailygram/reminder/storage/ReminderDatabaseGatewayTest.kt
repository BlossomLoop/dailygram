package com.dailygram.reminder.storage

import android.content.ContentValues
import android.content.Intent
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.test.InstrumentationTestCase
import io.flutter.util.PathUtils
import java.io.File
import java.io.RandomAccessFile
import java.security.MessageDigest

@Suppress("DEPRECATION")
class ReminderDatabaseGatewayTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)

    override fun setUp() {
        super.setUp()
        deleteDatabaseAndSidecars()
    }

    override fun tearDown() {
        deleteDatabaseAndSidecars()
        super.tearDown()
    }

    fun testProductionDatabasePathMatchesFlutterApplicationDocumentsDirectory() {
        val flutterDatabaseFile = File(
            PathUtils.getDataDirectory(targetContext),
            DatabaseContract.DATABASE_FILE_NAME,
        )

        assertEquals(
            flutterDatabaseFile.canonicalPath,
            DatabaseContract.databaseFile(targetContext).canonicalPath,
        )
    }

    fun testInvalidHeaderFailsBeforeSQLiteOpenAndPreservesMainAndSidecars() {
        databaseFile.parentFile?.mkdirs()
        val files = listOf(
            databaseFile to "not-a-sqlite-header".toByteArray(),
            sidecar("-wal") to sentinelBytes("invalid-header-wal"),
            sidecar("-shm") to sentinelBytes("invalid-header-shm"),
            sidecar("-journal") to sentinelBytes("invalid-header-journal"),
        )
        files.forEach { (file, bytes) -> file.writeBytes(bytes) }

        val error = runCatching {
            ReminderDatabaseGateway(targetContext).verifyReady()
        }.exceptionOrNull()

        assertTrue(error is ReminderDatabaseException)
        assertEquals(
            ReminderDatabaseErrorCode.SCHEMA_CORRUPT,
            (error as ReminderDatabaseException).code,
        )
        files.forEach { (file, expected) ->
            assertTrue(file.isFile)
            assertTrue(expected.contentEquals(file.readBytes()))
        }
    }

    fun testCompatibleDatabaseCompletesReadOnlyPreflightBeforeOpeningReadWriteWal() {
        installFixture("schema_v5.sqlite")
        val beforeHash = sha256(databaseFile)
        assertEquals("delete", journalMode())
        assertNoSidecars()

        ReminderDatabaseGateway(targetContext).readDue(0)

        assertEquals("wal", journalMode())
        assertFalse(beforeHash == sha256(databaseFile))
    }

    fun testRealCurrentSchemaEnablesRequiredConnectionSettings() {
        installFixture("schema_v5.sqlite")

        val diagnostics = ReminderDatabaseGateway(targetContext).verifyReady()

        assertEquals(DatabaseContract.SCHEMA_VERSION, diagnostics.userVersion)
        assertEquals(DatabaseContract.SCHEMA_VERSION, diagnostics.schemaVersion)
        assertEquals(DatabaseContract.SCHEMA_VERSION, diagnostics.minimumReaderVersion)
        assertEquals("wal", diagnostics.journalMode.lowercase())
        assertTrue(diagnostics.foreignKeysEnabled)
        assertEquals(3000, diagnostics.busyTimeoutMillis)
    }

    fun testSchemaAndMinimumReaderMustBothEqualCurrentSchema() {
        val current = DatabaseContract.SCHEMA_VERSION
        listOf(
            Triple(current - 1, current - 1, current - 1),
            Triple(current, current, current - 1),
            Triple(current, current - 1, current),
            Triple(current + 1, current + 1, current + 1),
        ).forEach { (userVersion, schemaVersion, minimumReaderVersion) ->
            deleteDatabaseAndSidecars()
            createMalformedMetadataDatabase(userVersion, schemaVersion, minimumReaderVersion)

            val error = runCatching {
                ReminderDatabaseGateway(targetContext).verifyReady()
            }.exceptionOrNull()

            assertTrue(error is ReminderDatabaseException)
            assertEquals(
                ReminderDatabaseErrorCode.SCHEMA_INCOMPATIBLE,
                (error as ReminderDatabaseException).code,
            )
        }
    }

    fun testMetadataIntegerOverflowCannotMasqueradeAsSchemaThree() {
        createOverflowMetadataDatabase()
        val beforeHash = sha256(databaseFile)
        assertNoSidecars()

        val error = runCatching {
            ReminderDatabaseGateway(targetContext).verifyReady()
        }.exceptionOrNull()

        assertTrue(error is ReminderDatabaseException)
        assertEquals(
            ReminderDatabaseErrorCode.SCHEMA_INCOMPATIBLE,
            (error as ReminderDatabaseException).code,
        )
        assertEquals(beforeHash, sha256(databaseFile))
        assertNoSidecars()
    }

    fun testFutureFixtureFailsClosedBeforeWalOrBusinessWrite() {
        installFixture("future_schema.sqlite")
        val beforeHash = sha256(databaseFile)
        val beforeRow = projectionSnapshot("fixture-notification")
        assertNoSidecars()

        val error = runCatching {
            ReminderDatabaseGateway(targetContext).markFired(
                id = "fixture-notification",
                scheduleRevision = 1,
                updatedAtUtc = 2070003600000,
            )
        }.exceptionOrNull()

        assertTrue(error is ReminderDatabaseException)
        assertEquals(
            ReminderDatabaseErrorCode.SCHEMA_INCOMPATIBLE,
            (error as ReminderDatabaseException).code,
        )
        assertEquals(beforeHash, sha256(databaseFile))
        assertEquals(beforeRow, projectionSnapshot("fixture-notification"))
        assertNoSidecars()
    }

    fun testSnapshotBeginsBeforeValidationAndConcurrentSchemaWriteFailsClosed() {
        installFixture("schema_v5.sqlite")
        var operationRan = false
        val access = ValidatedDatabaseAccess(
            targetContext,
            snapshotTransactionObserver = { snapshotDatabase ->
                assertTrue(snapshotDatabase.inTransaction())
                SQLiteDatabase.openDatabase(
                    databaseFile.path,
                    null,
                    SQLiteDatabase.OPEN_READWRITE,
                ).use { writer ->
                    writer.execSQL(
                        "PRAGMA user_version = ${DatabaseContract.SCHEMA_VERSION + 1}",
                    )
                }
            },
        )

        val error = runCatching {
            access.readOnlySnapshot { _, _ -> operationRan = true }
        }.exceptionOrNull()

        assertTrue(error is ReminderDatabaseException)
        assertEquals(
            ReminderDatabaseErrorCode.DATABASE_BUSY,
            (error as ReminderDatabaseException).code,
        )
        assertFalse(operationRan)
        SQLiteDatabase.openDatabase(
            databaseFile.path,
            null,
            SQLiteDatabase.OPEN_READONLY,
        ).use { database ->
            database.rawQuery("PRAGMA user_version", null).use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals(DatabaseContract.SCHEMA_VERSION, cursor.getInt(0))
            }
        }
    }

    fun testCorruptDatabaseNeverDeletesOrRepairsAnyDatabaseFile() {
        val operations = listOf<Pair<String, (ReminderDatabaseGateway) -> Unit>>(
            "verify" to { gateway -> gateway.verifyReady() },
            "read" to { gateway -> gateway.readDue(0) },
            "mutate" to { gateway -> gateway.markFired("corrupt", 1, 0) },
            "system-read" to { gateway -> gateway.readSystemRecoveryFuture(0) },
            "system-mutate" to { gateway ->
                gateway.recordSystemRecovery(SystemRecoveryEvent.BOOT, emptyList(), 0)
            },
        )
        operations.forEach { (operationName, operation) ->
            deleteDatabaseAndSidecars()
            databaseFile.parentFile?.mkdirs()
            val files = listOf(
                databaseFile to "corrupt-main-database".toByteArray(),
                sidecar("-wal") to sentinelBytes("preserve-existing-wal"),
                sidecar("-shm") to sentinelBytes("preserve-existing-shm"),
                sidecar("-journal") to sentinelBytes("preserve-existing-journal"),
            )
            files.forEach { (file, bytes) -> file.writeBytes(bytes) }

            val error = runCatching {
                operation(ReminderDatabaseGateway(targetContext))
            }.exceptionOrNull()

            assertTrue("$operationName should fail closed", error is ReminderDatabaseException)
            assertEquals(
                "$operationName mapped an unexpected corruption cause: " +
                    "${(error as ReminderDatabaseException).cause}",
                ReminderDatabaseErrorCode.SCHEMA_CORRUPT,
                error.code,
            )
            files.forEach { (file, expectedBytes) ->
                assertTrue("$operationName removed ${file.name}", file.isFile)
                assertTrue(
                    "$operationName changed ${file.name}",
                    expectedBytes.contentEquals(file.readBytes()),
                )
            }
        }
    }

    fun testValidHeaderCorruptionInvokesHandlerWithoutDeletingDatabaseFiles() {
        val corruptions = listOf<Pair<String, () -> Unit>>(
            "open-time" to {
                forceRollbackJournalHeader()
                overwriteDatabaseByte(offset = 16, value = 0)
            },
            "query-time" to {
                forceRollbackJournalHeader()
                overwriteDatabaseByte(
                    offset = (SCHEMA_METADATA_ROOT_PAGE - 1) * SQLITE_PAGE_SIZE,
                    value = 0x7f,
                )
            },
        )
        val operations = listOf<Pair<String, (ReminderDatabaseGateway) -> Unit>>(
            "verify" to { gateway -> gateway.verifyReady() },
            "read" to { gateway -> gateway.readDue(0) },
            "mutate" to { gateway -> gateway.markFired("corrupt", 1, 0) },
            "system-read" to { gateway -> gateway.readSystemRecoveryFuture(0) },
            "system-mutate" to { gateway ->
                gateway.recordSystemRecovery(SystemRecoveryEvent.BOOT, emptyList(), 0)
            },
        )
        corruptions.forEach { (corruptionName, corrupt) ->
            operations.forEach { (operationName, operation) ->
                deleteDatabaseAndSidecars()
                installFixture("schema_v5.sqlite")
                corrupt()
                val preservedFiles = listOf(
                    databaseFile to databaseFile.readBytes(),
                    sidecar("-wal") to sentinelBytes("preserve-existing-wal"),
                    sidecar("-journal") to sentinelBytes("preserve-existing-journal"),
                )
                preservedFiles.drop(1).forEach { (file, bytes) -> file.writeBytes(bytes) }
                val sharedMemoryFile = sidecar("-shm")
                sharedMemoryFile.writeBytes(ByteArray(SQLITE_SHM_SIZE))
                val sharedMemorySize = sharedMemoryFile.length()
                var corruptionCallbacks = 0

                val error = runCatching {
                    operation(
                        ReminderDatabaseGateway(targetContext) {
                            corruptionCallbacks++
                        },
                    )
                }.exceptionOrNull()

                val caseName = "$corruptionName/$operationName"
                assertTrue("$caseName should fail closed", error is ReminderDatabaseException)
                assertEquals(
                    "$caseName returned the wrong error",
                    ReminderDatabaseErrorCode.SCHEMA_CORRUPT,
                    (error as ReminderDatabaseException).code,
                )
                assertTrue(
                    "$caseName did not invoke the corruption handler",
                    corruptionCallbacks > 0,
                )
                preservedFiles.forEach { (file, expectedBytes) ->
                    assertTrue("$caseName removed ${file.name}", file.isFile)
                    assertTrue(
                        "$caseName changed ${file.name}",
                        expectedBytes.contentEquals(file.readBytes()),
                    )
                }
                assertTrue("$caseName removed ${sharedMemoryFile.name}", sharedMemoryFile.isFile)
                assertEquals(
                    "$caseName truncated ${sharedMemoryFile.name}",
                    sharedMemorySize,
                    sharedMemoryFile.length(),
                )
            }
        }
    }

    fun testRealSchemaFiredCasOnlyWritesAuthorizedColumns() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "fires", revision = 2, terminalReason = null)
        insertProjection(id = "revision", revision = 2)
        insertProjection(id = "status", revision = 2, status = "cancel_pending")
        val beforePayload = projectionValue("fires", "payload")

        val gateway = ReminderDatabaseGateway(targetContext)
        assertEquals(
            ReminderProjectionMutationResult.Applied,
            gateway.markFired("fires", 2, 2070003600000),
        )
        assertEquals(
            ReminderProjectionMutationResult.NotApplied,
            gateway.markFired("fires", 2, 2070003600001),
        )
        assertEquals(
            ReminderProjectionMutationResult.NotApplied,
            gateway.markFired("revision", 1, 2070003600000),
        )
        assertEquals(
            ReminderProjectionMutationResult.NotApplied,
            gateway.markFired("status", 2, 2070003600000),
        )

        assertEquals("fired", projectionValue("fires", "status"))
        assertNull(projectionValue("fires", "terminal_reason"))
        assertEquals(beforePayload, projectionValue("fires", "payload"))
        assertEquals("scheduled", projectionValue("revision", "status"))
        assertEquals("cancel_pending", projectionValue("status", "status"))
    }

    fun testSuppressionAllowlistAndExistingTerminalRowsStayClosedNoOps() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "permission", revision = 1)
        insertProjection(id = "channel", revision = 1)
        insertProjection(id = "stale", revision = 1, status = "suppressed", terminalReason = "stale")
        insertProjection(
            id = "superseded",
            revision = 1,
            status = "suppressed",
            terminalReason = "superseded",
        )
        val staleBefore = projectionSnapshot("stale")
        val supersededBefore = projectionSnapshot("superseded")

        val gateway = ReminderDatabaseGateway(targetContext)
        assertEquals(
            ReminderProjectionMutationResult.Applied,
            gateway.suppress("permission", 1, ReminderSuppressionReason.PERMISSION_BLOCKED, 2070003600000),
        )
        assertEquals(
            ReminderProjectionMutationResult.Applied,
            gateway.suppress("channel", 1, ReminderSuppressionReason.CHANNEL_BLOCKED, 2070003600000),
        )
        listOf("permission", "channel", "stale", "superseded").forEach { id ->
            assertEquals(
                ReminderProjectionMutationResult.NotApplied,
                gateway.markFired(id, 1, 2070003600001),
            )
        }

        assertEquals("permission_blocked", projectionValue("permission", "terminal_reason"))
        assertEquals("channel_blocked", projectionValue("channel", "terminal_reason"))
        assertEquals(staleBefore, projectionSnapshot("stale"))
        assertEquals(supersededBefore, projectionSnapshot("superseded"))
    }

    fun testDueAndFutureUseTheirExactProjectionShapes() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "valid", revision = 1)

        val gateway = ReminderDatabaseGateway(targetContext)
        val due = gateway.readDue(2070003600000).single()
        assertEquals("valid", due.id)
        assertEquals(
            "habit-valid",
            (due.payload as HabitReminderNotificationPayload).habitId,
        )
        val future = gateway.readFuture(2069999999999).single()
        assertEquals("valid", future.id)
        assertEquals(2070000000000, future.fireAtUtc)
        assertEquals("valid", (future.payload as HabitReminderNotificationPayload).id)
    }

    fun testSystemRecoveryFutureExcludesNowAndParsesEveryPayloadBeforeReturning() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "at-now", revision = 1, fireAtUtc = 2070000000000)
        insertProjection(id = "future", revision = 2, fireAtUtc = 2070000000001)
        insertProjection(id = "planned", revision = 1, status = "planned", fireAtUtc = 2070000000002)

        val future = ReminderDatabaseGateway(targetContext)
            .readSystemRecoveryFuture(2070000000000)
            .single()

        assertEquals("future", future.id)
        assertEquals(payload("future", 2), future.payloadJson)
        updateWithoutSchemaChecks("future", "payload", "{}")
        val error = runCatching {
            ReminderDatabaseGateway(targetContext)
                .readSystemRecoveryFuture(2070000000000)
        }.exceptionOrNull()
        assertTrue(error is ReminderContractException)
        assertEquals("scheduled", projectionValue("future", "status"))
    }

    fun testRecoveryRecordDemotesFailuresAndAdvancesGenerationAtomically() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "failed", revision = 3, fireAtUtc = 2070000000001)

        val gateway = ReminderDatabaseGateway(targetContext)
        val generation = gateway.recordSystemRecovery(
            event = SystemRecoveryEvent.BOOT,
            failed = listOf(ReminderProjectionIdentity("failed", 3)),
            nowUtc = 2070000000100,
        )

        assertEquals(1L, generation)
        assertEquals("planned", projectionValue("failed", "status"))
        assertNull(projectionValue("failed", "scheduled_mode"))
        assertEquals(
            listOf("boot", "2070000000100", "1"),
            runtimeSnapshot(),
        )
    }

    fun testRecoveryAcceptsZeroFailedItemsAndAdvancesGeneration() {
        installFixture("schema_v5.sqlite")

        val generation = ReminderDatabaseGateway(targetContext).recordSystemRecovery(
            event = SystemRecoveryEvent.TIME_CHANGED,
            failed = emptyList(),
            nowUtc = 2070000000150,
        )

        assertEquals(1L, generation)
        assertEquals(
            listOf("time_changed", "2070000000150", "1"),
            runtimeSnapshot(),
        )
    }

    fun testRecoveryAcceptsExactlyOneHundredTwentyEightFailedItems() {
        installFixture("schema_v5.sqlite")
        val failed = List(128) { index ->
            val id = "boundary-$index"
            insertProjection(id = id, revision = 1)
            ReminderProjectionIdentity(id, 1)
        }

        val generation = ReminderDatabaseGateway(targetContext).recordSystemRecovery(
            event = SystemRecoveryEvent.TIMEZONE_CHANGED,
            failed = failed,
            nowUtc = 2070000000175,
        )

        assertEquals(1L, generation)
        assertEquals(128, projectionStatusCount("planned", "boundary-%"))
        assertEquals(
            listOf("timezone_changed", "2070000000175", "1"),
            runtimeSnapshot(),
        )
    }

    fun testGenericAdvanceDoesNotRecordPackageRecoveryEvent() {
        installFixture("schema_v5.sqlite")
        setRuntimeRecovery("boot", 2070000000100, generation = 4)

        val generation = ReminderDatabaseGateway(targetContext).advanceSystemGeneration()

        assertEquals(5L, generation)
        assertEquals(listOf("boot", "2070000000100", "5"), runtimeSnapshot())
    }

    fun testRecoveryRejectsFailedResetAndCasConflictWithoutPartialWrites() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "first", revision = 1)
        insertProjection(id = "conflict", revision = 1)
        val firstBefore = projectionSnapshot("first")
        val runtimeBefore = runtimeSnapshot()

        val failedReset = runCatching {
            ReminderDatabaseGateway(targetContext).recordSystemRecovery(
                event = SystemRecoveryEvent.TIME_CHANGED,
                failed = listOf(
                    ReminderProjectionIdentity("first", 1),
                    ReminderProjectionIdentity("conflict", 2),
                ),
                nowUtc = 2070000000200,
            )
        }.exceptionOrNull()
        assertTrue(failedReset is ReminderDatabaseException)
        assertEquals(
            ReminderDatabaseErrorCode.GENERATION_CONFLICT,
            (failedReset as ReminderDatabaseException).code,
        )
        assertEquals(firstBefore, projectionSnapshot("first"))
        assertEquals(runtimeBefore, runtimeSnapshot())

        installGenerationConflictTrigger()
        val casConflict = runCatching {
            ReminderDatabaseGateway(targetContext).recordSystemRecovery(
                event = SystemRecoveryEvent.TIMEZONE_CHANGED,
                failed = listOf(ReminderProjectionIdentity("first", 1)),
                nowUtc = 2070000000300,
            )
        }.exceptionOrNull()
        assertTrue(casConflict is ReminderDatabaseException)
        assertEquals(
            ReminderDatabaseErrorCode.GENERATION_CONFLICT,
            (casConflict as ReminderDatabaseException).code,
        )
        assertEquals(firstBefore, projectionSnapshot("first"))
        assertEquals(runtimeBefore, runtimeSnapshot())
    }

    fun testRecoveryRejectsDuplicateCapacityAndOverflowWithoutWriting() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "duplicate", revision = 1)
        val before = projectionSnapshot("duplicate")
        val duplicate = ReminderProjectionIdentity("duplicate", 1)
        listOf(
            listOf(duplicate, duplicate),
            List(129) { index -> ReminderProjectionIdentity("item-$index", 1) },
        ).forEach { failed ->
            val error = runCatching {
                ReminderDatabaseGateway(targetContext).recordSystemRecovery(
                    SystemRecoveryEvent.EXACT_ALARM_PERMISSION_CHANGED,
                    failed,
                    2070000000400,
                )
            }.exceptionOrNull()
            assertTrue(error is ReminderContractException)
            assertEquals(before, projectionSnapshot("duplicate"))
            assertEquals(listOf(null, null, "0"), runtimeSnapshot())
        }

        setRuntimeRecovery(null, null, generation = Long.MAX_VALUE)
        listOf<() -> Unit>(
            {
                ReminderDatabaseGateway(targetContext).recordSystemRecovery(
                    SystemRecoveryEvent.BOOT,
                    emptyList(),
                    2070000000500,
                )
            },
            { ReminderDatabaseGateway(targetContext).advanceSystemGeneration() },
        ).forEach { operation ->
            val error = runCatching(operation).exceptionOrNull()
            assertTrue(error is ReminderContractException)
            assertEquals(listOf(null, null, Long.MAX_VALUE.toString()), runtimeSnapshot())
        }
    }

    fun testRecoveryBusyIsDistinctAndDoesNotWrite() {
        installFixture("schema_v5.sqlite")
        val marker = File(targetContext.filesDir, "database-lock-ready")
        marker.delete()
        targetContext.startService(lockServiceIntent(DatabaseLockService.ACTION_ACQUIRE))
        awaitMarker(marker, expectedExists = true)
        try {
            val error = runCatching {
                ReminderDatabaseGateway(targetContext).recordSystemRecovery(
                    SystemRecoveryEvent.BOOT,
                    emptyList(),
                    2070000000600,
                )
            }.exceptionOrNull()
            assertTrue(error is ReminderDatabaseException)
            assertEquals(
                ReminderDatabaseErrorCode.DATABASE_BUSY,
                (error as ReminderDatabaseException).code,
            )
        } finally {
            targetContext.startService(lockServiceIntent(DatabaseLockService.ACTION_RELEASE))
            awaitMarker(marker, expectedExists = false)
        }
        assertEquals(listOf(null, null, "0"), runtimeSnapshot())
    }

    fun testReadDueRejectsCorruptProjectionWithoutWriting() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "valid", revision = 1)
        updateWithoutSchemaChecks("valid", "owner_type", "anniversary")
        val before = projectionSnapshot("valid")

        val error = runCatching {
            ReminderDatabaseGateway(targetContext).readDue(2070003600000)
        }.exceptionOrNull()

        assertTrue(error is ReminderContractException)
        assertEquals(ContractViolationCode.INVALID_VALUE, (error as ReminderContractException).code)
        assertEquals(before, projectionSnapshot("valid"))
    }

    fun testReadDueRejectsOutOfRangeIntegersWithoutWriting() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "overflow", revision = 1)
        updateLongWithoutSchemaChecks("overflow", "sequence", 4294967296L)
        updateLongWithoutSchemaChecks("overflow", "payload_version", 4294967297L)
        val before = projectionSnapshot("overflow")

        val error = runCatching {
            ReminderDatabaseGateway(targetContext).readDue(2070003600000)
        }.exceptionOrNull()

        assertTrue(error is ReminderContractException)
        assertEquals(ContractViolationCode.INVALID_VALUE, (error as ReminderContractException).code)
        assertEquals(before, projectionSnapshot("overflow"))
    }

    fun testReadDueRejectsSQLiteTypeCoercionWithoutWriting() {
        listOf(
            Triple("real-sequence", "field_type_integer", { id: String ->
                updateDoubleWithoutSchemaChecks(id, "sequence", 0.5)
            }),
            Triple("real-fire", "field_type_integer", { id: String ->
                updateDoubleWithoutSchemaChecks(id, "fire_at_utc", 2070000000000.5)
            }),
            Triple("real-revision", "field_type_integer", { id: String ->
                updateDoubleWithoutSchemaChecks(id, "schedule_revision", 1.5)
            }),
            Triple("blob-payload", "field_type_string", { id: String ->
                updateBlobWithoutSchemaChecks(id, "payload", payload(id, 1).toByteArray())
            }),
        ).forEach { (id, expectedWireCode, corrupt) ->
            deleteDatabaseAndSidecars()
            installFixture("schema_v5.sqlite")
            insertProjection(id = id, revision = 1)
            corrupt(id)
            val error = runCatching {
                ReminderDatabaseGateway(targetContext).readDue(2070003600000).single()
            }.exceptionOrNull()
            assertTrue(error is ReminderContractException)
            assertEquals(expectedWireCode, (error as ReminderContractException).code.wireCode)
            assertEquals("scheduled", projectionValue(id, "status"))
        }
    }

    fun testRealBusyLockMapsToDatabaseBusyWithoutBusinessWrite() {
        installFixture("schema_v5.sqlite")
        insertProjection(id = "busy", revision = 1)
        ReminderDatabaseGateway(targetContext).verifyReady()
        val before = projectionSnapshot("busy")
        val marker = File(targetContext.filesDir, "database-lock-ready")
        marker.delete()
        targetContext.startService(lockServiceIntent(DatabaseLockService.ACTION_ACQUIRE))
        awaitMarker(marker, expectedExists = true)
        try {
            val error = runCatching {
                ReminderDatabaseGateway(targetContext).markFired("busy", 1, 2070003600000)
            }.exceptionOrNull()
            assertTrue(error is ReminderDatabaseException)
            assertEquals(
                ReminderDatabaseErrorCode.DATABASE_BUSY,
                (error as ReminderDatabaseException).code,
            )
        } finally {
            targetContext.startService(lockServiceIntent(DatabaseLockService.ACTION_RELEASE))
            awaitMarker(marker, expectedExists = false)
        }
        assertEquals(before, projectionSnapshot("busy"))
    }

    private fun lockServiceIntent(action: String): Intent =
        Intent(targetContext, DatabaseLockService::class.java).setAction(action)

    private fun awaitMarker(marker: File, expectedExists: Boolean) {
        repeat(40) {
            if (marker.exists() == expectedExists) return
            Thread.sleep(50)
        }
        fail("Database lock service did not reach expected state: $expectedExists")
    }

    private fun installFixture(assetName: String) {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open(assetName).use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
    }

    private fun journalMode(): String =
        SQLiteDatabase.openDatabase(
            databaseFile.path,
            null,
            SQLiteDatabase.OPEN_READONLY,
        ).use { database ->
            database.rawQuery("PRAGMA journal_mode", null).use { cursor ->
                check(cursor.moveToFirst())
                cursor.getString(0).lowercase()
            }
        }

    private fun overwriteDatabaseByte(offset: Int, value: Int) {
        RandomAccessFile(databaseFile, "rw").use { file ->
            file.seek(offset.toLong())
            file.write(value)
        }
    }

    private fun forceRollbackJournalHeader() {
        overwriteDatabaseByte(offset = 18, value = 1)
        overwriteDatabaseByte(offset = 19, value = 1)
    }

    private fun createMalformedMetadataDatabase(
        userVersion: Int,
        schemaVersion: Int,
        minimumReaderVersion: Int,
    ) {
        databaseFile.parentFile?.mkdirs()
        SQLiteDatabase.openOrCreateDatabase(databaseFile, null).use { database ->
            database.rawQuery("PRAGMA journal_mode = DELETE", null).use { cursor ->
                check(cursor.moveToFirst())
            }
            database.execSQL("PRAGMA user_version = $userVersion")
            database.execSQL(
                "CREATE TABLE schema_metadata (singleton_id INTEGER PRIMARY KEY, " +
                    "schema_version INTEGER NOT NULL, minimum_reader_version INTEGER NOT NULL)",
            )
            database.execSQL(
                "INSERT INTO schema_metadata VALUES (1, ?, ?)",
                arrayOf(schemaVersion, minimumReaderVersion),
            )
        }
    }

    private fun createOverflowMetadataDatabase() {
        databaseFile.parentFile?.mkdirs()
        SQLiteDatabase.openOrCreateDatabase(databaseFile, null).use { database ->
            database.rawQuery("PRAGMA journal_mode = DELETE", null).use { cursor ->
                check(cursor.moveToFirst())
            }
            database.execSQL("PRAGMA user_version = 3")
            database.execSQL(
                "CREATE TABLE schema_metadata (singleton_id INTEGER PRIMARY KEY, " +
                    "schema_version INTEGER NOT NULL, minimum_reader_version INTEGER NOT NULL)",
            )
            database.execSQL(
                "INSERT INTO schema_metadata VALUES (1, 4294967299, 4294967299)",
            )
        }
    }

    private fun insertProjection(
        id: String,
        revision: Long,
        status: String = "scheduled",
        terminalReason: String? = null,
        fireAtUtc: Long = 2070000000000,
    ) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            val values = ContentValues().apply {
                put("id", id)
                put("owner_type", "habit")
                put("owner_id", "habit-$id")
                put("source_time_id", "time-$id")
                put("business_date", "2035-08-05")
                put("fire_at_utc", fireAtUtc)
                put("expires_at_utc", 2070007200000)
                put("kind", "primary")
                put("sequence", 0)
                put("status", status)
                put("schedule_revision", revision)
                put("terminal_reason", terminalReason)
                put("scheduled_mode", if (status == "scheduled") "ordinary" else null)
                put("payload_version", 1)
                put("payload", payload(id, revision))
                put("updated_at_utc", 2070000000000)
            }
            check(database.insertOrThrow("scheduled_notifications", null, values) != -1L)
        }
    }

    private fun updateWithoutSchemaChecks(id: String, column: String, value: String) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            database.execSQL("PRAGMA ignore_check_constraints = ON")
            val values = ContentValues().apply { put(column, value) }
            check(database.update("scheduled_notifications", values, "id = ?", arrayOf(id)) == 1)
        }
    }

    private fun updateLongWithoutSchemaChecks(id: String, column: String, value: Long) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            database.execSQL("PRAGMA ignore_check_constraints = ON")
            val values = ContentValues().apply { put(column, value) }
            check(database.update("scheduled_notifications", values, "id = ?", arrayOf(id)) == 1)
        }
    }

    private fun updateDoubleWithoutSchemaChecks(id: String, column: String, value: Double) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            database.execSQL("PRAGMA ignore_check_constraints = ON")
            val values = ContentValues().apply { put(column, value) }
            check(database.update("scheduled_notifications", values, "id = ?", arrayOf(id)) == 1)
        }
    }

    private fun updateBlobWithoutSchemaChecks(id: String, column: String, value: ByteArray) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            database.execSQL("PRAGMA ignore_check_constraints = ON")
            val values = ContentValues().apply { put(column, value) }
            check(database.update("scheduled_notifications", values, "id = ?", arrayOf(id)) == 1)
        }
    }

    private fun payload(id: String, revision: Long): String =
        """{"id":"$id","habit_id":"habit-$id","habit_name":"Exercise","kind":"primary","business_date":"2035-08-05","payload_version":1,"schedule_revision":$revision}"""

    private fun runtimeSnapshot(): List<String?> =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use { database ->
            database.query(
                "reminder_runtime_state",
                arrayOf("last_recovery_event", "last_recovery_at_utc", "requested_generation"),
                "singleton_id = 1",
                null,
                null,
                null,
                null,
            ).use { cursor ->
                check(cursor.moveToFirst())
                (0 until cursor.columnCount).map { index ->
                    if (cursor.isNull(index)) null else cursor.getString(index)
                }
            }
        }

    private fun setRuntimeRecovery(event: String?, atUtc: Long?, generation: Long) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            val values = ContentValues().apply {
                put("last_recovery_event", event)
                if (atUtc == null) putNull("last_recovery_at_utc") else put("last_recovery_at_utc", atUtc)
                put("requested_generation", generation)
            }
            check(database.update("reminder_runtime_state", values, "singleton_id = 1", null) == 1)
        }
    }

    private fun installGenerationConflictTrigger() {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            database.execSQL(
                "CREATE TRIGGER force_generation_conflict " +
                    "AFTER UPDATE OF status ON scheduled_notifications BEGIN " +
                    "UPDATE reminder_runtime_state SET requested_generation = " +
                    "requested_generation + 1 WHERE singleton_id = 1; END",
            )
        }
    }

    private fun projectionSnapshot(id: String): List<String?> =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use { database ->
            database.query(
                "scheduled_notifications",
                arrayOf("id", "status", "schedule_revision", "terminal_reason", "payload", "updated_at_utc"),
                "id = ?",
                arrayOf(id),
                null,
                null,
                null,
            ).use { cursor ->
                check(cursor.moveToFirst())
                (0 until cursor.columnCount).map { index ->
                    if (cursor.isNull(index)) null else cursor.getString(index)
                }
            }
        }

    private fun projectionValue(id: String, column: String): String? =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use { database ->
            database.query(
                "scheduled_notifications",
                arrayOf(column),
                "id = ?",
                arrayOf(id),
                null,
                null,
                null,
            ).use { cursor ->
                check(cursor.moveToFirst())
                if (cursor.isNull(0)) null else cursor.getString(0)
            }
        }

    private fun projectionStatusCount(status: String, idPattern: String): Int =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use { database ->
            database.rawQuery(
                "SELECT COUNT(*) FROM scheduled_notifications WHERE status = ? AND id LIKE ?",
                arrayOf(status, idPattern),
            ).use { cursor ->
                check(cursor.moveToFirst())
                cursor.getInt(0)
            }
        }

    private fun deleteDatabaseAndSidecars() {
        databaseFile.delete()
        listOf("-wal", "-shm", "-journal").forEach { sidecar(it).delete() }
    }

    private fun assertNoSidecars() {
        assertFalse(sidecar("-wal").exists())
        assertFalse(sidecar("-shm").exists())
        assertFalse(sidecar("-journal").exists())
    }

    private fun sidecar(suffix: String): File = File(databaseFile.path + suffix)

    private fun sentinelBytes(label: String): ByteArray = byteArrayOf(0, 0, 0, 0) + label.toByteArray()

    private fun sha256(file: File): String =
        MessageDigest.getInstance("SHA-256")
            .digest(file.readBytes())
            .joinToString("") { "%02x".format(it) }

    private companion object {
        const val SQLITE_PAGE_SIZE = 4096
        const val SQLITE_SHM_SIZE = 32768
        const val SCHEMA_METADATA_ROOT_PAGE = 18
    }
}
