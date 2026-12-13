extends CharacterBody3D

@export var racer_name: String = "Rival"
@export var base_speed: float = 19.8
@export var lane_offset: float = 0.0
@export var team_id: int = 1 # 0 = Player Co-Op Team, 1 = Rival Squad

@onready var body_pivot: Node3D = $BodyPivot
@onready var car_body: Node3D = $BodyPivot/CarBodyMesh
@onready var wheels: Array[Node3D] = [
	$Wheels/WheelFL,
	$Wheels/WheelFR,
	$Wheels/WheelRL,
	$Wheels/WheelRR,
]

var waypoints: Array[Vector3] = []
var current_wp_idx: int = 0
var current_lap: int = 1
var race_active: bool = false
var is_eliminated: bool = false
var sumo_mode: bool = false
var sumo_arena_radius: float = 24.0

var _spin_timer: float = 0.0
var _slow_timer: float = 0.0
var _boost_timer: float = 0.0
var _drift_boost_cd: float = 3.5
var _bounce_vel_y: float = 0.0
var _knockback_vel: Vector3 = Vector3.ZERO
var _wheel_spin: float = 0.0
var _squash: Vector3 = Vector3.ONE
var _squash_vel: Vector3 = Vector3.ZERO
var _car_id: String = "comet_mini"
var _team_marker: MeshInstance3D = null
var _smoothed_normal: Vector3 = Vector3.UP
var _ray_query: PhysicsRayQueryParameters3D = null
var _self_exclude: Array[RID] = []
var _ai_peers: Array = []
var _peer_refresh_cd: float = 0.0
var _idle_phase: float = randf() * TAU
var _idle_t: float = 0.0


func setup_racer(car_id: String, path_pts: Array[Vector3], start_idx: int, offset_x: float, speed_val: float, p_team: int = 1) -> void:
	_car_id = car_id
	waypoints = path_pts
	current_wp_idx = start_idx % max(1, waypoints.size())
	lane_offset = offset_x
	base_speed = speed_val
	team_id = p_team
	var cdata := GameState.get_car_data(car_id)
	racer_name = str(cdata.get("name", "Rival"))
	CarVisuals.apply_car_appearance(car_body, wheels, cdata, "default", "none", "none")
	_attach_team_marker()


func _attach_team_marker() -> void:
	if _team_marker:
		_team_marker.queue_free()
		_team_marker = null
	# Only show a subtle green beacon above a Co-Op teammate (no floating red discs above rivals)
	if team_id != 0:
		return
	_team_marker = MeshInstance3D.new()
	var sp := CylinderMesh.new()
	sp.top_radius = 0.02
	sp.bottom_radius = 0.22
	sp.height = 0.36
	sp.radial_segments = 4
	_team_marker.mesh = sp
	_team_marker.position = Vector3(0.0, 2.15, 0.0)
	_team_marker.rotation_degrees.x = 180.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var col := Color(0.24, 0.96, 0.62)
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.4
	_team_marker.material_override = m
	add_child(_team_marker)


func get_progress_score() -> float:
	if waypoints.is_empty():
		return 0.0
	return float(current_lap) * 1000.0 + (float(current_wp_idx) / float(waypoints.size())) * 990.0


func apply_buddy_slipstream() -> void:
	_boost_timer = maxf(_boost_timer, 1.1)
	_squash = Vector3(0.88, 0.92, 1.20)


func apply_ram_impulse(ram_vel: Vector3, rammer_pos: Vector3) -> void:
	if is_eliminated:
		return
	var push := global_position - rammer_pos
	push.y = 0.0
	if push.length_squared() < 0.001:
		push = Vector3(ram_vel.x, 0.0, ram_vel.z)
	push = push.normalized()
	var ram_dir := Vector3(ram_vel.x, 0.0, ram_vel.z)
	var ram_spd := ram_dir.length()
	if ram_spd > 0.1:
		push = (push * 0.55 + (ram_dir / ram_spd) * 0.45).normalized()
	# Lateral scatter so the front car is knocked aside and forward rather than blocking the rear car
	var side_vec := push.cross(Vector3.UP).normalized()
	var side_sign := 1.0 if global_transform.basis.x.dot(push) >= 0.0 else -1.0
	var impulse_mag := clampf(ram_spd * 0.82, 10.5, 26.0)
	_knockback_vel += push * impulse_mag + side_vec * (side_sign * 7.5)
	_slow_timer = maxf(_slow_timer, 0.35)
	_squash = Vector3(0.84, 1.18, 1.14)


func apply_combat_hit(kind: String, hit_pos: Vector3, attacker_team: int = -1) -> void:
	# Co-Op friendly fire protection: teammates never stun each other!
	if attacker_team >= 0 and attacker_team == team_id:
		return
	match kind:
		"toy_rocket", "homing_dart":
			_spin_timer = 1.15
			_bounce_vel_y = minf(_bounce_vel_y + 4.2, 4.8)
			var push := (global_position - hit_pos).normalized()
			push.y = 0.0
			_knockback_vel = push * 13.0
			_squash = Vector3(1.30, 0.70, 0.85)
			AudioManager.play_sfx("block_smash", 0.9, -4.0)
		"slime_slick":
			_spin_timer = 1.05
			_slow_timer = 1.6
			_squash = Vector3(1.18, 0.84, 1.10)
			AudioManager.play_sfx("splash", 1.0, -4.0)
		"spring_mine":
			_bounce_vel_y = minf(_bounce_vel_y + 5.2, 5.5)
			_spin_timer = 0.85
			_squash = Vector3(0.82, 1.32, 0.90)
			AudioManager.play_sfx("jump", 1.15, -3.0)
		"emp_shockwave":
			_slow_timer = 2.4
			_squash = Vector3(1.22, 0.82, 1.12)
		"sumo_bump":
			var push := (global_position - hit_pos).normalized()
			push.y = 0.0
			_knockback_vel = push * 19.0
			_squash = Vector3(1.26, 0.76, 0.86)


func set_in_slow_zone(entering: bool) -> void:
	if entering:
		_slow_timer = maxf(_slow_timer, 0.55)


func _sample_road_surface(pos: Vector3, fallback_y: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	if space:
		if _ray_query == null:
			_ray_query = PhysicsRayQueryParameters3D.new()
			_ray_query.collision_mask = 1
			_ray_query.collide_with_areas = false
			_ray_query.collide_with_bodies = true
			if _self_exclude.is_empty():
				_self_exclude.append(get_rid())
			_ray_query.exclude = _self_exclude
		_ray_query.from = pos + Vector3.UP * 4.5
		_ray_query.to = pos - Vector3.UP * 10.0
		var hit := space.intersect_ray(_ray_query)
		if not hit.is_empty():
			var nrm: Vector3 = hit["normal"]
			if nrm.y > 0.35:
				return {"hit": true, "y": float(hit["position"].y), "normal": nrm.normalized()}
	return {"hit": false, "y": fallback_y, "normal": Vector3.UP}


func _physics_process(delta: float) -> void:
	_idle_t += delta
	var f := (Vector3.ONE - _squash) * 140.0 - _squash_vel * 12.0
	_squash_vel += f * delta
	_squash += _squash_vel * delta
	body_pivot.scale = _squash

	if not race_active:
		# Eager idle engine hum while waiting on starting grid
		body_pivot.position.y = sin(_idle_t * 24.0 + _idle_phase) * 0.005
		body_pivot.rotation.z = sin(_idle_t * 18.0 + _idle_phase) * 0.006
		return
	body_pivot.position.y = 0.0
	body_pivot.rotation.z = 0.0
	if is_eliminated:
		return

	if _spin_timer > 0.0:
		_spin_timer -= delta
		body_pivot.rotate_y(delta * 10.0)
	else:
		body_pivot.rotation.y = lerpf(body_pivot.rotation.y, 0.0, delta * 10.0)
	if _slow_timer > 0.0:
		_slow_timer -= delta
	if _boost_timer > 0.0:
		_boost_timer -= delta

	# Sumo Arena AI behavior: chase nearest opponent and try to bump them off!
	if sumo_mode:
		_process_sumo_ai(delta)
		return

	if waypoints.is_empty():
		return

	# Smart AI periodic drift-boost!
	_drift_boost_cd -= delta
	if _drift_boost_cd <= 0.0:
		_drift_boost_cd = randf_range(4.8, 7.8)
		_boost_timer = 0.90
		_squash = Vector3(0.90, 0.94, 1.16)

	var n_wps := waypoints.size()
	var prev_pt := waypoints[(current_wp_idx - 1 + n_wps) % n_wps]
	var target_pt := waypoints[current_wp_idx]
	var next_pt := waypoints[(current_wp_idx + 1) % n_wps]
	var seg_dir := (next_pt - target_pt)
	seg_dir.y = 0.0
	var right_v := Vector3.RIGHT
	if seg_dir.length_squared() > 0.01:
		right_v = seg_dir.normalized().cross(Vector3.UP).normalized()

	var aim_pos := target_pt + right_v * lane_offset
	var to_aim := aim_pos - global_position
	var flat_to_aim := Vector3(to_aim.x, 0.0, to_aim.z)
	var flat_dist := flat_to_aim.length()

	if flat_dist < 6.5:
		var prev_idx := current_wp_idx
		current_wp_idx = (current_wp_idx + 1) % n_wps
		if current_wp_idx < prev_idx:
			current_lap += 1

	var spd := base_speed
	if _boost_timer > 0.0:
		spd *= 1.22
	if _spin_timer > 0.0:
		spd *= 0.38
	elif _slow_timer > 0.0:
		spd *= 0.58

	var move_dir := flat_to_aim.normalized() if flat_dist > 0.05 else (-global_transform.basis.z)
	var target_vel := move_dir * spd + Vector3(_knockback_vel.x, 0.0, _knockback_vel.z)
	_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, delta * 5.5)

	# AI-to-AI rear/side bump momentum transfer: rear car knocks front car aside instead of stalling
	_peer_refresh_cd -= delta
	if _peer_refresh_cd <= 0.0 or _ai_peers.is_empty():
		_peer_refresh_cd = 1.0
		_ai_peers = get_tree().get_nodes_in_group("ai_car")
	for other in _ai_peers:
		if other == self or not (other is Node3D) or not is_instance_valid(other):
			continue
		var diff := (other as Node3D).global_position - global_position
		diff.y = 0.0
		var dist_sq := diff.length_squared()
		if dist_sq > 0.0025 and dist_sq < 5.5225:
			var dist := sqrt(dist_sq)
			var dir_to_other := diff / dist
			if move_dir.dot(dir_to_other) > 0.35 and other.has_method("apply_ram_impulse"):
				other.apply_ram_impulse(target_vel, global_position)

	global_position.x += target_vel.x * delta
	global_position.z += target_vel.z * delta

	# Grounded suspension & gravity: sample actual road surface directly under the AI car
	# so it hugs slopes, lava bridges, bumps, and boost pads without ever launching into the air!
	var seg_len_xz := maxf(1.0, Vector2(target_pt.x - prev_pt.x, target_pt.z - prev_pt.z).length())
	var seg_t := clampf(1.0 - flat_dist / seg_len_xz, 0.0, 1.0)
	var interp_wp_y := lerpf(prev_pt.y, target_pt.y, seg_t)
	var surf := _sample_road_surface(global_position, interp_wp_y)
	var ground_y := float(surf["y"]) + 0.22
	var road_normal: Vector3 = surf["normal"]

	# Apply sane vertical velocity limits & strong downward gravity
	_bounce_vel_y = clampf(_bounce_vel_y, -18.0, 5.5)
	if _bounce_vel_y > 0.05 or global_position.y > ground_y + 0.12:
		_bounce_vel_y = maxf(_bounce_vel_y - 34.0 * delta, -18.0)
		var next_y := global_position.y + _bounce_vel_y * delta
		if next_y <= ground_y:
			global_position.y = ground_y
			_bounce_vel_y = 0.0
		else:
			# Hard ceiling above road surface so opponents never fly into the air
			global_position.y = minf(next_y, ground_y + 1.65)
	else:
		_bounce_vel_y = 0.0
		global_position.y = lerpf(global_position.y, ground_y, 1.0 - exp(-16.0 * delta))

	# Smoothly align pitch/roll with the road slope while staying upright
	var stable_up := road_normal.lerp(Vector3.UP, 0.45).normalized()
	_smoothed_normal = _smoothed_normal.lerp(stable_up, 1.0 - exp(-10.0 * delta)).normalized()
	var look_dir := Vector3(move_dir.x, 0.0, move_dir.z)
	if look_dir.length_squared() > 0.01:
		var fwd_n := look_dir.normalized()
		var right_n := fwd_n.cross(_smoothed_normal)
		if right_n.length_squared() > 0.001:
			right_n = right_n.normalized()
			var slope_fwd := _smoothed_normal.cross(right_n).normalized()
			var target_basis := Basis(right_n, _smoothed_normal, -slope_fwd).orthonormalized()
			global_transform.basis = global_transform.basis.slerp(target_basis, 1.0 - exp(-7.5 * delta)).orthonormalized()

	_wheel_spin -= (spd / 0.40) * delta
	for w in wheels:
		w.rotation.x = _wheel_spin


func _process_sumo_ai(delta: float) -> void:
	# Stay away from edge if too far out, otherwise charge nearest rival/player
	var flat_pos := Vector2(global_position.x, global_position.z)
	var desired_dir := Vector3.ZERO
	if flat_pos.length() > sumo_arena_radius * 0.72:
		desired_dir = Vector3(-global_position.x, 0.0, -global_position.z).normalized()
	else:
		var players := get_tree().get_nodes_in_group("player_car")
		if players.size() > 0 and players[0] is Node3D:
			var p := players[0] as Node3D
			var d := p.global_position - global_position
			d.y = 0.0
			if d.length_squared() > 0.5:
				desired_dir = d.normalized()

	var spd := base_speed * (0.45 if _slow_timer > 0.0 else 0.85)
	var vel := desired_dir * spd + _knockback_vel
	_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, delta * 3.5)

	global_position.x += vel.x * delta
	global_position.z += vel.z * delta
	if Vector2(global_position.x, global_position.z).length() > sumo_arena_radius + 1.2:
		_bounce_vel_y -= 30.0 * delta
		global_position.y += _bounce_vel_y * delta
		if global_position.y < -8.0:
			is_eliminated = true
			visible = false
	else:
		global_position.y = lerpf(global_position.y, 0.6, delta * 8.0)

	if desired_dir.length_squared() > 0.01:
		var tb := Basis.looking_at(desired_dir, Vector3.UP)
		global_transform.basis = global_transform.basis.slerp(tb, clampf(delta * 5.0, 0.0, 1.0)).orthonormalized()
	_wheel_spin -= (spd / 0.40) * delta
	for w in wheels:
		w.rotation.x = _wheel_spin
