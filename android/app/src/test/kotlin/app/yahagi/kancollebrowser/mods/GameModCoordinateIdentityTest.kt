package app.yahagi.kancollebrowser.mods

import com.google.gson.JsonParser
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import java.io.File
import java.util.zip.CRC32
import java.util.zip.DeflaterOutputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

class GameModCoordinateIdentityTest {
    @get:Rule val temporary = TemporaryFolder()

    @Test fun invalidBoundShipIsRejectedBeforeChangingAnExistingRepository() {
        val root = temporary.newFolder()
        val repo = GameModRepository(root)
        install(repo, "0001")
        val before = snapshot(root)
        try {
            repo.preflight(archive("0000"), "invalid.zip")
            fail("An invalid coordinate identity was offered for import")
        } catch (error: GameModException) {
            assertEquals("invalid_coordinates", error.code)
        }
        assertFilesUnchanged(root, before)
        assertEquals(repo.status(), GameModRepository(root).status())
    }

    @Test fun everyAcceptedCoordinatePackageMustSurviveReopening() {
        val root = temporary.newFolder()
        val repo = GameModRepository(root)
        val preview = try {
            repo.preflightLibrary(archive("0000"), "library.zip")
        } catch (error: GameModException) {
            assertEquals("invalid_coordinates", error.code)
            null
        }
        if (preview != null) {
            repo.commitLibraryImport(preview["token"] as String, "11111111-1111-4111-8111-111111111111")
        }
        assertEquals(repo.status(), GameModRepository(root).status())
        assertNull(preview)
    }

    @Test fun bothValidBoundariesAndAnImageWithoutCoordinatesRemainReadable() {
        val root = temporary.newFolder()
        val repo = GameModRepository(root)
        install(repo, "0001")
        install(repo, "9999")
        val plain = repo.preflight(archive("0000", coordinates = false), "portrait.zip")
        assertEquals(1, plain["supportedCount"])
        repo.commitImport(plain["token"] as String)
        val reopened = GameModRepository(root)
        assertEquals(repo.status(), reopened.status())
        assertEquals(3, (reopened.status()["packages"] as List<*>).size)
    }

    @Test fun historicalInvalidIndexStillFailsClosedAndLeavesAllFilesAlone() {
        val root = temporary.newFolder()
        val repo = GameModRepository(root)
        install(repo, "0001")
        install(repo, "9999")
        val index = root.resolve("state.json")
        val state = JsonParser.parseString(index.readText()).asJsonObject
        val resources = state.getAsJsonArray("packages")[1].asJsonObject.getAsJsonArray("resources")
        val coordinate = resources.single { it.asJsonObject["kind"].asString == "coordinates" }.asJsonObject
        coordinate.addProperty("coordinateShipId", "0")
        coordinate.addProperty("path", "coordinates/ship/0")
        coordinate.addProperty("groupId", "ship:0000")
        index.writeText(state.toString())
        val before = snapshot(root)

        try {
            GameModRepository(root)
            fail("Damaged historical index was silently accepted")
        } catch (error: GameModException) {
            assertEquals("storage_error", error.code)
        }
        assertFilesUnchanged(root, before)
    }

    private fun install(repo: GameModRepository, id: String) {
        val preview = repo.preflight(archive(id), "$id.zip")
        assertEquals(2, preview["supportedCount"])
        repo.commitImport(preview["token"] as String)
    }

    private fun snapshot(root: File) = root.walkTopDown().filter { it.isFile }
        .associate { it.relativeTo(root).invariantSeparatorsPath to it.readBytes() }

    private fun assertFilesUnchanged(root: File, before: Map<String, ByteArray>) {
        val after = snapshot(root)
        assertEquals(before.keys, after.keys)
        before.forEach { (name, bytes) -> assertArrayEquals(name, bytes, after.getValue(name)) }
    }

    private fun archive(id: String, coordinates: Boolean = true) = ByteArrayOutputStream().apply {
        ZipOutputStream(this).use { zip ->
            zip.putNextEntry(ZipEntry("kcs2/resources/ship/full/${id}_demo.png"))
            zip.write(pixel())
            zip.closeEntry()
            if (coordinates) {
                zip.putNextEntry(ZipEntry("kcs/resources/swf/ships/demo.config.json"))
                zip.write("""{"api_mst_shipgraph":{"api_boko_n":[1,2]}}""".toByteArray())
                zip.closeEntry()
            }
        }
    }.toByteArray().inputStream()

    private fun pixel(): ByteArray {
        val bytes = ByteArrayOutputStream()
        val output = DataOutputStream(bytes)
        output.write(byteArrayOf(-119, 80, 78, 71, 13, 10, 26, 10))
        fun chunk(type: String, payload: ByteArray) {
            val data = type.toByteArray(Charsets.US_ASCII) + payload
            output.writeInt(payload.size)
            output.write(data)
            output.writeInt(CRC32().apply { update(data) }.value.toInt())
        }
        chunk("IHDR", byteArrayOf(0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0))
        val compressed = ByteArrayOutputStream()
        DeflaterOutputStream(compressed).use { it.write(byteArrayOf(0, 0, 0, 0, -1)) }
        chunk("IDAT", compressed.toByteArray())
        chunk("IEND", byteArrayOf())
        return bytes.toByteArray()
    }
}
