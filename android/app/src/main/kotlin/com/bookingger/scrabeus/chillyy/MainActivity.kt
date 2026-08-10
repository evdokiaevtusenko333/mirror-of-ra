package com.mirrrrros.booker.tree

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import com.google.android.gms.tasks.Tasks
import com.google.firebase.FirebaseApp
import com.google.firebase.installations.FirebaseInstallations
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.TimeUnit

class MainActivity : FlutterActivity() {
    companion object {
        private const val PUSH_INTENT_CHANNEL = "a.b/c"

        init {
            System.loadLibrary("cfx")
        }
    }

    private external fun initializeCollector(context: Context)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        initializeCollector(applicationContext)
        extractSendId(intent)?.let { PushIntentRelay.store(it) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        PushIntentRelay.channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PUSH_INTENT_CHANNEL,
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "m0" -> {
                        result.success(PushIntentRelay.consumePendingSendId())
                    }
                    "m2" -> {
                        InstallReferrerBridge.collect(applicationContext, result)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handlePushIntent(intent, emitToFlutter = true)
    }

    private fun handlePushIntent(intent: Intent?, emitToFlutter: Boolean) {
        val sendId = extractSendId(intent) ?: return
        if (emitToFlutter) {
            PushIntentRelay.emitToFlutter(sendId)
        } else {
            PushIntentRelay.store(sendId)
        }
    }

    private fun extractSendId(intent: Intent?): String? {
        val raw = intent?.getStringExtra("sendid")?.trim().orEmpty()
        return raw.ifEmpty { null }
    }
}

object InstallReferrerBridge {
    private const val LOG_TAG = "InstallReferrerBridge"
    private const val RETRY_DELAY_MS = 1_000L
    private val mainHandler = Handler(Looper.getMainLooper())
    private val pendingResults = mutableListOf<MethodChannel.Result>()
    private var client: InstallReferrerClient? = null
    private var connecting = false
    private var retryScheduled = false
    private var cachedResponse: Map<String, String>? = null

    @JvmStatic
    fun collect(context: Context, result: MethodChannel.Result) {
        Log.i(LOG_TAG, "collect cached=${cachedResponse != null} pending=${pendingResults.size}")
        val cached = cachedResponse
        if (cached != null) {
            result.success(cached)
            return
        }

        pendingResults.add(result)
        if (!connecting && !retryScheduled) {
            connect(context.applicationContext)
        }
    }

    private fun connect(context: Context) {
        Log.i(LOG_TAG, "connect")
        retryScheduled = false
        connecting = true
        closeClient()

        try {
            val nextClient = InstallReferrerClient.newBuilder(context).build()
            client = nextClient
            nextClient.startConnection(object : InstallReferrerStateListener {
                override fun onInstallReferrerSetupFinished(responseCode: Int) {
                    Log.i(LOG_TAG, "setup code=$responseCode")
                    connecting = false
                    when (responseCode) {
                        InstallReferrerClient.InstallReferrerResponse.OK -> {
                            try {
                                val value = nextClient.installReferrer.installReferrer.orEmpty()
                                Log.i(LOG_TAG, "value chars=${value.length}")
                                complete(value, if (value.isEmpty()) "o0" else "o1")
                            } catch (_: Throwable) {
                                scheduleRetry(context)
                            } finally {
                                closeClient()
                            }
                        }
                        InstallReferrerClient.InstallReferrerResponse.SERVICE_UNAVAILABLE -> {
                            closeClient()
                            scheduleRetry(context)
                        }
                        InstallReferrerClient.InstallReferrerResponse.FEATURE_NOT_SUPPORTED -> {
                            closeClient()
                            complete("", "r1")
                        }
                        InstallReferrerClient.InstallReferrerResponse.DEVELOPER_ERROR -> {
                            closeClient()
                            complete("", "r3")
                        }
                        else -> {
                            closeClient()
                            scheduleRetry(context)
                        }
                    }
                }

                override fun onInstallReferrerServiceDisconnected() {
                    Log.w(LOG_TAG, "disconnected")
                    connecting = false
                    closeClient()
                    scheduleRetry(context)
                }
            })
        } catch (_: Throwable) {
            Log.w(LOG_TAG, "connect failed")
            connecting = false
            closeClient()
            scheduleRetry(context)
        }
    }

    private fun scheduleRetry(context: Context) {
        if (pendingResults.isEmpty() || retryScheduled) {
            return
        }
        retryScheduled = true
        Log.i(LOG_TAG, "retry scheduled")
        mainHandler.postDelayed({ connect(context) }, RETRY_DELAY_MS)
    }

    private fun complete(value: String, status: String) {
        Log.i(LOG_TAG, "complete status=$status chars=${value.length}")
        val response = mapOf("value" to value, "status" to "$status:s=c2")
        cachedResponse = response
        val results = pendingResults.toList()
        pendingResults.clear()
        results.forEach { it.success(response) }
    }

    private fun closeClient() {
        try {
            client?.endConnection()
        } catch (_: Throwable) {
        }
        client = null
    }
}

object NativeBridgeValues {
    private fun ensureFirebase(context: Context): Boolean {
        return try {
            val appContext = context.applicationContext
            if (FirebaseApp.getApps(appContext).isEmpty()) {
                FirebaseApp.initializeApp(appContext)
            }
            FirebaseApp.getApps(appContext).isNotEmpty()
        } catch (_: Throwable) {
            false
        }
    }

    @JvmStatic
    fun v0(context: Context, fallback: String): String {
        if (!ensureFirebase(context)) {
            return fallback
        }

        return try {
            Tasks.await(FirebaseInstallations.getInstance().id, 5, TimeUnit.SECONDS)
                ?.trim()
                ?.takeIf { it.isNotEmpty() }
                ?: fallback
        } catch (_: Throwable) {
            fallback
        }
    }

    @JvmStatic
    fun v3(context: Context): String {
        if (!ensureFirebase(context)) {
            return ""
        }

        return try {
            Tasks.await(FirebaseMessaging.getInstance().token, 8, TimeUnit.SECONDS)
                ?.trim()
                .orEmpty()
        } catch (_: Throwable) {
            ""
        }
    }
}
