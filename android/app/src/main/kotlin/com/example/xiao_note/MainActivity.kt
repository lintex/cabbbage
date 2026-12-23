package com.example.xiao_note

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "cabbbage/export"
    private val requestPickDirectory = 1001
    private var pendingPickResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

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
                    else -> result.notImplemented()
                }
            }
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
