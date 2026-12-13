package ir.appwebino.miniturboracers

import android.app.Activity
import ir.cafebazaar.poolakey.Connection
import ir.cafebazaar.poolakey.Payment
import ir.cafebazaar.poolakey.callback.PurchaseCallback
import ir.cafebazaar.poolakey.config.PaymentConfiguration
import ir.cafebazaar.poolakey.config.SecurityCheck
import ir.cafebazaar.poolakey.request.PurchaseRequest
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Cafe Bazaar in-app billing (Poolakey) for Godot 4 Android plugin v2.
 * GDScript side: scripts/monetization.gd, singleton name "BazaarBilling".
 * NOTE: verify Poolakey API against the current SDK docs before release;
 * this source has not been compiled in this workspace.
 */
class BazaarBillingPlugin(godot: Godot) : GodotPlugin(godot) {

    private var payment: Payment? = null
    private var connection: Connection? = null

    override fun getPluginName(): String = "BazaarBilling"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("purchase_completed", String::class.java),
        SignalInfo("purchase_failed", String::class.java, String::class.java),
        SignalInfo("purchase_state", String::class.java)
    )

    @UsedByGodot
    fun init_billing(rsaPublicKey: String) {
        val activity: Activity = godot.getActivity() ?: return
        val config = PaymentConfiguration(
            localSecurityCheck = SecurityCheck.Enable(rsaPublicKey)
        )
        payment = Payment(context = activity, config = config)
        connection = payment?.connect {
            connectionSucceed {
                emitSignal("purchase_state", "Connected to Bazaar")
                recoverUnconsumed()
            }
            connectionFailed { throwable ->
                emitSignal("purchase_state", "Bazaar connection failed: ${throwable.message}")
            }
            disconnected {
                emitSignal("purchase_state", "Bazaar disconnected")
            }
        }
    }

    @UsedByGodot
    fun purchase(sku: String) {
        val activity: Activity = godot.getActivity() ?: run {
            emitSignal("purchase_failed", sku, "No activity")
            return
        }
        val pay = payment ?: run {
            emitSignal("purchase_failed", sku, "Billing not initialized")
            return
        }
        emitSignal("purchase_state", "Opening Bazaar payment...")
        val request = PurchaseRequest(
            productId = sku,
            payload = sku,
            dynamicPriceToken = null
        )
        pay.purchaseProduct(activity, request) {
            purchaseFlowBegan { }
            failedToBeginFlow { throwable ->
                emitSignal("purchase_failed", sku, throwable.message ?: "Failed to begin flow")
            }
            purchaseSucceed { purchaseInfo ->
                // Signature is verified by Poolakey local security check.
                // Coin packs are consumables: consume, then grant in GDScript.
                pay.consumeProduct(purchaseInfo) {
                    consumeSucceed {
                        emitSignal("purchase_completed", sku)
                    }
                    consumeFailed { throwable ->
                        // Grant anyway; recovery on next launch will consume.
                        emitSignal("purchase_state",
                            "Consume failed, will recover: ${throwable.message}")
                        emitSignal("purchase_completed", sku)
                    }
                }
            }
            purchaseCanceled {
                emitSignal("purchase_failed", sku, "Purchase canceled")
            }
            purchaseFailed { throwable ->
                emitSignal("purchase_failed", sku, throwable.message ?: "Purchase failed")
            }
        }
    }

    /** Consume + grant any already-owned consumables (crash recovery). */
    private fun recoverUnconsumed() {
        val pay = payment ?: return
        pay.getPurchasedProducts {
            querySucceed { purchases ->
                for (info in purchases) {
                    pay.consumeProduct(info) {
                        consumeSucceed { emitSignal("purchase_completed", info.productId) }
                        consumeFailed { }
                    }
                }
            }
            queryFailed { }
        }
    }

    override fun onMainDestroy() {
        connection?.disconnect()
        super.onMainDestroy()
    }
}
