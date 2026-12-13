extends Area3D

@onready var slick_mesh: MeshInstance3D = $SlickMesh
@onready var spring_mesh: MeshInstance3D = $SpringMesh

var hazard_kind: String = "slime_slick" # "slime_slick" or "spring_mine"
var owner_node: Node3D = null
var dropper_team: int = -1
var _arm_timer: float = 0.0
var _life: float = 0.0
var _active: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	deactivate()


func deploy(pos: Vector3, kind: String, dropper: Node3D, team: int = -1) -> void:
	hazard_kind = kind
	owner_node = dropper
	dropper_team = team
	global_position = pos
	_arm_timer = 0.45
	_life = 0.0
	_active = true
	visible = true
	monitoring = true
	if slick_mesh:
		slick_mesh.visible = (kind == "slime_slick")
	if spring_mesh:
		spring_mesh.visible = (kind == "spring_mine")


func deactivate() -> void:
	_active = false
	visible = false
	set_deferred("monitoring", false)
	owner_node = null
	dropper_team = -1


func _physics_process(delta: float) -> void:
	if not _active:
		return
	if _arm_timer > 0.0:
		_arm_timer -= delta
	_life += delta
	if _life > 16.0:
		deactivate()


func _on_body_entered(body: Node) -> void:
	if not _active:
		return
	if body == owner_node and _arm_timer > 0.0:
		return
	if body.has_method("apply_combat_hit"):
		body.apply_combat_hit(hazard_kind, global_position, dropper_team)
		if owner_node and owner_node.is_in_group("player_car") and body != owner_node:
			GameState.add_mission_progress("hit_rivals", 1.0)
		deactivate()
