package app.yahagi.kancollebrowser.notification

import java.util.UUID
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class NotificationBatchRetryTest {
    private val manual = ImmediateNotificationAlert(
        "repair:1:manual:9000", "repair:1", "repair", 1000L, 9000L, "done", "body",
    )
    private val complete = NotificationAlarm(
        "expedition_2", "expedition:2", "expedition", "complete", true, 1500L, "done", "body",
    )
    private val preempt = complete.copy(
        key = "expedition_2_preempt", stage = "preempt", removeTaskOnFire = false,
        triggerTimeEpochMs = 1200L, deadlineEpochMs = 1500L,
    )
    private val batch = NativeNotificationSnapshot(
        schemaVersion = 1, updatedAtEpochMs = 1000L, memberId = 1L, sessionId = "first",
        alarms = listOf(complete), ongoingItems = emptyList(), immediateAlerts = listOf(manual),
        presentation = NotificationPresentation(true, true, true, true, true, true, false),
    )
    private val receipt = DeliveredNotificationAlert(
        manual.taskId, manual.deadlineEpochMs, "complete", NotificationDelivery.notificationIdForImmediate(manual),
    )

    private fun retry(previous: NativeNotificationSnapshot, desired: NativeNotificationSnapshot, now: Long) =
        NotificationSnapshotReconciliation.beforeApply(
            NotificationSnapshotCodec.fromJson(NotificationSnapshotCodec.toJson(previous)), desired, now,
        )

    @Test
    fun `retry re-registers the failed alarm without resending an accepted one-shot`() {
        val previous = NotificationSnapshotRecovery.afterDeliveryResults(
            batch, setOf(complete.key), emptySet(),
        ).copy(deliveredAlerts = listOf(receipt))
        val retried = retry(previous, batch, 1100L)
        assertEquals(listOf(complete), NotificationSnapshotDiff.between(previous, retried).upsert)
        assertTrue(retried.immediateAlerts.isEmpty())
        assertEquals(listOf(receipt), retried.deliveredAlerts)
    }

    @Test
    fun `a failed one-shot is still eligible after a sibling succeeded`() {
        val failed = manual.copy(key = "repair:2:manual:9000", taskId = "repair:2")
        val desired = batch.copy(immediateAlerts = listOf(manual, failed))
        val previous = NotificationSnapshotRecovery.afterDeliveryResults(
            desired, emptySet(), setOf(failed.key),
        ).copy(deliveredAlerts = listOf(receipt))
        assertEquals(listOf(failed), retry(previous, desired, 2000L).immediateAlerts)
        assertEquals(
            listOf(failed.copy(deliveryAttempts = 1)),
            retry(previous, batch.copy(immediateAlerts = emptyList()), 2000L).immediateAlerts,
        )
    }

    @Test
    fun `a delivered completion during backoff cannot be armed again by the original batch`() {
        val desired = batch.copy(alarms = listOf(preempt, complete), immediateAlerts = emptyList())
        val previous = NotificationSnapshotTransitions.onAlarmFired(
            desired, complete.key, complete.taskId, complete.stage,
        ).copy(deliveredAlerts = listOf(DeliveredNotificationAlert(
            complete.taskId, 1500L, complete.stage, NotificationDelivery.notificationIdForAlarm(desired, complete),
        )))
        val retried = retry(previous, desired, 2000L)
        assertTrue(retried.alarms.isEmpty())
        assertTrue(NotificationSnapshotDiff.between(previous, retried).upsert.isEmpty())
    }

    @Test
    fun `a delivered preempt suppresses only the consumed preempt and keeps completion`() {
        val desired = batch.copy(alarms = listOf(preempt, complete), immediateAlerts = emptyList())
        val previous = NotificationSnapshotTransitions.onAlarmFired(
            desired, preempt.key, preempt.taskId, preempt.stage,
        ).copy(deliveredAlerts = listOf(DeliveredNotificationAlert(
            preempt.taskId, 1500L, preempt.stage, NotificationDelivery.notificationIdForAlarm(desired, preempt),
        )))
        assertEquals(listOf(complete), retry(previous, desired, 1300L).alarms)
        val rescheduled = desired.copy(alarms = listOf(preempt.copy(triggerTimeEpochMs = 1400L), complete))
        assertEquals(rescheduled.alarms, retry(previous, rescheduled, 1300L).alarms)
    }

    @Test
    fun `a different deadline, session or preempt receipt cannot suppress a new completion`() {
        val previous = batch.copy(immediateAlerts = emptyList(), deliveredAlerts = listOf(receipt))
        val later = manual.copy(key = "repair:1:manual:9100", deadlineEpochMs = 9100L)
        val next = batch.copy(immediateAlerts = listOf(later))
        assertEquals(listOf(later), retry(previous, next, 2000L).immediateAlerts)
        assertEquals(listOf(manual), retry(previous, batch.copy(sessionId = "second"), 2000L).immediateAlerts)
        val warned = previous.copy(deliveredAlerts = listOf(receipt.copy(stage = "preempt")))
        assertEquals(listOf(manual), retry(warned, batch, 2000L).immediateAlerts)
    }

    @Test
    fun `ship alerts without task ids stay distinct even with a shared timestamp and numeric id`() {
        val first = ImmediateNotificationAlert(
            key = "new-ship:Aa", type = "newShip", occurredAtEpochMs = 1000L, title = "ship", body = "body",
        )
        val second = first.copy(key = "new-ship:BB")
        val id = NotificationDelivery.notificationIdForImmediate(first)
        assertEquals(id, NotificationDelivery.notificationIdForImmediate(second))
        val previous = batch.copy(immediateAlerts = emptyList(), deliveredAlerts = listOf(
            DeliveredNotificationAlert("immediate:" + UUID.nameUUIDFromBytes(first.key.toByteArray()), 1000L, "complete", id),
        ))
        val next = batch.copy(immediateAlerts = listOf(first, second))
        assertEquals(listOf(second), retry(previous, next, 2000L).immediateAlerts)
    }
}
