extends Node3D

@export var travel_half_width: float = 4.25
@export var roll_speed: float = 1.45
@export var ball_radius: float = 1.65

@onready var ball_visual: Node3D = $BallPivot
@onready var hit_area: Area3D = $BallPivot/HitArea

var track_theme: String = ""
var _time: float = 0.0
var _prev_x: float = 0.0


func _ready() -> void:
	if hit_area:
		hit_area.body_entered.connect(_on_ball_hit)
	_apply_theme()


func _apply_theme() -> void:
	if not (track_theme in ["forest", "mountain", "volcano", "beach", "freezer", "neon"]):
		return
	var main_mat := StandardMaterial3D.new()
	var stripe_mat := StandardMaterial3D.new()
	match track_theme:
		"forest":
			main_mat.albedo_color = Color(0.40, 0.36, 0.28)
			main_mat.roughness = 0.90
			stripe_mat.albedo_color = Color(0.18, 0.44, 0.16)
			stripe_mat.roughness = 0.88
		"mountain":
			main_mat.albedo_color = Color(0.46, 0.50, 0.56)
			main_mat.roughness = 0.88
			stripe_mat.albedo_color = Color(0.88, 0.93, 0.98)
			stripe_mat.roughness = 0.72
		"volcano":
			main_mat.albedo_color = Color(0.18, 0.11, 0.10)
			main_mat.roughness = 0.84
			stripe_mat.albedo_color = Color(1.0, 0.42, 0.06)
			stripe_mat.roughness = 0.25
			stripe_mat.emission_enabled = true
			stripe_mat.emission = Color(1.0, 0.38, 0.05)
			stripe_mat.emission_energy_multiplier = 1.65
		"beach":
			# Glossy tropical striped beach ball
			main_mat.albedo_color = Color(0.98, 0.96, 0.92)
			main_mat.roughness = 0.18
			main_mat.clearcoat_enabled = true
			main_mat.clearcoat = 0.7
			stripe_mat.albedo_color = Color(0.98, 0.26, 0.22)
			stripe_mat.roughness = 0.18
			stripe_mat.clearcoat_enabled = true
			stripe_mat.clearcoat = 0.7
		"freezer":
			# Giant rolling snowball with icy-blue frost bands
			main_mat.albedo_color = Color(0.95, 0.98, 1.0)
			main_mat.roughness = 0.76
			stripe_mat.albedo_color = Color(0.54, 0.84, 0.98)
			stripe_mat.roughness = 0.22
			stripe_mat.clearcoat_enabled = true
			stripe_mat.clearcoat = 0.65
		"neon":
			# High-vis dark metallic city hazard orb with glowing neon magenta bands
			main_mat.albedo_color = Color(0.10, 0.12, 0.20)
			main_mat.roughness = 0.28
			main_mat.metallic = 0.65
			stripe_mat.albedo_color = Color(1.0, 0.18, 0.78)
			stripe_mat.roughness = 0.16
			stripe_mat.emission_enabled = true
			stripe_mat.emission = Color(1.0, 0.16, 0.82)
			stripe_mat.emission_energy_multiplier = 2.0
	var bm := get_node_or_null("BallPivot/BallMesh") as MeshInstance3D
	if bm:
		bm.material_override = main_mat
	for sname in ["BallPivot/Stripe1", "BallPivot/Stripe2"]:
		var sm := get_node_or_null(sname) as MeshInstance3D
		if sm:
			sm.material_override = stripe_mat


func _physics_process(delta: float) -> void:
	_time += delta * roll_speed
	var x_pos := sin(_time) * travel_half_width
	var dx := x_pos - _prev_x
	_prev_x = x_pos
	if ball_visual:
		ball_visual.position.x = x_pos
		ball_visual.rotation.z -= dx / ball_radius


func _on_ball_hit(body: Node) -> void:
	if body is RigidBody3D and body.is_in_group("player_car"):
		var rb := body as RigidBody3D
		var push: Vector3 = (rb.global_position - ball_visual.global_position).normalized()
		push.y = 0.4
		rb.apply_central_impulse(push.normalized() * 19.0)
		if body.has_method("trigger_squash"):
			body.trigger_squash(Vector3(1.26, 0.74, 0.86))
		AudioManager.play_sfx("land", 0.78, -2.0)
	elif body.is_in_group("ai_car") and body.has_method("apply_obstacle_hit"):
		body.apply_obstacle_hit("rolling_ball", ball_visual.global_position)
