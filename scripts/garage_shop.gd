extends Control

@onready var preview_frame: PanelContainer = $Margin/VBox/Content/LeftPanel/LeftVBox/PreviewFrame
@onready var preview_turntable: Node3D = $Margin/VBox/Content/LeftPanel/LeftVBox/PreviewFrame/PreviewContainer/SubViewport/PreviewStage/CarTurntable
@onready var preview_body: Node3D = $Margin/VBox/Content/LeftPanel/LeftVBox/PreviewFrame/PreviewContainer/SubViewport/PreviewStage/CarTurntable/CarBody
@onready var preview_wheels: Array[Node3D] = [
	$Margin/VBox/Content/LeftPanel/LeftVBox/PreviewFrame/PreviewContainer/SubViewport/PreviewStage/CarTurntable/WheelFL,
	$Margin/VBox/Content/LeftPanel/LeftVBox/PreviewFrame/PreviewContainer/SubViewport/PreviewStage/CarTurntable/WheelFR,
	$Margin/VBox/Content/LeftPanel/LeftVBox/PreviewFrame/PreviewContainer/SubViewport/PreviewStage/CarTurntable/WheelRL,
	$Margin/VBox/Content/LeftPanel/LeftVBox/PreviewFrame/PreviewContainer/SubViewport/PreviewStage/CarTurntable/WheelRR,
]
@onready var title_label: Label = $Margin/VBox/Header/TitleLabel
@onready var coin_label: Label = $Margin/VBox/Header/CoinPanel/CoinHBox/CoinLabel
@onready var back_btn: Button = $Margin/VBox/Header/BackBtn
@onready var race_btn: Button = $Margin/VBox/Header/RaceBtn

@onready var car_name_lbl: Label = $Margin/VBox/Content/LeftPanel/LeftVBox/CarNameLabel
@onready var car_arch_lbl: Label = $Margin/VBox/Content/LeftPanel/LeftVBox/CarArchLabel
@onready var stats_box: VBoxContainer = $Margin/VBox/Content/LeftPanel/LeftVBox/StatsBox
@onready var equip_action_btn: Button = $Margin/VBox/Content/LeftPanel/LeftVBox/EquipActionBtn

@onready var tab_cars_btn: Button = $Margin/VBox/Content/RightPanel/RightVBox/TabRow/TabCarsBtn
@onready var tab_upgrades_btn: Button = $Margin/VBox/Content/RightPanel/RightVBox/TabRow/TabUpgradesBtn
@onready var tab_abilities_btn: Button = $Margin/VBox/Content/RightPanel/RightVBox/TabRow/TabAbilitiesBtn
@onready var tab_scroll_vbox: VBoxContainer = $Margin/VBox/Content/RightPanel/RightVBox/Scroll/TabContent

@onready var capsule_modal: ColorRect = $CapsuleModal
@onready var capsule_title: Label = $CapsuleModal/Center/Panel/VBox/CapsuleTitle
@onready var capsule_result: Label = $CapsuleModal/Center/Panel/VBox/CapsuleResult
@onready var capsule_close_btn: Button = $CapsuleModal/Center/Panel/VBox/CloseBtn

var _active_tab: String = "cars" # "cars", "upgrades", "abilities", "coins"
var tab_coins_btn: Button = null
var _filter_arch: String = "ALL"
var _preview_car_id: String = "turbo_zip"
var _feedback_panel: PanelContainer = null
var _feedback_label: Label = null
var _feedback_timer: float = 0.0
var _idle_t: float = 0.0


func _ready() -> void:
	get_tree().paused = false
	PillowfortGamepad.clear_controls()
	AudioManager.play_menu_music()
	theme = UITheme.get_theme()

	_preview_car_id = GameState.selected_car_id

	preview_frame.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.14, 0.26, 1.0), Color(0.42, 0.84, 1.0, 0.90), 14, 3, 4, 4))

	title_label.add_theme_font_override("font", UITheme.get_display_font())
	title_label.add_theme_font_size_override("font_size", 32)
	coin_label.add_theme_font_override("font", UITheme.get_display_font())
	coin_label.add_theme_font_size_override("font_size", 22)
	car_name_lbl.add_theme_font_override("font", UITheme.get_display_font())
	car_name_lbl.add_theme_font_size_override("font_size", 26)
	capsule_title.add_theme_font_override("font", UITheme.get_display_font())
	capsule_title.add_theme_font_size_override("font_size", 30)

	UITheme.apply_button_variant(back_btn, "slate", 12)
	back_btn.text = "MENU"
	back_btn.icon = UITheme.get_icon("res://assets/icons/ui/back_arrow.png")
	back_btn.expand_icon = true

	UITheme.apply_button_variant(race_btn, "success", 12)
	race_btn.text = "RACE"
	race_btn.custom_minimum_size = Vector2(150, 46)
	race_btn.icon = UITheme.get_icon("res://assets/icons/ui/flag_race.png")
	race_btn.expand_icon = true

	tab_cars_btn.icon = UITheme.get_icon("res://assets/icons/ui/garage.png")
	tab_cars_btn.expand_icon = true
	tab_upgrades_btn.icon = UITheme.get_icon("res://assets/icons/ui/upgrades.png")
	tab_upgrades_btn.expand_icon = true
	tab_abilities_btn.icon = UITheme.get_icon("res://assets/icons/ui/abilities.png")
	tab_abilities_btn.expand_icon = true

	back_btn.pressed.connect(func():
		AudioManager.play_ui_click(0.95)
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	race_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.08)
		get_tree().change_scene_to_file("res://scenes/track_select.tscn")
	)
	equip_action_btn.pressed.connect(_on_equip_or_buy_preview_car)

	tab_coins_btn = Button.new()
	tab_coins_btn.text = "COINS"
	tab_coins_btn.icon = UITheme.get_icon("res://assets/icons/ui/coin.png")
	tab_coins_btn.expand_icon = true
	tab_coins_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_abilities_btn.get_parent().add_child(tab_coins_btn)
	tab_coins_btn.pressed.connect(func(): _switch_tab("coins"))

	tab_cars_btn.pressed.connect(func(): _switch_tab("cars"))
	tab_upgrades_btn.pressed.connect(func(): _switch_tab("upgrades"))
	tab_abilities_btn.pressed.connect(func(): _switch_tab("abilities"))
	capsule_close_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.05)
		capsule_modal.visible = false
	)
	UITheme.apply_button_variant(capsule_close_btn, "success", 14)

	var scroll := tab_scroll_vbox.get_parent() as ScrollContainer
	if scroll:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_build_feedback_toast()
	capsule_modal.visible = false
	_refresh_all()


func _build_feedback_toast() -> void:
	_feedback_panel = PanelContainer.new()
	_feedback_panel.name = "FeedbackToast"
	_feedback_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_feedback_panel.position = Vector2(-180, 68)
	_feedback_panel.custom_minimum_size = Vector2(360, 0)
	_feedback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.24, 0.18, 0.96), Color(0.32, 0.98, 0.62, 0.96), 12, 2, 16, 8))
	_feedback_label = Label.new()
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_override("font", UITheme.get_display_font())
	_feedback_label.add_theme_font_size_override("font_size", 18)
	_feedback_label.add_theme_color_override("font_color", Color(0.92, 1.0, 0.96))
	_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_panel.add_child(_feedback_label)
	_feedback_panel.visible = false
	add_child(_feedback_panel)


func _show_feedback(msg: String, accent: Color = Color(0.32, 0.98, 0.62)) -> void:
	if _feedback_panel == null:
		return
	_feedback_label.text = msg
	_feedback_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(accent.darkened(0.76), accent, 12, 2, 16, 8))
	_feedback_panel.visible = true
	_feedback_timer = 1.6


func _process(delta: float) -> void:
	_idle_t += delta
	if preview_turntable:
		preview_turntable.rotate_y(delta * 0.80)
	if preview_body:
		preview_body.position.y = 0.45 + sin(_idle_t * 24.0) * 0.004 + sin(_idle_t * 2.2) * 0.010
		preview_body.rotation.z = sin(_idle_t * 17.5) * 0.006
	if preview_wheels.size() >= 2:
		var sw := sin(_idle_t * 1.25) * 0.11
		if is_instance_valid(preview_wheels[0]):
			preview_wheels[0].rotation.y = sw
		if is_instance_valid(preview_wheels[1]):
			preview_wheels[1].rotation.y = sw
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0 and _feedback_panel:
			_feedback_panel.visible = false


func _switch_tab(tab_name: String) -> void:
	_active_tab = tab_name
	AudioManager.play_ui_click(1.06)
	_refresh_tab_content()


func _refresh_all() -> void:
	coin_label.text = "%d" % GameState.coins
	_refresh_car_preview()
	_refresh_tab_content()


func _refresh_car_preview() -> void:
	var cdata := GameState.get_car_data(_preview_car_id)
	var stats := GameState.get_effective_car_stats(_preview_car_id)
	var owned := GameState.unlocked_cars.has(_preview_car_id)
	var equipped := (GameState.selected_car_id == _preview_car_id)

	CarVisuals.apply_car_appearance(
		preview_body, preview_wheels, cdata,
		GameState.equipped_paint, GameState.equipped_topper, GameState.equipped_trail, true, OS.has_feature("web")
	)

	car_name_lbl.text = str(cdata.get("name", "Turbo Zip")).to_upper()
	var price := int(cdata.get("price", 0))
	if equipped:
		car_arch_lbl.text = "%s  •  EQUIPPED" % str(cdata.get("archetype", "")).to_upper()
		car_arch_lbl.add_theme_color_override("font_color", Color(0.36, 1.0, 0.64))
	elif owned:
		car_arch_lbl.text = "%s  •  OWNED" % str(cdata.get("archetype", "")).to_upper()
		car_arch_lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	else:
		var can_afford := GameState.coins >= price
		car_arch_lbl.text = "%s  •  %d COINS%s" % [str(cdata.get("archetype", "")).to_upper(), price, "" if can_afford else " (NEED MORE)"]
		car_arch_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.26) if can_afford else Color(1.0, 0.44, 0.44))

	for c in stats_box.get_children():
		c.queue_free()

	var stat_defs := [
		["SPEED", int(stats["top_speed"]), Color(0.24, 0.86, 1.0), "res://assets/icons/ui/stat_speed.png"],
		["ACCEL", int(stats["accel"]), Color(0.32, 0.96, 0.56), "res://assets/icons/ui/stat_accel.png"],
		["HANDLING", int(stats["handling"]), Color(1.0, 0.84, 0.18), "res://assets/icons/ui/stat_handling.png"],
		["GRIP", int(stats["stability"]), Color(0.98, 0.54, 0.22), "res://assets/icons/upgrades/suspension.png"],
		["ARMOR", int(stats["weight"]), Color(0.84, 0.44, 1.0), "res://assets/icons/upgrades/armor.png"],
	]
	for sd in stat_defs:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		row.add_child(UITheme.make_icon_badge(str(sd[3]), 20, Color(0.06, 0.10, 0.22, 0.85), Color(0.55, 0.78, 1.0, 0.85)))

		var lbl := Label.new()
		lbl.text = str(sd[0])
		lbl.custom_minimum_size = Vector2(78, 0)
		lbl.add_theme_font_size_override("font_size", 13)
		row.add_child(lbl)

		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(110, 15)
		bar.max_value = 115.0
		bar.value = float(sd[1])
		bar.show_percentage = false
		var fsty := StyleBoxFlat.new()
		fsty.bg_color = sd[2]
		fsty.set_corner_radius_all(5)
		bar.add_theme_stylebox_override("fill", fsty)
		row.add_child(bar)

		var val_lbl := Label.new()
		val_lbl.text = str(sd[1])
		val_lbl.custom_minimum_size = Vector2(30, 0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.add_theme_font_size_override("font_size", 13)
		row.add_child(val_lbl)
		stats_box.add_child(row)

	if equipped:
		equip_action_btn.text = "EQUIPPED"
		equip_action_btn.icon = UITheme.get_icon("res://assets/icons/ui/check.png")
		equip_action_btn.expand_icon = true
		equip_action_btn.disabled = true
		UITheme.apply_button_variant(equip_action_btn, "success", 14)
	elif owned:
		equip_action_btn.text = "EQUIP CAR"
		equip_action_btn.icon = UITheme.get_icon("res://assets/icons/ui/star.png")
		equip_action_btn.expand_icon = true
		equip_action_btn.disabled = false
		UITheme.apply_button_variant(equip_action_btn, "blue", 14)
	else:
		var can_afford := GameState.coins >= price
		equip_action_btn.text = ("BUY (%d)" % price) if can_afford else ("NEED %d" % price)
		equip_action_btn.icon = UITheme.get_icon("res://assets/icons/ui/coin.png" if can_afford else "res://assets/icons/ui/lock.png")
		equip_action_btn.expand_icon = true
		equip_action_btn.disabled = not can_afford
		UITheme.apply_button_variant(equip_action_btn, "gold" if can_afford else "danger", 14)


func _on_equip_or_buy_preview_car() -> void:
	var cname := str(GameState.get_car_data(_preview_car_id).get("name", "Car")).to_upper()
	if GameState.unlocked_cars.has(_preview_car_id):
		GameState.selected_car_id = _preview_car_id
		GameState.save_profile()
		AudioManager.play_sfx("checkpoint", 1.1, -4.0)
		_show_feedback("EQUIPPED %s!" % cname, Color(0.28, 0.96, 0.58))
	else:
		if GameState.buy_car(_preview_car_id):
			AudioManager.play_sfx("capsule", 1.0, -3.0)
			_show_feedback("UNLOCKED & EQUIPPED %s!" % cname, Color(1.0, 0.84, 0.22))
	_refresh_all()


func _refresh_tab_content() -> void:
	for c in tab_scroll_vbox.get_children():
		c.queue_free()

	UITheme.apply_button_variant(tab_cars_btn, "gold" if _active_tab == "cars" else "slate", 12)
	UITheme.apply_button_variant(tab_upgrades_btn, "gold" if _active_tab == "upgrades" else "slate", 12)
	UITheme.apply_button_variant(tab_abilities_btn, "gold" if _active_tab == "abilities" else "slate", 12)
	if tab_coins_btn:
		UITheme.apply_button_variant(tab_coins_btn, "gold" if _active_tab == "coins" else "slate", 12)

	match _active_tab:
		"cars":
			_build_cars_and_capsule_tab()
		"upgrades":
			_build_upgrades_tab()
		"abilities":
			_build_abilities_tab()
		"coins":
			var shop: VBoxContainer = preload("res://scripts/coin_shop.gd").new()
			shop.coins_changed.connect(func() -> void:
				coin_label.text = "%d" % GameState.coins)
			tab_scroll_vbox.add_child(shop)


func _make_mini_stat_bar(label_txt: String, val: int, fill_col: Color) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 4)
	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size = Vector2(28, 0)
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(0.78, 0.86, 0.98))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(l)
	var pb := ProgressBar.new()
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.custom_minimum_size = Vector2(0, 7)
	pb.max_value = 115.0
	pb.value = float(val)
	pb.show_percentage = false
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsty := StyleBoxFlat.new()
	fsty.bg_color = fill_col
	fsty.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", fsty)
	hb.add_child(pb)
	return hb


func _build_cars_and_capsule_tab() -> void:
	# 1. Toy Capsule Blind-Box Machine Card with Capsule Icon!
	var cap_panel := PanelContainer.new()
	cap_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.22, 0.13, 0.40, 0.96), Color(1.0, 0.84, 0.24), 14, 3, 14, 10))
	var cap_row := HBoxContainer.new()
	cap_row.add_theme_constant_override("separation", 12)
	cap_panel.add_child(cap_row)

	cap_row.add_child(UITheme.make_icon_rect("res://assets/icons/ui/capsule.png", Vector2(54, 54)))

	var cap_info := VBoxContainer.new()
	cap_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cap_h := Label.new()
	cap_h.text = "MYSTERY TOY CAPSULE MACHINE"
	cap_h.add_theme_font_override("font", UITheme.get_display_font())
	cap_h.add_theme_font_size_override("font_size", 20)
	cap_h.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
	cap_info.add_child(cap_h)

	var cap_sub := Label.new()
	cap_sub.text = "Pop a plastic capsule for a random locked Car or Toy Cosmetic!"
	cap_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap_sub.add_theme_font_size_override("font_size", 13)
	cap_info.add_child(cap_sub)
	cap_row.add_child(cap_info)

	var can_cap := GameState.coins >= GameState.CAPSULE_PRICE
	var cap_btn := Button.new()
	cap_btn.text = "POP (%d)" % GameState.CAPSULE_PRICE
	cap_btn.icon = UITheme.get_icon("res://assets/icons/ui/coin.png" if can_cap else "res://assets/icons/ui/lock.png")
	cap_btn.expand_icon = true
	cap_btn.custom_minimum_size = Vector2(155, 48)
	cap_btn.disabled = not can_cap
	UITheme.apply_button_variant(cap_btn, "gold" if can_cap else "danger", 12)
	cap_btn.pressed.connect(_on_pop_capsule)
	cap_row.add_child(cap_btn)
	tab_scroll_vbox.add_child(cap_panel)

	# 2. Archetype Filter Row
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	for arch in ["ALL", "Speedster", "Off-Roader", "Brawler", "Trickster"]:
		var fb := Button.new()
		fb.text = arch.to_upper()
		fb.add_theme_font_size_override("font_size", 13)
		UITheme.apply_button_variant(fb, "blue" if _filter_arch == arch else "slate", 10)
		fb.pressed.connect(func():
			AudioManager.play_ui_click(1.05)
			_filter_arch = arch
			_refresh_tab_content()
		)
		filter_row.add_child(fb)
	tab_scroll_vbox.add_child(filter_row)

	# 3. 30-Car Grid with Thumbnail, Class, Mini Stat Bars, Badges & Clear Affordability!
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for c in GameState.cars_catalog:
		if _filter_arch != "ALL" and str(c["archetype"]) != _filter_arch:
			continue
		var cid := str(c["id"])
		var owned := GameState.unlocked_cars.has(cid)
		var is_eq := (GameState.selected_car_id == cid)
		var is_sel := (cid == _preview_car_id)
		var price := int(c["price"])
		var can_afford := GameState.coins >= price
		var stats := GameState.get_effective_car_stats(cid)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 200)
		var body_col := Color.from_string(str(c["body"]), Color(0.25, 0.30, 0.42))
		var bg := body_col.darkened(0.72)
		bg.a = 0.96
		var border := Color(0.28, 0.98, 0.60) if is_sel else (Color(1.0, 0.86, 0.24) if is_eq else Color(0.45, 0.58, 0.78, 0.65))
		var glow := Color(0.24, 0.96, 0.58, 0.35) if is_sel else Color(0.0, 0.0, 0.0, 0.35)
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bg, border, 12, 4 if is_sel else 2, 8, 7, glow))

		var card_vb := VBoxContainer.new()
		card_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vb.add_theme_constant_override("separation", 4)
		card.add_child(card_vb)

		# Header row: Class pill + State badge (EQUIPPED / OWNED / LOCKED)
		var hdr_hb := HBoxContainer.new()
		hdr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cls_lbl := Label.new()
		cls_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cls_lbl.text = str(c["archetype"]).to_upper()
		cls_lbl.add_theme_font_size_override("font_size", 10)
		cls_lbl.add_theme_color_override("font_color", Color(0.72, 0.86, 1.0))
		cls_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hdr_hb.add_child(cls_lbl)

		var b_bg := Color(0.10, 0.42, 0.24, 0.95) if is_eq else (Color(0.12, 0.30, 0.52, 0.95) if owned else Color(0.32, 0.14, 0.20, 0.95))
		var b_bd := Color(0.34, 0.98, 0.62) if is_eq else (Color(0.45, 0.84, 1.0) if owned else Color(0.86, 0.44, 0.48))
		var badge_pill := PanelContainer.new()
		badge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_pill.add_theme_stylebox_override("panel", UITheme.make_badge_style(b_bg, b_bd, 6, 5, 1))
		var badge_hb := HBoxContainer.new()
		badge_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_hb.add_theme_constant_override("separation", 3)
		var b_ic := "res://assets/icons/ui/check.png" if is_eq else ("res://assets/icons/ui/star.png" if owned else "res://assets/icons/ui/lock.png")
		badge_hb.add_child(UITheme.make_icon_rect(b_ic, Vector2(12, 12)))
		var b_txt := Label.new()
		b_txt.text = "EQUIPPED" if is_eq else ("OWNED" if owned else "LOCKED")
		b_txt.add_theme_font_override("font", UITheme.get_display_font())
		b_txt.add_theme_font_size_override("font_size", 10)
		b_txt.add_theme_color_override("font_color", Color(1, 1, 1))
		b_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_hb.add_child(b_txt)
		badge_pill.add_child(badge_hb)
		hdr_hb.add_child(badge_pill)
		card_vb.add_child(hdr_hb)

		# Framed stylized car illustration showcase
		var thumb_frame := PanelContainer.new()
		thumb_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_frame.custom_minimum_size = Vector2(0, 98)
		thumb_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accent_col := Color.from_string(str(c.get("accent", "#FFD426")), Color(0.45, 0.82, 1.0))
		thumb_frame.add_theme_stylebox_override("panel", UITheme.make_badge_style(body_col.darkened(0.60), accent_col.lerp(Color(1, 1, 1), 0.25), 8, 2, 2))
		# Icon rendered live from the car's own 3D model (distinct per car).
		var thumb := CarIcon.make(c)
		thumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if not owned:
			thumb.modulate = Color(0.88, 0.90, 0.96, 0.94)
		thumb_frame.add_child(thumb)
		card_vb.add_child(thumb_frame)

		# Car Name + Price with Coin Icon & Affordability color
		var bot_hb := HBoxContainer.new()
		bot_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bot_hb.add_theme_constant_override("separation", 4)
		var nm := Label.new()
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.text = str(c["name"])
		nm.add_theme_font_override("font", UITheme.get_display_font())
		nm.add_theme_font_size_override("font_size", 14)
		nm.add_theme_color_override("font_color", Color(1, 1, 1))
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bot_hb.add_child(nm)

		if not owned:
			bot_hb.add_child(UITheme.make_icon_rect("res://assets/icons/ui/coin.png", Vector2(15, 15)))
			var pr := Label.new()
			pr.text = "%d" % price
			pr.add_theme_font_override("font", UITheme.get_display_font())
			pr.add_theme_font_size_override("font_size", 14)
			pr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24) if can_afford else Color(1.0, 0.42, 0.42))
			pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bot_hb.add_child(pr)
		card_vb.add_child(bot_hb)

		# Compact Mini Stat Bars (SPD / ACC / HND)
		card_vb.add_child(_make_mini_stat_bar("SPD", int(stats["top_speed"]), Color(0.24, 0.86, 1.0)))
		card_vb.add_child(_make_mini_stat_bar("ACC", int(stats["accel"]), Color(0.32, 0.96, 0.56)))
		card_vb.add_child(_make_mini_stat_bar("HND", int(stats["handling"]), Color(1.0, 0.84, 0.18)))

		# Full-card transparent click button overlay
		var hit_btn := Button.new()
		hit_btn.flat = true
		hit_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var hover_sb := StyleBoxFlat.new()
		hover_sb.bg_color = Color(1, 1, 1, 0.10)
		hover_sb.set_corner_radius_all(10)
		hit_btn.add_theme_stylebox_override("hover", hover_sb)
		hit_btn.add_theme_stylebox_override("pressed", hover_sb)
		hit_btn.pressed.connect(func():
			_preview_car_id = cid
			AudioManager.play_ui_click(1.08)
			_refresh_all()
		)
		card.add_child(hit_btn)

		grid.add_child(card)
	tab_scroll_vbox.add_child(grid)

	# 4. Toy Cosmetics Strip (Paints, Toppers, Trails)
	var cos_hdr := Label.new()
	cos_hdr.text = "TOY COSMETICS (PAINTS, TOPPERS & TRAILS)"
	cos_hdr.add_theme_font_override("font", UITheme.get_display_font())
	cos_hdr.add_theme_font_size_override("font_size", 19)
	cos_hdr.add_theme_color_override("font_color", Color(0.42, 0.94, 1.0))
	tab_scroll_vbox.add_child(cos_hdr)

	for slot_info in [
		["paint", "paints", GameState.unlocked_paints, GameState.equipped_paint],
		["topper", "toppers", GameState.unlocked_toppers, GameState.equipped_topper],
		["trail", "trails", GameState.unlocked_trails, GameState.equipped_trail],
	]:
		var slot: String = slot_info[0]
		var cat_key: String = slot_info[1]
		var owned_arr: Array[String] = slot_info[2]
		var eq_id: String = slot_info[3]
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 6)
		for item in GameState.cosmetics_catalog.get(cat_key, []):
			var iid := str(item["id"])
			var price := int(item["price"])
			var is_owned := owned_arr.has(iid)
			var is_eq := (iid == eq_id)
			var can_afford := GameState.coins >= price
			var b := Button.new()
			b.add_theme_font_size_override("font_size", 14)
			b.add_theme_constant_override("icon_max_width", 18)
			b.text = str(item["name"]) + ("" if is_owned else (" (%d)" % price))
			if is_eq:
				b.icon = UITheme.get_icon("res://assets/icons/ui/check.png")
				UITheme.apply_button_variant(b, "success", 10)
			elif is_owned:
				UITheme.apply_button_variant(b, "blue", 10)
			else:
				b.icon = UITheme.get_icon("res://assets/icons/ui/coin.png" if can_afford else "res://assets/icons/ui/lock.png")
				UITheme.apply_button_variant(b, "slate" if can_afford else "danger", 10)
			b.disabled = (not is_owned and not can_afford)
			b.pressed.connect(func():
				if GameState.buy_or_equip_cosmetic(slot, iid, price):
					AudioManager.play_sfx("coin", 1.1, -5.0)
					_show_feedback("EQUIPPED %s!" % str(item["name"]).to_upper(), Color(0.32, 0.92, 1.0))
					_refresh_all()
			)
			row.add_child(b)
		tab_scroll_vbox.add_child(row)


func _on_pop_capsule() -> void:
	var res := GameState.roll_toy_capsule()
	if not res.get("ok", false):
		return
	capsule_modal.visible = true
	capsule_close_btn.visible = false
	capsule_title.text = "POPPING TOY CAPSULE..."
	capsule_result.text = "Wobble... Wobble... POP!"
	AudioManager.play_sfx("crate", 1.0, -3.0)

	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return
	AudioManager.play_sfx("capsule", 1.0, -2.0)
	capsule_title.text = str(res.get("name", "NEW TOY!")).to_upper()
	capsule_result.text = str(res.get("sub", ""))
	capsule_close_btn.visible = true
	if str(res.get("kind", "")) == "car":
		_preview_car_id = str(res["id"])
	_refresh_all()


func _build_upgrades_tab() -> void:
	var owned := GameState.unlocked_cars.has(_preview_car_id)
	var up := GameState.get_car_upgrades(_preview_car_id)
	var hdr := Label.new()
	hdr.text = "UPGRADE %s (LV 1 - 5)" % str(GameState.get_car_data(_preview_car_id).get("name", "")).to_upper()
	hdr.add_theme_font_override("font", UITheme.get_display_font())
	hdr.add_theme_font_size_override("font_size", 23)
	hdr.add_theme_color_override("font_color", Color(1, 0.88, 0.22))
	tab_scroll_vbox.add_child(hdr)

	if not owned:
		var warn := Label.new()
		warn.text = "Unlock this car first in the Cars & Capsules tab to upgrade it!"
		tab_scroll_vbox.add_child(warn)
		return

	var parts := [
		["engine", "ENGINE", "Boosts Top Speed & Acceleration", "res://assets/icons/upgrades/engine.png"],
		["tires", "TIRES", "Boosts Cornering & Drift Handling", "res://assets/icons/upgrades/tires.png"],
		["suspension", "SUSPENSION", "Boosts Ramp & Landing Stability", "res://assets/icons/upgrades/suspension.png"],
		["armor", "ARMOR", "Boosts Weight & Hit Resistance", "res://assets/icons/upgrades/armor.png"],
	]
	for p in parts:
		var key: String = p[0]
		var lv := int(up[key])
		var cost := GameState.get_upgrade_cost(_preview_car_id, key)

		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.10, 0.15, 0.28, 0.94), Color(0.45, 0.64, 0.92, 0.78), 14, 2, 12, 10))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		panel.add_child(row)

		row.add_child(UITheme.make_icon_rect(str(p[3]), Vector2(52, 52)))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		var t := Label.new()
		t.text = "%s   (LV %d / 5)" % [p[1], lv]
		t.add_theme_font_override("font", UITheme.get_display_font())
		t.add_theme_font_size_override("font_size", 19)
		info.add_child(t)

		var d := Label.new()
		d.text = p[2]
		d.add_theme_font_size_override("font_size", 13)
		d.add_theme_color_override("font_color", Color(0.82, 0.90, 1.0))
		info.add_child(d)

		# Level pip bar (1..5)
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 5)
		for i in range(1, 6):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(36, 8)
			pip.color = Color(0.28, 0.96, 0.56) if i <= lv else Color(0.22, 0.28, 0.40)
			pips.add_child(pip)
		info.add_child(pips)
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 48)
		if cost < 0:
			btn.text = "MAX LEVEL"
			btn.icon = UITheme.get_icon("res://assets/icons/ui/check.png")
			btn.expand_icon = true
			btn.disabled = true
			UITheme.apply_button_variant(btn, "success", 12)
		else:
			var can_afford := GameState.coins >= cost
			btn.text = ("UPGRADE (%d)" % cost) if can_afford else ("NEED %d" % cost)
			btn.icon = UITheme.get_icon("res://assets/icons/ui/coin.png" if can_afford else "res://assets/icons/ui/lock.png")
			btn.expand_icon = true
			btn.disabled = not can_afford
			UITheme.apply_button_variant(btn, "gold" if can_afford else "danger", 12)
			btn.pressed.connect(func():
				if GameState.upgrade_car(_preview_car_id, key):
					AudioManager.play_sfx("checkpoint", 1.2, -3.0)
					_show_feedback("%s UPGRADED TO LV %d!" % [p[1], lv + 1], Color(1.0, 0.84, 0.22))
					_refresh_all()
			)
		row.add_child(btn)
		tab_scroll_vbox.add_child(panel)


func _build_abilities_tab() -> void:
	# Balanced full-width Equipped Slots bar (2 equal half-width slot pills — zero empty right half!)
	var slot_row := HBoxContainer.new()
	slot_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_row.add_theme_constant_override("separation", 10)
	tab_scroll_vbox.add_child(slot_row)

	for s_idx in [0, 1]:
		var sid := GameState.equipped_abilities[s_idx]
		var has_ab := (sid != "")
		var ab_name := str(GameState.get_ability_data(sid).get("name", "Empty")).to_upper() if has_ab else "EMPTY SLOT"
		var s_panel := PanelContainer.new()
		s_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var s_bg := Color(0.08, 0.22, 0.18, 0.95) if has_ab else Color(0.08, 0.13, 0.24, 0.94)
		var s_bd := Color(0.34, 0.96, 0.62, 0.92) if has_ab else Color(0.40, 0.56, 0.80, 0.72)
		s_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(s_bg, s_bd, 12, 2, 12, 7))
		var s_hb := HBoxContainer.new()
		s_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_hb.add_theme_constant_override("separation", 8)
		s_panel.add_child(s_hb)

		var num_pill := PanelContainer.new()
		num_pill.add_theme_stylebox_override("panel", UITheme.make_badge_style(Color(0.14, 0.34, 0.54, 0.95), Color(0.45, 0.86, 1.0, 0.88), 7, 8, 2))
		var num_lbl := Label.new()
		num_lbl.text = "SLOT %d" % (s_idx + 1)
		num_lbl.add_theme_font_override("font", UITheme.get_display_font())
		num_lbl.add_theme_font_size_override("font_size", 12)
		num_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
		num_pill.add_child(num_lbl)
		s_hb.add_child(num_pill)

		if has_ab:
			s_hb.add_child(UITheme.make_icon_rect("res://assets/icons/abilities/%s.png" % sid, Vector2(24, 24)))
		var val_lbl := Label.new()
		val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_lbl.text = ab_name
		val_lbl.add_theme_font_override("font", UITheme.get_display_font())
		val_lbl.add_theme_font_size_override("font_size", 16)
		val_lbl.add_theme_color_override("font_color", Color(0.46, 0.98, 0.68) if has_ab else Color(0.70, 0.80, 0.94))
		s_hb.add_child(val_lbl)

		if has_ab:
			var st_lbl := Label.new()
			st_lbl.text = "LV %d" % GameState.get_ability_level(sid)
			st_lbl.add_theme_font_override("font", UITheme.get_display_font())
			st_lbl.add_theme_font_size_override("font_size", 13)
			st_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
			s_hb.add_child(st_lbl)
		slot_row.add_child(s_panel)

	var effect_previews := {
		"coin_magnet": {
			"accent": Color(1.0, 0.42, 0.42),
			"tiers": ["Lv1: 4.5m Pull", "Lv2: 6.5m Pull", "Lv3: 9.0m Pull"],
		},
		"double_drift": {
			"accent": Color(0.24, 0.88, 1.0),
			"tiers": ["Lv1: 1.6x Charge", "Lv2: 1.8x Charge", "Lv3: 2.0x Charge"],
		},
		"super_hop": {
			"accent": Color(0.34, 0.96, 0.54),
			"tiers": ["Lv1: High Hop", "Lv2: +Air Boost", "Lv3: Super Launch"],
		},
		"quick_repair": {
			"accent": Color(1.0, 0.84, 0.22),
			"tiers": ["Lv1: Clear Slow", "Lv2: +Mini Burst", "Lv3: +Turbo Burst"],
		},
	}

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	tab_scroll_vbox.add_child(grid)

	for ab in GameState.abilities_catalog:
		var ab_id := str(ab["id"])
		var lv := GameState.get_ability_level(ab_id)
		var is_active := (str(ab["kind"]) == "Active")
		var is_equipped := (GameState.equipped_abilities[0] == ab_id or GameState.equipped_abilities[1] == ab_id)
		var meta: Dictionary = effect_previews.get(ab_id, {"accent": Color(0.45, 0.72, 1.0), "tiers": ["Lv1: Base", "Lv2: Enhanced", "Lv3: Max"]})
		var accent: Color = meta["accent"]
		var tiers: Array = meta["tiers"]

		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var card_bg := accent.darkened(0.76)
		card_bg.a = 0.96
		var border_col := Color(0.36, 0.98, 0.64) if is_equipped else accent.lerp(Color(0.75, 0.88, 1.0), 0.30)
		panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(card_bg, border_col, 14, 3 if is_equipped else 2, 11, 7))

		var card_vb := VBoxContainer.new()
		card_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_vb.add_theme_constant_override("separation", 5)
		panel.add_child(card_vb)

		# Top Body: Framed 68x68 Icon (left) + Full-Width Title, Type/State Badges & Glowing Level Pips (right)
		var top_hb := HBoxContainer.new()
		top_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_hb.add_theme_constant_override("separation", 10)
		card_vb.add_child(top_hb)

		var icon_frame := PanelContainer.new()
		icon_frame.custom_minimum_size = Vector2(68, 68)
		icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_frame.add_theme_stylebox_override("panel", UITheme.make_badge_style(accent.darkened(0.62), accent, 12, 4, 4))
		icon_frame.add_child(UITheme.make_icon_rect("res://assets/icons/abilities/%s.png" % ab_id, Vector2(58, 58)))
		top_hb.add_child(icon_frame)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_vb.add_theme_constant_override("separation", 6)
		top_hb.add_child(info_vb)

		# Row 1: Bold Title (left) + PASSIVE / ACTIVE Badge (right)
		var title_row := HBoxContainer.new()
		title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_theme_constant_override("separation", 6)
		info_vb.add_child(title_row)

		var n_lbl := Label.new()
		n_lbl.text = str(ab["name"]).to_upper()
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.add_theme_font_override("font", UITheme.get_display_font())
		n_lbl.add_theme_font_size_override("font_size", 19)
		n_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
		n_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.14, 0.90))
		n_lbl.add_theme_constant_override("outline_size", 3)
		title_row.add_child(n_lbl)

		var kind_col := Color(1.0, 0.62, 0.16) if is_active else Color(0.24, 0.86, 1.0)
		var kind_pill := PanelContainer.new()
		kind_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kind_pill.add_theme_stylebox_override("panel", UITheme.make_badge_style(kind_col.darkened(0.66), kind_col, 7, 8, 2))
		var kind_lbl := Label.new()
		kind_lbl.text = str(ab["kind"]).to_upper()
		kind_lbl.add_theme_font_override("font", UITheme.get_display_font())
		kind_lbl.add_theme_font_size_override("font_size", 11)
		kind_lbl.add_theme_color_override("font_color", kind_col.lightened(0.35))
		kind_pill.add_child(kind_lbl)
		title_row.add_child(kind_pill)

		# Row 2: State/Level Badge + 3-Segment Glowing Level Pips + Price/Equipped Tag filling full width
		var lv_row := HBoxContainer.new()
		lv_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv_row.add_theme_constant_override("separation", 6)
		info_vb.add_child(lv_row)

		var lv_col := Color(0.32, 0.96, 0.58) if is_equipped else (Color(0.36, 0.82, 1.0) if lv > 0 else Color(0.92, 0.44, 0.48))
		var lv_pill := PanelContainer.new()
		lv_pill.add_theme_stylebox_override("panel", UITheme.make_badge_style(lv_col.darkened(0.68), lv_col, 7, 8, 2))
		var lv_lbl := Label.new()
		lv_lbl.text = "EQUIPPED" if is_equipped else (("LV %d / 3" % lv) if lv > 0 else "LOCKED")
		lv_lbl.add_theme_font_override("font", UITheme.get_display_font())
		lv_lbl.add_theme_font_size_override("font_size", 11)
		lv_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
		lv_pill.add_child(lv_lbl)
		lv_row.add_child(lv_pill)

		var pips_row := HBoxContainer.new()
		pips_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pips_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pips_row.add_theme_constant_override("separation", 5)
		for pi in range(1, 4):
			var pip := PanelContainer.new()
			pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pip.custom_minimum_size = Vector2(0, 14)
			var pcol := accent if pi <= lv else Color(0.16, 0.22, 0.34, 0.92)
			var pbd := accent.lightened(0.32) if pi <= lv else Color(0.38, 0.48, 0.66, 0.65)
			pip.add_theme_stylebox_override("panel", UITheme.make_badge_style(pcol, pbd, 5, 0, 0))
			pips_row.add_child(pip)
		lv_row.add_child(pips_row)

		# Middle: Full-width crisp description banner stretching cleanly across the entire card
		var desc_box := PanelContainer.new()
		desc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_box.add_theme_stylebox_override("panel", UITheme.make_badge_style(Color(0.05, 0.08, 0.16, 0.72), accent.darkened(0.35), 9, 10, 6))
		var desc := Label.new()
		desc.text = str(ab["desc"])
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 13)
		desc.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
		desc_box.add_child(desc)
		card_vb.add_child(desc_box)

		# Effect Scaling Tier Pills (3 evenly balanced pills filling full card width)
		var prev_row := HBoxContainer.new()
		prev_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prev_row.add_theme_constant_override("separation", 6)
		card_vb.add_child(prev_row)
		for ti in range(tiers.size()):
			var is_cur := (lv == ti + 1)
			var is_done := (lv > ti + 1)
			var t_pill := PanelContainer.new()
			t_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var t_bg := accent.darkened(0.62) if is_cur else (Color(0.08, 0.24, 0.18, 0.92) if is_done else Color(0.06, 0.10, 0.19, 0.92))
			var t_bd := Color(1.0, 0.88, 0.28) if is_cur else (Color(0.34, 0.94, 0.58) if is_done else Color(0.34, 0.48, 0.72, 0.55))
			t_pill.add_theme_stylebox_override("panel", UITheme.make_badge_style(t_bg, t_bd, 7, 5, 4))
			var tl := Label.new()
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tl.text = str(tiers[ti])
			tl.add_theme_font_override("font", UITheme.get_display_font())
			tl.add_theme_font_size_override("font_size", 11)
			tl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.34) if is_cur else (Color(0.45, 0.98, 0.65) if is_done else Color(0.76, 0.84, 0.96)))
			t_pill.add_child(tl)
			prev_row.add_child(t_pill)

		# Action Row: Unlock/Upgrade + Slot 1/2 Equip Buttons filling full card width cleanly
		var btn_row := HBoxContainer.new()
		btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_row.add_theme_constant_override("separation", 6)
		card_vb.add_child(btn_row)

		var buy_btn := Button.new()
		buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_btn.custom_minimum_size = Vector2(124, 42)
		var buy_txt := ""
		var buy_icon := ""
		if lv == 0:
			var price := int(ab["price"])
			var can_afford := GameState.coins >= price
			buy_txt = ("UNLOCK (%d)" % price) if can_afford else ("NEED %d" % price)
			buy_icon = "res://assets/icons/ui/coin.png" if can_afford else "res://assets/icons/ui/lock.png"
			buy_btn.disabled = not can_afford
			UITheme.apply_button_variant(buy_btn, "gold" if can_afford else "danger", 10)
		elif lv < 3:
			var up_cost := int((ab["upgrade_costs"] as Array)[lv - 1])
			var can_afford := GameState.coins >= up_cost
			buy_txt = ("UPGRADE (%d)" % up_cost) if can_afford else ("NEED %d" % up_cost)
			buy_icon = "res://assets/icons/ui/coin.png" if can_afford else "res://assets/icons/ui/lock.png"
			buy_btn.disabled = not can_afford
			UITheme.apply_button_variant(buy_btn, "gold" if can_afford else "danger", 10)
		else:
			buy_txt = "MAX LV 3"
			buy_icon = "res://assets/icons/ui/check.png"
			buy_btn.disabled = true
			UITheme.apply_button_variant(buy_btn, "success", 10)
		_build_centered_icon_btn(buy_btn, buy_icon, buy_txt, 20, 14)
		buy_btn.pressed.connect(func():
			if GameState.buy_or_upgrade_ability(ab_id):
				AudioManager.play_sfx("capsule", 1.1, -3.0)
				_show_feedback("%s %s!" % [str(ab["name"]).to_upper(), "UNLOCKED" if lv == 0 else ("LV %d" % (lv + 1))], Color(1.0, 0.84, 0.22))
				_refresh_all()
		)
		btn_row.add_child(buy_btn)

		if lv > 0:
			for slot_idx in [0, 1]:
				var eq_btn := Button.new()
				eq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				eq_btn.custom_minimum_size = Vector2(78, 42)
				var is_here := (GameState.equipped_abilities[slot_idx] == ab_id)
				var eq_txt := ("S%d ON" % (slot_idx + 1)) if is_here else ("SLOT %d" % (slot_idx + 1))
				UITheme.apply_button_variant(eq_btn, "success" if is_here else "blue", 10)
				_build_centered_icon_btn(eq_btn, "res://assets/icons/ui/check.png" if is_here else "", eq_txt, 16, 13)
				eq_btn.pressed.connect(func():
					GameState.equip_ability_slot(slot_idx, "" if is_here else ab_id)
					AudioManager.play_sfx("coin", 1.0, -5.0)
					_show_feedback("%s %s" % [str(ab["name"]).to_upper(), ("REMOVED" if is_here else ("EQUIPPED SLOT %d" % (slot_idx + 1)))], Color(0.32, 0.96, 0.62))
					_refresh_all()
				)
				btn_row.add_child(eq_btn)

		grid.add_child(panel)


func _build_centered_icon_btn(btn: Button, icon_path: String, label_text: String, icon_px: int, font_px: int) -> void:
	btn.text = ""
	btn.icon = null
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(center)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(hb)
	if icon_path != "":
		hb.add_child(UITheme.make_icon_rect(icon_path, Vector2(icon_px, icon_px)))
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_override("font", UITheme.get_display_font())
	lbl.add_theme_font_size_override("font_size", font_px)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.14, 0.94))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)
