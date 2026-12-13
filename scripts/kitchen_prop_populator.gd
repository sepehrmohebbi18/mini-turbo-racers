class_name KitchenPropPopulator
extends RefCounted
## Dedicated Micro-Machines / Toy-Story scale 3D Kitchen room & prop populator for the Kitchen track.
## Encloses the track in a sunlit 4-wall + ceiling kitchen room (zero void), dresses plain cubes into
## detailed cabinets/appliances, builds a Kitchen Start/Finish landmark arch, and clusters oversized
## matte props safely outside the racing line using MultiMeshInstance3D batching.

const PBR := preload("res://scripts/pbr_material_factory.gd")
const WALL_TILE_TEX := "res://assets/textures/kitchen_wall_tiles.jpg"

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func _hash_f(seed_val: int) -> float:
	var n := (seed_val * 1103515245 + 12345) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	n = (n ^ (n >> 16)) & 0x7fffffff
	return float(n) / 2147483647.0


static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var r := ResourceLoader.load(path)
		if r is Texture2D:
			tex = r as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	_tex_cache[path] = tex
	return tex


static func _min_road_clearance_xz(pos: Vector3, road_pts: Array[Vector3]) -> float:
	var best_sq := 1e12
	for rp in road_pts:
		var dx := pos.x - rp.x
		var dz := pos.z - rp.z
		var d2 := dx * dx + dz * dz
		if d2 < best_sq:
			best_sq = d2
	return minf(sqrt(best_sq), TrackEnvironmentBuilder.min_shortcut_clearance_xz(pos))


static func _make_matte_mat(key: String, col: Color, roughness: float = 0.84, metallic: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	m.clearcoat_enabled = false
	_mat_cache[key] = m
	return m


static func _make_emissive_mat(key: String, col: Color, em_col: Color, energy: float, roughness: float = 0.30) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.emission_enabled = true
	m.emission = em_col
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


static func _get_checkered_cloth_mat(key: String, col_a: Color, col_b: Color, uv_x: float = 2.0, uv_y: float = 3.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var w := 128
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var cx := (x / 16) & 1
			var cy := (y / 16) & 1
			var col := col_a if (cx == cy) else col_b
			if cx != cy and ((x / 16) % 2 == 0 or (y / 16) % 2 == 0):
				col = col_a.lerp(col_b, 0.45)
			var weave := (_hash_f(x * 73 + y * 19) - 0.5) * 0.04
			img.set_pixel(x, y, Color(clampf(col.r + weave, 0.0, 1.0), clampf(col.g + weave, 0.0, 1.0), clampf(col.b + weave, 0.0, 1.0), 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.90
	m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.uv1_scale = Vector3(uv_x, uv_y, 1.0)
	_mat_cache[key] = m
	return m


static func _get_cheese_wedge_mesh() -> ArrayMesh:
	if _mesh_cache.has("cheese_wedge"):
		return _mesh_cache["cheese_wedge"] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b0 := Vector3(0.0, 0.0, -0.85)
	var b1 := Vector3(-0.72, 0.0, 0.75)
	var b2 := Vector3(0.72, 0.0, 0.75)
	var t0 := Vector3(0.0, 0.72, -0.85)
	var t1 := Vector3(-0.72, 0.72, 0.75)
	var t2 := Vector3(0.72, 0.72, 0.75)
	for tri in [[t0, t2, t1], [b0, b1, b2], [b0, b2, t2], [b0, t2, t0], [b2, b1, t1], [b2, t1, t2], [b1, b0, t0], [b1, t0, t1]]:
		st.add_vertex(tri[0])
		st.add_vertex(tri[1])
		st.add_vertex(tri[2])
	st.generate_normals()
	var m := st.commit()
	_mesh_cache["cheese_wedge"] = m
	return m


static func _get_shard_mesh() -> ArrayMesh:
	if _mesh_cache.has("ceramic_shard"):
		return _mesh_cache["ceramic_shard"] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p0 := Vector3(0.0, 0.06, -0.35)
	var p1 := Vector3(-0.24, 0.04, 0.25)
	var p2 := Vector3(0.28, 0.05, 0.18)
	var b0 := Vector3(0.0, 0.0, -0.35)
	var b1 := Vector3(-0.24, 0.0, 0.25)
	var b2 := Vector3(0.28, 0.0, 0.18)
	for tri in [[p0, p2, p1], [b0, b1, b2], [b0, b2, p2], [b0, p2, p0], [b2, b1, p1], [b2, p1, p2], [b1, b0, p0], [b1, p0, p1]]:
		st.add_vertex(tri[0])
		st.add_vertex(tri[1])
		st.add_vertex(tri[2])
	st.generate_normals()
	var m := st.commit()
	_mesh_cache["ceramic_shard"] = m
	return m


static func _get_draped_cloth_mesh() -> ArrayMesh:
	if _mesh_cache.has("draped_cloth"):
		return _mesh_cache["draped_cloth"] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 8
	var rows := 6
	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for r in range(rows + 1):
		var v := float(r) / float(rows)
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var x := (u - 0.5) * 1.0
			var y := -v * 1.0
			var z := sin(u * PI * 5.0) * 0.09 * v + (0.04 * sin(v * PI))
			verts.append(Vector3(x, y, z))
			uvs.append(Vector2(u, v))
	for r in range(rows):
		for c in range(cols):
			var i0 := r * (cols + 1) + c
			var i1 := i0 + 1
			var i2 := i0 + (cols + 1)
			var i3 := i2 + 1
			st.set_uv(uvs[i0]); st.add_vertex(verts[i0])
			st.set_uv(uvs[i1]); st.add_vertex(verts[i1])
			st.set_uv(uvs[i3]); st.add_vertex(verts[i3])
			st.set_uv(uvs[i0]); st.add_vertex(verts[i0])
			st.set_uv(uvs[i3]); st.add_vertex(verts[i3])
			st.set_uv(uvs[i2]); st.add_vertex(verts[i2])
	st.generate_normals()
	var m := st.commit()
	_mesh_cache["draped_cloth"] = m
	return m


static func _get_mesh(key: String) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	var m: Mesh = null
	match key:
		"box_1":
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE
			m = bm
		"cyl_1":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.5
			cm.bottom_radius = 0.5
			cm.height = 1.0
			cm.radial_segments = 14
			m = cm
		"sphere_1":
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 12
			sm.rings = 6
			m = sm
		"torus_1":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.30
			tm.outer_radius = 0.52
			tm.rings = 14
			tm.ring_segments = 8
			m = tm
		"disc_1":
			var dm := CylinderMesh.new()
			dm.top_radius = 0.5
			dm.bottom_radius = 0.5
			dm.height = 0.04
			dm.radial_segments = 16
			m = dm
		"plane_1":
			var pm := PlaneMesh.new()
			pm.size = Vector2.ONE
			m = pm
		"apple_core_waist":
			var aw := CylinderMesh.new()
			aw.top_radius = 0.24
			aw.bottom_radius = 0.22
			aw.height = 0.65
			aw.radial_segments = 10
			m = aw
		"plate_half":
			var ph := CylinderMesh.new()
			ph.top_radius = 0.52
			ph.bottom_radius = 0.38
			ph.height = 0.14
			ph.radial_segments = 14
			m = ph
		"bowl_outer":
			var bw := CylinderMesh.new()
			bw.top_radius = 0.68
			bw.bottom_radius = 0.36
			bw.height = 0.48
			bw.radial_segments = 16
			m = bw
	_mesh_cache[key] = m
	return m


static func _add_multimesh(parent: Node3D, mesh: Mesh, mat: Material, xforms: Array[Transform3D], cast_shadows: bool = true, vis_end: float = 0.0) -> void:
	if xforms.is_empty() or mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
	parent.add_child(mmi)


static func _add_contact_ao(parent: Node3D, pos: Vector3, sx: float, sz: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _get_mesh("plane_1")
	mi.position = pos + Vector3.UP * 0.025
	mi.scale = Vector3(sx, 1.0, sz)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _mat_cache.get("k_contact_ao") as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.albedo_texture = PBR.get_contact_ao_texture()
		mat.render_priority = -1
		_mat_cache["k_contact_ao"] = mat
	mi.material_override = mat
	parent.add_child(mi)


static func _build_enclosed_kitchen_room(root: Node3D, env_inst: Node) -> void:
	# Hide minimal raw GLB walls/floor and replace with a rich, fully enclosed 4-wall + ceiling 3D Kitchen Room
	var floor_tex := _load_tex("res://assets/textures/wood_planks.png")
	var wall_tile_tex := _load_tex(WALL_TILE_TEX)

	var floor_mat := _make_matte_mat("k_room_floor", Color(0.80, 0.62, 0.44), 0.84)
	if floor_tex:
		floor_mat.albedo_texture = floor_tex
		floor_mat.uv1_scale = Vector3(26.0, 26.0, 1.0)
		PBR.apply_pbr_detail(floor_mat, floor_tex, "k_room_fl_pbr", 1.8, 0.62, 0.48)

	var backsplash_mat := _make_matte_mat("k_backsplash_tiles", Color(0.98, 0.97, 0.95), 0.82)
	if wall_tile_tex:
		backsplash_mat.albedo_texture = wall_tile_tex
		backsplash_mat.uv1_triplanar = true
		backsplash_mat.uv1_world_triplanar = true
		backsplash_mat.uv1_scale = Vector3(0.055, 0.055, 0.055)
		PBR.apply_pbr_detail(backsplash_mat, wall_tile_tex, "k_backsplash_pbr", 2.0, 0.70, 0.45)

	var upper_wall_mat := _make_matte_mat("k_upper_wall", Color(0.95, 0.90, 0.80), 0.90)
	var trim_wood_mat := _make_matte_mat("k_trim_wood", Color(0.62, 0.44, 0.28), 0.80)
	var ceiling_mat := _make_matte_mat("k_ceiling", Color(0.96, 0.93, 0.87), 0.90)
	var cab_sage_mat := _make_matte_mat("k_cab_sage", Color(0.42, 0.58, 0.52), 0.82)
	var cab_door_mat := _make_matte_mat("k_cab_door", Color(0.48, 0.65, 0.58), 0.80)
	var counter_top_mat := _make_matte_mat("k_counter_top", Color(0.82, 0.64, 0.44), 0.78)
	if floor_tex:
		counter_top_mat.albedo_texture = floor_tex
		counter_top_mat.uv1_scale = Vector3(4.0, 4.0, 1.0)
	var steel_mat := _make_matte_mat("k_steel", Color(0.76, 0.80, 0.85), 0.30, 0.80)
	var dark_iron_mat := _make_matte_mat("k_dark_iron", Color(0.16, 0.17, 0.19), 0.50, 0.55)
	var fridge_mat := _make_matte_mat("k_fridge", Color(0.84, 0.92, 0.89), 0.52, 0.15)
	var window_glow := _make_emissive_mat("k_window_sky", Color(0.95, 0.98, 1.0), Color(1.0, 0.96, 0.86), 1.55, 0.15)
	var lamp_glow := _make_emissive_mat("k_lamp_glow", Color(1.0, 0.96, 0.86), Color(1.0, 0.92, 0.74), 1.80, 0.20)
	var curtain_mat := _make_matte_mat("k_curtain", Color(0.92, 0.56, 0.48), 0.90)

	if env_inst != null:
		for child in env_inst.get_children():
			if not (child is MeshInstance3D):
				continue
			var mi := child as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			match mi.name:
				"Plane":
					mi.material_override = floor_mat
				"Cube", "Cube_001", "Cube_002":
					mi.visible = false # Replaced by enclosed 4-wall tiled backsplash + painted walls
				"Cube_004":
					mi.material_override = cab_sage_mat
				"Cube_005":
					mi.material_override = counter_top_mat
				"Cylinder", "Cube_003":
					mi.material_override = steel_mat

	var box_m := _get_mesh("box_1")
	var cyl_m := _get_mesh("cyl_1")
	var sph_m := _get_mesh("sphere_1")

	# 4 Enclosed Room Walls (x in [-116, 188], z in [-156, 156], y in [-1, 96])
	# Lower tiled backsplash (y = -1..42) + wooden chair rail + upper wall (y = 42..96)
	var walls := [
		{"pos": Vector3(36.0, 20.5, -156.0), "size": Vector3(312.0, 43.0, 4.0), "upper_y": 69.0, "upper_h": 54.0, "rail_y": 42.0}, # North (ahead of start)
		{"pos": Vector3(36.0, 20.5, 156.0), "size": Vector3(312.0, 43.0, 4.0), "upper_y": 69.0, "upper_h": 54.0, "rail_y": 42.0},  # South (behind start)
		{"pos": Vector3(-116.0, 20.5, 0.0), "size": Vector3(4.0, 43.0, 316.0), "upper_y": 69.0, "upper_h": 54.0, "rail_y": 42.0},  # West
		{"pos": Vector3(188.0, 20.5, 0.0), "size": Vector3(4.0, 43.0, 316.0), "upper_y": 69.0, "upper_h": 54.0, "rail_y": 42.0},   # East
	]
	for w in walls:
		var lower := MeshInstance3D.new()
		lower.mesh = box_m
		lower.position = w["pos"]
		lower.scale = w["size"]
		lower.material_override = backsplash_mat
		lower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lower)

		var upper := MeshInstance3D.new()
		upper.mesh = box_m
		upper.position = Vector3(w["pos"].x, w["upper_y"], w["pos"].z)
		upper.scale = Vector3(w["size"].x, w["upper_h"], w["size"].z)
		upper.material_override = upper_wall_mat
		upper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(upper)

		var rail := MeshInstance3D.new()
		rail.mesh = box_m
		rail.position = Vector3(w["pos"].x, w["rail_y"], w["pos"].z)
		rail.scale = Vector3(w["size"].x + 1.6, 2.2, w["size"].z + 1.6)
		rail.material_override = trim_wood_mat
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rail)

	# Full Indoor Ceiling + Wooden Ceiling Beams + Warm Pendant Lamps
	var ceiling := MeshInstance3D.new()
	ceiling.mesh = box_m
	ceiling.position = Vector3(36.0, 96.0, 0.0)
	ceiling.scale = Vector3(316.0, 4.0, 320.0)
	ceiling.material_override = ceiling_mat
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ceiling)

	for bz in [-90.0, -30.0, 30.0, 90.0]:
		var beam := MeshInstance3D.new()
		beam.mesh = box_m
		beam.position = Vector3(36.0, 92.0, bz)
		beam.scale = Vector3(304.0, 4.5, 5.5)
		beam.material_override = trim_wood_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(beam)

	for lp in [Vector3(-10.0, 82.0, -55.0), Vector3(70.0, 82.0, -55.0), Vector3(35.0, 82.0, 45.0)]:
		var cord := MeshInstance3D.new()
		cord.mesh = cyl_m
		cord.position = lp + Vector3(0.0, 7.0, 0.0)
		cord.scale = Vector3(0.6, 14.0, 0.6)
		cord.material_override = dark_iron_mat
		cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cord)
		var shade := MeshInstance3D.new()
		shade.mesh = _get_mesh("bowl_outer")
		shade.position = lp
		shade.scale = Vector3(7.5, 6.0, 7.5)
		shade.material_override = cab_sage_mat
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(shade)
		var bulb := MeshInstance3D.new()
		bulb.mesh = sph_m
		bulb.position = lp - Vector3(0.0, 1.5, 0.0)
		bulb.scale = Vector3(4.0, 3.2, 4.0)
		bulb.material_override = lamp_glow
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bulb)

	# Giant Sunlit Kitchen Window on the North Wall (z = -153, straight ahead from the start line!)
	var win_pos := Vector3(32.0, 56.0, -153.2)
	var win_glass := MeshInstance3D.new()
	win_glass.mesh = box_m
	win_glass.position = win_pos
	win_glass.scale = Vector3(84.0, 44.0, 1.2)
	win_glass.material_override = window_glow
	win_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(win_glass)
	for mx in [-42.0, -14.0, 14.0, 42.0]:
		var bar := MeshInstance3D.new()
		bar.mesh = box_m
		bar.position = win_pos + Vector3(mx, 0.0, 0.8)
		bar.scale = Vector3(2.4, 46.0, 2.2)
		bar.material_override = trim_wood_mat
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bar)
	for my in [-22.0, 0.0, 22.0]:
		var bar := MeshInstance3D.new()
		bar.mesh = box_m
		bar.position = win_pos + Vector3(0.0, my, 0.8)
		bar.scale = Vector3(88.0, 2.4, 2.2)
		bar.material_override = trim_wood_mat
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bar)
	for cx in [-48.0, 48.0]:
		var curt := MeshInstance3D.new()
		curt.mesh = box_m
		curt.position = win_pos + Vector3(cx, 0.0, 1.6)
		curt.scale = Vector3(13.0, 50.0, 2.8)
		curt.material_override = curtain_mat
		curt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(curt)

	# Dress Cube_004 (left giant cabinet) with overhanging wooden countertop + cabinet doors + handles
	var cab_top := MeshInstance3D.new()
	cab_top.mesh = box_m
	cab_top.position = Vector3(-62.0, 41.8, -35.0)
	cab_top.scale = Vector3(45.5, 2.4, 65.5)
	cab_top.material_override = counter_top_mat
	cab_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cab_top)
	for dz in [-52.0, -35.0, -18.0]:
		var door := MeshInstance3D.new()
		door.mesh = box_m
		door.position = Vector3(-40.6, 20.0, dz)
		door.scale = Vector3(1.2, 30.0, 14.5)
		door.material_override = cab_door_mat
		door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(door)
		var handle := MeshInstance3D.new()
		handle.mesh = cyl_m
		handle.position = Vector3(-39.6, 26.0, dz + 4.5)
		handle.scale = Vector3(0.7, 5.2, 0.7)
		handle.material_override = steel_mat
		handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(handle)

	# Giant Stove & Stainless Steel Range Hood against the North-West Wall (x = -52, z = -135)
	var stove_pos := Vector3(-54.0, 18.0, -138.0)
	var stove_body := MeshInstance3D.new()
	stove_body.mesh = box_m
	stove_body.position = stove_pos
	stove_body.scale = Vector3(44.0, 38.0, 32.0)
	stove_body.material_override = steel_mat
	stove_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stove_body)
	var oven_win := MeshInstance3D.new()
	oven_win.mesh = box_m
	oven_win.position = stove_pos + Vector3(0.0, -3.0, 16.2)
	oven_win.scale = Vector3(30.0, 19.0, 1.0)
	oven_win.material_override = dark_iron_mat
	oven_win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(oven_win)
	var hood := MeshInstance3D.new()
	hood.mesh = box_m
	hood.position = Vector3(-54.0, 68.0, -142.0)
	hood.scale = Vector3(46.0, 22.0, 26.0)
	hood.material_override = steel_mat
	hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hood)
	for bx in [-11.0, 11.0]:
		for bz in [-6.0, 6.0]:
			var burner := MeshInstance3D.new()
			burner.mesh = _get_mesh("torus_1")
			burner.position = stove_pos + Vector3(bx, 19.3, bz)
			burner.scale = Vector3(9.5, 1.5, 9.5)
			burner.material_override = dark_iron_mat
			burner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(burner)

	# Giant Refrigerator Silhouette along the East Wall (x = 166, z = 48)
	var fridge_pos := Vector3(166.0, 42.0, 48.0)
	var fridge_body := MeshInstance3D.new()
	fridge_body.mesh = box_m
	fridge_body.position = fridge_pos
	fridge_body.scale = Vector3(36.0, 86.0, 42.0)
	fridge_body.material_override = fridge_mat
	fridge_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fridge_body)
	for fy in [54.0, 22.0]:
		var f_handle := MeshInstance3D.new()
		f_handle.mesh = cyl_m
		f_handle.position = Vector3(147.2, fy, 33.0)
		f_handle.scale = Vector3(1.2, 16.0, 1.2)
		f_handle.material_override = steel_mat
		f_handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(f_handle)
	var f_seam := MeshInstance3D.new()
	f_seam.mesh = box_m
	f_seam.position = Vector3(147.8, 56.0, 48.0)
	f_seam.scale = Vector3(0.8, 1.2, 42.5)
	f_seam.material_override = dark_iron_mat
	f_seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(f_seam)


static func _spawn_apple_core(parent: Node3D, pos: Vector3, rot_y: float, scale_u: float, is_green: bool) -> void:
	_add_contact_ao(parent, Vector3(pos.x, pos.y - 0.65 * scale_u, pos.z), 2.4 * scale_u, 2.0 * scale_u)
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(0.08, rot_y, 1.32)
	n.scale = Vector3.ONE * scale_u
	parent.add_child(n)

	var skin_mat := _make_matte_mat("k_apple_grn" if is_green else "k_apple_red", Color(0.28, 0.70, 0.20) if is_green else Color(0.80, 0.16, 0.14), 0.82)
	var core_mat := _make_matte_mat("k_apple_core", Color(0.94, 0.88, 0.70), 0.86)
	var seed_mat := _make_matte_mat("k_apple_seed", Color(0.18, 0.11, 0.07), 0.82)

	var top_cap := MeshInstance3D.new()
	top_cap.mesh = _get_mesh("sphere_1")
	top_cap.scale = Vector3(1.15, 0.48, 1.15)
	top_cap.position = Vector3(0.0, 0.50, 0.0)
	top_cap.material_override = skin_mat
	n.add_child(top_cap)

	var bot_cap := MeshInstance3D.new()
	bot_cap.mesh = _get_mesh("sphere_1")
	bot_cap.scale = Vector3(1.08, 0.44, 1.08)
	bot_cap.position = Vector3(0.0, -0.48, 0.0)
	bot_cap.material_override = skin_mat
	n.add_child(bot_cap)

	var waist := MeshInstance3D.new()
	waist.mesh = _get_mesh("apple_core_waist")
	waist.material_override = core_mat
	n.add_child(waist)

	var stem := MeshInstance3D.new()
	stem.mesh = _get_mesh("cyl_1")
	stem.scale = Vector3(0.10, 0.34, 0.10)
	stem.position = Vector3(0.0, 0.80, 0.0)
	stem.rotation.z = 0.25
	stem.material_override = seed_mat
	n.add_child(stem)

	for sy: float in [-0.12, 0.10]:
		var sd := MeshInstance3D.new()
		sd.mesh = _get_mesh("sphere_1")
		sd.scale = Vector3(0.08, 0.13, 0.08)
		sd.position = Vector3(0.22, sy, 0.05)
		sd.material_override = seed_mat
		n.add_child(sd)


static func _spawn_coffee_mug(parent: Node3D, pos: Vector3, rot_y: float, scale_u: float, mug_col: Color) -> void:
	_add_contact_ao(parent, pos, 2.6 * scale_u, 2.2 * scale_u)
	var n := Node3D.new()
	n.position = pos + Vector3.UP * (0.48 * scale_u)
	n.rotation = Vector3(1.48, rot_y, 0.12)
	n.scale = Vector3.ONE * scale_u
	parent.add_child(n)

	var mug_mat := _make_matte_mat("k_mug_%s" % mug_col.to_html(false), mug_col, 0.76)
	var coffee_mat := _make_matte_mat("k_coffee_dark", Color(0.12, 0.06, 0.03), 0.34)

	var body := MeshInstance3D.new()
	body.mesh = _get_mesh("cyl_1")
	body.scale = Vector3(0.95, 1.15, 0.95)
	body.material_override = mug_mat
	n.add_child(body)

	var inside := MeshInstance3D.new()
	inside.mesh = _get_mesh("disc_1")
	inside.scale = Vector3(0.84, 1.0, 0.84)
	inside.position = Vector3(0.0, 0.57, 0.0)
	inside.material_override = coffee_mat
	n.add_child(inside)

	var handle := MeshInstance3D.new()
	handle.mesh = _get_mesh("torus_1")
	handle.scale = Vector3(0.55, 0.55, 0.45)
	handle.position = Vector3(0.52, 0.0, 0.0)
	handle.rotation.x = PI * 0.5
	handle.material_override = mug_mat
	n.add_child(handle)


static func _spawn_spilled_cereal_bowl(parent: Node3D, pos: Vector3, rot_y: float, scale_u: float, bowl_col: Color, crumb_xforms: Array[Transform3D]) -> void:
	_add_contact_ao(parent, pos, 2.8 * scale_u, 2.8 * scale_u)
	var bowl := MeshInstance3D.new()
	bowl.mesh = _get_mesh("bowl_outer")
	bowl.position = pos + Vector3.UP * (0.28 * scale_u)
	bowl.rotation = Vector3(0.55, rot_y, 0.18) # Tilted spilled cereal bowl
	bowl.scale = Vector3.ONE * (1.8 * scale_u)
	bowl.material_override = _make_matte_mat("k_bowl_%s" % bowl_col.to_html(false), bowl_col, 0.78)
	parent.add_child(bowl)

	var dir := Vector3(sin(rot_y), 0.0, cos(rot_y))
	for ci in range(7):
		var spread := (float(ci) - 3.0) * 0.45 * scale_u
		var fwd_d := (0.9 + _hash_f(ci * 37) * 1.4) * scale_u
		var cpos := pos + dir * fwd_d + Vector3(-dir.z, 0.0, dir.x) * spread + Vector3.UP * 0.10
		crumb_xforms.append(Transform3D(Basis(Vector3.UP, ci * 0.9).scaled_local(Vector3.ONE * (0.55 * scale_u)), cpos))


static func _spawn_silver_utensil(parent: Node3D, pos: Vector3, rot_y: float, tilt_z: float, scale_u: float, is_fork: bool) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(0.0, rot_y, tilt_z)
	n.scale = Vector3.ONE * scale_u
	parent.add_child(n)

	var silver_mat := _make_matte_mat("k_silver_utensil", Color(0.84, 0.87, 0.92), 0.24, 0.85)
	var box_m := _get_mesh("box_1")

	var handle := MeshInstance3D.new()
	handle.mesh = box_m
	handle.scale = Vector3(0.28, 3.8, 0.08)
	handle.position = Vector3(0.0, 1.9, 0.0)
	handle.material_override = silver_mat
	n.add_child(handle)

	if is_fork:
		var neck := MeshInstance3D.new()
		neck.mesh = box_m
		neck.scale = Vector3(0.75, 0.20, 0.08)
		neck.position = Vector3(0.0, 3.85, 0.0)
		neck.material_override = silver_mat
		n.add_child(neck)
		for tx: float in [-0.30, -0.10, 0.10, 0.30]:
			var tine := MeshInstance3D.new()
			tine.mesh = box_m
			tine.scale = Vector3(0.09, 0.92, 0.07)
			tine.position = Vector3(tx, 4.35, 0.0)
			tine.material_override = silver_mat
			n.add_child(tine)
	else:
		var head := MeshInstance3D.new()
		head.mesh = _get_mesh("sphere_1")
		head.scale = Vector3(0.82, 1.25, 0.18)
		head.position = Vector3(0.0, 4.35, 0.0)
		head.material_override = silver_mat
		n.add_child(head)


static func _spawn_cereal_box(parent: Node3D, pos: Vector3, rot_y: float, scale_u: float, box_col: Color, stripe_col: Color, upright: bool = false) -> void:
	_add_contact_ao(parent, pos, 2.2 * scale_u, 1.8 * scale_u)
	var n := Node3D.new()
	n.scale = Vector3(1.15, 1.55, 0.42) * scale_u
	if upright:
		n.position = pos + Vector3.UP * (0.775 * scale_u)
		n.rotation = Vector3(0.0, rot_y, 0.0)
	else:
		n.position = pos + Vector3.UP * (0.38 * scale_u)
		n.rotation = Vector3(1.36, rot_y, 0.18)
	parent.add_child(n)

	var main_mat := _make_matte_mat("k_cereal_%s" % box_col.to_html(false), box_col, 0.84)
	var band_mat := _make_matte_mat("k_cereal_b_%s" % stripe_col.to_html(false), stripe_col, 0.82)

	var body := MeshInstance3D.new()
	body.mesh = _get_mesh("box_1")
	body.material_override = main_mat
	n.add_child(body)

	var band := MeshInstance3D.new()
	band.mesh = _get_mesh("box_1")
	band.scale = Vector3(1.02, 0.34, 1.03)
	band.position = Vector3(0.0, 0.14, 0.0)
	band.material_override = band_mat
	n.add_child(band)


static func _spawn_salt_pepper_pair(parent: Node3D, pos: Vector3, rot_y: float, scale_u: float) -> void:
	var glass_mat := _make_matte_mat("k_shaker_body", Color(0.92, 0.90, 0.86), 0.72)
	var pepper_mat := _make_matte_mat("k_pepper_body", Color(0.22, 0.18, 0.16), 0.78)
	var cap_mat := _make_matte_mat("k_shaker_cap", Color(0.74, 0.76, 0.80), 0.38, 0.65)
	var right := Vector3(cos(rot_y), 0.0, -sin(rot_y))

	for idx in range(2):
		var sp := pos + right * (float(idx * 2 - 1) * 1.45 * scale_u)
		_add_contact_ao(parent, sp, 1.6 * scale_u, 1.6 * scale_u)
		var b := MeshInstance3D.new()
		b.mesh = _get_mesh("cyl_1")
		b.scale = Vector3(1.15, 2.25, 1.15) * scale_u
		b.position = sp + Vector3.UP * (1.125 * scale_u)
		b.material_override = glass_mat if idx == 0 else pepper_mat
		parent.add_child(b)

		var cap := MeshInstance3D.new()
		cap.mesh = _get_mesh("sphere_1")
		cap.scale = Vector3(1.18, 0.70, 1.18) * scale_u
		cap.position = sp + Vector3.UP * (2.25 * scale_u)
		cap.material_override = cap_mat
		parent.add_child(cap)


static func _build_start_finish_kitchen_arch(root: Node3D, road_pts: Array[Vector3]) -> void:
	# Place the Kitchen Landmark Arch slightly ahead of spawn (road_pts[3]) so it frames the start grid without blocking ChaseCamera!
	var p0 := road_pts[3]
	var p1 := road_pts[4]
	var fwd := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var basis := Basis(right, Vector3.UP, -fwd).orthonormalized()

	var box_m := _get_mesh("box_1")
	var cyl_m := _get_mesh("cyl_1")
	var pin_wood_mat := _make_matte_mat("k_pin_wood", Color(0.78, 0.58, 0.34), 0.82)
	var pin_handle_mat := _make_matte_mat("k_pin_red", Color(0.82, 0.18, 0.16), 0.80)
	var banner_mat := _get_checkered_cloth_mat("k_start_banner", Color(0.12, 0.12, 0.14), Color(0.96, 0.96, 0.94), 6.0, 1.0)
	var spice_cols := [Color(0.86, 0.24, 0.18), Color(0.20, 0.58, 0.32), Color(0.94, 0.68, 0.16)]

	# Two giant stacked spice-jar towers grounded down to y = -1.0 flanking the start straight
	for side: float in [-1.0, 1.0]:
		var tower_xz := p0 + right * (side * 8.4)
		var base_y := -1.0
		var tower_top := p0.y + 8.6
		var col_h := tower_top - base_y
		var jar := MeshInstance3D.new()
		jar.mesh = cyl_m
		jar.transform = Transform3D(basis.scaled_local(Vector3(2.8, col_h, 2.8)), Vector3(tower_xz.x, base_y + col_h * 0.5, tower_xz.z))
		jar.material_override = _make_matte_mat("k_spice_%d" % int(side + 2), spice_cols[0 if side < 0 else 1], 0.80)
		root.add_child(jar)

		var lid := MeshInstance3D.new()
		lid.mesh = cyl_m
		lid.transform = Transform3D(basis.scaled_local(Vector3(3.1, 1.1, 3.1)), Vector3(tower_xz.x, tower_top + 0.55, tower_xz.z))
		lid.material_override = _make_matte_mat("k_steel", Color(0.76, 0.80, 0.85), 0.30, 0.80)
		root.add_child(lid)

	# Giant horizontal wooden rolling pin spanning across the start line + hanging checkered banner high enough for clear sightline
	var arch_y := p0.y + 9.6
	var pin_b := basis.rotated(fwd, PI * 0.5).scaled_local(Vector3(1.55, 16.8, 1.55))
	var pin_mi := MeshInstance3D.new()
	pin_mi.mesh = cyl_m
	pin_mi.transform = Transform3D(pin_b, Vector3(p0.x, arch_y, p0.z))
	pin_mi.material_override = pin_wood_mat
	root.add_child(pin_mi)
	for hs: float in [-9.8, 9.8]:
		var h_mi := MeshInstance3D.new()
		h_mi.mesh = cyl_m
		h_mi.transform = Transform3D(basis.rotated(fwd, PI * 0.5).scaled_local(Vector3(0.65, 2.2, 0.65)), Vector3(p0.x, arch_y, p0.z) + right * hs)
		h_mi.material_override = pin_handle_mat
		root.add_child(h_mi)

	var banner := MeshInstance3D.new()
	banner.mesh = box_m
	banner.transform = Transform3D(basis.scaled_local(Vector3(14.2, 1.75, 0.25)), Vector3(p0.x, arch_y - 1.50, p0.z))
	banner.material_override = banner_mat
	root.add_child(banner)


static func populate_kitchen(track_holder: Node3D, env_inst: Node, road_pts: Array[Vector3]) -> void:
	if track_holder == null or road_pts.size() < 12:
		return
	var root := Node3D.new()
	root.name = "KitchenStoryProps"
	track_holder.add_child(root)

	# 1. Fully enclosed 4-wall + ceiling 3D Kitchen Room & dressed cabinets/appliances
	_build_enclosed_kitchen_room(root, env_inst)

	# 2. Oversized Kitchen Landmark Start/Finish Arch
	_build_start_finish_kitchen_arch(root, road_pts)

	# Shared matte materials for batched MultiMesh props
	var cheese_mat := _make_matte_mat("k_cheese", Color(0.96, 0.78, 0.16), 0.82)
	var cheese_hole_mat := _make_matte_mat("k_cheese_hole", Color(0.68, 0.48, 0.08), 0.86)
	var plate_white_mat := _make_matte_mat("k_plate_wht", Color(0.95, 0.94, 0.90), 0.76)
	var plate_blue_mat := _make_matte_mat("k_plate_blu", Color(0.20, 0.42, 0.76), 0.78)
	var puddle_mat := _make_matte_mat("k_puddle", Color(0.11, 0.06, 0.03), 0.32)
	var crumb_mat := _make_matte_mat("k_crumb", Color(0.86, 0.62, 0.22), 0.88)
	var pin_wood_mat := _make_matte_mat("k_pin_wood", Color(0.78, 0.58, 0.34), 0.82)
	var pin_handle_mat := _make_matte_mat("k_pin_red", Color(0.82, 0.18, 0.16), 0.80)
	var cloth_red_mat := _get_checkered_cloth_mat("k_cloth_red", Color(0.82, 0.18, 0.16), Color(0.96, 0.94, 0.90))
	var cloth_blue_mat := _get_checkered_cloth_mat("k_cloth_blue", Color(0.18, 0.42, 0.78), Color(0.95, 0.95, 0.92))

	var cheese_xforms: Array[Transform3D] = []
	var cheese_hole_xforms: Array[Transform3D] = []
	var plate_xforms: Array[Transform3D] = []
	var plate_rim_xforms: Array[Transform3D] = []
	var shard_xforms: Array[Transform3D] = []
	var puddle_xforms: Array[Transform3D] = []
	var crumb_xforms: Array[Transform3D] = []
	var pin_body_xforms: Array[Transform3D] = []
	var pin_handle_xforms: Array[Transform3D] = []
	var cloth_red_xforms: Array[Transform3D] = []
	var cloth_blue_xforms: Array[Transform3D] = []

	# 3. Immediate Start-Straight Hero Foreground Props (visible right from frame 1, outside racing line!)
	# Right-hand kitchen island edge (Cube_005 at y = 8.0) & foreground floor
	_spawn_coffee_mug(root, Vector3(19.5, 8.0, -18.0), 0.85, 2.7, Color(0.90, 0.24, 0.18))
	puddle_xforms.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(5.2, 1.0, 4.0)), Vector3(17.5, 8.04, -15.5)))
	_spawn_apple_core(root, Vector3(20.0, 9.45, -7.5), 0.65, 2.3, false)
	_spawn_silver_utensil(root, Vector3(15.2, -1.0, -25.0), 0.25, 0.22, 3.2, true)
	_spawn_silver_utensil(root, Vector3(15.2, -1.0, -40.0), -0.30, 0.24, 3.2, false)
	_spawn_spilled_cereal_bowl(root, Vector3(21.5, 8.0, -30.0), -0.8, 1.6, Color(0.24, 0.56, 0.84), crumb_xforms)
	_spawn_salt_pepper_pair(root, Vector3(25.0, 8.0, -14.0), 0.40, 2.8)
	_spawn_cereal_box(root, Vector3(31.0, 8.0, -24.0), -0.45, 4.2, Color(0.18, 0.52, 0.86), Color(1.0, 0.82, 0.18), true)

	# Left-hand foreground counter/floor (along Cube_004 & left start shoulder)
	_spawn_silver_utensil(root, Vector3(-36.5, -1.0, -18.0), 1.4, -0.18, 4.5, false)
	_spawn_cereal_box(root, Vector3(-34.0, -1.0, -34.0), 0.4, 4.5, Color(0.92, 0.22, 0.18), Color(1.0, 0.84, 0.16), true)

	# Island & Cabinet Checkered Tablecloths
	cloth_red_xforms.append(Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT).scaled_local(Vector3(22.0, 8.8, 1.0)), Vector3(15.85, 8.02, -12.0)))
	cloth_blue_xforms.append(Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT).scaled_local(Vector3(18.0, 8.8, 1.0)), Vector3(68.15, 8.02, -4.0)))
	cloth_red_xforms.append(Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT).scaled_local(Vector3(24.0, 16.0, 1.0)), Vector3(-40.4, 26.0, -35.0)))

	# 4. Natural Storytelling Vignettes around the entire track loop (strictly outside 6.4m road!)
	var n := road_pts.size()
	var prev_cluster_idx := -10
	for i in range(4, n - 3):
		var p0 := road_pts[i]
		var p1 := road_pts[(i + 1) % n]
		var pm := road_pts[(i - 1 + n) % n]
		var seg := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
		var seg_prev := Vector3(p0.x - pm.x, 0.0, p0.z - pm.z)
		if seg.length() < 0.3 or seg_prev.length() < 0.3:
			continue
		var fwd := seg.normalized()
		var fwd_prev := seg_prev.normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var turn_dot := fwd.dot(fwd_prev)
		var turn_cross := fwd_prev.cross(fwd).y

		var is_corner := turn_dot < 0.985
		var gap_ok := (i - prev_cluster_idx) >= (4 if is_corner else 7)
		if not gap_ok or (_hash_f(i * 41) < 0.30 and not is_corner):
			continue
		prev_cluster_idx = i

		var outer_side := -1.0 if turn_cross > 0.0 else 1.0
		if not is_corner:
			outer_side = 1.0 if _hash_f(i * 17) > 0.5 else -1.0

		var shoulder_dist := 11.0 + _hash_f(i * 23) * 6.5
		var raw_xz := p0 + right * (outer_side * shoulder_dist)
		if _min_road_clearance_xz(raw_xz, road_pts) < 9.5:
			continue
		var on_island := (raw_xz.x >= 18.0 and raw_xz.x <= 66.0 and raw_xz.z >= -32.0 and raw_xz.z <= 32.0)
		var ground_y := 8.0 if on_island else -1.0
		var vpos := Vector3(raw_xz.x, ground_y, raw_xz.z)
		var prop_scale := 1.65 if on_island else 3.15

		var kind := int(_hash_f(i * 59) * 5.0) % 5
		var rot_y := _hash_f(i * 31) * TAU
		var b := Basis(Vector3.UP, rot_y)

		match kind:
			0:
				# Broken white-and-blue ceramic plate + scattered shards + Swiss cheese wedge
				plate_xforms.append(Transform3D(b.scaled_local(Vector3(3.6, 1.1, 3.6) * prop_scale * 0.60), vpos + Vector3.UP * 0.14))
				plate_rim_xforms.append(Transform3D(b.scaled_local(Vector3(3.0, 0.16, 3.0) * prop_scale * 0.60), vpos + Vector3.UP * 0.20))
				for si in range(6):
					var sang := _hash_f(i * 71 + si * 13) * TAU
					var sdist := (1.5 + _hash_f(i * 97 + si * 7) * 2.5) * prop_scale * 0.60
					var spos := vpos + Vector3(cos(sang) * sdist, 0.04, sin(sang) * sdist)
					if _min_road_clearance_xz(spos, road_pts) >= 7.8:
						shard_xforms.append(Transform3D(Basis(Vector3.UP, sang).scaled_local(Vector3(1.6, 1.3, 1.6) * prop_scale * 0.60), spos))
				var cpos := vpos + right * (outer_side * 2.8) + fwd * 1.8
				if _min_road_clearance_xz(cpos, road_pts) >= 8.2:
					var cs := 1.7 * prop_scale * 0.60
					var cb := Basis(Vector3.UP, rot_y + 0.7).scaled_local(Vector3(cs, cs * 0.95, cs))
					cheese_xforms.append(Transform3D(cb, cpos))
					cheese_hole_xforms.append(Transform3D(cb.scaled_local(Vector3(0.28, 0.18, 0.28)), cpos + Vector3.UP * (0.68 * cs)))
					cheese_hole_xforms.append(Transform3D(cb.scaled_local(Vector3(0.22, 0.22, 0.22)), cpos + Vector3(0.26 * cs, 0.36 * cs, 0.12 * cs)))
			1:
				# Tilted coffee mug + dark espresso puddle + half-eaten apple core
				_spawn_coffee_mug(root, vpos, rot_y, 1.8 * prop_scale * 0.60, Color(0.92, 0.36, 0.18) if (i % 2 == 0) else Color(0.22, 0.54, 0.80))
				var p_pos := vpos + fwd * (2.0 * prop_scale * 0.60) + Vector3.UP * 0.03
				puddle_xforms.append(Transform3D(b.scaled_local(Vector3(3.8, 1.0, 2.8) * prop_scale * 0.60), p_pos))
				var apos := vpos + right * (outer_side * 2.8) - fwd * 1.6
				if _min_road_clearance_xz(apos, road_pts) >= 8.2:
					_spawn_apple_core(root, apos + Vector3.UP * (0.65 * prop_scale * 0.60), rot_y + 1.1, 1.6 * prop_scale * 0.60, (i % 3 == 0))
			2:
				# Spilled cereal bowl + toasted cereal rings + wooden rolling pin shoulder barrier
				_spawn_spilled_cereal_bowl(root, vpos, rot_y, prop_scale * 0.60, Color(0.92, 0.44, 0.18), crumb_xforms)
				var pin_pos := p0 + right * (outer_side * 6.85) + Vector3.UP * 0.42
				if not TrackEnvironmentBuilder.is_shortcut_gap_at(i, outer_side) and TrackEnvironmentBuilder.min_shortcut_clearance_xz(pin_pos) >= 8.2:
					var pb := Basis(right, Vector3.UP, -fwd).orthonormalized().rotated(right, PI * 0.5)
					pin_body_xforms.append(Transform3D(pb.scaled_local(Vector3(0.85, 4.2, 0.85)), pin_pos))
					for hs: float in [-2.6, 2.6]:
						pin_handle_xforms.append(Transform3D(pb.scaled_local(Vector3(0.34, 1.1, 0.34)), pin_pos + fwd * hs))
			3:
				# Upright cereal box + silver fork/spoon landmark
				_spawn_cereal_box(root, vpos, rot_y, 2.1 * prop_scale * 0.60, Color(0.92, 0.22, 0.18), Color(1.0, 0.84, 0.16), true)
				_spawn_silver_utensil(root, vpos + fwd * 3.0, rot_y + 0.5, 0.18 * outer_side, 2.2 * prop_scale * 0.60, (i % 2 == 0))
			4:
				# Giant apple core + Swiss cheese wedge + salt/pepper pair
				_spawn_apple_core(root, vpos + Vector3.UP * (0.72 * prop_scale * 0.60), rot_y, 1.8 * prop_scale * 0.60, (i % 2 == 0))
				var ch_pos := vpos + fwd * 2.5
				if _min_road_clearance_xz(ch_pos, road_pts) >= 8.2:
					var cs2 := 1.9 * prop_scale * 0.60
					var cb := Basis(Vector3.UP, rot_y + 1.4).scaled_local(Vector3(cs2, cs2 * 0.95, cs2))
					cheese_xforms.append(Transform3D(cb, ch_pos))
					cheese_hole_xforms.append(Transform3D(cb.scaled_local(Vector3(0.30, 0.18, 0.30)), ch_pos + Vector3.UP * (0.68 * cs2)))

		if p0.y > 7.5 and i % 9 == 0 and not TrackEnvironmentBuilder.is_shortcut_gap_at(i, outer_side):
			var cloth_pos := p0 + right * (outer_side * 6.55) + Vector3.UP * 0.15
			if TrackEnvironmentBuilder.min_shortcut_clearance_xz(cloth_pos) >= 8.2:
				var cb := Basis(right * outer_side, Vector3.UP, -fwd * outer_side).orthonormalized().scaled_local(Vector3(6.8, minf(p0.y + 0.8, 9.5), 1.0))
				if i % 2 == 0:
					cloth_red_xforms.append(Transform3D(cb, cloth_pos))
				else:
					cloth_blue_xforms.append(Transform3D(cb, cloth_pos))

	# 5. Giant Wooden Rolling-Pin Archways framing straights (grounded cleanly down to y = -1.0)
	for arch_idx in [14, 58]:
		if arch_idx < n:
			var ap := road_pts[arch_idx]
			var ap_next := road_pts[(arch_idx + 1) % n]
			var afwd := Vector3(ap_next.x - ap.x, 0.0, ap_next.z - ap.z).normalized()
			var aright := afwd.cross(Vector3.UP).normalized()
			var abasis := Basis(aright, Vector3.UP, -afwd).orthonormalized()
			var top_y := ap.y + 10.2
			var leg_h := top_y + 1.0
			for aside: float in [-1.0, 1.0]:
				var leg_pos := ap + aright * (aside * 8.4)
				if _min_road_clearance_xz(leg_pos, road_pts) >= 7.8:
					pin_body_xforms.append(Transform3D(abasis.scaled_local(Vector3(1.05, leg_h, 1.05)), Vector3(leg_pos.x, -1.0 + leg_h * 0.5, leg_pos.z)))
			pin_body_xforms.append(Transform3D(abasis.rotated(afwd, PI * 0.5).scaled_local(Vector3(1.15, 18.8, 1.15)), Vector3(ap.x, top_y, ap.z)))

	# Commit batched MultiMeshes for 60 FPS WebGL performance
	_add_multimesh(root, _get_cheese_wedge_mesh(), cheese_mat, cheese_xforms, true, 175.0)
	_add_multimesh(root, _get_mesh("cyl_1"), cheese_hole_mat, cheese_hole_xforms, false, 145.0)
	_add_multimesh(root, _get_mesh("plate_half"), plate_white_mat, plate_xforms, false, 165.0)
	_add_multimesh(root, _get_mesh("torus_1"), plate_blue_mat, plate_rim_xforms, false, 165.0)
	_add_multimesh(root, _get_shard_mesh(), plate_white_mat, shard_xforms, false, 130.0)
	_add_multimesh(root, _get_mesh("disc_1"), puddle_mat, puddle_xforms, false, 150.0)
	_add_multimesh(root, _get_mesh("torus_1"), crumb_mat, crumb_xforms, false, 125.0)
	_add_multimesh(root, _get_mesh("cyl_1"), pin_wood_mat, pin_body_xforms, false, 185.0)
	_add_multimesh(root, _get_mesh("cyl_1"), pin_handle_mat, pin_handle_xforms, false, 185.0)
	_add_multimesh(root, _get_draped_cloth_mesh(), cloth_red_mat, cloth_red_xforms, false, 190.0)
	_add_multimesh(root, _get_draped_cloth_mesh(), cloth_blue_mat, cloth_blue_xforms, false, 190.0)
