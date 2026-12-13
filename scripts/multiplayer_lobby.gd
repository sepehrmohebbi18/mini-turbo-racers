extends Control

@onready var title_label: Label = $Margin/VBox/Header/TitleLabel
@onready var back_btn: Button = $Margin/VBox/Header/BackBtn
@onready var room_code_label: Label = $Margin/VBox/RoomPanel/RoomHBox/RoomCodeLabel
@onready var host_btn: Button = $Margin/VBox/RoomPanel/RoomHBox/HostBtn
@onready var join_input: LineEdit = $Margin/VBox/RoomPanel/RoomHBox/JoinInput
@onready var join_btn: Button = $Margin/VBox/RoomPanel/RoomHBox/JoinBtn
@onready var roster_vbox: VBoxContainer = $Margin/VBox/RosterPanel/RosterVBox
@onready var start_coop_btn: Button = $Margin/VBox/LaunchRow/StartCoopBtn
@onready var start_boss_btn: Button = $Margin/VBox/LaunchRow/StartBossBtn
@onready var start_sumo_btn: Button = $Margin/VBox/LaunchRow/StartSumoBtn


func _ready() -> void:
	get_tree().paused = false
	PillowfortGamepad.clear_controls()
	AudioManager.play_menu_music()
	theme = UITheme.get_theme()

	title_label.add_theme_font_override("font", UITheme.get_display_font())
	title_label.add_theme_font_size_override("font_size", 34)
	room_code_label.add_theme_font_override("font", UITheme.get_display_font())
	room_code_label.add_theme_font_size_override("font_size", 28)

	UITheme.apply_button_variant(back_btn, "slate", 12)
	back_btn.text = "TRACKS"
	back_btn.icon = UITheme.get_icon("res://assets/icons/ui/back_arrow.png")
	back_btn.expand_icon = true
	back_btn.pressed.connect(func():
		AudioManager.play_ui_click(0.95)
		LobbyManager.leave_room()
		get_tree().change_scene_to_file("res://scenes/track_select.tscn")
	)
	host_btn.pressed.connect(_on_host_pressed)
	join_btn.pressed.connect(_on_join_pressed)
	start_coop_btn.pressed.connect(_on_start_coop)
	start_boss_btn.pressed.connect(_on_start_boss)
	start_sumo_btn.pressed.connect(_on_start_sumo)

	LobbyManager.lobby_updated.connect(_refresh_roster)
	if not LobbyManager.is_in_lobby:
		LobbyManager.host_private_room()
	else:
		_refresh_roster()


func _on_host_pressed() -> void:
	LobbyManager.host_private_room()
	AudioManager.play_sfx("checkpoint", 1.1, -4.0)
	_refresh_roster()


func _on_join_pressed() -> void:
	var code := join_input.text.strip_edges().to_upper()
	if code.length() >= 3:
		LobbyManager.join_private_room(code)
		AudioManager.play_sfx("crate", 1.0, -4.0)
		_refresh_roster()


func _refresh_roster() -> void:
	room_code_label.text = "ROOM CODE: " + (LobbyManager.room_code if LobbyManager.room_code != "" else "-----")
	for c in roster_vbox.get_children():
		c.queue_free()

	var hdr := Label.new()
	hdr.text = "SQUAD ROSTER (PRIVATE ROOM + AI BOT BACKFILL)"
	hdr.add_theme_font_override("font", UITheme.get_display_font())
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Color(0.42, 0.94, 1.0))
	roster_vbox.add_child(hdr)

	for m in LobbyManager.members:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var team_txt := "[CO-OP BUDDY]" if int(m["team"]) == 0 else "[RIVAL SQUAD]"
		var team_col := Color(0.32, 0.96, 0.58) if int(m["team"]) == 0 else Color(1.0, 0.42, 0.36)
		var cdata := GameState.get_car_data(str(m["car_id"]))
		var lbl := Label.new()
		lbl.text = "%s  %s  —  Car: %s %s" % [
			team_txt,
			str(m["name"]),
			str(cdata.get("name", m["car_id"])),
			"(AI Backfill)" if bool(m["is_bot"]) else "(Host)",
		]
		lbl.add_theme_color_override("font_color", team_col)
		lbl.add_theme_font_size_override("font_size", 18)
		row.add_child(lbl)
		roster_vbox.add_child(row)

	var note := Label.new()
	note.text = "Co-Op Perks: Pass near Buddies for Buddy Slipstream Boost • Friendly Fire OFF!"
	note.add_theme_font_size_override("font_size", 15)
	note.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55))
	roster_vbox.add_child(note)


func _on_start_coop() -> void:
	AudioManager.play_sfx("go", 1.0, -3.0)
	LobbyManager.start_lobby_match("race_coop", GameState.selected_track_id)
	get_tree().change_scene_to_file("res://scenes/track_race.tscn")


func _on_start_boss() -> void:
	AudioManager.play_sfx("event", 1.0, -2.0)
	LobbyManager.start_lobby_match("boss_finale", GameState.selected_track_id)
	get_tree().change_scene_to_file("res://scenes/boss_battle.tscn")


func _on_start_sumo() -> void:
	AudioManager.play_sfx("go", 1.1, -3.0)
	LobbyManager.start_lobby_match("sumo", GameState.selected_track_id)
	get_tree().change_scene_to_file("res://scenes/sumo_arena.tscn")
