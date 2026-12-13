extends Camera3D

@export var target_path: NodePath
@export var follow_distance: float = 6.8
@export var follow_height: float = 3.35
@export var look_ahead: float = 6.2
@export var position_smooth: float = 10.5
@export var rotation_smooth: float = 8.5
@export var base_fov: float = 65.0
@export var boost_fov: float = 78.0

const RAY_SIDE_OFFSETS := [0.0, -0.55, 0.55]

var _target: Node3D
var _smoothed_forward: Vector3 = Vector3.FORWARD
var _boost_kick: float = 0.0
var looking_back: bool = false
var _was_looking_back: bool = false
var _ray_query: PhysicsRayQueryParameters3D = null
var _exclude_rids: Array[RID] = []
var _ai_nodes: Array = []
var _ai_refresh_cd: float = 0.0
var _victory_mode: bool = false
var _victory_target: Node3D = null
var _victory_time: float = 0.0
var _victory_fwd: Vector3 = Vector3.FORWARD


func start_victory_orbit(winner: Node3D) -> void:
	_victory_mode = true
	_victory_target = winner
	_victory_time = 0.0
	looking_back = false
	if winner and is_instance_valid(winner):
		var fwd := -winner.global_transform.basis.z
		fwd.y = 0.0
		_victory_fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
		_smoothed_forward = _victory_fwd


func stop_victory_orbit() -> void:
	_victory_mode = false
	_victory_target = null
	_victory_time = 0.0


static func _exp_alpha(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


func trigger_boost_kick(strength: float = 1.0) -> void:
	_boost_kick = maxf(_boost_kick, clampf(strength, 0.4, 1.35))


func _ready() -> void:
	if target_path != NodePath():
		_target = get_node_or_null(target_path)
	if _target:
		_smoothed_forward = (-_target.global_transform.basis.z)
		_smoothed_forward.y = 0.0
		if _smoothed_forward.length_squared() < 0.001:
			_smoothed_forward = Vector3.FORWARD
		_smoothed_forward = _smoothed_forward.normalized()
		snap_to_target()


func snap_to_target() -> void:
	if _target == null:
		return
	var fwd := -_target.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		_smoothed_forward = fwd.normalized()
	global_position = _target.global_position - _smoothed_forward * follow_distance + Vector3.UP * follow_height
	look_at(_target.global_position + _smoothed_forward * look_ahead + Vector3.UP * 0.95, Vector3.UP)


func _refresh_cached_cars() -> void:
	_ai_nodes = get_tree().get_nodes_in_group("ai_car")
	_exclude_rids.clear()
	if _target is CollisionObject3D:
		_exclude_rids.append((_target as CollisionObject3D).get_rid())
	for ai_node in _ai_nodes:
		if ai_node is CollisionObject3D and is_instance_valid(ai_node):
			_exclude_rids.append((ai_node as CollisionObject3D).get_rid())
	if _ray_query != null:
		_ray_query.exclude = _exclude_rids


func _physics_process(delta: float) -> void:
	if _victory_mode:
		var real_dt := clampf(delta / maxf(Engine.time_scale, 0.05), 0.001, 0.05)
		_update_victory_camera(real_dt)
		return

	if _target == null:
		return

	_boost_kick = maxf(0.0, _boost_kick - delta * 2.4)
	_ai_refresh_cd -= delta
	if _ai_refresh_cd <= 0.0 or _ai_nodes.is_empty():
		_ai_refresh_cd = 1.0
		_refresh_cached_cars()

	var car_fwd := -_target.global_transform.basis.z
	var flat_fwd := Vector3(car_fwd.x, 0.0, car_fwd.z)
	if flat_fwd.length_squared() > 0.01:
		flat_fwd = flat_fwd.normalized()
		_smoothed_forward = _smoothed_forward.slerp(flat_fwd, _exp_alpha(rotation_smooth, delta)).normalized()

	var view_dir := -_smoothed_forward if looking_back else _smoothed_forward
	var pivot := _target.global_position + Vector3.UP * 1.25
	var eff_dist := follow_distance + _boost_kick * 1.05
	var desired_pos := _target.global_position - view_dir * eff_dist + Vector3.UP * follow_height

	# Occlusion prevention: pull camera inside barriers/walls/cliffs so nothing blocks the player car or road
	var space := get_world_3d().direct_space_state
	if space:
		if _ray_query == null:
			_ray_query = PhysicsRayQueryParameters3D.new()
			_ray_query.collision_mask = 3
			_ray_query.collide_with_areas = false
			_ray_query.collide_with_bodies = true
			_ray_query.exclude = _exclude_rids
		_ray_query.from = pivot
		var cam_right := _smoothed_forward.cross(Vector3.UP).normalized()
		var best_t := 1.0
		for side_off: float in RAY_SIDE_OFFSETS:
			var test_to: Vector3 = desired_pos + cam_right * side_off
			_ray_query.to = test_to
			var hit := space.intersect_ray(_ray_query)
			if not hit.is_empty():
				var hit_pos: Vector3 = hit["position"]
				var full_dist := pivot.distance_to(test_to)
				var hit_dist := pivot.distance_to(hit_pos)
				if full_dist > 0.01:
					var t := clampf((hit_dist - 0.55) / full_dist, 0.36, 1.0)
					best_t = minf(best_t, t)
		if best_t < 0.999:
			desired_pos = pivot.lerp(desired_pos, best_t)
			# Lift slightly when pulled closer so the road ahead stays clearly visible
			desired_pos.y = maxf(desired_pos.y, _target.global_position.y + 2.45)

	# Opponent car separation & sightline clearance: prevent rivals from filling/blocking the view or clipping the camera
	desired_pos = _apply_opponent_clearance(desired_pos, pivot, _ai_nodes)

	desired_pos.y = maxf(desired_pos.y, _target.global_position.y + 2.15)
	var toggled_flip := (looking_back != _was_looking_back)
	_was_looking_back = looking_back
	var pos_alpha := 1.0 if toggled_flip else _exp_alpha(position_smooth, delta)
	var next_pos := global_position.lerp(desired_pos, pos_alpha)

	# Hard post-lerp minimum separation so fast-moving rivals can never clip into the camera lens
	next_pos = _enforce_hard_opponent_bubble(next_pos, _ai_nodes)
	next_pos.y = maxf(next_pos.y, _target.global_position.y + 2.05)
	global_position = next_pos

	var look_pt := _target.global_position + view_dir * look_ahead + Vector3.UP * 0.95
	var desired_basis := global_transform.looking_at(look_pt, Vector3.UP).basis
	var rot_alpha := 1.0 if toggled_flip else _exp_alpha(11.0, delta)
	global_transform.basis = global_transform.basis.slerp(desired_basis, rot_alpha).orthonormalized()

	var target_fov := base_fov + _boost_kick * 5.8
	if _target.get("boost_timer") != null and float(_target.get("boost_timer")) > 0.0:
		target_fov = boost_fov + _boost_kick * 4.5
	elif _target.get("current_speed") != null:
		var spd := float(_target.get("current_speed"))
		target_fov = lerpf(base_fov, base_fov + 5.5, clampf(spd / 32.0, 0.0, 1.0)) + _boost_kick * 5.0
	fov = lerpf(fov, target_fov, _exp_alpha(7.5, delta))


func _apply_opponent_clearance(cam_pos: Vector3, player_pivot: Vector3, ai_nodes: Array) -> Vector3:
	var result := cam_pos
	var sight_vec := player_pivot - result
	var sight_len := sight_vec.length()
	var sight_dir := sight_vec / sight_len if sight_len > 0.01 else _smoothed_forward

	for ai_node in ai_nodes:
		if not (ai_node is Node3D) or not is_instance_valid(ai_node):
			continue
		var ai_center := (ai_node as Node3D).global_position + Vector3.UP * 0.85

		# 1. Direct proximity bubble around the camera (keep >= 3.9m horizontal clearance or rise cleanly above)
		var diff := result - ai_center
		var horiz_dist := Vector2(diff.x, diff.z).length()
		if horiz_dist < 3.9 and absf(diff.y) < 3.0:
			var closeness := clampf(1.0 - horiz_dist / 3.9, 0.0, 1.0)
			result.y = maxf(result.y, ai_center.y + 2.75 + closeness * 1.15)
			var push_xz := Vector3(diff.x, 0.0, diff.z)
			if push_xz.length_squared() < 0.01:
				push_xz = -_smoothed_forward
			else:
				push_xz = push_xz.normalized()
			result += push_xz * (3.9 - horiz_dist) * 0.65

		# 2. Sightline obstruction check: if an opponent sits between camera and player, rise to frame cleanly over it
		if sight_len > 1.0:
			var to_ai := ai_center - result
			var proj := to_ai.dot(sight_dir)
			if proj > 0.25 and proj < sight_len - 0.6:
				var closest_pt := result + sight_dir * proj
				var lat_dist := Vector2(ai_center.x - closest_pt.x, ai_center.z - closest_pt.z).length()
				var vert_gap := closest_pt.y - ai_center.y
				if lat_dist < 2.25 and vert_gap < 1.65:
					var block_factor := clampf(1.0 - lat_dist / 2.25, 0.0, 1.0)
					result.y = maxf(result.y, ai_center.y + 2.65 + block_factor * 1.25)
	return result


func _enforce_hard_opponent_bubble(cam_pos: Vector3, ai_nodes: Array) -> Vector3:
	var result := cam_pos
	for ai_node in ai_nodes:
		if not (ai_node is Node3D) or not is_instance_valid(ai_node):
			continue
		var ai_center := (ai_node as Node3D).global_position + Vector3.UP * 0.85
		var diff := result - ai_center
		var horiz_dist := Vector2(diff.x, diff.z).length()
		if horiz_dist < 3.15 and absf(diff.y) < 2.45:
			result.y = maxf(result.y, ai_center.y + 2.65)
			var push_xz := Vector3(diff.x, 0.0, diff.z)
			if push_xz.length_squared() < 0.01:
				push_xz = -_smoothed_forward
			else:
				push_xz = push_xz.normalized()
			result.x = ai_center.x + push_xz.x * maxf(horiz_dist, 3.15)
			result.z = ai_center.z + push_xz.z * maxf(horiz_dist, 3.15)
	return result


func _update_victory_camera(real_dt: float) -> void:
	var focus := _victory_target if (_victory_target and is_instance_valid(_victory_target)) else _target
	if focus == null or not is_instance_valid(focus):
		return
	_victory_time += real_dt
	var f_fwd := -focus.global_transform.basis.z
	f_fwd.y = 0.0
	if f_fwd.length_squared() > 0.001:
		_victory_fwd = _victory_fwd.slerp(f_fwd.normalized(), _exp_alpha(4.5, real_dt)).normalized()

	var t_norm := clampf(_victory_time / 3.2, 0.0, 1.0)
	var orbit_ang := lerpf(0.62, -0.72, t_norm)
	var orbit_dir := _victory_fwd.rotated(Vector3.UP, orbit_ang)
	var pivot := focus.global_position + Vector3.UP * 1.05
	var desired_pos := focus.global_position + orbit_dir * 5.65 + Vector3.UP * (2.40 + sin(_victory_time * 1.6) * 0.14)

	var space := get_world_3d().direct_space_state
	if space:
		if _ai_nodes.is_empty():
			_refresh_cached_cars()
		if _ray_query == null:
			_ray_query = PhysicsRayQueryParameters3D.new()
			_ray_query.collision_mask = 3
			_ray_query.collide_with_areas = false
			_ray_query.collide_with_bodies = true
			_ray_query.exclude = _exclude_rids
		_ray_query.from = pivot
		_ray_query.to = desired_pos
		var hit := space.intersect_ray(_ray_query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var full_d := pivot.distance_to(desired_pos)
			var hit_d := pivot.distance_to(hit_pos)
			if full_d > 0.05:
				desired_pos = pivot.lerp(desired_pos, clampf((hit_d - 0.50) / full_d, 0.42, 1.0))

	desired_pos.y = maxf(desired_pos.y, focus.global_position.y + 1.45)
	global_position = global_position.lerp(desired_pos, _exp_alpha(7.5, real_dt))
	var look_pt := focus.global_position + Vector3.UP * 1.05
	var desired_basis := global_transform.looking_at(look_pt, Vector3.UP).basis
	global_transform.basis = global_transform.basis.slerp(desired_basis, _exp_alpha(9.0, real_dt)).orthonormalized()
	fov = lerpf(fov, 56.0, _exp_alpha(6.0, real_dt))
