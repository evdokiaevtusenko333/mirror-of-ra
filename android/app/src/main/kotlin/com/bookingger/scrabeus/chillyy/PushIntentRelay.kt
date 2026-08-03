package com.bookingger.scrabeus.chillyy

import io.flutter.plugin.common.MethodChannel

object PushIntentRelay {
    @Volatile
    var channel: MethodChannel? = null

    @Volatile
    var pendingSendId: String? = null

    fun store(sendId: String?) {
        val clean = sendId?.trim().orEmpty()
        if (clean.isEmpty()) {
            return
        }
        pendingSendId = clean
    }

    fun consumePendingSendId(): String? {
        val value = pendingSendId
        pendingSendId = null
        return value
    }

    fun emitToFlutter(sendId: String?) {
        val clean = sendId?.trim().orEmpty()
        if (clean.isEmpty()) {
            return
        }
        store(clean)
        channel?.invokeMethod("m1", mapOf("sendid" to clean))
    }
}
