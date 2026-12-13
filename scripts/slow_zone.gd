extends Area3D

static var _cached_mats: Dictionary = {}

var track_theme: String = ""


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if track_theme != "":
		_apply_theme_now()


func apply_track_theme(theme_id: String) -> void:
	track_theme = theme_id
	if not is_node_ready():
		return
	_apply_theme_now()


func _apply_theme_now() -> void:
	if track_theme == "neon":
		_build_neon_wet_asphalt_patch()
		return
	var mat: Material = _get_theme_mat(track_theme)
	if mat:
		for child in get_children():
			if child is MeshInstance3D:
				var mi := child as MeshInstance3D
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_neon_wet_asphalt_patch() -> void:
	# Hide default brown mud-puddle meshes completely on Neon City Nights
	for child in get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).visible = false

	var existing := get_node_or_null("NeonWetPatch")
	if existing:
		existing.queue_free()

	var holder := Node3D.new()
	holder.name = "NeonWetPatch"
	add_child(holder)

	var wet_mat := _get_neon_mat("neon_wet_asphalt")
	var cyan_refl := _get_neon_mat("neon_refl_cyan")
	var mag_refl := _get_neon_mat("neon_refl_mag")
	var paint_mat := _get_neon_mat("neon_road_mark")

	# Flush dark glossy wet asphalt sheen (no mud/dirt blobs)
	var sheen := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(5.6, 0.018, 7.2)
	sheen.mesh = sm
	sheen.position = Vector3(0.0, 0.011, 0.0)
	sheen.material_override = wet_mat
	sheen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(sheen)

	# Shimmering cyan & magenta neon reflection streaks on the wet pavement
	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.42, 0.008, 5.4)
	for sx: float in [-1.55, 1.55]:
		var st := MeshInstance3D.new()
		st.mesh = streak_mesh
		st.position = Vector3(sx, 0.022, 0.0)
		st.material_override = cyan_refl if sx > 0.0 else mag_refl
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(st)

	# Subtle center neon shimmer band
	var mid_st := MeshInstance3D.new()
	var mid_bm := BoxMesh.new()
	mid_bm.size = Vector3(0.28, 0.008, 4.2)
	mid_st.mesh = mid_bm
	mid_st.position = Vector3(0.0, 0.022, 0.0)
	mid_st.material_override = cyan_refl
	mid_st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mid_st)

	# Crisp painted road hazard markings bordering the wet asphalt zone
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.18, 0.008, 1.35)
	for sx: float in [-2.55, 2.55]:
		for sz: float in [-2.3, 0.0, 2.3]:
			var dash := MeshInstance3D.new()
			dash.mesh = dash_mesh
			dash.position = Vector3(sx, 0.022, sz)
			dash.material_override = paint_mat
			dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(dash)


static func _get_neon_mat(key: String) -> StandardMaterial3D:
	if _cached_mats.has(key):
		return _cached_mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	match key:
		"neon_wet_asphalt":
			m.albedo_color = Color(0.05, 0.07, 0.13)
			m.roughness = 0.06
			m.metallic = 0.42
			m.clearcoat_enabled = true
			m.clearcoat = 0.96
			m.clearcoat_roughness = 0.05
			m.emission_enabled = true
			m.emission = Color(0.06, 0.12, 0.24)
			m.emission_energy_multiplier = 0.28
		"neon_refl_cyan":
			m.albedo_color = Color(0.16, 0.88, 1.0)
			m.roughness = 0.08
			m.metallic = 0.25
			m.clearcoat_enabled = true
			m.clearcoat = 0.90
			m.emission_enabled = true
			m.emission = Color(0.14, 0.86, 1.0)
			m.emission_energy_multiplier = 0.95
		"neon_refl_mag":
			m.albedo_color = Color(0.26, 0.62, 1.0)
			m.roughness = 0.08
			m.metallic = 0.25
			m.clearcoat_enabled = true
			m.clearcoat = 0.90
			m.emission_enabled = true
			m.emission = Color(0.22, 0.56, 0.98)
			m.emission_energy_multiplier = 0.65
		"neon_road_mark":
			m.albedo_color = Color(0.86, 0.90, 0.96)
			m.roughness = 0.36
			m.emission_enabled = true
			m.emission = Color(0.70, 0.78, 0.92)
			m.emission_energy_multiplier = 0.22
	_cached_mats[key] = m
	return m


static func _get_theme_mat(theme_id: String) -> Material:
	if theme_id == "volcano":
		return TrackEnvironmentBuilder.get_shared_lava_material()
	if _cached_mats.has(theme_id):
		return _cached_mats[theme_id]
	var mat: Material = null
	match theme_id:
		"mountain":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.76, 0.88, 0.96)
			m.roughness = 0.22
			mat = m
		"forest":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.24, 0.20, 0.13)
			m.roughness = 0.65
			mat = m
		"beach":
			# Deep wet golden tide-sand / shallow tidal puddle (no mud!)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.84, 0.68, 0.36)
			m.roughness = 0.28
			m.clearcoat_enabled = true
			m.clearcoat = 0.55
			mat = m
		"freezer":
			# Frosted glacial ice sheet / snowdrift patch (no mud!)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.76, 0.94, 1.0)
			m.roughness = 0.12
			m.clearcoat_enabled = true
			m.clearcoat = 0.85
			m.emission_enabled = true
			m.emission = Color(0.26, 0.58, 0.82)
			m.emission_energy_multiplier = 0.22
			mat = m
	if mat:
		_cached_mats[theme_id] = mat
	return mat


func _on_body_entered(body: Node) -> void:
	if body.has_method("set_in_slow_zone"):
		body.set_in_slow_zone(true)


func _on_body_exited(body: Node) -> void:
	if body.has_method("set_in_slow_zone"):
		body.set_in_slow_zone(false)
