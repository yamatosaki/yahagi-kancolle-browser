package app.yahagi.kancollebrowser.browser

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.util.concurrent.atomic.AtomicInteger

class ManifestChecksumRefreshTest {
    @get:Rule val directory = TemporaryFolder()

    private val original = "https://w17k.kancolle-server.com/kcs2/resources/a.png?version=1"
    private val healthy = "https://w17k.kancolle-server.com/kcs2/resources/b.png?version=1"
    private val urls = listOf(original, healthy)
    private val lengths = listOf(1L, 1L)

    private fun withDamage(operation: (GameResourceDownloadCoordinator, GameResourceCacheEngine, AtomicInteger) -> Unit) {
        val root = directory.newFolder()
        val calls = AtomicInteger()
        val store = GameResourceCacheStore(root, GameResourceCacheIndex(root.resolve("index.json")), 1000L)
        val engine = GameResourceCacheEngine(store, GameResourceFetcher { url, _, _ ->
            calls.incrementAndGet()
            GameResourceFetchResult(200, "OK", mapOf("Content-Length" to "1"),
                byteArrayOf(if (url == original) 1 else 2))
        }) { GameResourceCacheMode.FULL }
        val coordinator = GameResourceDownloadCoordinator(engine, { GameResourceCacheMode.FULL }, directory.newFile())
        try {
            urls.forEach { engine.fetch(it)?.discard() }
            coordinator.setManifest("full", urls, 2L, lengths)
            val entry = engine.entries().single { it.key == original }
            root.resolve("files/${entry.fileName}").writeBytes(byteArrayOf(9))
            operation(coordinator, engine, calls)
        } finally {
            coordinator.dispose()
        }
    }

    @Test
    fun `reapplying metadata cannot erase known damage and normal download repairs only that file`() {
        withDamage { coordinator, engine, calls ->
            assertEquals(1, coordinator.checkIntegrity().damagedCount)
            repeat(2) {
                coordinator.setManifest("full", urls, 2L, lengths)
                val status = coordinator.status()
                assertEquals(1, status.damagedCount)
                assertEquals(1L, status.cachedBytes)
                assertEquals(GameResourceDownloadState.IDLE, status.state)
            }
            assertEquals(2, calls.get())
            assertTrue(coordinator.startDownload())
            val deadline = System.nanoTime() + 5_000_000_000L
            while (coordinator.status().state == GameResourceDownloadState.DOWNLOADING &&
                System.nanoTime() < deadline) Thread.sleep(10)
            assertEquals(GameResourceDownloadState.COMPLETE, coordinator.status().state)
            assertEquals(3, calls.get())
            assertEquals(GameResourceInspectionState.VALID, engine.inspect(original, 1L).state)
        }
    }

    @Test
    fun `a prepared manifest cannot clear a later integrity failure`() {
        withDamage { coordinator, _, _ ->
            val prepared = coordinator.prepareManifest("full", urls, 2L, lengths)
            try {
                assertEquals(1, coordinator.checkIntegrity().damagedCount)
                coordinator.applyPreparedManifest(prepared)
                assertEquals(1, coordinator.status().damagedCount)
                assertEquals(1L, coordinator.status().cachedBytes)
            } finally {
                coordinator.discardPreparedManifest(prepared)
            }
        }
    }

    @Test
    fun `a real game repair is recognized when replacing the manifest`() {
        withDamage { coordinator, engine, calls ->
            assertEquals(1, coordinator.checkIntegrity().damagedCount)
            engine.fetch(original)?.discard()
            coordinator.setManifest("full", urls, 2L, lengths)
            assertEquals(0, coordinator.status().damagedCount)
            assertEquals(2L, coordinator.status().cachedBytes)
            assertEquals(GameResourceDownloadState.COMPLETE, coordinator.status().state)
            assertEquals(3, calls.get())
        }
    }

    @Test
    fun `damage outside the replacement manifest is not counted`() {
        withDamage { coordinator, _, calls ->
            assertEquals(1, coordinator.checkIntegrity().damagedCount)
            coordinator.setManifest("full", listOf(healthy), 1L, listOf(1L))
            assertEquals(0, coordinator.status().damagedCount)
            assertEquals(1L, coordinator.status().cachedBytes)
            assertEquals(GameResourceDownloadState.COMPLETE, coordinator.status().state)
            assertEquals(2, calls.get())
        }
    }
}
