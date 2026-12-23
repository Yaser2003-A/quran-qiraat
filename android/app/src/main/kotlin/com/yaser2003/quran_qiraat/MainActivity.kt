package com.yaser2003.quran_qiraat

import android.os.Build
import android.view.WindowInsets
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // إبقاء الشاشة مضاءة ما دام التطبيق ظاهرًا (خيار في الإعدادات).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qiraat/screen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "keepOn" -> {
                        if (call.arguments == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    "stableInsets" -> result.success(stableInsets())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * هوامش ثقب الكاميرا، ثم هوامشه مع أشرطة النظام كأنها ظاهرة دائمًا وإن
     * أخفاها المصحف. كل منهما: يسار، أعلى، يمين، أسفل، بالبكسل.
     */
    private fun stableInsets(): List<Int>? {
        val root = window.decorView.rootWindowInsets ?: return null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val cutoutType = WindowInsets.Type.displayCutout()
            val cutout = root.getInsets(cutoutType)
            val bars = root.getInsetsIgnoringVisibility(
                WindowInsets.Type.systemBars() or cutoutType,
            )
            return listOf(cutout, bars).flatMap {
                listOf(it.left, it.top, it.right, it.bottom)
            }
        }
        val cutout = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            root.displayCutout?.run {
                listOf(safeInsetLeft, safeInsetTop, safeInsetRight, safeInsetBottom)
            }
        } else {
            null
        } ?: listOf(0, 0, 0, 0)
        @Suppress("DEPRECATION")
        val bars = listOf(
            root.stableInsetLeft,
            root.stableInsetTop,
            root.stableInsetRight,
            root.stableInsetBottom,
        )
        return cutout + bars.zip(cutout, ::maxOf)
    }
}
