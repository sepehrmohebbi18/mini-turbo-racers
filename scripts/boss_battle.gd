extends Node3D

const SCENE_CRATE := preload("res://scenes/obstacles/item_crate.tscn")
const SCENE_PROJ := preload("res://scenes/projectiles/powerup_projectile.tscn")
const SCENE_AI_CAR := preload("res://scenes/vehicle/ai_car.tscn")

@onready var car: RigidBody3D = $ToyCar
@onready var chase_cam: Camera3D = $ChaseCamera
@onready var hud: CanvasLayer = $HUD
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var boss_pivot: Node3D = $BossRoot
@onready var boss_key: Node3D = $BossRoot/WindUpKey
@onready var boss_weakpoint: Area3D = $BossRoot/WeakPointArea
@onready var shock_ring: MeshInstance3D = $BossRoot/ShockRing
@onready var boss_hp_bar: ProgressBar = $BossOverlay/Margin/TopBox/BossHPBar
@onready var dynamic_holder: Node3D = $DynamicHolder

var _boss_hp: int = 200
var _boss_max_hp: int = 200
var _held_powerup: Dictionary = {}
var _proj_pool: Array[Area3D] = []
var _proj_idx: int = 0
var _buddies: Array[Node3D] = []
var _battle_active: bool = false
var _battle_over: bool = false
var _elapsed: float = 0.0
var _attack_timer: float = 2.8
var _buddy_fire_timer: float = 3.5


func _ready() -> void:
	get_tree().paused = false
	AudioManager.set_paused_ducking(false)
	AudioManager.play_track_music("volcano", 0.40)
	PillowfortGamepad.set_controls({
		"dpad": "arrows",
		"a": {"label": "DRIFT", "key": "Space"},
		"b": {"label": "FIRE", "key": "E"},
		"x": {"label": "SKILL", "key": "Q"},
	})

	for i in range(8):
		var pr := SCENE_PROJ.instantiate() as Area3D
		dynamic_holder.add_child(pr)
		_proj_pool.append(pr)

	# Connect WeakPointArea hit receiver
	boss_weakpoint.set_script(preload("res://scripts/boss_weakpoint.gd"))
	boss_weakpoint.weakpoint_hit.connect(_on_boss_damaged)

	# Spawn 6 Mystery Crates in a ring around the Giant Wind-Up Boss!
	for i in range(6):
		var ang := deg_to_rad(60.0 * float(i))
		var cr := SCENE_CRATE.instantiate()
		cr.position = Vector3(cos(ang) * 20.0, 0.2, sin(ang) * 20.0)
		cr.crate_picked.connect(_on_crate_picked)
		dynamic_holder.add_child(cr)

	# Spawn 2 Co-Op Buddy AI Teammates circling the arena and helping blast the Boss!
	var circle_pts: Array[Vector3] = []
	for i in range(16):
		var a := TAU * float(i) / 16.0
		circle_pts.append(Vector3(cos(a) * 23.0, 0.5, sin(a) * 23.0))

	for i in range(2):
		var bd := SCENE_AI_CAR.instantiate()
		dynamic_holder.add_child(bd)
		var start_idx := i * 8
		bd.global_position = circle_pts[start_idx]
		bd.setup_racer("spring_bean" if i == 0 else "flash_buggy", circle_pts, start_idx + 1, 0.0, 24.0, 0)
		_buddies.append(bd)

	car.global_position = Vector3(0.0, 1.2, 24.0)
	car.look_at(Vector3(0.0, 1.2, 0.0), Vector3.UP)
	chase_cam.snap_to_target()

	car.drift_state_changed.connect(func(d, r, t): hud.update_drift_gauge(d, r, t))
	car.hyper_state_changed.connect(func(r, h): hud.update_hyper_gauge(r, h))
	car.fell_off_track.connect(func(): car.respawn_at(Vector3(0.0, 1.2, 24.0), Basis.IDENTITY))
	hud.pause_requested.connect(_on_pause_requested)
	hud.respawn_requested.connect(func(): car.respawn_at(Vector3(0.0, 1.2, 24.0), Basis.IDENTITY))
	hud.powerup_pressed.connect(_on_powerup_pressed)
	hud.ability_pressed.connect(func(): car.trigger_active_ability())
	hud.bind_car(car)

	pause_menu.resume_requested.connect(_on_resume_requested)
	pause_menu.restart_requested.connect(func(): get_tree().paused = false; get_tree().reload_current_scene())
	pause_menu.menu_requested.connect(func(): get_tree().paused = false; get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))

	boss_hp_bar.max_value = _boss_max_hp
	boss_hp_bar.value = _boss_hp
	var bfill := StyleBoxFlat.new()
	bfill.bg_color = Color(0.96, 0.22, 0.24)
	bfill.set_corner_radius_all(6)
	boss_hp_bar.add_theme_stylebox_override("fill", bfill)
	hud.pos_label.text = "CO-OP BOSS"
	hud.lap_label.text = "HP: %d" % _boss_hp
	hud.update_powerup("")
	_start_boss_intro()


func _start_boss_intro() -> void:
	car.controls_enabled = false
	hud.show_banner("GIANT WIND-UP TITAN!", Color(1, 0.38, 0.16), 1.4)
	AudioManager.play_sfx("event", 0.9, -2.0)
	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree():
		return
	hud.show_banner("GRAB CRATES & BLAST IT!", Color(0.28, 0.96, 0.56), 1.2)
	AudioManager.play_sfx("go", 1.0, -3.0)
	car.controls_enabled = true
	_battle_active = true
	for bd in _buddies:
		bd.race_active = true


func _process(delta: float) -> void:
	var kmh := int(round(car.current_speed * 3.6))
	hud.update_speed(kmh, car.boost_timer > 0.0 or car.is_hyper, false)
	hud.update_ability_cooldown(car.ability_cooldown)

	if boss_key:
		boss_key.rotate_z(delta * 2.8)
	if not _battle_active or _battle_over:
		return

	_elapsed += delta
	hud.update_timer(_elapsed)
	boss_pivot.rotate_y(delta * 0.75)

	# Boss periodic shockwave pulse attack!
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_attack_timer = 4.2
		_fire_boss_shockwave()

	# Co-Op Buddies periodically fire rockets at the Boss weak point!
	_buddy_fire_timer -= delta
	if _buddy_fire_timer <= 0.0 and _buddies.size() > 0:
		_buddy_fire_timer = 4.5
		var bd := _buddies[randi() % _buddies.size()]
		var dir := (boss_weakpoint.global_position - bd.global_position).normalized()
		var pr := _proj_pool[_proj_idx]
		_proj_idx = (_proj_idx + 1) % _proj_pool.size()
		pr.launch(bd.global_position + dir * 2.5 + Vector3.UP * 0.8, dir, bd, true, boss_weakpoint, 0)
		AudioManager.play_sfx("rocket", 1.15, -6.0)


func _fire_boss_shockwave() -> void:
	AudioManager.play_sfx("emp", 0.78, -3.0)
	if shock_ring:
		shock_ring.visible = true
		shock_ring.scale = Vector3.ONE
		var tw := create_tween()
		tw.tween_property(shock_ring, "scale", Vector3(26.0, 1.5, 26.0), 0.7)
		tw.tween_callback(func(): shock_ring.visible = false)
	# Knock back player if too close and grounded!
	if car.global_position.length() < 16.0 and car.is_grounded:
		car.apply_combat_hit("sumo_bump", boss_pivot.global_position, 1)


func _on_boss_damaged(dmg: int) -> void:
	if _battle_over:
		return
	_boss_hp = maxi(0, _boss_hp - dmg)
	boss_hp_bar.value = _boss_hp
	hud.lap_label.text = "HP: %d" % _boss_hp
	AudioManager.play_sfx("block_smash", 0.85, -2.0)
	var tw := create_tween()
	tw.tween_property(boss_pivot, "scale", Vector3(1.12, 0.88, 1.12), 0.08)
	tw.tween_property(boss_pivot, "scale", Vector3.ONE, 0.16)
	hud.show_toast("WEAK POINT HIT! -%d" % dmg, Color(1, 0.86, 0.2))
	if _boss_hp <= 0:
		_victory()


func _victory() -> void:
	_battle_over = true
	_battle_active = false
	car.controls_enabled = false
	for bd in _buddies:
		bd.race_active = false
	AudioManager.stop_vehicle_loops()
	AudioManager.play_sfx("capsule", 1.0, -2.0)
	PillowfortGamepad.clear_controls()

	GameState.add_coins(400)
	GameState.add_mission_progress("coop_match", 1.0)
	pause_menu.show_finish_screen(_elapsed, false, 1, 400)
	pause_menu.title_label.text = "BOSS DEFEATED!"


func _on_crate_picked(picker: Node) -> void:
	if picker == car and _held_powerup.is_empty():
		var boss_items := [
			{"id": "homing_dart", "name": "HOMING DART", "short": "HOMING"},
			{"id": "toy_rocket", "name": "TOY ROCKET", "short": "ROCKET"},
			{"id": "bubble_shield", "name": "BUBBLE SHIELD", "short": "SHIELD"},
			{"id": "windup_nitro", "name": "WIND-UP NITRO", "short": "NITRO"},
		]
		_held_powerup = boss_items[randi() % boss_items.size()]
		hud.update_powerup(str(_held_powerup["short"]))
		hud.show_toast("GOT " + str(_held_powerup["name"]) + "!", Color(0.92, 0.56, 1.0))


func _on_powerup_pressed() -> void:
	if not _battle_active or _battle_over or _held_powerup.is_empty():
		return
	var pid := str(_held_powerup["id"])
	_held_powerup = {}
	hud.update_powerup("")
	var fwd := -car.global_transform.basis.z
	match pid:
		"toy_rocket", "homing_dart":
			var pr := _proj_pool[_proj_idx]
			_proj_idx = (_proj_idx + 1) % _proj_pool.size()
			pr.launch(car.global_position + fwd * 2.5 + Vector3.UP * 0.8, fwd, car, pid == "homing_dart", boss_weakpoint, 0)
			AudioManager.play_sfx("rocket", 1.0, -3.0)
		"bubble_shield":
			car.activate_bubble_shield()
		"windup_nitro":
			car.apply_windup_nitro()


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
	if _battle_over:
		return
	get_tree().paused = true
	AudioManager.stop_vehicle_loops()
	PillowfortGamepad.clear_controls()
	pause_menu.show_pause()


func _on_resume_requested() -> void:
	pause_menu.hide_menu()
	get_tree().paused = false
