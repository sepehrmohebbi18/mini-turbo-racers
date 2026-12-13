extends Area3D

signal checkpoint_reached(index: int, respawn_pos: Vector3, respawn_basis: Basis)
signal ai_checkpoint_reached(index: int, ai_body: Node3D)

@export var checkpoint_index: int = 0
@export var is_finish_line: bool = false

@onready var arch_bar: MeshInstance3D = $ArchBar
@onready var post_l: MeshInstance3D = $PostL
@onready var post_r: MeshInstance3D = $PostR

var track_theme: String = ""
var _t: float = 0.0
var _anim_lights: Array[Dictionary] = []
var _sway_props: Array[Dictionary] = []

static var _shared_box: BoxMesh = null
static var _shared_sph: SphereMesh = null
static var _shared_mats: Dictionary = {}


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	apply_track_theme(track_theme)


func _process(delta: float) -> void:
	if _anim_lights.is_empty() and _sway_props.is_empty():
		return
	_t += delta
	for al in _anim_lights:
		var mat := al["mat"] as StandardMaterial3D
		if mat == null:
			continue
		var s := 0.5 + 0.5 * sin(_t * float(al["speed"]) + float(al["phase"]))
		mat.emission_energy_multiplier = lerpf(float(al["min_e"]), float(al["max_e"]), s)
	for sp in _sway_props:
		var nd := sp["node"] as Node3D
		if nd == null or not is_instance_valid(nd):
			continue
		var base_r: Vector3 = sp["base_rot"]
		nd.rotation = base_r + Vector3(0.0, sin(_t * float(sp["freq"]) + float(sp["phase"])) * float(sp["amp"]), 0.0)


func apply_track_theme(theme_id: String) -> void:
	track_theme = theme_id
	if not is_node_ready():
		return

	_anim_lights.clear()
	_sway_props.clear()

	var post_mat := StandardMaterial3D.new()
	var beam_mat := StandardMaterial3D.new()
	var light_col := Color(0.22, 0.88, 0.98)

	match track_theme:
		"volcano":
			post_mat.albedo_color = Color(0.15, 0.12, 0.13)
			post_mat.roughness = 0.72
			post_mat.metallic = 0.35
			beam_mat.albedo_color = Color(0.13, 0.11, 0.12)
			beam_mat.roughness = 0.62
			beam_mat.metallic = 0.52
			light_col = Color(1.0, 0.58, 0.12) if is_finish_line else Color(1.0, 0.38, 0.06)
		"forest":
			post_mat.albedo_color = Color(0.34, 0.22, 0.13)
			post_mat.roughness = 0.80
			beam_mat.albedo_color = Color(0.28, 0.19, 0.11)
			beam_mat.roughness = 0.76
			light_col = Color(1.0, 0.86, 0.22) if is_finish_line else Color(0.32, 0.92, 0.44)
		"mountain":
			post_mat.albedo_color = Color(0.34, 0.37, 0.43)
			post_mat.roughness = 0.68
			post_mat.metallic = 0.22
			beam_mat.albedo_color = Color(0.36, 0.24, 0.15)
			beam_mat.roughness = 0.72
			light_col = Color(1.0, 0.85, 0.18) if is_finish_line else Color(0.45, 0.85, 1.0)
		"beach":
			post_mat.albedo_color = Color(0.74, 0.54, 0.30)
			post_mat.roughness = 0.80
			beam_mat.albedo_color = Color(0.94, 0.44, 0.22)
			beam_mat.roughness = 0.48
			light_col = Color(1.0, 0.86, 0.22) if is_finish_line else Color(0.22, 0.92, 0.98)
		"freezer":
			post_mat.albedo_color = Color(0.56, 0.80, 0.96)
			post_mat.roughness = 0.18
			post_mat.clearcoat_enabled = true
			post_mat.clearcoat = 0.80
			beam_mat.albedo_color = Color(0.24, 0.48, 0.68)
			beam_mat.roughness = 0.26
			light_col = Color(0.38, 1.0, 0.78) if is_finish_line else Color(0.32, 0.90, 1.0)
		"neon":
			post_mat.albedo_color = Color(0.24, 0.30, 0.44)
			post_mat.roughness = 0.28
			post_mat.metallic = 0.58
			beam_mat.albedo_color = Color(0.18, 0.24, 0.38)
			beam_mat.roughness = 0.26
			beam_mat.metallic = 0.62
			light_col = Color(1.0, 0.22, 0.86) if is_finish_line else Color(0.16, 0.96, 1.0)
		_:
			post_mat.albedo_color = Color(0.92, 0.22, 0.24)
			post_mat.roughness = 0.24
			beam_mat.albedo_color = Color(0.16, 0.54, 0.96) if is_finish_line else Color(0.18, 0.26, 0.38)
			beam_mat.roughness = 0.26
			light_col = Color(1.0, 0.86, 0.16) if is_finish_line else Color(0.22, 0.88, 0.98)

	var is_neon := (track_theme == "neon")
	var is_volcano := (track_theme == "volcano")
	# Place slim gantry masts well outside road edges (6.38m) and completely clear of chase camera FOV on ALL tracks!
	# On Neon City Nights, anchor ultra-slim arch supports at the outer sidewalk/building line (18.2m) so they never intrude into screen edges.
	# On Molten Lava Cavern, anchor solid basalt posts directly on the outer edge of the volcanic roadbed deck (7.1m) so they never float over lava or vanish inside cavern walls.
	var post_x := 18.2 if is_neon else (7.1 if is_volcano else 13.8)
	var arch_y := 9.6 if is_neon else (8.8 if is_volcano else 9.4)
	var post_rad_scale := 0.18 if is_neon else (0.50 if is_volcano else 0.32)
	var vis_end := 0.0 if is_finish_line else 175.0
	if post_l:
		post_l.position.x = -post_x
		post_l.position.y = arch_y * 0.5
		post_l.scale = Vector3(post_rad_scale, arch_y / 8.0, post_rad_scale)
		post_l.set_surface_override_material(0, post_mat)
		post_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post_l.visibility_range_end = vis_end
	if post_r:
		post_r.position.x = post_x
		post_r.position.y = arch_y * 0.5
		post_r.scale = Vector3(post_rad_scale, arch_y / 8.0, post_rad_scale)
		post_r.set_surface_override_material(0, post_mat)
		post_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post_r.visibility_range_end = vis_end
	if arch_bar:
		arch_bar.position.y = arch_y
		arch_bar.scale = Vector3((post_x * 2.02) / 15.6, 0.44 if is_neon else 0.48, 0.48 if is_neon else 0.52)
		arch_bar.set_surface_override_material(0, beam_mat)
		arch_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arch_bar.visibility_range_end = vis_end

	var old_lights := get_node_or_null("GantryLights")
	if old_lights:
		old_lights.queue_free()
	var holder := Node3D.new()
	holder.name = "GantryLights"
	add_child(holder)

	var lmat := _make_emissive(light_col, 1.8)
	if _shared_box == null:
		_shared_box = BoxMesh.new()
	if _shared_sph == null:
		_shared_sph = SphereMesh.new()
		_shared_sph.radius = 0.24
		_shared_sph.height = 0.48
		_shared_sph.radial_segments = 8
		_shared_sph.rings = 4
	var box_m := _shared_box
	var sph_m := _shared_sph

	# Glowing horizontal accent strip along lower face of gantry
	var strip := MeshInstance3D.new()
	strip.mesh = box_m
	strip.scale = Vector3(post_x * 1.98, 0.14, 0.54)
	strip.position = Vector3(0.0, arch_y - 0.32, 0.0)
	strip.material_override = lmat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.visibility_range_end = vis_end
	holder.add_child(strip)

	# 5 glowing beacon lamps along the overhead gantry span
	var bi := 0
	var lamp_xs: Array = [-5.4, -2.7, 0.0, 2.7, 5.4] if is_volcano else [-8.0, -4.0, 0.0, 4.0, 8.0]
	for bx_v in lamp_xs:
		var bx: float = float(bx_v)
		var bmat := _make_emissive(light_col, 1.8) if is_finish_line else lmat
		for bz in [0.32, -0.32]:
			var lamp := MeshInstance3D.new()
			lamp.mesh = sph_m
			lamp.position = Vector3(bx, arch_y, bz)
			lamp.material_override = bmat
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp.visibility_range_end = vis_end
			holder.add_child(lamp)
		if is_finish_line:
			_anim_lights.append({"mat": bmat, "phase": float(bi) * 0.9, "speed": 4.2, "min_e": 0.65, "max_e": 2.3})
		bi += 1

	# Sleek overhead arch diagonal braces anchored high at outer building-edge masts on Neon (zero pillars near screen edges!)
	if is_neon:
		var trim_steel := _make_mat(Color(0.26, 0.34, 0.48), 0.32, 0.65)
		for sx_dir: float in [-1.0, 1.0]:
			var px: float = sx_dir * post_x
			_add_part(holder, box_m, Vector3(px - sx_dir * 1.6, arch_y - 0.85, 0.0), Vector3(3.4, 0.18, 0.28), trim_steel, Vector3(0.0, 0.0, sx_dir * 0.42))

	# Richly decorated unique Start/Finish Arch per track (mounted high overhead — never intruding at screen edges!)
	if is_finish_line:
		_build_start_finish_decor(holder, box_m, sph_m, post_x, arch_y)


func _build_start_finish_decor(holder: Node3D, box_m: BoxMesh, sph_m: SphereMesh, post_x: float, arch_y: float) -> void:
	match track_theme:
		"neon":
			# Neon City Nights: Sleek high overhead dual cyan & magenta truss & banner, ultra-slim outer masts clear of FOV
			var steel := _make_mat(Color(0.24, 0.30, 0.46), 0.30, 0.68)
			var cyan_m := _make_emissive(Color(0.16, 0.96, 1.0), 1.9)
			var mag_m := _make_emissive(Color(1.0, 0.22, 0.86), 1.9)
			var gold_m := _make_emissive(Color(1.0, 0.84, 0.24), 1.7)
			_anim_lights.append({"mat": cyan_m, "phase": 0.0, "speed": 3.2, "min_e": 1.1, "max_e": 2.2})
			_anim_lights.append({"mat": mag_m, "phase": PI, "speed": 3.2, "min_e": 1.1, "max_e": 2.2})
			_add_part(holder, box_m, Vector3(0.0, arch_y + 1.10, 0.0), Vector3(post_x * 2.02, 0.22, 0.52), steel)
			_add_part(holder, box_m, Vector3(0.0, arch_y + 1.30, 0.0), Vector3(post_x * 2.04, 0.10, 0.56), cyan_m)
			_add_part(holder, box_m, Vector3(0.0, arch_y + 0.56, 0.0), Vector3(10.8, 0.86, 0.32), steel)
			_add_part(holder, box_m, Vector3(0.0, arch_y + 0.56, 0.18), Vector3(10.2, 0.58, 0.06), mag_m)
			_add_part(holder, box_m, Vector3(0.0, arch_y + 0.56, -0.18), Vector3(10.2, 0.58, 0.06), mag_m)
			for sx_dir: float in [-1.0, 1.0]:
				var sx: float = sx_dir * post_x
				_add_part(holder, box_m, Vector3(sx, arch_y + 0.95, 0.0), Vector3(0.20, 1.3, 0.20), steel)
				_add_part(holder, box_m, Vector3(sx, arch_y + 1.75, 0.0), Vector3(0.18, 0.30, 0.18), gold_m)

		"forest":
			# Emerald Forest: High timber knee-braces, draped foliage vines & warm overhead lanterns
			var wood := _make_mat(Color(0.32, 0.20, 0.11), 0.82)
			var leaf := _make_mat(Color(0.14, 0.54, 0.18), 0.78)
			var lant_m := _make_emissive(Color(1.0, 0.78, 0.24), 2.0)
			_anim_lights.append({"mat": lant_m, "phase": 0.4, "speed": 2.4, "min_e": 1.3, "max_e": 2.3})
			for sx in [-1.0, 1.0]:
				_add_part(holder, box_m, Vector3(sx * (post_x - 0.95), arch_y - 0.75, 0.0), Vector3(0.22, 1.8, 0.22), wood, Vector3(0, 0, sx * 0.72))
			for vx in [-8.4, -5.0, -1.6, 1.8, 5.2, 8.4]:
				_add_part(holder, sph_m, Vector3(vx, arch_y + 0.45 + absf(sin(vx)) * 0.26, 0.24), Vector3(2.2, 0.95, 1.1), leaf)
			for lx in [-6.0, 6.0]:
				var piv := Node3D.new()
				piv.position = Vector3(lx, arch_y - 0.35, 0.28)
				holder.add_child(piv)
				_add_part(piv, box_m, Vector3(0.0, -0.18, 0.0), Vector3(0.06, 0.36, 0.06), wood)
				_add_part(piv, box_m, Vector3(0.0, -0.48, 0.0), Vector3(0.34, 0.44, 0.34), lant_m)
				_sway_props.append({"node": piv, "base_rot": Vector3.ZERO, "amp": 0.12, "freq": 2.2, "phase": lx})

		"mountain":
			# Alpine Mountain Pass: High pitched timber lodge gable & fluttering flags (no bulky lower plinths)
			var stone := _make_mat(Color(0.46, 0.50, 0.56), 0.84)
			var timber := _make_mat(Color(0.38, 0.24, 0.14), 0.76)
			for sx in [-1.0, 1.0]:
				_add_part(holder, box_m, Vector3(sx * 4.8, arch_y + 0.95, 0.0), Vector3(10.4, 0.32, 0.78), timber, Vector3(0, 0, -sx * 0.16))
			var fcols := [Color(0.95, 0.22, 0.24), Color(1.0, 0.82, 0.16), Color(0.18, 0.74, 0.98)]
			for fi in range(5):
				var fx := -7.2 + float(fi) * 3.6
				var piv := Node3D.new()
				piv.position = Vector3(fx, arch_y + 0.7 + (1.0 - absf(fx) / 8.5) * 1.0, 0.0)
				holder.add_child(piv)
				_add_part(piv, box_m, Vector3(0.0, 0.65, 0.0), Vector3(0.08, 1.3, 0.08), stone)
				_add_part(piv, box_m, Vector3(0.55, 1.05, 0.0), Vector3(1.05, 0.50, 0.06), _make_mat(fcols[fi % 3], 0.55))
				_sway_props.append({"node": piv, "base_rot": Vector3.ZERO, "amp": 0.28, "freq": 4.0, "phase": float(fi) * 0.8})

		"volcano":
			# Molten Lava Cavern: Slim outer basalt masts + magma crystal crown mounted overhead
			var basalt := _make_mat(Color(0.18, 0.12, 0.13), 0.86)
			var magma := _make_emissive(Color(1.0, 0.40, 0.06), 1.9)
			var cry_m := CylinderMesh.new()
			cry_m.top_radius = 0.04
			cry_m.bottom_radius = 0.42
			cry_m.height = 2.1
			cry_m.radial_segments = 5
			_anim_lights.append({"mat": magma, "phase": 0.0, "speed": 2.6, "min_e": 1.1, "max_e": 2.2})
			for sx in [-1.0, 1.0]:
				_add_part(holder, cry_m, Vector3(sx * 6.8, arch_y + 0.95, 0.0), Vector3(0.85, 0.95, 0.85), magma, Vector3(0, 0, -sx * 0.24))
				_add_part(holder, cry_m, Vector3(sx * 4.2, arch_y + 0.75, 0.14), Vector3(0.68, 0.78, 0.68), basalt, Vector3(0.10, 0, -sx * 0.16))
			_add_part(holder, cry_m, Vector3(0.0, arch_y + 1.05, 0.0), Vector3(0.90, 1.0, 0.90), magma)

		"beach":
			# Sandy Beach: High tiki thatch roof overhang (no low inward-protruding surfboards)
			var thatch := _make_mat(Color(0.84, 0.68, 0.32), 0.86)
			var sb1 := _make_mat(Color(0.16, 0.86, 0.96), 0.18)
			var sb2 := _make_mat(Color(1.0, 0.36, 0.56), 0.18)
			_add_part(holder, box_m, Vector3(0.0, arch_y + 0.55, 0.0), Vector3(post_x * 2.02, 0.42, 1.45), thatch)
			_add_part(holder, box_m, Vector3(0.0, arch_y + 0.95, 0.0), Vector3(post_x * 1.76, 0.38, 1.15), thatch)
			_add_part(holder, sph_m, Vector3(-4.2, arch_y + 1.35, 0.0), Vector3(1.9, 0.42, 0.18), sb1, Vector3(0, 0, 0.16))
			_add_part(holder, sph_m, Vector3(4.2, arch_y + 1.35, 0.0), Vector3(1.9, 0.42, 0.18), sb2, Vector3(0, 0, -0.16))

		"freezer":
			# Frostbite Circuit: Faceted ice-crystal spires & glowing aurora arch crest overhead
			var ice_m := _make_mat(Color(0.68, 0.90, 1.0), 0.14)
			ice_m.clearcoat_enabled = true
			ice_m.clearcoat = 0.90
			var aur_m := _make_emissive(Color(0.28, 1.0, 0.78), 1.80)
			_anim_lights.append({"mat": aur_m, "phase": 0.0, "speed": 2.0, "min_e": 1.1, "max_e": 2.3})
			var cry_m := CylinderMesh.new()
			cry_m.top_radius = 0.04
			cry_m.bottom_radius = 0.48
			cry_m.height = 2.4
			cry_m.radial_segments = 6
			for sx in [-1.0, 1.0]:
				_add_part(holder, cry_m, Vector3(sx * (post_x - 1.0), arch_y + 1.0, 0.0), Vector3(0.88, 0.96, 0.88), ice_m, Vector3(0, 0, -sx * 0.20))
				_add_part(holder, cry_m, Vector3(sx * 5.8, arch_y + 0.78, 0.0), Vector3(0.72, 0.82, 0.72), ice_m, Vector3(0, 0, -sx * 0.12))
			_add_part(holder, box_m, Vector3(0.0, arch_y + 0.85, 0.0), Vector3(19.6, 0.38, 0.32), aur_m)

		_:
			# Giant Kids' Bedroom: Colorful interlocking toy bricks with round studs & golden star crest
			var bcols := [Color(0.95, 0.22, 0.22), Color(1.0, 0.82, 0.12), Color(0.18, 0.76, 0.34), Color(0.18, 0.56, 0.98)]
			var stud_m := CylinderMesh.new()
			stud_m.top_radius = 0.38
			stud_m.bottom_radius = 0.38
			stud_m.height = 0.32
			stud_m.radial_segments = 10
			for bi in range(8):
				var bx := -8.4 + float(bi) * 2.4
				var bmat := _make_mat(bcols[bi % 4], 0.22)
				_add_part(holder, box_m, Vector3(bx, arch_y + 0.62, 0.0), Vector3(2.32, 0.84, 1.02), bmat)
				_add_part(holder, stud_m, Vector3(bx - 0.55, arch_y + 1.18, 0.0), Vector3.ONE, bmat)
				_add_part(holder, stud_m, Vector3(bx + 0.55, arch_y + 1.18, 0.0), Vector3.ONE, bmat)
			var star_m := _make_emissive(Color(1.0, 0.88, 0.20), 1.6)
			_add_part(holder, sph_m, Vector3(0.0, arch_y + 2.0, 0.0), Vector3(1.6, 1.6, 0.50), star_m)


func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, scl: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_mat(col: Color, rough: float, met: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	return m


func _make_emissive(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.14
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player_car"):
		checkpoint_reached.emit(checkpoint_index, global_position, global_transform.basis)
	elif body.is_in_group("ai_car") and body is Node3D:
		ai_checkpoint_reached.emit(checkpoint_index, body as Node3D)
