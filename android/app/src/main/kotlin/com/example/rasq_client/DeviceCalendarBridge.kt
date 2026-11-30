package com.example.rasq_client

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.ContentValues
import android.content.pm.PackageManager
import android.provider.CalendarContract.Calendars
import android.provider.CalendarContract.Events
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

internal class DeviceCalendarBridge(private val activity: Activity, messenger: BinaryMessenger) {
    companion object {
        private const val PERMISSION_REQUEST = 46801
        private val permissions = arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR)
        private val validId = Regex("[a-z0-9]{20}")
    }

    private val channel = MethodChannel(messenger, "rasq/device_calendar")
    private var pending: Pair<MethodCall, MethodChannel.Result>? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    fun detach() {
        channel.setMethodCallHandler(null)
        pending?.second?.error("calendar_unavailable", null, null)
        pending = null
    }

    private fun permitted() = permissions.all {
        activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in setOf("add", "update", "remove")) {
            result.notImplemented()
            return
        }
        if (permitted()) {
            perform(call, result)
        } else if (pending == null) {
            pending = call to result
            activity.requestPermissions(permissions, PERMISSION_REQUEST)
        } else {
            result.error("calendar_permission", null, null)
        }
    }

    fun onRequestPermissionsResult(requestCode: Int): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        val (call, result) = pending ?: return true
        pending = null
        if (permitted()) perform(call, result)
        else result.error("calendar_permission", null, null)
        return true
    }

    private fun perform(call: MethodCall, result: MethodChannel.Result) {
        val planId = call.argument<String>("id")
        if (planId == null || !validId.matches(planId)) {
            result.error("calendar_unavailable", null, null)
            return
        }
        try {
            val marker = "RASQ plan: $planId"
            val id = call.argument<String>("eventId")?.toLongOrNull()
            val resolver = activity.contentResolver
            val owned = id?.let { ownedEvent(it, marker) }
            when (call.method) {
                "remove" -> {
                    if (owned != null) resolver.delete(owned, null, null)
                    result.success(null)
                }
                "update" -> {
                    val uri = checkNotNull(owned)
                    check(resolver.update(uri, eventValues(call), null, null) == 1)
                    result.success(id.toString())
                }
                else -> result.success(add(call, marker))
            }
        } catch (_: SecurityException) {
            result.error("calendar_permission", null, null)
        } catch (_: RuntimeException) {
            result.error("calendar_unavailable", null, null)
        }
    }

    private fun ownedEvent(id: Long, marker: String): android.net.Uri? {
        val uri = ContentUris.withAppendedId(Events.CONTENT_URI, id)
        val owned = activity.contentResolver.query(uri, arrayOf(Events.DESCRIPTION), null, null, null)?.use { cursor ->
            cursor.moveToFirst() && cursor.getString(0)?.lineSequence()?.lastOrNull() == marker
        } ?: false
        return uri.takeIf { owned }
    }

    private fun writableCalendar(): Long? {
        activity.contentResolver.query(
            Calendars.CONTENT_URI, arrayOf(Calendars._ID, Calendars.IS_PRIMARY),
            "${Calendars.VISIBLE} = 1 AND ${Calendars.CALENDAR_ACCESS_LEVEL} >= ?",
            arrayOf(Calendars.CAL_ACCESS_CONTRIBUTOR.toString()), "${Calendars._ID} ASC"
        )?.use { cursor ->
            var first: Long? = null
            while (cursor.moveToNext()) {
                val id = cursor.getLong(0)
                if (cursor.getInt(1) == 1) return id
                if (first == null) first = id
            }
            return first
        }
        return null
    }

    private fun add(call: MethodCall, marker: String): String {
        val resolver = activity.contentResolver
        resolver.query(
            Events.CONTENT_URI, arrayOf(Events._ID),
            "${Events.DELETED} = 0 AND ${Events.DESCRIPTION} LIKE ?", arrayOf("%$marker"), null
        )?.use { cursor ->
            if (cursor.moveToFirst()) return cursor.getLong(0).toString()
        }
        val calendar = checkNotNull(writableCalendar())
        val values = eventValues(call).apply {
            put(Events.CALENDAR_ID, calendar)
            put(Events.DESCRIPTION, listOfNotNull(call.argument<String>("link"), marker).joinToString("\n"))
        }
        val event = checkNotNull(resolver.insert(Events.CONTENT_URI, values))
        return ContentUris.parseId(event).toString()
    }

    private fun eventValues(call: MethodCall) = ContentValues().apply {
        val start = checkNotNull(call.argument<Number>("start")).toLong()
        val end = checkNotNull(call.argument<Number>("end")).toLong()
        check(end > start)
        put(Events.TITLE, call.argument<String>("title"))
        put(Events.DTSTART, start)
        put(Events.DTEND, end)
        put(Events.EVENT_TIMEZONE, TimeZone.getDefault().id)
    }
}
