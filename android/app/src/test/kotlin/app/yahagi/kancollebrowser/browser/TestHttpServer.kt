package app.yahagi.kancollebrowser.browser

import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.nio.charset.StandardCharsets
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * A tiny HTTP server for JVM tests. `com.sun.net.httpserver` is not on the
 * Android unit-test compile classpath, so this uses plain ServerSocket.
 */
internal class TestHttpServer {
    private val serverSocket = ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"))
    private val stopped = CountDownLatch(1)
    private val active = mutableSetOf<Socket>()
    private val thread = Thread { serve() }

    val port: Int = serverSocket.localPort

    /** path prefix -> (handler). Handler returns bytes and status code. */
    val handlers = mutableMapOf<String, Pair<(String) -> ByteArray, Int>>()
    val hits = java.util.concurrent.ConcurrentHashMap<String, Int>()
    val responseHeaders = mutableMapOf<String, Map<String, String>>()

    /** When true, hold accepted connections until stop or timeout. */
    @Volatile
    var hang: Boolean = false

    fun start() {
        thread.isDaemon = true
        thread.start()
    }

    fun stop() {
        serverSocket.close()
        stopped.countDown()
        val connections = synchronized(active) { active.toList() }
        connections.forEach { it.close() }
    }

    private fun serve() {
        while (!serverSocket.isClosed) {
            val socket = try {
                serverSocket.accept()
            } catch (e: Exception) {
                return
            }
            synchronized(active) {
                if (serverSocket.isClosed) {
                    socket.close()
                    return
                }
                active.add(socket)
            }
            Thread {
                try {
                    socket.soTimeout = 10_000
                    handle(socket)
                } catch (e: Exception) {
                    // Ignore client errors in tests.
                } finally {
                    synchronized(active) { active.remove(socket) }
                    try {
                        socket.close()
                    } catch (e: Exception) {
                        // Ignore.
                    }
                }
            }.start()
        }
    }

    private fun handle(socket: java.net.Socket) {
        if (hang) {
            // Keep the socket open without responding until the client times out.
            stopped.await(60, TimeUnit.SECONDS)
            return
        }
        val input = socket.getInputStream().bufferedReader(StandardCharsets.UTF_8)
        val requestLine = input.readLine() ?: return
        val parts = requestLine.split(" ")
        val path = if (parts.size >= 2) parts[1] else "/"
        // Consume headers.
        while (true) {
            val line = input.readLine() ?: break
            if (line.isEmpty()) break
        }

        val entry = handlers.entries.firstOrNull { path.startsWith(it.key) }
        val pair = entry?.value ?: Pair<(String) -> ByteArray, Int>({ ByteArray(0) }, 404)
        val handler = pair.first
        val status = pair.second
        hits.merge(entry?.key ?: "/unmatched", 1, Int::plus)
        val body = handler(path)
        val head = "HTTP/1.1 $status OK\r\n" +
            "Content-Length: ${body.size}\r\n" +
            "Connection: close\r\n" +
            responseHeaders[entry?.key].orEmpty().entries.joinToString("") { "${it.key}: ${it.value}\r\n" } +
            "\r\n"
        socket.getOutputStream().use { it.write(head.toByteArray(StandardCharsets.US_ASCII) + body) }
    }
}
