package ir.appwebino.miniturboracers

import android.app.Activity
import ir.tapsell.sdk.Tapsell
import ir.tapsell.sdk.TapsellAdRequestListener
import ir.tapsell.sdk.TapsellAdShowListener
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Tapsell rewarded video for Godot 4 Android plugin v2.
 * GDScript side: scripts/monetization.gd, singleton name "TapsellAds".
 * NOTE: verify Tapsell SDK API against current docs before release;
 * this source has not been compiled in this workspace.
 */
class TapsellAdsPlugin(godot: Godot) : GodotPlugin(godot) {

    private var zoneId: String = ""
    private var pendingPurpose: String = ""
    private var rewarded: Boolean = false

    override fun getPluginName(): String = "TapsellAds"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("rewarded_completed", String::class.java),
        SignalInfo("rewarded_failed", String::class.java, String::class.java)
    )

    @UsedByGodot
    fun init_ads(appKey: String, rewardedZoneId: String) {
        val activity: Activity = godot.getActivity() ?: return
        zoneId = rewardedZoneId
        if (appKey.isNotEmpty()) {
            Tapsell.initialize(activity, appKey)
        }
    }

    @UsedByGodot
    fun show_rewarded(purpose: String) {
        val activity: Activity = godot.getActivity() ?: run {
            emitSignal("rewarded_failed", purpose, "No activity")
            return
        }
        if (zoneId.isEmpty()) {
            emitSignal("rewarded_failed", purpose, "Tapsell zone not configured")
            return
        }
        pendingPurpose = purpose
        rewarded = false
        Tapsell.requestRewardedVideo(activity, zoneId, object : TapsellAdRequestListener() {
            override fun onAdAvailable(adId: String) {
                Tapsell.showRewardedVideo(activity, zoneId, adId,
                    object : TapsellAdShowListener() {
                        override fun onOpened() {}
                        override fun onClosed() {
                            if (rewarded) {
                                emitSignal("rewarded_completed", pendingPurpose)
                            } else {
                                emitSignal("rewarded_failed", pendingPurpose,
                                    "Video closed before reward")
                            }
                        }
                        override fun onRewarded(completed: Boolean) {
                            rewarded = completed
                        }
                        override fun onError(message: String) {
                            emitSignal("rewarded_failed", pendingPurpose, message)
                        }
                    })
            }

            override fun onError(message: String) {
                emitSignal("rewarded_failed", pendingPurpose, message)
            }
        })
    }
}
