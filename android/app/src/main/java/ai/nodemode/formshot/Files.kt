package ai.nodemode.formshot

import android.content.ContentResolver
import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.io.OutputStream

object Files {
    private const val NAME_MAX = 120
    private const val BYTES_MAX = 235
    private const val SIZE_MAX = 2L shl 30
    private val unsafe = Regex("[^\\p{L}\\p{M}\\p{N} ._()-]")
    private val reserved = Regex("(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9]) *(\\..*)?")
    private val known = listOf(".fshot", ".glb", ".gltf", ".obj", ".stl", ".ply", ".3mf", ".fbx", ".usd", ".usda", ".usdc", ".usdz", ".3dm", ".ifc",
        ".step", ".stp", ".iges", ".igs")
    private val byType = mapOf(
        "application/x-formshot" to ".fshot",
        "model/gltf-binary" to ".glb",
        "model/gltf+json" to ".gltf",
        "model/obj" to ".obj",
        "model/stl" to ".stl",
        "model/3mf" to ".3mf",
        "model/vnd.usdz+zip" to ".usdz",
        "model/vnd.fbx" to ".fbx",
        "model/step" to ".step",
        "model/iges" to ".iges",
    )

    fun home(context: Context): File = context.filesDir.canonicalFile

    fun data(context: Context): File = File(home(context), "FormShot").canonicalFile

    fun displayName(context: Context, uri: Uri): String? = runCatching {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) cursor.getString(0) else null
        }
    }.getOrNull() ?: uri.lastPathSegment?.substringAfterLast('/')

    fun copyCapped(input: InputStream, out: OutputStream): Boolean {
        val buffer = ByteArray(64 * 1024)
        var total = 0L
        while (true) {
            val n = input.read(buffer)
            if (n < 0) return true
            total += n
            if (total > SIZE_MAX) return false
            out.write(buffer, 0, n)
        }
    }

    private fun fit(name: String): String {
        val dot = name.lastIndexOf('.')
        val tail = if (dot >= 0 && name.length - dot <= 9) name.substring(dot) else ""
        var stem = name.dropLast(tail.length).take(NAME_MAX - tail.length)
        while (stem.isNotEmpty() && (stem.last().isHighSurrogate() || (stem + tail).toByteArray().size > BYTES_MAX)) stem = stem.dropLast(1)
        val kept = (stem + tail).trim('.', ' ')
        return if (reserved.matches(kept)) "_$kept" else kept
    }

    fun bringIn(context: Context, uri: Uri): File? = runCatching {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
        val given = displayName(context, uri)?.let { fit(unsafe.replace(it, "_").trim('.', ' ')) }.orEmpty()
        val type = context.contentResolver.getType(uri)?.lowercase()
        val name = when {
            known.any { given.lowercase().endsWith(it) } -> given
            byType[type] != null -> given.ifEmpty { "Model" } + byType[type]
            else -> return null
        }
        val inbox = File(data(context), "Inbox").apply { mkdirs() }
        val stem = name.substringBeforeLast('.')
        val ext = name.substringAfterLast('.')
        var target = File(inbox, name)
        var n = 2
        while (target.exists()) target = File(inbox, "$stem ($n).$ext").also { n++ }
        val kept = try {
            context.contentResolver.openInputStream(uri)?.use { input -> FileOutputStream(target).use { copyCapped(input, it) } } == true
        } catch (e: Exception) {
            false
        }
        if (!kept) {
            target.delete()
            return null
        }
        target
    }.getOrNull()

    fun copyOut(context: Context, input: () -> InputStream, uri: Uri): Boolean = runCatching {
        context.contentResolver.openOutputStream(uri, "wt")?.use { out -> input().use { copyCapped(it, out) } } == true
    }.getOrDefault(false)
}
