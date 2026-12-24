class_name TrackEnvironmentBuilder
extends RefCounted

const PBR := preload("res://scripts/pbr_material_factory.gd")

const TEX_FOREST_GRASS := "res://assets/textures/ground_forest_grass.png"
const TEX_MOUNTAIN_GROUND := "res://assets/textures/ground_mountain_snow_rock.png"
const TEX_MOUNTAIN_CLIFF := "res://assets/textures/cliff_mountain_rock.png"
const TEX_CAVERN_WALL := "res://assets/textures/cavern_basalt_wall.png"
const TEX_WOOD_PLANKS := "res://assets/textures/wood_planks.png"
const TEX_MOLTEN_LAVA := "res://assets/textures/molten_lava.png"
const TEX_BEACH_SAND := "res://assets/textures/ground_beach_sand.jpg"
const TEX_BEACH_OCEAN := "res://assets/textures/ground_beach_ocean.jpg"
const TEX_FROST_SNOW := "res://assets/textures/ground_frost_snow.jpg"
const TEX_NEON_BRICK := "res://assets/textures/neon_brick.jpg"
const TEX_NEON_CONCRETE := "res://assets/textures/neon_concrete.jpg"
const TEX_NEON_METAL := "res://assets/textures/neon_metal.jpg"
const TEX_NEON_WINDOW_LIT := "res://assets/textures/neon_window_lit.jpg"
const TEX_NEON_SIGNS := "res://assets/textures/neon_signs.jpg"
const TEX_NEON_SIDEWALK := "res://assets/textures/neon_sidewalk_pavers.png"
const SHADER_MOLTEN_LAVA := "res://assets/shaders/molten_lava.gdshader"

const NEON_BLDG_GLBS := [
	{"path": "res://assets/models/neon_bldg_brick_apt.glb", "w": 15.2, "d": 13.2, "awning": Color(0.68, 0.16, 0.22), "accent": Color(1.0, 0.72, 0.18)},
	{"path": "res://assets/models/neon_bldg_deco_tower.glb", "w": 16.9, "d": 14.9, "awning": Color(0.14, 0.34, 0.56), "accent": Color(0.16, 0.94, 1.0)},
	{"path": "res://assets/models/neon_bldg_glass_office.glb", "w": 16.4, "d": 14.4, "awning": Color(0.16, 0.44, 0.48), "accent": Color(0.32, 0.82, 1.0)},
	{"path": "res://assets/models/neon_bldg_arcade_block.glb", "w": 17.4, "d": 13.9, "awning": Color(0.54, 0.14, 0.48), "accent": Color(1.0, 0.20, 0.84)},
	{"path": "res://assets/models/neon_bldg_shop_row.glb", "w": 11.2, "d": 12.5, "awning": Color(0.18, 0.48, 0.32), "accent": Color(1.0, 0.46, 0.18)},
]
const NEON_SKYLINE_GLB := "res://assets/models/neon_bldg_skyline.glb"

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _shared_lava_mat: Material = null
static var _active_shortcut_skips: Dictionary = {}
static var _active_shortcut_pts: Array[Vector3] = []


static func set_active_shortcut_skips(skips: Dictionary) -> void:
	_active_shortcut_skips = skips


static func set_active_shortcut_data(skips: Dictionary, pts: Array[Vector3]) -> void:
	_active_shortcut_skips = skips
	_active_shortcut_pts = pts


static func is_shortcut_gap_at(seg_idx: int, side: float) -> bool:
	return _is_shortcut_gap(seg_idx, side)


static func min_shortcut_clearance_xz(pos: Vector3) -> float:
	if _active_shortcut_pts.is_empty():
		return 9999.0
	return _min_pts_clearance_xz(pos, _active_shortcut_pts)


static func _is_shortcut_gap(seg_idx: int, side: float) -> bool:
	if _active_shortcut_skips.is_empty():
		return false
	var s_int := 1 if side >= 0.0 else -1
	return _active_shortcut_skips.has("%d_%d" % [seg_idx, s_int])


static func _add_scenic_horizon_ring(root: Node3D, center: Vector3, theme_id: String, y_pos: float = 34.0, radius: float = 285.0, height: float = 115.0, tint: Color = Color(0.88, 0.90, 0.94, 0.92)) -> void:
	var ref_path := "res://assets/textures/nano_banana/ref_%s.jpg" % theme_id
	var mirror_key := "horizon_mirror_" + theme_id
	var tex: Texture2D = null
	if _tex_cache.has(mirror_key):
		tex = _tex_cache[mirror_key] as Texture2D
	else:
		var abs_path := ProjectSettings.globalize_path(ref_path)
		if FileAccess.file_exists(abs_path):
			var src := Image.load_from_file(abs_path)
			if src != null and not src.is_empty():
				src.resize(512, 288, Image.INTERPOLATE_BILINEAR)
				var flipped := src.duplicate() as Image
				flipped.flip_x()
				var seam_free := Image.create(1024, 288, false, src.get_format())
				seam_free.blit_rect(src, Rect2i(0, 0, 512, 288), Vector2i(0, 0))
				seam_free.blit_rect(flipped, Rect2i(0, 0, 512, 288), Vector2i(512, 0))
				seam_free.generate_mipmaps()
				tex = ImageTexture.create_from_image(seam_free)
		_tex_cache[mirror_key] = tex
	if tex == null:
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 48
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.uv1_scale = Vector3(2.0, 1.0, 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "NanoBananaHorizonRing"
	mi.mesh = cyl
	mi.position = center + Vector3(0.0, y_pos, 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	_tex_cache[path] = tex
	return tex


static func get_shared_lava_material() -> Material:
	if _shared_lava_mat == null:
		var sh: Shader = null
		if ResourceLoader.exists(SHADER_MOLTEN_LAVA):
			var res := ResourceLoader.load(SHADER_MOLTEN_LAVA)
			if res is Shader:
				sh = res as Shader
		var lava_tex := _load_tex(TEX_MOLTEN_LAVA)
		if sh != null and lava_tex != null:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("lava_tex", lava_tex)
			sm.set_shader_parameter("time_scale", 0.045)
			sm.set_shader_parameter("pattern_scale", 0.028)
			_shared_lava_mat = sm
		else:
			var fb := StandardMaterial3D.new()
			fb.albedo_color = Color(0.95, 0.30, 0.06)
			fb.emission_enabled = true
			fb.emission = Color(1.0, 0.38, 0.08)
			fb.emission_energy_multiplier = 1.6
			fb.roughness = 0.45
			_shared_lava_mat = fb
	return _shared_lava_mat


static func hide_road_rail_visuals(road_inst: Node) -> void:
	if road_inst == null:
		return
	for child in road_inst.find_children("TrackRails*", "VisualInstance3D", true, false):
		var vi := child as VisualInstance3D
		if vi:
			vi.visible = false


static func _disable_shadows_recursive(node: Node) -> void:
	if node == null:
		return
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


static func _make_tex_mat(key: String, tex_or_path: Variant, tint: Color, roughness: float, uv_tile: float, metallic: float = 0.0, emission_col: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var tex: Texture2D = null
	if tex_or_path is Texture2D:
		tex = tex_or_path as Texture2D
	elif tex_or_path is String:
		tex = _load_tex(tex_or_path as String)
	var m := StandardMaterial3D.new()
	if tex != null:
		m.albedo_texture = tex
		if not OS.has_feature("web"):
			PBR.apply_pbr_detail(m, tex, key, 2.2, 0.72, 0.55)
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metallic
	m.uv1_scale = Vector3(uv_tile, uv_tile, uv_tile)
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_col
		m.emission_energy_multiplier = emission_energy
	_mat_cache[key] = m
	return m


static func _make_color_mat(key: String, col: Color, roughness: float = 0.85, metallic: float = 0.0, emission_col: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_col
		m.emission_energy_multiplier = emission_energy
	_mat_cache[key] = m
	return m


static func _get_mesh(key: String) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m: Mesh = null
	match key:
		"box_1":
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE
			m = bm
		"cyl_trunk":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.35
			cm.bottom_radius = 0.55
			cm.height = 1.0
			cm.radial_segments = 6
			cm.rings = 1
			m = cm
		"cone_6":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.07
			cm.bottom_radius = 1.0
			cm.height = 1.0
			cm.radial_segments = 6
			cm.rings = 1
			m = cm
		"cone_traffic":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05
			cm.bottom_radius = 0.24
			cm.height = 1.0
			cm.radial_segments = 12
			cm.rings = 1
			m = cm
		"cone_collar":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.132
			cm.bottom_radius = 0.184
			cm.height = 0.28
			cm.radial_segments = 12
			cm.rings = 1
			m = cm
		"cone_stal":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.14
			cm.bottom_radius = 1.0
			cm.height = 1.0
			cm.radial_segments = 6
			cm.rings = 1
			m = cm
		"pillar_6":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.65
			cm.bottom_radius = 1.0
			cm.height = 1.0
			cm.radial_segments = 6
			cm.rings = 1
			m = cm
		"crystal_5":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.02
			cm.bottom_radius = 0.6
			cm.height = 1.0
			cm.radial_segments = 5
			cm.rings = 1
			m = cm
		"sphere_6x4":
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 6
			sm.rings = 4
			m = sm
		"rock_6x4":
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 1.6
			sm.radial_segments = 6
			sm.rings = 4
			m = sm
		"cloud_8x5":
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 1.1
			sm.radial_segments = 8
			sm.rings = 5
			m = sm
		"plane_1":
			var pl := PlaneMesh.new()
			pl.size = Vector2.ONE
			pl.orientation = PlaneMesh.FACE_Z
			m = pl
		"disc_puddle":
			var pm := CylinderMesh.new()
			pm.top_radius = 0.5
			pm.bottom_radius = 0.5
			pm.height = 1.0
			pm.radial_segments = 14
			pm.rings = 1
			m = pm
		"disc_380":
			var dm := CylinderMesh.new()
			dm.top_radius = 480.0
			dm.bottom_radius = 480.0
			dm.height = 1.0
			dm.radial_segments = 24
			dm.rings = 1
			m = dm
		"dome_240":
			var sp := SphereMesh.new()
			sp.radius = 330.0
			sp.height = 240.0
			sp.radial_segments = 16
			sp.rings = 10
			sp.flip_faces = true
			m = sp
		"pine_bough_tier":
			m = _build_sculpted_pine_tier_mesh(false)
		"pine_snow_cap":
			m = _build_sculpted_pine_tier_mesh(true)
	if m:
		_mesh_cache[key] = m
	return m


static func _build_sculpted_pine_tier_mesh(is_snow_cap: bool) -> ArrayMesh:
	# Builds a detailed 8-lobe scalloped evergreen bough tier (or matching draped snow mantle)
	# Centered vertically from y=-0.5 to y=+0.5, unit radius ~1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var lobes := 8
	var segs := lobes * 2 # Alternating outer branch tips and inner notches
	var top_y := 0.50 if not is_snow_cap else 0.54
	var mid_y := 0.04 if not is_snow_cap else 0.14
	var bot_y := -0.48 if not is_snow_cap else -0.18
	var mid_r_outer := 0.62 if not is_snow_cap else 0.66
	var mid_r_inner := 0.44 if not is_snow_cap else 0.48
	var bot_r_outer := 1.04 if not is_snow_cap else 0.96
	var bot_r_inner := 0.64 if not is_snow_cap else 0.60

	var apex := Vector3(0.0, top_y, 0.0)
	var mid_ring: Array[Vector3] = []
	var bot_ring: Array[Vector3] = []
	for i in range(segs):
		var ang := (float(i) / float(segs)) * TAU
		var is_tip := (i % 2 == 0)
		var mr := mid_r_outer if is_tip else mid_r_inner
		var br := bot_r_outer if is_tip else bot_r_inner
		var droop := -0.10 if (is_tip and not is_snow_cap) else (-0.05 if is_tip else 0.03)
		mid_ring.append(Vector3(cos(ang) * mr, mid_y + droop * 0.35, sin(ang) * mr))
		bot_ring.append(Vector3(cos(ang) * br, bot_y + droop, sin(ang) * br))

	var base_center := Vector3(0.0, bot_y + 0.12, 0.0)
	for i in range(segs):
		var j := (i + 1) % segs
		# Upper sloped facets (apex -> mid_ring)
		st.add_vertex(apex)
		st.add_vertex(mid_ring[j])
		st.add_vertex(mid_ring[i])
		# Lower ruffled branch skirt (mid_ring -> bot_ring)
		st.add_vertex(mid_ring[i])
		st.add_vertex(mid_ring[j])
		st.add_vertex(bot_ring[j])
		st.add_vertex(mid_ring[i])
		st.add_vertex(bot_ring[j])
		st.add_vertex(bot_ring[i])
		# Underside cap for evergreen boughs so upward-angled camera never sees hollow cones
		if not is_snow_cap:
			st.add_vertex(base_center)
			st.add_vertex(bot_ring[i])
			st.add_vertex(bot_ring[j])

	st.generate_normals()
	return st.commit()


static func _build_snowcapped_mountain_mesh(rock_mat: Material, snow_mat: Material) -> ArrayMesh:
	# Unified 10-sided sculpted alpine mountain peak with integrated jagged snow cap.
	# Surface 0 (rock) and Surface 1 (snow) share the EXACT snowline vertices so the snow cap
	# sits directly on and blends seamlessly with the mountain slope — zero floating or overhang.
	# Spans local y = -0.5 (base) to y = +0.5 (summit), unit base radius ~1.0.
	var segs := 10
	var base_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	var snow_ring: Array[Vector3] = []
	var upper_ring: Array[Vector3] = []
	var snow_y_vals: Array[float] = []

	for i in range(segs):
		var ang := (float(i) / float(segs)) * TAU
		var ridge := 1.0 + 0.12 * sin(ang * 3.0 + 0.4) + 0.06 * cos(ang * 5.0 - 0.7)
		var r0 := 1.0 * ridge
		var y1 := -0.06
		var r1 := r0 * (0.5 - y1) * 0.96 + 0.04
		# Natural jagged snowline between y = +0.08 and y = +0.20
		var sy := 0.13 + 0.055 * sin(ang * 3.0 + 1.1) + 0.025 * cos(ang * 5.0)
		var r2 := r0 * (0.5 - sy) * 0.96 + 0.04
		var y3 := 0.35
		var r3 := r0 * (0.5 - y3) * 0.96 + 0.04
		base_ring.append(Vector3(cos(ang) * r0, -0.50, sin(ang) * r0))
		mid_ring.append(Vector3(cos(ang) * r1, y1, sin(ang) * r1))
		snow_ring.append(Vector3(cos(ang) * r2, sy, sin(ang) * r2))
		upper_ring.append(Vector3(cos(ang) * r3, y3, sin(ang) * r3))
		snow_y_vals.append(sy)

	var apex := Vector3(0.0, 0.50, 0.0)
	var mesh := ArrayMesh.new()

	# Surface 0: Craggy rock lower & mid slopes (base_ring -> mid_ring -> snow_ring)
	var st_rock := SurfaceTool.new()
	st_rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var j := (i + 1) % segs
		var u0 := (float(i) / float(segs)) * 2.0
		var u1 := (float(i + 1) / float(segs)) * 2.0
		# Lower quad: mid -> base (clockwise from outside)
		st_rock.set_uv(Vector2(u0, 0.44)); st_rock.add_vertex(mid_ring[i])
		st_rock.set_uv(Vector2(u1, 0.44)); st_rock.add_vertex(mid_ring[j])
		st_rock.set_uv(Vector2(u1, 0.0)); st_rock.add_vertex(base_ring[j])
		st_rock.set_uv(Vector2(u0, 0.44)); st_rock.add_vertex(mid_ring[i])
		st_rock.set_uv(Vector2(u1, 0.0)); st_rock.add_vertex(base_ring[j])
		st_rock.set_uv(Vector2(u0, 0.0)); st_rock.add_vertex(base_ring[i])
		# Mid quad: snowline -> mid (clockwise from outside)
		var v_si := snow_y_vals[i] + 0.5
		var v_sj := snow_y_vals[j] + 0.5
		st_rock.set_uv(Vector2(u0, v_si)); st_rock.add_vertex(snow_ring[i])
		st_rock.set_uv(Vector2(u1, v_sj)); st_rock.add_vertex(snow_ring[j])
		st_rock.set_uv(Vector2(u1, 0.44)); st_rock.add_vertex(mid_ring[j])
		st_rock.set_uv(Vector2(u0, v_si)); st_rock.add_vertex(snow_ring[i])
		st_rock.set_uv(Vector2(u1, 0.44)); st_rock.add_vertex(mid_ring[j])
		st_rock.set_uv(Vector2(u0, 0.44)); st_rock.add_vertex(mid_ring[i])
	st_rock.generate_normals()
	st_rock.commit(mesh)
	mesh.surface_set_material(0, rock_mat)

	# Surface 1: Integrated snow cap sharing exact snow_ring vertices (snow_ring -> upper_ring -> apex)
	var st_snow := SurfaceTool.new()
	st_snow.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var j := (i + 1) % segs
		var u0 := (float(i) / float(segs)) * 2.0
		var u1 := (float(i + 1) / float(segs)) * 2.0
		var v_si := snow_y_vals[i] + 0.5
		var v_sj := snow_y_vals[j] + 0.5
		# Upper snow quad: upper -> snowline (clockwise from outside)
		st_snow.set_uv(Vector2(u0, 0.85)); st_snow.add_vertex(upper_ring[i])
		st_snow.set_uv(Vector2(u1, 0.85)); st_snow.add_vertex(upper_ring[j])
		st_snow.set_uv(Vector2(u1, v_sj)); st_snow.add_vertex(snow_ring[j])
		st_snow.set_uv(Vector2(u0, 0.85)); st_snow.add_vertex(upper_ring[i])
		st_snow.set_uv(Vector2(u1, v_sj)); st_snow.add_vertex(snow_ring[j])
		st_snow.set_uv(Vector2(u0, v_si)); st_snow.add_vertex(snow_ring[i])
		# Summit cap: apex -> upper[j] -> upper[i] (clockwise from outside)
		st_snow.set_uv(Vector2((u0 + u1) * 0.5, 1.0)); st_snow.add_vertex(apex)
		st_snow.set_uv(Vector2(u1, 0.85)); st_snow.add_vertex(upper_ring[j])
		st_snow.set_uv(Vector2(u0, 0.85)); st_snow.add_vertex(upper_ring[i])
	st_snow.generate_normals()
	st_snow.commit(mesh)
	mesh.surface_set_material(1, snow_mat)

	return mesh


static func _add_multimesh(parent: Node3D, mesh: Mesh, mat: Material, xforms: Array[Transform3D], shadows: bool = false, vis_end: float = 0.0) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if mat != null:
		mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = vis_end if vis_end > 0.0 else 320.0
	mmi.visibility_range_end_margin = 24.0
	parent.add_child(mmi)
	return mmi


static func _compute_road_frames(road_pts: Array[Vector3]) -> Dictionary:
	var n := road_pts.size()
	var fwds: Array[Vector3] = []
	var rights: Array[Vector3] = []
	fwds.resize(n)
	rights.resize(n)
	for i in range(n):
		var p_prev := road_pts[(i - 1 + n) % n]
		var p_next := road_pts[(i + 1) % n]
		var tang := Vector3(p_next.x - p_prev.x, 0.0, p_next.z - p_prev.z)
		if tang.length_squared() < 0.0001:
			tang = Vector3.FORWARD
		var f := tang.normalized()
		fwds[i] = f
		rights[i] = f.cross(Vector3.UP).normalized()
	return {"fwds": fwds, "rights": rights}


static func _make_segment_xform(a: Vector3, b: Vector3, y_off: float, thickness_x: float, height_y: float, extra_len: float = 0.08) -> Transform3D:
	var delta := b - a
	var seg_len := delta.length()
	if seg_len < 0.05:
		return Transform3D(Basis.IDENTITY.scaled_local(Vector3(thickness_x, height_y, 0.1)), a + Vector3.UP * y_off)
	var fwd := delta / seg_len
	var right := fwd.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(fwd).normalized()
	if up.y < 0.0:
		up = -up
	var basis := Basis(right, up, -fwd).orthonormalized().scaled_local(Vector3(thickness_x, height_y, seg_len + extra_len))
	return Transform3D(basis, (a + b) * 0.5 + Vector3.UP * y_off)


static func _min_pts_clearance_xz(pos: Vector3, pts: Array[Vector3]) -> float:
	var best_sq := 9999999.0
	for p in pts:
		var dx := pos.x - p.x
		var dz := pos.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 < best_sq:
			best_sq = d2
	return sqrt(best_sq)


static func _min_road_clearance_xz(pos: Vector3, road_pts: Array[Vector3]) -> float:
	var d := _min_pts_clearance_xz(pos, road_pts)
	if not _active_shortcut_pts.is_empty():
		d = minf(d, _min_pts_clearance_xz(pos, _active_shortcut_pts))
	return d


static func _hash_f(seed_i: int) -> float:
	var x := sin(float(seed_i) * 127.1 + 311.7) * 43758.5453
	return x - floor(x)


static func _spawn_bright_clouds(parent: Node3D, center: Vector3, base_y: float, count: int) -> void:
	var cloud_mat := _make_color_mat("cloud_bright", Color(0.98, 0.99, 1.0), 0.95, 0.0, Color(0.92, 0.96, 1.0), 0.52)
	var puff_mesh := _get_mesh("cloud_8x5")

	var xforms: Array[Transform3D] = []
	for i in range(count):
		var ang := (float(i) / float(count)) * TAU + _hash_f(i * 19 + 3) * 0.25
		var dist := 185.0 + _hash_f(i * 31 + 7) * 125.0
		var cy := base_y + _hash_f(i * 13 + 5) * 30.0
		var cpos := center + Vector3(cos(ang) * dist, cy, sin(ang) * dist)
		var rot_y := ang + PI * 0.5
		var cbasis := Basis(Vector3.UP, rot_y)
		var base_scale := 9.5 + _hash_f(i * 7 + 1) * 6.5
		var offsets := [
			Vector4(-1.45, -0.12, 0.08, 0.78),
			Vector4(0.0, 0.45, 0.0, 1.18),
			Vector4(1.45, -0.14, -0.08, 0.74),
		]
		for o: Vector4 in offsets:
			var sc := base_scale * o.w
			var b := cbasis.scaled_local(Vector3(sc * 1.4, sc * 0.62, sc * 0.95))
			var wp := cpos + cbasis * Vector3(o.x * base_scale, o.y * base_scale * 0.55, o.z * base_scale)
			xforms.append(Transform3D(b, wp))
	_add_multimesh(parent, puff_mesh, cloud_mat, xforms, false)


# ==============================================================================
# 1. EMERALD FOREST — Dense Layered Forest, Textured Grass, Aligned Wooden Fences
# ==============================================================================
static func build_forest_environment(track_holder: Node3D, env_inst: Node, road_pts: Array[Vector3]) -> void:
	var root := Node3D.new()
	root.name = "ForestRichEnvironment"
	track_holder.add_child(root)
	var center := Vector3(40.0, 0.0, 0.0)

	var grass_mat := _make_tex_mat("forest_grass", TEX_FOREST_GRASS, Color(0.68, 0.78, 0.62), 0.92, 24.0)
	var hill_grass_mat := _make_tex_mat("forest_hill_grass", TEX_FOREST_GRASS, Color(0.54, 0.68, 0.50), 0.94, 5.0)
	var hill_far_mat := _make_tex_mat("forest_hill_far", TEX_FOREST_GRASS, Color(0.40, 0.54, 0.44), 0.96, 4.0)
	var wood_mat := _make_tex_mat("forest_wood", TEX_WOOD_PLANKS, Color(0.64, 0.54, 0.44), 0.86, 2.0)
	var wood_dark_mat := _make_tex_mat("forest_wood_dark", TEX_WOOD_PLANKS, Color(0.42, 0.32, 0.24), 0.88, 1.5)
	var bark_mat := _make_color_mat("forest_bark", Color(0.24, 0.16, 0.10), 0.94)
	var pine_dark_mat := _make_real_pbr_mat("forest_pine_dark", "Grass004", Color(0.22, 0.48, 0.26), 0.55, 0.0, 0.0, Color.BLACK, 0.0, false)
	var pine_mid_mat := _make_real_pbr_mat("forest_pine_mid", "Grass004", Color(0.30, 0.62, 0.32), 0.55, 0.0, 0.0, Color.BLACK, 0.0, false)
	var oak_canopy_mat := _make_real_pbr_mat("forest_oak", "Grass004", Color(0.38, 0.74, 0.34), 0.50, 0.0, 0.0, Color.BLACK, 0.0, false)
	var golden_canopy_mat := _make_real_pbr_mat("forest_gold", "Grass004", Color(0.78, 0.86, 0.38), 0.50, 0.0, 0.0, Color.BLACK, 0.0, false)
	var bush_mat := _make_real_pbr_mat("forest_bush", "Grass004", Color(0.32, 0.66, 0.30), 0.65, 0.0, 0.0, Color.BLACK, 0.0, false)
	_add_scenic_horizon_ring(root, center, "forest", 44.0, 290.0, 120.0, Color(0.84, 0.88, 0.80, 0.82))
	var rock_mat := _make_tex_mat("forest_rock", TEX_MOUNTAIN_CLIFF, Color(0.58, 0.62, 0.54), 0.92, 2.0)
	var sign_yellow_mat := _make_color_mat("forest_sign_y", Color(0.96, 0.78, 0.14), 0.42)
	var flower_yellow_mat := _make_color_mat("forest_fl_y", Color(0.98, 0.86, 0.22), 0.68)
	var flower_white_mat := _make_color_mat("forest_fl_w", Color(0.96, 0.97, 0.94), 0.68)
	var flower_pink_mat := _make_color_mat("forest_fl_p", Color(0.95, 0.45, 0.58), 0.68)

	if env_inst:
		_disable_shadows_recursive(env_inst)
		var fg := env_inst.find_child("ForestGround*", true, false) as MeshInstance3D
		if fg:
			fg.material_override = grass_mat
		# Hide ALL legacy GLB prop meshes (built for shorter track; they intrude into road & start camera!)
		for hpat in ["ForestTrunks*", "ForestPines*", "ForestOaks*", "ForestBushes*", "ForestFences*", "ForestRocks*", "ForestSigns*"]:
			var hn := env_inst.find_child(hpat, true, false) as Node3D
			if hn:
				hn.visible = false

	# Extended textured grass ground skirt so zero void appears at horizon
	var skirt := MeshInstance3D.new()
	skirt.mesh = _get_mesh("disc_380")
	skirt.position = center + Vector3(0.0, 1.35, 0.0)
	skirt.material_override = grass_mat
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(skirt)

	var post_xforms: Array[Transform3D] = []
	var rail_xforms: Array[Transform3D] = []
	var sign_post_xforms: Array[Transform3D] = []
	var sign_board_xforms: Array[Transform3D] = []
	var bush_xforms: Array[Transform3D] = []
	var rock_xforms: Array[Transform3D] = []
	var flower_y_xforms: Array[Transform3D] = []
	var flower_w_xforms: Array[Transform3D] = []
	var flower_p_xforms: Array[Transform3D] = []

	var trunk_xforms: Array[Transform3D] = []
	var pine_low_xforms: Array[Transform3D] = []
	var pine_mid_xforms: Array[Transform3D] = []
	var pine_top_xforms: Array[Transform3D] = []
	var oak_xforms: Array[Transform3D] = []
	var gold_xforms: Array[Transform3D] = []

	var n := road_pts.size()
	var frames := _compute_road_frames(road_pts)
	var fwds: Array[Vector3] = frames["fwds"]
	var rights: Array[Vector3] = frames["rights"]

	for i in range(n):
		var i_next := (i + 1) % n
		var i_next2 := (i + 2) % n
		var p0 := road_pts[i]
		var p1 := road_pts[i_next]
		var p2 := road_pts[i_next2]
		var seg := p1 - p0
		var horiz := Vector3(seg.x, 0.0, seg.z)
		var seg_len := horiz.length()
		if seg_len < 0.3:
			continue
		var fwd := horiz / seg_len
		var right := fwd.cross(Vector3.UP).normalized()
		var mid := (p0 + p1) * 0.5

		var next_horiz := Vector3(p2.x - p1.x, 0.0, p2.z - p1.z).normalized()
		var turn_dot := fwd.dot(next_horiz)
		var turn_cross := fwd.cross(next_horiz).y

		for side: float in [-1.0, 1.0]:
			var fence_off := 6.38 * side
			var e0 := p0 + rights[i] * fence_off
			var e1 := p1 + rights[i_next] * fence_off

			# Double horizontal wooden fence rails connecting post i -> post i+1 strictly along road edge!
			if not _is_shortcut_gap(i, side):
				for ry: float in [0.50, 1.00]:
					rail_xforms.append(_make_segment_xform(e0, e1, ry, 0.14, 0.16, 0.08))

				# Vertical fence post seated cleanly at e0
				var pb := Basis(rights[i], Vector3.UP, -fwds[i]).orthonormalized().scaled_local(Vector3(0.24, 1.38, 0.24))
				post_xforms.append(Transform3D(pb, e0 + Vector3.UP * 0.62))

			# Curve chevron signs on outer side of sharp turns (grounded cleanly on low road sections)
			if mid.y <= 6.2 and turn_dot < 0.965 and ((turn_cross > 0.0 and side < 0.0) or (turn_cross < 0.0 and side > 0.0)) and not _is_shortcut_gap(i, side):
				var sp_pos := mid + right * (side * 7.65)
				if min_shortcut_clearance_xz(sp_pos) >= 7.8:
					var sbasis := Basis(right, Vector3.UP, -fwd).orthonormalized()
					sign_post_xforms.append(Transform3D(sbasis.scaled_local(Vector3(0.16, 2.6, 0.16)), sp_pos + Vector3.UP * 0.85))
					sign_board_xforms.append(Transform3D(sbasis.scaled_local(Vector3(1.15, 0.72, 0.14)), sp_pos + Vector3.UP * 1.95))

			var ground_y := mid.y - 0.50 if mid.y <= 5.4 else 1.85

			# Roadside bushes & wildflower clusters (strict bounding-radius clearance from fence!)
			if i % 2 == 0 or side > 0.0:
				var bs := 1.15 + _hash_f(i * 23 + int(side * 5)) * 1.05
				var b_dist := 9.8 + _hash_f(i * 17 + int(side * 10)) * 3.8
				var b_pos := Vector3(mid.x, ground_y, mid.z) + right * (side * b_dist)
				if _min_road_clearance_xz(b_pos, road_pts) >= 7.8 + bs * 1.35:
					bush_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(bs * 1.35, bs * 0.85, bs * 1.25)), b_pos + Vector3.UP * (bs * 0.34)))
					var f_pos := b_pos - right * (side * 1.25) + Vector3.UP * 0.14
					if _min_road_clearance_xz(f_pos, road_pts) >= 7.6:
						var f_pick := (i + (1 if side > 0.0 else 0)) % 3
						for fk in range(2):
							var foff := Vector3((_hash_f(i * 41 + fk * 7) - 0.5) * 1.4, 0.0, (_hash_f(i * 53 + fk * 11) - 0.5) * 1.4)
							var ft := Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.32, 0.24, 0.32)), f_pos + foff)
							if f_pick == 0:
								flower_y_xforms.append(ft)
							elif f_pick == 1:
								flower_w_xforms.append(ft)
							else:
								flower_p_xforms.append(ft)

			# Mossy roadside boulders every 2nd segment (strict bounding-radius clearance from fence!)
			if (i + (1 if side > 0.0 else 0)) % 2 == 0:
				var rs := 1.05 + _hash_f(i * 37 + 2) * 1.35
				var r_dist := 10.6 + _hash_f(i * 29 + int(side * 3)) * 5.2
				var r_pos := Vector3(mid.x, ground_y, mid.z) + right * (side * r_dist)
				if _min_road_clearance_xz(r_pos, road_pts) >= 8.0 + rs * 1.30:
					var rb := Basis(Vector3.UP, _hash_f(i * 11) * TAU).scaled_local(Vector3(rs * 1.25, rs * 0.82, rs * 1.1))
					rock_xforms.append(Transform3D(rb, r_pos + Vector3.UP * (rs * 0.24)))

			# Dense Layered Tree Lines at 2 efficient bands (strict canopy clearance from road & chase camera!)
			var depth_bands := [
				[15.8, 26.5, 1.00],
				[30.0, 68.0, 1.38],
			]
			for band_idx in range(depth_bands.size()):
				var band: Array = depth_bands[band_idx]
				var seed_base := i * 97 + band_idx * 31 + (13 if side > 0.0 else 0)
				var d_out := float(band[0]) + _hash_f(seed_base) * (float(band[1]) - float(band[0]))
				var along_jit := (_hash_f(seed_base + 5) - 0.5) * seg_len
				var tpos := Vector3(mid.x, 1.8, mid.z) + right * (side * d_out) + fwd * along_jit
				var scale_mul := float(band[2]) * (0.85 + _hash_f(seed_base + 9) * 0.42)
				var tree_type := (i + band_idx + (1 if side > 0.0 else 0)) % 4
				var canopy_r := (3.3 if tree_type < 2 else (5.0 if tree_type == 2 else 3.5)) * scale_mul
				if _min_road_clearance_xz(tpos, road_pts) < 10.6 + canopy_r:
					continue
				var ty := 1.75
				var trunk_h := (5.2 if tree_type < 2 else 4.2) * scale_mul
				trunk_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.55 * scale_mul, trunk_h, 0.55 * scale_mul)), Vector3(tpos.x, ty + trunk_h * 0.5, tpos.z)))

				if tree_type == 0 or tree_type == 1:
					var yaw := _hash_f(seed_base + 11) * TAU
					var tb := Basis(Vector3.UP, yaw)
					var w := 3.3 * scale_mul
					var h := 4.6 * scale_mul
					pine_low_xforms.append(Transform3D(tb.scaled_local(Vector3(w, h, w)), Vector3(tpos.x, ty + trunk_h * 0.54, tpos.z)))
					pine_mid_xforms.append(Transform3D(tb.scaled_local(Vector3(w * 0.74, h * 0.88, w * 0.74)), Vector3(tpos.x, ty + trunk_h * 0.94, tpos.z)))
					pine_top_xforms.append(Transform3D(tb.scaled_local(Vector3(w * 0.48, h * 0.74, w * 0.48)), Vector3(tpos.x, ty + trunk_h * 1.28, tpos.z)))
				elif tree_type == 2:
					var cw := 3.6 * scale_mul
					oak_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(cw, cw * 0.82, cw)), Vector3(tpos.x, ty + trunk_h + cw * 0.34, tpos.z)))
					oak_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(cw * 0.72, cw * 0.64, cw * 0.72)), Vector3(tpos.x + cw * 0.38, ty + trunk_h + cw * 0.16, tpos.z + cw * 0.24)))
				else:
					var cw := 3.3 * scale_mul
					gold_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(cw, cw * 0.84, cw)), Vector3(tpos.x, ty + trunk_h + cw * 0.34, tpos.z)))

	# 360-degree Distant Forested Hills
	var hill_xforms: Array[Transform3D] = []
	var hill_far_xforms: Array[Transform3D] = []
	for i in range(26):
		var ang := (float(i) / 26.0) * TAU
		var dist := 230.0 + _hash_f(i * 17) * 58.0
		var hr := 46.0 + _hash_f(i * 23) * 28.0
		var hh := 28.0 + _hash_f(i * 29) * 26.0
		var hpos := center + Vector3(cos(ang) * dist, hh * 0.22, sin(ang) * dist)
		var hb := Basis(Vector3.UP, ang).scaled_local(Vector3(hr, hh, hr * 0.82))
		if i % 2 == 0:
			hill_xforms.append(Transform3D(hb, hpos))
		else:
			hill_far_xforms.append(Transform3D(hb, hpos))
		for c_k in range(3):
			var c_ang := ang + (float(c_k) - 1.0) * 0.08
			var c_dist := dist - 14.0 + _hash_f(i * 41 + c_k * 7) * 22.0
			var c_h := 18.0 + _hash_f(i * 19 + c_k * 13) * 14.0
			var cpos := center + Vector3(cos(c_ang) * c_dist, hh * 0.48 + c_h * 0.25, sin(c_ang) * c_dist)
			pine_low_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(11.0, c_h, 11.0)), cpos))

	var box_m := _get_mesh("box_1")
	var cyl_trunk := _get_mesh("cyl_trunk")
	var cone_m := _get_mesh("cone_6")
	var sphere_m := _get_mesh("sphere_6x4")
	var rock_m := _get_mesh("rock_6x4")

	_add_multimesh(root, box_m, wood_dark_mat, post_xforms, false)
	_add_multimesh(root, box_m, wood_mat, rail_xforms, false)
	_add_multimesh(root, box_m, wood_dark_mat, sign_post_xforms, false)
	_add_multimesh(root, box_m, sign_yellow_mat, sign_board_xforms, false)
	_add_multimesh(root, sphere_m, bush_mat, bush_xforms, false)
	_add_multimesh(root, rock_m, rock_mat, rock_xforms, false)
	_add_multimesh(root, sphere_m, flower_yellow_mat, flower_y_xforms, false)
	_add_multimesh(root, sphere_m, flower_white_mat, flower_w_xforms, false)
	_add_multimesh(root, sphere_m, flower_pink_mat, flower_p_xforms, false)

	_add_multimesh(root, cyl_trunk, bark_mat, trunk_xforms, false)
	_add_multimesh(root, cone_m, pine_dark_mat, pine_low_xforms, false)
	_add_multimesh(root, cone_m, pine_mid_mat, pine_mid_xforms, false)
	_add_multimesh(root, cone_m, pine_dark_mat, pine_top_xforms, false)
	_add_multimesh(root, sphere_m, oak_canopy_mat, oak_xforms, false)
	_add_multimesh(root, sphere_m, golden_canopy_mat, gold_xforms, false)

	_add_multimesh(root, sphere_m, hill_grass_mat, hill_xforms, false)
	_add_multimesh(root, sphere_m, hill_far_mat, hill_far_xforms, false)

	_spawn_bright_clouds(root, center, 64.0, 14)


# ==============================================================================
# 2. ALPINE MOUNTAIN PASS — Matte Rock Cliffs, Snow/Gravel Ground, Aligned Guardrails
# ==============================================================================
static func build_mountain_environment(track_holder: Node3D, env_inst: Node, road_pts: Array[Vector3]) -> void:
	var root := Node3D.new()
	root.name = "MountainRichEnvironment"
	track_holder.add_child(root)
	var center := Vector3(40.0, 0.0, 0.0)

	# Matte snow & gravel ground + rugged granite cliffs (NO glassy/icy cracked-glass look!)
	var ground_mat := _make_tex_mat("mtn_ground", TEX_MOUNTAIN_GROUND, Color(0.96, 0.95, 0.93), 0.94, 22.0)
	var cliff_mat := _make_tex_mat("mtn_cliff", TEX_MOUNTAIN_CLIFF, Color(0.86, 0.84, 0.82), 0.94, 4.0)
	var cliff_far_mat := _make_tex_mat("mtn_cliff_far", TEX_MOUNTAIN_CLIFF, Color(0.66, 0.72, 0.80), 0.96, 3.0)
	var snow_mat := _make_real_pbr_mat("mtn_snow_matte", "Snow010A", Color(0.97, 0.99, 1.02), 0.30, 0.0, 0.0, Color.BLACK, 0.0, false)
	var steel_mat := _make_color_mat("mtn_steel_rail", Color(0.68, 0.71, 0.75), 0.56, 0.35)
	var post_mat := _make_color_mat("mtn_steel_post", Color(0.28, 0.31, 0.36), 0.62, 0.38)
	var sign_mat := _make_color_mat("mtn_sign_y", Color(0.98, 0.78, 0.12), 0.38, 0.08)
	var pine_mat := _make_real_pbr_mat("mtn_pine", "Grass004", Color(0.24, 0.52, 0.36), 0.55, 0.0, 0.0, Color.BLACK, 0.0, false)
	var pine_snow_mat := _make_real_pbr_mat("mtn_pine_snow", "Snow010A", Color(0.92, 0.96, 1.0), 0.45, 0.0, 0.0, Color.BLACK, 0.0, false)
	var bark_mat := _make_color_mat("mtn_bark", Color(0.28, 0.20, 0.13), 0.92)

	if env_inst:
		_disable_shadows_recursive(env_inst)
		var mf := env_inst.find_child("MountainFloor*", true, false) as MeshInstance3D
		if mf:
			mf.material_override = ground_mat
		# Hide ALL legacy GLB props/cliffs/trees that intrude into the lengthened road
		for hname in ["MountainCliffs*", "MountainSnow*", "MountainTrunks*", "MountainPines*", "MountainGuardrails*", "MountainPosts*"]:
			var hn := env_inst.find_child(hname, true, false) as Node3D
			if hn:
				hn.visible = false

	# Deep alpine valley floor textured with matte snow & gravel
	var valley := MeshInstance3D.new()
	valley.mesh = _get_mesh("disc_380")
	valley.position = center + Vector3(0.0, 0.8, 0.0)
	valley.material_override = ground_mat
	valley.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(valley)

	var rail_xforms: Array[Transform3D] = []
	var post_xforms: Array[Transform3D] = []
	var sign_post_xforms: Array[Transform3D] = []
	var sign_board_xforms: Array[Transform3D] = []
	var rock_xforms: Array[Transform3D] = []
	var snowbank_xforms: Array[Transform3D] = []
	var cliff_near_xforms: Array[Transform3D] = []
	var trunk_xforms: Array[Transform3D] = []
	var pine_low_xforms: Array[Transform3D] = []
	var pine_top_xforms: Array[Transform3D] = []

	var n := road_pts.size()
	var frames := _compute_road_frames(road_pts)
	var fwds: Array[Vector3] = frames["fwds"]
	var rights: Array[Vector3] = frames["rights"]

	for i in range(n):
		var i_next := (i + 1) % n
		var i_next2 := (i + 2) % n
		var p0 := road_pts[i]
		var p1 := road_pts[i_next]
		var p2 := road_pts[i_next2]
		var seg := p1 - p0
		var horiz := Vector3(seg.x, 0.0, seg.z)
		var seg_len := horiz.length()
		if seg_len < 0.3:
			continue
		var fwd := horiz / seg_len
		var right := fwd.cross(Vector3.UP).normalized()
		var mid := (p0 + p1) * 0.5

		var next_horiz := Vector3(p2.x - p1.x, 0.0, p2.z - p1.z).normalized()
		var turn_dot := fwd.dot(next_horiz)
		var turn_cross := fwd.cross(next_horiz).y

		var to_center := center - mid
		to_center.y = 0.0
		var inner_side := 1.0 if right.dot(to_center) > 0.0 else -1.0

		for side: float in [-1.0, 1.0]:
			var rail_off := 6.36 * side
			var e0 := p0 + rights[i] * rail_off
			var e1 := p1 + rights[i_next] * rail_off

			# Steel W-beam guardrail strictly connecting post i -> post i+1 flush with posts!
			if not _is_shortcut_gap(i, side):
				rail_xforms.append(_make_segment_xform(e0, e1, 0.78, 0.16, 0.36, 0.08))
				var pb := Basis(rights[i], Vector3.UP, -fwds[i]).orthonormalized().scaled_local(Vector3(0.20, 1.12, 0.20))
				post_xforms.append(Transform3D(pb, e0 + Vector3.UP * 0.50))

			# Yellow alpine warning chevron signs on curves (low sections only so posts stay grounded)
			if mid.y <= 6.8 and turn_dot < 0.968 and ((turn_cross > 0.0 and side < 0.0) or (turn_cross < 0.0 and side > 0.0)) and not _is_shortcut_gap(i, side):
				var sp_pos := mid + right * (side * 7.55)
				if min_shortcut_clearance_xz(sp_pos) >= 7.8:
					var sbasis := Basis(right, Vector3.UP, -fwd).orthonormalized()
					sign_post_xforms.append(Transform3D(sbasis.scaled_local(Vector3(0.14, 2.6, 0.14)), sp_pos + Vector3.UP * 0.90))
					sign_board_xforms.append(Transform3D(sbasis.scaled_local(Vector3(1.05, 0.75, 0.12)), sp_pos + Vector3.UP * 2.05))

			# Matte powdery snowbanks hugging LOW road shoulders only (zero floating beside bridges!)
			if mid.y <= 5.8 and i % 2 == 0:
				var sbs := 1.6 + _hash_f(i * 23) * 1.4
				var sb_pos := mid + right * (side * (9.2 + _hash_f(i * 19 + int(side * 7)) * 3.2))
				if _min_road_clearance_xz(sb_pos, road_pts) >= 7.8 + sbs * 1.55:
					snowbank_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(sbs * 1.55, sbs * 0.65, sbs * 1.35)), Vector3(sb_pos.x, maxf(1.2, mid.y - 0.65), sb_pos.z)))

			# Rugged matte granite cliff faces along the mountain side & outer slopes (strict radius clearance!)
			var cr := 8.8 + _hash_f(i * 17) * 6.5
			var cliff_dist := (22.0 if side == inner_side else 30.0) + _hash_f(i * 31 + int(side * 11)) * 12.0
			var cpos := Vector3(mid.x, 1.0, mid.z) + right * (side * cliff_dist)
			if _min_road_clearance_xz(cpos, road_pts) >= 10.5 + cr:
				var ch := (24.0 if side == inner_side else 18.0) + _hash_f(i * 41 + int(side * 5)) * 22.0
				var cbasis := Basis(Vector3.UP, _hash_f(i * 13) * TAU).scaled_local(Vector3(cr, ch, cr * 0.85))
				cliff_near_xforms.append(Transform3D(cbasis, Vector3(cpos.x, ch * 0.42, cpos.z)))

			# Granite rock outcrops grounded cleanly on the valley floor
			if (i + (1 if side > 0.0 else 0)) % 2 == 0:
				var rs := 2.0 + _hash_f(i * 37) * 2.6
				var r_dist := 12.5 + _hash_f(i * 29 + int(side * 9)) * 7.5
				var rpos := Vector3(mid.x, 1.4, mid.z) + right * (side * r_dist)
				if _min_road_clearance_xz(rpos, road_pts) >= 8.4 + rs * 1.30:
					var rb := Basis(Vector3.UP, _hash_f(i * 7) * TAU).scaled_local(Vector3(rs * 1.3, rs * 0.95, rs * 1.15))
					rock_xforms.append(Transform3D(rb, Vector3(rpos.x, 1.4 + rs * 0.18, rpos.z)))

			# Dense alpine pine forests on slopes and valley floor (strict canopy clearance!)
			for band in [[15.0, 27.0, 1.04], [30.0, 74.0, 1.42]]:
				var sb_seed := i * 83 + int(float(band[0])) + (17 if side > 0.0 else 0)
				var d_out := float(band[0]) + _hash_f(sb_seed) * (float(band[1]) - float(band[0]))
				var tpos := Vector3(mid.x, 1.2, mid.z) + right * (side * d_out) + fwd * ((_hash_f(sb_seed + 3) - 0.5) * seg_len)
				var sc := float(band[2]) * (0.82 + _hash_f(sb_seed + 7) * 0.48)
				var w := 2.9 * sc
				if _min_road_clearance_xz(tpos, road_pts) < 9.8 + w:
					continue
				var th := 4.8 * sc
				trunk_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.45 * sc, th, 0.45 * sc)), Vector3(tpos.x, 1.2 + th * 0.5, tpos.z)))
				var h := 4.8 * sc
				pine_low_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(w, h, w)), Vector3(tpos.x, 1.2 + th * 0.62, tpos.z)))
				pine_top_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(w * 0.64, h * 0.84, w * 0.64)), Vector3(tpos.x, 1.2 + th * 1.06, tpos.z)))

	# 360-degree Towering Granite Alpine Mountain Peaks with Matte Snow Caps
	var peak_near_xforms: Array[Transform3D] = []
	var peak_far_xforms: Array[Transform3D] = []
	var snow_cap_xforms: Array[Transform3D] = []
	for i in range(30):
		var ang := (float(i) / 30.0) * TAU
		var outer := (i % 2 == 1)
		var dist := (300.0 if outer else 222.0) + _hash_f(i * 19) * 34.0
		var h := (115.0 if outer else 74.0) + _hash_f(i * 29) * 48.0
		var r := (56.0 if outer else 40.0) + _hash_f(i * 13) * 20.0
		var ppos := center + Vector3(cos(ang) * dist, h * 0.48 - 3.0, sin(ang) * dist)
		var yaw := _hash_f(i * 7) * TAU
		var pb := Basis(Vector3.UP, yaw).scaled_local(Vector3(r, h, r * 0.88))
		if outer:
			peak_far_xforms.append(Transform3D(pb, ppos))
		else:
			peak_near_xforms.append(Transform3D(pb, ppos))
		var cap_b := Basis(Vector3.UP, yaw).scaled_local(Vector3(r * 0.44, h * 0.39, r * 0.44 * 0.88))
		snow_cap_xforms.append(Transform3D(cap_b, center + Vector3(cos(ang) * dist, h * 0.80 - 2.0, sin(ang) * dist)))

	var box_m := _get_mesh("box_1")
	var cyl_trunk := _get_mesh("cyl_trunk")
	var cone_m := _get_mesh("cone_6")
	var rock_m := _get_mesh("rock_6x4")

	_add_multimesh(root, box_m, steel_mat, rail_xforms, false)
	_add_multimesh(root, box_m, post_mat, post_xforms, false)
	_add_multimesh(root, box_m, post_mat, sign_post_xforms, false)
	_add_multimesh(root, box_m, sign_mat, sign_board_xforms, false)
	_add_multimesh(root, rock_m, cliff_mat, rock_xforms, false)
	_add_multimesh(root, rock_m, snow_mat, snowbank_xforms, false)
	_add_multimesh(root, cone_m, cliff_mat, cliff_near_xforms, false)

	_add_multimesh(root, cyl_trunk, bark_mat, trunk_xforms, false)
	_add_multimesh(root, cone_m, pine_mat, pine_low_xforms, false)
	_add_multimesh(root, cone_m, pine_snow_mat, pine_top_xforms, false)

	_add_multimesh(root, cone_m, cliff_mat, peak_near_xforms, false)
	_add_multimesh(root, cone_m, cliff_far_mat, peak_far_xforms, false)
	_add_multimesh(root, cone_m, snow_mat, snow_cap_xforms, false)

	_spawn_bright_clouds(root, center, 92.0, 14)


# ==============================================================================
# 3. MOLTEN LAVA CAVERN — Fast Batched Cave Walls, Arches, Stalactites, Glowing Lava
# ==============================================================================
static func build_volcano_environment(track_holder: Node3D, env_inst: Node, road_pts: Array[Vector3]) -> void:
	var root := Node3D.new()
	root.name = "VolcanoRichCavern"
	track_holder.add_child(root)
	var center := Vector3(40.0, 0.0, 0.0)

	var lava_mat := get_shared_lava_material()

	# Hide any legacy env_inst completely so we never render duplicate full-screen lava floors or unbatched meshes
	if env_inst:
		_disable_shadows_recursive(env_inst)
		if env_inst is Node3D:
			(env_inst as Node3D).visible = false

	# Volcanic charcoal-basalt with warm magma under-glow so upper cavern walls, ceiling & stalactites are readable (no black void)
	var dome_mat := _make_tex_mat("volc_dome", TEX_CAVERN_WALL, Color(0.42, 0.32, 0.30), 0.90, 14.0, 0.04, Color(0.48, 0.15, 0.04), 0.34)
	var wall_mat := _make_tex_mat("volc_wall", TEX_CAVERN_WALL, Color(0.52, 0.40, 0.36), 0.86, 3.0, 0.06, Color(0.54, 0.18, 0.05), 0.38)
	var curb_mat := _make_tex_mat("volc_curb", TEX_CAVERN_WALL, Color(0.42, 0.34, 0.32), 0.78, 2.0, 0.16, Color(0.32, 0.10, 0.025), 0.22)
	var iron_mat := _make_color_mat("volc_iron", Color(0.24, 0.23, 0.26), 0.34, 0.82)
	var ember_mat := _make_color_mat("volc_ember", Color(1.0, 0.48, 0.10), 0.20, 0.0, Color(1.0, 0.42, 0.06), 2.35)
	var crystal_mat := _make_color_mat("volc_crystal", Color(1.0, 0.56, 0.14), 0.14, 0.25, Color(1.0, 0.42, 0.08), 1.85)
	var ruby_crystal_mat := _make_color_mat("volc_ruby_crystal", Color(1.0, 0.24, 0.18), 0.12, 0.30, Color(1.0, 0.18, 0.10), 1.75)

	# Full outer textured cavern dome shell + single continuous glowing molten lava floor so ZERO black void ever shows
	var dome := MeshInstance3D.new()
	dome.mesh = _get_mesh("dome_240")
	dome.position = center + Vector3(0.0, 14.0, 0.0)
	dome.material_override = dome_mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dome)

	var deep_lava := MeshInstance3D.new()
	deep_lava.mesh = _get_mesh("disc_380")
	deep_lava.position = center + Vector3(0.0, 1.95, 0.0)
	deep_lava.scale = Vector3(1.25, 1.0, 1.25)
	deep_lava.material_override = lava_mat
	deep_lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(deep_lava)

	var wall_xforms: Array[Transform3D] = []
	var arch_xforms: Array[Transform3D] = []
	var stalactite_xforms: Array[Transform3D] = []
	var stalagmite_xforms: Array[Transform3D] = []
	var pillar_xforms: Array[Transform3D] = []
	var curb_xforms: Array[Transform3D] = []
	var bollard_xforms: Array[Transform3D] = []
	var crystal_xforms: Array[Transform3D] = []
	var ruby_crystal_xforms: Array[Transform3D] = []
	var lava_bank_xforms: Array[Transform3D] = []
	var iron_post_xforms: Array[Transform3D] = []
	var iron_rail_xforms: Array[Transform3D] = []
	var lava_fall_xforms: Array[Transform3D] = []

	var n := road_pts.size()
	var frames := _compute_road_frames(road_pts)
	var fwds: Array[Vector3] = frames["fwds"]
	var rights: Array[Vector3] = frames["rights"]

	for i in range(n):
		var i_next := (i + 1) % n
		var p0 := road_pts[i]
		var p1 := road_pts[i_next]
		var seg := p1 - p0
		var horiz := Vector3(seg.x, 0.0, seg.z)
		var seg_len := horiz.length()
		if seg_len < 0.3:
			continue
		var fwd := horiz / seg_len
		var right := fwd.cross(Vector3.UP).normalized()
		var flat_basis := Basis(right, Vector3.UP, -fwd).orthonormalized()
		var mid := (p0 + p1) * 0.5

		# Solid continuous volcanic basalt roadbed deck descending into the lava floor (tucked cleanly under curbs)
		var deck_top_y := minf(p0.y, p1.y) - 0.98
		var deck_h := maxf(8.0, deck_top_y + 4.0)
		lava_bank_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(12.6, deck_h, seg_len + 1.2)), Vector3(mid.x, deck_top_y - deck_h * 0.5, mid.z)))

		for side: float in [-1.0, 1.0]:
			var coff := 6.38 * side
			var e0 := p0 + rights[i] * coff
			var e1 := p1 + rights[i_next] * coff

			# Aligned volcanic basalt curbs & forged iron guardrails + glowing ember lanterns along BOTH road edges
			if not _is_shortcut_gap(i, side):
				curb_xforms.append(_make_segment_xform(e0, e1, 0.25, 0.52, 0.58, 0.12))
				iron_rail_xforms.append(_make_segment_xform(e0, e1, 0.86, 0.10, 0.10, 0.12))
				if i % 2 == 0:
					var pb := Basis(rights[i], Vector3.UP, -fwds[i]).orthonormalized().scaled_local(Vector3(0.18, 0.95, 0.18))
					iron_post_xforms.append(Transform3D(pb, e0 + Vector3.UP * 0.52))
				if i % 3 == 0:
					var bb := Basis(rights[i], Vector3.UP, -fwds[i]).orthonormalized().scaled_local(Vector3(0.32, 0.42, 0.32))
					bollard_xforms.append(Transform3D(bb, e0 + Vector3.UP * 1.04))

			# Continuous deep textured basalt cavern walls set back so the glowing molten lava lake is clearly visible
			if i % 2 == 0:
				var wall_dist := 27.5 + _hash_f(i * 19 + int(side * 7)) * 4.5
				var wpos := Vector3(mid.x, mid.y + 12.0, mid.z) + right * (side * wall_dist)
				for _push in range(3):
					if _min_road_clearance_xz(wpos, road_pts) >= 22.0:
						break
					wall_dist += 7.0
					wpos = Vector3(mid.x, mid.y + 12.0, mid.z) + right * (side * wall_dist)
				if _min_road_clearance_xz(wpos, road_pts) >= 21.5:
					var wb := flat_basis.rotated(fwd, side * 0.08).scaled_local(Vector3(12.0, 92.0, seg_len * 2.25 + 6.0))
					wall_xforms.append(Transform3D(wb, wpos))
					# Cascading molten lava falls pouring down select cavern walls into the magma lake
					if i % 8 == 0:
						var lf_pos := wpos - right * (side * 5.8) + Vector3(0.0, -4.0, 0.0)
						var lf_b := flat_basis.scaled_local(Vector3(0.45, 34.0, 3.6))
						lava_fall_xforms.append(Transform3D(lf_b, lf_pos))

			# Grounded rock stalagmites rising out of the continuous lava floor beside the road (strict clearance!)
			if i % 2 == 0:
				var sr := 2.1 + _hash_f(i * 13) * 1.4
				var s_dist := 12.8 + _hash_f(i * 23 + int(side * 5)) * 4.4
				var spos := Vector3(mid.x, 0.0, mid.z) + right * (side * s_dist)
				if _min_road_clearance_xz(spos, road_pts) >= 9.0 + sr:
					var top_y := mid.y + 7.0 + _hash_f(i * 31 + int(side * 11)) * 9.5
					var sh := top_y + 4.0
					stalagmite_xforms.append(Transform3D(Basis(Vector3.UP, _hash_f(i * 7) * TAU).scaled_local(Vector3(sr, sh, sr)), Vector3(spos.x, -4.0 + sh * 0.5, spos.z)))

					# Glowing volcanic crystal clusters embedded snugly on grounded stalagmites
					if i % 4 == 0:
						var c_ang := _hash_f(i * 41 + int(side * 13)) * TAU
						var cb := Basis(Vector3.UP, c_ang).rotated(Vector3.RIGHT, 0.24 * side).scaled_local(Vector3(0.75, 2.8, 0.75))
						var cpos := Vector3(spos.x + cos(c_ang) * 0.72, mid.y + 0.95, spos.z + sin(c_ang) * 0.72)
						if (i / 4) % 2 == 0:
							crystal_xforms.append(Transform3D(cb, cpos))
						else:
							ruby_crystal_xforms.append(Transform3D(cb, cpos))

		# Continuous vaulted cavern ceiling rock slabs every 3rd segment (high cathedral ceiling)
		if i % 3 == 0:
			var arch_y := mid.y + 28.5 + _hash_f(i * 17) * 3.0
			arch_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(76.0, 10.5, seg_len * 3.15 + 7.0)), Vector3(mid.x, arch_y, mid.z)))
			for st_off: float in [-8.0, 0.0, 8.0]:
				var st_len := 4.4 + _hash_f(i * 53 + int(st_off * 10.0)) * 4.8
				var st_rad := 1.15 + _hash_f(i * 37 + int(st_off * 7.0)) * 0.75
				var st_pos := Vector3(mid.x, arch_y - 4.0 - st_len * 0.5, mid.z) + right * st_off
				stalactite_xforms.append(Transform3D(Basis(Vector3.RIGHT, PI).scaled_local(Vector3(st_rad, st_len, st_rad)), st_pos))

		# Grounded road support piers under elevated track segments (tucked cleanly under the roadbed deck)
		if i % 4 == 0 and mid.y > 5.8:
			var pier_top_y := minf(p0.y, p1.y) - 1.2
			var pier_h := maxf(4.0, pier_top_y + 4.0)
			pillar_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(3.4, pier_h, 3.4)), Vector3(mid.x, pier_top_y - pier_h * 0.5, mid.z)))

	# Outer jagged basalt cliff ring rising from continuous lava floor (16 batched pillars)
	for i in range(16):
		var ang := (float(i) / 16.0) * TAU
		var dist := 208.0 + _hash_f(i * 19) * 30.0
		var h := 105.0 + _hash_f(i * 23) * 38.0
		var r := 36.0 + _hash_f(i * 11) * 14.0
		pillar_xforms.append(Transform3D(Basis(Vector3.UP, ang).scaled_local(Vector3(r, h, r)), center + Vector3(cos(ang) * dist, h * 0.5 - 8.0, sin(ang) * dist)))

	var box_m := _get_mesh("box_1")
	var cone_m := _get_mesh("cone_stal")
	var pillar_m := _get_mesh("pillar_6")
	var crystal_m := _get_mesh("crystal_5")

	# Merge shared-mesh/shared-material batches to minimize WebGL2 draw calls
	var cavern_box_xforms: Array[Transform3D] = []
	cavern_box_xforms.append_array(wall_xforms)
	cavern_box_xforms.append_array(arch_xforms)
	cavern_box_xforms.append_array(lava_bank_xforms)
	var cavern_cone_xforms: Array[Transform3D] = []
	cavern_cone_xforms.append_array(stalactite_xforms)
	cavern_cone_xforms.append_array(stalagmite_xforms)
	var iron_xforms: Array[Transform3D] = []
	iron_xforms.append_array(iron_post_xforms)
	iron_xforms.append_array(iron_rail_xforms)

	_add_multimesh(root, box_m, wall_mat, cavern_box_xforms, false)
	_add_multimesh(root, cone_m, wall_mat, cavern_cone_xforms, false)
	_add_multimesh(root, pillar_m, wall_mat, pillar_xforms, false)
	_add_multimesh(root, box_m, curb_mat, curb_xforms, false)
	_add_multimesh(root, box_m, iron_mat, iron_xforms, false)
	_add_multimesh(root, _get_mesh("sphere_6x4"), ember_mat, bollard_xforms, false)
	_add_multimesh(root, crystal_m, crystal_mat, crystal_xforms, false)
	_add_multimesh(root, crystal_m, ruby_crystal_mat, ruby_crystal_xforms, false)
	if not lava_fall_xforms.is_empty():
		_add_multimesh(root, box_m, lava_mat, lava_fall_xforms, false)

	# Warm magma up-lighting OmniLight3D accents (desktop only; WebGL2 avoids multi-OmniLight shader stalls)
	if not OS.has_feature("web"):
		var light_step := maxi(1, n / 8)
		for li in range(0, n, light_step):
			var lp := road_pts[li]
			var ol := OmniLight3D.new()
			ol.position = lp + Vector3(0.0, 10.5, 0.0)
			ol.light_color = Color(1.0, 0.48, 0.16)
			ol.light_energy = 2.15
			ol.omni_range = 54.0
			ol.omni_attenuation = 1.20
			ol.shadow_enabled = false
			root.add_child(ol)



# ==============================================================================
# 3B. SANDY BEACH LOOP — Grounded Island, Ocean/Waves, Palms, Huts, Umbrellas, Islands
# ==============================================================================
static func build_beach_environment(track_holder: Node3D, env_inst: Node, road_pts: Array[Vector3]) -> void:
	var root := Node3D.new()
	root.name = "BeachRichEnvironment"
	track_holder.add_child(root)
	var center := Vector3(40.0, 0.0, 0.0)

	# Hide old sparse flat white/turquoise GLB planes & generic props completely
	if env_inst:
		_disable_shadows_recursive(env_inst)
		if env_inst is Node3D:
			(env_inst as Node3D).visible = false

	_add_scenic_horizon_ring(root, center, "beach", 36.0, 290.0, 110.0, Color(0.90, 0.94, 0.96, 0.78))
	var sand_mat := _make_tex_mat("beach_sand", TEX_BEACH_SAND, Color(1.0, 0.96, 0.88), 0.86, 26.0)
	sand_mat.normal_texture = PBR.get_sand_ripple_normal()
	sand_mat.normal_scale = 0.65
	var dune_mat := _make_tex_mat("beach_dune", TEX_BEACH_SAND, Color(0.98, 0.90, 0.74), 0.88, 4.0)
	dune_mat.normal_texture = PBR.get_sand_ripple_normal()
	dune_mat.normal_scale = 0.70
	var ocean_mat := _make_tex_mat("beach_ocean", TEX_BEACH_OCEAN, Color(0.86, 0.98, 1.0), 0.22, 34.0, 0.08)
	ocean_mat.clearcoat_enabled = true
	ocean_mat.clearcoat = 0.55
	var foam_mat := _make_color_mat("beach_foam", Color(0.95, 0.99, 1.0), 0.78, 0.0, Color(0.75, 0.94, 0.98), 0.22)
	var wood_mat := _make_tex_mat("beach_wood", TEX_WOOD_PLANKS, Color(0.90, 0.78, 0.60), 0.84, 2.0)
	var wood_dark_mat := _make_tex_mat("beach_wood_dark", TEX_WOOD_PLANKS, Color(0.62, 0.46, 0.30), 0.88, 1.5)
	var palm_trunk_mat := _make_color_mat("beach_palm_trunk", Color(0.46, 0.32, 0.18), 0.90)
	var palm_leaf_mat := _make_real_pbr_mat("beach_palm_leaf", "Grass004", Color(0.36, 0.95, 0.42), 0.55, 0.0, 0.0, Color.BLACK, 0.0, false)
	var palm_leaf_lt := _make_real_pbr_mat("beach_palm_leaf_lt", "Grass004", Color(0.52, 1.05, 0.46), 0.55, 0.0, 0.0, Color.BLACK, 0.0, false)
	var thatch_mat := _make_real_pbr_mat("beach_thatch", "Ground054", Color(1.05, 0.88, 0.48), 0.45, 0.0, 0.0, Color.BLACK, 0.0, false)
	var hut_wall_mat := _make_tex_mat("beach_hut_wall", TEX_WOOD_PLANKS, Color(0.82, 0.66, 0.44), 0.86, 2.0)
	var rock_mat := _make_tex_mat("beach_rock", TEX_MOUNTAIN_CLIFF, Color(0.68, 0.64, 0.58), 0.90, 2.0)
	var island_green_mat := _make_tex_mat("beach_isl_green", TEX_FOREST_GRASS, Color(0.62, 0.84, 0.56), 0.92, 5.0)
	var shell_mat := _make_color_mat("beach_shell", Color(0.98, 0.84, 0.78), 0.42)
	var umb_mats: Array[Material] = [
		_make_color_mat("beach_umb_red", Color(0.96, 0.24, 0.22), 0.42),
		_make_color_mat("beach_umb_teal", Color(0.10, 0.78, 0.86), 0.42),
		_make_color_mat("beach_umb_gold", Color(1.0, 0.80, 0.14), 0.42),
		_make_color_mat("beach_umb_coral", Color(1.0, 0.44, 0.32), 0.42),
	]
	var pole_mat := _make_color_mat("beach_pole", Color(0.95, 0.96, 0.98), 0.35)

	# 1. Vast turquoise tropical ocean plane extending to the horizon
	var ocean := MeshInstance3D.new()
	ocean.mesh = _get_mesh("disc_380")
	ocean.position = center + Vector3(0.0, 1.35, 0.0)
	ocean.scale = Vector3(1.35, 1.0, 1.35)
	ocean.material_override = ocean_mat
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ocean)

	# 2. Grounded Golden Sand Island seating the entire lengthened track & all roadside props (top surface at y = 3.65, zero floating!)
	var island := MeshInstance3D.new()
	var isl_m := CylinderMesh.new()
	isl_m.top_radius = 180.0
	isl_m.bottom_radius = 198.0
	isl_m.height = 2.6
	isl_m.radial_segments = 36
	island.mesh = isl_m
	island.position = center + Vector3(0.0, 2.35, 0.0)
	island.material_override = sand_mat
	island.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(island)

	# White seafoam shoreline collar & scattered ocean wave-crest foam strips
	var foam_xforms: Array[Transform3D] = []
	for i in range(56):
		var ang := (float(i) / 56.0) * TAU
		var r_shore := 190.5 + sin(ang * 5.0) * 3.2
		var fpos := center + Vector3(cos(ang) * r_shore, 1.92, sin(ang) * r_shore)
		var fb := Basis(Vector3.UP, -ang).scaled_local(Vector3(4.2, 0.18, 22.0))
		foam_xforms.append(Transform3D(fb, fpos))
	for i in range(36):
		var ang := (float(i) / 36.0) * TAU + _hash_f(i * 17) * 0.18
		var dist := 206.0 + _hash_f(i * 29) * 115.0
		var wpos := center + Vector3(cos(ang) * dist, 1.92, sin(ang) * dist)
		var wb := Basis(Vector3.UP, -ang + 0.15).scaled_local(Vector3(1.8 + _hash_f(i * 11) * 1.6, 0.14, 14.0 + _hash_f(i * 7) * 14.0))
		foam_xforms.append(Transform3D(wb, wpos))

	var post_xforms: Array[Transform3D] = []
	var rail_xforms: Array[Transform3D] = []
	var pier_xforms: Array[Transform3D] = []
	var emb_xforms: Array[Transform3D] = []
	var palm_trunk_xforms: Array[Transform3D] = []
	var palm_leaf_xforms: Array[Transform3D] = []
	var palm_leaf_lt_xforms: Array[Transform3D] = []
	var hut_wall_xforms: Array[Transform3D] = []
	var hut_base_xforms: Array[Transform3D] = []
	var hut_roof_xforms: Array[Transform3D] = []
	var umb_pole_xforms: Array[Transform3D] = []
	var umb_base_xforms: Array[Transform3D] = []
	var umb_top_xforms: Array = [[], [], [], []]
	var towel_xforms: Array = [[], [], [], []]
	var rock_xforms: Array[Transform3D] = []
	var shell_xforms: Array[Transform3D] = []
	var dune_xforms: Array[Transform3D] = []
	const SAND_Y := 3.65

	var n := road_pts.size()
	var frames := _compute_road_frames(road_pts)
	var fwds: Array[Vector3] = frames["fwds"]
	var rights: Array[Vector3] = frames["rights"]

	for i in range(n):
		var i_next := (i + 1) % n
		var p0 := road_pts[i]
		var p1 := road_pts[i_next]
		var seg := p1 - p0
		var horiz := Vector3(seg.x, 0.0, seg.z)
		var seg_len := horiz.length()
		if seg_len < 0.3:
			continue
		var fwd := horiz / seg_len
		var right := fwd.cross(Vector3.UP).normalized()
		var flat_basis := Basis(right, Vector3.UP, -fwd).orthonormalized()
		var mid := (p0 + p1) * 0.5

		# Ground EVERY road segment: sand embankment tucked neatly under low road, wooden boardwalk trestle piers when elevated!
		if mid.y <= 5.4:
			var eh := maxf(1.2, mid.y - 2.6)
			emb_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(13.6, eh, seg_len + 0.8)), Vector3(mid.x, mid.y - 0.62 - eh * 0.5, mid.z)))
		else:
			if i % 2 == 0:
				var pier_h := mid.y - 1.5
				for ps: float in [-5.2, 5.2]:
					var ppos := Vector3(mid.x, 1.5 + pier_h * 0.5, mid.z) + right * ps
					pier_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.85, pier_h, 0.85)), ppos))
				# Horizontal timber cross-beam under elevated boardwalk
				pier_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(12.2, 0.72, 0.85)), Vector3(mid.x, mid.y - 0.68, mid.z)))

		for side: float in [-1.0, 1.0]:
			var fence_off := 6.38 * side
			var e0 := p0 + rights[i] * fence_off
			var e1 := p1 + rights[i_next] * fence_off

			# Coastal wooden boardwalk railings along both edges
			if not _is_shortcut_gap(i, side):
				for ry: float in [0.48, 0.96]:
					rail_xforms.append(_make_segment_xform(e0, e1, ry, 0.14, 0.15, 0.08))
				var pb := Basis(rights[i], Vector3.UP, -fwds[i]).orthonormalized().scaled_local(Vector3(0.24, 1.36, 0.24))
				post_xforms.append(Transform3D(pb, e0 + Vector3.UP * 0.60))

			# Grounded sand dunes placed safely clear of road, boardwalk, and ocean edge (outer sand band)
			if i % 2 == 0:
				var ds := 2.2 + _hash_f(i * 23 + int(side * 5)) * 2.2
				var dune_r := ds * 1.65
				var d_dist := 16.5 + _hash_f(i * 19 + int(side * 7)) * 12.0
				var dpos := Vector3(mid.x, SAND_Y - 0.23, mid.z) + right * (side * d_dist)
				var d_isl := Vector2(dpos.x - center.x, dpos.z - center.z).length()
				if _min_road_clearance_xz(dpos, road_pts) >= 7.6 + dune_r and d_isl + dune_r < 174.0:
					dune_xforms.append(Transform3D(Basis(Vector3.UP, _hash_f(i * 11) * TAU).scaled_local(Vector3(dune_r, ds * 0.36, ds * 1.35)), dpos))
					# Grounded shells & coastal pebbles resting directly on the sand beside the dune
					for sk in range(2):
						var sh_pos := Vector3(dpos.x + (_hash_f(i * 31 + sk * 13) - 0.5) * 4.0, SAND_Y + 0.02, dpos.z + (_hash_f(i * 41 + sk * 17) - 0.5) * 4.0)
						if _min_road_clearance_xz(sh_pos, road_pts) >= 8.5 and Vector2(sh_pos.x - center.x, sh_pos.z - center.z).length() < 171.0:
							shell_xforms.append(Transform3D(Basis(Vector3.UP, _hash_f(i * 7 + sk) * TAU).scaled_local(Vector3(0.55, 0.22, 0.48)), sh_pos))

			# Grounded coastal rocks with bounding-radius clearance
			if (i + (1 if side > 0.0 else 0)) % 3 == 0:
				var rs := 1.1 + _hash_f(i * 37) * 1.6
				var r_dist := 11.2 + _hash_f(i * 29 + int(side * 3)) * 10.0
				var rpos := Vector3(mid.x, SAND_Y, mid.z) + right * (side * r_dist)
				if _min_road_clearance_xz(rpos, road_pts) >= 7.6 + rs * 1.35 and Vector2(rpos.x - center.x, rpos.z - center.z).length() < 172.0:
					rock_xforms.append(Transform3D(Basis(Vector3.UP, _hash_f(i * 13) * TAU).scaled_local(Vector3(rs * 1.30, rs * 0.72, rs * 1.12)), rpos + Vector3.UP * (rs * 0.22)))

			# Colorful Beach Umbrellas + Striped Towels grounded firmly into flat sand (0.7m pole embed + sand collar)
			if (i + (2 if side > 0.0 else 0)) % 3 == 0:
				var u_dist := 11.6 + _hash_f(i * 43 + int(side * 9)) * 3.8
				var upos := Vector3(mid.x, SAND_Y, mid.z) + right * (side * u_dist)
				if _min_road_clearance_xz(upos, road_pts) >= 11.2 and Vector2(upos.x - center.x, upos.z - center.z).length() < 168.0:
					var u_idx := (i + (1 if side > 0.0 else 0)) % 4
					var uyaw := _hash_f(i * 53 + int(side * 3)) * TAU
					var ub := Basis(Vector3.UP, uyaw)
					umb_pole_xforms.append(Transform3D(ub.scaled_local(Vector3(0.14, 3.80, 0.14)), upos + Vector3.UP * 1.20))
					umb_base_xforms.append(Transform3D(ub.scaled_local(Vector3(0.55, 0.22, 0.55)), upos + Vector3.UP * -0.02))
					umb_top_xforms[u_idx].append(Transform3D(ub.scaled_local(Vector3(2.20, 0.82, 2.20)), upos + Vector3.UP * 3.02))
					# Beach towel laid flat on the outer side of the umbrella, well clear of the road
					var tpos := upos + right * (side * 1.65) + Vector3.UP * 0.025
					if _min_road_clearance_xz(tpos, road_pts) >= 10.6 and Vector2(tpos.x - center.x, tpos.z - center.z).length() < 168.0:
						towel_xforms[(u_idx + 1) % 4].append(Transform3D(flat_basis.scaled_local(Vector3(1.50, 0.05, 2.65)), tpos))

			# Beach Huts / Tiki Cabanas firmly grounded into the sand (0.75m wall embed + dark-wood plinth foundation)
			if (i + (3 if side > 0.0 else 0)) % 8 == 0:
				var h_dist := 18.0 + _hash_f(i * 61 + int(side * 11)) * 12.0
				var hpos := Vector3(mid.x, SAND_Y, mid.z) + right * (side * h_dist)
				if _min_road_clearance_xz(hpos, road_pts) >= 14.5 and Vector2(hpos.x - center.x, hpos.z - center.z).length() < 164.0:
					var hyaw := atan2(mid.x - hpos.x, mid.z - hpos.z)
					var hb := Basis(Vector3.UP, hyaw)
					# Grounded timber foundation deck embedded 0.50m into the sand
					hut_base_xforms.append(Transform3D(hb.scaled_local(Vector3(5.3, 0.70, 4.9)), hpos + Vector3.UP * -0.15))
					# Hut walls embedded 0.75m into the sand (bottom at SAND_Y - 0.75, top at SAND_Y + 3.40)
					hut_wall_xforms.append(Transform3D(hb.scaled_local(Vector3(4.6, 4.15, 4.2)), hpos + Vector3.UP * 1.325))
					# Thatch roof overlapping wall top cleanly (bottom at SAND_Y + 3.15)
					hut_roof_xforms.append(Transform3D(hb.scaled_local(Vector3(3.85, 2.60, 3.85)), hpos + Vector3.UP * 4.45))

			# Dense Layered Tropical Palm Trees (2 depth bands, rooted 0.65m deep into the sand, strictly clear of road & fences!)
			for band in [[16.8, 28.0, 1.00], [30.0, 58.0, 1.28]]:
				var pseed := i * 89 + int(float(band[0])) + (19 if side > 0.0 else 0)
				var d_out := float(band[0]) + _hash_f(pseed) * (float(band[1]) - float(band[0]))
				var tpos := Vector3(mid.x, SAND_Y - 0.65, mid.z) + right * (side * d_out) + fwd * ((_hash_f(pseed + 3) - 0.5) * seg_len)
				var sc := float(band[2]) * (0.84 + _hash_f(pseed + 7) * 0.42)
				var frond_reach := 4.15 * sc
				if _min_road_clearance_xz(tpos, road_pts) < 9.5 + frond_reach or Vector2(tpos.x - center.x, tpos.z - center.z).length() > 168.0:
					continue
				# Bias trunk lean AWAY from the road so trunks & fronds never overhang the fence or camera
				var outward_dir := right * side
				var outward_ang := atan2(outward_dir.z, outward_dir.x)
				var lean_ang := outward_ang + (_hash_f(pseed + 11) - 0.5) * 1.15
				var lean_dir := Vector3(cos(lean_ang), 0.0, sin(lean_ang))
				var base_seg_h := 2.45 * sc
				var est_crown := tpos + lean_dir * (base_seg_h * 0.58)
				if _min_road_clearance_xz(est_crown, road_pts) < 9.5 + frond_reach:
					continue
				var cur_p := tpos
				for k in range(3):
					var seg_h := base_seg_h + (0.65 if k == 0 else 0.0)
					var tilt := 0.10 + float(k) * 0.08
					var tb := Basis(Vector3.UP, lean_ang).rotated(Vector3(0.0, 0.0, 1.0), -tilt).scaled_local(Vector3(0.46 * sc * (1.0 - float(k) * 0.14), seg_h, 0.46 * sc * (1.0 - float(k) * 0.14)))
					var next_p := cur_p + Vector3(0.0, seg_h * cos(tilt), 0.0) + lean_dir * (seg_h * sin(tilt))
					palm_trunk_xforms.append(Transform3D(tb, (cur_p + next_p) * 0.5))
					cur_p = next_p
				# 5 radiating palm fronds at the crown
				for fk in range(5):
					var fang := lean_ang + (float(fk) / 5.0) * TAU + _hash_f(pseed + fk) * 0.3
					var fb := Basis(Vector3.UP, fang).rotated(Vector3.RIGHT, 0.42).scaled_local(Vector3(1.12 * sc, 0.18 * sc, 4.0 * sc))
					var fpos := cur_p + Basis(Vector3.UP, fang) * Vector3(0.0, 0.25 * sc, 1.75 * sc)
					if fk % 2 == 0:
						palm_leaf_xforms.append(Transform3D(fb, fpos))
					else:
						palm_leaf_lt_xforms.append(Transform3D(fb, fpos))

	# 3. 360-degree Distant Tropical Islands, Sea Cliffs & Headlands
	var isl_sand_xforms: Array[Transform3D] = []
	var isl_cliff_xforms: Array[Transform3D] = []
	var isl_green_xforms: Array[Transform3D] = []
	for i in range(20):
		var ang := (float(i) / 20.0) * TAU + _hash_f(i * 13) * 0.12
		var dist := 245.0 + _hash_f(i * 23) * 68.0
		var ir := 28.0 + _hash_f(i * 17) * 24.0
		var ih := 22.0 + _hash_f(i * 29) * 32.0
		var ipos := center + Vector3(cos(ang) * dist, 1.8, sin(ang) * dist)
		isl_sand_xforms.append(Transform3D(Basis(Vector3.UP, ang).scaled_local(Vector3(ir * 1.4, 4.5, ir * 1.15)), ipos + Vector3.UP * 1.2))
		isl_cliff_xforms.append(Transform3D(Basis(Vector3.UP, ang + 0.4).scaled_local(Vector3(ir * 0.92, ih, ir * 0.78)), ipos + Vector3.UP * (ih * 0.46)))
		isl_green_xforms.append(Transform3D(Basis(Vector3.UP, ang).scaled_local(Vector3(ir * 0.84, ih * 0.55, ir * 0.72)), ipos + Vector3.UP * (ih * 0.74)))

	var box_m := _get_mesh("box_1")
	var cyl_trunk := _get_mesh("cyl_trunk")
	var cone_m := _get_mesh("cone_6")
	var sphere_m := _get_mesh("sphere_6x4")
	var rock_m := _get_mesh("rock_6x4")

	_add_multimesh(root, box_m, foam_mat, foam_xforms, false)
	_add_multimesh(root, box_m, dune_mat, emb_xforms, false)
	_add_multimesh(root, box_m, wood_dark_mat, pier_xforms, false)
	_add_multimesh(root, box_m, wood_dark_mat, post_xforms, false)
	_add_multimesh(root, box_m, wood_mat, rail_xforms, false)
	_add_multimesh(root, cyl_trunk, palm_trunk_mat, palm_trunk_xforms, false)
	_add_multimesh(root, sphere_m, palm_leaf_mat, palm_leaf_xforms, false)
	_add_multimesh(root, sphere_m, palm_leaf_lt, palm_leaf_lt_xforms, false)
	_add_multimesh(root, box_m, wood_dark_mat, hut_base_xforms, false)
	_add_multimesh(root, box_m, hut_wall_mat, hut_wall_xforms, false)
	_add_multimesh(root, cone_m, thatch_mat, hut_roof_xforms, false)
	_add_multimesh(root, box_m, pole_mat, umb_pole_xforms, false)
	_add_multimesh(root, rock_m, dune_mat, umb_base_xforms, false)
	for ui in range(4):
		var ut: Array[Transform3D] = []
		for x in umb_top_xforms[ui]:
			ut.append(x)
		_add_multimesh(root, cone_m, umb_mats[ui], ut, false)
		var tw: Array[Transform3D] = []
		for x in towel_xforms[ui]:
			tw.append(x)
		_add_multimesh(root, box_m, umb_mats[ui], tw, false)
	_add_multimesh(root, rock_m, rock_mat, rock_xforms, false)
	_add_multimesh(root, sphere_m, shell_mat, shell_xforms, false)
	_add_multimesh(root, sphere_m, dune_mat, dune_xforms, false)
	_add_multimesh(root, sphere_m, dune_mat, isl_sand_xforms, false)
	_add_multimesh(root, cone_m, rock_mat, isl_cliff_xforms, false)
	_add_multimesh(root, sphere_m, island_green_mat, isl_green_xforms, false)

	_spawn_bright_clouds(root, center, 68.0, 14)


# ==============================================================================
# 3C. FROSTBITE CIRCUIT — Snowy Pines, Ice Cliffs, Frozen Lake, Aurora, Grounded
# ==============================================================================
static func build_freezer_environment(track_holder: Node3D, env_inst: Node, road_pts: Array[Vector3]) -> void:
	var root := Node3D.new()
	root.name = "FrostbiteRichEnvironment"
	track_holder.add_child(root)
	var center := Vector3(40.0, 0.0, 0.0)

	# Hide old empty white/grey void GLB & generic cubes completely
	if env_inst:
		_disable_shadows_recursive(env_inst)
		if env_inst is Node3D:
			(env_inst as Node3D).visible = false

	_add_scenic_horizon_ring(root, center, "freezer", 42.0, 290.0, 120.0, Color(0.88, 0.92, 0.96, 0.84))
	var snow_ground_mat := _make_tex_mat("frost_ground", TEX_FROST_SNOW, Color(0.95, 0.98, 1.0), 0.72, 28.0)
	snow_ground_mat.normal_texture = PBR.get_snow_sparkle_normal()
	snow_ground_mat.normal_scale = 0.58
	snow_ground_mat.clearcoat_enabled = true
	snow_ground_mat.clearcoat = 0.28
	var snow_matte_mat := _make_real_pbr_mat("frost_snow_matte", "Snow010A", Color(0.96, 0.99, 1.03), 0.30, 0.0, 0.0, Color.BLACK, 0.0, false)
	var snow_cap_near_mat := _make_real_pbr_mat("frost_snow_cap_near", "Snow010A", Color(0.90, 0.95, 1.0), 0.30, 0.0, 0.0, Color.BLACK, 0.0, false)
	var snow_cap_far_mat := _make_real_pbr_mat("frost_snow_cap_far", "Snow010A", Color(0.78, 0.86, 0.96), 0.30, 0.0, 0.0, Color.BLACK, 0.0, false)
	var cliff_mat := _make_tex_mat("frost_cliff", TEX_MOUNTAIN_CLIFF, Color(0.72, 0.82, 0.94), 0.84, 4.0)
	var cliff_far_mat := _make_tex_mat("frost_cliff_far", TEX_MOUNTAIN_CLIFF, Color(0.56, 0.70, 0.86), 0.90, 3.0)
	var lake_mat := _make_color_mat("frost_lake", Color(0.56, 0.84, 0.98), 0.10, 0.12, Color(0.18, 0.44, 0.68), 0.25)
	lake_mat.clearcoat_enabled = true
	lake_mat.clearcoat = 0.90
	var glacier_mat := _make_color_mat("frost_glacier_rock", Color(0.46, 0.68, 0.86), 0.45, 0.06)
	glacier_mat.clearcoat_enabled = true
	glacier_mat.clearcoat = 0.35
	var rail_ice_mat := _make_color_mat("frost_rail", Color(0.74, 0.90, 0.98), 0.28, 0.20)
	var post_ice_mat := _make_color_mat("frost_post", Color(0.28, 0.42, 0.56), 0.48, 0.32)
	var lantern_mat := _make_color_mat("frost_lantern", Color(0.42, 0.96, 1.0), 0.15, 0.0, Color(0.32, 0.92, 1.0), 1.85)
	var pine_dark_mat := _make_real_pbr_mat("frost_pine_dark", "Grass004", Color(0.24, 0.54, 0.40), 0.55, 0.0, 0.0, Color.BLACK, 0.0, false)
	var pine_snow_mat := _make_real_pbr_mat("frost_pine_snow", "Snow010A", Color(0.94, 0.98, 1.02), 0.45, 0.0, 0.0, Color.BLACK, 0.0, false)
	var bark_mat := _make_color_mat("frost_bark", Color(0.28, 0.21, 0.16), 0.92)

	# 1. Grounded snowy terrain floor extending to the horizon (top surface at y = 4.15)
	const SNOW_Y := 4.15
	var ground := MeshInstance3D.new()
	ground.mesh = _get_mesh("disc_380")
	ground.position = center + Vector3(0.0, SNOW_Y - 0.5, 0.0)
	ground.material_override = snow_ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ground)

	# 2. Glossy Frozen Glacial Lake in the central valley basin
	var lake := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 64.0
	lm.bottom_radius = 64.0
	lm.height = 0.4
	lm.radial_segments = 28
	lake.mesh = lm
	lake.position = center + Vector3(-2.0, 4.02, 2.0)
	lake.material_override = lake_mat
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lake)

	var rail_xforms: Array[Transform3D] = []
	var post_xforms: Array[Transform3D] = []
	var lantern_xforms: Array[Transform3D] = []
	var pier_xforms: Array[Transform3D] = []
	var snowbank_xforms: Array[Transform3D] = []
	var glacier_xforms: Array[Transform3D] = []
	var trunk_xforms: Array[Transform3D] = []
	var pine_low_xforms: Array[Transform3D] = []
	var pine_top_xforms: Array[Transform3D] = []

	var n := road_pts.size()
	var frames := _compute_road_frames(road_pts)
	var fwds: Array[Vector3] = frames["fwds"]
	var rights: Array[Vector3] = frames["rights"]

	for i in range(n):
		var i_next := (i + 1) % n
		var p0 := road_pts[i]
		var p1 := road_pts[i_next]
		var seg := p1 - p0
		var horiz := Vector3(seg.x, 0.0, seg.z)
		var seg_len := horiz.length()
		if seg_len < 0.3:
			continue
		var fwd := horiz / seg_len
		var right := fwd.cross(Vector3.UP).normalized()
		var flat_basis := Basis(right, Vector3.UP, -fwd).orthonormalized()
		var mid := (p0 + p1) * 0.5

		# Grounded ice-stone bridge piers under all elevated track sections
		if mid.y > 5.8 and i % 2 == 0:
			var pier_h := mid.y - 2.4
			for ps: float in [-4.8, 4.8]:
				pier_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(1.5, pier_h, 1.5)), Vector3(mid.x, 2.4 + pier_h * 0.5, mid.z) + right * ps))
			pier_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(12.2, 0.9, 1.4)), Vector3(mid.x, mid.y - 0.82, mid.z)))

		for side: float in [-1.0, 1.0]:
			var rail_off := 6.38 * side
			var e0 := p0 + rights[i] * rail_off
			var e1 := p1 + rights[i_next] * rail_off

			# Frosted icy guardrails + glowing cyan ice-lantern posts
			if not _is_shortcut_gap(i, side):
				rail_xforms.append(_make_segment_xform(e0, e1, 0.72, 0.22, 0.42, 0.08))
				var pb := Basis(rights[i], Vector3.UP, -fwds[i]).orthonormalized().scaled_local(Vector3(0.24, 1.24, 0.24))
				post_xforms.append(Transform3D(pb, e0 + Vector3.UP * 0.56))
				if i % 3 == 0:
					lantern_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.26, 0.26, 0.26)), e0 + Vector3.UP * 1.28))

			# Powdery snowbanks hugging LOW road shoulders only (never floating beside elevated bridges!)
			if mid.y <= 5.8 and i % 2 == 0:
				var sbs := 1.8 + _hash_f(i * 23) * 1.6
				var sb_pos := Vector3(mid.x, 4.05, mid.z) + right * (side * (8.6 + _hash_f(i * 19 + int(side * 5)) * 3.4))
				if _min_road_clearance_xz(sb_pos, road_pts) >= 7.4 + sbs * 1.55:
					snowbank_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(sbs * 1.55, sbs * 0.58, sbs * 1.38)), sb_pos))

			# Firmly grounded glacial ice-boulder outcrops embedded deep into the snow floor (zero floating shards!)
			if (i + (1 if side > 0.0 else 0)) % 3 == 0:
				var gh := 2.8 + _hash_f(i * 41 + int(side * 7)) * 3.8
				var gr := 2.6 + _hash_f(i * 17) * 2.8
				var g_dist := 16.5 + _hash_f(i * 31 + int(side * 9)) * 16.0
				var gpos := Vector3(mid.x, SNOW_Y, mid.z) + right * (side * g_dist)
				if _min_road_clearance_xz(gpos, road_pts) >= 8.2 + gr * 1.25:
					var gyaw := _hash_f(i * 11) * TAU
					# rock_m height is 1.6 (half-height 0.8*gh); placing at SNOW_Y + 0.22*gh embeds 0.58*gh firmly underground
					var gb := Basis(Vector3.UP, gyaw).scaled_local(Vector3(gr, gh, gr * 0.88))
					glacier_xforms.append(Transform3D(gb, Vector3(gpos.x, SNOW_Y + gh * 0.22, gpos.z)))
					# Matching snowdrift collar around the boulder base
					snowbank_xforms.append(Transform3D(Basis(Vector3.UP, gyaw).scaled_local(Vector3(gr * 1.35, 1.15, gr * 1.22)), Vector3(gpos.x, SNOW_Y - 0.10, gpos.z)))

			# Dense Multi-Tiered Snow-Covered Pine Forests (detailed 4-tier scalloped boughs + snow caps, grounded cleanly!)
			for band in [[14.2, 26.0, 1.04], [29.0, 74.0, 1.44]]:
				var tseed := i * 83 + int(float(band[0])) + (17 if side > 0.0 else 0)
				var d_out := float(band[0]) + _hash_f(tseed) * (float(band[1]) - float(band[0]))
				var tpos := Vector3(mid.x, 4.0, mid.z) + right * (side * d_out) + fwd * ((_hash_f(tseed + 3) - 0.5) * seg_len)
				var sc := float(band[2]) * (0.82 + _hash_f(tseed + 7) * 0.46)
				if _min_road_clearance_xz(tpos, road_pts) < 9.8 + 3.05 * sc:
					continue
				# Keep frozen lake open in center
				if Vector2(tpos.x - (center.x - 2.0), tpos.z - (center.z + 2.0)).length() < 62.0:
					continue
				var base_yaw := _hash_f(tseed + 11) * TAU
				var lean_x := (_hash_f(tseed + 13) - 0.5) * 0.06
				var lean_z := (_hash_f(tseed + 17) - 0.5) * 0.06
				var tree_rot := Basis(Vector3.UP, base_yaw).rotated(Vector3.RIGHT, lean_x).rotated(Vector3.FORWARD, lean_z)
				var th := 5.2 * sc
				trunk_xforms.append(Transform3D(tree_rot.scaled_local(Vector3(0.46 * sc, th, 0.46 * sc)), Vector3(tpos.x, 4.0 + th * 0.46, tpos.z)))
				# 4 graduated overlapping sculpted evergreen bough tiers with matching snow-draped mantles
				var tier_specs := [
					[3.05, 2.75, 2.75, 0.0],
					[2.45, 2.55, 4.45, 0.39],
					[1.82, 2.35, 6.00, 0.78],
					[1.18, 2.15, 7.35, 1.18],
				]
				for ti in range(tier_specs.size()):
					var ts: Array = tier_specs[ti]
					var tw := float(ts[0]) * sc
					var t_h := float(ts[1]) * sc
					var ty := 4.0 + float(ts[2]) * sc
					var tier_b := Basis(Vector3.UP, base_yaw + float(ts[3])).rotated(Vector3.RIGHT, lean_x).rotated(Vector3.FORWARD, lean_z)
					pine_low_xforms.append(Transform3D(tier_b.scaled_local(Vector3(tw, t_h, tw)), Vector3(tpos.x, ty, tpos.z)))
					pine_top_xforms.append(Transform3D(tier_b.scaled_local(Vector3(tw * 1.02, t_h * 0.92, tw * 1.02)), Vector3(tpos.x, ty + t_h * 0.08, tpos.z)))

	# 3. 360-degree Unified Snow-Capped Arctic Mountains (snow cap is part of the mountain mesh — zero detachment!)
	var peak_near_xforms: Array[Transform3D] = []
	var peak_far_xforms: Array[Transform3D] = []
	for i in range(30):
		var ang := (float(i) / 30.0) * TAU
		var outer := (i % 2 == 1)
		var dist := (295.0 if outer else 220.0) + _hash_f(i * 19) * 34.0
		var h := (110.0 if outer else 72.0) + _hash_f(i * 29) * 44.0
		var r := (54.0 if outer else 38.0) + _hash_f(i * 13) * 18.0
		# Ground every mountain base 6m below SNOW_Y so there is never a gap at the horizon
		var ppos := center + Vector3(cos(ang) * dist, SNOW_Y - 6.0 + h * 0.5, sin(ang) * dist)
		var yaw := _hash_f(i * 7) * TAU
		var pb := Basis(Vector3.UP, yaw).scaled_local(Vector3(r, h, r * 0.88))
		if outer:
			peak_far_xforms.append(Transform3D(pb, ppos))
		else:
			peak_near_xforms.append(Transform3D(pb, ppos))

	var near_peak_mesh := _build_snowcapped_mountain_mesh(cliff_mat, snow_cap_near_mat)
	var far_peak_mesh := _build_snowcapped_mountain_mesh(cliff_far_mat, snow_cap_far_mat)

	var box_m := _get_mesh("box_1")
	var cyl_trunk := _get_mesh("cyl_trunk")
	var pine_bough_m := _get_mesh("pine_bough_tier")
	var pine_snow_m := _get_mesh("pine_snow_cap")
	var sphere_m := _get_mesh("sphere_6x4")
	var rock_m := _get_mesh("rock_6x4")

	_add_multimesh(root, box_m, rail_ice_mat, rail_xforms, false)
	_add_multimesh(root, box_m, post_ice_mat, post_xforms, false)
	_add_multimesh(root, sphere_m, lantern_mat, lantern_xforms, false)
	_add_multimesh(root, box_m, cliff_mat, pier_xforms, false)
	_add_multimesh(root, rock_m, snow_matte_mat, snowbank_xforms, false)
	_add_multimesh(root, rock_m, glacier_mat, glacier_xforms, false)
	_add_multimesh(root, cyl_trunk, bark_mat, trunk_xforms, false)
	_add_multimesh(root, pine_bough_m, pine_dark_mat, pine_low_xforms, false)
	_add_multimesh(root, pine_snow_m, pine_snow_mat, pine_top_xforms, false)
	_add_multimesh(root, near_peak_mesh, null, peak_near_xforms, false)
	_add_multimesh(root, far_peak_mesh, null, peak_far_xforms, false)


# ==============================================================================
# 3D. NEON CITY NIGHTS — Realistic 3D Architectural Buildings, Storefronts, Wet Highway
# ==============================================================================
static func _make_neon_arch_mat(key: String, tex_path: String, tint: Color, roughness: float, metallic: float = 0.0, use_vcol: bool = true, clearcoat: float = 0.0, em_tex_path: String = "", em_col: Color = Color.BLACK, em_energy: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	if tex_path != "":
		var t := _load_tex(tex_path)
		if t != null:
			m.albedo_texture = t
			PBR.apply_pbr_detail(m, t, key, 2.4, 0.78, 0.58)
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metallic
	m.vertex_color_use_as_albedo = use_vcol
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.08
	if em_energy > 0.0:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_energy
		if em_tex_path != "":
			var et := _load_tex(em_tex_path)
			if et != null:
				m.emission_texture = et
	_mat_cache[key] = m
	return m


static func _get_neon_building_mesh(archetype_idx: int) -> Mesh:
	var cache_key := "neon_arch_bldg_%d" % archetype_idx
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key] as Mesh

	var glb_path := NEON_SKYLINE_GLB
	var awning_col := Color(0.16, 0.38, 0.54)
	var accent_col := Color(0.18, 0.90, 1.0)
	if archetype_idx >= 0:
		var info: Dictionary = NEON_BLDG_GLBS[archetype_idx % NEON_BLDG_GLBS.size()]
		glb_path = str(info["path"])
		awning_col = info["awning"]
		accent_col = info["accent"]

	if not ResourceLoader.exists(glb_path):
		return _get_mesh("box_1")
	var scn := ResourceLoader.load(glb_path) as PackedScene
	if scn == null:
		return _get_mesh("box_1")

	var inst := scn.instantiate()
	var mi := inst.find_child("*", true, false) as MeshInstance3D
	if mi == null:
		for c in inst.get_children():
			if c is MeshInstance3D:
				mi = c as MeshInstance3D
				break
	if mi == null or mi.mesh == null:
		inst.free()
		return _get_mesh("box_1")

	var mesh := mi.mesh.duplicate() as Mesh
	inst.free()

	var mat_brick := _make_neon_arch_mat("na_brick", TEX_NEON_BRICK, Color(0.94, 0.88, 0.85), 0.86, 0.02, true)
	var mat_conc := _make_neon_arch_mat("na_conc", TEX_NEON_CONCRETE, Color(0.80, 0.84, 0.92), 0.80, 0.04, true)
	var mat_trim := _make_neon_arch_mat("na_trim", TEX_NEON_CONCRETE, Color(0.90, 0.93, 0.98), 0.76, 0.05, true)
	var mat_metal := _make_neon_arch_mat("na_metal", TEX_NEON_METAL, Color(0.64, 0.70, 0.80), 0.40, 0.65, true)
	var mat_glass_dark := _make_neon_arch_mat("na_glass_dark", "", Color(0.11, 0.19, 0.32), 0.08, 0.40, false, 0.95, "", Color(0.06, 0.12, 0.24), 0.22)
	var mat_win_lit := _make_neon_arch_mat("na_win_lit", TEX_NEON_WINDOW_LIT, Color(0.92, 0.90, 0.86), 0.14, 0.12, false, 0.78, TEX_NEON_WINDOW_LIT, Color(1.0, 0.90, 0.78), 0.98)
	var mat_awning := _make_neon_arch_mat("na_awning_%d" % archetype_idx, TEX_NEON_METAL, awning_col, 0.68, 0.12, true)
	var mat_sign := _make_neon_arch_mat("na_sign", TEX_NEON_SIGNS, Color(0.84, 0.84, 0.88), 0.22, 0.0, false, 0.30, TEX_NEON_SIGNS, Color(1.0, 1.0, 1.0), 1.38)
	var mat_accent := _make_neon_arch_mat("na_accent_%d" % archetype_idx, "", accent_col, 0.16, 0.0, false, 0.0, "", accent_col, 1.95)
	var mat_sidewalk := _make_neon_arch_mat("na_sidewalk", TEX_NEON_SIDEWALK, Color(0.86, 0.90, 0.96), 0.42, 0.06, true, 0.42)

	var mat_lookup := {
		"MatWallBrick": mat_brick,
		"MatWallConcrete": mat_conc,
		"MatTrimConcrete": mat_trim,
		"MatMetalDark": mat_metal,
		"MatGlassDark": mat_glass_dark,
		"MatWindowLit": mat_win_lit,
		"MatAwning": mat_awning,
		"MatNeonSign": mat_sign,
		"MatNeonAccent": mat_accent,
		"MatSidewalk": mat_sidewalk,
	}

	for s in range(mesh.get_surface_count()):
		var orig := mesh.surface_get_material(s)
		if orig != null and mat_lookup.has(orig.resource_name):
			mesh.surface_set_material(s, mat_lookup[orig.resource_name])

	_mesh_cache[cache_key] = mesh
	return mesh


static func build_neon_environment(track_holder: Node3D, env_inst: Node, road_pts: Array[Vector3]) -> void:
	var root := Node3D.new()
	root.name = "NeonCityRichEnvironment"
	track_holder.add_child(root)
	var center := Vector3(40.0, 0.0, 0.0)
	var ground_y := 3.6

	if env_inst:
		_disable_shadows_recursive(env_inst)
		if env_inst is Node3D:
			(env_inst as Node3D).visible = false

	_add_scenic_horizon_ring(root, center, "neon", 46.0, 290.0, 125.0, Color(0.64, 0.68, 0.80, 0.75))
	# Wet reflective midnight urban pavement floor with crisp world-triplanar concrete paving-stone texture
	var city_ground_mat := _make_tex_mat("neon_ground_wet_v3", TEX_NEON_SIDEWALK, Color(0.52, 0.56, 0.64), 0.28, 1.0, 0.10)
	city_ground_mat.roughness_texture = PBR.get_wet_puddle_roughness()
	city_ground_mat.uv1_triplanar = true
	city_ground_mat.uv1_world_triplanar = true
	city_ground_mat.uv1_scale = Vector3(0.24, 0.24, 0.24)
	city_ground_mat.clearcoat_enabled = true
	city_ground_mat.clearcoat = 0.38
	city_ground_mat.clearcoat_roughness = 0.16
	var concrete_mat := _make_tex_mat("neon_concrete_tex", TEX_NEON_CONCRETE, Color(0.68, 0.72, 0.80), 0.76, 2.0, 0.08)
	var steel_mat := _make_tex_mat("neon_steel_tex", TEX_NEON_METAL, Color(0.55, 0.62, 0.74), 0.38, 2.0, 0.65)
	var neon_cyan := _make_color_mat("neon_cyan", Color(0.16, 0.96, 1.0), 0.15, 0.0, Color(0.12, 0.92, 1.0), 2.2)
	var neon_mag := _make_color_mat("neon_mag", Color(1.0, 0.18, 0.82), 0.15, 0.0, Color(1.0, 0.14, 0.78), 2.2)
	var neon_white := _make_color_mat("neon_lamp_w", Color(0.95, 0.97, 1.0), 0.12, 0.0, Color(0.88, 0.95, 1.0), 2.4)
	var cone_orange := _make_color_mat("neon_cone_org", Color(0.98, 0.42, 0.06), 0.34, 0.0, Color(0.95, 0.30, 0.03), 0.25)
	var cone_white := _make_color_mat("neon_cone_wht", Color(0.98, 0.99, 1.0), 0.18, 0.0, Color(0.94, 0.97, 1.0), 0.95)
	var cone_base_mat := _make_color_mat("neon_cone_base", Color(0.14, 0.16, 0.20), 0.78, 0.08)

	# 1. Wet Reflective Midnight City Plaza Floor
	var floor_disc := MeshInstance3D.new()
	floor_disc.mesh = _get_mesh("disc_380")
	floor_disc.position = center + Vector3(0.0, ground_y - 0.5, 0.0)
	floor_disc.material_override = city_ground_mat
	floor_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(floor_disc)

	# Crisp world-triplanar concrete paving-stone sidewalk material (unstretched realistic stone slabs, zero pink/cyan mats!)
	var sidewalk_mat := _make_tex_mat("neon_sidewalk_paver_v4", TEX_NEON_SIDEWALK, Color(0.95, 0.96, 1.0), 0.54, 1.0, 0.04)
	sidewalk_mat.uv1_triplanar = true
	sidewalk_mat.uv1_world_triplanar = true
	sidewalk_mat.uv1_scale = Vector3(0.36, 0.36, 0.36)
	sidewalk_mat.clearcoat_enabled = true
	sidewalk_mat.clearcoat = 0.18
	sidewalk_mat.clearcoat_roughness = 0.24
	var curb_mat := _make_tex_mat("neon_curb_stone_v4", TEX_NEON_CONCRETE, Color(0.94, 0.96, 0.99), 0.60, 1.0, 0.04)
	curb_mat.uv1_triplanar = true
	curb_mat.uv1_world_triplanar = true
	curb_mat.uv1_scale = Vector3(0.40, 0.40, 0.40)
	var drain_mat := _make_color_mat("neon_drain_grate", Color(0.18, 0.21, 0.28), 0.32, 0.80)
	var prop_iron := _make_color_mat("neon_prop_iron", Color(0.36, 0.42, 0.52), 0.34, 0.65)
	var prop_chrome := _make_color_mat("neon_prop_chrome", Color(0.76, 0.82, 0.90), 0.24, 0.78)
	var planter_leaf := _make_color_mat("neon_planter_leaf", Color(0.16, 0.54, 0.28), 0.74)
	var hydrant_red := _make_color_mat("neon_hydrant_red", Color(0.96, 0.18, 0.20), 0.24, 0.20, Color(0.45, 0.04, 0.04), 0.18)
	var bin_teal := _make_color_mat("neon_bin_teal", Color(0.24, 0.58, 0.64), 0.34, 0.42)
	var wood_bench := _make_color_mat("neon_bench_wood", Color(0.64, 0.42, 0.22), 0.68)

	var barrier_xforms: Array[Transform3D] = []
	var rail_cyan_xforms: Array[Transform3D] = []
	var rail_mag_xforms: Array[Transform3D] = []
	var pier_xforms: Array[Transform3D] = []
	var pole_xforms: Array[Transform3D] = []
	var lamp_xforms: Array[Transform3D] = []
	var cone_xforms: Array[Transform3D] = []
	var cone_collar_xforms: Array[Transform3D] = []
	var cone_base_xforms: Array[Transform3D] = []
	var sidewalk_xforms: Array[Transform3D] = []
	var curb_xforms: Array[Transform3D] = []
	var drain_xforms: Array[Transform3D] = []
	var prop_iron_xforms: Array[Transform3D] = []
	var prop_chrome_xforms: Array[Transform3D] = []
	var shrub_xforms: Array[Transform3D] = []
	var hydrant_xforms: Array[Transform3D] = []
	var hydrant_dome_xforms: Array[Transform3D] = []
	var bin_xforms: Array[Transform3D] = []
	var bin_dome_xforms: Array[Transform3D] = []
	var bench_xforms: Array[Transform3D] = []

	# 5 instanced transform arrays — one per detailed 3D architectural building archetype!
	var arch_xforms: Array = []
	for _a in range(NEON_BLDG_GLBS.size()):
		var arr: Array[Transform3D] = []
		arch_xforms.append(arr)

	# Track placed building footprints (x, radius, z) so buildings never intersect each other
	var placed_footprints: Array[Vector3] = []

	var n := road_pts.size()
	var frames := _compute_road_frames(road_pts)
	var fwds: Array[Vector3] = frames["fwds"]
	var rights: Array[Vector3] = frames["rights"]

	for i in range(n):
		var i_next := (i + 1) % n
		var p0 := road_pts[i]
		var p1 := road_pts[i_next]
		var seg := p1 - p0
		var horiz := Vector3(seg.x, 0.0, seg.z)
		var seg_len := horiz.length()
		if seg_len < 0.3:
			continue
		var fwd := horiz / seg_len
		var right := fwd.cross(Vector3.UP).normalized()
		var flat_basis := Basis(right, Vector3.UP, -fwd).orthonormalized()
		var mid := (p0 + p1) * 0.5

		# Elevated Highway Viaduct Piers & Crossbeams
		if mid.y > 5.4 and i % 2 == 0:
			var pier_h := mid.y - (ground_y - 0.8)
			pier_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(3.4, pier_h, 2.2)), Vector3(mid.x, (ground_y - 0.8) + pier_h * 0.5, mid.z)))
			pier_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(12.8, 1.05, 1.8)), Vector3(mid.x, mid.y - 0.82, mid.z)))

		for side: float in [-1.0, 1.0]:
			var off := 6.38 * side
			var e0 := p0 + rights[i] * off
			var e1 := p1 + rights[i_next] * off

			# Concrete Jersey Highway Barriers + Glowing Neon Edge Strips
			if not _is_shortcut_gap(i, side):
				barrier_xforms.append(_make_segment_xform(e0, e1, 0.42, 0.44, 0.86, 0.10))
				if side > 0.0:
					rail_cyan_xforms.append(_make_segment_xform(e0, e1, 0.94, 0.14, 0.14, 0.08))
				else:
					rail_mag_xforms.append(_make_segment_xform(e0, e1, 0.94, 0.14, 0.14, 0.08))

			# Raised Textured Concrete Paver Sidewalk & Crisp Granite Curbstone Strip along urban avenues
			var sw_center := Vector3(mid.x, ground_y + 0.16, mid.z) + right * (side * 14.5)
			if _min_road_clearance_xz(sw_center, road_pts) >= 10.2:
				var sw_top := ground_y + 0.33
				# Continuous textured sidewalk deck + crisp raised granite curb edge + expansion joints
				sidewalk_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(13.8, 0.34, seg_len + 0.75)), sw_center))
				var curb_pos := Vector3(mid.x, ground_y + 0.26, mid.z) + right * (side * 7.85)
				curb_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.82, 0.48, seg_len + 0.45)), curb_pos))
				# Tactile concrete slab expansion joints across the sidewalk
				curb_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(13.2, 0.03, 0.22)), Vector3(mid.x, sw_top + 0.012, mid.z) + right * (side * 14.5)))
				# Outer alley/plaza paved walkway extending between buildings
				var alley_pos := Vector3(mid.x, ground_y + 0.12, mid.z) + right * (side * 28.0)
				if _min_road_clearance_xz(alley_pos, road_pts) >= 16.0:
					sidewalk_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(15.5, 0.26, seg_len + 0.8)), alley_pos))

				# Detailed recessed storm drain grates with cast-iron bars along the curb gutter every 2nd segment
				if i % 2 == 0:
					var drain_pos := Vector3(mid.x, sw_top + 0.016, mid.z) + right * (side * 8.65)
					drain_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(1.10, 0.04, 1.65)), drain_pos))
					for bar_z: float in [-0.52, -0.18, 0.18, 0.52]:
						curb_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.92, 0.055, 0.10)), drain_pos + fwd * bar_z))

				# Grounded Red Fire Hydrants with rounded dome cap, chrome nozzles & base flange along the curb every 3rd segment
				if (i + (1 if side > 0.0 else 0)) % 3 == 0:
					var hyd_pos := Vector3(mid.x, sw_top, mid.z) + right * (side * 9.35) + fwd * 1.4
					if _min_road_clearance_xz(hyd_pos, road_pts) >= 8.8:
						hydrant_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.28, 0.82, 0.28)), hyd_pos + Vector3(0.0, 0.41, 0.0)))
						hydrant_dome_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.24, 0.18, 0.24)), hyd_pos + Vector3(0.0, 0.84, 0.0)))
						prop_chrome_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.56, 0.14, 0.14)), hyd_pos + Vector3(0.0, 0.58, 0.0)))
						prop_chrome_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.40, 0.09, 0.40)), hyd_pos + Vector3(0.0, 0.045, 0.0)))

				# Grounded Cylindrical Street Trash Bins with domed chrome lid near the curb on alternating segments
				if (i + (2 if side > 0.0 else 0)) % 3 == 1:
					var bin_pos := Vector3(mid.x, sw_top, mid.z) + right * (side * 10.6) - fwd * 1.1
					if _min_road_clearance_xz(bin_pos, road_pts) >= 9.6:
						bin_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.38, 0.94, 0.38)), bin_pos + Vector3(0.0, 0.47, 0.0)))
						bin_dome_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.36, 0.22, 0.36)), bin_pos + Vector3(0.0, 0.96, 0.0)))
						prop_chrome_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.58, 0.07, 0.58)), bin_pos + Vector3(0.0, 0.035, 0.0)))

				# Grounded street furniture along sidewalk (wooden park benches & sculpted stone planters with rounded shrubs — ZERO black box props!)
				var prop_kind := (i + (1 if side > 0.0 else 0)) % 2
				var prop_pos := Vector3(mid.x, sw_top, mid.z) + right * (side * 15.2)
				if _min_road_clearance_xz(prop_pos, road_pts) >= 13.6:
					if prop_kind == 0:
						# Wooden park bench with slatted seat, backrest, armrests & wrought-iron leg frames
						bench_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.76, 0.13, 2.35)), prop_pos + Vector3(0.0, 0.48, 0.0)))
						bench_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.13, 0.44, 2.35)), prop_pos + right * (side * 0.34) + Vector3(0.0, 0.78, 0.0)))
						for leg_z: float in [-0.94, 0.94]:
							prop_iron_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.72, 0.46, 0.12)), prop_pos + fwd * leg_z + Vector3(0.0, 0.23, 0.0)))
							prop_iron_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.74, 0.10, 0.10)), prop_pos + fwd * leg_z + Vector3(0.0, 0.66, 0.0)))
					else:
						# Stone street planter box with 3 rounded organic foliage shrub clusters
						curb_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(1.55, 0.74, 2.9)), prop_pos + Vector3(0.0, 0.37, 0.0)))
						curb_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(1.72, 0.12, 3.06)), prop_pos + Vector3(0.0, 0.76, 0.0)))
						shrub_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.68, 0.56, 0.72)), prop_pos + Vector3(0.0, 1.02, 0.0)))
						shrub_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.54, 0.44, 0.58)), prop_pos + fwd * 0.78 + Vector3(0.0, 0.94, 0.0)))
						shrub_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.54, 0.44, 0.58)), prop_pos - fwd * 0.78 + Vector3(0.0, 0.94, 0.0)))

			# Overhead festoon string-light cables spanning across the street (matching ref_neon.jpg)
			if i >= 2 and i % 5 == 0 and side > 0.0:
				var wire_y := mid.y + 8.9
				pole_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(18.5, 0.05, 0.05)), Vector3(mid.x, wire_y, mid.z)))
				for bi in range(7):
					var t := (float(bi) / 6.0) * 2.0 - 1.0
					var sag := (1.0 - t * t) * 0.65
					var bulb_pos := Vector3(mid.x, wire_y - sag - 0.08, mid.z) + right * (t * 8.2)
					lamp_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.22, 0.22, 0.22)), bulb_pos))

			# Sleek Overhanging Street Lights firmly grounded into sidewalk slab with base flange (every 3rd segment)
			if (i + (1 if side > 0.0 else 0)) % 3 == 0:
				var pole_base := e0 + rights[i] * (side * 2.45)
				if _min_road_clearance_xz(pole_base, road_pts) >= 8.4:
					var sb := Basis(rights[i], Vector3.UP, -fwds[i]).orthonormalized()
					var pole_bot_y := minf(pole_base.y, ground_y)
					var pole_top_y := pole_base.y + 8.6
					var pole_h := pole_top_y - pole_bot_y
					pole_xforms.append(Transform3D(sb.scaled_local(Vector3(0.22, pole_h, 0.22)), Vector3(pole_base.x, pole_bot_y + pole_h * 0.5, pole_base.z)))
					pole_xforms.append(Transform3D(sb.scaled_local(Vector3(0.54, 0.34, 0.54)), Vector3(pole_base.x, pole_bot_y + 0.25, pole_base.z)))
					var arm_pos := Vector3(pole_base.x, pole_top_y - 0.15, pole_base.z) - rights[i] * (side * 2.05)
					pole_xforms.append(Transform3D(sb.scaled_local(Vector3(4.2, 0.18, 0.18)), arm_pos))
					lamp_xforms.append(Transform3D(sb.scaled_local(Vector3(0.95, 0.18, 0.45)), Vector3(pole_base.x, pole_top_y - 0.32, pole_base.z) - rights[i] * (side * 3.85)))

			# Miniature toy-car-scale Traffic Cones (~0.42m tall, < half car height) with bright reflective white collar & grounded square rubber base
			if i >= 3 and i <= n - 3 and i % 4 == 0:
				var cpos := e0 - rights[i] * (side * 0.52)
				cone_base_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(0.36, 0.06, 0.36)), cpos + Vector3.UP * 0.03))
				cone_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.40, 0.40, 0.40)), cpos + Vector3.UP * 0.24))
				cone_collar_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(0.41, 0.40, 0.41)), cpos + Vector3.UP * 0.27))

			# Band 1 (Roadside Avenue: facing the street!) & Band 2 (Downtown Midground Blocks)
			for band_idx in range(2):
				if band_idx == 1 and (i % 2 != 0):
					continue
				var bseed := i * 131 + band_idx * 47 + (29 if side > 0.0 else 0)
				var arch_idx := (i * 3 + band_idx * 2 + (1 if side > 0.0 else 0)) % NEON_BLDG_GLBS.size()
				var info: Dictionary = NEON_BLDG_GLBS[arch_idx]

				var sx := (0.92 + _hash_f(bseed + 3) * 0.22) * (1.0 if band_idx == 0 else 1.24)
				var sy := (0.96 + _hash_f(bseed + 5) * 0.34) * (1.0 if band_idx == 0 else 1.34)
				var sz := (0.92 + _hash_f(bseed + 7) * 0.20) * (1.0 if band_idx == 0 else 1.22)
				# Ensure buildings beside elevated highway rise nicely above road level
				if mid.y > 10.0 and band_idx == 0:
					sy = maxf(sy, 1.22)

				var eff_w := float(info["w"]) * sx
				var eff_d := float(info["d"]) * sz
				var half_diag := sqrt(eff_w * eff_w + eff_d * eff_d) * 0.5 + 1.4

				var d_min := (19.5 + half_diag) if band_idx == 0 else (46.0 + half_diag)
				var d_max := (26.5 + half_diag) if band_idx == 0 else (72.0 + half_diag)
				var d_out := d_min + _hash_f(bseed) * (d_max - d_min)
				var bpos := Vector3(mid.x, ground_y, mid.z) + right * (side * d_out) + fwd * ((_hash_f(bseed + 9) - 0.5) * seg_len)

				# Strict road & chase-camera turn-sweep clearance check (zero camera/foreground clipping!)
				if _min_road_clearance_xz(bpos, road_pts) < 16.5 + half_diag:
					continue

				# Prevent buildings from clipping into each other
				var overlaps := false
				for fp in placed_footprints:
					var dx := bpos.x - fp.x
					var dz := bpos.z - fp.z
					var min_sep := (half_diag + fp.y) * 0.86
					if dx * dx + dz * dz < min_sep * min_sep:
						overlaps = true
						break
				if overlaps:
					continue
				placed_footprints.append(Vector3(bpos.x, half_diag, bpos.z))

				# Align building storefront (+Z face) to face directly toward the highway avenue!
				var to_road := Vector3(mid.x - bpos.x, 0.0, mid.z - bpos.z).normalized()
				var facing_yaw := atan2(to_road.x, to_road.z)
				# Slight 90-degree variation on midground blocks for organic city grid
				if band_idx == 1 and _hash_f(bseed + 13) > 0.5:
					facing_yaw += PI * 0.5
				var bb := Basis(Vector3.UP, facing_yaw).scaled_local(Vector3(sx, sy, sz))
				(arch_xforms[arch_idx] as Array[Transform3D]).append(Transform3D(bb, bpos))

	# 2. 360-degree Distant Downtown Skyline Ring using lightweight framed skyline towers!
	var skyline_xforms: Array[Transform3D] = []
	for i in range(28):
		var ang := (float(i) / 28.0) * TAU
		var dist := 190.0 + _hash_f(i * 19) * 58.0
		var pos := center + Vector3(cos(ang) * dist, ground_y, sin(ang) * dist)
		if _min_road_clearance_xz(pos, road_pts) < 42.0:
			continue
		var s_xz := 1.45 + _hash_f(i * 11) * 0.75
		var s_y := 1.35 + _hash_f(i * 23) * 1.15
		var bb := Basis(Vector3.UP, ang + PI).scaled_local(Vector3(s_xz, s_y, s_xz))
		skyline_xforms.append(Transform3D(bb, pos))

	var box_m := _get_mesh("box_1")
	var cone_m := _get_mesh("cone_traffic")
	var collar_m := _get_mesh("cone_collar")
	var cyl_m := _get_mesh("pillar_6")
	var sph_m := _get_mesh("sphere_6x4")

	_add_multimesh(root, box_m, concrete_mat, barrier_xforms, false)
	_add_multimesh(root, box_m, neon_cyan, rail_cyan_xforms, false)
	_add_multimesh(root, box_m, neon_mag, rail_mag_xforms, false)
	_add_multimesh(root, box_m, concrete_mat, pier_xforms, false)
	_add_multimesh(root, box_m, steel_mat, pole_xforms, false)
	_add_multimesh(root, box_m, neon_white, lamp_xforms, false)
	_add_multimesh(root, box_m, cone_base_mat, cone_base_xforms, false)
	_add_multimesh(root, cone_m, cone_orange, cone_xforms, false)
	_add_multimesh(root, collar_m, cone_white, cone_collar_xforms, false)
	_add_multimesh(root, box_m, sidewalk_mat, sidewalk_xforms, false)
	_add_multimesh(root, box_m, curb_mat, curb_xforms, false)
	_add_multimesh(root, box_m, drain_mat, drain_xforms, false)
	_add_multimesh(root, box_m, prop_iron, prop_iron_xforms, false)
	_add_multimesh(root, box_m, prop_chrome, prop_chrome_xforms, false)
	_add_multimesh(root, sph_m, planter_leaf, shrub_xforms, false)
	_add_multimesh(root, cyl_m, hydrant_red, hydrant_xforms, false)
	_add_multimesh(root, sph_m, hydrant_red, hydrant_dome_xforms, false)
	_add_multimesh(root, cyl_m, bin_teal, bin_xforms, false)
	_add_multimesh(root, sph_m, prop_chrome, bin_dome_xforms, false)
	_add_multimesh(root, box_m, wood_bench, bench_xforms, false)

	# Instance all 5 detailed 3D architectural building archetypes with MultiMeshInstance3D (mat = null preserves all per-surface PBR materials!)
	for a in range(NEON_BLDG_GLBS.size()):
		var xfs: Array[Transform3D] = arch_xforms[a]
		if not xfs.is_empty():
			var bldg_mesh := _get_neon_building_mesh(a)
			_add_multimesh(root, bldg_mesh, null, xfs, false)
	if not skyline_xforms.is_empty():
		_add_multimesh(root, _get_neon_building_mesh(-1), null, skyline_xforms, false)

	# 5 well-spaced non-shadow neon & streetlamp OmniLights (desktop only; WebGL2 avoids multi-OmniLight shader stalls)
	if not OS.has_feature("web"):
		var neon_cols := [
			Color(0.18, 0.88, 1.0),
			Color(1.0, 0.24, 0.80),
			Color(1.0, 0.78, 0.32),
			Color(0.32, 0.76, 1.0),
			Color(1.0, 0.34, 0.74),
		]
		for k in range(5):
			var idx := (k * n) / 5
			if idx < n:
				var ol := OmniLight3D.new()
				ol.position = road_pts[idx] + Vector3(0.0, 9.5, 0.0)
				ol.light_color = neon_cols[k]
				ol.light_energy = 1.10
				ol.omni_range = 44.0
				ol.omni_attenuation = 1.35
				ol.shadow_enabled = false
				root.add_child(ol)

	_add_neon_free_props(root, road_pts, rights, fwds)
	_add_neon_wet_polish(root, road_pts, rights, fwds)


# Free-route (CC0) realistic props + Blender facades, distance-culled (LOD by
# visibility range, shadows off). Grounded on the sidewalk/plaza deck
# (top ~y3.93) or city ground (y3.6), never on the elevated roadbed.
static var _neon_prop_mats: Dictionary = {}

static func _boost_neon_prop_mat(orig: Material) -> Material:
	if orig == null or not (orig is StandardMaterial3D):
		return orig
	var key := orig.resource_name
	if _neon_prop_mats.has(key):
		return _neon_prop_mats[key]
	var m := (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
	var base := key.split(".")[0]
	match base:
		"LitWarm":
			m.emission_enabled = true
			m.emission = Color(1.0, 0.62, 0.26)
			m.emission_energy_multiplier = 2.0
		"LitCool":
			m.emission_enabled = true
			m.emission = Color(0.48, 0.72, 1.0)
			m.emission_energy_multiplier = 1.7
		"Neon":
			m.emission_enabled = true
			m.emission_energy_multiplier = 2.7
		"ShopGlass":
			m.albedo_color = Color(0.10, 0.13, 0.18)
			m.metallic = 0.65
			m.roughness = 0.08
			m.emission_enabled = true
			m.emission = Color(1.0, 0.70, 0.38)
			m.emission_energy_multiplier = 0.55
		"DarkGlass":
			m.metallic = 0.90
			m.roughness = 0.05
		"street_lamp_01_bulb":
			m.emission_enabled = true
			m.emission = Color(1.0, 0.80, 0.50)
			m.emission_energy_multiplier = 2.4
		"street_lamp_01_glass":
			m.emission_enabled = true
			m.emission = Color(1.0, 0.78, 0.48)
			m.emission_energy_multiplier = 0.7
	_neon_prop_mats[key] = m
	return m


static func _add_neon_free_props(root: Node3D, road_pts: Array[Vector3], rights: Array[Vector3], fwds: Array[Vector3]) -> void:
	# file, lateral offset, scale, step (road pts), start, base y, vis range, yaw jitter
	var defs := [
		{"file": "asset_street_lamp_01", "off": 8.6, "scale": 1.55, "step": 9, "start": 2, "y": 3.93, "vis": 100.0, "yaw_off": PI * 0.5},
		{"file": "asset_Barrel_01", "off": 8.8, "scale": 1.15, "step": 13, "start": 5, "y": 3.93, "vis": 75.0, "yaw_off": 0.4},
		{"file": "asset_plastic_crate_01", "off": 9.4, "scale": 2.6, "step": 15, "start": 8, "y": 3.93, "vis": 75.0, "yaw_off": 0.3},
		{"file": "asset_covered_car", "off": 11.8, "scale": 1.0, "step": 34, "start": 12, "y": 3.93, "vis": 110.0, "yaw_off": 0.0},
		{"file": "neon_building_1", "off": 26.0, "scale": 0.95, "step": 51, "start": 6, "y": 3.60, "vis": 190.0, "yaw_off": 0.0},
		{"file": "neon_building_2", "off": 26.5, "scale": 0.92, "step": 51, "start": 23, "y": 3.60, "vis": 190.0, "yaw_off": 0.0},
		{"file": "neon_building_3", "off": 26.0, "scale": 0.98, "step": 51, "start": 40, "y": 3.60, "vis": 190.0, "yaw_off": 0.0},
	]
	var n := road_pts.size()
	for di in range(defs.size()):
		var d: Dictionary = defs[di]
		var path := "res://assets/models/" + str(d["file"]) + "_opt.glb"
		if not ResourceLoader.exists(path):
			path = "res://assets/models/" + str(d["file"]) + ".glb"
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var step := int(d["step"])
		var k := 0
		for i in range(int(d["start"]), n, step):
			var side := 1.0 if (k % 2 == 0) else -1.0
			var jitter := (_hash_f(i * 17 + di * 131) - 0.5) * 3.0
			var pos := road_pts[i] + rights[i] * float(d["off"]) * side + fwds[i] * jitter
			pos.y = float(d["y"])
			if _min_road_clearance_xz(pos, road_pts) < float(d["off"]) - 2.5:
				k += 1
				continue
			var inst := packed.instantiate() as Node3D
			inst.position = pos
			var to_road := -rights[i] * side
			inst.rotation.y = atan2(to_road.x, to_road.z) + float(d["yaw_off"]) * side \
				+ (_hash_f(i * 23 + di * 57) - 0.5) * 0.35
			inst.scale = Vector3.ONE * float(d["scale"])
			root.add_child(inst)
			_set_visibility_range_recursive(inst, float(d["vis"]))
			for mi in _all_mesh_instances(inst):
				if mi.mesh == null:
					continue
				for s in range(mi.mesh.get_surface_count()):
					var orig := mi.mesh.surface_get_material(s)
					if orig != null:
						mi.set_surface_override_material(s, _boost_neon_prop_mat(orig))
			k += 1


static func _all_mesh_instances(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		out.append_array(_all_mesh_instances(c))
	return out


# Wet-night polish layer (visual only, layout/gameplay untouched):
# fake neon reflection streaks in puddles on the asphalt, soft storefront
# glow planes, vertical neon sign blades, sparse steam vents. All batched
# MultiMesh (3+3+4 draw calls) except 10 small steam emitters.
static func _add_neon_wet_polish(root: Node3D, road_pts: Array[Vector3], rights: Array[Vector3], fwds: Array[Vector3]) -> void:
	var n := road_pts.size()
	var streak_cols := [Color(0.16, 0.90, 1.0), Color(1.0, 0.20, 0.82), Color(1.0, 0.72, 0.30)]
	var streak_xforms: Array = [[], [], []]
	var glow_cols := [Color(1.0, 0.72, 0.38), Color(0.45, 0.80, 1.0), Color(1.0, 0.35, 0.85)]
	var glow_xforms: Array = [[], [], []]
	var sign_cols := [Color(0.16, 0.96, 1.0), Color(1.0, 0.18, 0.82), Color(1.0, 0.55, 0.14), Color(0.30, 1.0, 0.55)]
	var sign_xforms: Array = [[], [], [], []]

	for i in range(n):
		var fwd := fwds[i]
		var right := rights[i]
		var flat_basis := Basis(right, Vector3.UP, -fwd).orthonormalized()
		# Puddle reflection streaks: elongated, additive, hugging the asphalt.
		if i % 2 == 0:
			for side: float in [-1.0, 1.0]:
				var h1 := _hash_f(i * 31 + (7 if side > 0.0 else 13))
				if h1 < 0.22:
					continue
				var lat := side * (1.6 + h1 * 3.9)
				var pos := road_pts[i] + right * lat + fwd * ((_hash_f(i * 37) - 0.5) * 3.0)
				pos.y = road_pts[i].y + 0.045
				var w := 0.45 + _hash_f(i * 41) * 1.05
				var len_z := 2.6 + _hash_f(i * 43) * 3.8
				var ci := 0 if side > 0.0 else 1
				if _hash_f(i * 47) > 0.82:
					ci = 2
				(streak_xforms[ci] as Array).append(
					Transform3D(flat_basis.scaled_local(Vector3(w, 0.02, len_z)), pos))
		# Storefront glow + sign blades on the building line.
		if i % 3 == 0:
			for side: float in [-1.0, 1.0]:
				var h2 := _hash_f(i * 53 + (3 if side > 0.0 else 19))
				if h2 < 0.30:
					continue
				var gpos := road_pts[i] + right * (side * 20.4)
				gpos.y = 5.6 + h2 * 0.8
				if _min_road_clearance_xz(gpos, road_pts) < 17.0:
					continue
				var gb := Basis(-fwd * side, Vector3.UP, -right * side).orthonormalized()
				var gw := 6.5 + h2 * 4.5
				(glow_xforms[int(h2 * 2.99) % 3] as Array).append(
					Transform3D(gb.scaled_local(Vector3(gw, 3.1, 1.0)), gpos))
				if h2 > 0.55:
					var spos := road_pts[i] + right * (side * 19.6) + fwd * ((_hash_f(i * 59) - 0.5) * 4.0)
					spos.y = 8.6 + _hash_f(i * 61) * 3.4
					(sign_xforms[int(_hash_f(i * 67) * 3.99) % 4] as Array).append(
						Transform3D(flat_basis.scaled_local(Vector3(0.20, 2.9, 1.15)), spos))

	var box_m := _get_mesh("box_1")
	for ci in range(3):
		var arr: Array[Transform3D] = []
		arr.assign(streak_xforms[ci])
		if arr.is_empty():
			continue
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sm.albedo_texture = PBR.get_contact_ao_texture()
		sm.albedo_color = Color(streak_cols[ci], 0.44)
		sm.render_priority = 2
		_add_multimesh(root, box_m, sm, arr, false)
	for ci in range(3):
		var arr: Array[Transform3D] = []
		arr.assign(glow_xforms[ci])
		if arr.is_empty():
			continue
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		gm.albedo_texture = PBR.get_contact_ao_texture()
		gm.albedo_color = Color(glow_cols[ci], 0.24)
		gm.render_priority = 1
		_add_multimesh(root, _get_mesh("plane_1"), gm, arr, false)
	for ci in range(4):
		var arr: Array[Transform3D] = []
		arr.assign(sign_xforms[ci])
		if arr.is_empty():
			continue
		var nm := _make_color_mat("neon_sign_blade_%d" % ci, sign_cols[ci], 0.16, 0.0, sign_cols[ci], 2.6)
		_add_multimesh(root, box_m, nm, arr, false)

	# Sparse steam vents at the curb using CPUParticles3D (avoids WebGL2 GPUParticles3D shader compile stalls).
	var steam_mat := StandardMaterial3D.new()
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	steam_mat.albedo_color = Color(0.78, 0.86, 1.0, 0.12)
	var puff := SphereMesh.new()
	puff.radius = 0.55
	puff.height = 1.1
	puff.radial_segments = 8
	puff.rings = 5
	puff.material = steam_mat
	var vent_count := 5 if OS.has_feature("web") else 10
	for k in range(vent_count):
		var i := (k * n) / vent_count + 4
		if i >= n:
			continue
		var side := 1.0 if k % 2 == 0 else -1.0
		var p := CPUParticles3D.new()
		p.amount = 10
		p.lifetime = 2.6
		p.preprocess = 1.2
		p.direction = Vector3(0, 1, 0)
		p.spread = 14.0
		p.initial_velocity_min = 0.65
		p.initial_velocity_max = 1.25
		p.gravity = Vector3(0, 0.32, 0)
		p.damping_min = 0.4
		p.damping_max = 0.8
		p.scale_amount_min = 0.75
		p.scale_amount_max = 1.7
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.mesh = puff
		p.position = road_pts[i] + rights[i] * (side * 7.4) + Vector3(0, 0.15, 0)
		root.add_child(p)


static func _set_visibility_range_recursive(node: Node, range_end: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = range_end
		(node as GeometryInstance3D).visibility_range_end_margin = 12.0
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_set_visibility_range_recursive(c, range_end)


# ==============================================================================
# ROLLOUT POLISH (all 7 non-Neon maps, free-route method as Neon v2):
# real CC0 PBR maps (ambientCG, assets/textures/pbr_rollout) on roadside
# aprons + scenery facades, Poly Haven CC0 props (decimated _opt GLBs),
# themed scatter/glow batches and accent lights. Visual only: layouts,
# themes, gameplay, shortcuts and obstacles untouched. Everything batched
# MultiMesh or sparse prop instances, shadows off, LOD visibility ranges.
# Called from TrackDetailPass.apply for every track except neon.
# ==============================================================================

const PBR_ROLLOUT_DIR := "res://assets/textures/pbr_rollout/"

static func _make_real_pbr_mat(key: String, base_id: String, tint: Color, uv_scale: float = 0.22, metallic: float = 0.0, clearcoat: float = 0.0, emission_col: Color = Color.BLACK, emission_energy: float = 0.0, rough_tex_on: bool = true) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	var col_tex := _load_tex(PBR_ROLLOUT_DIR + base_id + "_Color.jpg")
	if col_tex != null:
		m.albedo_texture = col_tex
	var web_fast := OS.has_feature("web")
	if not web_fast:
		var norm_tex := _load_tex(PBR_ROLLOUT_DIR + base_id + "_NormalGL.jpg")
		if norm_tex != null:
			m.normal_enabled = true
			m.normal_texture = norm_tex
			m.normal_scale = 0.85
		var rough_tex := _load_tex(PBR_ROLLOUT_DIR + base_id + "_Roughness.jpg") if rough_tex_on else null
		if rough_tex != null:
			m.roughness_texture = rough_tex
	m.albedo_color = tint
	m.roughness = 1.0 if (rough_tex_on and not web_fast) else 0.90
	m.metallic = metallic
	if not web_fast:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	if clearcoat > 0.0 and not web_fast:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.18
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_col
		m.emission_energy_multiplier = emission_energy
	_mat_cache[key] = m
	return m


static func _rollout_theme(track_id: String) -> Dictionary:
	match track_id:
		"forest":
			return {"apron": ["Grass004", Color(0.50, 0.74, 0.40)], "facade": ["Rock058", Color(0.62, 0.78, 0.58)],
				"roof": Color(0.16, 0.42, 0.18), "accent": Color(1.0, 0.78, 0.30), "glow": Color(0.80, 1.0, 0.42),
				"light": Color(1.0, 0.90, 0.62), "light_e": 0.55, "ground_y": 1.85, "facade_off": 27.0}
		"mountain":
			return {"apron": ["Gravel043", Color(0.70, 0.72, 0.78)], "facade": ["Rock058", Color(0.92, 0.96, 1.05)],
				"roof": Color(0.95, 0.97, 1.0), "accent": Color(0.98, 0.55, 0.16), "glow": Color(0.75, 0.90, 1.0),
				"light": Color(0.82, 0.90, 1.0), "light_e": 0.50, "ground_y": 1.30, "facade_off": 28.0}
		"volcano":
			return {"apron": ["Rock058", Color(0.30, 0.24, 0.24)], "facade": ["Rock058", Color(0.30, 0.23, 0.24)],
				"roof": Color(0.16, 0.12, 0.13), "accent": Color(1.0, 0.42, 0.08), "glow": Color(1.0, 0.55, 0.14),
				"light": Color(1.0, 0.48, 0.16), "light_e": 0.85, "ground_y": 2.40, "facade_off": 26.0}
		"beach":
			return {"apron": ["Ground054", Color(0.94, 0.85, 0.66)], "facade": ["Ground054", Color(0.98, 0.86, 0.66)],
				"roof": Color(0.82, 0.64, 0.30), "accent": Color(0.10, 0.78, 0.86), "glow": Color(1.0, 0.88, 0.45),
				"light": Color(1.0, 0.94, 0.78), "light_e": 0.50, "ground_y": 2.35, "facade_off": 27.0}
		"freezer":
			return {"apron": ["Snow010A", Color(0.89, 0.94, 1.0)], "facade": ["Ice003", Color(0.78, 0.94, 1.05)],
				"roof": Color(0.94, 0.97, 1.0), "accent": Color(0.35, 0.92, 1.0), "glow": Color(0.55, 0.95, 1.0),
				"light": Color(0.65, 0.88, 1.0), "light_e": 0.60, "ground_y": 4.15, "facade_off": 27.0}
		"bedroom":
			return {"apron": ["WoodFloor051", Color(1.02, 0.94, 0.84)], "facade": ["WoodFloor051", Color(0.86, 0.72, 0.92)],
				"roof": Color(0.95, 0.55, 0.62), "accent": Color(1.0, 0.82, 0.22), "glow": Color(1.0, 0.85, 0.45),
				"light": Color(1.0, 0.88, 0.66), "light_e": 0.65, "ground_y": -999.0, "facade_off": 27.0}
		"kitchen":
			return {"apron": ["Tiles143", Color(1.0, 0.98, 0.94)], "facade": ["WoodFloor051", Color(0.72, 0.88, 0.80)],
				"roof": Color(0.96, 0.94, 0.90), "accent": Color(0.92, 0.30, 0.20), "glow": Color(1.0, 0.90, 0.60),
				"light": Color(1.0, 0.92, 0.74), "light_e": 0.60, "ground_y": -999.0, "facade_off": 27.0}
	return {}


# file, lateral offset, scale, step (road pts), start, visibility range
static func _rollout_prop_defs(track_id: String) -> Array:
	match track_id:
		"forest":
			return [
				["asset_tree_stump_01", 10.6, 1.9, 17, 3, 95.0],
				["asset_fern_02", 9.4, 2.6, 11, 5, 80.0],
				["asset_rock_moss_set_01", 13.5, 0.62, 23, 7, 130.0],
				["asset_wooden_crate_01", 9.8, 2.4, 19, 9, 85.0],
				["asset_barrel_03", 10.0, 1.7, 21, 13, 85.0],
				["asset_dead_tree_trunk", 11.2, 1.7, 27, 15, 110.0],
			]
		"mountain":
			return [
				["asset_rock_07", 10.4, 13.0, 13, 4, 110.0],
				["asset_street_lamp_01", 8.9, 1.5, 17, 6, 100.0],
				["asset_wooden_crate_01", 9.8, 2.4, 23, 8, 85.0],
				["asset_barrel_03", 10.0, 1.7, 25, 12, 85.0],
				["asset_dead_tree_trunk", 11.2, 1.6, 29, 16, 110.0],
			]
		"volcano":
			return [
				["asset_moon_rock_01", 10.6, 15.0, 11, 3, 110.0],
				["asset_Barrel_01", 9.7, 1.25, 17, 7, 85.0],
				["asset_rock_07", 11.4, 11.0, 19, 11, 110.0],
				["asset_dead_tree_trunk", 11.6, 1.8, 23, 14, 110.0],
			]
		"beach":
			return [
				["asset_wooden_bucket_01", 9.5, 2.4, 15, 4, 80.0],
				["asset_planter_box_01", 10.6, 2.4, 19, 8, 90.0],
				["asset_barrel_03", 10.0, 1.7, 21, 12, 85.0],
				["asset_wooden_crate_01", 9.9, 2.4, 23, 16, 85.0],
				["asset_rock_07", 12.4, 10.0, 27, 6, 110.0],
			]
		"freezer":
			return [
				["asset_rock_07", 10.6, 12.0, 13, 4, 110.0],
				["asset_street_lamp_01", 8.9, 1.5, 17, 6, 100.0],
				["asset_wooden_crate_01", 9.8, 2.4, 19, 9, 85.0],
				["asset_barrel_03", 10.0, 1.7, 23, 13, 85.0],
			]
		"bedroom":
			return [
				["asset_wooden_crate_01", 10.2, 2.6, 17, 3, 90.0],
				["asset_potted_plant_01", 11.2, 2.4, 23, 7, 100.0],
				["asset_alarm_clock_01", 13.5, 15.0, 29, 5, 130.0],
				["asset_plastic_crate_01", 10.6, 2.6, 19, 13, 90.0],
				["asset_dining_chair_02", 15.5, 3.4, 37, 11, 140.0],
				["asset_round_wooden_table_01", 16.5, 3.2, 41, 19, 140.0],
			]
		"kitchen":
			return [
				["asset_wooden_bucket_01", 9.7, 2.6, 19, 3, 85.0],
				["asset_potted_plant_01", 11.2, 2.4, 23, 5, 100.0],
				["asset_dining_chair_02", 15.5, 3.4, 37, 7, 140.0],
				["asset_wooden_crate_01", 10.2, 2.6, 17, 9, 90.0],
				["asset_planter_box_01", 11.2, 2.6, 21, 13, 95.0],
				["asset_round_wooden_table_01", 16.5, 3.2, 41, 15, 140.0],
			]
	return []


static func apply_rollout_polish(track_holder: Node3D, track_id: String, road_pts: Array[Vector3]) -> void:
	if track_id == "neon" or road_pts.size() < 12:
		return
	var th := _rollout_theme(track_id)
	if th.is_empty():
		return
	var root := Node3D.new()
	root.name = "RolloutPolish_" + track_id
	track_holder.add_child(root)
	var n := road_pts.size()
	var frames := _compute_road_frames(road_pts)
	var fwds: Array[Vector3] = frames["fwds"]
	var rights: Array[Vector3] = frames["rights"]
	var apron_info: Array = th["apron"]
	var facade_info: Array = th["facade"]
	var clearcoat := 0.45 if track_id in ["freezer", "beach", "kitchen"] else 0.0
	var apron_mat := _make_real_pbr_mat("roll_apron_" + track_id, str(apron_info[0]), apron_info[1], 0.20, 0.0, clearcoat)
	var facade_mat := _make_real_pbr_mat("roll_facade_" + track_id, str(facade_info[0]), facade_info[1], 0.16, 0.0, clearcoat * 0.7,
		Color(1.0, 0.40, 0.08) if track_id == "volcano" else Color.BLACK, 0.22 if track_id == "volcano" else 0.0)
	var roof_mat := _make_color_mat("roll_roof_" + track_id, th["roof"], 0.88)
	var accent_mat := _make_color_mat("roll_accent_" + track_id, th["accent"], 0.35, 0.0, th["accent"], 1.15)
	var glow_mat := _make_color_mat("roll_glow_" + track_id, th["glow"], 0.25, 0.0, th["glow"], 2.0)
	var box_m := _get_mesh("box_1")

	# 1. Real-PBR roadside apron terraces (top just below road level).
	var apron_xforms: Array[Transform3D] = []
	for i in range(n):
		var p0 := road_pts[i]
		var p1 := road_pts[(i + 1) % n]
		var seg_len := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).length()
		if seg_len < 0.3:
			continue
		var fwd := fwds[i]
		var right := rights[i]
		var flat_basis := Basis(right, Vector3.UP, -fwd).orthonormalized()
		var mid := (p0 + p1) * 0.5
		for side: float in [-1.0, 1.0]:
			if _is_shortcut_gap(i, side):
				continue
			var pos := Vector3(mid.x, mid.y - 1.10, mid.z) + right * (side * 9.35)
			if min_shortcut_clearance_xz(pos) < 7.0:
				continue
			apron_xforms.append(Transform3D(flat_basis.scaled_local(Vector3(5.3, 1.6, seg_len + 0.55)), pos))
	_add_multimesh(root, box_m, apron_mat, apron_xforms, false, 190.0)

	# 2. PBR scenery facade band (cliffs / dunes / ice walls / giant furniture
	#    blocks) with roof slab + glowing accent strip, well clear of the road.
	var facade_xforms: Array[Transform3D] = []
	var roof_xforms: Array[Transform3D] = []
	var accent_xforms: Array[Transform3D] = []
	var ground_y := float(th["ground_y"])
	var facade_off := float(th["facade_off"])
	var placed: Array[Vector3] = []
	for i in range(0, n, 6):
		for side: float in [-1.0, 1.0]:
			var seed_i := i * 37 + (11 if side > 0.0 else 23)
			if _hash_f(seed_i) < 0.28:
				continue
			var off := facade_off + _hash_f(seed_i + 1) * 9.0
			var pos := road_pts[i] + rights[i] * (side * off)
			var w := 10.0 + _hash_f(seed_i + 2) * 7.0
			var h := 9.0 + _hash_f(seed_i + 3) * 11.0
			if ground_y < -100.0:
				h *= 0.52
				w *= 0.85
			var d := 8.0 + _hash_f(seed_i + 4) * 5.0
			if _min_road_clearance_xz(pos, road_pts) < off - 4.0:
				continue
			var overlaps := false
			for fp in placed:
				var dx := pos.x - fp.x
				var dz := pos.z - fp.z
				if dx * dx + dz * dz < (w * 0.95) * (w * 0.95):
					overlaps = true
					break
			if overlaps:
				continue
			placed.append(pos)
			var base_y := ground_y if ground_y > -100.0 else road_pts[i].y - 0.35
			var to_road := -rights[i] * side
			var yaw := atan2(to_road.x, to_road.z) + (_hash_f(seed_i + 5) - 0.5) * 0.30
			var bb := Basis(Vector3.UP, yaw)
			if ground_y > -100.0:
				# Outdoor: tapered hex cliff/dune/ice spires with cone caps.
				facade_xforms.append(Transform3D(bb.scaled_local(Vector3(w * 0.62, h, d * 0.62)), Vector3(pos.x, base_y + h * 0.5 - 0.4, pos.z)))
				roof_xforms.append(Transform3D(bb.scaled_local(Vector3(w * 0.46, h * 0.30, d * 0.46)), Vector3(pos.x, base_y + h + h * 0.13 - 0.4, pos.z)))
			else:
				facade_xforms.append(Transform3D(bb.scaled_local(Vector3(w, h, d)), Vector3(pos.x, base_y + h * 0.5 - 0.4, pos.z)))
				roof_xforms.append(Transform3D(bb.scaled_local(Vector3(w + 1.1, 0.85, d + 1.1)), Vector3(pos.x, base_y + h - 0.15, pos.z)))
			if track_id in ["volcano", "freezer", "bedroom", "kitchen"]:
				var strip_pos := Vector3(pos.x, base_y + h * 0.62, pos.z) + to_road * (d * 0.42 + 0.10)
				accent_xforms.append(Transform3D(bb.scaled_local(Vector3(w * 0.60, 0.42, 0.20)), strip_pos))
	var facade_mesh: Mesh = _get_mesh("pillar_6") if ground_y > -100.0 else box_m
	var roof_mesh: Mesh = _get_mesh("cone_6") if ground_y > -100.0 else box_m
	_add_multimesh(root, facade_mesh, facade_mat, facade_xforms, false, 300.0)
	_add_multimesh(root, roof_mesh, roof_mat, roof_xforms, false, 300.0)
	_add_multimesh(root, box_m, accent_mat, accent_xforms, false, 260.0)

	# 3. Themed ground scatter (PBR rocks / mounds) + glow motes, 2 batches.
	var scatter_xforms: Array[Transform3D] = []
	var glow_xforms: Array[Transform3D] = []
	for i in range(0, n, 2):
		var side := 1.0 if (i / 2) % 2 == 0 else -1.0
		var off := 8.3 + _hash_f(i * 41) * 3.4
		var pos := road_pts[i] + rights[i] * (side * off) + fwds[i] * ((_hash_f(i * 43) - 0.5) * 3.0)
		if min_shortcut_clearance_xz(pos) >= 6.5 and _min_road_clearance_xz(pos, road_pts) >= 7.4:
			var s := (0.55 + _hash_f(i * 47) * 1.15) * (0.55 if track_id in ["bedroom", "kitchen"] else 1.0)
			var bb := Basis(Vector3.UP, _hash_f(i * 53) * TAU).scaled_local(Vector3(s * 1.25, s * 0.62, s))
			scatter_xforms.append(Transform3D(bb, Vector3(pos.x, road_pts[i].y - 0.30 + s * 0.22, pos.z)))
		if i % 6 == 0:
			var gpos := road_pts[i] + rights[i] * (-side * (7.8 + _hash_f(i * 59) * 3.6))
			if min_shortcut_clearance_xz(gpos) >= 6.0:
				var gs := 0.16 + _hash_f(i * 61) * 0.14
				glow_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3.ONE * gs),
					Vector3(gpos.x, road_pts[i].y + 0.7 + _hash_f(i * 67) * 1.9, gpos.z)))
	_add_multimesh(root, _get_mesh("rock_6x4"), facade_mat, scatter_xforms, false, 130.0)
	_add_multimesh(root, _get_mesh("sphere_6x4"), glow_mat, glow_xforms, false, 100.0)

	# 4. Sparse Poly Haven CC0 props on the apron, LOD-culled, no shadows.
	var prop_count := 0
	for def: Array in _rollout_prop_defs(track_id):
		var path := "res://assets/models/" + str(def[0]) + "_opt.glb"
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var off := float(def[1])
		var k := 0
		for i in range(int(def[4]), n, int(def[3])):
			var side := 1.0 if k % 2 == 0 else -1.0
			k += 1
			var pos := road_pts[i] + rights[i] * (side * off) + fwds[i] * ((_hash_f(i * 71) - 0.5) * 2.4)
			if _min_road_clearance_xz(pos, road_pts) < off - 2.6 or min_shortcut_clearance_xz(pos) < 7.5:
				continue
			var inst := packed.instantiate() as Node3D
			inst.position = Vector3(pos.x, road_pts[i].y - 0.32, pos.z)
			var to_road := -rights[i] * side
			inst.rotation.y = atan2(to_road.x, to_road.z) + (_hash_f(i * 73) - 0.5) * 0.8
			inst.scale = Vector3.ONE * float(def[2]) * (0.9 + _hash_f(i * 79) * 0.25)
			root.add_child(inst)
			_set_visibility_range_recursive(inst, float(def[5]))
			prop_count += 1

	# 5. Themed accent lights (no shadows), spaced around the lap (skipped on WebGL2 mobile).
	if not OS.has_feature("web"):
		for k in range(4):
			var idx := (k * n) / 4 + 3
			if idx >= n:
				continue
			var ol := OmniLight3D.new()
			ol.position = road_pts[idx] + Vector3(0.0, 8.5, 0.0)
			ol.light_color = th["light"]
			ol.light_energy = float(th["light_e"])
			ol.omni_range = 40.0
			ol.omni_attenuation = 1.30
			ol.shadow_enabled = false
			root.add_child(ol)
	print("[Rollout] ", track_id, " aprons=", apron_xforms.size(), " facades=", facade_xforms.size(),
		" scatter=", scatter_xforms.size(), " glow=", glow_xforms.size(), " cc0_props=", prop_count)


# ==============================================================================
# 4. THEME-MATCHED IN-ROAD OBSTACLES (4 distinct readable designs per track!)
# ==============================================================================
static func build_themed_obstacle_visual(parent: Node3D, theme_id: String, variant: int) -> bool:
	var holder := Node3D.new()
	holder.name = "ThemedVisual"
	parent.add_child(holder)

	match theme_id:
		"forest":
			var v := variant % 4
			if v == 0:
				_build_fallen_mossy_log(holder)
				return true
			elif v == 1:
				var glb := load("res://assets/models/obs_stump.glb") as PackedScene
				if glb:
					var inst := glb.instantiate() as Node3D
					inst.position = Vector3(0.0, -0.18, 0.0)
					inst.scale = Vector3(1.25, 1.35, 1.25)
					holder.add_child(inst)
					return true
			elif v == 2:
				var glb := load("res://assets/models/obs_moss_rock.glb") as PackedScene
				if glb:
					var inst := glb.instantiate() as Node3D
					inst.position = Vector3(0.0, -0.68, 0.0)
					inst.scale = Vector3(1.15, 1.15, 1.15)
					holder.add_child(inst)
					return true
			else:
				_build_wooden_barrier(holder)
				return true

		"mountain":
			var v := variant % 4
			if v == 0:
				var glb := load("res://assets/models/obs_boulder.glb") as PackedScene
				if glb:
					var inst := glb.instantiate() as Node3D
					inst.position = Vector3(0.0, -0.66, 0.0)
					inst.scale = Vector3(1.12, 1.12, 1.12)
					holder.add_child(inst)
					return true
			elif v == 1:
				_build_cracked_cliff_rock(holder)
				return true
			elif v == 2:
				# Glossy ice-block obstacle ONLY here!
				_build_ice_snow_block(holder)
				return true
			else:
				_build_mountain_warning_barrier(holder)
				return true

		"volcano":
			var v := variant % 4
			if v == 0:
				var glb := load("res://assets/models/obs_lava_rock.glb") as PackedScene
				if glb:
					var inst := glb.instantiate() as Node3D
					inst.position = Vector3(0.0, -0.68, 0.0)
					inst.scale = Vector3(1.18, 1.18, 1.18)
					_disable_shadows_recursive(inst)
					holder.add_child(inst)
					return true
			elif v == 1:
				_build_magma_block(holder)
				return true
			elif v == 2:
				var glb := load("res://assets/models/obs_stalagmite.glb") as PackedScene
				if glb:
					var inst := glb.instantiate() as Node3D
					inst.position = Vector3(0.0, -0.72, 0.0)
					inst.scale = Vector3(1.15, 1.05, 1.15)
					_disable_shadows_recursive(inst)
					holder.add_child(inst)
					return true
			else:
				_build_magma_spikes(holder)
				return true

		"beach":
			var v := variant % 4
			if v == 0:
				_build_beach_sand_pile(holder)
				return true
			elif v == 1:
				_build_beach_ball_cluster(holder)
				return true
			elif v == 2:
				_build_beach_shell_crab_barrier(holder)
				return true
			else:
				_build_beach_surfboards(holder)
				return true

		"freezer":
			var v := variant % 4
			if v == 0:
				_build_ice_snow_block(holder)
				return true
			elif v == 1:
				_build_frost_snowman(holder)
				return true
			elif v == 2:
				_build_frost_icicle_barrier(holder)
				return true
			else:
				_build_frost_frozen_barrel(holder)
				return true

		"neon":
			var v := variant % 4
			if v == 0:
				_build_neon_traffic_barrier(holder)
				return true
			elif v == 1:
				_build_neon_hydrant_bollard(holder)
				return true
			elif v == 2:
				_build_neon_roadwork_sign(holder)
				return true
			else:
				_build_neon_cone_divider(holder)
				return true

	holder.queue_free()
	return false


static func _build_fallen_mossy_log(holder: Node3D) -> void:
	var bark_mat := _make_tex_mat("obs_log_bark", TEX_WOOD_PLANKS, Color(0.54, 0.36, 0.22), 0.90, 2.0)
	var cut_mat := _make_color_mat("obs_log_cut", Color(0.82, 0.66, 0.44), 0.80)
	var moss_mat := _make_color_mat("obs_log_moss", Color(0.18, 0.48, 0.16), 0.88)

	var trunk := MeshInstance3D.new()
	trunk.mesh = _get_mesh("cyl_trunk")
	trunk.scale = Vector3(0.92, 2.55, 0.92)
	trunk.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	trunk.position = Vector3(0.0, -0.26, 0.0)
	trunk.material_override = bark_mat
	holder.add_child(trunk)

	for sx: float in [-1.28, 1.28]:
		var cap := MeshInstance3D.new()
		cap.mesh = _get_mesh("cyl_trunk")
		cap.scale = Vector3(0.76, 0.05, 0.76)
		cap.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		cap.position = Vector3(sx, -0.26, 0.0)
		cap.material_override = cut_mat
		holder.add_child(cap)

	var moss := MeshInstance3D.new()
	moss.mesh = _get_mesh("sphere_6x4")
	moss.position = Vector3(-0.35, 0.12, 0.05)
	moss.scale = Vector3(0.52, 0.16, 0.34)
	moss.material_override = moss_mat
	holder.add_child(moss)

	var stub := MeshInstance3D.new()
	stub.mesh = _get_mesh("cyl_trunk")
	stub.scale = Vector3(0.28, 0.55, 0.28)
	stub.position = Vector3(0.45, 0.16, 0.12)
	stub.rotation_degrees = Vector3(22.0, 0.0, -28.0)
	stub.material_override = bark_mat
	holder.add_child(stub)


static func _build_wooden_barrier(holder: Node3D) -> void:
	var wood_mat := _make_tex_mat("obs_wood_bar", TEX_WOOD_PLANKS, Color(0.84, 0.72, 0.56), 0.80, 1.5)
	var stripe_mat := _make_color_mat("obs_wood_stripe", Color(0.96, 0.78, 0.14), 0.35)
	var box_m := _get_mesh("box_1")

	var plank := MeshInstance3D.new()
	plank.mesh = box_m
	plank.scale = Vector3(2.1, 0.45, 0.22)
	plank.position = Vector3(0.0, 0.22, 0.0)
	plank.material_override = wood_mat
	holder.add_child(plank)

	var stripe := MeshInstance3D.new()
	stripe.mesh = box_m
	stripe.scale = Vector3(1.85, 0.22, 0.25)
	stripe.position = Vector3(0.0, 0.22, 0.0)
	stripe.material_override = stripe_mat
	holder.add_child(stripe)

	for sx: float in [-0.75, 0.75]:
		var leg := MeshInstance3D.new()
		leg.mesh = box_m
		leg.scale = Vector3(0.18, 1.35, 0.22)
		leg.position = Vector3(sx, -0.05, 0.0)
		leg.material_override = wood_mat
		holder.add_child(leg)


static func _build_cracked_cliff_rock(holder: Node3D) -> void:
	var rock_mat := _make_tex_mat("obs_mtn_rock", TEX_MOUNTAIN_CLIFF, Color(0.82, 0.80, 0.78), 0.92, 1.5)
	var snow_mat := _make_real_pbr_mat("mtn_snow_matte", "Snow010A", Color(0.97, 0.99, 1.02), 0.30, 0.0, 0.0, Color.BLACK, 0.0, false)
	var rock_m := _get_mesh("rock_6x4")

	var main := MeshInstance3D.new()
	main.mesh = rock_m
	main.position = Vector3(0.0, -0.05, 0.0)
	main.scale = Vector3(1.10, 0.90, 0.84)
	main.material_override = rock_mat
	holder.add_child(main)

	var side := MeshInstance3D.new()
	side.mesh = rock_m
	side.position = Vector3(0.62, -0.25, 0.22)
	side.scale = Vector3(0.60, 0.58, 0.62)
	side.material_override = rock_mat
	holder.add_child(side)

	var cap := MeshInstance3D.new()
	cap.mesh = _get_mesh("box_1")
	cap.scale = Vector3(1.15, 0.22, 0.92)
	cap.position = Vector3(0.0, 0.55, 0.0)
	cap.material_override = snow_mat
	holder.add_child(cap)


static func _build_ice_snow_block(holder: Node3D) -> void:
	var ice_mat: StandardMaterial3D
	if _mat_cache.has("obs_ice_block"):
		ice_mat = _mat_cache["obs_ice_block"]
	else:
		ice_mat = StandardMaterial3D.new()
		ice_mat.albedo_color = Color(0.70, 0.90, 1.0, 0.92)
		ice_mat.roughness = 0.14
		ice_mat.clearcoat_enabled = true
		ice_mat.clearcoat = 0.75
		ice_mat.emission_enabled = true
		ice_mat.emission = Color(0.28, 0.56, 0.78)
		ice_mat.emission_energy_multiplier = 0.22
		_mat_cache["obs_ice_block"] = ice_mat

	var blk := MeshInstance3D.new()
	blk.mesh = _get_mesh("box_1")
	blk.scale = Vector3(1.65, 1.35, 1.35)
	blk.position = Vector3(0.0, -0.02, 0.0)
	blk.rotation_degrees = Vector3(3.0, 12.0, -2.0)
	blk.material_override = ice_mat
	holder.add_child(blk)

	var shard := MeshInstance3D.new()
	shard.mesh = _get_mesh("crystal_5")
	shard.scale = Vector3(0.92, 1.2, 0.92)
	shard.position = Vector3(-0.55, 0.05, 0.32)
	shard.rotation_degrees = Vector3(10.0, 0.0, 16.0)
	shard.material_override = ice_mat
	holder.add_child(shard)


static func _build_mountain_warning_barrier(holder: Node3D) -> void:
	var steel_mat := _make_color_mat("obs_mtn_steel", Color(0.32, 0.36, 0.42), 0.48, 0.45)
	var warn_mat := _make_color_mat("obs_mtn_warn", Color(0.98, 0.68, 0.10), 0.34)
	var red_mat := _make_color_mat("obs_mtn_red", Color(0.92, 0.20, 0.16), 0.34)
	var box_m := _get_mesh("box_1")

	var board := MeshInstance3D.new()
	board.mesh = box_m
	board.scale = Vector3(2.2, 0.56, 0.18)
	board.position = Vector3(0.0, 0.25, 0.0)
	board.material_override = warn_mat
	holder.add_child(board)

	for rx: float in [-0.65, 0.0, 0.65]:
		var st := MeshInstance3D.new()
		st.mesh = box_m
		st.scale = Vector3(0.32, 0.58, 0.21)
		st.position = Vector3(rx, 0.25, 0.0)
		st.material_override = red_mat
		holder.add_child(st)

	for sx: float in [-0.82, 0.82]:
		var leg := MeshInstance3D.new()
		leg.mesh = box_m
		leg.scale = Vector3(0.16, 1.38, 0.18)
		leg.position = Vector3(sx, -0.04, 0.0)
		leg.material_override = steel_mat
		holder.add_child(leg)


static func _build_magma_block(holder: Node3D) -> void:
	var basalt_mat := _make_tex_mat("obs_volc_basalt", TEX_CAVERN_WALL, Color(0.75, 0.56, 0.52), 0.86, 1.5, 0.1, Color(0.42, 0.10, 0.02), 0.45)
	var glow_mat := _make_color_mat("obs_volc_glow", Color(1.0, 0.48, 0.08), 0.22, 0.0, Color(1.0, 0.42, 0.05), 2.1)
	var box_m := _get_mesh("box_1")

	var core := MeshInstance3D.new()
	core.mesh = box_m
	core.scale = Vector3(1.52, 1.32, 1.42)
	core.position = Vector3(0.0, -0.02, 0.0)
	core.material_override = basalt_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(core)

	var band1 := MeshInstance3D.new()
	band1.mesh = box_m
	band1.scale = Vector3(1.58, 0.16, 1.48)
	band1.position = Vector3(0.0, 0.04, 0.0)
	band1.rotation_degrees = Vector3(8.0, 0.0, -10.0)
	band1.material_override = glow_mat
	band1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(band1)

	var band2 := MeshInstance3D.new()
	band2.mesh = box_m
	band2.scale = Vector3(0.16, 1.38, 1.48)
	band2.position = Vector3(0.1, -0.02, 0.0)
	band2.rotation_degrees = Vector3(0.0, 0.0, 14.0)
	band2.material_override = glow_mat
	band2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(band2)


static func _build_magma_spikes(holder: Node3D) -> void:
	var basalt_mat := _make_tex_mat("obs_volc_basalt", TEX_CAVERN_WALL, Color(0.75, 0.56, 0.52), 0.86, 1.5, 0.1, Color(0.42, 0.10, 0.02), 0.45)
	var glow_mat := _make_color_mat("obs_volc_glow", Color(1.0, 0.48, 0.08), 0.22, 0.0, Color(1.0, 0.42, 0.05), 2.1)
	var sp_m := _get_mesh("cone_6")

	var coords := [
		Vector4(0.0, 0.05, 0.0, 1.15),
		Vector4(-0.55, -0.15, 0.22, 0.85),
		Vector4(0.52, -0.18, -0.18, 0.82),
	]
	for idx in range(coords.size()):
		var c: Vector4 = coords[idx]
		var spike := MeshInstance3D.new()
		spike.mesh = sp_m
		spike.position = Vector3(c.x, c.y, c.z)
		spike.scale = Vector3(0.48 * c.w, 1.65 * c.w, 0.48 * c.w)
		spike.rotation_degrees = Vector3(float(idx - 1) * 12.0, float(idx) * 45.0, float(1 - idx) * 10.0)
		spike.material_override = basalt_mat
		spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(spike)

	var base := MeshInstance3D.new()
	base.mesh = _get_mesh("pillar_6")
	base.scale = Vector3(1.02, 0.14, 1.02)
	base.position = Vector3(0.0, -0.64, 0.0)
	base.material_override = glow_mat
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(base)


# --- SANDY BEACH OBSTACLES (Sand Pile, Beach Balls, Shell/Crab Barrier, Surfboards) ---
static func _build_beach_sand_pile(holder: Node3D) -> void:
	var sand_mat := _make_tex_mat("obs_beach_sand", TEX_BEACH_SAND, Color(0.98, 0.88, 0.66), 0.92, 2.0)
	var flag_mat := _make_color_mat("obs_beach_flag", Color(0.98, 0.24, 0.20), 0.42)
	var pole_mat := _make_color_mat("obs_beach_pole", Color(0.92, 0.92, 0.90), 0.45)

	var mound := MeshInstance3D.new()
	mound.mesh = _get_mesh("sphere_6x4")
	mound.scale = Vector3(1.22, 0.72, 1.08)
	mound.position = Vector3(0.0, -0.26, 0.0)
	mound.material_override = sand_mat
	holder.add_child(mound)

	for tx: float in [-0.55, 0.55]:
		var turret := MeshInstance3D.new()
		turret.mesh = _get_mesh("pillar_6")
		turret.scale = Vector3(0.36, 1.05, 0.36)
		turret.position = Vector3(tx, -0.14, 0.18)
		turret.material_override = sand_mat
		holder.add_child(turret)

	var pole := MeshInstance3D.new()
	pole.mesh = _get_mesh("box_1")
	pole.scale = Vector3(0.06, 0.95, 0.06)
	pole.position = Vector3(0.0, 0.68, 0.0)
	pole.material_override = pole_mat
	holder.add_child(pole)

	var flag := MeshInstance3D.new()
	flag.mesh = _get_mesh("box_1")
	flag.scale = Vector3(0.56, 0.28, 0.06)
	flag.position = Vector3(0.28, 0.98, 0.0)
	flag.material_override = flag_mat
	holder.add_child(flag)


static func _build_beach_ball_cluster(holder: Node3D) -> void:
	var white_mat := _make_color_mat("obs_bb_w", Color(0.98, 0.98, 0.96), 0.16)
	white_mat.clearcoat_enabled = true
	white_mat.clearcoat = 0.75
	var red_mat := _make_color_mat("obs_bb_r", Color(0.98, 0.22, 0.22), 0.16)
	red_mat.clearcoat_enabled = true
	red_mat.clearcoat = 0.75
	var yel_mat := _make_color_mat("obs_bb_y", Color(1.0, 0.82, 0.14), 0.16)
	yel_mat.clearcoat_enabled = true
	yel_mat.clearcoat = 0.75
	var sp_m := _get_mesh("sphere_6x4")

	var big := MeshInstance3D.new()
	big.mesh = sp_m
	big.scale = Vector3(0.92, 0.92, 0.92)
	big.position = Vector3(-0.22, 0.14, 0.0)
	big.material_override = white_mat
	holder.add_child(big)

	var band := MeshInstance3D.new()
	band.mesh = sp_m
	band.scale = Vector3(0.95, 0.42, 0.95)
	band.position = Vector3(-0.22, 0.14, 0.0)
	band.rotation_degrees = Vector3(18.0, 0.0, 26.0)
	band.material_override = red_mat
	holder.add_child(band)

	var small := MeshInstance3D.new()
	small.mesh = sp_m
	small.scale = Vector3(0.56, 0.56, 0.56)
	small.position = Vector3(0.76, -0.18, 0.26)
	small.material_override = yel_mat
	holder.add_child(small)


static func _build_beach_shell_crab_barrier(holder: Node3D) -> void:
	var shell_mat := _make_color_mat("obs_beach_shell", Color(0.98, 0.80, 0.72), 0.34)
	var crab_mat := _make_color_mat("obs_beach_crab", Color(0.94, 0.24, 0.16), 0.28)
	var wood_mat := _make_tex_mat("obs_beach_drift", TEX_WOOD_PLANKS, Color(0.76, 0.62, 0.44), 0.86, 1.5)

	# Driftwood beam base
	var drift := MeshInstance3D.new()
	drift.mesh = _get_mesh("cyl_trunk")
	drift.scale = Vector3(0.55, 2.25, 0.55)
	drift.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	drift.position = Vector3(0.0, -0.40, 0.0)
	drift.material_override = wood_mat
	holder.add_child(drift)

	# Giant sculpted coral shell
	var shell := MeshInstance3D.new()
	shell.mesh = _get_mesh("cone_6")
	shell.scale = Vector3(0.92, 1.32, 0.68)
	shell.rotation_degrees = Vector3(-16.0, 0.0, 12.0)
	shell.position = Vector3(-0.42, 0.16, 0.08)
	shell.material_override = shell_mat
	holder.add_child(shell)

	# Cute chunky red beach crab perched beside the shell
	var crab := MeshInstance3D.new()
	crab.mesh = _get_mesh("sphere_6x4")
	crab.scale = Vector3(0.56, 0.32, 0.46)
	crab.position = Vector3(0.58, -0.02, 0.16)
	crab.material_override = crab_mat
	holder.add_child(crab)

	for cx: float in [0.24, 0.92]:
		var claw := MeshInstance3D.new()
		claw.mesh = _get_mesh("sphere_6x4")
		claw.scale = Vector3(0.22, 0.20, 0.28)
		claw.position = Vector3(cx, 0.16, -0.22)
		claw.material_override = crab_mat
		holder.add_child(claw)


static func _build_beach_surfboards(holder: Node3D) -> void:
	var sand_mat := _make_tex_mat("obs_beach_sand", TEX_BEACH_SAND, Color(0.98, 0.88, 0.66), 0.92, 2.0)
	var surf1_mat := _make_color_mat("obs_surf_teal", Color(0.08, 0.82, 0.88), 0.18)
	surf1_mat.clearcoat_enabled = true
	surf1_mat.clearcoat = 0.80
	var surf2_mat := _make_color_mat("obs_surf_coral", Color(1.0, 0.36, 0.24), 0.18)
	surf2_mat.clearcoat_enabled = true
	surf2_mat.clearcoat = 0.80
	var stripe_mat := _make_color_mat("obs_surf_yel", Color(1.0, 0.88, 0.18), 0.22)

	var mound := MeshInstance3D.new()
	mound.mesh = _get_mesh("sphere_6x4")
	mound.scale = Vector3(1.15, 0.36, 0.82)
	mound.position = Vector3(0.0, -0.52, 0.0)
	mound.material_override = sand_mat
	holder.add_child(mound)

	var b1 := MeshInstance3D.new()
	b1.mesh = _get_mesh("sphere_6x4")
	b1.scale = Vector3(0.46, 1.38, 0.12)
	b1.position = Vector3(-0.36, 0.32, 0.0)
	b1.rotation_degrees = Vector3(0.0, 12.0, 16.0)
	b1.material_override = surf1_mat
	holder.add_child(b1)

	var b2 := MeshInstance3D.new()
	b2.mesh = _get_mesh("sphere_6x4")
	b2.scale = Vector3(0.46, 1.34, 0.12)
	b2.position = Vector3(0.36, 0.28, 0.08)
	b2.rotation_degrees = Vector3(0.0, -14.0, -18.0)
	b2.material_override = surf2_mat
	holder.add_child(b2)

	var st := MeshInstance3D.new()
	st.mesh = _get_mesh("box_1")
	st.scale = Vector3(0.14, 1.85, 0.15)
	st.position = Vector3(-0.36, 0.32, 0.0)
	st.rotation_degrees = Vector3(0.0, 12.0, 16.0)
	st.material_override = stripe_mat
	holder.add_child(st)


# --- FROSTBITE CIRCUIT OBSTACLES (Ice Block, Snowman, Icicle Barrier, Frozen Barrel) ---
static func _build_frost_snowman(holder: Node3D) -> void:
	var snow_mat := _make_color_mat("obs_frost_snow", Color(0.96, 0.98, 1.0), 0.82)
	var scarf_mat := _make_color_mat("obs_frost_scarf", Color(0.92, 0.18, 0.22), 0.55)
	var carrot_mat := _make_color_mat("obs_frost_carrot", Color(1.0, 0.46, 0.08), 0.50)
	var hat_mat := _make_color_mat("obs_frost_hat", Color(0.12, 0.14, 0.20), 0.65)
	var sp_m := _get_mesh("sphere_6x4")

	var bot := MeshInstance3D.new()
	bot.mesh = sp_m
	bot.scale = Vector3(0.78, 0.72, 0.78)
	bot.position = Vector3(0.0, -0.18, 0.0)
	bot.material_override = snow_mat
	holder.add_child(bot)

	var mid := MeshInstance3D.new()
	mid.mesh = sp_m
	mid.scale = Vector3(0.56, 0.54, 0.56)
	mid.position = Vector3(0.0, 0.64, 0.0)
	mid.material_override = snow_mat
	holder.add_child(mid)

	var head := MeshInstance3D.new()
	head.mesh = sp_m
	head.scale = Vector3(0.38, 0.38, 0.38)
	head.position = Vector3(0.0, 1.28, 0.0)
	head.material_override = snow_mat
	holder.add_child(head)

	var scarf := MeshInstance3D.new()
	scarf.mesh = _get_mesh("pillar_6")
	scarf.scale = Vector3(0.46, 0.18, 0.46)
	scarf.position = Vector3(0.0, 1.00, 0.0)
	scarf.material_override = scarf_mat
	holder.add_child(scarf)

	var nose := MeshInstance3D.new()
	nose.mesh = _get_mesh("cone_6")
	nose.scale = Vector3(0.09, 0.42, 0.09)
	nose.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	nose.position = Vector3(0.0, 1.28, -0.45)
	nose.material_override = carrot_mat
	holder.add_child(nose)

	var hat := MeshInstance3D.new()
	hat.mesh = _get_mesh("pillar_6")
	hat.scale = Vector3(0.34, 0.48, 0.34)
	hat.position = Vector3(0.0, 1.72, 0.0)
	hat.material_override = hat_mat
	holder.add_child(hat)


static func _build_frost_icicle_barrier(holder: Node3D) -> void:
	var ice_mat := _make_color_mat("obs_frost_icicle", Color(0.66, 0.90, 1.0), 0.12, 0.08, Color(0.24, 0.58, 0.86), 0.28)
	ice_mat.clearcoat_enabled = true
	ice_mat.clearcoat = 0.85
	var snow_mat := _make_color_mat("obs_frost_snow", Color(0.96, 0.98, 1.0), 0.82)

	var ridge := MeshInstance3D.new()
	ridge.mesh = _get_mesh("box_1")
	ridge.scale = Vector3(2.15, 0.44, 0.92)
	ridge.position = Vector3(0.0, -0.50, 0.0)
	ridge.material_override = snow_mat
	holder.add_child(ridge)

	for sx: float in [-0.72, -0.24, 0.24, 0.72]:
		var ic := MeshInstance3D.new()
		ic.mesh = _get_mesh("crystal_5")
		var h := 1.45 if absf(sx) < 0.4 else 1.12
		ic.scale = Vector3(0.42, h, 0.42)
		ic.position = Vector3(sx, -0.32 + h * 0.5, 0.0)
		ic.rotation_degrees = Vector3(0.0, sx * 40.0, sx * -10.0)
		ic.material_override = ice_mat
		holder.add_child(ic)


static func _build_frost_frozen_barrel(holder: Node3D) -> void:
	var barrel_mat := _make_tex_mat("obs_frost_barrel", TEX_WOOD_PLANKS, Color(0.54, 0.64, 0.74), 0.66, 1.5)
	var ice_mat := _make_color_mat("obs_frost_icicle", Color(0.66, 0.90, 1.0), 0.12, 0.08, Color(0.24, 0.58, 0.86), 0.28)
	var snow_mat := _make_color_mat("obs_frost_snow", Color(0.96, 0.98, 1.0), 0.82)

	var body := MeshInstance3D.new()
	body.mesh = _get_mesh("pillar_6")
	body.scale = Vector3(0.76, 1.35, 0.76)
	body.position = Vector3(0.0, -0.02, 0.0)
	body.material_override = barrel_mat
	holder.add_child(body)

	for ry: float in [-0.36, 0.30]:
		var band := MeshInstance3D.new()
		band.mesh = _get_mesh("pillar_6")
		band.scale = Vector3(0.82, 0.14, 0.82)
		band.position = Vector3(0.0, ry, 0.0)
		band.material_override = ice_mat
		holder.add_child(band)

	var cap := MeshInstance3D.new()
	cap.mesh = _get_mesh("sphere_6x4")
	cap.scale = Vector3(0.66, 0.24, 0.66)
	cap.position = Vector3(0.0, 0.66, 0.0)
	cap.material_override = snow_mat
	holder.add_child(cap)


# --- NEON CITY NIGHTS OBSTACLES (Traffic Barrier, Fire Hydrant, Roadwork Sign, Cone Divider) ---
static func _build_neon_traffic_barrier(holder: Node3D) -> void:
	var steel_mat := _make_color_mat("obs_neon_steel", Color(0.18, 0.21, 0.28), 0.42, 0.55)
	var org_mat := _make_color_mat("obs_neon_org", Color(1.0, 0.44, 0.06), 0.28, 0.0, Color(1.0, 0.36, 0.04), 0.45)
	var wht_mat := _make_color_mat("obs_neon_wht", Color(0.95, 0.97, 1.0), 0.24, 0.0, Color(0.85, 0.92, 1.0), 0.35)
	var flash_mat := _make_color_mat("obs_neon_flash", Color(1.0, 0.78, 0.12), 0.14, 0.0, Color(1.0, 0.72, 0.08), 2.2)
	var box_m := _get_mesh("box_1")

	var board := MeshInstance3D.new()
	board.mesh = box_m
	board.scale = Vector3(2.25, 0.52, 0.18)
	board.position = Vector3(0.0, 0.24, 0.0)
	board.material_override = org_mat
	holder.add_child(board)

	for sx: float in [-0.62, 0.0, 0.62]:
		var stripe := MeshInstance3D.new()
		stripe.mesh = box_m
		stripe.scale = Vector3(0.28, 0.54, 0.21)
		stripe.position = Vector3(sx, 0.24, 0.0)
		stripe.material_override = wht_mat
		holder.add_child(stripe)

	for lx: float in [-0.86, 0.86]:
		var leg := MeshInstance3D.new()
		leg.mesh = box_m
		leg.scale = Vector3(0.16, 1.38, 0.22)
		leg.position = Vector3(lx, -0.02, 0.0)
		leg.material_override = steel_mat
		holder.add_child(leg)

		var lamp := MeshInstance3D.new()
		lamp.mesh = _get_mesh("sphere_6x4")
		lamp.scale = Vector3(0.16, 0.16, 0.16)
		lamp.position = Vector3(lx, 0.68, 0.0)
		lamp.material_override = flash_mat
		holder.add_child(lamp)


static func _build_neon_hydrant_bollard(holder: Node3D) -> void:
	var hyd_mat := _make_color_mat("obs_neon_hyd", Color(0.94, 0.16, 0.18), 0.26, 0.25)
	var cap_mat := _make_color_mat("obs_neon_cap", Color(0.84, 0.88, 0.94), 0.24, 0.65)
	var bol_mat := _make_color_mat("obs_neon_bol", Color(1.0, 0.82, 0.14), 0.28, 0.15, Color(1.0, 0.74, 0.08), 0.45)

	# Fire Hydrant
	var body := MeshInstance3D.new()
	body.mesh = _get_mesh("pillar_6")
	body.scale = Vector3(0.46, 1.24, 0.46)
	body.position = Vector3(-0.36, -0.06, 0.0)
	body.material_override = hyd_mat
	holder.add_child(body)

	var dome := MeshInstance3D.new()
	dome.mesh = _get_mesh("sphere_6x4")
	dome.scale = Vector3(0.36, 0.28, 0.36)
	dome.position = Vector3(-0.36, 0.58, 0.0)
	dome.material_override = cap_mat
	holder.add_child(dome)

	var noz := MeshInstance3D.new()
	noz.mesh = _get_mesh("box_1")
	noz.scale = Vector3(0.86, 0.22, 0.22)
	noz.position = Vector3(-0.36, 0.24, 0.0)
	noz.material_override = cap_mat
	holder.add_child(noz)

	# Yellow City Safety Bollard beside hydrant
	var bol := MeshInstance3D.new()
	bol.mesh = _get_mesh("pillar_6")
	bol.scale = Vector3(0.28, 1.32, 0.28)
	bol.position = Vector3(0.54, -0.02, 0.0)
	bol.material_override = bol_mat
	holder.add_child(bol)


static func _add_grounded_traffic_cone(holder: Node3D, cx: float, cz: float, cone_mat: Material, collar_mat: Material, base_mat: Material) -> void:
	# Grounded upright miniature traffic cone (bottom at y = -0.72, total height ~0.44m — < half car height)
	var base := MeshInstance3D.new()
	base.mesh = _get_mesh("box_1")
	base.scale = Vector3(0.36, 0.06, 0.36)
	base.position = Vector3(cx, -0.69, cz)
	base.material_override = base_mat
	holder.add_child(base)

	var cn := MeshInstance3D.new()
	cn.mesh = _get_mesh("cone_traffic")
	cn.scale = Vector3(0.42, 0.42, 0.42)
	cn.position = Vector3(cx, -0.45, cz)
	cn.material_override = cone_mat
	holder.add_child(cn)

	var col := MeshInstance3D.new()
	col.mesh = _get_mesh("cone_collar")
	col.scale = Vector3(0.43, 0.42, 0.43)
	col.position = Vector3(cx, -0.42, cz)
	col.material_override = collar_mat
	holder.add_child(col)


static func _build_neon_roadwork_sign(holder: Node3D) -> void:
	var steel_mat := _make_color_mat("obs_neon_steel", Color(0.18, 0.21, 0.28), 0.42, 0.55)
	var sign_mat := _make_color_mat("obs_neon_sign", Color(1.0, 0.50, 0.06), 0.22, 0.0, Color(1.0, 0.42, 0.04), 0.85)
	var cone_mat := _make_color_mat("obs_neon_org", Color(0.98, 0.42, 0.06), 0.34, 0.0, Color(0.95, 0.30, 0.03), 0.25)
	var wht_mat := _make_color_mat("obs_neon_wht", Color(0.98, 0.99, 1.0), 0.18, 0.0, Color(0.94, 0.97, 1.0), 0.95)
	var box_m := _get_mesh("box_1")

	var post := MeshInstance3D.new()
	post.mesh = box_m
	post.scale = Vector3(0.14, 1.55, 0.14)
	post.position = Vector3(0.0, 0.06, 0.0)
	post.material_override = steel_mat
	holder.add_child(post)

	# Diamond roadwork warning sign
	var diamond := MeshInstance3D.new()
	diamond.mesh = box_m
	diamond.scale = Vector3(0.95, 0.95, 0.12)
	diamond.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	diamond.position = Vector3(0.0, 0.82, 0.0)
	diamond.material_override = sign_mat
	holder.add_child(diamond)

	# Flanking grounded miniature traffic cones
	for cx: float in [-0.78, 0.78]:
		_add_grounded_traffic_cone(holder, cx, 0.12, cone_mat, wht_mat, steel_mat)


static func _build_neon_cone_divider(holder: Node3D) -> void:
	var conc_mat := _make_color_mat("obs_neon_conc", Color(0.24, 0.27, 0.34), 0.72)
	var steel_mat := _make_color_mat("obs_neon_steel", Color(0.18, 0.21, 0.28), 0.42, 0.55)
	var cyan_mat := _make_color_mat("obs_neon_c_strip", Color(0.16, 0.96, 1.0), 0.16, 0.0, Color(0.12, 0.92, 1.0), 2.1)
	var cone_mat := _make_color_mat("obs_neon_org", Color(0.98, 0.42, 0.06), 0.34, 0.0, Color(0.95, 0.30, 0.03), 0.25)
	var wht_mat := _make_color_mat("obs_neon_wht", Color(0.98, 0.99, 1.0), 0.18, 0.0, Color(0.94, 0.97, 1.0), 0.95)
	var box_m := _get_mesh("box_1")

	var block := MeshInstance3D.new()
	block.mesh = box_m
	block.scale = Vector3(1.85, 0.86, 0.64)
	block.position = Vector3(0.0, -0.29, 0.0)
	block.material_override = conc_mat
	holder.add_child(block)

	var strip := MeshInstance3D.new()
	strip.mesh = box_m
	strip.scale = Vector3(1.89, 0.14, 0.68)
	strip.position = Vector3(0.0, 0.02, 0.0)
	strip.material_override = cyan_mat
	holder.add_child(strip)

	# Grounded upright miniature traffic cones flanking the divider ends on the road (never floating on top!)
	for cx: float in [-1.18, 1.18]:
		_add_grounded_traffic_cone(holder, cx, 0.0, cone_mat, wht_mat, steel_mat)


# ==============================================================================
# 5. DRIVABLE TRACK SHORTCUTS & VISUAL SIGNPOSTING
# ==============================================================================
static func _eval_hermite_shortcut(s0: Vector3, t0: Vector3, s1: Vector3, t1: Vector3, crown: float, steps: int = 18, ramp_bias: bool = false) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for k in range(steps + 1):
		var u := float(k) / float(steps)
		var u2 := u * u
		var u3 := u2 * u
		var h00 := 2.0 * u3 - 3.0 * u2 + 1.0
		var h10 := u3 - 2.0 * u2 + u
		var h01 := -2.0 * u3 + 3.0 * u2
		var h11 := u3 - u2
		var p := Vector3(
			h00 * s0.x + h10 * t0.x + h01 * s1.x + h11 * t1.x,
			s0.y + (s1.y - s0.y) * (3.0 * u2 - 2.0 * u3),
			h00 * s0.z + h10 * t0.z + h01 * s1.z + h11 * t1.z
		)
		var arch_u := pow(sin(u * PI), 1.35)
		if ramp_bias:
			# Smooth climb over first ~20% to vault cleanly above baked bedroom rails, plateau, then descend smoothly
			if u < 0.20:
				arch_u = sin((u / 0.20) * PI * 0.5)
			elif u > 0.80:
				arch_u = sin(((1.0 - u) / 0.20) * PI * 0.5)
			else:
				arch_u = 1.0
			p.y += arch_u * crown
		else:
			p.y += arch_u * crown
		pts.append(p)
	return pts


static func build_track_shortcuts(track_holder: Node3D, theme_id: String, road_pts: Array[Vector3], checkpoints: Array) -> Dictionary:
	var skip_segs: Dictionary = {}
	var active_pts: Array[Vector3] = []
	var shortcut_paths: Array = []
	var extra_checkpoints: Array[Dictionary] = []
	set_active_shortcut_data(skip_segs, active_pts)

	var n := road_pts.size()
	var chosen: Array[Dictionary] = []

	if theme_id == "bedroom" and n >= 5 and checkpoints.size() >= 5:
		# Bespoke curved Toy Ruler & ABC Block Stunt Overpass spanning cp[3] -> cp[4] cleanly above pink rails
		var cp3: Dictionary = checkpoints[3]
		var cp4: Dictionary = checkpoints[4]
		var p3a: Array = cp3["pos"]
		var p4a: Array = cp4["pos"]
		var f3a: Array = cp3["fwd"]
		var r3a: Array = cp3["right"]
		var f4a: Array = cp4["fwd"]
		var r4a: Array = cp4["right"]
		var s0 := Vector3(float(p3a[0]), float(p3a[1]), float(p3a[2]))
		var s1 := Vector3(float(p4a[0]), float(p4a[1]), float(p4a[2]))
		var fwd3 := Vector3(float(f3a[0]), 0.0, float(f3a[2])).normalized()
		var right3 := Vector3(float(r3a[0]), 0.0, float(r3a[2])).normalized()
		var fwd4 := Vector3(float(f4a[0]), 0.0, float(f4a[2])).normalized()
		var right4 := Vector3(float(r4a[0]), 0.0, float(r4a[2])).normalized()
		var chord := Vector3(s1.x - s0.x, 0.0, s1.z - s0.z).length()
		var d_in := (fwd3 * 0.72 + right3 * 0.69).normalized()
		var d_out := (fwd4 * 0.62 - right4 * 0.78).normalized()
		var handle := chord * 0.56
		var cpts := _eval_hermite_shortcut(s0, d_in * handle, s1, d_out * handle, 2.55, 18, true)
		var sc_len := 0.0
		for k in range(cpts.size() - 1):
			sc_len += Vector3(cpts[k + 1].x - cpts[k].x, 0.0, cpts[k + 1].z - cpts[k].z).length()
		chosen.append({
			"entry_idx": 3,
			"exit_idx": 4,
			"entry_side": 1.0,
			"exit_side": 1.0,
			"cpts": cpts,
			"d_in": d_in,
			"d_out": d_out,
			"arc_len": 134.0,
			"sc_len": sc_len,
			"saved_m": maxf(0.0, 134.0 - sc_len),
			"crossed_cp": -1,
			"is_overpass": true,
		})
	elif n >= 24:
		# Map checkpoint positions to nearest road_pts index
		var cp_indices: Array[int] = []
		for cp_d in checkpoints:
			if not (cp_d is Dictionary) or not cp_d.has("pos"):
				continue
			var parr: Array = cp_d["pos"]
			var cp_pos := Vector3(float(parr[0]), float(parr[1]), float(parr[2]))
			var best_i := 0
			var best_d := 1e12
			for ri in range(n):
				var d := cp_pos.distance_squared_to(road_pts[ri])
				if d < best_d:
					best_d = d
					best_i = ri
			cp_indices.append(best_i)

		var frames := _compute_road_frames(road_pts)
		var rights: Array[Vector3] = frames["rights"]
		var fwds: Array[Vector3] = frames["fwds"]

		var cands: Array[Dictionary] = []
		for i in range(5, n - 12):
			for span in range(10, mini(32, n - 2 - i)):
				var j := i + span
				if j >= n - 2:
					continue
				var crossed_cps: Array[int] = []
				for c_num in range(cp_indices.size()):
					var cpi := cp_indices[c_num]
					if cpi >= i and cpi <= j:
						crossed_cps.append(c_num)
				if crossed_cps.size() > 1 or crossed_cps.has(0):
					continue

				var p0 := road_pts[i]
				var p1 := road_pts[j]
				if absf(p1.y - p0.y) > 10.5:
					continue

				var chord_dir := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
				var entry_side := 1.0 if rights[i].dot(chord_dir) >= 0.0 else -1.0
				var exit_side := 1.0 if rights[j].dot(-chord_dir) >= 0.0 else -1.0

				var s0 := p0 + rights[i] * (entry_side * 2.6) - Vector3.UP * 0.04
				var s1 := p1 + rights[j] * (exit_side * 2.6) - Vector3.UP * 0.04
				var chord := Vector3(s1.x - s0.x, 0.0, s1.z - s0.z).length()
				if chord < 62.0 or chord > 155.0:
					continue

				var d_in := (fwds[i] * 0.88 + rights[i] * (entry_side * 0.47)).normalized()
				var d_out := (fwds[j] * 0.88 - rights[j] * (exit_side * 0.47)).normalized()
				var h_len := chord * 0.52
				var cpts := _eval_hermite_shortcut(s0, d_in * h_len, s1, d_out * h_len, 1.15, 18, false)

				var sc_len := 0.0
				var max_turn := 0.0
				var max_grade := 0.0
				for k in range(18):
					var dv := Vector3(cpts[k + 1].x - cpts[k].x, 0.0, cpts[k + 1].z - cpts[k].z)
					var sl := dv.length()
					sc_len += sl
					if sl > 0.1:
						max_grade = maxf(max_grade, absf(cpts[k + 1].y - cpts[k].y) / sl)
					if k > 0:
						var pv := Vector3(cpts[k].x - cpts[k - 1].x, 0.0, cpts[k].z - cpts[k - 1].z)
						if pv.length_squared() > 0.01 and sl > 0.1:
							var dot := clampf(pv.normalized().dot(dv / sl), -1.0, 1.0)
							max_turn = maxf(max_turn, rad_to_deg(acos(dot)))
				if max_turn > 13.5 or max_grade > 0.24:
					continue

				var arc_len := 0.0
				for k in range(i, j):
					arc_len += Vector3(road_pts[k + 1].x - road_pts[k].x, 0.0, road_pts[k + 1].z - road_pts[k].z).length()
				var saved_m := arc_len - sc_len
				if saved_m < 20.0:
					continue

				var mid_ok := true
				for m in range(3, 16):
					if _min_pts_clearance_xz(cpts[m], road_pts) < 10.5:
						mid_ok = false
						break
					if theme_id == "kitchen" and cpts[m].x >= 16.0 and cpts[m].x <= 68.0 and cpts[m].z >= -34.0 and cpts[m].z <= 34.0:
						mid_ok = false
						break
				if not mid_ok:
					continue

				var score := saved_m * (1.0 - max_turn / 45.0)
				if theme_id == "mountain" and i >= 18:
					score += 9.5
				cands.append({
					"score": score,
					"entry_idx": i,
					"exit_idx": j,
					"entry_side": entry_side,
					"exit_side": exit_side,
					"cpts": cpts,
					"d_in": d_in,
					"d_out": d_out,
					"arc_len": arc_len,
					"sc_len": sc_len,
					"saved_m": saved_m,
					"crossed_cp": crossed_cps[0] if crossed_cps.size() == 1 else -1,
					"is_overpass": false,
				})

		cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
		for cand in cands:
			var ci := int(cand["entry_idx"])
			var cj := int(cand["exit_idx"])
			var overlaps := false
			for sel in chosen:
				var si_0 := int(sel["entry_idx"])
				var sj_0 := int(sel["exit_idx"])
				if not (cj + 5 <= si_0 or ci >= sj_0 + 5):
					overlaps = true
					break
			if not overlaps:
				chosen.append(cand)
				if chosen.size() >= 2:
					break

	if chosen.is_empty():
		set_active_shortcut_data(skip_segs, active_pts)
		return {"skip_segs": skip_segs, "shortcuts": [], "shortcut_pts": active_pts, "shortcut_paths": shortcut_paths, "extra_checkpoints": extra_checkpoints}

	var root := Node3D.new()
	root.name = "TrackShortcuts"
	track_holder.add_child(root)

	# Theme-matched shortcut deck, curb, chevron accent, pier & shoulder scenery materials
	var deck_mat: StandardMaterial3D
	var curb_mat: StandardMaterial3D
	var accent_mat: StandardMaterial3D
	var pier_mat: StandardMaterial3D
	var prop1_mat: StandardMaterial3D
	var prop2_mat: StandardMaterial3D
	match theme_id:
		"neon":
			deck_mat = _make_tex_mat("sc_deck_neon", TEX_NEON_METAL, Color(0.24, 0.30, 0.42), 0.34, 2.0, 0.60)
			curb_mat = _make_color_mat("sc_curb_neon", Color(0.14, 0.16, 0.22), 0.48, 0.45)
			accent_mat = _make_color_mat("sc_acc_neon", Color(0.12, 0.96, 1.0), 0.14, 0.0, Color(0.12, 0.92, 1.0), 2.3)
			pier_mat = _make_color_mat("sc_pier_neon", Color(0.22, 0.24, 0.30), 0.55, 0.40)
			prop1_mat = _make_color_mat("sc_p1_neon", Color(1.0, 0.22, 0.84), 0.18, 0.0, Color(1.0, 0.22, 0.84), 2.2)
			prop2_mat = _make_color_mat("sc_p2_neon", Color(0.14, 0.92, 1.0), 0.18, 0.0, Color(0.14, 0.92, 1.0), 2.0)
		"volcano":
			deck_mat = _make_tex_mat("sc_deck_volc", TEX_CAVERN_WALL, Color(0.48, 0.38, 0.36), 0.80, 2.0, 0.14)
			curb_mat = _make_color_mat("sc_curb_volc", Color(0.18, 0.14, 0.14), 0.72, 0.25)
			accent_mat = _make_color_mat("sc_acc_volc", Color(1.0, 0.44, 0.10), 0.20, 0.0, Color(1.0, 0.42, 0.08), 2.1)
			pier_mat = _make_color_mat("sc_pier_volc", Color(0.22, 0.17, 0.17), 0.86, 0.08)
			prop1_mat = _make_color_mat("sc_p1_volc", Color(1.0, 0.36, 0.08), 0.24, 0.0, Color(1.0, 0.32, 0.06), 2.2)
			prop2_mat = _make_color_mat("sc_p2_volc", Color(0.26, 0.20, 0.20), 0.84, 0.10)
		"freezer":
			deck_mat = _make_color_mat("sc_deck_frost", Color(0.66, 0.88, 0.98), 0.20, 0.10)
			deck_mat.clearcoat_enabled = true
			deck_mat.clearcoat = 0.75
			curb_mat = _make_color_mat("sc_curb_frost", Color(0.84, 0.93, 0.98), 0.55, 0.04)
			accent_mat = _make_color_mat("sc_acc_frost", Color(0.20, 0.94, 0.94), 0.16, 0.0, Color(0.20, 0.92, 0.92), 2.0)
			pier_mat = _make_color_mat("sc_pier_frost", Color(0.46, 0.72, 0.88), 0.35, 0.05)
			prop1_mat = _make_color_mat("sc_p1_frost", Color(0.42, 0.88, 1.0), 0.18, 0.0, Color(0.28, 0.84, 1.0), 1.6)
			prop2_mat = _make_color_mat("sc_p2_frost", Color(0.92, 0.96, 1.0), 0.75, 0.0)
		"mountain":
			deck_mat = _make_tex_mat("sc_deck_mtn", TEX_MOUNTAIN_CLIFF, Color(0.70, 0.72, 0.76), 0.76, 2.0, 0.08)
			curb_mat = _make_color_mat("sc_curb_mtn", Color(0.58, 0.62, 0.66), 0.58, 0.30)
			accent_mat = _make_color_mat("sc_acc_mtn", Color(1.0, 0.72, 0.16), 0.22, 0.0, Color(1.0, 0.68, 0.12), 1.8)
			pier_mat = _make_color_mat("sc_pier_mtn", Color(0.46, 0.44, 0.42), 0.86, 0.02)
			prop1_mat = _make_color_mat("sc_p1_mtn", Color(0.18, 0.48, 0.24), 0.84, 0.0)
			prop2_mat = _make_color_mat("sc_p2_mtn", Color(0.94, 0.52, 0.14), 0.40, 0.0, Color(0.94, 0.48, 0.10), 1.1)
		"beach":
			deck_mat = _make_tex_mat("sc_deck_beach", TEX_WOOD_PLANKS, Color(0.88, 0.74, 0.54), 0.78, 2.0, 0.02)
			curb_mat = _make_color_mat("sc_curb_beach", Color(0.54, 0.36, 0.22), 0.84, 0.0)
			accent_mat = _make_color_mat("sc_acc_beach", Color(1.0, 0.76, 0.20), 0.22, 0.0, Color(1.0, 0.68, 0.14), 1.8)
			pier_mat = _make_color_mat("sc_pier_beach", Color(0.46, 0.30, 0.18), 0.88, 0.0)
			prop1_mat = _make_color_mat("sc_p1_beach", Color(1.0, 0.48, 0.12), 0.25, 0.0, Color(1.0, 0.46, 0.10), 2.1)
			prop2_mat = _make_color_mat("sc_p2_beach", Color(0.22, 0.72, 0.32), 0.82, 0.0)
		"kitchen":
			deck_mat = _make_tex_mat("sc_deck_kitchen", TEX_WOOD_PLANKS, Color(0.86, 0.70, 0.46), 0.80, 2.0, 0.0)
			curb_mat = _make_color_mat("sc_curb_kitchen", Color(0.80, 0.24, 0.18), 0.78, 0.0)
			accent_mat = _make_color_mat("sc_acc_kitchen", Color(1.0, 0.82, 0.22), 0.22, 0.0, Color(1.0, 0.78, 0.16), 1.7)
			pier_mat = _make_color_mat("sc_pier_kitchen", Color(0.72, 0.52, 0.30), 0.82, 0.0)
			prop1_mat = _make_color_mat("sc_p1_kitchen", Color(0.22, 0.56, 0.84), 0.76, 0.0)
			prop2_mat = _make_color_mat("sc_p2_kitchen", Color(0.95, 0.82, 0.24), 0.74, 0.0)
		"bedroom":
			deck_mat = _make_color_mat("sc_deck_bed", Color(0.95, 0.78, 0.22), 0.74, 0.02)
			curb_mat = _make_color_mat("sc_curb_bed", Color(0.86, 0.22, 0.18), 0.74, 0.0)
			accent_mat = _make_color_mat("sc_acc_bed", Color(0.20, 0.78, 1.0), 0.20, 0.0, Color(0.20, 0.78, 1.0), 1.8)
			pier_mat = _make_color_mat("sc_pier_bed", Color(0.22, 0.52, 0.88), 0.76, 0.0)
			prop1_mat = _make_color_mat("sc_p1_bed", Color(0.26, 0.78, 0.34), 0.76, 0.0)
			prop2_mat = _make_color_mat("sc_p2_bed", Color(0.92, 0.26, 0.20), 0.76, 0.0)
		_:
			deck_mat = _make_tex_mat("sc_deck_wood", TEX_WOOD_PLANKS, Color(0.82, 0.66, 0.46), 0.80, 2.0, 0.02)
			curb_mat = _make_color_mat("sc_curb_forest", Color(0.46, 0.30, 0.18), 0.86, 0.0)
			accent_mat = _make_color_mat("sc_acc_gold", Color(1.0, 0.82, 0.18), 0.20, 0.0, Color(1.0, 0.76, 0.12), 1.8)
			pier_mat = _make_color_mat("sc_pier_forest", Color(0.42, 0.28, 0.16), 0.88, 0.0)
			prop1_mat = _make_color_mat("sc_p1_forest", Color(0.18, 0.54, 0.22), 0.84, 0.0)
			prop2_mat = _make_color_mat("sc_p2_forest", Color(1.0, 0.78, 0.22), 0.22, 0.0, Color(1.0, 0.74, 0.16), 1.9)

	var box_m := _get_mesh("box_1")
	var cone_m := _get_mesh("cone_1")
	var sph_m := _get_mesh("sphere_1")
	var boost_scn := load("res://scenes/obstacles/boost_pad.tscn") as PackedScene
	var coin_scn := load("res://scenes/obstacles/gold_coin.tscn") as PackedScene

	var deck_xforms: Array[Transform3D] = []
	var curb_xforms: Array[Transform3D] = []
	var glow_xforms: Array[Transform3D] = []
	var pier_xforms: Array[Transform3D] = []
	var prop1_xforms: Array[Transform3D] = []
	var prop2_xforms: Array[Transform3D] = []

	var deck_body := StaticBody3D.new()
	deck_body.name = "ShortcutDecks"
	deck_body.collision_layer = 1
	deck_body.collision_mask = 0
	root.add_child(deck_body)

	var curb_body := StaticBody3D.new()
	curb_body.name = "ShortcutCurbs"
	curb_body.collision_layer = 2
	curb_body.collision_mask = 0
	var curb_phys := PhysicsMaterial.new()
	curb_phys.friction = 0.0
	curb_phys.bounce = 0.14
	curb_body.physics_material_override = curb_phys
	root.add_child(curb_body)

	var r_rights: Array[Vector3] = []
	var r_fwds: Array[Vector3] = []
	if n >= 24:
		var road_frames := _compute_road_frames(road_pts)
		r_rights = road_frames["rights"]
		r_fwds = road_frames["fwds"]

	for sc in chosen:
		var ei: int = int(sc["entry_idx"])
		var xi: int = int(sc["exit_idx"])
		var es: int = 1 if float(sc["entry_side"]) >= 0.0 else -1
		var xs: int = 1 if float(sc["exit_side"]) >= 0.0 else -1
		var cpts: Array[Vector3] = sc["cpts"]
		var is_overpass: bool = bool(sc.get("is_overpass", false))

		for p in cpts:
			active_pts.append(p)
		shortcut_paths.append(cpts)

		# Geometrically exact barrier gaps along entry & exit merge zone so zero rails block the off-ramp!
		if not is_overpass and n >= 24:
			for off: int in range(-2, 7):
				var k: int = (ei + off + n) % n
				var k_next: int = (k + 1) % n
				var r0 := road_pts[k] + r_rights[k] * (float(es) * 6.38)
				var r1 := road_pts[k_next] + r_rights[k_next] * (float(es) * 6.38)
				var rmid := (r0 + r1) * 0.5
				var near_sc := false
				for ci in range(0, mini(7, cpts.size())):
					var cp := cpts[ci]
					if Vector2(rmid.x - cp.x, rmid.z - cp.z).length() < 7.4 or Vector2(r0.x - cp.x, r0.z - cp.z).length() < 7.0 or Vector2(r1.x - cp.x, r1.z - cp.z).length() < 7.0:
						near_sc = true
						break
				if near_sc or off in [-1, 0, 1, 2]:
					skip_segs["%d_%d" % [k, es]] = true
			for off: int in range(-6, 3):
				var k: int = (xi + off + n) % n
				var k_next: int = (k + 1) % n
				var r0 := road_pts[k] + r_rights[k] * (float(xs) * 6.38)
				var r1 := road_pts[k_next] + r_rights[k_next] * (float(xs) * 6.38)
				var rmid := (r0 + r1) * 0.5
				var near_sc := false
				for ci in range(maxi(0, cpts.size() - 7), cpts.size()):
					var cp := cpts[ci]
					if Vector2(rmid.x - cp.x, rmid.z - cp.z).length() < 7.4 or Vector2(r0.x - cp.x, r0.z - cp.z).length() < 7.0 or Vector2(r1.x - cp.x, r1.z - cp.z).length() < 7.0:
						near_sc = true
						break
				if near_sc or off in [-2, -1, 0, 1]:
					skip_segs["%d_%d" % [k, xs]] = true

		# Build 18 smooth flared drivable deck segments + curb walls + glowing lane chevrons + themed scenery
		var segs := cpts.size() - 1
		for si in range(segs):
			var pa := cpts[si]
			var pb := cpts[si + 1]
			var seg_v := pb - pa
			var seg_l := seg_v.length()
			if seg_l < 0.05:
				continue
			var seg_fwd := seg_v / seg_l
			var flat_fwd := Vector3(seg_fwd.x, 0.0, seg_fwd.z).normalized()
			var sc_right := flat_fwd.cross(Vector3.UP).normalized()
			var seg_up := sc_right.cross(-seg_fwd).normalized()
			var seg_basis := Basis(sc_right, seg_up, -seg_fwd).orthonormalized()
			var seg_mid := (pa + pb) * 0.5 - seg_up * 0.30

			var w := 8.6
			var slab_h := 0.54
			var y_drop := slab_h * 0.5
			if si == 0 or si == segs - 1:
				slab_h = 0.28
				y_drop = slab_h * 0.5 + 0.03
			var s_mid := (pa + pb) * 0.5 - seg_up * y_drop

			deck_xforms.append(Transform3D(seg_basis.scaled_local(Vector3(w, slab_h, seg_l + 0.16)), s_mid))

			var cs := CollisionShape3D.new()
			var bshape := BoxShape3D.new()
			bshape.size = Vector3(w, slab_h, seg_l + 0.16)
			cs.shape = bshape
			cs.transform = Transform3D(seg_basis, s_mid)
			deck_body.add_child(cs)

			# Glowing edge strips along both edges
			for cside: float in [-1.0, 1.0]:
				glow_xforms.append(Transform3D(seg_basis.scaled_local(Vector3(0.24, 0.14, seg_l + 0.14)), s_mid + sc_right * (cside * (w * 0.5 - 0.16)) + seg_up * (y_drop + 0.04)))

			# Center-line directional dash strips guiding the racing line
			glow_xforms.append(Transform3D(seg_basis.scaled_local(Vector3(0.55, 0.05, seg_l * 0.52)), (pa + pb) * 0.5 + seg_up * 0.03))

			# Raised side curbs + low collision walls on bridge span (2..15) so cars stay smoothly guided
			if si >= 2 and si <= segs - 3:
				for cside: float in [-1.0, 1.0]:
					var curb_pos := s_mid + sc_right * (cside * (w * 0.5 + 0.18)) + seg_up * (y_drop + 0.14)
					curb_xforms.append(Transform3D(seg_basis.scaled_local(Vector3(0.40, 0.62, seg_l + 0.42)), curb_pos))
					var c_cs := CollisionShape3D.new()
					var c_box := BoxShape3D.new()
					c_box.size = Vector3(0.45, 1.10, seg_l + 0.45)
					c_cs.shape = c_box
					c_cs.transform = Transform3D(seg_basis, s_mid + sc_right * (cside * (w * 0.5 + 0.22)) + seg_up * (y_drop + 0.38))
					curb_body.add_child(c_cs)

				# Support piers descending smoothly into ground/water/lava every 3 segments
				if si % 3 == 0:
					var base_y := pa.y - 16.0
					var pier_h := maxf(4.0, pa.y - 0.25 - base_y)
					for pside: float in [-3.4, 3.4]:
						var pp := Vector3(pa.x, base_y + pier_h * 0.5, pa.z) + sc_right * pside
						pier_xforms.append(Transform3D(Basis(sc_right, Vector3.UP, -flat_fwd).orthonormalized().scaled_local(Vector3(0.95, pier_h, 0.95)), pp))

				# Themed rail-mounted trail lanterns & spires seated directly on the bridge curb edges (zero floating props!)
				if si % 2 == 1:
					for pside: float in [-1.0, 1.0]:
						var curb_top := (pa + pb) * 0.5 + sc_right * (pside * (w * 0.5 + 0.18)) + seg_up * 0.44
						var pbasis := Basis(sc_right, Vector3.UP, -flat_fwd).orthonormalized()
						pier_xforms.append(Transform3D(pbasis.scaled_local(Vector3(0.24, 1.55, 0.24)), curb_top + Vector3.UP * 0.72))
						prop2_xforms.append(Transform3D(pbasis.scaled_local(Vector3(0.44, 0.44, 0.44)), curb_top + Vector3.UP * 1.62))
						if si % 4 == 1:
							prop1_xforms.append(Transform3D(pbasis.scaled_local(Vector3(0.55, 0.95, 0.55)), curb_top + Vector3.UP * 2.10))

		# Unmistakable Entrance Signpost Portal at segment 3 (clear of main road checkpoints!) + Pre-Approach Chevron Sign
		var arch_p := cpts[3]
		var arch_fwd := Vector3(cpts[4].x - cpts[2].x, 0.0, cpts[4].z - cpts[2].z).normalized()
		var arch_r := arch_fwd.cross(Vector3.UP).normalized()
		var arch_b := Basis(arch_r, Vector3.UP, -arch_fwd).orthonormalized()
		for aside: float in [-1.0, 1.0]:
			pier_xforms.append(Transform3D(arch_b.scaled_local(Vector3(0.58, 6.4, 0.58)), arch_p + arch_r * (aside * 5.0) + Vector3.UP * 2.9))
			prop2_xforms.append(Transform3D(arch_b.scaled_local(Vector3(0.85, 0.85, 0.85)), arch_p + arch_r * (aside * 5.0) + Vector3.UP * 6.3))
		glow_xforms.append(Transform3D(arch_b.scaled_local(Vector3(11.0, 0.72, 0.62)), arch_p + Vector3.UP * 5.8))
		# Twin chevron guide bars angled below crossbar pointing into the shortcut
		for cside: float in [-1.0, 1.0]:
			var cb := arch_b.rotated(arch_fwd, cside * 0.28).scaled_local(Vector3(1.6, 0.28, 0.52))
			glow_xforms.append(Transform3D(cb, arch_p + arch_r * (cside * 2.2) + Vector3.UP * 5.05))

		# Exit Merge Portal Beacons at segment segs - 2
		var ex_p := cpts[segs - 2]
		var ex_fwd := Vector3(cpts[segs].x - cpts[segs - 3].x, 0.0, cpts[segs].z - cpts[segs - 3].z).normalized()
		var ex_r := ex_fwd.cross(Vector3.UP).normalized()
		var ex_b := Basis(ex_r, Vector3.UP, -ex_fwd).orthonormalized()
		for aside: float in [-1.0, 1.0]:
			pier_xforms.append(Transform3D(ex_b.scaled_local(Vector3(0.48, 4.6, 0.48)), ex_p + ex_r * (aside * 5.2) + Vector3.UP * 2.1))
			glow_xforms.append(Transform3D(ex_b.scaled_local(Vector3(0.75, 0.75, 0.75)), ex_p + ex_r * (aside * 5.2) + Vector3.UP * 4.55))

		# Upstream approach warning arrow & lead-in lane chevrons on main road before entrance
		if not is_overpass and n >= 24:
			var warn_i := (ei - 2 + n) % n
			var warn_p := road_pts[warn_i] + r_rights[warn_i] * (float(es) * 6.8)
			var warn_b := Basis(r_rights[warn_i], Vector3.UP, -r_fwds[warn_i]).orthonormalized()
			pier_xforms.append(Transform3D(warn_b.scaled_local(Vector3(0.28, 3.6, 0.28)), warn_p + Vector3.UP * 1.6))
			curb_xforms.append(Transform3D(warn_b.scaled_local(Vector3(2.2, 1.35, 0.24)), warn_p + Vector3.UP * 3.3))
			var arrow_b := warn_b.rotated(r_fwds[warn_i], float(es) * -0.45)
			glow_xforms.append(Transform3D(arrow_b.scaled_local(Vector3(1.5, 0.36, 0.32)), warn_p + Vector3.UP * 3.35 - r_fwds[warn_i] * 0.15))
			for lead_off: int in [-1, 0]:
				var li: int = (ei + lead_off + n) % n
				var lp := road_pts[li] + r_rights[li] * (float(es) * 2.6) + Vector3.UP * 0.04
				var lb := Basis(r_rights[li], Vector3.UP, -r_fwds[li]).orthonormalized().rotated(Vector3.UP, float(es) * -0.22)
				glow_xforms.append(Transform3D(lb.scaled_local(Vector3(0.65, 0.05, 3.4)), lp))

		# Linked intermediate checkpoint trigger so crossing the shortcut counts cleanly toward laps
		var crossed_cp: int = int(sc.get("crossed_cp", -1))
		if crossed_cp > 0:
			var mid_i := cpts.size() / 2
			var mp := cpts[mid_i]
			var mf := Vector3(cpts[mid_i + 1].x - cpts[mid_i - 1].x, 0.0, cpts[mid_i + 1].z - cpts[mid_i - 1].z).normalized()
			var mr := mf.cross(Vector3.UP).normalized()
			extra_checkpoints.append({"idx": crossed_cp, "pos": mp, "fwd": mf, "right": mr})

		# Risk-reward payoff: 2 Boost Pads + 6 Gold Coins along the shortcut racing line!
		if boost_scn:
			for b_idx in [4, 12]:
				var bp_p := cpts[b_idx] + Vector3.UP * 0.03
				var bf := Vector3(cpts[b_idx + 1].x - cpts[b_idx - 1].x, 0.0, cpts[b_idx + 1].z - cpts[b_idx - 1].z).normalized()
				var br := bf.cross(Vector3.UP).normalized()
				var bb := Basis(br, Vector3.UP, -bf).orthonormalized()
				var bp := boost_scn.instantiate() as Node3D
				if bp:
					bp.transform = Transform3D(bb, bp_p)
					bp.set("track_theme", theme_id)
					root.add_child(bp)
		if coin_scn:
			for c_idx in [3, 5, 8, 10, 13, 15]:
				var cp_pos := cpts[c_idx] + Vector3.UP * 0.85
				var coin := coin_scn.instantiate() as Node3D
				if coin:
					coin.position = cp_pos
					root.add_child(coin)

	_add_multimesh(root, box_m, deck_mat, deck_xforms, false, 185.0)
	_add_multimesh(root, box_m, curb_mat, curb_xforms, false, 175.0)
	_add_multimesh(root, box_m, accent_mat, glow_xforms, false, 195.0)
	_add_multimesh(root, box_m, pier_mat, pier_xforms, false, 185.0)
	_add_multimesh(root, cone_m, prop1_mat, prop1_xforms, false, 165.0)
	_add_multimesh(root, sph_m, prop2_mat, prop2_xforms, false, 165.0)

	set_active_shortcut_data(skip_segs, active_pts)
	return {
		"skip_segs": skip_segs,
		"shortcuts": chosen,
		"shortcut_pts": active_pts,
		"shortcut_paths": shortcut_paths,
		"extra_checkpoints": extra_checkpoints,
	}


