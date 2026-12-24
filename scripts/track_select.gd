extends Control

const TRACK_DETAILS := {
	"forest": {"diff": "EASY", "len": "1.2 KM", "diff_col": Color(0.24, 0.88, 0.44)},
	"beach": {"diff": "EASY", "len": "1.2 KM", "diff_col": Color(0.24, 0.88, 0.44)},
	"bedroom": {"diff": "MEDIUM", "len": "1.3 KM", "diff_col": Color(1.0, 0.82, 0.20)},
	"mountain": {"diff": "MEDIUM", "len": "1.4 KM", "diff_col": Color(1.0, 0.82, 0.20)},
	"freezer": {"diff": "HARD", "len": "1.4 KM", "diff_col": Color(1.0, 0.50, 0.20)},
	"volcano": {"diff": "HARD", "len": "1.5 KM", "diff_col": Color(1.0, 0.50, 0.20)},
	"neon": {"diff": "PRO", "len": "1.5 KM", "diff_col": Color(1.0, 0.26, 0.78)},
	"kitchen": {"diff": "MEDIUM", "len": "1.4 KM", "diff_col": Color(1.0, 0.82, 0.20)},
}

@onready var coin_label: Label = $Margin/VBox/Header/CoinPanel/CoinHBox/CoinLabel
@onready var title_label: Label = $Margin/VBox/Header/TitleLabel
@onready var back_btn: Button = $Margin/VBox/Header/BackBtn
@onready var mode_race_btn: Button = $Margin/VBox/ModeBar/ModeRaceBtn
@onready var mode_sumo_btn: Button = $Margin/VBox/ModeBar/ModeSumoBtn
@onready var mode_tt_btn: Button = $Margin/VBox/ModeBar/ModeTTBtn
@onready var coop_lobby_btn: Button = $Margin/VBox/ModeBar/CoopLobbyBtn
@onready var missions_panel: PanelContainer = $Margin/VBox/MissionsPanel
@onready var missions_label: Label = $Margin/VBox/MissionsPanel/MissionsLabel
@onready var track_grid: GridContainer = $Margin/VBox/TrackScroll/TrackGrid
@onready var loadout_panel: PanelContainer = $Margin/VBox/Footer/LoadoutPanel
@onready var loadout_label: Label = $Margin/VBox/Footer/LoadoutPanel/LoadoutLabel
@onready var garage_btn: Button = $Margin/VBox/Footer/GarageBtn
@onready var start_btn: Button = $Margin/VBox/Footer/StartBtn

var _card_panels: Dictionary = {}
var _pending_previews: Array[Dictionary] = []
var _transitioning: bool = false


func _ready() -> void:
	get_tree().paused = false
	PillowfortGamepad.clear_controls()
	AudioManager.play_menu_music()
	theme = UITheme.get_theme()

	title_label.add_theme_font_override("font", UITheme.get_display_font())
	title_label.add_theme_font_size_override("font_size", 32)
	coin_label.add_theme_font_override("font", UITheme.get_display_font())
	coin_label.add_theme_font_size_override("font_size", 22)
	loadout_label.add_theme_font_override("font", UITheme.get_body_font())
	loadout_label.add_theme_font_size_override("font_size", 15)
	missions_label.add_theme_font_override("font", UITheme.get_body_font())
	missions_label.add_theme_font_size_override("font_size", 13)

	missions_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.12, 0.22, 0.90), Color(0.98, 0.82, 0.24, 0.88), 12, 2, 12, 6))
	loadout_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.13, 0.24, 0.90), Color(0.45, 0.72, 1.0, 0.82), 12, 2, 14, 8))

	UITheme.apply_button_variant(back_btn, "slate", 12)
	UITheme.apply_button_variant(garage_btn, "blue", 14)
	UITheme.apply_button_variant(start_btn, "success", 14)
	UITheme.apply_button_variant(coop_lobby_btn, "purple", 12)

	back_btn.text = "MENU"
	back_btn.icon = UITheme.get_icon("res://assets/icons/ui/back_arrow.png")
	back_btn.expand_icon = true
	garage_btn.icon = UITheme.get_icon("res://assets/icons/ui/garage.png")
	garage_btn.expand_icon = true
	start_btn.icon = UITheme.get_icon("res://assets/icons/ui/play.png")
	start_btn.expand_icon = true

	back_btn.pressed.connect(func():
		AudioManager.play_ui_click(0.95)
		_change_scene_once("res://scenes/main_menu.tscn")
	)
	garage_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.04)
		_change_scene_once("res://scenes/garage_shop.tscn")
	)
	start_btn.pressed.connect(_on_start_race)

	mode_race_btn.pressed.connect(func(): _set_mode("race_solo"))
	mode_sumo_btn.pressed.connect(func(): _set_mode("sumo"))
	mode_tt_btn.pressed.connect(func(): _set_mode("time_trial"))
	coop_lobby_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.06)
		_change_scene_once("res://scenes/multiplayer_lobby.tscn")
	)

	_build_track_cards()
	_refresh_selection()


func _process(_delta: float) -> void:
	# Lazily load 1 track preview thumbnail per frame so entering Track Select never stalls
	if _pending_previews.is_empty():
		return
	var item: Dictionary = _pending_previews.pop_front()
	var rect := item.get("rect") as TextureRect
	var tid := str(item.get("tid", ""))
	if rect != null and is_instance_valid(rect) and tid != "":
		var tex := UITheme.get_track_preview(tid)
		if tex != null:
			rect.texture = tex


func _change_scene_once(scene_path: String) -> void:
	if _transitioning or not is_inside_tree():
		return
	_transitioning = true
	if scene_path.contains("track_race") or scene_path.contains("sumo_arena") or scene_path.contains("boss_battle"):
		start_btn.text = "LOADING..."
		start_btn.disabled = true
		loadout_label.text = "LOADING TRACK ASSETS & CARS — PLEASE WAIT..."
		await get_tree().process_frame
	if is_inside_tree():
		get_tree().change_scene_to_file(scene_path)


func _set_mode(m: String) -> void:
	GameState.game_mode = m
	AudioManager.play_ui_click(1.08)
	_refresh_selection()


func _build_track_cards() -> void:
	for c in track_grid.get_children():
		c.queue_free()
	_card_panels.clear()
	_pending_previews.clear()

	for t in GameState.tracks_catalog:
		var tid := str(t["id"])
		var det: Dictionary = TRACK_DETAILS.get(tid, {"diff": "MEDIUM", "len": "1.3 KM", "diff_col": Color(1.0, 0.82, 0.20)})

		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size = Vector2(220, 174)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		panel.add_child(vbox)

		# Track Preview Thumbnail
		var img_frame := PanelContainer.new()
		img_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		img_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		img_frame.custom_minimum_size = Vector2(0, 82)
		var sky_fallback := Color.from_string(str(t.get("sky_color", "#142238")), Color(0.08, 0.14, 0.24)).darkened(0.35)
		img_frame.add_theme_stylebox_override("panel", UITheme.make_panel_style(sky_fallback, Color(1, 1, 1, 0.28), 10, 2, 2, 2))
		var preview := TextureRect.new()
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		img_frame.add_child(preview)
		vbox.add_child(img_frame)
		_pending_previews.append({"rect": preview, "tid": tid})

		# Title + Best Time Row
		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 5)
		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.text = str(t["name"]).to_upper()
		name_lbl.add_theme_font_override("font", UITheme.get_display_font())
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color.from_string(str(t.get("accent_color", "#FFCC24")), Color.YELLOW))
		top_row.add_child(name_lbl)

		var trophy_ic := UITheme.make_icon_rect("res://assets/icons/ui/trophy.png", Vector2(16, 16))
		top_row.add_child(trophy_ic)

		var best_t := float(GameState.best_times.get(tid, -1.0))
		var best_lbl := Label.new()
		best_lbl.text = GameState.format_time(best_t)
		best_lbl.add_theme_font_size_override("font_size", 11)
		best_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.62))
		top_row.add_child(best_lbl)
		vbox.add_child(top_row)

		# Difficulty & Length Meta Badges + Event Hint
		var meta_row := HBoxContainer.new()
		meta_row.add_theme_constant_override("separation", 6)

		var diff_col: Color = det["diff_col"]
		var diff_badge := PanelContainer.new()
		diff_badge.add_theme_stylebox_override("panel", UITheme.make_badge_style(diff_col.darkened(0.62), diff_col, 7, 7, 1))
		var diff_lbl := Label.new()
		diff_lbl.text = str(det["diff"])
		diff_lbl.add_theme_font_override("font", UITheme.get_display_font())
		diff_lbl.add_theme_font_size_override("font_size", 11)
		diff_lbl.add_theme_color_override("font_color", diff_col.lightened(0.25))
		diff_badge.add_child(diff_lbl)
		meta_row.add_child(diff_badge)

		var len_badge := PanelContainer.new()
		len_badge.add_theme_stylebox_override("panel", UITheme.make_badge_style(Color(0.12, 0.20, 0.34, 0.92), Color(0.46, 0.72, 0.98, 0.80), 7, 7, 1))
		var len_lbl := Label.new()
		len_lbl.text = str(det["len"])
		len_lbl.add_theme_font_override("font", UITheme.get_display_font())
		len_lbl.add_theme_font_size_override("font_size", 11)
		len_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
		len_badge.add_child(len_lbl)
		meta_row.add_child(len_badge)

		var ev_lbl := Label.new()
		ev_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ev_lbl.text = str(t["event_name"]).replace("Lap 2: ", "")
		ev_lbl.add_theme_font_size_override("font_size", 11)
		ev_lbl.add_theme_color_override("font_color", Color(0.62, 0.92, 1.0))
		ev_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		meta_row.add_child(ev_lbl)
		vbox.add_child(meta_row)

		var pick_btn := Button.new()
		pick_btn.add_theme_font_size_override("font_size", 14)
		pick_btn.custom_minimum_size = Vector2(0, 34)
		pick_btn.text = "SELECT"
		pick_btn.pressed.connect(func(): _select_track(tid))
		vbox.add_child(pick_btn)

		track_grid.add_child(panel)
		_card_panels[tid] = {"panel": panel, "btn": pick_btn}


func _select_track(tid: String) -> void:
	GameState.selected_track_id = tid
	GameState.save_profile()
	AudioManager.play_ui_click(1.12)
	_refresh_selection()


func _refresh_selection() -> void:
	coin_label.text = "%d" % GameState.coins
	var cdata := GameState.get_car_data(GameState.selected_car_id)
	var ab_names: Array[String] = []
	for ab_id in GameState.equipped_abilities:
		if ab_id != "":
			ab_names.append(str(GameState.get_ability_data(ab_id).get("name", ab_id)))
	var ab_str := ", ".join(ab_names) if ab_names.size() > 0 else "None"
	loadout_label.text = "CAR: %s (%s)  |  ABILITIES: %s" % [
		str(cdata.get("name", "Turbo Zip")),
		str(cdata.get("archetype", "Speedster")),
		ab_str
	]

	var gm := GameState.game_mode
	UITheme.apply_button_variant(mode_race_btn, "gold" if gm == "race_solo" else "slate", 12)
	UITheme.apply_button_variant(mode_sumo_btn, "gold" if gm == "sumo" else "slate", 12)
	UITheme.apply_button_variant(mode_tt_btn, "gold" if gm == "time_trial" else "slate", 12)

	match gm:
		"sumo": start_btn.text = "PLAY SUMO ARENA"
		"time_trial": start_btn.text = "START TIME TRIAL"
		_: start_btn.text = "START RACE"

	var m_parts: Array[String] = []
	for m in GameState.daily_missions:
		var done := bool(m["claimed"])
		var status := "DONE" if done else ("%d/%d (+%dC)" % [int(m["progress"]), int(m["target"]), int(m["reward"])])
		m_parts.append("%s: %s" % [str(m["title"]), status])
	missions_label.text = "DAILY MISSIONS  •  " + "   |   ".join(m_parts)

	for tid in _card_panels:
		var info: Dictionary = _card_panels[tid]
		var is_sel: bool = (tid == GameState.selected_track_id)
		var border_col := Color(0.28, 0.98, 0.58) if is_sel else Color(0.42, 0.56, 0.78, 0.76)
		var bg_col := Color(0.11, 0.22, 0.38, 0.96) if is_sel else Color(0.07, 0.12, 0.22, 0.92)
		var glow := Color(0.22, 0.96, 0.54, 0.40) if is_sel else Color(0.0, 0.0, 0.0, 0.36)
		(info["panel"] as PanelContainer).add_theme_stylebox_override(
			"panel", UITheme.make_panel_style(bg_col, border_col, 14, 4 if is_sel else 2, 10, 8, glow)
		)
		var btn: Button = info["btn"] as Button
		if is_sel:
			btn.text = "SELECTED"
			btn.icon = UITheme.get_icon("res://assets/icons/ui/check.png")
			btn.expand_icon = true
			UITheme.apply_button_variant(btn, "success", 10)
		else:
			btn.text = "SELECT"
			btn.icon = null
			UITheme.apply_button_variant(btn, "blue", 10)


func _on_start_race() -> void:
	if _transitioning:
		return
	AudioManager.play_sfx("go", 1.0, -3.5)
	match GameState.game_mode:
		"sumo":
			_change_scene_once("res://scenes/sumo_arena.tscn")
		"boss_finale":
			_change_scene_once("res://scenes/boss_battle.tscn")
		_:
			_change_scene_once("res://scenes/track_race.tscn")
