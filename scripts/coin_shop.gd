class_name CoinShop
extends VBoxContainer
## Coin shop tab: Bazaar coin packs + Tapsell free-coins rewarded video.

signal coins_changed

var _status: Label
var _free_btn: Button
var _buy_buttons: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_build()
	Monetization.purchase_completed.connect(_on_purchase_completed)
	Monetization.purchase_failed.connect(_on_purchase_failed)
	Monetization.purchase_state_changed.connect(func(t: String) -> void: _set_status(t))
	Monetization.rewarded_completed.connect(_on_rewarded_completed)
	Monetization.rewarded_failed.connect(_on_rewarded_failed)


func _process(_delta: float) -> void:
	_refresh_free_button()


func _build() -> void:
	var title := Label.new()
	title.text = "COIN SHOP"
	title.add_theme_font_override("font", UITheme.get_display_font())
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
	add_child(title)

	if Monetization.is_mock():
		var test_lbl := Label.new()
		test_lbl.text = "TEST MODE — payments are simulated, no real money"
		test_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
		test_lbl.add_theme_font_size_override("font_size", 14)
		add_child(test_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for pack in Monetization.coin_packs:
		grid.add_child(_make_pack_card(pack))

	_free_btn = Button.new()
	_free_btn.custom_minimum_size = Vector2(0, 58)
	_free_btn.add_theme_font_override("font", UITheme.get_display_font())
	_free_btn.add_theme_font_size_override("font_size", 19)
	UITheme.apply_button_variant(_free_btn, "success", 14)
	_free_btn.pressed.connect(_on_free_coins_pressed)
	add_child(_free_btn)
	_refresh_free_button()

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 15)
	_status.add_theme_color_override("font_color", Color(0.82, 0.90, 1.0))
	add_child(_status)

	var note := Label.new()
	note.text = "Payments are processed securely by Cafe Bazaar."
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.62, 0.70, 0.86))
	add_child(note)


func _make_pack_card(pack: Dictionary) -> PanelContainer:
	var coins := int(pack.get("coins", 0))
	var price := int(pack.get("price_toman", 0))
	var badge := str(pack.get("badge", ""))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var accent := Color(1.0, 0.80, 0.22) if badge != "" else Color(0.42, 0.62, 0.95)
	card.add_theme_stylebox_override("panel",
		UITheme.make_panel_style(Color(0.09, 0.13, 0.28, 0.97), accent, 16, 3, 16, 12))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	if badge != "":
		var b := Label.new()
		b.text = "★ " + badge
		b.add_theme_font_override("font", UITheme.get_display_font())
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
		vb.add_child(b)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UITheme.make_icon_badge("res://assets/icons/ui/coin.png", 44))
	var amount := Label.new()
	amount.text = "%s COINS" % _fmt(coins)
	amount.add_theme_font_override("font", UITheme.get_display_font())
	amount.add_theme_font_size_override("font_size", 26)
	amount.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(amount)
	vb.add_child(row)

	var buy := Button.new()
	buy.text = "%s Toman" % _fmt(price)
	buy.custom_minimum_size = Vector2(0, 50)
	buy.add_theme_font_override("font", UITheme.get_display_font())
	buy.add_theme_font_size_override("font_size", 19)
	UITheme.apply_button_variant(buy, "gold", 12)
	var sku := str(pack.get("sku", ""))
	buy.pressed.connect(func() -> void:
		AudioManager.play_ui_click(1.05)
		_set_buy_enabled(false)
		Monetization.buy_coins(sku))
	vb.add_child(buy)
	_buy_buttons.append(buy)
	return card


func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


func _set_status(t: String) -> void:
	if _status:
		_status.text = t


func _set_buy_enabled(on: bool) -> void:
	for b in _buy_buttons:
		b.disabled = not on


func _refresh_free_button() -> void:
	if _free_btn == null:
		return
	var left := Monetization.free_coins_cooldown_left()
	var reward := int(Monetization.config.get("free_coins_reward", 100))
	if left > 0:
		_free_btn.disabled = true
		_free_btn.text = "FREE %d COINS IN %d:%02d" % [reward, left / 60, left % 60]
	else:
		_free_btn.disabled = false
		_free_btn.text = "▶ WATCH VIDEO — FREE %d COINS" % reward


func _on_free_coins_pressed() -> void:
	AudioManager.play_ui_click(1.05)
	_free_btn.disabled = true
	_set_status("Loading video...")
	Monetization.show_rewarded("free_coins")


func _on_purchase_completed(_sku: String, coins: int) -> void:
	_set_buy_enabled(true)
	_set_status("Success! +%d coins added. Balance: %d" % [coins, GameState.coins])
	coins_changed.emit()


func _on_purchase_failed(_sku: String, reason: String) -> void:
	_set_buy_enabled(true)
	_set_status("Payment failed: " + reason)


func _on_rewarded_completed(purpose: String) -> void:
	if purpose != "free_coins":
		return
	var amount := Monetization.claim_free_coins()
	_set_status("Thanks for watching! +%d coins. Balance: %d" % [amount, GameState.coins])
	coins_changed.emit()
	_refresh_free_button()


func _on_rewarded_failed(purpose: String, reason: String) -> void:
	if purpose != "free_coins":
		return
	_set_status("Video not available: " + reason)
	_refresh_free_button()
