extends CharacterBody3D

signal finished_race(ai_node: Node3D)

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
var _whisker_query: PhysicsRayQueryParameters3D = null
var _self_exclude: Array[RID] = []
var _ai_peers: Array = []
var _peer_refresh_cd: float = 0.0
var _idle_phase: float = randf() * TAU
var _idle_t: float = 0.0

var car_weight: float = 1.0
var current_velocity_xz: Vector3 = Vector3.ZERO
var _in_slow_zone_count: int = 0
var _stuck_timer: float = 0.0
var _unstick_rev_timer: float = 0.0
var _unstick_dir: Vector3 = Vector3.ZERO
var _avoid_timer: float = 0.0
var _avoid_side: float = 1.0
var _whisker_lane: float = 0.0
var _whisker_tick: int = 0
var _smoothed_move_dir: Vector3 = Vector3.ZERO
var _shove_coast_timer: float = 0.0
var _obstacle_hit_cd: float = 0.0
var _peer_bump_cds: Dictionary = {}
var _excepted_ids: Dictionary = {}
var obstacle_hit_count: int = 0
var stuck_recovery_count: int = 0
var last_obstacle_name: String = ""
var has_finished_race: bool = false
var finish_time: float = -1.0
var celebrating: bool = false
var coasting_after_finish: bool = false
var _celebrate_t: float = 0.0
var _celebrate_fwd: Vector3 = Vector3.FORWARD


func _ready() -> void:
	collision_layer = 1
	collision_mask = 3
	call_deferred("_sync_collision_exceptions")


func _sync_collision_exceptions() -> void:
	if not is_inside_tree():
		return
	for p in get_tree().get_nodes_in_group("player_car"):
		if p is PhysicsBody3D and is_instance_valid(p):
			var pid := p.get_instance_id()
			if not _excepted_ids.has(pid):
				add_collision_exception_with(p)
				if p.has_method("add_collision_exception_with"):
					(p as PhysicsBody3D).add_collision_exception_with(self)
				_excepted_ids[pid] = true
	for peer in _ai_peers:
		if peer != self and peer is PhysicsBody3D and is_instance_valid(peer):
			var aid: int = (peer as Object).get_instance_id()
			if not _excepted_ids.has(aid):
				add_collision_exception_with(peer)
				_excepted_ids[aid] = true


func get_weight() -> float:
	return car_weight


func setup_racer(car_id: String, path_pts: Array[Vector3], start_idx: int, offset_x: float, speed_val: float, p_team: int = 1) -> void:
	_car_id = car_id
	waypoints = path_pts
	current_wp_idx = start_idx % max(1, waypoints.size())
	lane_offset = offset_x
	base_speed = speed_val
	team_id = p_team
	var cdata := GameState.get_car_data(car_id)
	car_weight = 0.88 + (float(cdata.get("weight", cdata.get("armor", 60.0))) - 50.0) * 0.005
	racer_name = str(cdata.get("name", "Rival"))
	CarVisuals.apply_car_appearance(car_body, wheels, cdata, "default", "none", "none")
	_attach_team_marker()
	_sync_collision_exceptions()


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


func get_car_id() -> String:
	return _car_id


func can_cross_finish_lap(target_laps: int) -> bool:
	if has_finished_race or is_eliminated:
		return false
	if current_lap > target_laps:
		return true
	if current_lap == target_laps and not waypoints.is_empty():
		return current_wp_idx >= int(float(waypoints.size()) * 0.72)
	return false


func trigger_victory_celebration() -> void:
	celebrating = true
	coasting_after_finish = false
	race_active = false
	_celebrate_t = 0.0
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	_celebrate_fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	_spin_timer = 0.0
	_slow_timer = 0.0
	_knockback_vel = Vector3.ZERO
	_squash = Vector3(0.84, 1.24, 0.88)


func start_finish_coast() -> void:
	if celebrating:
		return
	coasting_after_finish = true
	race_active = false
	_celebrate_t = 0.0
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	_celebrate_fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	if current_velocity_xz.length_squared() > 0.25:
		_celebrate_fwd = current_velocity_xz.normalized()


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


func apply_car_impulse(impulse_vel: Vector3, spin_dur: float = 0.0, slow_dur: float = 0.25, contact_squash: Vector3 = Vector3(1.18, 0.84, 1.12)) -> void:
	if is_eliminated:
		return
	var imp := Vector3(impulse_vel.x, 0.0, impulse_vel.z)
	if imp.length() > 30.0:
		imp = imp.normalized() * 30.0
	_knockback_vel += imp
	if _knockback_vel.length() > 32.0:
		_knockback_vel = _knockback_vel.normalized() * 32.0
	_shove_coast_timer = maxf(_shove_coast_timer, 0.28)
	if spin_dur > 0.0:
		_spin_timer = maxf(_spin_timer, spin_dur)
	if slow_dur > 0.0:
		_slow_timer = maxf(_slow_timer, slow_dur)
	_squash = contact_squash


func push_by_physics(delta_xz: Vector3) -> KinematicCollision3D:
	var motion := Vector3(delta_xz.x, 0.0, delta_xz.z)
	if motion.length_squared() < 1e-6:
		return null
	var col := move_and_collide(motion, false, 0.02)
	if col != null:
		var n := col.get_normal()
		if n.y <= 0.45:
			var obj := col.get_collider()
			last_obstacle_name = str(obj.name) if obj != null else "Wall"
			if obj != null and obj.has_method("trigger_ai_wobble"):
				obj.trigger_ai_wobble(global_position)
			_slow_timer = maxf(_slow_timer, 0.85)
			_stuck_timer += get_physics_process_delta_time() * 1.8
	return col


func apply_obstacle_hit(kind: String, hit_pos: Vector3) -> void:
	if is_eliminated:
		return
	obstacle_hit_count += 1
	last_obstacle_name = kind
	var push := (global_position - hit_pos)
	push.y = 0.0
	if push.length_squared() < 0.01:
		push = global_transform.basis.z
	push = push.normalized()
	match kind:
		"rolling_ball":
			_knockback_vel = push * clampf(16.5 / maxf(0.75, car_weight), 11.0, 21.0)
			_spin_timer = maxf(_spin_timer, 0.95)
			_slow_timer = maxf(_slow_timer, 1.25)
			_bounce_vel_y = minf(_bounce_vel_y + 3.8, 4.4)
			_squash = Vector3(1.26, 0.74, 0.86)
		"pendulum":
			_knockback_vel = push * clampf(15.5 / maxf(0.75, car_weight), 10.0, 20.0)
			_spin_timer = maxf(_spin_timer, 0.90)
			_slow_timer = maxf(_slow_timer, 1.15)
			_squash = Vector3(1.28, 0.72, 0.85)
		_:
			_knockback_vel = push * clampf(11.0 / maxf(0.75, car_weight), 7.5, 14.0)
			_slow_timer = maxf(_slow_timer, 0.95)
			_squash = Vector3(1.20, 0.80, 0.88)


func set_in_slow_zone(entering: bool) -> void:
	if entering:
		_in_slow_zone_count += 1
		_slow_timer = maxf(_slow_timer, 0.65)
	else:
		_in_slow_zone_count = maxi(0, _in_slow_zone_count - 1)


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

	if celebrating:
		_celebrate_t += delta
		var glide := lerpf(9.5, 0.0, clampf(_celebrate_t / 0.85, 0.0, 1.0))
		if glide > 0.05:
			var col_c := move_and_collide(_celebrate_fwd * glide * delta, false, 0.02)
			if col_c != null and col_c.get_normal().y <= 0.45:
				_celebrate_t = maxf(_celebrate_t, 0.85)
		var surf_c := _sample_road_surface(global_position, global_position.y - 0.22)
		global_position.y = lerpf(global_position.y, float(surf_c["y"]) + 0.22, 1.0 - exp(-14.0 * delta))
		body_pivot.position.y = absf(sin(_celebrate_t * 7.2)) * 0.24
		body_pivot.rotation.z = sin(_celebrate_t * 5.2) * 0.07
		body_pivot.rotation.y = sin(_celebrate_t * 3.8) * 0.08
		_wheel_spin -= (maxf(glide, 5.5) / 0.40) * delta
		for wi in range(wheels.size()):
			wheels[wi].rotation.x = _wheel_spin
			if wi < 2:
				wheels[wi].rotation.y = sin(_celebrate_t * 6.5) * 0.28
		return

	if coasting_after_finish:
		_celebrate_t += delta
		var cspd := lerpf(current_velocity_xz.length(), 0.0, 1.0 - exp(-5.2 * delta))
		current_velocity_xz = _celebrate_fwd * cspd
		if cspd > 0.08:
			move_and_collide(current_velocity_xz * delta, false, 0.02)
		var surf_f := _sample_road_surface(global_position, global_position.y - 0.22)
		global_position.y = lerpf(global_position.y, float(surf_f["y"]) + 0.22, 1.0 - exp(-14.0 * delta))
		_wheel_spin -= (cspd / 0.40) * delta
		for wi in range(wheels.size()):
			wheels[wi].rotation.x = _wheel_spin
		return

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
	if _shove_coast_timer > 0.0:
		_shove_coast_timer = maxf(0.0, _shove_coast_timer - delta)
	if _unstick_rev_timer > 0.0:
		_unstick_rev_timer = maxf(0.0, _unstick_rev_timer - delta)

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
	# Monotonic forward waypoint check: never U-turn for a passed waypoint!
	for _advance_check in range(2):
		var cur_tp := waypoints[current_wp_idx]
		var next_tp := waypoints[(current_wp_idx + 1) % n_wps]
		var advance_seg := next_tp - cur_tp
		advance_seg.y = 0.0
		var to_cur := Vector3(cur_tp.x - global_position.x, 0.0, cur_tp.z - global_position.z)
		var d_cur := to_cur.length()
		var passed_plane := false
		if advance_seg.length_squared() > 0.01:
			var seg_fwd := advance_seg.normalized()
			passed_plane = (Vector3(global_position.x - cur_tp.x, 0.0, global_position.z - cur_tp.z)).dot(seg_fwd) > -0.6 and d_cur < 18.0
		if d_cur < 7.5 or passed_plane:
			var prev_idx := current_wp_idx
			current_wp_idx = (current_wp_idx + 1) % n_wps
			if current_wp_idx < prev_idx and not has_finished_race:
				current_lap += 1
		else:
			break

	var prev_pt := waypoints[(current_wp_idx - 1 + n_wps) % n_wps]
	var target_pt := waypoints[current_wp_idx]
	var next_pt := waypoints[(current_wp_idx + 1) % n_wps]
	var look_pt := waypoints[(current_wp_idx + 2) % n_wps]
	var seg_dir := (next_pt - target_pt)
	seg_dir.y = 0.0
	var seg_dir_n := seg_dir.normalized() if seg_dir.length_squared() > 0.01 else Vector3.FORWARD
	var next_seg := (look_pt - next_pt)
	next_seg.y = 0.0
	var next_seg_n := next_seg.normalized() if next_seg.length_squared() > 0.01 else seg_dir_n
	var right_v := seg_dir_n.cross(Vector3.UP).normalized()

	# 2-waypoint curve lookahead: compute corner sharpness and slight apex shift
	var turn_dot := clampf(seg_dir_n.dot(next_seg_n), -1.0, 1.0)
	var turn_cross := seg_dir_n.cross(next_seg_n).y # >0 turning left, <0 turning right
	var apex_shift := 0.0
	if turn_dot < 0.94:
		apex_shift = (-1.0 if turn_cross > 0.0 else 1.0) * clampf((0.94 - turn_dot) * 4.5, 0.0, 1.8)

	# Lightweight forward obstacle/wall whisker raycasts (zero allocations, staggered across frames)
	var cur_fwd := -global_transform.basis.z
	cur_fwd.y = 0.0
	cur_fwd = cur_fwd.normalized() if cur_fwd.length_squared() > 0.01 else seg_dir_n
	var cur_right := cur_fwd.cross(Vector3.UP).normalized()
	_whisker_tick += 1
	var space := get_world_3d().direct_space_state
	if space:
		if _whisker_query == null:
			_whisker_query = PhysicsRayQueryParameters3D.new()
			_whisker_query.collision_mask = 3
			_whisker_query.collide_with_areas = false
			_whisker_query.collide_with_bodies = true
			if _self_exclude.is_empty():
				_self_exclude.append(get_rid())
			_whisker_query.exclude = _self_exclude
		var w_origin := global_position + Vector3.UP * 0.55
		# Probe center + alternating side whisker each tick
		var side_sign := -1.0 if (_whisker_tick % 2 == 0) else 1.0
		var center_hit := false
		_whisker_query.from = w_origin + cur_fwd * 1.15
		_whisker_query.to = w_origin + cur_fwd * 11.5
		var c_res := space.intersect_ray(_whisker_query)
		if not c_res.is_empty():
			var hit_col: Object = c_res.get("collider")
			if not (hit_col is Node and ((hit_col as Node).is_in_group("player_car") or (hit_col as Node).is_in_group("ai_car"))):
				var hn: Vector3 = c_res["normal"]
				if hn.y < 0.45:
					center_hit = true
					var side_dot := hn.dot(right_v)
					var dodge_dir := 1.0 if side_dot >= 0.0 else -1.0
					if absf(side_dot) < 0.18:
						dodge_dir = -1.0 if global_position.distance_squared_to(target_pt + right_v * 2.5) > global_position.distance_squared_to(target_pt - right_v * 2.5) else 1.0
					_whisker_lane = lerpf(_whisker_lane, dodge_dir * 3.2, 0.55)
		var side_ray_dir := (cur_fwd * 0.90 + cur_right * (side_sign * 0.44)).normalized()
		_whisker_query.from = w_origin + cur_fwd * 0.9 + cur_right * (side_sign * 0.65)
		_whisker_query.to = _whisker_query.from + side_ray_dir * 8.5
		var s_res := space.intersect_ray(_whisker_query)
		if not s_res.is_empty():
			var s_col: Object = s_res.get("collider")
			if not (s_col is Node and ((s_col as Node).is_in_group("player_car") or (s_col as Node).is_in_group("ai_car"))):
				var sn: Vector3 = s_res["normal"]
				if sn.y < 0.45:
					_whisker_lane = lerpf(_whisker_lane, -side_sign * 3.0, 0.45)
		elif not center_hit:
			_whisker_lane = lerpf(_whisker_lane, 0.0, 0.14)

	# Car overtaking shift: move cleanly around any slower car directly ahead
	var overtake_shift := 0.0
	for other in _ai_peers:
		if other == self or not (other is Node3D) or not is_instance_valid(other):
			continue
		var d_other := (other as Node3D).global_position - global_position
		d_other.y = 0.0
		var ahead_d := d_other.dot(cur_fwd)
		var lat_d := d_other.dot(cur_right)
		if ahead_d > 1.5 and ahead_d < 7.2 and absf(lat_d) < 1.85:
			overtake_shift = (-2.6 if lat_d >= 0.0 else 2.6)
			break

	var aim_offset := clampf(lane_offset + apex_shift + _whisker_lane + overtake_shift, -3.85, 3.85)
	if _avoid_timer > 0.0:
		_avoid_timer -= delta
		aim_offset = clampf(lane_offset + _avoid_side * 3.6, -3.9, 3.9)

	var aim_pos := target_pt + right_v * aim_offset
	var to_aim := aim_pos - global_position
	var flat_to_aim := Vector3(to_aim.x, 0.0, to_aim.z)
	var flat_dist := flat_to_aim.length()

	if not has_finished_race and current_lap > GameState.total_laps and n_wps >= 2:
		var fin_pt := waypoints[0]
		var fin_fwd := waypoints[1] - fin_pt
		fin_fwd.y = 0.0
		if fin_fwd.length_squared() > 0.01:
			var passed_plane := (Vector3(global_position.x - fin_pt.x, 0.0, global_position.z - fin_pt.z)).dot(fin_fwd.normalized()) >= -0.8
			if passed_plane or current_wp_idx >= 1:
				has_finished_race = true
				finished_race.emit(self)

	var curve_spd_mult := clampf(0.76 + turn_dot * 0.24, 0.78, 1.0)
	var spd := base_speed * curve_spd_mult
	if _boost_timer > 0.0:
		spd *= 1.22
	if _spin_timer > 0.0:
		spd *= 0.35
	elif _slow_timer > 0.0 or _in_slow_zone_count > 0:
		spd *= 0.54
	if _shove_coast_timer > 0.0:
		spd *= 0.35

	var raw_move_dir := flat_to_aim.normalized() if flat_dist > 0.05 else cur_fwd
	if _unstick_rev_timer > 0.0:
		# Clean reverse-pivot recovery away from barrier toward open road
		var away := _unstick_dir if _unstick_dir.length_squared() > 0.1 else -cur_fwd
		raw_move_dir = (away * 0.75 + seg_dir_n * 0.25).normalized()
		spd = base_speed * 0.55
	elif _spin_timer > 0.0 and _knockback_vel.length_squared() > 2.0:
		raw_move_dir = (raw_move_dir * 0.45 + _knockback_vel.normalized() * 0.55).normalized()
	elif _avoid_timer > 0.45:
		raw_move_dir = (raw_move_dir * 0.55 + right_v * (_avoid_side * 0.75)).normalized()

	if _smoothed_move_dir.length_squared() < 0.1:
		_smoothed_move_dir = raw_move_dir
	else:
		_smoothed_move_dir = _smoothed_move_dir.lerp(raw_move_dir, clampf(delta * 9.5, 0.0, 1.0)).normalized()
	var move_dir := _smoothed_move_dir

	var target_vel := move_dir * spd + Vector3(_knockback_vel.x, 0.0, _knockback_vel.z)
	var kb_damp := 2.6 if (_spin_timer > 0.0 or _shove_coast_timer > 0.0) else 5.0
	_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, delta * kb_damp)

	# Decay collision cooldowns
	if _obstacle_hit_cd > 0.0:
		_obstacle_hit_cd = maxf(0.0, _obstacle_hit_cd - delta)
	for pid_k in _peer_bump_cds.keys():
		var cd_v := float(_peer_bump_cds[pid_k]) - delta
		if cd_v <= 0.0:
			_peer_bump_cds.erase(pid_k)
		else:
			_peer_bump_cds[pid_k] = cd_v

	# Symmetric AI-to-AI car physics (oriented ellipsoid check + weight-weighted impulse)
	_peer_refresh_cd -= delta
	if _peer_refresh_cd <= 0.0 or _ai_peers.is_empty():
		_peer_refresh_cd = 0.75
		_ai_peers = get_tree().get_nodes_in_group("ai_car")
		_sync_collision_exceptions()
	for other in _ai_peers:
		if other == self or not (other is Node3D) or not is_instance_valid(other):
			continue
		var o_node := other as Node3D
		var diff := o_node.global_position - global_position
		if absf(diff.y) > 1.35:
			continue
		diff.y = 0.0
		var dist_sq := diff.length_squared()
		if dist_sq > 0.0025 and dist_sq < 6.25:
			var dist := sqrt(dist_sq)
			var n := diff / dist
			var o_fwd := -o_node.global_transform.basis.z
			o_fwd.y = 0.0
			o_fwd = o_fwd.normalized() if o_fwd.length_squared() > 0.001 else cur_fwd
			var o_right := o_fwd.cross(Vector3.UP).normalized()
			var r_self := sqrt(pow(1.16 * n.dot(cur_fwd), 2.0) + pow(0.78 * n.dot(cur_right), 2.0))
			var r_other := sqrt(pow(1.16 * n.dot(o_fwd), 2.0) + pow(0.78 * n.dot(o_right), 2.0))
			var r_sum := r_self + r_other
			if dist >= r_sum:
				continue
			var pen := r_sum - dist
			var oid: int = (other as Object).get_instance_id()
			if other.has_method("push_by_physics"):
				other.push_by_physics(n * minf(pen * 0.65, 0.45))
			var o_vel := Vector3.ZERO
			if other.get("current_velocity_xz") is Vector3:
				o_vel = other.get("current_velocity_xz")
			var v_rel_n := (target_vel - o_vel).dot(n)
			if v_rel_n > 1.0 and not _peer_bump_cds.has(oid) and other.has_method("apply_car_impulse"):
				_peer_bump_cds[oid] = 0.22
				var m_other := float(other.call("get_weight")) if other.has_method("get_weight") else 1.0
				var ratio := clampf(car_weight / (car_weight + m_other), 0.35, 0.70)
				var side_vec := n.cross(Vector3.UP).normalized()
				var s_sign := 1.0 if o_right.dot(n) >= 0.0 else -1.0
				var push_spd := clampf(v_rel_n * (1.10 + 0.55 * ratio) + 4.5, 7.5, 21.0)
				var spin_d := 0.55 if (v_rel_n > 4.5 and absf(move_dir.dot(n)) < 0.75) else 0.0
				other.apply_car_impulse(n * push_spd + side_vec * (s_sign * 4.0), spin_d, 0.32)
				_knockback_vel -= n * clampf(v_rel_n * (1.0 - ratio) * 0.42, 0.8, 4.2)

	# Solid-body XZ movement via move_and_collide (up to 2 slide steps) so bots NEVER ghost through obstacles or walls!
	var prev_xz := Vector3(global_position.x, 0.0, global_position.z)
	var rem := Vector3(target_vel.x, 0.0, target_vel.z) * delta
	var hit_solid_obstacle := false
	var last_wall_n := Vector3.ZERO
	for _slide_i in range(2):
		if rem.length_squared() < 1e-7:
			break
		var col := move_and_collide(rem, false, 0.02)
		if col == null:
			break
		var cn := col.get_normal()
		if cn.y > 0.45:
			var flat_rem := rem - col.get_travel()
			flat_rem.y = 0.0
			global_position.y += maxf(0.0, col.get_travel().y)
			rem = flat_rem
			continue
		hit_solid_obstacle = true
		var hit_obj := col.get_collider()
		var wn := Vector3(cn.x, 0.0, cn.z)
		wn = wn.normalized() if wn.length_squared() > 0.001 else -move_dir
		last_wall_n = wn
		var is_block := hit_obj != null and (hit_obj as Node).is_in_group("destructible_blocks")
		if _obstacle_hit_cd <= 0.0:
			_obstacle_hit_cd = 0.42
			obstacle_hit_count += 1
			last_obstacle_name = str(hit_obj.name) if hit_obj != null else "Wall"
			if is_block and hit_obj.has_method("trigger_ai_wobble"):
				hit_obj.trigger_ai_wobble(global_position)
			var into_spd := maxf(0.0, -target_vel.dot(wn))
			_slow_timer = maxf(_slow_timer, 1.05 if is_block else 0.55)
			if is_block and into_spd > 4.0:
				_knockback_vel += wn * clampf(into_spd * 0.35 + 2.5, 2.5, 8.5)
				if absf(move_dir.dot(wn)) < 0.85 and into_spd > 9.0:
					_spin_timer = maxf(_spin_timer, 0.45)
			_squash = Vector3(1.22, 0.78, 0.86)
			_avoid_side = 1.0 if wn.dot(right_v) >= 0.0 else -1.0
		var leftover := col.get_remainder()
		leftover.y = 0.0
		var slide_vec := leftover - wn * leftover.dot(wn)
		rem = slide_vec * (0.45 if is_block else 0.85)

	var actual_disp := Vector3(global_position.x, 0.0, global_position.z) - prev_xz
	current_velocity_xz = actual_disp / maxf(delta, 0.0001)

	# Velocity-progress anti-stuck detector (catches ANY stall: walls, obstacles, curbs, corners!)
	var track_prog := actual_disp.dot(seg_dir_n) / maxf(delta, 0.0001)
	if _unstick_rev_timer <= 0.0:
		if track_prog < 2.8 and _spin_timer <= 0.0:
			_stuck_timer += delta * (1.35 if hit_solid_obstacle else 1.0)
		elif track_prog > 6.5 and not hit_solid_obstacle:
			_stuck_timer = maxf(0.0, _stuck_timer - delta * 1.4)

	if _stuck_timer >= 0.75 and _avoid_timer <= 0.0 and _unstick_rev_timer <= 0.0:
		_avoid_timer = 0.85
		_unstick_rev_timer = 0.48
		_unstick_dir = (last_wall_n + right_v * (_avoid_side * 0.8)).normalized() if last_wall_n.length_squared() > 0.1 else (-cur_fwd + right_v * 0.6).normalized()
	if _stuck_timer >= 1.85:
		# Failsafe anti-stuck recovery: clean placement onto open road centerline ahead of obstacle
		stuck_recovery_count += 1
		current_wp_idx = (current_wp_idx + 1) % n_wps
		var rec_pt := waypoints[current_wp_idx]
		var rec_next := waypoints[(current_wp_idx + 1) % n_wps]
		var rec_fwd := Vector3(rec_next.x - rec_pt.x, 0.0, rec_next.z - rec_pt.z)
		rec_fwd = rec_fwd.normalized() if rec_fwd.length_squared() > 0.01 else seg_dir_n
		var rec_surf := _sample_road_surface(rec_pt, rec_pt.y)
		global_position = Vector3(rec_pt.x, float(rec_surf["y"]) + 0.35, rec_pt.z)
		_smoothed_move_dir = rec_fwd
		_knockback_vel = Vector3.ZERO
		_spin_timer = 0.0
		_slow_timer = 0.0
		_shove_coast_timer = 0.0
		_stuck_timer = 0.0
		_avoid_timer = 0.0
		_unstick_rev_timer = 0.0
		_whisker_lane = 0.0
		_bounce_vel_y = 1.6
		_squash = Vector3(0.86, 1.24, 0.90)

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
	var look_dir := seg_dir_n if _unstick_rev_timer > 0.0 else Vector3(move_dir.x, 0.0, move_dir.z)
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
