extends Node

const TRACK_THEMES := {
	"menu": {
		"name": "Toybox Turbo Theme",
		"music": "res://audio/bgm_menu.ogg",
		"ambience": "",
	},
	"forest": {
		"name": "Forest Marimba",
		"music": "res://audio/bgm_forest.ogg",
		"ambience": "res://audio/amb_forest.ogg",
	},
	"mountain": {
		"name": "Alpine Folk Rush",
		"music": "res://audio/bgm_mountain.ogg",
		"ambience": "res://audio/amb_mountain.ogg",
	},
	"volcano": {
		"name": "Molten Percussion",
		"music": "res://audio/bgm_volcano.ogg",
		"ambience": "res://audio/amb_volcano.ogg",
	},
	"bedroom": {
		"name": "Toybox Music Box",
		"music": "res://audio/bgm_bedroom.ogg",
		"ambience": "res://audio/amb_bedroom.ogg",
	},
	"beach": {
		"name": "Calypso Coast",
		"music": "res://audio/bgm_beach.ogg",
		"ambience": "res://audio/amb_beach.ogg",
	},
	"freezer": {
		"name": "Frostbite Bells",
		"music": "res://audio/bgm_freezer.ogg",
		"ambience": "res://audio/amb_freezer.ogg",
	},
	"neon": {
		"name": "Neon Synthwave",
		"music": "res://audio/bgm_neon.ogg",
		"ambience": "res://audio/amb_neon.ogg",
	},
	"kitchen": {
		"name": "Kitchen Counter Dash",
		"music": "res://audio/bgm_toy_race.ogg",
		"ambience": "res://audio/amb_bedroom.ogg",
	},
}

const SFX_PATHS := {
	"boost": "res://audio/sfx_boost.wav",
	"jump": "res://audio/sfx_jump.wav",
	"land": "res://audio/sfx_land.wav",
	"land_boost": "res://audio/sfx_land_boost.wav",
	"block_smash": "res://audio/sfx_block_smash.wav",
	"collision_thud": "res://audio/sfx_collision_thud.wav",
	"checkpoint": "res://audio/sfx_checkpoint.wav",
	"countdown": "res://audio/sfx_countdown.wav",
	"go": "res://audio/sfx_go.wav",
	"finish_jingle": "res://audio/sfx_finish_jingle.wav",
	"ui_click": "res://audio/sfx_ui_click.wav",
	"splash": "res://audio/sfx_splash.wav",
	"empty_powerup": "res://audio/sfx_empty_powerup.wav",
	"coin": "res://audio/sfx_coin.wav",
	"crate": "res://audio/sfx_crate.wav",
	"rocket": "res://audio/sfx_rocket.wav",
	"emp": "res://audio/sfx_emp.wav",
	"shield": "res://audio/sfx_shield.wav",
	"hyper": "res://audio/sfx_hyper.wav",
	"capsule": "res://audio/sfx_capsule.wav",
	"event": "res://audio/sfx_event.wav",
}

const BASE_MUSIC_DB := -7.5
const BASE_AMBIENCE_DB := -14.5
const PAUSE_DUCK_DB := -4.5

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_slot: int = 0
var _ambience_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _drift_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _sfx_cache: Dictionary = {}
var _music_cache: Dictionary = {}
var _amb_cache: Dictionary = {}

var _current_theme_id: String = "menu"
var _paused_duck: bool = false
var _fade_tween: Tween = null
var _fade_gen: int = 0
var _boot_ready: bool = false


func _safe_load_audio(path: String) -> AudioStream:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	return res as AudioStream


func _load_looping_ogg(cache: Dictionary, path: String) -> AudioStream:
	if path == "":
		return null
	if not cache.has(path):
		var st := _safe_load_audio(path)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		cache[path] = st
	return cache[path] as AudioStream


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_music_a = AudioStreamPlayer.new()
	_music_a.autoplay = false
	_music_a.volume_db = -80.0
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.autoplay = false
	_music_b.volume_db = -80.0
	add_child(_music_b)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.autoplay = false
	_ambience_player.volume_db = -80.0
	add_child(_ambience_player)

	_engine_player = AudioStreamPlayer.new()
	_engine_player.volume_db = -24.0
	_engine_player.autoplay = false
	var eng := _safe_load_audio("res://audio/sfx_engine_loop.wav")
	if eng is AudioStreamWAV:
		eng.loop_mode = AudioStreamWAV.LOOP_FORWARD
		eng.loop_end = int(eng.mix_rate * 1.0)
	_engine_player.stream = eng
	add_child(_engine_player)

	_drift_player = AudioStreamPlayer.new()
	_drift_player.volume_db = -16.0
	_drift_player.autoplay = false
	var drf := _safe_load_audio("res://audio/sfx_drift_loop.wav")
	if drf is AudioStreamWAV:
		drf.loop_mode = AudioStreamWAV.LOOP_FORWARD
		drf.loop_end = int(drf.mix_rate * 0.6)
	_drift_player.stream = drf
	add_child(_drift_player)

	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		_sfx_pool.append(p)

	if GameState.has_signal("settings_changed"):
		GameState.settings_changed.connect(_apply_volumes)

	_start_music_deferred()


func _active_music_player() -> AudioStreamPlayer:
	return _music_a if _active_slot == 0 else _music_b


func _inactive_music_player() -> AudioStreamPlayer:
	return _music_b if _active_slot == 0 else _music_a


func _target_music_db() -> float:
	if not GameState.music_enabled or GameState.music_volume <= 0.001:
		return -80.0
	var duck := PAUSE_DUCK_DB if _paused_duck else 0.0
	return BASE_MUSIC_DB + linear_to_db(clampf(GameState.music_volume, 0.001, 1.0)) + duck


func _target_ambience_db() -> float:
	if not GameState.sfx_enabled or GameState.sfx_volume <= 0.001 or _paused_duck:
		return -80.0
	return BASE_AMBIENCE_DB + linear_to_db(clampf(GameState.sfx_volume, 0.001, 1.0))


func _sfx_gain_db() -> float:
	if not GameState.sfx_enabled or GameState.sfx_volume <= 0.001:
		return -80.0
	return linear_to_db(clampf(GameState.sfx_volume, 0.001, 1.0))


func _start_music_deferred() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_boot_ready = true
	play_track_music(_current_theme_id, 0.25, true)


func _input(event: InputEvent) -> void:
	if not _boot_ready:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed():
			var act := _active_music_player()
			if GameState.music_enabled and GameState.music_volume > 0.001 and act and act.stream and not act.playing:
				act.volume_db = _target_music_db()
				act.play()
			if GameState.sfx_enabled and GameState.sfx_volume > 0.001 and not _paused_duck and _ambience_player and _ambience_player.stream and not _ambience_player.playing:
				_ambience_player.volume_db = _target_ambience_db()
				_ambience_player.play()


func get_current_track_music_name() -> String:
	var meta: Dictionary = TRACK_THEMES.get(_current_theme_id, TRACK_THEMES["menu"])
	return str(meta.get("name", "Toybox Turbo Theme"))


func get_current_theme_id() -> String:
	return _current_theme_id


func play_menu_music() -> void:
	stop_vehicle_loops()
	_paused_duck = false
	play_track_music("menu", 0.40)


func play_track_music(theme_id: String, crossfade_sec: float = 0.45, force_start: bool = false) -> void:
	var tid := theme_id if TRACK_THEMES.has(theme_id) else "menu"
	var meta: Dictionary = TRACK_THEMES[tid]
	var act := _active_music_player()

	# If already playing this exact theme cleanly, just refresh volumes & ambience
	if not force_start and tid == _current_theme_id and act.stream != null:
		if GameState.music_enabled and GameState.music_volume > 0.001 and not act.playing and _boot_ready:
			act.volume_db = _target_music_db()
			act.play()
		_sync_ambience_for_theme(str(meta.get("ambience", "")))
		_apply_volumes()
		return

	_current_theme_id = tid
	if not _boot_ready:
		# Will start once deferred boot finishes
		return

	var new_stream := _load_looping_ogg(_music_cache, str(meta.get("music", "")))
	if new_stream == null:
		new_stream = _load_looping_ogg(_music_cache, "res://audio/bgm_toy_race.ogg")

	var was_fading := (_fade_tween != null and _fade_tween.is_valid())
	if was_fading:
		_fade_tween.kill()
		_fade_tween = null
	_fade_gen += 1
	var my_gen := _fade_gen

	var old_player := _active_music_player()
	var new_player := _inactive_music_player()
	_active_slot = 1 - _active_slot

	# Always stop any leftover playback on new_player before swapping stream
	if new_player.playing:
		new_player.stop()
	new_player.volume_db = -80.0
	new_player.stream = new_stream

	# If switching rapidly mid-crossfade, immediately silence a quiet old_player so streams never stack
	if was_fading and old_player.playing and old_player.volume_db <= -20.0:
		old_player.stop()
		old_player.volume_db = -80.0

	var target_db := _target_music_db()
	var eff_fade := crossfade_sec if not was_fading else minf(crossfade_sec, 0.22)
	if GameState.music_enabled and GameState.music_volume > 0.001 and new_stream != null:
		new_player.volume_db = -42.0 if eff_fade > 0.05 else target_db
		new_player.play()
	else:
		new_player.volume_db = -80.0
		if old_player.playing:
			old_player.stop()

	if eff_fade > 0.05 and (old_player.playing or new_player.playing):
		_fade_tween = create_tween()
		_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_fade_tween.set_parallel(true)
		if old_player.playing:
			_fade_tween.tween_property(old_player, "volume_db", -55.0, eff_fade)
		if new_player.playing:
			_fade_tween.tween_property(new_player, "volume_db", target_db, eff_fade)
		_fade_tween.chain().tween_callback(func():
			if my_gen != _fade_gen:
				return
			if old_player != _active_music_player() and old_player.playing:
				old_player.stop()
				old_player.volume_db = -80.0
		)
	else:
		if old_player.playing:
			old_player.stop()
			old_player.volume_db = -80.0

	_sync_ambience_for_theme(str(meta.get("ambience", "")))


func _sync_ambience_for_theme(amb_path: String) -> void:
	if amb_path == "":
		if _ambience_player.playing:
			_ambience_player.stop()
		_ambience_player.stream = null
		return
	var amb_stream := _load_looping_ogg(_amb_cache, amb_path)
	if _ambience_player.stream != amb_stream:
		if _ambience_player.playing:
			_ambience_player.stop()
		_ambience_player.stream = amb_stream
	if amb_stream != null and GameState.sfx_enabled and GameState.sfx_volume > 0.001 and not _paused_duck:
		_ambience_player.volume_db = _target_ambience_db()
		if not _ambience_player.playing:
			_ambience_player.play()
	else:
		if _ambience_player.playing:
			_ambience_player.stop()


func set_paused_ducking(paused: bool) -> void:
	_paused_duck = paused
	if paused:
		stop_vehicle_loops()
		if _ambience_player and _ambience_player.playing:
			_ambience_player.stream_paused = true
	else:
		if _ambience_player and _ambience_player.stream != null:
			_ambience_player.stream_paused = false
			if GameState.sfx_enabled and GameState.sfx_volume > 0.001 and not _ambience_player.playing:
				_ambience_player.play()
	_apply_volumes()


func _apply_volumes() -> void:
	if not is_inside_tree():
		return
	var act := _active_music_player()
	var inact := _inactive_music_player()
	if inact and inact.playing and (_fade_tween == null or not _fade_tween.is_valid()):
		inact.stop()

	if GameState.music_enabled and GameState.music_volume > 0.001:
		if act and act.stream != null:
			if _fade_tween == null or not _fade_tween.is_valid():
				act.volume_db = _target_music_db()
			if _boot_ready and not act.playing:
				act.play()
	else:
		if _fade_tween and _fade_tween.is_valid():
			_fade_tween.kill()
			_fade_tween = null
		_fade_gen += 1
		if _music_a and _music_a.playing:
			_music_a.stop()
			_music_a.volume_db = -80.0
		if _music_b and _music_b.playing:
			_music_b.stop()
			_music_b.volume_db = -80.0

	if GameState.sfx_enabled and GameState.sfx_volume > 0.001:
		if _ambience_player and _ambience_player.stream != null and not _paused_duck:
			_ambience_player.volume_db = _target_ambience_db()
			_ambience_player.stream_paused = false
			if _boot_ready and not _ambience_player.playing:
				_ambience_player.play()
	else:
		stop_vehicle_loops()
		if _ambience_player and _ambience_player.playing:
			_ambience_player.stop()


func set_music_enabled(enabled: bool) -> void:
	GameState.music_enabled = enabled
	GameState.save_profile()
	_apply_volumes()


func set_sfx_enabled(enabled: bool) -> void:
	GameState.sfx_enabled = enabled
	GameState.save_profile()
	_apply_volumes()


func set_music_volume(vol: float, persist: bool = false) -> void:
	GameState.music_volume = clampf(vol, 0.0, 1.0)
	_apply_volumes()
	if persist:
		GameState.save_profile()


func set_sfx_volume(vol: float, persist: bool = false) -> void:
	GameState.sfx_volume = clampf(vol, 0.0, 1.0)
	_apply_volumes()
	if persist:
		GameState.save_profile()


func play_ui_click(pitch_scale: float = 1.0) -> void:
	play_sfx("ui_click", pitch_scale, -6.5)


func play_sfx(sfx_name: String, pitch_scale: float = 1.0, volume_db: float = -4.0) -> void:
	if not GameState.sfx_enabled or GameState.sfx_volume <= 0.001:
		return
	if not _sfx_cache.has(sfx_name):
		if not SFX_PATHS.has(sfx_name):
			return
		_sfx_cache[sfx_name] = _safe_load_audio(str(SFX_PATHS[sfx_name]))
	var stream: AudioStream = _sfx_cache[sfx_name] as AudioStream
	if stream == null:
		return
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stream = stream
	p.pitch_scale = pitch_scale
	# Keep SFX crisp and well-balanced without clipping
	p.volume_db = clampf(minf(volume_db, -1.5) + _sfx_gain_db(), -60.0, 0.0)
	p.play()


func update_vehicle_audio(speed_ratio: float, is_drifting: bool, drift_tier: int, active: bool) -> void:
	if not active or not GameState.sfx_enabled or GameState.sfx_volume <= 0.001 or _paused_duck:
		stop_vehicle_loops()
		return

	var gain := _sfx_gain_db()
	var sr := clampf(speed_ratio, 0.0, 1.0)
	if _engine_player.stream:
		if not _engine_player.playing:
			_engine_player.play()
		_engine_player.pitch_scale = clampf(0.76 + sr * 1.12, 0.72, 2.15)
		# Balanced so engine pitch/hum is clear but never drowns out track music
		_engine_player.volume_db = clampf(lerpf(-25.0, -17.0, sr) + gain, -60.0, -8.0)

	if is_drifting and _drift_player.stream:
		if not _drift_player.playing:
			_drift_player.play()
		_drift_player.pitch_scale = 1.0 + float(drift_tier) * 0.22
		_drift_player.volume_db = clampf(-15.5 + gain, -60.0, -6.0)
	else:
		if _drift_player.playing:
			_drift_player.stop()


func stop_vehicle_loops() -> void:
	if _engine_player and _engine_player.playing:
		_engine_player.stop()
	if _drift_player and _drift_player.playing:
		_drift_player.stop()
