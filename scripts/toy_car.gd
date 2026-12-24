extends RigidBody3D

signal drift_state_changed(is_drifting: bool, charge_ratio: float, tier: int)
signal hyper_state_changed(charge_ratio: float, is_hyper: bool)
signal boost_triggered(boost_type: String)
signal landing_boost_triggered()
signal fell_off_track()
signal ability_used(ability_name: String)

@export_group("Arcade Driving")
@export var max_speed: float = 25.0
@export var boost_extra_speed: float = 11.5
@export var accel_force: float = 35.0
@export var brake_force: float = 34.0
@export var reverse_max_speed: float = 11.0
@export var turn_speed: float = 1.88
@export var drift_turn_bonus: float = 1.28
@export var lateral_grip: float = 13.5
@export var drift_lateral_grip: float = 5.5

@export_group("Steering Tuning")
@export var steer_turn_in_rate: float = 4.4
@export var steer_return_rate: float = 14.0
@export var steer_counter_rate: float = 15.0
@export var steer_curve_power: float = 1.75
@export var high_speed_steer_taper: float = 0.68

@export_group("Suspension")
@export var rest_length: float = 0.68
@export var spring_stiffness: float = 68.0
@export var spring_damping: float = 8.5
@export var max_spring_force: float = 85.0
@export var wheel_radius: float = 0.40

@export_group("Drift & Air Control")
@export var drift_tier1_time: float = 0.55
@export var drift_tier2_time: float = 1.35
@export var min_air_time_for_boost: float = 0.42
@export var fall_respawn_y: float = -3.5

@onready var body_pivot: Node3D = $BodyPivot
@onready var car_body_mesh: Node3D = $BodyPivot/CarBodyMesh
@onready var wheel_nodes: Array[Node3D] = [
	$Wheels/WheelFL,
	$Wheels/WheelFR,
	$Wheels/WheelRL,
	$Wheels/WheelRR,
]
@onready var ray_nodes: Array[RayCast3D] = [
	$SuspensionRays/RayFL,
	$SuspensionRays/RayFR,
	$SuspensionRays/RayRL,
	$SuspensionRays/RayRR,
]
@onready var spark_particles: GPUParticles3D = $BodyPivot/DriftSparks
@onready var boost_particles: GPUParticles3D = $BodyPivot/BoostFlames

var spark_material: StandardMaterial3D = null
var _drift_sparks_cpu: CPUParticles3D = null
var _spark_cpu_mat: StandardMaterial3D = null
var _shield_mesh: MeshInstance3D = null
var _drift_smoke: CPUParticles3D = null
var _smoke_mat: StandardMaterial3D = null
var _flame_cones: Array[MeshInstance3D] = []
var _flame_mat: StandardMaterial3D = null
var _vfx_t: float = 0.0

var controls_enabled: bool = false
var is_grounded: bool = false
var grounded_wheels: int = 0
var current_speed: float = 0.0
var forward_speed: float = 0.0
var surface_normal: Vector3 = Vector3.UP

# Drift state
var is_drifting: bool = false
var drift_dir: float = 0.0
var drift_charge: float = 0.0
var drift_tier: int = 0

# Hyper Toy Overcharge (fills on drift & clean landing, auto-triggers 5s Hyper state)
var hyper_charge: float = 0.0 # 0..100
var hyper_timer: float = 0.0
var is_hyper: bool = false

# Combat & Power-Up state
var has_shield: bool = false
var spinout_timer: float = 0.0
var emp_slow_timer: float = 0.0
var ability_cooldown: float = 0.0
var _armor_resistance: float = 1.0

# Boost & Slow Zone state
var boost_timer: float = 0.0
var boost_strength: float = 0.0
var slow_zone_count: int = 0

# Air & Landing state
var air_time: float = 0.0
var was_grounded: bool = true

# Squash and stretch oscillator
var _squash_scale: Vector3 = Vector3.ONE
var _squash_vel: Vector3 = Vector3.ZERO
var _wheel_spin: float = 0.0
var _visual_steer: float = 0.0
var _smoothed_steer: float = 0.0

# Touch input overrides
var touch_steer: float = 0.0
var touch_drift: bool = false
var touch_brake: bool = false

var _wheel_base_offsets: Array[Vector3] = []
var _wall_slide_timer: float = 0.0
var _wall_normal_last: Vector3 = Vector3.ZERO
var _road_pts: Array[Vector3] = []
var _shortcut_paths: Array = []
var _last_road_idx: int = 0
var _hyper_emit_cd: float = 0.0
var _ai_peers: Array = []
var _peer_refresh_cd: float = 0.0
var _car_bump_cds: Dictionary = {}
var celebrating: bool = false
var _celebrate_t: float = 0.0


func trigger_victory_celebration() -> void:
	celebrating = true
	_celebrate_t = 0.0
	controls_enabled = false
	spinout_timer = 0.0
	is_drifting = false
	trigger_squash(Vector3(0.84, 1.24, 0.88))


func set_road_centerline(pts: Array[Vector3]) -> void:
	_road_pts = pts.duplicate()
	_last_road_idx = 0


func set_shortcut_paths(paths: Array) -> void:
	_shortcut_paths = paths.duplicate()


func _get_nearest_track_fwd(pos: Vector3) -> Vector3:
	var n := _road_pts.size()
	if n < 2:
		return Vector3.ZERO
	var best_idx := _last_road_idx % n
	var bp := _road_pts[best_idx]
	var bdx := pos.x - bp.x
	var bdz := pos.z - bp.z
	var best_d2 := bdx * bdx + bdz * bdz
	# Local window search first (O(16) instead of full track scan)
	for off in range(-8, 9):
		var idx := (best_idx + off + n) % n
		var p := _road_pts[idx]
		var dx := pos.x - p.x
		var dz := pos.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_idx = idx
	if best_d2 > 225.0:
		for i in range(n):
			var p := _road_pts[i]
			var dx := pos.x - p.x
			var dz := pos.z - p.z
			var d2 := dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
	_last_road_idx = best_idx
	if not _shortcut_paths.is_empty():
		var best_sc_d2 := best_d2
		var best_sc_fwd := Vector3.ZERO
		for sc_path in _shortcut_paths:
			if not (sc_path is Array):
				continue
			var pts_arr: Array = sc_path
			for si in range(pts_arr.size() - 1):
				var sp: Vector3 = pts_arr[si]
				var dx := pos.x - sp.x
				var dz := pos.z - sp.z
				var d2 := dx * dx + dz * dz
				if d2 < best_sc_d2:
					best_sc_d2 = d2
					var np: Vector3 = pts_arr[si + 1]
					var svec := Vector3(np.x - sp.x, 0.0, np.z - sp.z)
					if svec.length_squared() > 0.001:
						best_sc_fwd = svec.normalized()
		if best_sc_fwd.length_squared() > 0.5 and best_sc_d2 < 36.0:
			return best_sc_fwd
	var p0 := _road_pts[best_idx]
	var p1 := _road_pts[(best_idx + 1) % n]
	var seg := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	if seg.length_squared() < 0.001:
		return Vector3.ZERO
	return seg.normalized()


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 8
	collision_layer = 1
	collision_mask = 3
	body_entered.connect(_on_body_entered)

	for w in wheel_nodes:
		_wheel_base_offsets.append(w.position)

	for r in ray_nodes:
		r.add_exception(self)
		r.collision_mask = 1
		r.target_position = Vector3(0.0, -(rest_length + wheel_radius + 0.15), 0.0)
		r.enabled = true

	if OS.has_feature("web"):
		# Replace scene GPUParticles3D with CPUParticles3D on WebGL2 to eliminate transform-feedback shader stalls
		if spark_particles:
			spark_particles.queue_free()
			spark_particles = null
		if boost_particles:
			boost_particles.queue_free()
			boost_particles = null
		_drift_sparks_cpu = CPUParticles3D.new()
		_drift_sparks_cpu.name = "DriftSparksCPU"
		_drift_sparks_cpu.position = Vector3(0.0, 0.18, 1.15)
		_drift_sparks_cpu.amount = 16
		_drift_sparks_cpu.lifetime = 0.32
		_drift_sparks_cpu.emitting = false
		_drift_sparks_cpu.direction = Vector3(0, 0.45, 1)
		_drift_sparks_cpu.spread = 38.0
		_drift_sparks_cpu.initial_velocity_min = 4.0
		_drift_sparks_cpu.initial_velocity_max = 9.0
		_drift_sparks_cpu.gravity = Vector3(0, -12, 0)
		_drift_sparks_cpu.scale_amount_min = 0.14
		_drift_sparks_cpu.scale_amount_max = 0.28
		_drift_sparks_cpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spark_cpu_mat = StandardMaterial3D.new()
		_spark_cpu_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_cpu_mat.albedo_color = Color(0.3, 0.9, 1.0)
		_spark_cpu_mat.emission_enabled = true
		_spark_cpu_mat.emission = Color(0.3, 0.9, 1.0)
		_spark_cpu_mat.emission_energy_multiplier = 2.5
		var spk_mesh := SphereMesh.new()
		spk_mesh.radius = 0.11
		spk_mesh.height = 0.22
		spk_mesh.radial_segments = 6
		spk_mesh.rings = 4
		spk_mesh.material = _spark_cpu_mat
		_drift_sparks_cpu.mesh = spk_mesh
		body_pivot.add_child(_drift_sparks_cpu)
	elif spark_particles and spark_particles.draw_pass_1:
		spark_material = StandardMaterial3D.new()
		spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spark_material.albedo_color = Color(0.3, 0.9, 1.0)
		spark_material.emission_enabled = true
		spark_material.emission = Color(0.3, 0.9, 1.0)
		spark_material.emission_energy_multiplier = 2.5
		spark_particles.material_override = spark_material

	# Create translucent Bubble Shield mesh
	_shield_mesh = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.85
	sp.height = 3.7
	sp.radial_segments = 20
	sp.rings = 12
	_shield_mesh.mesh = sp
	_shield_mesh.position = Vector3(0.0, 0.65, 0.0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.24, 0.92, 1.0, 0.30)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.emission_enabled = true
	sm.emission = Color(0.20, 0.88, 1.0)
	sm.emission_energy_multiplier = 0.85
	sm.roughness = 0.08
	_shield_mesh.material_override = sm
	_shield_mesh.visible = false
	body_pivot.add_child(_shield_mesh)

	# Lightweight 3D round tire-smoke emitter for power-slide/drift feedback
	_drift_smoke = CPUParticles3D.new()
	_drift_smoke.name = "DriftSmoke"
	_drift_smoke.position = Vector3(0.0, 0.20, 0.92)
	_drift_smoke.amount = 22
	_drift_smoke.lifetime = 0.55
	_drift_smoke.emitting = false
	_drift_smoke.local_coords = false
	_drift_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drift_smoke.emission_box_extents = Vector3(0.68, 0.08, 0.14)
	_drift_smoke.direction = Vector3(0.0, 0.45, 1.0)
	_drift_smoke.spread = 34.0
	_drift_smoke.initial_velocity_min = 1.4
	_drift_smoke.initial_velocity_max = 3.2
	_drift_smoke.gravity = Vector3(0.0, 1.2, 0.0)
	_drift_smoke.scale_amount_min = 0.45
	_drift_smoke.scale_amount_max = 1.25
	_drift_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var smk_grad := Gradient.new()
	smk_grad.set_color(0, Color(0.95, 0.97, 1.0, 0.62))
	smk_grad.set_color(1, Color(0.85, 0.90, 0.98, 0.0))
	_drift_smoke.color_ramp = smk_grad

	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_smoke_mat.vertex_color_use_as_albedo = true
	_smoke_mat.albedo_color = Color(0.92, 0.95, 1.0, 0.55)
	var smk_mesh := SphereMesh.new()
	smk_mesh.radius = 0.24
	smk_mesh.height = 0.48
	smk_mesh.radial_segments = 8
	smk_mesh.rings = 4
	smk_mesh.material = _smoke_mat
	_drift_smoke.mesh = smk_mesh
	body_pivot.add_child(_drift_smoke)

	# Twin 3D exhaust flame cones for snappy boost release feedback
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.albedo_color = Color(1.0, 0.72, 0.16, 0.88)
	_flame_mat.emission_enabled = true
	_flame_mat.emission = Color(1.0, 0.54, 0.10)
	_flame_mat.emission_energy_multiplier = 2.4
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.17
	cone.height = 1.15
	cone.radial_segments = 8
	cone.rings = 1
	for fx in [-0.36, 0.36]:
		var fmi := MeshInstance3D.new()
		fmi.mesh = cone
		fmi.position = Vector3(fx, 0.34, 1.48)
		fmi.rotation.x = PI * 0.5
		fmi.material_override = _flame_mat
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmi.visible = false
		body_pivot.add_child(fmi)
		_flame_cones.append(fmi)

	apply_player_loadout()


func apply_player_loadout() -> void:
	var cid := GameState.selected_car_id
	var cdata := GameState.get_car_data(cid)
	var stats := GameState.get_effective_car_stats(cid)

	# Map 50..115 catalog stats onto tuned, lively-yet-controllable arcade vehicle parameters
	max_speed = 21.2 + (float(stats["top_speed"]) - 60.0) * 0.13
	accel_force = 30.5 + (float(stats["accel"]) - 60.0) * 0.21
	turn_speed = 1.78 + (float(stats["handling"]) - 60.0) * 0.0085
	spring_damping = 7.5 + (float(stats["stability"]) - 60.0) * 0.06
	mass = 0.88 + (float(stats["weight"]) - 50.0) * 0.005
	_armor_resistance = clampf(1.0 - (float(stats["weight"]) - 50.0) * 0.006, 0.62, 1.0)

	# Hero lighting rig for whichever car the player drives (headlight
	# spots, tail glow, key/rim/fill) — attached by CarVisuals, which
	# also gives rivals the lean version. This replaces the old
	# Flash-Buggy-only BuggyLights block.
	CarVisuals.apply_car_appearance(
		car_body_mesh,
		wheel_nodes,
		cdata,
		GameState.equipped_paint,
		GameState.equipped_topper,
		GameState.equipped_trail,
		true
	)

func set_touch_steer(val: float) -> void:
	touch_steer = clampf(val, -1.0, 1.0)


func set_touch_drift(pressed: bool) -> void:
	touch_drift = pressed


func set_touch_brake(pressed: bool) -> void:
	touch_brake = pressed


func trigger_squash(target_scale: Vector3) -> void:
	_squash_scale = target_scale
	_squash_vel = Vector3.ZERO


func activate_bubble_shield() -> void:
	has_shield = true
	if _shield_mesh:
		_shield_mesh.visible = true
	trigger_squash(Vector3(1.14, 1.14, 1.14))
	AudioManager.play_sfx("shield", 1.0, -3.0)


func apply_boost_pad(extra_speed: float = 12.0, duration: float = 1.15) -> void:
	boost_timer = maxf(boost_timer, duration)
	boost_strength = maxf(boost_strength, minf(extra_speed, 12.5))
	var fwd := -global_transform.basis.z
	linear_velocity += fwd * 7.0
	trigger_squash(Vector3(0.86, 0.90, 1.24))
	AudioManager.play_sfx("boost", randf_range(0.96, 1.06), -3.0)
	boost_triggered.emit("pad")


func apply_windup_nitro() -> void:
	boost_timer = maxf(boost_timer, 1.75)
	boost_strength = maxf(boost_strength, 14.5)
	var fwd := -global_transform.basis.z
	linear_velocity += fwd * 9.5
	trigger_squash(Vector3(0.82, 0.88, 1.30))
	AudioManager.play_sfx("boost", 1.14, -2.0)
	boost_triggered.emit("nitro")


func apply_buddy_slipstream() -> void:
	boost_timer = maxf(boost_timer, 0.95)
	boost_strength = maxf(boost_strength, 9.0)
	linear_velocity += (-global_transform.basis.z) * 5.0
	trigger_squash(Vector3(0.90, 0.94, 1.18))
	AudioManager.play_sfx("land_boost", 1.15, -5.0)
	boost_triggered.emit("slipstream")


func apply_combat_hit(kind: String, hit_pos: Vector3, attacker_team: int = -1) -> void:
	# Player is always Team 0; Co-Op teammates never stun each other!
	if attacker_team == 0:
		return
	if is_hyper:
		return
	if has_shield:
		has_shield = false
		if _shield_mesh:
			_shield_mesh.visible = false
		AudioManager.play_sfx("shield", 0.72, -2.0)
		trigger_squash(Vector3(1.18, 0.86, 1.12))
		return

	match kind:
		"toy_rocket", "homing_dart":
			spinout_timer = 1.05 * _armor_resistance
			linear_velocity *= 0.45
			linear_velocity.y += 6.0 * _armor_resistance
			trigger_squash(Vector3(1.30, 0.72, 0.82))
			AudioManager.play_sfx("block_smash", 0.82, -2.0)
		"slime_slick":
			spinout_timer = 0.95 * _armor_resistance
			linear_velocity *= 0.62
			trigger_squash(Vector3(1.18, 0.84, 1.12))
			AudioManager.play_sfx("splash", 0.95, -3.0)
		"spring_mine":
			linear_velocity.y = 14.5 * _armor_resistance
			trigger_squash(Vector3(0.82, 1.32, 0.90))
			AudioManager.play_sfx("jump", 1.15, -2.5)
		"emp_shockwave":
			emp_slow_timer = 2.2 * _armor_resistance
			trigger_squash(Vector3(1.16, 0.84, 1.08))
		"lava_boulder", "ice_cube", "sumo_bump":
			var push := (global_position - hit_pos).normalized()
			push.y = 0.35
			apply_central_impulse(push.normalized() * 16.0 * _armor_resistance)
			trigger_squash(Vector3(1.24, 0.76, 0.88))
			AudioManager.play_sfx("collision_thud", randf_range(0.88, 1.08), -2.5)


func trigger_active_ability() -> bool:
	if not controls_enabled or ability_cooldown > 0.0:
		return false
	var active_id := GameState.get_active_equipped_ability()
	if active_id == "":
		return false
	var lv := GameState.get_ability_level(active_id)

	match active_id:
		"super_hop":
			if not is_grounded:
				return false
			var jump_v := 13.5 + float(lv - 1) * 1.8
			linear_velocity.y = jump_v
			ability_cooldown = maxf(2.4, 4.8 - float(lv - 1) * 0.8)
			trigger_squash(Vector3(0.84, 1.28, 0.90))
			AudioManager.play_sfx("jump", 1.1, -3.0)
			ability_used.emit("SUPER HOP!")
			return true
		"quick_repair":
			spinout_timer = 0.0
			emp_slow_timer = 0.0
			boost_timer = maxf(boost_timer, 0.75 + float(lv - 1) * 0.25)
			boost_strength = maxf(boost_strength, 11.0)
			linear_velocity += (-global_transform.basis.z) * 6.0
			ability_cooldown = maxf(3.0, 5.8 - float(lv - 1) * 0.9)
			trigger_squash(Vector3(0.90, 1.12, 1.18))
			AudioManager.play_sfx("shield", 1.15, -3.0)
			ability_used.emit("QUICK REPAIR!")
			return true
	return false


func add_hyper_charge(amount: float) -> void:
	if is_hyper or not controls_enabled:
		return
	var mult := 1.0
	if GameState.has_equipped_ability("double_drift"):
		var lv := GameState.get_ability_level("double_drift")
		mult = 1.6 + float(lv - 1) * 0.2
	hyper_charge = minf(100.0, hyper_charge + amount * mult)
	if hyper_charge >= 100.0:
		is_hyper = true
		hyper_timer = 5.0
		spinout_timer = 0.0
		emp_slow_timer = 0.0
		trigger_squash(Vector3(0.84, 0.88, 1.28))
		AudioManager.play_sfx("hyper", 1.0, -2.0)
		boost_triggered.emit("hyper")
	hyper_state_changed.emit(hyper_charge / 100.0, is_hyper)


func set_in_slow_zone(entering: bool) -> void:
	if entering:
		slow_zone_count += 1
		if slow_zone_count == 1 and not is_hyper:
			AudioManager.play_sfx("splash", randf_range(0.92, 1.08), -4.0)
			trigger_squash(Vector3(1.14, 0.86, 1.08))
	else:
		slow_zone_count = maxi(0, slow_zone_count - 1)


func respawn_at(pos: Vector3, target_basis: Basis) -> void:
	global_transform = Transform3D(target_basis.orthonormalized(), pos + Vector3.UP * 1.4)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	is_drifting = false
	drift_charge = 0.0
	drift_tier = 0
	boost_timer = 0.0
	spinout_timer = 0.0
	emp_slow_timer = 0.0
	air_time = 0.0
	slow_zone_count = 0
	_smoothed_steer = 0.0
	trigger_squash(Vector3(1.18, 0.80, 1.12))
	drift_state_changed.emit(false, 0.0, 0)


func _on_body_entered(body: Node) -> void:
	if body is Node3D and body.has_method("apply_ram_impulse"):
		var to_other: Vector3 = (body as Node3D).global_position - global_position
		to_other.y = 0.0
		if to_other.length_squared() > 0.001:
			var push_dir: Vector3 = to_other.normalized()
			var rel_fwd: float = linear_velocity.dot(push_dir)
			if rel_fwd > 1.5:
				# Rear/ramming car transfers momentum to the front car, knocking it forward & aside
				body.apply_ram_impulse(linear_velocity, global_position)
				# Preserve rammer's forward momentum (never bounce backward off the front car!)
				var car_fwd := -global_transform.basis.z
				car_fwd.y = 0.0
				if car_fwd.length_squared() > 0.001:
					car_fwd = car_fwd.normalized()
				var fwd_spd := maxf(linear_velocity.dot(car_fwd), 10.0)
				linear_velocity = Vector3(car_fwd.x * fwd_spd * 0.90, linear_velocity.y, car_fwd.z * fwd_spd * 0.90)
				AudioManager.play_sfx("collision_thud", randf_range(0.92, 1.08), -3.5)
	if body.is_in_group("destructible_blocks"):
		trigger_squash(Vector3(1.14, 0.88, 0.88))
	elif linear_velocity.length() > 10.0:
		trigger_squash(Vector3(1.16, 0.86, 0.86))
	# Damp collision-induced yaw kick so recovery after bumps feels forgiving
	var local_ang := global_transform.basis.inverse() * angular_velocity
	local_ang.y *= 0.35
	angular_velocity = global_transform.basis * local_ang


func _physics_process(delta: float) -> void:
	if global_position.y < fall_respawn_y:
		fell_off_track.emit()
		return

	if celebrating:
		_celebrate_t += delta
		var damp := 1.0 - minf(1.0, delta * 2.8)
		linear_velocity.x *= damp
		linear_velocity.z *= damp

	if ability_cooldown > 0.0:
		ability_cooldown = maxf(0.0, ability_cooldown - delta)
	if spinout_timer > 0.0:
		spinout_timer = maxf(0.0, spinout_timer - delta)
	if emp_slow_timer > 0.0:
		emp_slow_timer = maxf(0.0, emp_slow_timer - delta)
	if _wall_slide_timer > 0.0:
		_wall_slide_timer = maxf(0.0, _wall_slide_timer - delta)

	# Hyper Toy Overcharge decay
	if is_hyper:
		hyper_timer -= delta
		hyper_charge = clampf((hyper_timer / 5.0) * 100.0, 0.0, 100.0)
		_hyper_emit_cd -= delta
		if hyper_timer <= 0.0:
			is_hyper = false
			hyper_charge = 0.0
			_hyper_emit_cd = 0.0
			hyper_state_changed.emit(0.0, false)
		elif _hyper_emit_cd <= 0.0:
			_hyper_emit_cd = 0.05
			hyper_state_changed.emit(hyper_charge / 100.0, true)

	# Read raw steering input and apply progressive turn-in / crisp return & counter-steer
	var raw_steer := clampf(
		Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right") - touch_steer,
		-1.0, 1.0
	)
	if not controls_enabled:
		raw_steer = 0.0
	var steer_rate := steer_turn_in_rate
	if absf(raw_steer) < 0.05:
		steer_rate = steer_return_rate
	elif raw_steer * _smoothed_steer < -0.01:
		steer_rate = steer_counter_rate
	_smoothed_steer = move_toward(_smoothed_steer, raw_steer, steer_rate * delta)
	var abs_s := absf(_smoothed_steer)
	var steer_input := signf(_smoothed_steer) * lerpf(abs_s, pow(abs_s, steer_curve_power), 0.45)

	var brake_input := Input.is_action_pressed("brake") or touch_brake
	var drift_input := Input.is_action_pressed("drift") or touch_drift
	var throttle_input := 0.0
	if controls_enabled:
		if Input.is_action_pressed("accelerate"):
			throttle_input = 1.0
		elif brake_input:
			throttle_input = -1.0
		elif GameState.auto_accelerate:
			throttle_input = 1.0

	# 1. Raycast Suspension
	grounded_wheels = 0
	var normal_accum := Vector3.ZERO
	var car_up := global_transform.basis.y
	var car_fwd := -global_transform.basis.z
	var car_right := global_transform.basis.x

	for i in range(4):
		var ray := ray_nodes[i]
		ray.force_raycast_update()
		var wheel_node := wheel_nodes[i]
		var base_pos := _wheel_base_offsets[i]

		if ray.is_colliding():
			var hit_n := ray.get_collision_normal()
			# Only treat road-like upward surfaces as drivable ground (never side barriers/walls!)
			if hit_n.y >= 0.65:
				grounded_wheels += 1
				var hit_pt := ray.get_collision_point()
				normal_accum += hit_n

				var dist := ray.global_position.distance_to(hit_pt) - wheel_radius
				var compression := clampf(rest_length - dist, 0.0, rest_length)

				var offset := ray.global_position - global_position
				var point_vel := linear_velocity + angular_velocity.cross(offset)
				var up_vel := point_vel.dot(car_up)

				var spring_f := clampf(compression * spring_stiffness - up_vel * spring_damping, 0.0, max_spring_force)
				apply_force(car_up * spring_f, offset)
				wheel_node.position.y = base_pos.y - clampf(dist, 0.08, rest_length + 0.1)
			else:
				wheel_node.position.y = lerpf(wheel_node.position.y, base_pos.y - rest_length, delta * 12.0)
		else:
			wheel_node.position.y = lerpf(wheel_node.position.y, base_pos.y - rest_length, delta * 12.0)

	is_grounded = grounded_wheels > 0
	surface_normal = (normal_accum / float(grounded_wheels)).normalized() if is_grounded else Vector3.UP

	# Air time & Clean Landing Mini-Boost + Hyper Toy charge!
	if not is_grounded:
		if was_grounded and linear_velocity.y > 2.5:
			trigger_squash(Vector3(0.88, 1.18, 0.94))
			AudioManager.play_sfx("jump", randf_range(0.95, 1.05), -6.0)
		air_time += delta
	else:
		if not was_grounded and air_time > 0.14:
			var upright := car_up.dot(Vector3.UP)
			trigger_squash(Vector3(1.24, 0.74, 1.14))
			if air_time >= min_air_time_for_boost and upright > 0.70 and controls_enabled:
				boost_timer = maxf(boost_timer, 0.80)
				boost_strength = maxf(boost_strength, 10.5)
				linear_velocity += car_fwd * 6.5
				AudioManager.play_sfx("land_boost", 1.0, -3.0)
				add_hyper_charge(30.0)
				landing_boost_triggered.emit()
				boost_triggered.emit("landing")
			else:
				AudioManager.play_sfx("land", randf_range(0.9, 1.1), -5.0)
		air_time = 0.0
	was_grounded = is_grounded

	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
		if boost_timer <= 0.0:
			boost_strength = 0.0

	forward_speed = linear_velocity.dot(car_fwd)
	current_speed = linear_velocity.length()

	# 2. Drift-Boost State Machine
	var prev_drift := is_drifting
	var prev_tier := drift_tier
	if controls_enabled and is_grounded and drift_input and forward_speed > 7.5 and spinout_timer <= 0.0:
		if not is_drifting:
			if absf(steer_input) > 0.12:
				is_drifting = true
				drift_dir = signf(steer_input)
				drift_charge = 0.0
				drift_tier = 0
				trigger_squash(Vector3(1.12, 0.88, 1.04))
		else:
			var charge_mult := 1.0
			if GameState.has_equipped_ability("double_drift"):
				charge_mult = 1.6 + float(GameState.get_ability_level("double_drift") - 1) * 0.2
			var charge_rate := (1.0 + (0.35 if signf(steer_input) == drift_dir else 0.0)) * charge_mult
			drift_charge += delta * charge_rate
			add_hyper_charge(18.0 * delta)
			if drift_charge >= drift_tier2_time:
				drift_tier = 2
			elif drift_charge >= drift_tier1_time:
				drift_tier = 1
	else:
		if is_drifting:
			if drift_tier >= 2:
				boost_timer = maxf(boost_timer, 1.55)
				boost_strength = maxf(boost_strength, boost_extra_speed + 3.0)
				linear_velocity += car_fwd * 8.5
				trigger_squash(Vector3(0.84, 0.88, 1.26))
				AudioManager.play_sfx("boost", 1.12, -2.5)
				add_hyper_charge(20.0)
				boost_triggered.emit("super_drift")
			elif drift_tier >= 1:
				boost_timer = maxf(boost_timer, 0.90)
				boost_strength = maxf(boost_strength, boost_extra_speed)
				linear_velocity += car_fwd * 5.5
				trigger_squash(Vector3(0.88, 0.92, 1.18))
				AudioManager.play_sfx("boost", 0.98, -3.5)
				add_hyper_charge(10.0)
				boost_triggered.emit("mini_drift")
			is_drifting = false
			drift_charge = 0.0
			drift_tier = 0
			drift_dir = 0.0

	if is_drifting or prev_drift or prev_tier != drift_tier:
		drift_state_changed.emit(is_drifting, clampf(drift_charge / drift_tier2_time, 0.0, 1.0), drift_tier)

	# 3. Ground Driving, Steering & Lateral Grip
	var slow_mult := 1.0
	if not is_hyper:
		if slow_zone_count > 0:
			slow_mult *= 0.56
		if emp_slow_timer > 0.0:
			slow_mult *= 0.58
		if spinout_timer > 0.0:
			slow_mult *= 0.40

	var hyper_bonus := 11.0 if is_hyper else 0.0
	var active_max_speed := (max_speed + hyper_bonus + (boost_strength if boost_timer > 0.0 else 0.0)) * slow_mult

	if is_grounded:
		var road_fwd := (car_fwd - surface_normal * car_fwd.dot(surface_normal)).normalized()
		if controls_enabled:
			if throttle_input > 0.0:
				var boost_accel := 1.48 if (boost_timer > 0.0 or is_hyper) else 1.0
				var launch_mult := 1.30 if forward_speed < 11.0 else 1.0
				if forward_speed < active_max_speed:
					apply_central_force(road_fwd * accel_force * throttle_input * boost_accel * launch_mult * slow_mult)
			elif throttle_input < 0.0:
				if forward_speed > 1.5:
					apply_central_force(-road_fwd * brake_force)
				elif forward_speed > -reverse_max_speed:
					apply_central_force(-road_fwd * accel_force * 0.65)
		else:
			linear_velocity.x = lerpf(linear_velocity.x, 0.0, delta * 6.0)
			linear_velocity.z = lerpf(linear_velocity.z, 0.0, delta * 6.0)

		var low_speed_factor := clampf(absf(forward_speed) / 3.8, 0.58, 1.0)
		var high_speed_taper := lerpf(1.0, high_speed_steer_taper, clampf((absf(forward_speed) - 14.0) / 24.0, 0.0, 1.0))
		var speed_factor := low_speed_factor * high_speed_taper
		var rev_sign := -1.0 if forward_speed < -0.5 else 1.0
		var effective_steer := steer_input
		# If briefly sliding along a barrier, soften steering further INTO the wall so car never grinds/sticks
		if _wall_slide_timer > 0.0 and _wall_normal_last.length_squared() > 0.5:
			var wall_side := car_right.dot(_wall_normal_last) # >0 means wall is on left, <0 means wall is on right
			if (wall_side > 0.2 and effective_steer > 0.0) or (wall_side < -0.2 and effective_steer < 0.0):
				effective_steer *= 0.42
		if is_drifting:
			effective_steer = clampf(drift_dir * 0.52 + steer_input * 0.62, -1.15, 1.15)

		var target_yaw_rate := effective_steer * turn_speed * (drift_turn_bonus if is_drifting else 1.0) * speed_factor * rev_sign
		# Subtle straight-line self-centering along the road when not steering
		if absf(raw_steer) < 0.05 and not is_drifting and forward_speed > 7.5 and _wall_slide_timer <= 0.0:
			var tfwd := _get_nearest_track_fwd(global_position)
			if tfwd.length_squared() > 0.5:
				var flat_cf := Vector3(car_fwd.x, 0.0, car_fwd.z).normalized()
				var align_dot := flat_cf.dot(tfwd)
				if align_dot > 0.88:
					var cross_y := flat_cf.cross(tfwd).y
					target_yaw_rate += clampf(cross_y * 2.4, -0.55, 0.55)

		var current_yaw := angular_velocity.dot(car_up)
		apply_torque(car_up * (target_yaw_rate - current_yaw) * 8.2)

		var lat_speed := linear_velocity.dot(car_right)
		var grip_val := drift_lateral_grip if is_drifting else lateral_grip
		if absf(raw_steer) < 0.05 and not is_drifting:
			grip_val *= 1.18
		if _wall_slide_timer > 0.0:
			grip_val *= 0.30
		apply_central_force(-car_right * lat_speed * grip_val)

		if forward_speed > active_max_speed:
			apply_central_force(-road_fwd * (forward_speed - active_max_speed) * 4.5)

		var target_up := surface_normal.lerp(Vector3.UP, 0.35).normalized()
		apply_torque(car_up.cross(target_up) * 34.0)
		var local_ang_g := global_transform.basis.inverse() * angular_velocity
		local_ang_g.x = lerpf(local_ang_g.x, 0.0, delta * 8.5)
		local_ang_g.z = lerpf(local_ang_g.z, 0.0, delta * 10.5)
		if absf(raw_steer) < 0.05 and not is_drifting:
			# Strong straight-line yaw self-centering when not actively steering
			local_ang_g.y = lerpf(local_ang_g.y, 0.0, delta * 14.0)
		local_ang_g.y = clampf(local_ang_g.y, -2.6, 2.6)
		angular_velocity = global_transform.basis * local_ang_g
	else:
		# Mid-air pitch/roll stabilization
		apply_torque(car_up.cross(Vector3.UP) * 22.0)
		var local_ang := global_transform.basis.inverse() * angular_velocity
		local_ang.x = lerpf(local_ang.x, 0.0, delta * 6.0)
		local_ang.z = lerpf(local_ang.z, 0.0, delta * 7.0)
		if controls_enabled:
			local_ang.y = lerpf(local_ang.y, steer_input * 1.10, delta * 3.0)
		angular_velocity = global_transform.basis * local_ang

	_resolve_vehicle_collisions(delta)
	_update_visuals(delta, steer_input)
	AudioManager.update_vehicle_audio(
		clampf(current_speed / max_speed, 0.0, 1.4),
		is_drifting,
		drift_tier,
		controls_enabled
	)


func _resolve_vehicle_collisions(delta: float) -> void:
	if not is_inside_tree():
		return
	for k in _car_bump_cds.keys():
		var left := float(_car_bump_cds[k]) - delta
		if left <= 0.0:
			_car_bump_cds.erase(k)
		else:
			_car_bump_cds[k] = left

	_peer_refresh_cd -= delta
	if _peer_refresh_cd <= 0.0 or _ai_peers.is_empty():
		_peer_refresh_cd = 0.55
		_ai_peers = get_tree().get_nodes_in_group("ai_car")
		for p in _ai_peers:
			if p is PhysicsBody3D and is_instance_valid(p):
				add_collision_exception_with(p)

	var p_pos := global_position
	var vel_p := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var p_fwd := -global_transform.basis.z
	p_fwd.y = 0.0
	p_fwd = p_fwd.normalized() if p_fwd.length_squared() > 0.001 else Vector3.FORWARD
	var p_right := p_fwd.cross(Vector3.UP).normalized()
	var m_p := maxf(0.75, mass)

	for node in _ai_peers:
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var ai := node as Node3D
		if ai.get("is_eliminated") == true:
			continue
		var diff := ai.global_position - p_pos
		if absf(diff.y) > 1.35:
			continue
		diff.y = 0.0
		var dist_sq := diff.length_squared()
		if dist_sq > 9.0:
			continue

		var dist := sqrt(maxf(dist_sq, 0.0001))
		var n := diff / dist if dist > 0.01 else p_fwd
		var ai_fwd := -ai.global_transform.basis.z
		ai_fwd.y = 0.0
		ai_fwd = ai_fwd.normalized() if ai_fwd.length_squared() > 0.001 else p_fwd
		var ai_right := ai_fwd.cross(Vector3.UP).normalized()

		var r_a := sqrt(pow(1.16 * n.dot(p_fwd), 2.0) + pow(0.78 * n.dot(p_right), 2.0))
		var r_b := sqrt(pow(1.16 * n.dot(ai_fwd), 2.0) + pow(0.78 * n.dot(ai_right), 2.0))
		var r_sum := r_a + r_b
		if dist >= r_sum:
			continue

		# 1. Separate overlap cleanly via physics so bots pushed into obstacles pin against them
		# without pulling a faster rear player backward!
		var pen := r_sum - dist
		var vel_ai := Vector3.ZERO
		if ai.get("current_velocity_xz") is Vector3:
			vel_ai = ai.get("current_velocity_xz")
		var v_rel_n := (vel_p - vel_ai).dot(n)
		var blocked_push := false
		if ai.has_method("push_by_physics"):
			var push_amt := minf(pen * (1.05 if v_rel_n > 0.40 else 0.75), 0.85)
			var col_res: Variant = ai.push_by_physics(n * push_amt)
			blocked_push = (col_res != null)
		if blocked_push or (v_rel_n <= 0.40 and pen > 0.28):
			var back := minf(pen * (0.55 if blocked_push else 0.30), 0.36)
			global_position -= n * back

		var aid := ai.get_instance_id()
		if _car_bump_cds.has(aid):
			continue

		var m_ai := float(ai.call("get_weight")) if ai.has_method("get_weight") else 1.0
		var push_ratio := clampf(m_p / (m_p + m_ai), 0.34, 0.74)
		var lat_offset := ai_right.dot(-n)
		var side_vec := n.cross(Vector3.UP).normalized()
		var side_sign := 1.0 if lat_offset >= 0.0 else -1.0

		if v_rel_n > 0.40:
			_car_bump_cds[aid] = 0.16
			var rear_hit := p_fwd.dot(n) > 0.38
			if rear_hit:
				# Rear-end collision: transfer forward momentum to front car & keep player moving smoothly!
				var fwd_push := clampf(v_rel_n * (1.35 + 0.65 * push_ratio) + 7.5, 10.0, 26.0)
				var lat_kick := side_vec * (-side_sign * clampf(absf(lat_offset) * 8.5 + 2.8, 2.2, 7.0))
				var spin_d := 0.65 if (absf(lat_offset) > 0.36 and v_rel_n > 4.2) else 0.0
				if ai.has_method("apply_car_impulse"):
					ai.apply_car_impulse(n * fwd_push + lat_kick, spin_d, 0.30, Vector3(0.84, 1.18, 1.16))
				var p_fwd_spd := vel_p.dot(p_fwd)
				var keep_spd := maxf(p_fwd_spd * (0.90 - 0.08 * (1.0 - push_ratio)), minf(p_fwd_spd, 14.0))
				linear_velocity.x = lerpf(linear_velocity.x, p_fwd.x * keep_spd, 0.88)
				linear_velocity.z = lerpf(linear_velocity.z, p_fwd.z * keep_spd, 0.88)
			else:
				# Side shove / T-bone: shove opponent strongly aside + spinout on hard angled hit!
				var shove_mag := clampf(v_rel_n * (1.40 + 0.60 * push_ratio) + 7.0, 10.0, 25.0)
				var spin_d := clampf(v_rel_n * 0.11 * push_ratio + 0.35, 0.55, 1.15) if (v_rel_n > 2.2 and absf(lat_offset) > 0.20) else 0.0
				if ai.has_method("apply_car_impulse"):
					ai.apply_car_impulse(n * shove_mag + ai_fwd * 2.0, spin_d, 0.42, Vector3(1.24, 0.80, 1.06))
				var recoil_mag := clampf(v_rel_n * (1.0 - push_ratio) * 0.55, 0.8, 5.2) * _armor_resistance
				apply_central_impulse(-n * recoil_mag)
			trigger_squash(Vector3(1.14, 0.88, 0.92))
			AudioManager.play_sfx("collision_thud", randf_range(0.90, 1.10), -3.0)
		elif v_rel_n < -2.0:
			# Rival car is closing into player from behind/side -> nudge player forward!
			_car_bump_cds[aid] = 0.20
			var hit_mag := clampf(-v_rel_n * (1.0 - push_ratio) * 1.15, 3.0, 11.5) * _armor_resistance
			apply_central_impulse(-n * hit_mag)
			if ai.has_method("apply_car_impulse"):
				ai.apply_car_impulse(n * 3.0, 0.0, 0.25)
			trigger_squash(Vector3(1.12, 0.88, 1.10))
			AudioManager.play_sfx("collision_thud", randf_range(0.90, 1.10), -4.0)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var hit_wall := false
	var wall_normal_sum := Vector3.ZERO
	var wall_hits := 0
	for i in range(state.get_contact_count()):
		var col_obj := state.get_contact_collider_object(i)
		if col_obj is Node:
			var cn := col_obj as Node
			if cn.is_in_group("ai_car") or cn.is_in_group("destructible_blocks"):
				continue
		var n := state.get_contact_local_normal(i)
		# Side barrier / vertical wall contact
		if absf(n.y) < 0.55:
			var horiz := Vector3(n.x, 0.0, n.z)
			if horiz.length_squared() > 0.01:
				wall_normal_sum += horiz.normalized()
				wall_hits += 1
				hit_wall = true

	if hit_wall and wall_hits > 0:
		var wn := (wall_normal_sum / float(wall_hits)).normalized()
		_wall_normal_last = wn
		var xform := state.transform
		var fwd := -xform.basis.z
		var flat_fwd := Vector3(fwd.x, 0.0, fwd.z)
		if flat_fwd.length_squared() < 0.001:
			flat_fwd = Vector3.FORWARD
		else:
			flat_fwd = flat_fwd.normalized()

		var vel := state.linear_velocity
		var vel_h := Vector3(vel.x, 0.0, vel.z)
		var in_spd := vel_h.length()

		# Always align wall slide tangent with the true forward racing direction (zero head-on flip-flop/sticking!)
		var tangent := Vector3(-wn.z, 0.0, wn.x)
		var track_fwd := _get_nearest_track_fwd(xform.origin)
		var align_ref := track_fwd if track_fwd.length_squared() > 0.5 else (flat_fwd if absf(flat_fwd.dot(tangent)) > 0.2 else vel_h)
		if align_ref.dot(tangent) < 0.0:
			tangent = -tangent

		# Forgiving gentle bounce/slide along wall: preserve smooth forward speed and separate cleanly
		var tangent_spd := vel_h.dot(tangent)
		var min_slide := 12.0 if controls_enabled else 0.0
		var fair_slide := clampf(maxf(tangent_spd, maxf(in_spd * 0.78, min_slide)), min_slide, max_speed * 0.92)
		var into := vel_h.dot(wn)
		var push_out := clampf(4.8 + absf(minf(0.0, into)) * 0.48, 4.8, 9.2)

		vel.x = tangent.x * fair_slide + wn.x * push_out
		vel.z = tangent.z * fair_slide + wn.z * push_out
		if vel.y > 0.45:
			vel.y = 0.45
		state.linear_velocity = vel
		_wall_slide_timer = 0.28

		# Gentle position separation so collider clears the barrier immediately and never pins
		xform.origin += wn * 0.07

		# Kill wall-graze spin/roll/pitch so recovery feels effortless
		var local_ang := xform.basis.inverse() * state.angular_velocity
		local_ang.x *= 0.10
		local_ang.y *= 0.16
		local_ang.z *= 0.10
		state.angular_velocity = xform.basis * local_ang
		_smoothed_steer *= 0.48

		# Smoothly redirect car nose back along the racing line away from the barrier
		var desired_fwd := (tangent + wn * 0.34).normalized()
		var up_v := xform.basis.y.lerp(Vector3.UP, 0.72).normalized()
		var right_v := desired_fwd.cross(up_v).normalized()
		up_v = right_v.cross(desired_fwd).normalized()
		var target_b := Basis(right_v, up_v, -desired_fwd).orthonormalized()
		var turn_blend := 0.44 if flat_fwd.dot(wn) < -0.10 else 0.25
		xform.basis = xform.basis.slerp(target_b, turn_blend).orthonormalized()
		state.transform = xform

	# Hard anti-roll safety: never allow car to stick sideways (> ~38 degrees roll/pitch)
	var cur_xform := state.transform
	if cur_xform.basis.y.y < 0.78:
		var flat_f := Vector3(-cur_xform.basis.z.x, 0.0, -cur_xform.basis.z.z)
		if flat_f.length_squared() < 0.01:
			flat_f = Vector3.FORWARD
		flat_f = flat_f.normalized()
		var upright_b := Basis(flat_f.cross(Vector3.UP).normalized(), Vector3.UP, -flat_f).orthonormalized()
		cur_xform.basis = cur_xform.basis.slerp(upright_b, 0.30).orthonormalized()
		state.transform = cur_xform


func _update_visuals(delta: float, steer_input: float) -> void:
	var force := (Vector3.ONE - _squash_scale) * 160.0 - _squash_vel * 14.0
	_squash_vel += force * delta
	_squash_scale += _squash_vel * delta
	body_pivot.scale = _squash_scale

	if celebrating:
		body_pivot.position.y = absf(sin(_celebrate_t * 7.2)) * 0.24
		body_pivot.rotation.z = sin(_celebrate_t * 5.2) * 0.07
		body_pivot.rotation.y = sin(_celebrate_t * 3.8) * 0.08
		body_pivot.rotation.x = -0.06
		_wheel_spin -= maxf(absf(forward_speed), 6.0) / wheel_radius * delta
		_visual_steer = sin(_celebrate_t * 6.5) * 0.28
		for i in range(4):
			wheel_nodes[i].rotation.x = _wheel_spin
			if i < 2:
				wheel_nodes[i].rotation.y = _visual_steer
		_vfx_t += delta
		return

	if spinout_timer > 0.0:
		body_pivot.rotate_y(delta * 11.0)
	else:
		var target_roll := -steer_input * 0.14 * clampf(current_speed / 18.0, 0.0, 1.0)
		var target_yaw_vis := drift_dir * 0.22 if is_drifting else 0.0
		var target_pitch_vis := -0.05 if (boost_timer > 0.0 or is_hyper) else 0.0
		var idle_bob := 0.0
		if current_speed < 2.5:
			# Toy-engine idle vibration & eager countdown breathing
			var rev_amp := 0.012 if (not controls_enabled and Input.is_action_pressed("accelerate")) else 0.005
			idle_bob = sin(_vfx_t * 26.0) * rev_amp
			target_roll += sin(_vfx_t * 19.0) * rev_amp
		body_pivot.position.y = lerpf(body_pivot.position.y, idle_bob, 1.0 - exp(-18.0 * delta))
		body_pivot.rotation.z = lerpf(body_pivot.rotation.z, target_roll, 1.0 - exp(-10.0 * delta))
		body_pivot.rotation.y = lerpf(body_pivot.rotation.y, target_yaw_vis, 1.0 - exp(-9.0 * delta))
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, target_pitch_vis, 1.0 - exp(-8.0 * delta))

	_wheel_spin -= (forward_speed / wheel_radius) * delta
	_visual_steer = lerpf(_visual_steer, steer_input * 0.42, 1.0 - exp(-12.0 * delta))
	for i in range(4):
		wheel_nodes[i].rotation.x = _wheel_spin
		if i < 2:
			wheel_nodes[i].rotation.y = _visual_steer

	_vfx_t += delta
	var drifting_now := is_drifting and is_grounded
	var charge_ratio := clampf(drift_charge / maxf(0.1, drift_tier2_time), 0.0, 1.0)

	var active_spark_mat: StandardMaterial3D = spark_material if spark_material != null else _spark_cpu_mat
	if spark_particles:
		spark_particles.emitting = drifting_now or is_hyper
		spark_particles.speed_scale = lerpf(1.0, 1.75, charge_ratio) if drifting_now else 1.4
	if _drift_sparks_cpu:
		_drift_sparks_cpu.emitting = drifting_now or is_hyper
		_drift_sparks_cpu.speed_scale = lerpf(1.0, 1.75, charge_ratio) if drifting_now else 1.4
	if active_spark_mat:
		if is_hyper:
			active_spark_mat.albedo_color = Color(1.0, 0.92, 0.18)
			active_spark_mat.emission = Color(0.25, 0.96, 1.0)
			active_spark_mat.emission_energy_multiplier = 2.8
		elif drift_tier >= 2:
			active_spark_mat.albedo_color = Color(1.0, 0.55, 0.08)
			active_spark_mat.emission = Color(1.0, 0.48, 0.05)
			active_spark_mat.emission_energy_multiplier = 3.0
		elif drift_tier >= 1:
			active_spark_mat.albedo_color = Color(0.20, 0.88, 1.0)
			active_spark_mat.emission = Color(0.18, 0.85, 1.0)
			active_spark_mat.emission_energy_multiplier = 2.4
		else:
			active_spark_mat.albedo_color = Color(1.0, 0.95, 0.65)
			active_spark_mat.emission = Color(1.0, 0.90, 0.50)
			active_spark_mat.emission_energy_multiplier = 1.7

	if _drift_smoke:
		_drift_smoke.emitting = drifting_now
		_drift_smoke.scale_amount_min = lerpf(0.42, 0.72, charge_ratio)
		_drift_smoke.scale_amount_max = lerpf(1.05, 1.72, charge_ratio)
		if _smoke_mat:
			if drift_tier >= 2:
				_smoke_mat.albedo_color = Color(1.0, 0.78, 0.48, 0.62)
			elif drift_tier >= 1:
				_smoke_mat.albedo_color = Color(0.68, 0.94, 1.0, 0.58)
			else:
				_smoke_mat.albedo_color = Color(0.92, 0.95, 1.0, 0.48)

	var boosting_now := boost_timer > 0.0 or is_hyper
	if boost_particles:
		boost_particles.emitting = boosting_now
	for fi in range(_flame_cones.size()):
		var fc := _flame_cones[fi]
		fc.visible = boosting_now
		if boosting_now:
			var flick := 0.85 + 0.35 * sin(_vfx_t * 42.0 + float(fi) * 1.9)
			var boost_len := (1.35 if is_hyper else 1.10) * flick
			fc.scale = Vector3(0.95 + 0.15 * flick, boost_len, 0.95 + 0.15 * flick)
			if _flame_mat:
				_flame_mat.emission = Color(0.24, 0.92, 1.0) if is_hyper else Color(1.0, 0.54, 0.10)
				_flame_mat.albedo_color = Color(0.55, 0.98, 1.0, 0.90) if is_hyper else Color(1.0, 0.72, 0.16, 0.88)
