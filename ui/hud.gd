extends CanvasLayer

signal pause_requested
signal respawn_requested
signal powerup_pressed
signal ability_pressed
signal look_back_changed(active: bool)

@onready var root_margin: MarginContainer = $RootMargin
@onready var pos_label: Label = $RootMargin/MainVBox/TopBar/LeftPanel/LeftHBox/PosBox/PosLabel
@onready var lap_label: Label = $RootMargin/MainVBox/TopBar/LeftPanel/LeftHBox/LapLabel
@onready var time_label: Label = $RootMargin/MainVBox/TopBar/LeftPanel/LeftHBox/TimeLabel
@onready var coin_label: Label = $RootMargin/MainVBox/TopBar/LeftPanel/LeftHBox/CoinBox/CoinLabel
@onready var speed_label: Label = $RootMargin/MainVBox/TopBar/RightHBox/SpeedPanel/SpeedVBox/SpeedLabel
@onready var status_label: Label = $RootMargin/MainVBox/TopBar/RightHBox/SpeedPanel/SpeedVBox/StatusLabel
@onready var respawn_btn: Button = $RootMargin/MainVBox/TopBar/RightHBox/RespawnBtn
@onready var pause_btn: Button = $RootMargin/MainVBox/TopBar/RightHBox/PauseBtn

@onready var offtrack_panel: PanelContainer = $RootMargin/MainVBox/OffTrackPanel
@onready var offtrack_label: Label = $RootMargin/MainVBox/OffTrackPanel/OffTrackLabel

@onready var banner_label: Label = $RootMargin/MainVBox/CenterOverlay/BannerLabel
@onready var toast_label: Label = $RootMargin/MainVBox/CenterOverlay/ToastLabel

@onready var hyper_label: Label = $RootMargin/MainVBox/BottomBar/CenterDriftBox/HyperLabel
@onready var hyper_bar: ProgressBar = $RootMargin/MainVBox/BottomBar/CenterDriftBox/HyperBar
@onready var drift_label: Label = $RootMargin/MainVBox/BottomBar/CenterDriftBox/DriftLabel
@onready var drift_bar: ProgressBar = $RootMargin/MainVBox/BottomBar/CenterDriftBox/DriftBar

@onready var left_touch_holder: Control = $RootMargin/MainVBox/BottomBar/LeftTouchHolder
@onready var steer_buttons_box: HBoxContainer = $RootMargin/MainVBox/BottomBar/LeftTouchHolder/SteerButtonsBox
@onready var left_btn: Button = $RootMargin/MainVBox/BottomBar/LeftTouchHolder/SteerButtonsBox/LeftBtn
@onready var right_btn: Button = $RootMargin/MainVBox/BottomBar/LeftTouchHolder/SteerButtonsBox/RightBtn
@onready var virtual_joystick: Control = $RootMargin/MainVBox/BottomBar/LeftTouchHolder/VirtualJoystick

@onready var right_touch_holder: HBoxContainer = $RootMargin/MainVBox/BottomBar/RightTouchHolder
@onready var ability_btn: Button = $RootMargin/MainVBox/BottomBar/RightTouchHolder/AbilityBtn
@onready var powerup_btn: Button = $RootMargin/MainVBox/BottomBar/RightTouchHolder/PowerUpBtn
@onready var drift_btn: Button = $RootMargin/MainVBox/BottomBar/RightTouchHolder/DriftBtn

var _car: Node = null
var _equipped_car_name: String = "TURBO ZIP"
var _left_held: bool = false
var _right_held: bool = false
var _banner_timer: float = 0.0
var _toast_timer: float = 0.0
var _drift_fill_style: StyleBoxFlat
var _hyper_fill_style: StyleBoxFlat
var _speed_lines: Control = null
var _last_pos: int = -1
var _last_total: int = -1
var _last_kmh: int = -1
var _last_speed_state: int = -1
var _last_cd_sec: int = -1
var _last_hyper_state: int = -1
var _last_drift_tier: int = -1
var _last_drift_active: int = -1
var _last_offtrack_msg: String = "__init__"
var _victory_overlay: Control = null
var _victory_title_lbl: Label = null
var _victory_name_lbl: Label = null
var _victory_role_lbl: Label = null
var _victory_time_lbl: Label = null
var _victory_phase_lbl: Label = null
var _victory_car_tex: TextureRect = null


class SpeedLinesOverlay extends Control:
	var intensity: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if intensity > 0.01:
			_t += delta * 18.0
			queue_redraw()
		elif visible:
			visible = false

	func set_boost_active(active: bool, delta: float) -> void:
		var target := 1.0 if active else 0.0
		intensity = lerpf(intensity, target, clampf(delta * (10.0 if active else 5.5), 0.0, 1.0))
		if intensity > 0.01:
			visible = true

	func _draw() -> void:
		if intensity <= 0.01:
			return
		var c := size * 0.5
		var max_r := c.length()
		var n_lines := 26
		for i in range(n_lines):
			var ang := (float(i) / float(n_lines)) * TAU + sin(_t * 0.35 + float(i)) * 0.03
			var dir := Vector2(cos(ang), sin(ang))
			var pulse := 0.65 + 0.35 * sin(_t + float(i) * 1.7)
			var inner_r := max_r * lerpf(0.76, 0.56, intensity * pulse)
			var outer_r := max_r * 1.04
			var col := Color(0.78, 0.96, 1.0, intensity * 0.34 * pulse) if (i % 2 == 0) else Color(1.0, 0.92, 0.65, intensity * 0.28 * pulse)
			draw_line(c + dir * inner_r, c + dir * outer_r, col, 2.5 + intensity * 1.8, true)


func _ready() -> void:
	_speed_lines = SpeedLinesOverlay.new()
	_speed_lines.name = "SpeedLinesOverlay"
	_speed_lines.visible = false
	add_child(_speed_lines)
	move_child(_speed_lines, 0)

	root_margin.theme = UITheme.get_theme()
	_apply_fonts_and_styles()
	_refresh_equipped_car_name()

	pause_btn.pressed.connect(func(): pause_requested.emit())
	respawn_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.05)
		respawn_requested.emit()
	)
	powerup_btn.pressed.connect(func(): powerup_pressed.emit())
	ability_btn.pressed.connect(func(): ability_pressed.emit())

	# Rear-view / Look-back hold button (for backward rocket aiming on touch/mouse)
	var look_back_btn := Button.new()
	look_back_btn.name = "LookBackBtn"
	look_back_btn.text = "REAR"
	look_back_btn.tooltip_text = "Hold (or C/V) to look back & fire rockets backward"
	look_back_btn.custom_minimum_size = Vector2(68.0, 52.0)
	look_back_btn.focus_mode = Control.FOCUS_NONE
	look_back_btn.add_theme_font_size_override("font_size", 14)
	var lb_sb := StyleBoxFlat.new()
	lb_sb.bg_color = Color(0.14, 0.22, 0.38, 0.90)
	lb_sb.border_color = Color(0.32, 0.85, 1.0, 0.85)
	lb_sb.set_border_width_all(2)
	lb_sb.set_corner_radius_all(12)
	look_back_btn.add_theme_stylebox_override("normal", lb_sb)
	var lb_pressed := lb_sb.duplicate() as StyleBoxFlat
	lb_pressed.bg_color = Color(0.24, 0.48, 0.78, 0.96)
	look_back_btn.add_theme_stylebox_override("pressed", lb_pressed)
	look_back_btn.add_theme_stylebox_override("hover", lb_pressed)
	look_back_btn.button_down.connect(func(): look_back_changed.emit(true))
	look_back_btn.button_up.connect(func(): look_back_changed.emit(false))
	var top_right := respawn_btn.get_parent()
	top_right.add_child(look_back_btn)
	top_right.move_child(look_back_btn, respawn_btn.get_index())

	left_btn.button_down.connect(_on_left_down)
	left_btn.button_up.connect(_on_left_up)
	right_btn.button_down.connect(_on_right_down)
	right_btn.button_up.connect(_on_right_up)
	drift_btn.button_down.connect(_on_drift_down)
	drift_btn.button_up.connect(_on_drift_up)

	if virtual_joystick.has_signal("steer_changed"):
		virtual_joystick.steer_changed.connect(_on_joystick_steer)

	GameState.settings_changed.connect(_refresh_touch_layout)
	_refresh_touch_layout()
	_refresh_active_ability_button()

	banner_label.visible = false
	toast_label.visible = false
	offtrack_panel.visible = false


func _refresh_equipped_car_name() -> void:
	var cdata := GameState.get_car_data(GameState.selected_car_id)
	_equipped_car_name = str(cdata.get("name", "Turbo Zip")).to_upper()
	if hyper_label:
		hyper_label.text = _equipped_car_name


func _apply_fonts_and_styles() -> void:
	var disp := UITheme.get_display_font()
	var body := UITheme.get_body_font()

	for lbl in [pos_label, lap_label, time_label, coin_label, speed_label, drift_label, hyper_label, offtrack_label]:
		lbl.add_theme_font_override("font", disp)
	status_label.add_theme_font_override("font", body)
	banner_label.add_theme_font_override("font", disp)
	toast_label.add_theme_font_override("font", disp)

	pos_label.add_theme_font_size_override("font_size", 23)
	lap_label.add_theme_font_size_override("font_size", 21)
	time_label.add_theme_font_size_override("font_size", 19)
	coin_label.add_theme_font_size_override("font_size", 20)
	speed_label.add_theme_font_size_override("font_size", 25)
	status_label.add_theme_font_size_override("font_size", 13)
	offtrack_label.add_theme_font_size_override("font_size", 22)
	banner_label.add_theme_font_size_override("font_size", 58)
	toast_label.add_theme_font_size_override("font_size", 26)
	drift_label.add_theme_font_size_override("font_size", 15)
	hyper_label.add_theme_font_size_override("font_size", 16)

	var left_panel := get_node_or_null("RootMargin/MainVBox/TopBar/LeftPanel") as PanelContainer
	if left_panel:
		left_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.12, 0.24, 0.88), Color(0.98, 0.84, 0.26, 0.92), 14, 2, 14, 8))
	var speed_panel := get_node_or_null("RootMargin/MainVBox/TopBar/RightHBox/SpeedPanel") as PanelContainer
	if speed_panel:
		speed_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.12, 0.24, 0.88), Color(0.32, 0.86, 1.0, 0.90), 14, 2, 14, 6))

	offtrack_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.58, 0.10, 0.14, 0.92), Color(1.0, 0.88, 0.22, 1.0), 14, 3, 18, 8))

	# Crisp icon buttons for Respawn & Pause
	respawn_btn.icon = UITheme.get_icon("res://assets/icons/ui/respawn.png")
	respawn_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	respawn_btn.expand_icon = true
	UITheme.apply_button_variant(respawn_btn, "slate", 14)

	pause_btn.icon = UITheme.get_icon("res://assets/icons/ui/pause.png")
	pause_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_btn.expand_icon = true
	UITheme.apply_button_variant(pause_btn, "primary", 14)

	var steer_norm := UITheme.make_panel_style(Color(0.10, 0.18, 0.32, 0.82), Color(1.0, 0.85, 0.24, 0.94), 20, 3, 12, 12)
	var steer_press := UITheme.make_panel_style(Color(0.24, 0.56, 0.95, 0.95), Color(1.0, 0.96, 0.60, 1.0), 20, 3, 12, 12)
	for b in [left_btn, right_btn]:
		b.add_theme_stylebox_override("normal", steer_norm)
		b.add_theme_stylebox_override("hover", steer_norm)
		b.add_theme_stylebox_override("pressed", steer_press)
		b.add_theme_font_size_override("font_size", 34)

	var drift_norm := UITheme.make_panel_style(Color(0.96, 0.44, 0.12, 0.88), Color(1.0, 0.88, 0.32, 0.98), 22, 3, 14, 14)
	var drift_press := UITheme.make_panel_style(Color(1.0, 0.62, 0.12, 0.98), Color(1.0, 1.0, 0.72, 1.0), 22, 3, 14, 14)
	drift_btn.add_theme_stylebox_override("normal", drift_norm)
	drift_btn.add_theme_stylebox_override("hover", drift_norm)
	drift_btn.add_theme_stylebox_override("pressed", drift_press)

	var pwr_norm := UITheme.make_panel_style(Color(0.46, 0.18, 0.76, 0.88), Color(0.92, 0.76, 1.0, 0.96), 22, 3, 10, 8)
	var pwr_press := UITheme.make_panel_style(Color(0.66, 0.28, 0.94, 0.98), Color(1.0, 0.92, 1.0, 1.0), 22, 3, 10, 8)
	powerup_btn.add_theme_stylebox_override("normal", pwr_norm)
	powerup_btn.add_theme_stylebox_override("hover", pwr_norm)
	powerup_btn.add_theme_stylebox_override("pressed", pwr_press)
	powerup_btn.add_theme_font_size_override("font_size", 14)

	var ab_norm := UITheme.make_panel_style(Color(0.14, 0.70, 0.42, 0.88), Color(0.75, 1.0, 0.82, 0.96), 20, 3, 8, 8)
	ability_btn.add_theme_stylebox_override("normal", ab_norm)
	ability_btn.add_theme_stylebox_override("hover", ab_norm)
	ability_btn.add_theme_font_size_override("font_size", 15)

	_drift_fill_style = StyleBoxFlat.new()
	_drift_fill_style.bg_color = Color(0.24, 0.86, 1.0)
	_drift_fill_style.set_corner_radius_all(6)
	drift_bar.add_theme_stylebox_override("fill", _drift_fill_style)

	_hyper_fill_style = StyleBoxFlat.new()
	_hyper_fill_style.bg_color = Color(1.0, 0.82, 0.16)
	_hyper_fill_style.set_corner_radius_all(6)
	hyper_bar.add_theme_stylebox_override("fill", _hyper_fill_style)


func _refresh_active_ability_button() -> void:
	var ab := GameState.get_active_equipped_ability()
	if ab == "":
		ability_btn.visible = false
	else:
		ability_btn.visible = true
		ability_btn.text = "HOP" if ab == "super_hop" else "FIX"
		ability_btn.icon = UITheme.get_icon("res://assets/icons/abilities/%s.png" % ab)
		ability_btn.expand_icon = true


func bind_car(car_node: Node) -> void:
	_car = car_node
	_refresh_equipped_car_name()


func _refresh_touch_layout() -> void:
	var mode := GameState.steering_mode
	var show_touch := (mode != "off")
	left_touch_holder.visible = show_touch
	right_touch_holder.visible = show_touch
	steer_buttons_box.visible = (mode == "buttons")
	virtual_joystick.visible = (mode == "joystick")
	if not show_touch and _car:
		_car.set_touch_steer(0.0)
		_car.set_touch_drift(false)


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			banner_label.visible = false
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.visible = false
	if _speed_lines != null and _car != null and is_instance_valid(_car):
		var boosting := (float(_car.get("boost_timer")) > 0.0) or bool(_car.get("is_hyper"))
		_speed_lines.call("set_boost_active", boosting, delta)


const PLACE_SUFFIXES: Array[String] = ["ST", "ND", "RD", "TH"]


func update_position(place: int, total: int) -> void:
	if place == _last_pos and total == _last_total:
		return
	_last_pos = place
	_last_total = total
	var suf: String = PLACE_SUFFIXES[clampi(place - 1, 0, 3)]
	pos_label.text = "%d%s/%d" % [place, suf, total]


func update_lap(lap: int, total: int) -> void:
	lap_label.text = "LAP %d/%d" % [lap, total]


func update_timer(seconds: float) -> void:
	time_label.text = GameState.format_time(seconds)


func update_coins(amount: int) -> void:
	coin_label.text = "%d" % amount


func update_powerup(short_name: String, powerup_id: String = "") -> void:
	if short_name == "":
		powerup_btn.text = ""
		powerup_btn.icon = UITheme.get_icon("res://assets/icons/ui/powerup_box.png")
		powerup_btn.modulate = Color(0.82, 0.84, 0.94, 0.82)
	else:
		powerup_btn.text = short_name
		var tex := UITheme.get_icon("res://assets/icons/powerups/%s.png" % powerup_id) if powerup_id != "" else null
		powerup_btn.icon = tex if tex != null else UITheme.get_icon("res://assets/icons/ui/powerup_box.png")
		powerup_btn.modulate = Color(1, 1, 1, 1)


func update_offtrack_guide(show_guide: bool, msg: String) -> void:
	var key := ("1:" + msg) if show_guide else "0:"
	if key == _last_offtrack_msg:
		return
	_last_offtrack_msg = key
	offtrack_panel.visible = show_guide
	if show_guide:
		offtrack_label.text = msg


func update_ability_cooldown(cd: float) -> void:
	if not ability_btn.visible:
		return
	var cd_sec := int(ceil(cd)) if cd > 0.0 else 0
	if cd_sec == _last_cd_sec:
		return
	_last_cd_sec = cd_sec
	ability_btn.disabled = cd_sec > 0
	if cd_sec > 0:
		ability_btn.text = "%ds" % cd_sec
	else:
		var ab := GameState.get_active_equipped_ability()
		ability_btn.text = "HOP" if ab == "super_hop" else "FIX"


func update_speed(kmh: int, is_boosting: bool, in_slow_zone: bool) -> void:
	if kmh != _last_kmh:
		_last_kmh = kmh
		speed_label.text = "%d KM/H" % kmh
	var st := 0 if is_boosting else (1 if in_slow_zone else (2 if GameState.auto_accelerate else 3))
	if st == _last_speed_state:
		return
	_last_speed_state = st
	match st:
		0:
			status_label.text = "TURBO BOOST!"
			status_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.18))
		1:
			status_label.text = "SLOWED!"
			status_label.add_theme_color_override("font_color", Color(0.98, 0.45, 0.65))
		2:
			status_label.text = "AUTO-GAS ON"
			status_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.62))
		_:
			status_label.text = "MANUAL GAS"
			status_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.98))


func update_hyper_gauge(ratio: float, is_hyper: bool) -> void:
	hyper_bar.value = ratio * 100.0
	var hs := 1 if is_hyper else 0
	if hs == _last_hyper_state:
		return
	_last_hyper_state = hs
	if is_hyper:
		hyper_label.text = "%s  •  HYPER!" % _equipped_car_name
		hyper_label.add_theme_color_override("font_color", Color(0.24, 0.96, 1.0))
		_hyper_fill_style.bg_color = Color(0.24, 0.96, 1.0)
	else:
		hyper_label.text = _equipped_car_name
		hyper_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
		_hyper_fill_style.bg_color = Color(1.0, 0.82, 0.16)


func update_drift_gauge(is_drifting: bool, ratio: float, tier: int) -> void:
	drift_bar.value = ratio * 100.0
	var da := 1 if is_drifting else 0
	if da != _last_drift_active:
		_last_drift_active = da
		drift_bar.modulate.a = 1.0 if is_drifting else 0.45
	if tier == _last_drift_tier:
		return
	_last_drift_tier = tier
	if tier >= 2:
		drift_label.text = "SUPER TURBO!"
		drift_label.add_theme_color_override("font_color", Color(1.0, 0.64, 0.12))
		_drift_fill_style.bg_color = Color(1.0, 0.56, 0.08)
	elif tier >= 1:
		drift_label.text = "MINI TURBO!"
		drift_label.add_theme_color_override("font_color", Color(0.24, 0.90, 1.0))
		_drift_fill_style.bg_color = Color(0.20, 0.86, 1.0)
	else:
		drift_label.text = "DRIFT TURBO"
		drift_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
		_drift_fill_style.bg_color = Color(0.98, 0.88, 0.35)


func show_banner(text: String, color: Color, duration: float = 1.0) -> void:
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", color)
	banner_label.visible = true
	_banner_timer = duration


func show_toast(text: String, color: Color, duration: float = 1.4) -> void:
	toast_label.text = text
	toast_label.add_theme_color_override("font_color", color)
	toast_label.visible = true
	_toast_timer = duration


func _ensure_victory_overlay() -> void:
	if _victory_overlay != null:
		return
	var disp := UITheme.get_display_font()
	var body := UITheme.get_body_font()

	_victory_overlay = Control.new()
	_victory_overlay.name = "VictoryCutsceneOverlay"
	_victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_overlay.visible = false
	add_child(_victory_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 24)
	_victory_overlay.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	# Top celebration banner
	var top_center := CenterContainer.new()
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_center)

	var top_panel := PanelContainer.new()
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.10, 0.22, 0.88), Color(1.0, 0.84, 0.20, 0.98), 18, 3, 22, 10))
	top_center.add_child(top_panel)

	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_row)

	var trophy_icon := UITheme.make_icon_rect("res://assets/icons/ui/trophy.png", Vector2(36, 36))
	top_row.add_child(trophy_icon)

	_victory_title_lbl = Label.new()
	_victory_title_lbl.add_theme_font_override("font", disp)
	_victory_title_lbl.add_theme_font_size_override("font_size", 32)
	_victory_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	_victory_title_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.10, 0.96))
	_victory_title_lbl.add_theme_constant_override("outline_size", 6)
	_victory_title_lbl.text = "FINISH!  •  RACE WINNER"
	top_row.add_child(_victory_title_lbl)

	_victory_time_lbl = Label.new()
	_victory_time_lbl.add_theme_font_override("font", disp)
	_victory_time_lbl.add_theme_font_size_override("font_size", 22)
	_victory_time_lbl.add_theme_color_override("font_color", Color(0.42, 0.95, 1.0))
	_victory_time_lbl.text = "00:00.00"
	top_row.add_child(_victory_time_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(spacer)

	# Bottom winner spotlight card (leaves center open for 3D winner car + confetti + trophy!)
	var bot_center := CenterContainer.new()
	bot_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bot_center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.11, 0.23, 0.92), Color(1.0, 0.84, 0.22, 0.96), 20, 3, 20, 12))
	bot_center.add_child(card)

	var card_row := HBoxContainer.new()
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_row.add_theme_constant_override("separation", 16)
	card.add_child(card_row)

	_victory_car_tex = TextureRect.new()
	_victory_car_tex.custom_minimum_size = Vector2(64, 64)
	_victory_car_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_victory_car_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card_row.add_child(_victory_car_tex)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	card_row.add_child(text_col)

	_victory_name_lbl = Label.new()
	_victory_name_lbl.add_theme_font_override("font", disp)
	_victory_name_lbl.add_theme_font_size_override("font_size", 30)
	_victory_name_lbl.add_theme_color_override("font_color", Color.WHITE)
	_victory_name_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.10, 0.95))
	_victory_name_lbl.add_theme_constant_override("outline_size", 5)
	text_col.add_child(_victory_name_lbl)

	_victory_role_lbl = Label.new()
	_victory_role_lbl.add_theme_font_override("font", disp)
	_victory_role_lbl.add_theme_font_size_override("font_size", 17)
	text_col.add_child(_victory_role_lbl)

	_victory_phase_lbl = Label.new()
	_victory_phase_lbl.add_theme_font_override("font", body)
	_victory_phase_lbl.add_theme_font_size_override("font_size", 14)
	_victory_phase_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0, 0.92))
	_victory_phase_lbl.text = "SLOW-MO REPLAY"
	card_row.add_child(_victory_phase_lbl)


func show_victory_cutscene(winner_info: Dictionary) -> void:
	_ensure_victory_overlay()
	root_margin.visible = false
	offtrack_panel.visible = false
	banner_label.visible = false
	toast_label.visible = false
	if _speed_lines != null:
		_speed_lines.visible = false

	var w_name := str(winner_info.get("name", "RACER")).to_upper()
	var w_car_id := str(winner_info.get("car_id", "turbo_zip"))
	var w_is_player := bool(winner_info.get("is_player", false))
	var w_team := int(winner_info.get("team_id", 1))
	var w_time := float(winner_info.get("finish_time", 0.0))

	_victory_name_lbl.text = w_name
	_victory_time_lbl.text = "  •  " + GameState.format_time(w_time)
	_victory_car_tex.texture = UITheme.get_car_thumb(w_car_id)

	if w_is_player:
		_victory_title_lbl.text = "VICTORY!  •  1ST PLACE"
		_victory_role_lbl.text = "YOU WIN THE RACE!"
		_victory_role_lbl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.62))
	elif w_team == 0:
		_victory_title_lbl.text = "TEAM VICTORY!  •  1ST PLACE"
		_victory_role_lbl.text = "CO-OP ALLY CROSSED FIRST!"
		_victory_role_lbl.add_theme_color_override("font_color", Color(0.34, 0.96, 0.68))
	else:
		_victory_title_lbl.text = "FINISH!  •  WINNER CROWNED"
		_victory_role_lbl.text = "RIVAL BOT TAKES 1ST PLACE"
		_victory_role_lbl.add_theme_color_override("font_color", Color(1.0, 0.68, 0.24))

	_victory_phase_lbl.text = "SLOW-MO REPLAY"
	_victory_overlay.visible = true


func set_victory_phase_text(msg: String) -> void:
	if _victory_phase_lbl != null:
		_victory_phase_lbl.text = msg


func hide_victory_cutscene(restore_hud: bool = false) -> void:
	if _victory_overlay != null:
		_victory_overlay.visible = false
	root_margin.visible = restore_hud


func _sync_button_steer() -> void:
	if _car == null:
		return
	_car.set_touch_steer((1.0 if _right_held else 0.0) - (1.0 if _left_held else 0.0))


func _on_left_down() -> void:
	_left_held = true
	_sync_button_steer()


func _on_left_up() -> void:
	_left_held = false
	_sync_button_steer()


func _on_right_down() -> void:
	_right_held = true
	_sync_button_steer()


func _on_right_up() -> void:
	_right_held = false
	_sync_button_steer()


func _on_joystick_steer(val: float) -> void:
	if _car:
		_car.set_touch_steer(val)


func _on_drift_down() -> void:
	if _car:
		_car.set_touch_drift(true)


func _on_drift_up() -> void:
	if _car:
		_car.set_touch_drift(false)
