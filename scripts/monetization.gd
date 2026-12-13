extends Node
## Monetization: Cafe Bazaar in-app payment (Poolakey) + Tapsell rewarded video.
## Autoload "Monetization". On Android it talks to native Godot plugins
## "BazaarBilling" and "TapsellAds" (see android/plugins/). On web/desktop it
## runs a clearly-labeled MOCK flow, but only in editor/debug or when
## "mock_mode" is explicitly true in data/monetization_config.json.

signal purchase_completed(sku: String, coins: int)
signal purchase_failed(sku: String, reason: String)
signal purchase_state_changed(text: String)
signal rewarded_completed(purpose: String)
signal rewarded_failed(purpose: String, reason: String)

const CONFIG_PATH := "res://data/monetization_config.json"
const SAVE_PATH := "user://monetization.json"

var config: Dictionary = {}
var coin_packs: Array = []
var _bazaar: Object = null
var _tapsell: Object = null
var _busy: bool = false
var _last_free_coins_unix: int = 0


func _ready() -> void:
	_load_config()
	_load_state()
	if Engine.has_singleton("BazaarBilling"):
		_bazaar = Engine.get_singleton("BazaarBilling")
		_bazaar.connect("purchase_completed", _on_native_purchase_completed)
		_bazaar.connect("purchase_failed", _on_native_purchase_failed)
		_bazaar.connect("purchase_state", func(t: String) -> void: purchase_state_changed.emit(t))
		_bazaar.call("init_billing", str(config.get("bazaar_rsa_public_key", "")))
	if Engine.has_singleton("TapsellAds"):
		_tapsell = Engine.get_singleton("TapsellAds")
		_tapsell.connect("rewarded_completed", func(p: String) -> void:
			_busy = false
			rewarded_completed.emit(p))
		_tapsell.connect("rewarded_failed", func(p: String, r: String) -> void:
			_busy = false
			rewarded_failed.emit(p, r))
		_tapsell.call("init_ads", str(config.get("tapsell_app_key", "")),
			str(config.get("tapsell_rewarded_zone_id", "")))


func is_mock() -> bool:
	if _bazaar != null:
		return false
	return bool(config.get("mock_mode", false)) or OS.has_feature("editor") or OS.is_debug_build()


func billing_available() -> bool:
	return _bazaar != null or is_mock()


func ads_available() -> bool:
	return _tapsell != null or is_mock()


func pack_for_sku(sku: String) -> Dictionary:
	for p in coin_packs:
		if str(p.get("sku", "")) == sku:
			return p
	return {}


func buy_coins(sku: String) -> void:
	if _busy:
		return
	var pack := pack_for_sku(sku)
	if pack.is_empty():
		purchase_failed.emit(sku, "Unknown coin pack")
		return
	_busy = true
	purchase_state_changed.emit("Connecting to Bazaar...")
	if _bazaar != null:
		_bazaar.call("purchase", sku)
	elif is_mock():
		_mock_purchase(sku, int(pack.get("coins", 0)))
	else:
		_busy = false
		purchase_failed.emit(sku, "Bazaar payment is only available in the Android version")


func show_rewarded(purpose: String) -> void:
	if _busy:
		return
	_busy = true
	if _tapsell != null:
		_tapsell.call("show_rewarded", purpose)
	elif is_mock():
		_mock_rewarded(purpose)
	else:
		_busy = false
		rewarded_failed.emit(purpose, "Rewarded video is only available in the Android version")


func free_coins_cooldown_left() -> int:
	var cd := int(config.get("free_coins_cooldown_sec", 1800))
	var left := cd - (int(Time.get_unix_time_from_system()) - _last_free_coins_unix)
	return maxi(0, left)


func claim_free_coins() -> int:
	var amount := int(config.get("free_coins_reward", 100))
	_last_free_coins_unix = int(Time.get_unix_time_from_system())
	_save_state()
	GameState.add_coins(amount)
	return amount


func _mock_purchase(sku: String, coins: int) -> void:
	purchase_state_changed.emit("TEST MODE: simulating Bazaar payment...")
	await get_tree().create_timer(1.2).timeout
	_busy = false
	GameState.add_coins(coins)
	purchase_completed.emit(sku, coins)


func _mock_rewarded(purpose: String) -> void:
	await get_tree().create_timer(1.2).timeout
	_busy = false
	rewarded_completed.emit(purpose)


func _on_native_purchase_completed(sku: String) -> void:
	# Native side has verified signature and consumed the consumable already.
	_busy = false
	var pack := pack_for_sku(sku)
	var coins := int(pack.get("coins", 0))
	if coins > 0:
		GameState.add_coins(coins)
	purchase_completed.emit(sku, coins)


func _on_native_purchase_failed(sku: String, reason: String) -> void:
	_busy = false
	purchase_failed.emit(sku, reason)


func _load_config() -> void:
	if FileAccess.file_exists(CONFIG_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
		if parsed is Dictionary:
			config = parsed
	coin_packs = config.get("coin_packs", [])


func _load_state() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			_last_free_coins_unix = int(parsed.get("last_free_coins_unix", 0))


func _save_state() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"last_free_coins_unix": _last_free_coins_unix}))
