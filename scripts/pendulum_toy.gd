extends Node3D

@export var swing_angle_deg: float = 48.0
@export var swing_speed: float = 1.9
@export var phase_offset: float = 0.0

@onready var arm_pivot: Node3D = $ArmPivot
@onready var bob_area: Area3D = $ArmPivot/BobArea

var track_theme: String = ""
var _time: float = 0.0


func _ready() -> void:
	_time = phase_offset
	if bob_area:
		bob_area.body_entered.connect(_on_bob_hit)
	_apply_theme()


func _apply_theme() -> void:
	if not (track_theme in ["forest", "mountain", "volcano", "beach"]):
		return
	var frame_mat := StandardMaterial3D.new()
	var rod_mat := StandardMaterial3D.new()
	var bob_mat := StandardMaterial3D.new()
	match track_theme:
		"forest":
			frame_mat.albedo_color = Color(0.36, 0.24, 0.14)
			frame_mat.roughness = 0.86
			rod_mat.albedo_color = Color(0.45, 0.34, 0.20)
			rod_mat.roughness = 0.82
			bob_mat.albedo_color = Color(0.38, 0.26, 0.16)
			bob_mat.roughness = 0.88
		"mountain":
			frame_mat.albedo_color = Color(0.32, 0.36, 0.42)
			frame_mat.roughness = 0.50
			frame_mat.metallic = 0.50
			rod_mat.albedo_color = Color(0.68, 0.72, 0.78)
			rod_mat.roughness = 0.38
			rod_mat.metallic = 0.60
			bob_mat.albedo_color = Color(0.48, 0.52, 0.58)
			bob_mat.roughness = 0.86
		"volcano":
			frame_mat.albedo_color = Color(0.16, 0.12, 0.14)
			frame_mat.roughness = 0.75
			frame_mat.metallic = 0.35
			rod_mat.albedo_color = Color(0.24, 0.18, 0.18)
			rod_mat.roughness = 0.65
			rod_mat.metallic = 0.45
			bob_mat.albedo_color = Color(0.22, 0.11, 0.08)
			bob_mat.roughness = 0.75
			bob_mat.emission_enabled = true
			bob_mat.emission = Color(1.0, 0.38, 0.06)
			bob_mat.emission_energy_multiplier = 0.95
		"beach":
			# Tropical bamboo arch with wooden beach buoy
			frame_mat.albedo_color = Color(0.76, 0.58, 0.32)
			frame_mat.roughness = 0.82
			rod_mat.albedo_color = Color(0.84, 0.72, 0.48)
			rod_mat.roughness = 0.80
			bob_mat.albedo_color = Color(0.98, 0.44, 0.18)
			bob_mat.roughness = 0.26
			bob_mat.clearcoat_enabled = true
			bob_mat.clearcoat = 0.60
	for nname in ["PostL", "PostR", "TopBeam"]:
		var m := get_node_or_null(nname) as MeshInstance3D
		if m:
			m.material_override = frame_mat
	var rod := get_node_or_null("ArmPivot/Rod") as MeshInstance3D
	if rod:
		rod.material_override = rod_mat
	var hammer := get_node_or_null("ArmPivot/BobArea/HammerMesh") as MeshInstance3D
	if hammer:
		hammer.material_override = bob_mat


func _physics_process(delta: float) -> void:
	_time += delta * swing_speed
	if arm_pivot:
		arm_pivot.rotation.z = deg_to_rad(swing_angle_deg) * sin(_time)


func _on_bob_hit(body: Node) -> void:
	if body is RigidBody3D and body.is_in_group("player_car"):
		var rb := body as RigidBody3D
		var push: Vector3 = (rb.global_position - bob_area.global_position).normalized()
		push.y = 0.35
		rb.apply_central_impulse(push.normalized() * 18.0)
		if body.has_method("trigger_squash"):
			body.trigger_squash(Vector3(1.28, 0.72, 0.85))
		AudioManager.play_sfx("block_smash", 0.75, -2.0)
	elif body.is_in_group("ai_car") and body.has_method("apply_obstacle_hit"):
		body.apply_obstacle_hit("pendulum", bob_area.global_position)
