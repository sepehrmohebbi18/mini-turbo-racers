extends Node3D

@onready var car: RigidBody3D = $ToyCar
@onready var chase_cam: Camera3D = $ChaseCamera
@onready var hud: CanvasLayer = $HUD
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var checkpoints_root: Node3D = $Checkpoints

var _current_lap: int = 1
var _next_checkpoint_idx: int = 1
var _total_checkpoints: int = 5
var _race_time: float = 0.0
var _race_active: bool = false
var _race_finished: bool = false
var _respawn_pos: Vector3 = Vector3.ZERO
var _respawn_basis: Basis = Basis.IDENTITY


func _ready() -> void:
	get_tree().paused = false
	_configure_platform_gamepad()

	# Apply glossy toy-plastic PBR textures to road & bedroom rug
	_apply_pbr_textures()

	# Save initial spawn point
	_respawn_pos = car.global_position
	_respawn_basis = car.global_transform.basis

	# Connect car signals
	car.drift_state_changed.connect(_on_car_drift_changed)
	car.boost_triggered.connect(_on_car_boost)
	car.landing_boost_triggered.connect(_on_car_landing_boost)
	car.fell_off_track.connect(_on_respawn_requested)

	# Connect checkpoints
	_total_checkpoints = 0
	for child in checkpoints_root.get_children():
		if child.has_signal("checkpoint_reached"):
			child.checkpoint_reached.connect(_on_checkpoint_reached)
			_total_checkpoints += 1

	# Connect HUD & Pause Menu signals
	hud.pause_requested.connect(_on_pause_requested)
	hud.respawn_requested.connect(_on_respawn_requested)
	hud.powerup_pressed.connect(_on_powerup_pressed)
	hud.bind_car(car)

	pause_menu.resume_requested.connect(_on_resume_requested)
	pause_menu.restart_requested.connect(_on_restart_requested)
	pause_menu.menu_requested.connect(_on_menu_requested)

	hud.update_lap(_current_lap, GameState.total_laps)
	hud.update_timer(0.0)
	_start_countdown()


func _configure_platform_gamepad() -> void:
	PillowfortGamepad.set_controls({
		"dpad": "arrows",
		"a": {"label": "DRIFT", "key": "Space"},
		"b": {"label": "POWER", "key": "X"},
	})


func _apply_pbr_textures() -> void:
	var road_root := get_node_or_null("BedroomTrackRoad")
	if road_root:
		var road_mesh := road_root.find_child("TrackRoad*", true, false) as MeshInstance3D
		if road_mesh:
			var road_mat := StandardMaterial3D.new()
			road_mat.albedo_texture = load("res://assets/textures/track_surface.jpg")
			road_mat.albedo_color = Color(0.86, 0.90, 0.96, 1.0)
			road_mat.roughness = 0.24
			road_mat.metallic = 0.04
			road_mat.clearcoat_enabled = true
			road_mat.clearcoat = 0.55
			road_mat.clearcoat_roughness = 0.14
			road_mesh.set_surface_override_material(0, road_mat)

	var env_root := get_node_or_null("BedroomEnvironment")
	if env_root:
		var rug_mesh := env_root.find_child("PlayRug*", true, false) as MeshInstance3D
		if rug_mesh:
			var rug_mat := StandardMaterial3D.new()
			rug_mat.albedo_texture = load("res://assets/textures/bedroom_rug.jpg")
			rug_mat.roughness = 0.85
			rug_mesh.set_surface_override_material(0, rug_mat)


func _start_countdown() -> void:
	car.controls_enabled = false
	_race_active = false
	_race_finished = false

	var steps := ["3", "2", "1"]
	for s in steps:
		if not is_inside_tree():
			return
		hud.show_banner(s, Color(1.0, 0.86, 0.22), 0.75)
		AudioManager.play_sfx("countdown", 1.0, -4.0)
		await get_tree().create_timer(0.75).timeout

	if not is_inside_tree():
		return
	hud.show_banner("GO!", Color(0.28, 0.96, 0.44), 0.95)
	AudioManager.play_sfx("go", 1.0, -3.0)
	car.controls_enabled = true
	_race_active = true


func _process(delta: float) -> void:
	if _race_active and not _race_finished:
		_race_time += delta
		hud.update_timer(_race_time)

	var kmh := int(round(car.current_speed * 3.6))
	hud.update_speed(kmh, car.boost_timer > 0.0, car.slow_zone_count > 0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if get_tree().paused:
			_on_resume_requested()
		else:
			_on_pause_requested()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("respawn") and not get_tree().paused:
		_on_respawn_requested()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("powerup") and not get_tree().paused:
		_on_powerup_pressed()
		get_viewport().set_input_as_handled()


func _on_checkpoint_reached(idx: int, pos: Vector3, basis: Basis) -> void:
	if _race_finished or not _race_active:
		return

	if idx == _next_checkpoint_idx:
		_respawn_pos = pos
		_respawn_basis = basis
		if idx == 0:
			# Completed a full lap!
			if _current_lap >= GameState.total_laps:
				_finish_race()
			else:
				_current_lap += 1
				_next_checkpoint_idx = 1
				hud.update_lap(_current_lap, GameState.total_laps)
				hud.show_banner("LAP %d / %d" % [_current_lap, GameState.total_laps], Color(0.25, 0.90, 1.0), 1.3)
				AudioManager.play_sfx("checkpoint", 1.15, -3.0)
		else:
			_next_checkpoint_idx = (idx + 1) % _total_checkpoints
			AudioManager.play_sfx("checkpoint", 1.0, -5.0)
			hud.show_toast("CHECKPOINT!", Color(0.35, 0.95, 0.55))


func _finish_race() -> void:
	_race_finished = true
	_race_active = false
	car.controls_enabled = false
	AudioManager.stop_vehicle_loops()
	AudioManager.play_sfx("go", 1.2, -2.0)
	PillowfortGamepad.clear_controls()

	var is_best := false
	if GameState.best_race_time < 0.0 or _race_time < GameState.best_race_time:
		GameState.best_race_time = _race_time
		is_best = true

	pause_menu.show_finish_screen(_race_time, is_best)


func _on_respawn_requested() -> void:
	if _race_finished:
		return
	car.respawn_at(_respawn_pos, _respawn_basis)
	chase_cam.snap_to_target()
	hud.show_toast("RESPAWNED!", Color(1.0, 0.82, 0.24))


func _on_car_drift_changed(drifting: bool, ratio: float, tier: int) -> void:
	hud.update_drift_gauge(drifting, ratio, tier)


func _on_car_boost(boost_type: String) -> void:
	match boost_type:
		"super_drift":
			hud.show_toast("SUPER TURBO!", Color(1.0, 0.58, 0.12))
		"mini_drift":
			hud.show_toast("MINI TURBO!", Color(0.22, 0.88, 1.0))
		"pad":
			hud.show_toast("BOOST PAD!", Color(0.28, 1.0, 0.55))


func _on_car_landing_boost() -> void:
	hud.show_toast("CLEAN LANDING! +BOOST", Color(1.0, 0.88, 0.20))


func _on_powerup_pressed() -> void:
	AudioManager.play_sfx("empty_powerup", 1.0, -4.0)
	hud.show_toast("NO POWER-UP (PART 2!)", Color(0.95, 0.55, 0.98))


func _on_pause_requested() -> void:
	if _race_finished:
		return
	get_tree().paused = true
	AudioManager.stop_vehicle_loops()
	PillowfortGamepad.clear_controls()
	pause_menu.show_pause()


func _on_resume_requested() -> void:
	pause_menu.hide_menu()
	get_tree().paused = false
	_configure_platform_gamepad()


func _on_restart_requested() -> void:
	get_tree().paused = false
	AudioManager.stop_vehicle_loops()
	get_tree().reload_current_scene()


func _on_menu_requested() -> void:
	get_tree().paused = false
	AudioManager.stop_vehicle_loops()
	PillowfortGamepad.clear_controls()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
