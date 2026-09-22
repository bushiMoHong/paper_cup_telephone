package com.example.paper_cup_telephone

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * 下载目录相关的方法通道（与 ohos 侧 DownloadPlugin 同名同职责）：
 *  - getDownloadsDirectory: 返回系统公共 Download 目录路径（Android ≤9 先请求存储权限）；
 *  - pickDirectory: 系统目录选择器（ACTION_OPEN_DOCUMENT_TREE），返回可持久化的 tree URI；
 *  - createFile: 在 tree URI 目录下创建文档并以 "wt" 打开，返回 {uri, fd}，
 *    fd 经 detachFd 移交 Rust 写入，Rust 负责关闭。
 */
class MainActivity : FlutterActivity() {

    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDownloadsDirectory" -> handleGetDownloadsDirectory(result)
                    "pickDirectory" -> handlePickDirectory(result)
                    "createFile" -> handleCreateFile(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION") // getExternalStoragePublicDirectory 自 API 29 起废弃但仍可用
    private fun downloadsPath(): String =
        Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            ?.absolutePath ?: "/storage/emulated/0/Download"

    /** Android 9 及以下需要 WRITE_EXTERNAL_STORAGE 授权才能按路径写 Download 目录。 */
    private fun handleGetDownloadsDirectory(result: MethodChannel.Result) {
        val path = downloadsPath()
        if (Build.VERSION.SDK_INT <= Build.VERSION_CODES.P &&
            checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            if (pendingPermissionResult == null) {
                pendingPermissionResult = result
                requestPermissions(
                    arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                    REQUEST_WRITE_STORAGE,
                )
            } else {
                // 已有请求在途，不重复弹窗
                result.success(path)
            }
        } else {
            result.success(path)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_WRITE_STORAGE) {
            // 拒绝也返回路径：后续写盘失败会通过事件流暴露给 UI。
            pendingPermissionResult?.success(downloadsPath())
            pendingPermissionResult = null
        }
    }

    private fun handlePickDirectory(result: MethodChannel.Result) {
        if (pendingPickResult != null) {
            result.error("BUSY", "directory picker already open", null)
            return
        }
        pendingPickResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        }
        startActivityForResult(intent, REQUEST_PICK_DIRECTORY)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PICK_DIRECTORY) return
        val result = pendingPickResult ?: return
        pendingPickResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.error("CANCELLED", "no directory selected", null)
            return
        }
        // ACTION_OPEN_DOCUMENT_TREE 的授权本身可持久化，take 是显式声明持久意图。
        runCatching {
            contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
            )
        }
        result.success(mapOf("uri" to uri.toString()))
    }

    /** 在所选目录下创建文档并返回可写 fd，写入所有权移交 Dart/Rust。 */
    private fun handleCreateFile(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments as? Map<*, *>
        val treeUriString = args?.get("treeUri") as? String
        val fileName = args?.get("fileName") as? String
        if (treeUriString == null || fileName == null) {
            result.error("BAD_ARGS", "missing treeUri or fileName", null)
            return
        }
        val mimeType = args["mimeType"] as? String ?: "application/octet-stream"
        try {
            val treeUri = android.net.Uri.parse(treeUriString)
            val docUri = DocumentsContract.createDocument(
                contentResolver,
                DocumentsContract.buildDocumentUriUsingTree(
                    treeUri, DocumentsContract.getTreeDocumentId(treeUri),
                ),
                mimeType,
                fileName,
            ) ?: run {
                result.error("CREATE_FAILED", "createDocument returned null", null)
                return
            }
            val pfd = contentResolver.openFileDescriptor(docUri, "wt")
                ?: run {
                    result.error("OPEN_FAILED", "openFileDescriptor returned null", null)
                    return
                }
            // 原始 fd 已 detach，PFD 包装的关闭不会影响它；fd 由 Rust 包装后关闭。
            val fd = pfd.detachFd()
            pfd.close()
            result.success(mapOf("uri" to docUri.toString(), "fd" to fd))
        } catch (e: Exception) {
            result.error("CREATE_FAILED", e.message, null)
        }
    }

    companion object {
        private const val CHANNEL = "samples.flutter.dev/downloadplugin"
        private const val REQUEST_WRITE_STORAGE = 1001
        private const val REQUEST_PICK_DIRECTORY = 2001
    }
}
