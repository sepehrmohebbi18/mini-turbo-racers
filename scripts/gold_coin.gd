extends Area3D

signal coin_collected(amount: int)

@export var coin_value: int = 10
@onready var mesh: Node3D = $CoinMesh

var _collected: bool = false
var _base_pos: Vector3 = Vector3.ZERO
var _t: float = 0.0


func _ready() -> void:
	_base_pos = global_position
	_t = randf() * TAU
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _collected:
		return
	_t += delta
	if mesh:
		mesh.rotate_y(delta * 3.0)
		mesh.position.y = 0.85 + sin(_t * 3.2) * 0.16

	# Coin Magnet ability pull!
	if GameState.has_equipped_ability("coin_magnet"):
		var lv := GameState.get_ability_level("coin_magnet")
		var pull_radius := 9.0 + float(lv - 1) * 3.5
		var players := get_tree().get_nodes_in_group("player_car")
		if players.size() > 0 and players[0] is Node3D:
			var p := players[0] as Node3D
			var dist := global_position.distance_to(p.global_position)
			if dist < pull_radius:
				global_position = global_position.lerp(p.global_position + Vector3.UP * 0.6, delta * 9.5)


func _on_body_entered(body: Node) -> void:
	if _collected:
		return
	if body.is_in_group("player_car"):
		_collected = true
		visible = false
		set_deferred("monitoring", false)
		AudioManager.play_sfx("coin", randf_range(0.95, 1.12), -5.0)
		coin_collected.emit(coin_value)
		get_tree().create_timer(10.0).timeout.connect(_respawn)


func _respawn() -> void:
	if not is_inside_tree():
		return
	_collected = false
	global_position = _base_pos
	visible = true
	monitoring = true
