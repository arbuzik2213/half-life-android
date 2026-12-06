package su.xash.engine.util

import android.content.Context
import android.util.Log
import java.io.File

// Game data shipped inside the APK, under assets/valve.
//
// It is extracted once into an app-specific directory, so the game is playable
// right after install: nothing is downloaded and no storage permission is
// needed. A build without bundled assets behaves exactly like upstream.
object BundledGame {
	private const val TAG = "BundledGame"
	const val GAME_DIR = "valve"
	private const val ASSET_ROOT = GAME_DIR
	private const val MARKER = ".bundled_v3"

	// Directory that holds the extracted game directory.
	fun gameRoot(context: Context): File =
		context.getExternalFilesDir(null) ?: context.filesDir

	// True for builds that ship a game inside the APK.
	fun hasBundledData(context: Context): Boolean = try {
		!context.assets.list(ASSET_ROOT).isNullOrEmpty()
	} catch (e: Exception) {
		false
	}

	// Points the library at the bundled data, unless the user picked a folder
	// of their own. Cheap enough to run on the main thread.
	fun prepare(context: Context) {
		if (!hasBundledData(context)) return

		val prefs = context.getSharedPreferences(Prefs.APP_PREFERENCES, Context.MODE_PRIVATE)
		if (prefs.getString(Prefs.GAME_PATH, null) != null) return

		val root = gameRoot(context)
		Log.i(TAG, "Using bundled game data in $root")
		prefs.edit().putString(Prefs.GAME_PATH, root.absolutePath).apply()
	}

	// Extracts the bundled data. Safe to call repeatedly: the work is done
	// once, on the first run. Must be called off the main thread.
	fun install(context: Context) {
		if (!hasBundledData(context)) return

		val target = File(gameRoot(context), ASSET_ROOT)
		if (File(target, MARKER).isFile) return

		Log.i(TAG, "Extracting bundled game data into $target")

		try {
			// The engine caches liblist.gam as gameinfo.txt. A cache made from
			// older bundled data would keep stale settings (the start map, for
			// one), so drop it together with the markers of older extractions.
			File(target, "gameinfo.txt").delete()
			target.listFiles()?.filter { it.name.startsWith(".bundled_") }?.forEach { it.delete() }

			copyAsset(context, ASSET_ROOT, target)
			// Written last, so an interrupted extraction is retried next time.
			File(target, MARKER).createNewFile()
			Log.i(TAG, "Bundled game data ready")
		} catch (e: Exception) {
			Log.e(TAG, "Failed to extract bundled game data", e)
		}
	}

	private fun copyAsset(context: Context, assetPath: String, target: File) {
		val children = context.assets.list(assetPath)

		// A directory lists its contents; a file lists nothing.
		if (children.isNullOrEmpty()) {
			target.parentFile?.mkdirs()
			context.assets.open(assetPath).use { input ->
				target.outputStream().use { output -> input.copyTo(output) }
			}
			return
		}

		target.mkdirs()
		for (child in children) {
			copyAsset(context, "$assetPath/$child", File(target, child))
		}
	}
}
