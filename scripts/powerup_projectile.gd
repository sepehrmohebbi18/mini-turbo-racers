extends Area3D

@export var speed: float = 54.0
@export var turn_rate: float = 5.5
@export var max_lifetime: float = 3.8

@onready var mesh: MeshInstance3D = $MeshInstance3D

var is_homing: bool = false
var owner_node: Node3D = null
var shooter_team: int = 0
var target_node: Node3D = null
var _vel: Vector3 = Vector3.FORWARD
var _life: float = 0.0
var _active: bool = false

var _rocket_root: Node3D = null
var _nose_mesh: MeshInstance3D = null
var _band_mesh: MeshInstance3D = null
var _flame_mesh: MeshInstance3D = null
var _flame_mat: StandardMaterial3D = null
var _rocket_light: OmniLight3D = null
var _smoke_trail: CPUParticles3D = null
var _t: float = 0.0

static var _shared_steel_mat: StandardMaterial3D = null
static var _shared_dark_mat: StandardMaterial3D = null
static var _shared_smoke_mesh: SphereMesh = null
static var _shared_smoke_grad: Gradient = null
static var _shared_smoke_curve: Curve = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_build_rocket_visuals()
	deactivate()


func _build_rocket_visuals() -> void:
	if _rocket_root != null:
		return
	if mesh:
		mesh.visible = false

	if _shared_steel_mat == null:
		_shared_steel_mat = StandardMaterial3D.new()
		_shared_steel_mat.albedo_color = Color(0.84, 0.87, 0.92)
		_shared_steel_mat.metallic = 0.88
		_shared_steel_mat.roughness = 0.20
		_shared_steel_mat.clearcoat_enabled = true
		_shared_steel_mat.clearcoat = 0.65

	if _shared_dark_mat == null:
		_shared_dark_mat = StandardMaterial3D.new()
		_shared_dark_mat.albedo_color = Color(0.14, 0.15, 0.18)
		_shared_dark_mat.metallic = 0.78
		_shared_dark_mat.roughness = 0.36

	_rocket_root = Node3D.new()
	_rocket_root.name = "RocketModel"
	add_child(_rocket_root)

	# Local forward is -Z (because look_at points -Z toward target)
	# 1. Cylindrical metallic fuselage
	var body_mi := MeshInstance3D.new()
	var body_cyl := CylinderMesh.new()
	body_cyl.top_radius = 0.20
	body_cyl.bottom_radius = 0.20
	body_cyl.height = 0.95
	body_cyl.radial_segments = 14
	body_mi.mesh = body_cyl
	body_mi.rotation.x = PI * 0.5
	body_mi.material_override = _shared_steel_mat
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rocket_root.add_child(body_mi)

	# 2. Tapered warhead nose cone (at -Z front)
	_nose_mesh = MeshInstance3D.new()
	var nose_cyl := CylinderMesh.new()
	nose_cyl.top_radius = 0.02
	nose_cyl.bottom_radius = 0.205
	nose_cyl.height = 0.48
	nose_cyl.radial_segments = 14
	_nose_mesh.mesh = nose_cyl
	_nose_mesh.rotation.x = -PI * 0.5
	_nose_mesh.position = Vector3(0.0, 0.0, -0.71)
	_nose_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rocket_root.add_child(_nose_mesh)

	# 3. Painted stripe band
	_band_mesh = MeshInstance3D.new()
	var band_cyl := CylinderMesh.new()
	band_cyl.top_radius = 0.206
	band_cyl.bottom_radius = 0.206
	band_cyl.height = 0.18
	band_cyl.radial_segments = 14
	_band_mesh.mesh = band_cyl
	_band_mesh.rotation.x = PI * 0.5
	_band_mesh.position = Vector3(0.0, 0.0, -0.22)
	_band_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rocket_root.add_child(_band_mesh)

	# 4. 4 Aerodynamic tail fins
	var fin_box := BoxMesh.new()
	fin_box.size = Vector3(0.04, 0.26, 0.34)
	for fi in range(4):
		var fin := MeshInstance3D.new()
		fin.mesh = fin_box
		var ang := float(fi) * (PI * 0.5)
		fin.position = Vector3(sin(ang) * 0.24, cos(ang) * 0.24, 0.34)
		fin.rotation.z = -ang
		fin.material_override = _shared_dark_mat
		fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rocket_root.add_child(fin)

	# 5. Rear exhaust nozzle bell
	var noz := MeshInstance3D.new()
	var noz_cyl := CylinderMesh.new()
	noz_cyl.top_radius = 0.12
	noz_cyl.bottom_radius = 0.18
	noz_cyl.height = 0.18
	noz_cyl.radial_segments = 12
	noz.mesh = noz_cyl
	noz.rotation.x = -PI * 0.5
	noz.position = Vector3(0.0, 0.0, 0.54)
	noz.material_override = _shared_dark_mat
	noz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rocket_root.add_child(noz)

	# 6. Glowing thruster flame cone
	_flame_mesh = MeshInstance3D.new()
	var flame_cyl := CylinderMesh.new()
	flame_cyl.top_radius = 0.14
	flame_cyl.bottom_radius = 0.01
	flame_cyl.height = 0.65
	flame_cyl.radial_segments = 10
	_flame_mesh.mesh = flame_cyl
	_flame_mesh.rotation.x = -PI * 0.5
	_flame_mesh.position = Vector3(0.0, 0.0, 0.92)
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flame_mat.albedo_color = Color(1.0, 0.72, 0.24, 0.92)
	_flame_mesh.material_override = _flame_mat
	_flame_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rocket_root.add_child(_flame_mesh)

	# 7. Dynamic rocket exhaust glow light (desktop only; WebGL2 avoids multi-OmniLight stalls)
	if not OS.has_feature("web"):
		_rocket_light = OmniLight3D.new()
		_rocket_light.position = Vector3(0.0, 0.0, 0.75)
		_rocket_light.light_color = Color(1.0, 0.56, 0.18)
		_rocket_light.light_energy = 1.45
		_rocket_light.omni_range = 7.5
		_rocket_light.shadow_enabled = false
		_rocket_root.add_child(_rocket_light)

	# 8. Smoke & spark exhaust trail
	if _shared_smoke_curve == null:
		_shared_smoke_curve = Curve.new()
		_shared_smoke_curve.add_point(Vector2(0.0, 0.45))
		_shared_smoke_curve.add_point(Vector2(0.35, 1.0))
		_shared_smoke_curve.add_point(Vector2(1.0, 1.55))
	if _shared_smoke_grad == null:
		_shared_smoke_grad = Gradient.new()
		_shared_smoke_grad.set_color(0, Color(1.0, 0.74, 0.28, 0.90))
		_shared_smoke_grad.add_point(0.22, Color(0.75, 0.72, 0.70, 0.65))
		_shared_smoke_grad.set_color(1, Color(0.45, 0.46, 0.50, 0.0))
	if _shared_smoke_mesh == null:
		var sm_mat := StandardMaterial3D.new()
		sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm_mat.vertex_color_use_as_albedo = true
		sm_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		_shared_smoke_mesh = SphereMesh.new()
		_shared_smoke_mesh.radius = 0.16
		_shared_smoke_mesh.height = 0.32
		_shared_smoke_mesh.radial_segments = 6
		_shared_smoke_mesh.rings = 4
		_shared_smoke_mesh.material = sm_mat

	_smoke_trail = CPUParticles3D.new()
	_smoke_trail.position = Vector3(0.0, 0.0, 0.68)
	_smoke_trail.local_coords = false
	_smoke_trail.amount = 28
	_smoke_trail.lifetime = 0.52
	_smoke_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_smoke_trail.emission_sphere_radius = 0.08
	_smoke_trail.direction = Vector3(0.0, 0.15, 1.0)
	_smoke_trail.spread = 18.0
	_smoke_trail.initial_velocity_min = 2.0
	_smoke_trail.initial_velocity_max = 4.5
	_smoke_trail.gravity = Vector3(0.0, 1.2, 0.0)
	_smoke_trail.scale_amount_min = 0.75
	_smoke_trail.scale_amount_max = 1.35
	_smoke_trail.scale_amount_curve = _shared_smoke_curve
	_smoke_trail.color_ramp = _shared_smoke_grad
	_smoke_trail.mesh = _shared_smoke_mesh
	_smoke_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke_trail.emitting = false
	add_child(_smoke_trail)


func launch(start_pos: Vector3, fwd: Vector3, shooter: Node3D, homing: bool, target: Node3D = null, team: int = 0) -> void:
	_build_rocket_visuals()
	owner_node = shooter
	shooter_team = team
	is_homing = homing
	target_node = target
	_vel = fwd.normalized() * speed
	_life = 0.0
	_active = true
	global_position = start_pos
	visible = true
	monitoring = true
	if fwd.length_squared() > 0.001:
		look_at(start_pos + fwd, Vector3.UP)

	var accent_col := Color(0.14, 0.88, 1.0) if homing else Color(0.92, 0.16, 0.12)
	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = accent_col
	accent_mat.metallic = 0.35
	accent_mat.roughness = 0.18
	accent_mat.clearcoat_enabled = true
	accent_mat.clearcoat = 0.85
	accent_mat.emission_enabled = true
	accent_mat.emission = accent_col
	accent_mat.emission_energy_multiplier = 0.45 if homing else 0.18
	if _nose_mesh:
		_nose_mesh.material_override = accent_mat
	if _band_mesh:
		_band_mesh.material_override = accent_mat
	if _flame_mat:
		_flame_mat.albedo_color = Color(0.35, 0.92, 1.0, 0.95) if homing else Color(1.0, 0.68, 0.22, 0.95)
	if _rocket_light:
		_rocket_light.light_color = Color(0.28, 0.88, 1.0) if homing else Color(1.0, 0.54, 0.16)
	if _smoke_trail:
		_smoke_trail.restart()
		_smoke_trail.emitting = true


func deactivate() -> void:
	_active = false
	visible = false
	set_deferred("monitoring", false)
	if _smoke_trail:
		_smoke_trail.emitting = false
	owner_node = null
	target_node = null


func _physics_process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	_life += delta
	if _life >= max_lifetime:
		deactivate()
		return

	if is_homing and is_instance_valid(target_node):
		var desired := (target_node.global_position + Vector3.UP * 0.7 - global_position).normalized()
		var cur_dir := _vel.normalized()
		var new_dir := cur_dir.slerp(desired, clampf(delta * turn_rate, 0.0, 1.0)).normalized()
		_vel = new_dir * speed

	global_position += _vel * delta
	if _vel.length_squared() > 0.01:
		look_at(global_position + _vel, Vector3.UP)

	if _rocket_root:
		_rocket_root.rotate_z(delta * 11.0)
	if _flame_mesh:
		var pulse := 0.85 + 0.30 * sin(_t * 48.0)
		_flame_mesh.scale = Vector3(1.0, pulse, 1.0)


func _on_area_entered(area: Area3D) -> void:
	if not _active:
		return
	if area.has_method("apply_boss_hit"):
		area.apply_boss_hit(20 if is_homing else 25)
		deactivate()


func _on_body_entered(body: Node) -> void:
	if not _active or body == owner_node:
		return
	if body.has_method("apply_combat_hit"):
		body.apply_combat_hit("homing_dart" if is_homing else "toy_rocket", global_position, shooter_team)
		if owner_node and owner_node.is_in_group("player_car"):
			GameState.add_mission_progress("hit_rivals", 1.0)
		deactivate()
	elif not body.is_in_group("destructible_blocks"):
		deactivate()
