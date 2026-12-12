package app.yahagi.kancollebrowser.browser

import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TestHttpServerIsolationTest {
    @Test
    fun testServerBindsToIpv4LoopbackOnly() {
        val server = TestHttpServer()
        try {
            val field = TestHttpServer::class.java.getDeclaredField("serverSocket")
            field.isAccessible = true
            val listener = field.get(server) as ServerSocket
            assertEquals("127.0.0.1", listener.inetAddress.hostAddress)
        } finally {
            server.stop()
        }
    }

    @Test
    fun stopClosesAnAcceptedConnectionEvenWhileItsHandlerIsBlocked() {
        val server = TestHttpServer()
        val entered = CountDownLatch(1)
        val release = CountDownLatch(1)
        server.handlers["/waiting"] = Pair({
            entered.countDown()
            release.await(10, TimeUnit.SECONDS)
            ByteArray(0)
        }, 200)
        server.start()
        try {
            Socket("127.0.0.1", server.port).use { client ->
                client.soTimeout = 2000
                client.getOutputStream().write("GET /waiting HTTP/1.0\r\n\r\n".toByteArray())
                assertTrue(entered.await(3, TimeUnit.SECONDS))
                server.stop()
                assertEquals(-1, client.getInputStream().read())
            }
        } finally {
            release.countDown()
            server.stop()
        }
    }
}
