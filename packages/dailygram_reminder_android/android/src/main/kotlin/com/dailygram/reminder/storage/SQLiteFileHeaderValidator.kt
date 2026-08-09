package com.dailygram.reminder.storage

import java.io.InputStream

internal object SQLiteFileHeaderValidator {
    private val expectedHeader = "SQLite format 3\u0000".toByteArray(Charsets.US_ASCII)

    fun isValid(input: InputStream): Boolean {
        val actual = ByteArray(expectedHeader.size)
        var offset = 0
        while (offset < actual.size) {
            val bytesRead = input.read(actual, offset, actual.size - offset)
            if (bytesRead < 0) return false
            if (bytesRead == 0) {
                val nextByte = input.read()
                if (nextByte < 0) return false
                actual[offset++] = nextByte.toByte()
            } else {
                offset += bytesRead
            }
        }
        return actual.contentEquals(expectedHeader)
    }
}
