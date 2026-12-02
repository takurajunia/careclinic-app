package com.takurajunia.careclinic

import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
	private val browserChannel = "careclinic/browser"
	private val storageChannel = "careclinic/storage"
	private val prefsName = "careclinic_auth"
	private val tokenKey = "api_token"

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)

		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, browserChannel)
			.setMethodCallHandler { call, result ->
				if (call.method == "openUrl") {
					val url = call.argument<String>("url")
					if (url.isNullOrBlank()) {
						result.success(false)
						return@setMethodCallHandler
					}

					try {
						val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
						startActivity(intent)
						result.success(true)
					} catch (_: Exception) {
						result.success(false)
					}
				} else {
					result.notImplemented()
				}
			}

		// App-private storage for the API auth token.
		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
			.setMethodCallHandler { call, result ->
				val prefs = getSharedPreferences(prefsName, Context.MODE_PRIVATE)
				when (call.method) {
					"getToken" -> result.success(prefs.getString(tokenKey, null))
					"setToken" -> {
						val token = call.argument<String>("token")
						val editor = prefs.edit()
						if (token.isNullOrBlank()) editor.remove(tokenKey) else editor.putString(tokenKey, token)
						editor.apply()
						result.success(null)
					}
					else -> result.notImplemented()
				}
			}
	}
}
