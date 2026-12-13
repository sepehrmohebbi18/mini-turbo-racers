extends Area3D

@export var boost_extra_speed: float = 16.0
@export var boost_duration: float = 1.25

var track_theme: String = ""

static var _theme_mats: Dictionary = {} # theme_id -> Array[StandardMaterial3D]
static var _theme_colors: Dictionary = {} # theme_id -> [col_dim, col_bright]
static var _last_anim_frame: Dictionary = {} # theme_id -> int
static var _pulse_t: Dictionary = {} # theme_id -> float


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var col_dim := Color(0.08, 0.72, 0.42)
	var col_bright := Color(0.34, 1.0, 0.68)
	match track_theme:
		"volcano":
			col_dim = Color(0.92, 0.34, 0.06)
			col_bright = Color(1.0, 0.84, 0.22)
		"mountain", "freezer":
			col_dim = Color(0.08, 0.64, 0.96)
			col_bright = Color(0.45, 0.96, 1.0)
		"beach":
			col_dim = Color(0.98, 0.52, 0.12)
			col_bright = Color(1.0, 0.92, 0.30)
		"neon":
			col_dim = Color(0.88, 0.12, 0.92)
			col_bright = Color(0.18, 0.98, 1.0)

	var mats: Array[StandardMaterial3D] = []
	if _theme_mats.has(track_theme):
		mats = _theme_mats[track_theme] as Array[StandardMaterial3D]
	else:
		_theme_colors[track_theme] = [col_dim, col_bright]
		for _i in range(3):
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = col_bright
			mat.emission_enabled = true
			mat.emission = col_bright
			mat.emission_energy_multiplier = 1.55
			mats.append(mat)
		_theme_mats[track_theme] = mats
		_pulse_t[track_theme] = 0.0

	var base_plate := get_node_or_null("BasePlate") as GeometryInstance3D
	if base_plate:
		base_plate.visibility_range_end = 150.0
	var idx := 0
	for cname in ["Chevron1", "Chevron2", "Chevron3"]:
		var chev := get_node_or_null(cname)
		if chev == null or idx >= mats.size():
			idx += 1
			continue
		var mat := mats[idx]
		for child in chev.get_children():
			if child is MeshInstance3D:
				var mi := child as MeshInstance3D
				mi.set_surface_override_material(0, mat)
				mi.visibility_range_end = 150.0
		idx += 1


func _process(delta: float) -> void:
	var frame := Engine.get_process_frames()
	if int(_last_anim_frame.get(track_theme, -1)) == frame:
		return
	_last_anim_frame[track_theme] = frame
	var t: float = float(_pulse_t.get(track_theme, 0.0)) + delta * 7.5
	_pulse_t[track_theme] = t
	var mats: Array = _theme_mats.get(track_theme, [])
	var cols: Array = _theme_colors.get(track_theme, [Color(0.08, 0.72, 0.42), Color(0.34, 1.0, 0.68)])
	var col_dim: Color = cols[0]
	var col_bright: Color = cols[1]
	for i in range(mats.size()):
		var wave := 0.5 + 0.5 * sin(t - float(i) * 1.45)
		var mat := mats[i] as StandardMaterial3D
		mat.albedo_color = col_dim.lerp(col_bright, wave)
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.95 + 1.25 * wave


func _on_body_entered(body: Node) -> void:
	if body.has_method("apply_boost_pad"):
		body.apply_boost_pad(boost_extra_speed, boost_duration)
