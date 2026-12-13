extends RigidBody3D

@export var block_color: Color = Color(0.98, 0.30, 0.25)
@export var custom_model_path: String = ""
@export var track_theme: String = ""
@export var obstacle_variant: int = 0
@onready var mesh: MeshInstance3D = $MeshInstance3D

var _smashed: bool = false
var _home_transform: Transform3D
var _wobble_cd: float = 0.0


func trigger_ai_wobble(attacker_pos: Vector3) -> void:
	if _smashed or _wobble_cd > 0.0:
		return
	_wobble_cd = 0.35
	var tw := create_tween()
	var tilt_dir := (global_position - attacker_pos)
	tilt_dir.y = 0.0
	var axis := tilt_dir.normalized().cross(Vector3.UP) if tilt_dir.length_squared() > 0.01 else Vector3.RIGHT
	if axis.length_squared() > 0.01:
		axis = axis.normalized()
		tw.tween_property(self, "scale", Vector3(1.12, 0.88, 1.12), 0.08)
		tw.tween_property(self, "scale", Vector3.ONE, 0.14)
	get_tree().create_timer(0.35).timeout.connect(func():
		if is_instance_valid(self):
			_wobble_cd = 0.0
	)


func _ready() -> void:
	add_to_group("destructible_blocks")
	contact_monitor = true
	max_contacts_reported = 2
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	body_entered.connect(_on_body_entered)
	_home_transform = global_transform

	if track_theme in ["forest", "mountain", "volcano", "beach", "freezer", "neon"]:
		if TrackEnvironmentBuilder.build_themed_obstacle_visual(self, track_theme, obstacle_variant):
			if mesh:
				mesh.visible = false
			return

	if custom_model_path != "" and ResourceLoader.exists(custom_model_path):
		var packed := load(custom_model_path) as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			if inst:
				inst.position = Vector3(0.0, -0.70, 0.0)
				add_child(inst)
				if mesh:
					mesh.visible = false
				return

	if mesh:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = block_color
		mat.roughness = 0.22
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.5
		mesh.set_surface_override_material(0, mat)


func set_home_transform(xf: Transform3D) -> void:
	_home_transform = xf


func _on_body_entered(body: Node) -> void:
	if _smashed:
		return
	if body is Node3D and body.is_in_group("player_car"):
		_smashed = true
		freeze = false
		AudioManager.play_sfx("block_smash", randf_range(0.88, 1.18), -3.0)
		collision_layer = 0
		collision_mask = 0
		var push_dir: Vector3 = (global_position - body.global_position).normalized()
		apply_central_impulse((push_dir + Vector3.UP * 0.95) * 18.0)
		apply_torque_impulse(Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)))
		# Reset obstacle cleanly after 8 seconds so next lap has fresh obstacles!
		get_tree().create_timer(8.0).timeout.connect(_reset_block)


func _reset_block() -> void:
	if not is_inside_tree():
		return
	_smashed = false
	freeze = true
	collision_layer = 1
	collision_mask = 1
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _home_transform
