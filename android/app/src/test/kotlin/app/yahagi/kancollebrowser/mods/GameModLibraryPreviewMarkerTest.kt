package app.yahagi.kancollebrowser.mods

import com.google.gson.JsonParser
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.util.UUID

class GameModLibraryPreviewMarkerTest {
    @get:Rule val temporary = TemporaryFolder()

    @Test fun olderPreviewCannotReplaceANewlyAcceptedIdentity() {
        val root = temporary.newFolder()
        val marker = addPack(root, "Alpha")
        val library = GameModLibrary(GameModFileLibraryStore(root), temporary.newFolder())
        val older = library.scan()
        val current = library.acceptScan(library.scan().token).single()
        assertNotEquals(older.items.single()["id"], current.id)
        val expected = marker.readText()
        val before = library.status()

        rejectChanged(library, older)

        assertEquals(expected, marker.readText())
        assertEquals(before, library.status())
        assertEquals(current.id, library.acceptScan(library.scan().token).single().id)
    }

    @Test fun changedIdentityIsPreservedBeforeAnyPackageInTheBatchIsWritten() {
        val root = temporary.newFolder()
        val marker = addPack(root, "Beta")
        val library = GameModLibrary(GameModFileLibraryStore(root), temporary.newFolder())
        library.acceptScan(library.scan().token).single()
        val other = addPack(root, "Alpha")
        val preview = library.scan()
        val before = library.status()
        val edited = JsonParser.parseString(marker.readText()).asJsonObject.apply {
            addProperty("id", UUID.randomUUID().toString())
        }.toString()
        marker.writeText(edited)

        rejectChanged(library, preview)

        assertEquals(edited, marker.readText())
        assertFalse(other.exists())
        assertEquals(before, library.status())
    }

    @Test fun deletedMarkerIsNotRecreatedByAnOldPreview() {
        val root = temporary.newFolder()
        val marker = addPack(root, "Alpha")
        val library = GameModLibrary(GameModFileLibraryStore(root), temporary.newFolder())
        val current = library.acceptScan(library.scan().token).single()
        val preview = library.scan()
        assertTrue(marker.delete())

        rejectChanged(library, preview)

        assertFalse(marker.exists())
        assertEquals(current.id, library.acceptScan(library.scan().token).single().id)
        assertTrue(marker.isFile)
    }

    @Test fun changeWhileCreatingMediaMarkerDoesNotGetOverwritten() {
        val root = temporary.newFolder()
        val marker = addPack(root, "Alpha")
        val files = GameModFileLibraryStore(root)
        val store = object : GameModLibraryStore by files {
            override fun createMediaMarker(packageDirectory: String) {
                files.createMediaMarker(packageDirectory)
                marker.writeText("new owner")
            }
        }
        val library = GameModLibrary(store, temporary.newFolder())
        val preview = library.scan()

        rejectChanged(library, preview)

        assertEquals("new owner", marker.readText())
        assertEquals(0, library.status()["packageCount"])
    }

    @Test fun skippedPackagesAreNotRecheckedAndOtherPackagesCanBeImported() {
        val root = temporary.newFolder()
        val marker = addPack(root, "Alpha")
        addPack(root, "Beta")
        val library = GameModLibrary(GameModFileLibraryStore(root), temporary.newFolder())
        val preview = library.scan()
        val skip = preview.items.single { it["path"] == "Alpha" }["id"] as String
        marker.writeText("changed after preview")

        assertEquals("Beta", library.acceptScan(preview.token, setOf(skip)).single().path)
        assertEquals("changed after preview", marker.readText())
    }

    private fun rejectChanged(library: GameModLibrary, preview: GameModLibraryScan) {
        try {
            library.acceptScan(preview.token)
            fail("Changed package marker was accepted")
        } catch (error: GameModException) {
            assertEquals("library_changed", error.code)
        }
    }

    private fun addPack(root: File, name: String): File {
        val pack = root.resolve(name)
        val resource = pack.resolve("text/text/demo.json")
        assertTrue(resource.parentFile!!.mkdirs())
        resource.writeText("""{"label":"$name"}""")
        return pack.resolve(".yahagi-package.json")
    }
}
