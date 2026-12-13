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
@onready var coins_row: HBoxContainer = $OverlayRoot/CenterContainer/Panel/VBox/ResultPanel/ResultVBox/CoinsRow
@onready var coins_earned_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/ResultPanel/ResultVBox/CoinsRow/CoinsEarnedLabel
@onready var audio_panel: PanelContainer = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel
@onready var music_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/MusicRow/MusicBtn
@onready var music_slider: HSlider = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/MusicRow/MusicSlider
@onready var music_pct_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/MusicRow/MusicPctLabel
@onready var sfx_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/SfxRow/SfxBtn
@onready var sfx_slider: HSlider = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/SfxRow/SfxSlider
@onready var sfx_pct_label: Label = $OverlayRoot/CenterContainer/Panel/VBox/AudioPanel/AudioVBox/SfxRow/SfxPctLabel
@onready var steer_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/ControlsRow/SteerBtn
@onready var auto_gas_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/ControlsRow/AutoGasBtn
@onready var resume_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/ResumeBtn
@onready var restart_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/BottomRow/RestartBtn
@onready var menu_btn: Button = $OverlayRoot/CenterContainer/Panel/VBox/BottomRow/MenuBtn

var _syncing_ui: bool = false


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

	visible = false
	_refresh_buttons()


func show_pause() -> void:
	title_label.text = "PAUSED"
	title_icon.texture = UITheme.get_icon("res://assets/icons/ui/pause.png")
	result_panel.visible = false
	resume_btn.visible = true
	_refresh_buttons()
	visible = true


func show_finish_screen(final_time: float, is_best: bool, place: int = 1, coins_earned: int = 0) -> void:
	title_label.text = "RACE COMPLETE!"
	title_icon.texture = UITheme.get_icon("res://assets/icons/ui/trophy.png")
	result_panel.visible = true
	var suffixes: Array[String] = ["ST", "ND", "RD", "TH"]
	var suf: String = suffixes[clampi(place - 1, 0, 3)]
	var tag := "  ★ NEW BEST!" if is_best else ""
	result_label.text = "%d%s PLACE  •  %s%s" % [place, suf, GameState.format_time(final_time), tag]
	coins_row.visible = coins_earned > 0
	if coins_earned > 0:
		coins_earned_label.text = "+%d COINS EARNED!" % coins_earned
	resume_btn.visible = false
	_refresh_buttons()
	visible = true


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
