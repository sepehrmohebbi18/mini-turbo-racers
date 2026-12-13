extends Node3D

const SCENE_AI_CAR := preload("res://scenes/vehicle/ai_car.tscn")
const SCENE_CRATE := preload("res://scenes/obstacles/item_crate.tscn")
const SCENE_PROJ := preload("res://scenes/projectiles/powerup_projectile.tscn")
const SCENE_HAZARD := preload("res://scenes/obstacles/hazard_drop.tscn")

const POWERUP_POOL := [
	{"id": "toy_rocket", "name": "TOY ROCKET", "short": "ROCKET"},
	{"id": "homing_dart", "name": "HOMING DART", "short": "HOMING"},
	{"id": "spring_mine", "name": "SPRING MINE", "short": "SPRING"},
	{"id": "bubble_shield", "name": "BUBBLE SHIELD", "short": "SHIELD"},
	{"id": "windup_nitro", "name": "WIND-UP NITRO", "short": "NITRO"},
	{"id": "emp_shockwave", "name": "EMP SHOCKWAVE", "short": "EMP"},
]

@onready var car: RigidBody3D = $ToyCar
@onready var chase_cam: Camera3D = $ChaseCamera
@onready var hud: CanvasLayer = $HUD
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var dynamic_holder: Node3D = $DynamicHolder

var _ai_cars: Array[Node3D] = []
var _proj_pool: Array[Area3D] = []
var _hazard_pool: Array[Area3D] = []
var _proj_idx: int = 0
var _hazard_idx: int = 0
var _held_powerup: Dictionary = {}
var _time_left: float = 60.0
var _match_active: bool = false
var _match_over: bool = false
var _knockouts: int = 0


func _ready() -> void:
	get_tree().paused = false
	AudioManager.set_paused_ducking(false)
	AudioManager.play_track_music("bedroom", 0.40)
	PillowfortGamepad.set_controls({
		"dpad": "arrows",
		"a": {"label": "DRIFT", "key": "Space"},
		"b": {"label": "FIRE", "key": "E"},
		"x": {"label": "SKILL", "key": "Q"},
	})

	for i in range(6):
		var pr := SCENE_PROJ.instantiate() as Area3D
		dynamic_holder.add_child(pr)
		_proj_pool.append(pr)
	for i in range(6):
		var hz := SCENE_HAZARD.instantiate() as Area3D
		dynamic_holder.add_child(hz)
		_hazard_pool.append(hz)

	# Spawn 4 Mystery Item Crates around the guardless circular toy table
	for a_deg in [0.0, 90.0, 180.0, 270.0]:
		var ang := deg_to_rad(a_deg)
		var cr := SCENE_CRATE.instantiate()
		cr.position = Vector3(cos(ang) * 13.0, 0.2, sin(ang) * 13.0)
		cr.crate_picked.connect(_on_crate_picked)
		dynamic_holder.add_child(cr)

	# Spawn 3 Sumo AI Rivals
	var rivals: Array[String] = ["bumper_tank", "chonk_crusher", "mud_hopper"]
	var empty_pts: Array[Vector3] = []
	for i in range(3):
		var ang := deg_to_rad(90.0 * float(i + 1))
		var ai := SCENE_AI_CAR.instantiate()
		dynamic_holder.add_child(ai)
		ai.global_position = Vector3(cos(ang) * 14.0, 0.8, sin(ang) * 14.0)
		ai.setup_racer(rivals[i], empty_pts, 0, 0.0, 22.0 + float(i) * 1.5, 1)
		ai.sumo_mode = true
		ai.sumo_arena_radius = 23.5
		_ai_cars.append(ai)

	car.global_position = Vector3(14.0, 1.2, 0.0)
	car.look_at(Vector3(0.0, 1.2, 0.0), Vector3.UP)
	car.fall_respawn_y = -6.0
	chase_cam.snap_to_target()

	car.drift_state_changed.connect(func(d, r, t): hud.update_drift_gauge(d, r, t))
	car.hyper_state_changed.connect(func(r, h): hud.update_hyper_gauge(r, h))
	car.fell_off_track.connect(_on_player_fell_off)
	hud.pause_requested.connect(_on_pause_requested)
	hud.respawn_requested.connect(func(): hud.show_toast("DON'T FALL OFF!", Color(1, 0.6, 0.2)))
	hud.powerup_pressed.connect(_on_powerup_pressed)
	hud.ability_pressed.connect(func(): car.trigger_active_ability())
	hud.bind_car(car)

	pause_menu.resume_requested.connect(_on_resume_requested)
	pause_menu.restart_requested.connect(func(): get_tree().paused = false; get_tree().reload_current_scene())
	pause_menu.menu_requested.connect(func(): get_tree().paused = false; get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))

	hud.update_powerup("")
	hud.update_hyper_gauge(0.0, false)
	hud.update_coins(0)
	_start_sumo_countdown()


func _start_sumo_countdown() -> void:
	car.controls_enabled = false
	for s in ["3", "2", "1"]:
		if not is_inside_tree():
			return
		hud.show_banner(s, Color(1, 0.86, 0.2), 0.65)
		AudioManager.play_sfx("countdown", 1.0, -4.0)
		await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return
	hud.show_banner("SUMO BRAWL!", Color(1, 0.44, 0.16), 1.1)
	AudioManager.play_sfx("go", 1.0, -3.0)
	car.controls_enabled = true
	_match_active = true
	for ai in _ai_cars:
		ai.race_active = true


func _process(delta: float) -> void:
	var kmh := int(round(car.current_speed * 3.6))
	hud.update_speed(kmh, car.boost_timer > 0.0 or car.is_hyper, false)
	hud.update_ability_cooldown(car.ability_cooldown)

	if not _match_active or _match_over:
		return

	_time_left = maxf(0.0, _time_left - delta)
	hud.update_timer(_time_left)

	# Check bumper collisions between player and AI rivals for juicy sumo knockback!
	var alive_rivals := 0
	for ai in _ai_cars:
		if not ai.is_eliminated:
			alive_rivals += 1
			if car.global_position.distance_to(ai.global_position) < 2.6:
				var push := (ai.global_position - car.global_position).normalized()
				ai.apply_combat_hit("sumo_bump", car.global_position, 0)
				car.apply_central_impulse(-push * 8.0)
				car.trigger_squash(Vector3(1.22, 0.80, 0.86))
				AudioManager.play_sfx("block_smash", 1.0, -4.0)

	_knockouts = 3 - alive_rivals
	hud.pos_label.text = "KO: %d/3" % _knockouts
	hud.lap_label.text = "ALIVE: %d" % (alive_rivals + 1)

	if alive_rivals == 0:
		_finish_sumo(true)
	elif _time_left <= 0.0:
		_finish_sumo(true)


func _on_player_fell_off() -> void:
	if not _match_over:
		_finish_sumo(false)


func _finish_sumo(won: bool) -> void:
	_match_over = true
	_match_active = false
	car.controls_enabled = false
	for ai in _ai_cars:
		ai.race_active = false
	AudioManager.stop_vehicle_loops()
	PillowfortGamepad.clear_controls()

	var reward := (240 if won else 70) + _knockouts * 45
	GameState.add_coins(reward)
	pause_menu.show_finish_screen(60.0 - _time_left, false, 1 if won else 4, reward)
	pause_menu.title_label.text = "SUMO CHAMPION!" if won else "KNOCKED OFF!"


func _on_crate_picked(picker: Node) -> void:
	if picker == car and _held_powerup.is_empty():
		_held_powerup = POWERUP_POOL[randi() % POWERUP_POOL.size()]
		hud.update_powerup(str(_held_powerup["short"]))
		hud.show_toast("GOT " + str(_held_powerup["name"]) + "!", Color(0.92, 0.56, 1.0))


func _on_powerup_pressed() -> void:
	if not _match_active or _match_over or _held_powerup.is_empty():
		return
	var pid := str(_held_powerup["id"])
	_held_powerup = {}
	hud.update_powerup("")
	var fwd := -car.global_transform.basis.z
	match pid:
		"toy_rocket", "homing_dart":
			var target: Node3D = null
			for ai in _ai_cars:
				if not ai.is_eliminated:
					target = ai
					break
			var pr := _proj_pool[_proj_idx]
			_proj_idx = (_proj_idx + 1) % _proj_pool.size()
			pr.launch(car.global_position + fwd * 2.5 + Vector3.UP * 0.7, fwd, car, pid == "homing_dart", target, 0)
			AudioManager.play_sfx("rocket", 1.0, -3.0)
		"spring_mine":
			var hz := _hazard_pool[_hazard_idx]
			_hazard_idx = (_hazard_idx + 1) % _hazard_pool.size()
			hz.deploy(car.global_position - fwd * 2.5, "spring_mine", car, 0)
			AudioManager.play_sfx("jump", 1.0, -3.0)
		"bubble_shield":
			car.activate_bubble_shield()
		"windup_nitro":
			car.apply_windup_nitro()
		"emp_shockwave":
			AudioManager.play_sfx("emp", 1.0, -2.0)
			for ai in _ai_cars:
				if not ai.is_eliminated and car.global_position.distance_to(ai.global_position) < 20.0:
					ai.apply_combat_hit("sumo_bump", car.global_position, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if get_tree().paused:
			_on_resume_requested()
		else:
			_on_pause_requested()
	elif event.is_action_pressed("powerup") and not get_tree().paused:
		_on_powerup_pressed()
	elif event.is_action_pressed("ability") and not get_tree().paused:
		car.trigger_active_ability()


func _on_pause_requested() -> void:
	if _match_over:
		return
	get_tree().paused = true
	AudioManager.stop_vehicle_loops()
	PillowfortGamepad.clear_controls()
	pause_menu.show_pause()


func _on_resume_requested() -> void:
	pause_menu.hide_menu()
	get_tree().paused = false
