extends Area3D

signal coin_collected(amount: int)

@export var coin_value: int = 10
@onready var mesh: Node3D = $CoinMesh

var _collected: bool = false
var _base_pos: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _player: Node3D = null
var _has_magnet: bool = false
var _pull_rad_sq: float = 81.0


func _ready() -> void:
	_base_pos = global_position
	_t = randf() * TAU
	body_entered.connect(_on_body_entered)
	_has_magnet = GameState.has_equipped_ability("coin_magnet")
	if _has_magnet:
		var lv := GameState.get_ability_level("coin_magnet")
		var r := 9.0 + float(lv - 1) * 3.5
		_pull_rad_sq = r * r
	_setup_visual_culling(mesh)


func _setup_visual_culling(node: Node) -> void:
	if node == null:
		return
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = 120.0
	for c in node.get_children():
		_setup_visual_culling(c)


func _process(delta: float) -> void:
	if _collected:
		return
	if _player == null or not is_instance_valid(_player):
		var players := get_tree().get_nodes_in_group("player_car")
		if players.size() > 0 and players[0] is Node3D:
			_player = players[0] as Node3D

	var dist_sq := 0.0
	if _player != null:
		dist_sq = global_position.distance_squared_to(_player.global_position)
		if dist_sq > 9025.0: # >95m away: skip off-screen spin updates
			return

	_t += delta
	if mesh:
		mesh.rotate_y(delta * 3.0)
		mesh.position.y = 0.85 + sin(_t * 3.2) * 0.16

	# Coin Magnet ability pull!
	if _has_magnet and _player != null and dist_sq < _pull_rad_sq:
		global_position = global_position.lerp(_player.global_position + Vector3.UP * 0.6, minf(1.0, delta * 9.5))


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
