package com.ixxj.cabbbage

import android.Manifest
import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.Settings
import android.util.DisplayMetrics
import com.ixxj.cabbbage.widget.WidgetRenderer
import com.ixxj.cabbbage.widget.WidgetStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import androidx.core.content.FileProvider
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "cabbbage/export"
    private val requestPickDirectory = 1001
    private val requestStepPermission = 1002
    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingStepPermissionResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    // 桌面小组件：Flutter 侧推数据 / 取点击路由
    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetRoute: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 只在首次创建时读取小组件点击带来的路由（避免旋转屏幕 / 系统重建时重复跳转）
        if (savedInstanceState == null) {
            val route = intent?.getStringExtra(WidgetStore.EXTRA_ROUTE)
            intent?.removeExtra(WidgetStore.EXTRA_ROUTE)
            if (!route.isNullOrEmpty()) pendingWidgetRoute = route
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickDirectory" -> {
                        if (pendingPickResult != null) {
                            result.error("BUSY", "正在选择文件夹，请稍候", null)
                            return@setMethodCallHandler
                        }
                        pendingPickResult = result
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                                addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                                )
                            }
                            startActivityForResult(intent, requestPickDirectory)
                        } catch (e: Exception) {
                            pendingPickResult = null
                            result.error("NO_PICKER", e.message, null)
                        }
                    }
                    "writeFiles" -> {
                        val uriStr = call.argument<String>("uri")
                        val rawFiles = call.argument<List<*>>("files")
                        if (uriStr.isNullOrEmpty() || rawFiles == null) {
                            result.error("INVALID_ARGS", "缺少保存位置或文件内容", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val saved = writeFilesToTree(Uri.parse(uriStr), rawFiles)
                                mainHandler.post { result.success(saved) }
                            } catch (e: Exception) {
                                mainHandler.post { result.error("WRITE_FAILED", e.message, null) }
                            }
                        }
                    }
                    "canInstallPackages" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }
                    "openInstallPermissionSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                )
                            } else {
                                Intent(Settings.ACTION_SECURITY_SETTINGS)
                            }
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                val fallback = Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:$packageName")
                                )
                                fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(fallback)
                                result.success(true)
                            } catch (e2: Exception) {
                                result.error("NO_SETTINGS", e.message, null)
                            }
                        }
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrEmpty()) {
                            result.error("INVALID_ARGS", "缺少安装包路径", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val apkFile = File(path)
                            if (!apkFile.exists()) {
                                result.error("FILE_NOT_FOUND", "安装包不存在，请重新下载", null)
                                return@setMethodCallHandler
                            }
                            val uri = FileProvider.getUriForFile(
                                this,
                                "${packageName}.fileprovider",
                                apkFile
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_ACTIVITY_NEW_TASK
                                )
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INSTALL_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // 尺子校准：返回屏幕真实物理 DPI 与像素尺寸
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cabbbage/display")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getScreenMetrics" -> {
                        try {
                            val metrics = DisplayMetrics()
                            @Suppress("DEPRECATION")
                            windowManager.defaultDisplay.getRealMetrics(metrics)
                            result.success(
                                mapOf(
                                    "xdpi" to metrics.xdpi.toDouble(),
                                    "ydpi" to metrics.ydpi.toDouble(),
                                    "density" to metrics.density.toDouble(),
                                    "widthPx" to metrics.widthPixels,
                                    "heightPx" to metrics.heightPixels,
                                    "densityDpi" to metrics.densityDpi
                                )
                            )
                        } catch (e: Exception) {
                            result.error("METRICS_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // 每日步数：读取手机计步传感器（TYPE_STEP_COUNTER）
        val stepHelper = StepCounterHelper(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cabbbage/steps")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasSensor" -> result.success(stepHelper.hasSensor())
                    "hasPermission" -> result.success(hasStepPermission())
                    "requestPermission" -> {
                        if (hasStepPermission()) {
                            result.success(true)
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            if (pendingStepPermissionResult != null) {
                                result.error("BUSY", "正在请求权限，请稍候", null)
                            } else {
                                pendingStepPermissionResult = result
                                requestPermissions(
                                    arrayOf(Manifest.permission.ACTIVITY_RECOGNITION),
                                    requestStepPermission
                                )
                            }
                        } else {
                            result.success(true)
                        }
                    }
                    "getTodaySteps" -> {
                        if (!hasStepPermission()) {
                            result.error("PERMISSION_REQUIRED", "需要运动与健身权限才能读取步数", null)
                        } else {
                            stepHelper.readTodaySteps { steps, error ->
                                mainHandler.post {
                                    if (error != null) {
                                        result.error(error, "读取步数失败：$error", null)
                                    } else {
                                        result.success(steps)
                                    }
                                }
                            }
                        }
                    }
                    "calibrateTodaySteps" -> {
                        if (!hasStepPermission()) {
                            result.error("PERMISSION_REQUIRED", "需要运动与健身权限才能读取步数", null)
                        } else {
                            val target = (call.argument<Number>("steps")?.toLong() ?: -1L)
                            if (target < 0L) {
                                result.error("INVALID_ARGS", "步数不正确", null)
                            } else {
                                stepHelper.calibrateTodaySteps(target) { steps, error ->
                                    mainHandler.post {
                                        if (error != null) {
                                            result.error(error, "校准步数失败：$error", null)
                                        } else {
                                            result.success(steps)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    "openAppSettings" -> {
                        try {
                            val intent = Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("NO_SETTINGS", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // 桌面小组件：保存 Flutter 推送的仪表盘数据快照并刷新三个组件；提供启动路由给 Flutter 消费
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WidgetStore.CHANNEL)
        widgetChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgets" -> {
                    val json = call.argument<String>("json")
                    if (json.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "缺少小组件数据", null)
                    } else {
                        WidgetStore.savePayload(applicationContext, json)
                        WidgetRenderer.updateAll(applicationContext)
                        result.success(true)
                    }
                }
                "getLaunchRoute" -> {
                    val route = pendingWidgetRoute
                    pendingWidgetRoute = null
                    result.success(route)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        // App 已在前台 / 后台时点击小组件：取出路由并通知 Flutter 跳转
        val route = intent.getStringExtra(WidgetStore.EXTRA_ROUTE)
        intent.removeExtra(WidgetStore.EXTRA_ROUTE)
        if (!route.isNullOrEmpty()) {
            pendingWidgetRoute = route
            widgetChannel?.invokeMethod("onRoute", route)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == requestStepPermission) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingStepPermissionResult?.success(granted)
            pendingStepPermissionResult = null
        }
    }

    private fun hasStepPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return true
        return checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) ==
            PackageManager.PERMISSION_GRANTED
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != requestPickDirectory) return
        val result = pendingPickResult
        pendingPickResult = null
        if (result == null) return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
        } catch (_: Exception) {
            // 部分文件管理器不支持持久授权，不影响本次写入
        }
        val name = queryDisplayName(uri) ?: "所选文件夹"
        result.success(mapOf("uri" to uri.toString(), "name" to name))
    }

    private fun queryDisplayName(uri: Uri): String? {
        try {
            val docId = DocumentsContract.getTreeDocumentId(uri)
            val docUri = DocumentsContract.buildDocumentUriUsingTree(uri, docId)
            contentResolver.query(
                docUri,
                arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) return cursor.getString(0)
            }
        } catch (_: Exception) {
        }
        return uri.lastPathSegment
    }

    private fun writeFilesToTree(treeUri: Uri, rawFiles: List<*>): Int {
        val resolver = contentResolver
        val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
        val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, treeDocId)
        var count = 0
        for (item in rawFiles) {
            val map = item as? Map<*, *> ?: continue
            val name = map["name"]?.toString() ?: continue
            val content = map["content"]?.toString() ?: ""
            val bytes = content.toByteArray(Charsets.UTF_8)

            val existingId = findChildDocumentId(resolver, treeUri, treeDocId, name)
            val docUri: Uri = if (existingId != null) {
                DocumentsContract.buildDocumentUriUsingTree(treeUri, existingId)
            } else {
                DocumentsContract.createDocument(resolver, parentUri, "text/markdown", name)
                    ?: throw IOException("无法创建文件：$name")
            }
            writeBytes(resolver, docUri, bytes, name)
            count++
        }
        return count
    }

    private fun findChildDocumentId(
        resolver: ContentResolver,
        treeUri: Uri,
        treeDocId: String,
        name: String
    ): String? {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME
        )
        resolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getString(0)
                val displayName = cursor.getString(1)
                if (displayName == name) return id
            }
        }
        return null
    }

    private fun writeBytes(
        resolver: ContentResolver,
        docUri: Uri,
        bytes: ByteArray,
        name: String
    ) {
        try {
            val out = resolver.openOutputStream(docUri, "wt")
                ?: throw IOException("无法写入文件：$name")
            out.use { it.write(bytes) }
            return
        } catch (_: Exception) {
            // 某些文档提供方不支持 "wt"，回退到 "w"
        }
        val out = resolver.openOutputStream(docUri, "w")
            ?: throw IOException("无法写入文件：$name")
        out.use { it.write(bytes) }
    }
}
