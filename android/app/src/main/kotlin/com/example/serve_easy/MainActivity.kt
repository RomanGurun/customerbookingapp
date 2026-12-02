package com.example.serve_easy

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
  private companion object {
    const val KEYCHAIN_CHANNEL = "com.serveeasy/keychain"
    const val LOCATION_CHANNEL = "com.serveeasy/location"
    const val LOCATION_EVENTS_CHANNEL = "com.serveeasy/location_updates"
    const val NOTIFICATIONS_CHANNEL = "com.serveeasy/notifications"
    const val EVENTS_CHANNEL = "com.serveeasy/events"

    const val REQ_LOCATION = 1001
    const val REQ_NOTIFICATIONS = 1002

    const val NOTIF_CHANNEL_ID = "serveeasy_booking_updates"
    const val NOTIF_CHANNEL_NAME = "Booking Updates"
    const val KEY_NOTIF_REQUESTED = "notif_requested"

    const val KEYSTORE_ALIAS = "com.serveeasy.jwt.key"
    const val PREFS_NAME = "serveeasy_secure_prefs"
    const val KEY_CIPHER = "jwt_cipher"
    const val KEY_IV = "jwt_iv"
  }

  private val mainHandler = Handler(Looper.getMainLooper())
  private var eventSink: EventChannel.EventSink? = null
  private val pendingEvents = mutableListOf<Map<String, Any?>>()

  private var locationSink: EventChannel.EventSink? = null
  private var locationListener: LocationListener? = null
  private var oneShotListener: LocationListener? = null
  private var oneShotTimeout: Runnable? = null
  private var oneShotCancellation: CancellationSignal? = null

  private val pendingPermissionCallbacks = mutableListOf<(Boolean) -> Unit>()
  private val pendingNotificationCallbacks = mutableListOf<(Boolean) -> Unit>()
  private var notificationSequence = 1000
  private var memoryTokenFallback: String? = null
  private var isInForeground = false

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    ensureNotificationChannel()
    val messenger = flutterEngine.dartExecutor.binaryMessenger

    MethodChannel(messenger, KEYCHAIN_CHANNEL).setMethodCallHandler { call, result ->
      when (call.method) {
        "saveToken" -> {
          val token = call.argument<String>("token")
          if (token.isNullOrEmpty()) {
            result.error("KEYCHAIN_ERROR", "A non-empty token is required", null)
          } else {
            try {
              saveEncryptedToken(token)
              result.success(null)
            } catch (e: Exception) {
              result.error("KEYCHAIN_ERROR", "Could not save token: ${e.message}", null)
            }
          }
        }
        "readToken" -> {
          try {
            result.success(readEncryptedToken())
          } catch (e: Exception) {
            result.error("KEYCHAIN_ERROR", "Could not read token: ${e.message}", null)
          }
        }
        "deleteToken" -> {
          try {
            deleteEncryptedToken()
            result.success(null)
          } catch (e: Exception) {
            result.error("KEYCHAIN_ERROR", "Could not delete token: ${e.message}", null)
          }
        }
        else -> result.notImplemented()
      }
    }

    MethodChannel(messenger, LOCATION_CHANNEL).setMethodCallHandler { call, result ->
      when (call.method) {
        "currentLocation" -> fetchCurrentLocation(result)
        "startUpdates" -> ensureLocationPermission { granted ->
          if (granted) {
            startLocationUpdates()
            result.success(null)
          } else {
            result.error(
              "PERMISSION_DENIED",
              "Location access is disabled. Enable it in Settings.",
              null,
            )
          }
        }
        "stopUpdates" -> {
          stopLocationUpdates()
          result.success(null)
        }
        "authorizationStatus" -> {
          result.success(if (hasLocationPermission()) "authorizedWhenInUse" else "denied")
        }
        else -> result.notImplemented()
      }
    }

    EventChannel(messenger, LOCATION_EVENTS_CHANNEL).setStreamHandler(
      object : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
          locationSink = events
          ensureLocationPermission { granted ->
            if (granted) {
              startLocationUpdates()
            } else {
              locationSink?.error(
                "PERMISSION_DENIED",
                "Location access is disabled. Enable it in Settings.",
                null,
              )
            }
          }
        }

        override fun onCancel(arguments: Any?) {
          locationSink = null
          stopLocationUpdates()
        }
      },
    )

    MethodChannel(messenger, NOTIFICATIONS_CHANNEL).setMethodCallHandler { call, result ->
      when (call.method) {
        "requestPermission" -> requestNotificationPermission(result)
        "getStatus" -> result.success(notificationStatusString())
        "openSettings" -> {
          openAppNotificationSettings()
          result.success(null)
        }
        "showNotification" -> showLocalNotification(call.arguments, result)
        else -> result.notImplemented()
      }
    }

    EventChannel(messenger, EVENTS_CHANNEL).setStreamHandler(
      object : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
          eventSink = events
          flushPendingEvents()
        }

        override fun onCancel(arguments: Any?) {
          eventSink = null
        }
      },
    )

    handleIncomingIntent(intent)
  }

  override fun onResume() {
    super.onResume()
    isInForeground = true
  }

  override fun onPause() {
    isInForeground = false
    super.onPause()
  }

  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    handleIncomingIntent(intent)
  }

  override fun onDestroy() {
    stopLocationUpdates()
    cancelOneShotLocation()
    super.onDestroy()
  }

  // MARK: - Keystore encrypted token persistence

  private fun prefs() = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

  private fun getOrCreateSecretKey(): SecretKey {
    val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
    val existing = keyStore.getKey(KEYSTORE_ALIAS, null) as? SecretKey
    if (existing != null) return existing

    val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
    val spec = KeyGenParameterSpec.Builder(
      KEYSTORE_ALIAS,
      KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
    )
      .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
      .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
      .setKeySize(256)
      .build()
    generator.init(spec)
    return generator.generateKey()
  }

  private fun saveEncryptedToken(token: String) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
      memoryTokenFallback = token
      return
    }
    val cipher = Cipher.getInstance("AES/GCM/NoPadding")
    cipher.init(Cipher.ENCRYPT_MODE, getOrCreateSecretKey())
    val encrypted = cipher.doFinal(token.toByteArray(Charsets.UTF_8))
    prefs().edit()
      .putString(KEY_CIPHER, Base64.encodeToString(encrypted, Base64.NO_WRAP))
      .putString(KEY_IV, Base64.encodeToString(cipher.iv, Base64.NO_WRAP))
      .apply()
  }

  private fun readEncryptedToken(): String? {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
      return memoryTokenFallback
    }
    val cipherB64 = prefs().getString(KEY_CIPHER, null) ?: return null
    val ivB64 = prefs().getString(KEY_IV, null) ?: return null
    return try {
      val encrypted = Base64.decode(cipherB64, Base64.NO_WRAP)
      val iv = Base64.decode(ivB64, Base64.NO_WRAP)
      val cipher = Cipher.getInstance("AES/GCM/NoPadding")
      cipher.init(Cipher.DECRYPT_MODE, getOrCreateSecretKey(), GCMParameterSpec(128, iv))
      String(cipher.doFinal(encrypted), Charsets.UTF_8)
    } catch (_: Exception) {
      deleteEncryptedToken()
      null
    }
  }

  private fun deleteEncryptedToken() {
    memoryTokenFallback = null
    prefs().edit().remove(KEY_CIPHER).remove(KEY_IV).apply()
  }

  // MARK: - Location (LocationManager + runtime permissions)

  private fun hasLocationPermission(): Boolean {
    val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
    val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION)
    return fine == PackageManager.PERMISSION_GRANTED || coarse == PackageManager.PERMISSION_GRANTED
  }

  private fun ensureLocationPermission(callback: (Boolean) -> Unit) {
    if (hasLocationPermission()) {
      callback(true)
      return
    }
    val shouldRequest = pendingPermissionCallbacks.isEmpty()
    pendingPermissionCallbacks.add(callback)
    if (shouldRequest) {
      ActivityCompat.requestPermissions(
        this,
        arrayOf(
          Manifest.permission.ACCESS_FINE_LOCATION,
          Manifest.permission.ACCESS_COARSE_LOCATION,
        ),
        REQ_LOCATION,
      )
    }
  }

  @SuppressLint("MissingPermission")
  private fun fetchCurrentLocation(result: MethodChannel.Result) {
    ensureLocationPermission { granted ->
      if (!granted) {
        result.error(
          "PERMISSION_DENIED",
          "Location access is disabled. Enable it in Settings.",
          null,
        )
        return@ensureLocationPermission
      }

      val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
      val cached = bestLastKnownLocation(manager)
      val maxAgeMs = 2 * 60 * 1000L
      if (cached != null && System.currentTimeMillis() - cached.time < maxAgeMs) {
        result.success(listOf(cached.latitude, cached.longitude))
        return@ensureLocationPermission
      }

      val provider = pickActiveProvider(manager)
      if (provider == null) {
        if (cached != null) {
          result.success(listOf(cached.latitude, cached.longitude))
        } else {
          result.error("LOCATION_UNAVAILABLE", "Location is unavailable right now", null)
        }
        return@ensureLocationPermission
      }

      var finished = false
      fun complete(location: Location?) {
        if (finished) return
        finished = true
        cancelOneShotLocation()
        val finalLocation = location ?: cached
        if (finalLocation != null) {
          result.success(listOf(finalLocation.latitude, finalLocation.longitude))
        } else {
          result.error("LOCATION_UNAVAILABLE", "Location is unavailable right now", null)
        }
      }

      val timeout = Runnable { complete(null) }
      oneShotTimeout = timeout
      mainHandler.postDelayed(timeout, 6000)

      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        val signal = CancellationSignal()
        oneShotCancellation = signal
        try {
          manager.getCurrentLocation(provider, signal, mainExecutor) { loc ->
            complete(loc)
          }
        } catch (_: Exception) {
          complete(null)
        }
      } else {
        val listener = object : LocationListener {
          override fun onLocationChanged(location: Location) = complete(location)
          @Deprecated("Deprecated in Java")
          override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
          override fun onProviderEnabled(provider: String) {}
          override fun onProviderDisabled(provider: String) {}
        }
        oneShotListener = listener
        try {
          @Suppress("DEPRECATION")
          manager.requestLocationUpdates(provider, 0L, 0f, listener, Looper.getMainLooper())
        } catch (_: Exception) {
          complete(null)
        }
      }
    }
  }

  @SuppressLint("MissingPermission")
  private fun bestLastKnownLocation(manager: LocationManager): Location? {
    val providers = listOf(
      LocationManager.GPS_PROVIDER,
      LocationManager.NETWORK_PROVIDER,
      LocationManager.PASSIVE_PROVIDER,
    )
    var best: Location? = null
    for (p in providers) {
      val loc = try {
        manager.getLastKnownLocation(p)
      } catch (_: Exception) {
        null
      } ?: continue
      if (best == null || loc.time > best.time) {
        best = loc
      }
    }
    return best
  }

  private fun pickActiveProvider(manager: LocationManager): String? {
    return when {
      runCatching { manager.isProviderEnabled(LocationManager.GPS_PROVIDER) }.getOrDefault(false) ->
        LocationManager.GPS_PROVIDER
      runCatching { manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER) }.getOrDefault(false) ->
        LocationManager.NETWORK_PROVIDER
      else -> null
    }
  }

  private fun cancelOneShotLocation() {
    oneShotTimeout?.let { mainHandler.removeCallbacks(it) }
    oneShotTimeout = null
    oneShotCancellation?.cancel()
    oneShotCancellation = null
    val listener = oneShotListener
    if (listener != null) {
      val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
      runCatching { manager.removeUpdates(listener) }
      oneShotListener = null
    }
  }

  @SuppressLint("MissingPermission")
  private fun startLocationUpdates() {
    if (!hasLocationPermission()) return
    val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
    bestLastKnownLocation(manager)?.let { loc ->
      locationSink?.success(listOf(loc.latitude, loc.longitude))
    }
    if (locationListener != null) return

    val listener = object : LocationListener {
      override fun onLocationChanged(location: Location) {
        locationSink?.success(listOf(location.latitude, location.longitude))
      }

      @Deprecated("Deprecated in Java")
      override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
      override fun onProviderEnabled(provider: String) {}
      override fun onProviderDisabled(provider: String) {}
    }
    locationListener = listener

    for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
      if (runCatching { manager.isProviderEnabled(provider) }.getOrDefault(false)) {
        runCatching {
          manager.requestLocationUpdates(provider, 5000L, 25f, listener, Looper.getMainLooper())
        }
      }
    }
  }

  private fun stopLocationUpdates() {
    val listener = locationListener ?: return
    val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
    runCatching { manager.removeUpdates(listener) }
    locationListener = null
  }

  // MARK: - Notifications & Deep Links

  private fun ensureNotificationChannel(context: Context = applicationContext) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
    val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if (manager.getNotificationChannel(NOTIF_CHANNEL_ID) != null) return
    val channel = NotificationChannel(
      NOTIF_CHANNEL_ID,
      NOTIF_CHANNEL_NAME,
      NotificationManager.IMPORTANCE_HIGH,
    ).apply {
      description = "Real-time booking confirmation and status updates"
      enableVibration(true)
      enableLights(true)
    }
    manager.createNotificationChannel(channel)
  }

  private fun hasNotificationPermission(context: Context = applicationContext): Boolean {
    if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
      return false
    }
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
        PackageManager.PERMISSION_GRANTED
    } else {
      true
    }
  }

  private fun notificationStatusString(): String {
    if (hasNotificationPermission()) return "authorized"
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      val askedBefore = prefs().getBoolean(KEY_NOTIF_REQUESTED, false)
      val canAskAgain = ActivityCompat.shouldShowRequestPermissionRationale(
        this,
        Manifest.permission.POST_NOTIFICATIONS,
      )
      if (!askedBefore || canAskAgain) {
        return "notDetermined"
      }
    }
    return "denied"
  }

  private fun requestNotificationPermission(result: MethodChannel.Result) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
      result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
      return
    }
    if (hasNotificationPermission()) {
      result.success(true)
      return
    }
    prefs().edit().putBoolean(KEY_NOTIF_REQUESTED, true).apply()
    val shouldRequest = pendingNotificationCallbacks.isEmpty()
    pendingNotificationCallbacks.add { granted -> result.success(granted) }
    if (shouldRequest) {
      ActivityCompat.requestPermissions(
        this,
        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
        REQ_NOTIFICATIONS,
      )
    }
  }

  @SuppressLint("MissingPermission")
  private fun showLocalNotification(arguments: Any?, result: MethodChannel.Result) {
    @Suppress("UNCHECKED_CAST")
    val args = arguments as? Map<String, Any?>
    val title = (args?.get("title") as? String)?.trim().orEmpty()
    val body = (args?.get("body") as? String)?.trim().orEmpty()
    if (title.isEmpty() || body.isEmpty()) {
      result.error("NOTIFICATION_ERROR", "Notification title and body are required", null)
      return
    }

    val bookingId = (args?.get("booking_id") as? String).orEmpty()
    val type = (args?.get("type") as? String).orEmpty().ifEmpty { "status_changed" }
    val deepLink = (args?.get("deep_link") as? String).orEmpty()
      .ifEmpty { if (bookingId.isNotEmpty()) "serveeasy://bookings/$bookingId" else "" }
    val delaySeconds = ((args?.get("delay_seconds") as? Number)?.toLong() ?: 0L).coerceAtLeast(0L)

    val appCtx = applicationContext
    if (delaySeconds == 0L && !hasNotificationPermission(appCtx)) {
      result.error(
        "PERMISSION_DENIED",
        "Notifications are disabled. Enable them in Settings.",
        null,
      )
      return
    }

    val notifId = ++notificationSequence
    val postBlock = Runnable {
      if (!hasNotificationPermission(appCtx)) return@Runnable
      ensureNotificationChannel(appCtx)

      val resolvedLink = deepLink.ifEmpty { "serveeasy://bookings/$bookingId" }
      val tapIntent = Intent(Intent.ACTION_VIEW, Uri.parse(resolvedLink), appCtx, MainActivity::class.java).apply {
        flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
      }
      val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
      } else {
        PendingIntent.FLAG_UPDATE_CURRENT
      }
      val pendingIntent = PendingIntent.getActivity(appCtx, notifId, tapIntent, pendingFlags)

      val notification = NotificationCompat.Builder(appCtx, NOTIF_CHANNEL_ID)
        .setSmallIcon(R.mipmap.ic_launcher)
        .setContentTitle(title)
        .setContentText(body)
        .setStyle(NotificationCompat.BigTextStyle().bigText(body))
        .setCategory(NotificationCompat.CATEGORY_STATUS)
        .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        .setPriority(NotificationCompat.PRIORITY_HIGH)
        .setDefaults(NotificationCompat.DEFAULT_ALL)
        .setOnlyAlertOnce(false)
        .setShowWhen(true)
        .setAutoCancel(true)
        .setContentIntent(pendingIntent)
        .build()

      NotificationManagerCompat.from(appCtx).notify(notifId, notification)

      if (isInForeground) {
        val foregroundEvent = mutableMapOf<String, Any?>(
          "native_event" to "notification_received",
          "type" to type,
          "title" to title,
          "body" to body,
        )
        if (bookingId.isNotEmpty()) {
          foregroundEvent["booking_id"] = bookingId
        }
        emitOrQueue(foregroundEvent)
      }
    }

    if (delaySeconds > 0L) {
      mainHandler.postDelayed(postBlock, delaySeconds * 1000L)
    } else {
      mainHandler.post(postBlock)
    }
    result.success(null)
  }

  private fun openAppNotificationSettings() {
    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
        putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
      }
    } else {
      Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
        data = Uri.fromParts("package", packageName, null)
      }
    }
    startActivity(intent)
  }

  private fun handleIncomingIntent(intent: Intent?) {
    val data = intent?.data ?: return
    if (data.scheme?.lowercase() != "serveeasy") return

    val bookingId = when {
      data.host == "bookings" -> data.pathSegments.firstOrNull()
      data.pathSegments.firstOrNull() == "bookings" -> data.pathSegments.getOrNull(1)
      else -> null
    }
    val payload = mutableMapOf<String, Any?>(
      "native_event" to "deep_link_opened",
      "url" to data.toString(),
    )
    if (!bookingId.isNullOrEmpty()) {
      payload["booking_id"] = bookingId
    }
    emitOrQueue(payload)
  }

  private fun emitOrQueue(event: Map<String, Any?>) {
    mainHandler.post {
      val sink = eventSink
      if (sink != null) {
        sink.success(event)
      } else {
        pendingEvents.add(event)
      }
    }
  }

  private fun flushPendingEvents() {
    val sink = eventSink ?: return
    if (pendingEvents.isEmpty()) return
    val copy = pendingEvents.toList()
    pendingEvents.clear()
    copy.forEach { sink.success(it) }
  }

  override fun onRequestPermissionsResult(
    requestCode: Int,
    permissions: Array<out String>,
    grantResults: IntArray,
  ) {
    super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    when (requestCode) {
      REQ_LOCATION -> {
        val granted = grantResults.any { it == PackageManager.PERMISSION_GRANTED }
        val callbacks = pendingPermissionCallbacks.toList()
        pendingPermissionCallbacks.clear()
        callbacks.forEach { it(granted) }
      }
      REQ_NOTIFICATIONS -> {
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        val callbacks = pendingNotificationCallbacks.toList()
        pendingNotificationCallbacks.clear()
        callbacks.forEach { it(granted) }
      }
    }
  }
}
