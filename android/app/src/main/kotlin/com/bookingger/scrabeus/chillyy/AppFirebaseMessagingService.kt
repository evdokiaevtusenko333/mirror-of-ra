package com.bookingger.scrabeus.chillyy

import android.app.ActivityManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class AppFirebaseMessagingService : FirebaseMessagingService() {
    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        super.onMessageReceived(remoteMessage)

        val data = remoteMessage.data
        if (data.isEmpty()) {
            return
        }

        val sendId = extractSendId(data)
        if (isBootstrapDelivery(data)) {
            return
        }

        if (sendId.isNullOrEmpty()) {
            return
        }

        if (isAppInForeground()) {
            return
        }

        showNotification(remoteMessage, sendId)
    }

    private fun showNotification(remoteMessage: RemoteMessage, sendId: String) {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra("sendid", sendId)
        }

        var pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            pendingFlags = pendingFlags or PendingIntent.FLAG_IMMUTABLE
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            sendId.hashCode(),
            intent,
            pendingFlags,
        )

        var title = remoteMessage.notification?.title?.trim().orEmpty()
        var body = remoteMessage.notification?.body?.trim().orEmpty()
        if (title.isEmpty()) {
            title = applicationInfo.loadLabel(packageManager).toString()
        }

        val notificationManager =
            getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_DEFAULT,
            )
            notificationManager.createNotificationChannel(channel)
        }

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(pendingIntent)
            .build()

        notificationManager.notify(sendId.hashCode(), notification)
    }

    private fun isAppInForeground(): Boolean {
        val activityManager =
            getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return false
        val packageName = packageName
        return activityManager.runningAppProcesses?.any { process ->
            process.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND &&
                process.processName == packageName
        } == true
    }

    private fun extractSendId(data: Map<String, String>): String? {
        for (key in SEND_ID_KEYS) {
            val value = data[key]?.trim().orEmpty()
            if (value.isNotEmpty()) {
                return value
            }
        }
        return null
    }

    private fun isBootstrapDelivery(data: Map<String, String>): Boolean {
        if (!extractSendId(data).isNullOrEmpty()) {
            return false
        }

        val deliveryKind = data["y0t"]?.trim().orEmpty().lowercase()
        if (deliveryKind == "b0") {
            return true
        }

        val sessionRef = data["x9p"]?.trim().orEmpty()
        if (sessionRef.isEmpty()) {
            return false
        }

        return LAUNCH_URL_KEYS.any { key ->
            data[key]?.trim().orEmpty().isNotEmpty()
        }
    }

    companion object {
        private const val CHANNEL_ID = "c0"
        private const val CHANNEL_NAME = "Book of Scarab"

        private val SEND_ID_KEYS = listOf("sendid", "sendId", "send_id")
        private val LAUNCH_URL_KEYS = listOf(
            "y0a",
            "y0b",
            "y0c",
            "y0d",
            "y0e",
            "y0f",
            "y0g",
        )
    }
}
