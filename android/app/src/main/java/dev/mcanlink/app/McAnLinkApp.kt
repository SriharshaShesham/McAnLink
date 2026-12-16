package dev.mcanlink.app

import android.app.Application
import dev.mcanlink.app.service.Channels
import dev.mcanlink.app.settings.SettingsStore

class McAnLinkApp : Application() {
    override fun onCreate() {
        super.onCreate()
        SettingsStore.init(this)
        Channels.create(this)
    }
}
