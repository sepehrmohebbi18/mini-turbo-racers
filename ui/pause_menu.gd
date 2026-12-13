extends CanvasLayer

signal resume_requested
signal restart_requested
signal menu_requested

@onready var overlay_root: Control = $OverlayRoot
@onready var main_panel: PanelContainer = $OverlayRoot/CenterContainer/Panel
@onready var title_icon: TextureRect = $OverlayRoot/CenterContainer/Panel/VBox/TitleRow/TitleIcon
@onready var title_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/TitleRow/TitleLabel
@onready var now_playing_panel: PanelContainer = $OverlayRoot/CenterContainer/Panel/VBox/NowPlayingPanel
@onready var track_music_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/NowPlayingPanel/NowPlayingRow/TrackMusicLabel
@onready var result_panel: PanelContainer = $OverlayRoot/CenterContainer/Panel/VBox/ResultPanel
@onready var result_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/ResultPanel/ResultVBox/ResultLabel
@onready var standings_box: VBoxContainer = $OverlayRoot/CenterContainer/Panel/VBox/ResultPanel/ResultVBox/StandingsVBox
@onready var coins_row: HBoxContainer = $OverlayRoot/CenterContainer/Panel/VBox/ResultPanel/ResultVBox/CoinsRow
@onready var coins_earned_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/ResultPanel/ResultVBox/CoinsRow/CoinsEarnedLabel
@onready var audio_panel: PanelContainer = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel
@onready var music_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/MusicRow/MusicBtn
@onready var music_slider: HSlider = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/MusicRow/MusicSlider
@onready var music_pct_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/MusicRow/MusicPctLabel
@onready var sfx_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/SfxRow/SfxBtn
@onready var sfx_slider: HSlider = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/SfxRow/SfxSlider
@onready var sfx_pct_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/SfxRow/SfxPctLabel
@onready var controls_row: HBoxContainer = $OverlayRoot/CenterContainer/Panel/VBox/ControlsRow
@onready var steer_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/ControlsRow/SteerBtn
@onready var auto_gas_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/ControlsRow/AutoGasBtn
@onready var resume_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/ResumeBtn
@onready var restart_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/BottomRow/RestartBtn
@onready var menu_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/BottomRow/MenuBtn

var _syncing_ui: bool = false
var _last_standings: Array = []
var _double_btn: Button = null
var _revive_btn: Button = null
var _finish_coins: int = 0
var _doubled: bool = false
var _revived: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay_root.theme = UITheme.get_theme()

	main_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.11, 0.22, 0.96), Color(0.98, 0.84, 0.26, 0.96), 20, 3, 20, 16))
	now_playing_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.11, 0.18, 0.34, 0.92), Color(0.32, 0.86, 1.0, 0.72), 12, 2, 12, 6))
	result_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.09, 0.22, 0.18, 0.94), Color(0.34, 0.96, 0.62, 0.90), 14, 2, 14, 10))
	audio_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.09, 0.18, 0.88), Color(0.42, 0.58, 0.86, 0.62), 14, 2, 12, 10))

	var disp := UITheme.get_display_font()
	var body := UITheme.get_body_font()
	title_label.add_theme_font_override("font", disp)
	title_label.add_theme_font_size_override("font_size", 34)
	track_music_label.add_theme_font_override("font", disp)
	track_music_label.add_theme_font_size_override("font_size", 17)
	result_label.add_theme_font_override("font", disp)
	result_label.add_theme_font_size_override("font_size", 22)
	coins_earned_label.add_theme_font_override("font", disp)
	coins_earned_label.add_theme_font_size_override("font_size", 18)
	music_pct_label.add_theme_font_override("font", disp)
	music_pct_label.add_theme_font_size_override("font_size", 15)
	sfx_pct_label.add_theme_font_override("font", disp)
	sfx_pct_label.add_theme_font_size_override("font_size", 15)

	for b in [music_btn, sfx_btn, steer_btn, auto_gas_btn]:
		b.add_theme_font_size_override("font_size", 15)
	music_btn.add_theme_font_override("font", disp)
	sfx_btn.add_theme_font_override("font", disp)
	steer_btn.add_theme_font_override("font", disp)
	auto_gas_btn.add_theme_font_override("font", disp)
	var _unused_body := body

	UITheme.style_slider(music_slider, Color(1.0, 0.84, 0.22))
	UITheme.style_slider(sfx_slider, Color(0.28, 0.88, 1.0))

	UITheme.apply_button_variant(resume_btn, "success", 14)
	resume_btn.icon = UITheme.get_icon("res://assets/icons/ui/play.png")
	resume_btn.expand_icon = true

	UITheme.apply_button_variant(restart_btn, "blue", 14)
	restart_btn.icon = UITheme.get_icon("res://assets/icons/ui/respawn.png")
	restart_btn.expand_icon = true

	UITheme.apply_button_variant(menu_btn, "primary", 14)
	menu_btn.icon = UITheme.get_icon("res://assets/icons/ui/back_arrow.png")
	menu_btn.expand_icon = true

	UITheme.apply_button_variant(steer_btn, "slate", 12)
	UITheme.apply_button_variant(auto_gas_btn, "slate", 12)

	resume_btn.pressed.connect(func(): resume_requested.emit())
	restart_btn.pressed.connect(func(): restart_requested.emit())
	menu_btn.pressed.connect(func(): menu_requested.emit())
	steer_btn.pressed.connect(_on_steer_toggle)
	auto_gas_btn.pressed.connect(_on_auto_gas_toggle)
	music_btn.pressed.connect(_on_music_toggle)
	sfx_btn.pressed.connect(_on_sfx_toggle)

	music_slider.value_changed.connect(_on_music_slider_changed)
	music_slider.drag_ended.connect(_on_music_slider_drag_ended)
	sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	sfx_slider.drag_ended.connect(_on_sfx_slider_drag_ended)

	# Rewarded-video offers on the finish screen (Tapsell).
	var result_vbox := coins_row.get_parent() as VBoxContainer
	_double_btn = Button.new()
	_double_btn.custom_minimum_size = Vector2(0, 54)
	_double_btn.add_theme_font_override("font", disp)
	_double_btn.add_theme_font_size_override("font_size", 19)
	UITheme.apply_button_variant(_double_btn, "gold", 14)
	_double_btn.pressed.connect(_on_double_pressed)
	result_vbox.add_child(_double_btn)
	_revive_btn = Button.new()
	_revive_btn.text = "▶ WATCH VIDEO — REVIVE & RACE AGAIN"
	_revive_btn.custom_minimum_size = Vector2(0, 54)
	_revive_btn.add_theme_font_override("font", disp)
	_revive_btn.add_theme_font_size_override("font_size", 19)
	UITheme.apply_button_variant(_revive_btn, "success", 14)
	_revive_btn.pressed.connect(_on_revive_pressed)
	result_vbox.add_child(_revive_btn)
	Monetization.rewarded_completed.connect(_on_rewarded_completed)
	Monetization.rewarded_failed.connect(_on_rewarded_failed)

	visible = false
	_refresh_buttons()


func show_pause() -> void:
	main_panel.custom_minimum_size = Vector2(530, 0)
	if _double_btn:
		_double_btn.visible = false
		_revive_btn.visible = false
	title_label.text = "PAUSED"
	title_icon.texture = UITheme.get_icon("res://assets/icons/ui/pause.png")
	result_panel.visible = false
	standings_box.visible = false
	controls_row.visible = true
	resume_btn.visible = true
	restart_btn.text = "RESTART"
	_refresh_buttons()
	visible = true


func show_finish_screen(final_time: float, is_best: bool, place: int = 1, coins_earned: int = 0, standings: Array = []) -> void:
	main_panel.custom_minimum_size = Vector2(700, 0)
	var player_won := (place == 1)
	title_label.text = "VICTORY! RACE COMPLETE" if player_won else "RACE COMPLETE!"
	title_icon.texture = UITheme.get_icon("res://assets/icons/ui/trophy.png")
	result_panel.visible = true
	controls_row.visible = false
	var suffixes: Array[String] = ["ST", "ND", "RD", "TH"]
	var suf: String = suffixes[clampi(place - 1, 0, 3)]
	var tag := "  ★ NEW BEST!" if is_best else ""
	result_label.text = "%d%s PLACE  •  %s%s" % [place, suf, GameState.format_time(final_time), tag]
	result_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24) if player_won else Color(0.36, 0.98, 0.64))
	_last_standings = standings.duplicate(true)
	_populate_standings(standings)
	coins_row.visible = coins_earned > 0
	if coins_earned > 0:
		coins_earned_label.text = "+%d COINS EARNED!" % coins_earned
	_finish_coins = coins_earned
	_doubled = false
	_revived = false
	_double_btn.visible = coins_earned > 0
	_double_btn.disabled = false
	_double_btn.text = "▶ WATCH VIDEO — DOUBLE TO +%d COINS" % (coins_earned * 2)
	_revive_btn.visible = true
	_revive_btn.disabled = false
	resume_btn.visible = false
	restart_btn.text = "RACE AGAIN"
	_refresh_buttons()
	visible = true
	restart_btn.call_deferred("grab_focus")


func _populate_standings(standings: Array) -> void:
	for child in standings_box.get_children():
		child.queue_free()
	if standings.is_empty():
		standings_box.visible = false
		return
	standings_box.visible = true
	var disp := UITheme.get_display_font()
	var body := UITheme.get_body_font()
	var suffixes: Array[String] = ["ST", "ND", "RD", "TH"]
	var rank_colors: Array[Color] = [
		Color(1.0, 0.86, 0.20),
		Color(0.84, 0.90, 0.98),
		Color(0.95, 0.64, 0.34),
		Color(0.62, 0.72, 0.88),
	]

	for i in range(standings.size()):
		var entry: Dictionary = standings[i]
		var r_rank := int(entry.get("rank", i + 1))
		var r_name := str(entry.get("name", "Racer")).to_upper()
		var r_car_id := str(entry.get("car_id", "turbo_zip"))
		var r_is_player := bool(entry.get("is_player", false))
		var r_team := int(entry.get("team_id", 1))
		var r_crossed := bool(entry.get("crossed", false))
		var r_time := float(entry.get("finish_time", 0.0))
		var r_gap := float(entry.get("gap_sec", 0.0))
		var r_lap := int(entry.get("lap", 1))
		var r_total_laps := int(entry.get("total_laps", 3))

		var row_panel := PanelContainer.new()
		var bg := Color(0.11, 0.24, 0.40, 0.94) if r_is_player else Color(0.06, 0.11, 0.21, 0.86)
		var border := Color(0.32, 0.94, 1.0, 0.96) if r_is_player else (Color(1.0, 0.84, 0.22, 0.92) if r_rank == 1 else Color(0.30, 0.42, 0.64, 0.65))
		row_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(bg, border, 10, 2 if r_is_player or r_rank == 1 else 1, 10, 5))
		standings_box.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row_panel.add_child(hbox)

		var suf: String = suffixes[clampi(r_rank - 1, 0, 3)] if r_rank <= 4 else "TH"
		var r_col: Color = rank_colors[clampi(r_rank - 1, 0, 3)]

		var rank_lbl := Label.new()
		rank_lbl.custom_minimum_size = Vector2(46, 0)
		rank_lbl.add_theme_font_override("font", disp)
		rank_lbl.add_theme_font_size_override("font_size", 18)
		rank_lbl.add_theme_color_override("font_color", r_col)
		rank_lbl.text = "%d%s" % [r_rank, suf]
		hbox.add_child(rank_lbl)

		if r_rank == 1:
			var t_icon := UITheme.make_icon_rect("res://assets/icons/ui/trophy.png", Vector2(22, 22))
			hbox.add_child(t_icon)
		else:
			var pad_ctrl := Control.new()
			pad_ctrl.custom_minimum_size = Vector2(22, 22)
			hbox.add_child(pad_ctrl)

		var thumb := TextureRect.new()
		thumb.texture = UITheme.get_car_thumb(r_car_id)
		thumb.custom_minimum_size = Vector2(30, 30)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(thumb)

		var role_tag := "YOU" if r_is_player else ("ALLY" if r_team == 0 else "RIVAL")
		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_override("font", disp)
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.68) if r_is_player else Color(0.92, 0.95, 1.0))
		name_lbl.text = "%s  •  %s" % [r_name, role_tag]
		hbox.add_child(name_lbl)

		var time_lbl := Label.new()
		time_lbl.add_theme_font_override("font", body)
		time_lbl.add_theme_font_size_override("font_size", 15)
		time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if r_rank == 1:
			time_lbl.text = GameState.format_time(r_time)
			time_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
		elif r_crossed:
			time_lbl.text = "%s  (+%.2fs)" % [GameState.format_time(r_time), maxf(0.01, r_gap)]
			time_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 0.82))
		else:
			time_lbl.text = "+%.1fs  (LAP %d/%d)" % [maxf(0.2, r_gap), clampi(r_lap, 1, r_total_laps), r_total_laps]
			time_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.96))
		hbox.add_child(time_lbl)


func get_displayed_standings() -> Array:
	return _last_standings.duplicate(true)


func hide_menu() -> void:
	visible = false


func _refresh_buttons() -> void:
	_syncing_ui = true
	track_music_label.text = AudioManager.get_current_track_music_name()
	steer_btn.text = "TOUCH: " + GameState.steering_mode.to_upper()
	auto_gas_btn.text = "AUTO-GAS: " + ("ON" if GameState.auto_accelerate else "OFF")
	music_btn.text = "MUSIC: " + ("ON" if GameState.music_enabled else "OFF")
	sfx_btn.text = "SFX: " + ("ON" if GameState.sfx_enabled else "OFF")
	UITheme.apply_button_variant(music_btn, "gold" if GameState.music_enabled else "slate", 10)
	UITheme.apply_button_variant(sfx_btn, "blue" if GameState.sfx_enabled else "slate", 10)

	var m_pct := int(round(GameState.music_volume * 100.0))
	var s_pct := int(round(GameState.sfx_volume * 100.0))
	music_slider.value = float(m_pct)
	sfx_slider.value = float(s_pct)
	music_pct_label.text = "%d%%" % m_pct
	sfx_pct_label.text = "%d%%" % s_pct
	music_slider.editable = GameState.music_enabled
	sfx_slider.editable = GameState.sfx_enabled
	_syncing_ui = false


func _on_steer_toggle() -> void:
	AudioManager.play_ui_click(1.05)
	GameState.cycle_steering_mode()
	_refresh_buttons()


func _on_auto_gas_toggle() -> void:
	AudioManager.play_ui_click(1.05)
	GameState.set_auto_accelerate(not GameState.auto_accelerate)
	_refresh_buttons()


func _on_music_toggle() -> void:
	AudioManager.play_ui_click(1.0)
	AudioManager.set_music_enabled(not GameState.music_enabled)
	_refresh_buttons()


func _on_sfx_toggle() -> void:
	AudioManager.set_sfx_enabled(not GameState.sfx_enabled)
	AudioManager.play_ui_click(1.0)
	_refresh_buttons()


func _on_music_slider_changed(val: float) -> void:
	if _syncing_ui:
		return
	music_pct_label.text = "%d%%" % int(round(val))
	AudioManager.set_music_volume(val / 100.0, false)


func _on_music_slider_drag_ended(_value_changed: bool) -> void:
	AudioManager.set_music_volume(music_slider.value / 100.0, true)
	AudioManager.play_ui_click(1.1)


func _on_sfx_slider_changed(val: float) -> void:
	if _syncing_ui:
		return
	sfx_pct_label.text = "%d%%" % int(round(val))
	AudioManager.set_sfx_volume(val / 100.0, false)


func _on_sfx_slider_drag_ended(_value_changed: bool) -> void:
	AudioManager.set_sfx_volume(sfx_slider.value / 100.0, true)
	AudioManager.play_ui_click(1.0)


func _on_double_pressed() -> void:
	if _doubled:
		return
	_double_btn.disabled = true
	_double_btn.text = "LOADING VIDEO..."
	Monetization.show_rewarded("double_coins")


func _on_revive_pressed() -> void:
	if _revived:
		return
	_revive_btn.disabled = true
	_revive_btn.text = "LOADING VIDEO..."
	Monetization.show_rewarded("revive")


func _on_rewarded_completed(purpose: String) -> void:
	if purpose == "double_coins" and not _doubled and _finish_coins > 0:
		_doubled = true
		GameState.add_coins(_finish_coins)
		coins_earned_label.text = "+%d COINS EARNED! (DOUBLED)" % (_finish_coins * 2)
		_double_btn.text = "✓ COINS DOUBLED!"
		_double_btn.disabled = true
	elif purpose == "revive" and not _revived:
		_revived = true
		_revive_btn.text = "✓ REVIVED!"
		hide_menu()
		restart_requested.emit()


func _on_rewarded_failed(purpose: String, _reason: String) -> void:
	if purpose == "double_coins" and not _doubled:
		_double_btn.disabled = false
		_double_btn.text = "▶ WATCH VIDEO — DOUBLE TO +%d COINS" % (_finish_coins * 2)
	elif purpose == "revive" and not _revived:
		_revive_btn.disabled = false
		_revive_btn.text = "▶ WATCH VIDEO — REVIVE & RACE AGAIN"
