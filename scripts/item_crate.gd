extends Area3D

signal crate_picked(picker: Node)

@onready var visual: Node3D = $CrateVisual

var _available: bool = true
var _t: float = 0.0


func _ready() -> void:
	_t = randf() * TAU
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if not _available:
		return
	_t += delta
	if visual:
		visual.rotate_y(delta * 2.1)
		visual.position.y = 0.76 + sin(_t * 2.8) * 0.12


func _on_body_entered(body: Node) -> void:
	if not _available:
		return
	if body.is_in_group("player_car") or body.is_in_group("ai_car"):
		_available = false
		visible = false
		set_deferred("monitoring", false)
		if body.is_in_group("player_car"):
			AudioManager.play_sfx("crate", randf_range(0.95, 1.08), -3.0)
		crate_picked.emit(body)
		get_tree().create_timer(5.0).timeout.connect(_respawn)


func _respawn() -> void:
	if not is_inside_tree():
		return
	_available = true
	visible = true
	monitoring = true
