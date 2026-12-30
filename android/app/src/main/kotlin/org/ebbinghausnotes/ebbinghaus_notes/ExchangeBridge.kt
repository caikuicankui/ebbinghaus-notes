package org.ebbinghausnotes.ebbinghaus_notes

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

@Suppress("DEPRECATION")
internal class ExchangeBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
    private val canOpen: () -> Boolean
) {
    private val channel = MethodChannel(messenger, "ebbinghaus/exchange")
    private val resolver = activity.contentResolver
    private val io = Executors.newSingleThreadExecutor()
    private val prefs = activity.getSharedPreferences("exchange.directory", 0)
    private val shares = ArrayDeque<Intent>()
    private var listening = false
    private var importing = false
    private var dropped = false
    private var pending: MethodChannel.Result? = null
    private var output: ByteArray? = null

    init {
        channel.setMethodCallHandler { call, reply ->
            try {
                when (call.method) {
                    "listen" -> { listening = true; reply.success(null); drain() }
                    "pick" -> launch(701, Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        type = "*/*"
                        addCategory(Intent.CATEGORY_OPENABLE)
                        putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                    }, reply)
                    "chooseDirectory" -> launch(702, Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), reply)
                    "save", "automatic" -> {
                        val name = call.argument<String>("name")!!
                        require(validName(name))
                        val bytes = call.argument<ByteArray>("bytes")!!
                        require(bytes.size <= LIMIT)
                        if (call.method == "save") {
                            launch(703, Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                type = when (name.substringAfterLast('.').lowercase()) {
                                    "zip" -> "application/zip"
                                    "csv" -> "text/csv"
                                    "txt" -> "text/plain"
                                    "md" -> "text/markdown"
                                    "xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                                    else -> "application/octet-stream"
                                }
                                addCategory(Intent.CATEGORY_OPENABLE)
                                putExtra(Intent.EXTRA_TITLE, name)
                            }, reply, bytes)
                        } else work(reply) {
                            val tree = prefs.getString("tree", null)?.let(Uri::parse) ?: return@work false
                            val parent = DocumentsContract.buildDocumentUriUsingTree(tree,
                                DocumentsContract.getTreeDocumentId(tree))
                            val file = DocumentsContract.createDocument(resolver, parent, "application/zip", name)
                                ?: error("create")
                            write(file, bytes, createdHere = true)
                        }
                    }
                    else -> reply.notImplemented()
                }
            } catch (e: Exception) { reply.error("exchange", e.javaClass.simpleName, null) }
        }
    }

    private fun launch(code: Int, intent: Intent, reply: MethodChannel.Result, bytes: ByteArray? = null) {
        check(pending == null)
        activity.startActivityForResult(intent, code)
        pending = reply
        output = bytes
    }

    fun result(code: Int, result: Int, data: Intent?): Boolean {
        if (code !in 701..703) return false
        val reply = pending ?: return true
        val bytes = output
        pending = null
        output = null
        if (result != Activity.RESULT_OK || data == null) {
            reply.success(if (code == 701) emptyList<Any>() else false)
        } else work(reply) {
            when (code) {
                701 -> read(data, false)
                702 -> {
                    val tree = requireNotNull(data.data)
                    val flags = data.flags and (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                    require(flags and Intent.FLAG_GRANT_WRITE_URI_PERMISSION != 0)
                    resolver.takePersistableUriPermission(tree, flags)
                    val previous = prefs.getString("tree", null)
                    check(prefs.edit().putString("tree", tree.toString()).commit())
                    if (previous != null && previous != tree.toString()) {
                        resolver.persistedUriPermissions.firstOrNull { it.uri.toString() == previous }?.let {
                            val oldFlags = (if (it.isReadPermission) 1 else 0) or (if (it.isWritePermission) 2 else 0)
                            runCatching { resolver.releasePersistableUriPermission(it.uri, oldFlags) }
                        }
                    }
                    true
                }
                else -> write(requireNotNull(data.data), requireNotNull(bytes))
            }
        }
        return true
    }

    private fun write(uri: Uri, bytes: ByteArray, createdHere: Boolean = false): Boolean {
        // 部分文件提供方允许选择已有文档；拒绝覆盖含内容的目标。
        if (!createdHere) requireNotNull(resolver.openInputStream(uri)).use { require(it.read() == -1) }
        try { requireNotNull(resolver.openOutputStream(uri)).use { it.write(bytes) } }
        catch (e: Exception) {
            if (createdHere) runCatching { DocumentsContract.deleteDocument(resolver, uri) }
            throw e
        }
        return true
    }

    private fun work(reply: MethodChannel.Result, action: () -> Any) {
        io.execute {
            val result = runCatching(action)
            activity.runOnUiThread {
                result.fold({ reply.success(it) }, { reply.error("exchange", it.javaClass.simpleName, null) })
            }
        }
    }

    fun accept(intent: Intent?) {
        if (intent == null || intent.action !in setOf(Intent.ACTION_SEND, Intent.ACTION_SEND_MULTIPLE)) return
        if (shares.size < 8) shares.addLast(Intent(intent)) else dropped = true
        intent.action = null
        drain()
    }

    fun drain() {
        if (!listening || importing || !canOpen()) return
        if (dropped) { dropped = false; channel.invokeMethod("shareError", null) }
        val next = shares.removeFirstOrNull() ?: return
        importing = true
        io.execute {
            val result = runCatching { read(next, true) }
            activity.runOnUiThread {
                importing = false
                if (!listening) return@runOnUiThread
                if (!canOpen()) {
                    // 读取期间进入后台时，保留原始分享请求，回到前台后再处理。
                    shares.addFirst(next)
                    return@runOnUiThread
                }
                result.fold({ channel.invokeMethod("share", it) }, { channel.invokeMethod("shareError", null) })
                drain()
            }
        }
    }

    private fun read(intent: Intent, shared: Boolean): List<Map<String, Any>> {
        val uris = linkedSetOf<Uri>()
        val texts = linkedSetOf<String>()
        fun addText(value: CharSequence?) {
            if (value != null && value.isNotEmpty()) {
                require(value.length <= 1024 * 1024)
                texts.add(value.toString())
            }
        }
        if (shared) {
            if (intent.action == Intent.ACTION_SEND_MULTIPLE) {
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.let {
                    require(it.size <= 64)
                    uris.addAll(it)
                }
                intent.getCharSequenceArrayListExtra(Intent.EXTRA_TEXT)?.let {
                    require(it.size <= 64)
                    it.forEach(::addText)
                }
            } else {
                intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)?.let(uris::add)
                addText(intent.getCharSequenceExtra(Intent.EXTRA_TEXT))
            }
        } else intent.data?.let(uris::add)
        intent.clipData?.let {
            require(it.itemCount <= 64)
            for (index in 0 until it.itemCount) {
                val item = it.getItemAt(index)
                item.uri?.let { uri ->
                    if (shared && uri.scheme in setOf("http", "https")) addText(uri.toString()) else uris.add(uri)
                }
                if (shared) addText(item.text)
            }
        }
        require(uris.size + texts.size in 1..64)
        var remaining = LIMIT
        val files = mutableListOf<Map<String, Any>>()
        for ((index, text) in texts.withIndex()) {
            val bytes = text.toByteArray(Charsets.UTF_8)
            remaining -= bytes.size
            require(remaining >= 0)
            files.add(mapOf("name" to "share-${index + 1}.txt", "bytes" to bytes))
        }
        for (uri in uris) {
            require(uri.scheme == "content")
            val authority = requireNotNull(uri.authority)
            require(!authority.contains('@'))
            require(activity.packageManager.resolveContentProvider(authority, 0)?.packageName != activity.packageName)
            val name = resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) it.getString(0) else null
            }
            require(name != null && validName(name))
            val bytes = requireNotNull(resolver.openInputStream(uri)).use { input ->
                val buffer = ByteArray(8192)
                val result = ByteArrayOutputStream()
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    remaining -= count
                    require(count > 0 && remaining >= 0)
                    result.write(buffer, 0, count)
                }
                result.toByteArray()
            }
            files.add(mapOf("name" to name, "bytes" to bytes))
        }
        return files
    }

    private fun validName(name: String) = name.length in 1..255 && name !in setOf(".", "..") &&
        name.none { it == '/' || it == '\\' || it == ':' || it.code < 32 }

    fun close() {
        listening = false
        channel.setMethodCallHandler(null)
        shares.clear()
        io.shutdownNow()
    }

    companion object { private const val LIMIT = 32 * 1024 * 1024 }
}

