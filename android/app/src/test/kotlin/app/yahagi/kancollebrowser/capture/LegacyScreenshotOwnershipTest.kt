package app.yahagi.kancollebrowser.capture

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.FileOutputStream

class LegacyScreenshotOwnershipTest {
    @get:Rule val directory = TemporaryFolder()
    private val oldImage = byteArrayOf(1, 2, 3)
    private val newImage = byteArrayOf(4, 5)

    @Test
    fun `a same-name original survives both a normal request and cancellation`() {
        for (cancelled in listOf(false, true)) {
            val file = directory.newFile().apply { writeBytes(oldImage) }
            var writes = 0
            var discards = 0
            val result = runCatching {
                writeLegacyScreenshotExport(file, "synthetic.png", { discards++ }) {
                    writes++
                    FileOutputStream(file).use { it.write(newImage) }
                    check(!cancelled) { "synthetic cancellation" }
                }
            }
            assertTrue(file.isFile)
            assertArrayEquals(oldImage, file.readBytes())
            assertTrue(result.exceptionOrNull() is IllegalStateException)
            assertEquals(0, writes)
            assertEquals(0, discards)
        }
    }

    @Test
    fun `a new screenshot remains readable until the caller explicitly discards it`() {
        val file = directory.root.resolve("fresh.png")
        var discards = 0
        val saved = writeLegacyScreenshotExport(file, "fresh.png", { discards++ }) {
            FileOutputStream(file).use { it.write(newImage) }
        }
        assertEquals("fresh.png", saved.value)
        assertArrayEquals(newImage, file.readBytes())
        assertEquals(0, discards)
        saved.discard()
        assertFalse(file.exists())
        assertEquals(1, discards)
    }

    @Test
    fun `a failed fresh write cleans up its own output and preserves the original exception`() {
        val file = directory.root.resolve("failed.png")
        val result = runCatching {
            writeLegacyScreenshotExport(file, "failed.png", { error("scan cleanup failure") }) {
                FileOutputStream(file).use { it.write(newImage) }
                error("synthetic encoding failure")
            }
        }
        assertFalse(file.exists())
        assertEquals("synthetic encoding failure", result.exceptionOrNull()?.message)
        assertEquals("scan cleanup failure", result.exceptionOrNull()?.suppressed?.single()?.message)
    }
}
