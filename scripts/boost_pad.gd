extends Area3D

@export var boost_extra_speed: float = 16.0
@export var boost_duration: float = 1.25

var track_theme: String = ""
var _pulse_t: float = 0.0
var _chevron_mats: Array[StandardMaterial3D] = []
var _col_dim: Color = Color(0.06, 0.68, 0.52)
var _col_bright: Color = Color(0.32, 1.0, 0.85)


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	match track_theme:
		"volcano":
			_col_dim = Color(0.92, 0.34, 0.06)
			_col_bright = Color(1.0, 0.84, 0.22)
		"mountain", "freezer":
			_col_dim = Color(0.08, 0.64, 0.96)
			_col_bright = Color(0.45, 0.96, 1.0)
		"beach":
			_col_dim = Color(0.98, 0.52, 0.12)
			_col_bright = Color(1.0, 0.92, 0.30)
		"neon":
			_col_dim = Color(0.88, 0.12, 0.92)
			_col_bright = Color(0.18, 0.98, 1.0)
		_:
			_col_dim = Color(0.08, 0.72, 0.42)
			_col_bright = Color(0.34, 1.0, 0.68)

	for cname in ["Chevron1", "Chevron2", "Chevron3"]:
		var chev := get_node_or_null(cname)
		if chev == null:
			continue
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = _col_bright
		mat.emission_enabled = true
		mat.emission = _col_bright
		mat.emission_energy_multiplier = 1.55
		for child in chev.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).set_surface_override_material(0, mat)
		_chevron_mats.append(mat)


func _process(delta: float) -> void:
	_pulse_t += delta * 7.5
	for i in range(_chevron_mats.size()):
		# Sequential forward-flowing chevron pulse along driving direction (-Z)
		var wave := 0.5 + 0.5 * sin(_pulse_t - float(i) * 1.45)
		var mat := _chevron_mats[i]
		mat.albedo_color = _col_dim.lerp(_col_bright, wave)
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.95 + 1.25 * wave


func _on_body_entered(body: Node) -> void:
	if body.has_method("apply_boost_pad"):
		body.apply_boost_pad(boost_extra_speed, boost_duration)
