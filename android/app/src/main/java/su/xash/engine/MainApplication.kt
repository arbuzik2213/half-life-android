package su.xash.engine

import android.app.Application
import android.os.StrictMode
import su.xash.engine.util.BundledGame

class MainApplication : Application() {
	override fun onCreate() {
		super.onCreate()

		// Point the library at the game data bundled in the APK.
		BundledGame.prepare(this)

		if (BuildConfig.DEBUG) {
			// enable strict mode to detect memory leaks etc.
			StrictMode.enableDefaults()
		}
	}
}
