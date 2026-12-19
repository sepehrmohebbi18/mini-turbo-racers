class_name TrackDetailPass
extends RefCounted

## Phase-2 detail layer: per-track themed props placed along the road.
## Purely visual (no collision), shadows off, shared materials, so the
## extra detail costs almost nothing. Called once per race from
## race_controller after the main environment builder.

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}
static var _n: int = 0
static var _rng := RandomNumberGenerator.new()
static var _batch_mode: bool = false
static var _cur_holder_xf: Transform3D = Transform3D.IDENTITY
static var _batches: Dictionary = {} # key -> {"mesh": Mesh, "mat": Material, "xforms": Array[Transform3D]}


static func _mat(key: String, c: Color, rough: float = 0.85, glow: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.roughness = rough
	if glow > 0.0:
		s.emission_enabled = true
		s.emission = c
		s.emission_energy_multiplier = glow
	_mats[key] = s
	return s


static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	if _batch_mode:
		var rot_rad := Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))
		var local_xf := Transform3D(Basis.from_euler(rot_rad).scaled_local(scl), pos)
		var world_xf := _cur_holder_xf * local_xf
		var key := "%d_%d" % [mesh.get_rid().get_id(), mat.get_rid().get_id() if mat != null else 0]
		if not _batches.has(key):
			var arr: Array[Transform3D] = []
			_batches[key] = {"mesh": mesh, "mat": mat, "xforms": arr}
		(_batches[key]["xforms"] as Array[Transform3D]).append(world_xf)
		return null
	_n += 1
	var mi := MeshInstance3D.new()
	mi.name = "Detail%d" % _n
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 155.0
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var m := _meshes.get("unit_box") as BoxMesh
	if m == null:
		m = BoxMesh.new()
		m.size = Vector3.ONE
		_meshes["unit_box"] = m
	_add(parent, m, pos, mat, rot, size)


static func _sph(parent: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> void:
	var m := _meshes.get("unit_sph") as SphereMesh
	if m == null:
		m = SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = 12
		m.rings = 8
		_meshes["unit_sph"] = m
	_add(parent, m, pos, mat, Vector3.ZERO, scl * r)


static func _cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, sides: int = 12) -> void:
	var eff_sides := mini(sides, 12)
	var ratio := snappedf(rt / maxf(rb, 0.001), 0.05) if rb > 0.001 else 1.0
	var k := "cyl_%.2f_%d" % [ratio, eff_sides]
	var m := _meshes.get(k) as CylinderMesh
	if m == null:
		m = CylinderMesh.new()
		m.top_radius = ratio
		m.bottom_radius = 1.0
		m.height = 1.0
		m.radial_segments = eff_sides
		_meshes[k] = m
	var base_r := maxf(rb, 0.001)
	_add(parent, m, pos, mat, rot, Vector3(base_r, h, base_r))


static func _cone(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var m := _meshes.get("unit_cone") as CylinderMesh
	if m == null:
		m = CylinderMesh.new()
		m.top_radius = 0.01
		m.bottom_radius = 1.0
		m.height = 1.0
		m.radial_segments = 10
		_meshes["unit_cone"] = m
	_add(parent, m, pos, mat, rot, Vector3(r, h, r))


static func _torus(parent: Node3D, inner: float, outer: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var ir := snappedf(inner / maxf(outer, 0.01), 0.05)
	var k := "tor_%.2f" % ir
	var m := _meshes.get(k) as TorusMesh
	if m == null:
		m = TorusMesh.new()
		m.inner_radius = ir
		m.outer_radius = 1.0
		m.rings = 16
		m.ring_segments = 8
		_meshes[k] = m
	_add(parent, m, pos, mat, rot, Vector3.ONE * outer)


static func apply(track_holder: Node3D, track_id: String, road_pts: Array[Vector3]) -> void:
	if road_pts.size() < 3:
		return
	if road_pts.size() < 24:
		# Sparse centerline (e.g. bedroom checkpoints): densify the closed loop.
		var dense: Array[Vector3] = []
		for i in road_pts.size():
			var a := road_pts[i]
			var b := road_pts[(i + 1) % road_pts.size()]
			for j in 16:
				dense.append(a.lerp(b, float(j) / 16.0))
		road_pts = dense
	_rng.seed = hash(track_id)
	var root := Node3D.new()
	root.name = "DetailPass_" + track_id
	track_holder.add_child(root)

	_batches.clear()
	_batch_mode = true
	var dummy_holder := Node3D.new()
	var step := maxi(3, road_pts.size() / 26)
	var variant := 0
	for i in range(2, road_pts.size() - 2, step):
		var p := road_pts[i]
		var tangent := (road_pts[i + 1] - road_pts[i - 1])
		tangent.y = 0.0
		if tangent.length() < 0.01:
			continue
		tangent = tangent.normalized()
		var side := Vector3(-tangent.z, 0, tangent.x)
		var dir := 1.0 if (variant % 2 == 0 or _rng.randf() < 0.22) else -1.0
		var offset := _rng.randf_range(8.6, 14.4)
		var along := _rng.randf_range(-1.8, 1.8)
		var pos := p + side * dir * offset + tangent * along
		if TrackEnvironmentBuilder.min_shortcut_clearance_xz(pos) < 8.5:
			continue
		pos.y = p.y - _rng.randf_range(0.12, 0.22)
		var yaw := atan2(tangent.x, tangent.z) + _rng.randf_range(-0.65, 0.65)
		var lean_x := _rng.randf_range(-0.055, 0.055)
		var lean_z := _rng.randf_range(-0.055, 0.055)
		var base_s := _rng.randf_range(0.88, 1.15)
		var asym := Vector3(base_s * _rng.randf_range(0.94, 1.06), base_s * _rng.randf_range(0.93, 1.08), base_s * _rng.randf_range(0.94, 1.06))
		_cur_holder_xf = Transform3D(Basis.from_euler(Vector3(lean_x, yaw, lean_z)).scaled_local(asym), pos)
		_build_prop(dummy_holder, track_id, variant)
		variant += 1
	dummy_holder.free()
	_batch_mode = false

	var batch_idx := 0
	for b in _batches.values():
		var xfs: Array[Transform3D] = b["xforms"]
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = b["mesh"] as Mesh
		mm.instance_count = xfs.size()
		for xi in range(xfs.size()):
			mm.set_instance_transform(xi, xfs[xi])
		var mmi := MultiMeshInstance3D.new()
		batch_idx += 1
		mmi.name = "DetailBatch%d" % batch_idx
		mmi.multimesh = mm
		if b["mat"] != null:
			mmi.material_override = b["mat"] as Material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 155.0
		root.add_child(mmi)
	_batches.clear()
	print("[DetailPass] ", track_id, " props=", variant, " batches=", batch_idx)
	# Free-route rollout polish for the 7 non-Neon maps (Neon has its own v2 layer).
	TrackEnvironmentBuilder.apply_rollout_polish(track_holder, track_id, road_pts)


static func _build_prop(h: Node3D, track_id: String, v: int) -> void:
	match track_id:
		"forest": _forest(h, v)
		"mountain": _mountain(h, v)
		"volcano": _volcano(h, v)
		"bedroom": _bedroom(h, v)
		"beach": _beach(h, v)
		"freezer": _freezer(h, v)
		"neon": _neon(h, v)
		"kitchen": _kitchen(h, v)
		_: _forest(h, v)


static func _forest(h: Node3D, v: int) -> void:
	var wood := _mat("wood", Color(0.45, 0.30, 0.16))
	var leaf := _mat("leaf", Color(0.16, 0.55, 0.22))
	match v % 5:
		0: # mushroom cluster
			for i in 3:
				var p := Vector3(_rng.randf_range(-0.9, 0.9), 0, _rng.randf_range(-0.9, 0.9))
				var s := _rng.randf_range(0.5, 1.0)
				_cyl(h, 0.16 * s, 0.22 * s, 0.7 * s, p + Vector3(0, 0.35 * s, 0), _mat("cream", Color(0.95, 0.9, 0.78)))
				_sph(h, 0.5 * s, p + Vector3(0, 0.75 * s, 0), _mat("mushred", Color(0.85, 0.18, 0.14)), Vector3(1, 0.55, 1))
				_sph(h, 0.09 * s, p + Vector3(0.2 * s, 0.98 * s, 0.1), _mat("white", Color(1, 1, 1)), Vector3(1, 0.4, 1))
		1: # lantern post + fireflies
			_cyl(h, 0.07, 0.09, 2.6, Vector3(0, 1.3, 0), wood)
			_box(h, Vector3(0.5, 0.6, 0.5), Vector3(0, 2.75, 0), _mat("lantern", Color(1.0, 0.8, 0.35), 0.4, 1.8))
			_cone(h, 0.5, 0.4, Vector3(0, 3.25, 0), wood)
			for i in 6:
				_sph(h, 0.06, Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(0.6, 2.4), _rng.randf_range(-1.6, 1.6)), _mat("firefly", Color(0.75, 1.0, 0.4), 0.3, 2.5))
		2: # signpost
			_cyl(h, 0.08, 0.1, 2.2, Vector3(0, 1.1, 0), wood)
			_box(h, Vector3(1.5, 0.34, 0.08), Vector3(0.45, 1.95, 0), wood, Vector3(0, 0, -4))
			_box(h, Vector3(1.3, 0.34, 0.08), Vector3(-0.4, 1.5, 0), wood, Vector3(0, 0, 5))
		3: # berry bush + flowers
			_sph(h, 0.95, Vector3(0, 0.75, 0), leaf, Vector3(1.15, 0.85, 1.15))
			for i in 9:
				var a := _rng.randf() * TAU
				_sph(h, 0.1, Vector3(cos(a) * 1.0, _rng.randf_range(0.5, 1.3), sin(a) * 1.0), _mat("berry", Color(0.9, 0.2, 0.45), 0.35))
			for i in 7:
				var p := Vector3(_rng.randf_range(-1.7, 1.7), 0.32, _rng.randf_range(-1.7, 1.7))
				_cyl(h, 0.025, 0.025, 0.6, p - Vector3(0, 0.15, 0), leaf)
				_sph(h, 0.13, p + Vector3(0, 0.22, 0), _mat("flower%d" % (i % 3), [Color(1, 0.55, 0.8), Color(1, 0.85, 0.25), Color(0.65, 0.5, 1)][i % 3], 0.4))
		4: # stump with birdhouse
			_cyl(h, 0.55, 0.68, 0.9, Vector3(0, 0.45, 0), wood)
			_cyl(h, 0.5, 0.5, 0.08, Vector3(0, 0.94, 0), _mat("stumpTop", Color(0.8, 0.62, 0.4)))
			_box(h, Vector3(0.62, 0.72, 0.62), Vector3(0, 1.35, 0), _mat("birdhouse", Color(0.2, 0.6, 0.85)))
			_cone(h, 0.58, 0.45, Vector3(0, 1.92, 0), _mat("mushred", Color(0.85, 0.18, 0.14)))
			_cyl(h, 0.13, 0.13, 0.06, Vector3(0, 1.42, -0.33), _mat("dark", Color(0.08, 0.08, 0.1)), Vector3(90, 0, 0))


static func _mountain(h: Node3D, v: int) -> void:
	var rock := _mat("rock", Color(0.45, 0.47, 0.52))
	var snow := _mat("snow", Color(0.95, 0.97, 1.0), 0.55)
	match v % 5:
		0: # prayer-flag pole
			_cyl(h, 0.06, 0.08, 4.2, Vector3(0, 2.1, 0), _mat("wood", Color(0.45, 0.3, 0.16)))
			var cols := [Color(0.2, 0.45, 1), Color(1, 1, 1), Color(0.9, 0.2, 0.2), Color(0.2, 0.8, 0.35), Color(1, 0.8, 0.15)]
			for i in 5:
				_box(h, Vector3(0.55, 0.42, 0.03), Vector3(0.34, 3.85 - float(i) * 0.5, 0), _mat("flag%d" % i, cols[i], 0.7), Vector3(0, _rng.randf_range(-18, 18), 0))
		1: # cairn stack
			var y := 0.0
			for i in 5:
				var r := 0.85 - float(i) * 0.14
				_sph(h, r, Vector3(_rng.randf_range(-0.08, 0.08), y + r * 0.55, 0), rock, Vector3(1.15, 0.62, 1.0))
				y += r * 0.85
			_sph(h, 0.3, Vector3(0, y + 0.25, 0), snow, Vector3(1.1, 0.6, 1))
		2: # warning sign
			_cyl(h, 0.06, 0.06, 2.3, Vector3(0, 1.15, 0), _mat("pole", Color(0.6, 0.62, 0.66), 0.4))
			_box(h, Vector3(1.05, 1.05, 0.07), Vector3(0, 2.55, 0), _mat("signYellow", Color(1.0, 0.78, 0.1), 0.5), Vector3(0, 0, 45))
			_box(h, Vector3(0.16, 0.62, 0.09), Vector3(0, 2.62, -0.02), _mat("dark", Color(0.08, 0.08, 0.1)))
			_sph(h, 0.1, Vector3(0, 2.22, -0.02), _mat("dark", Color(0.08, 0.08, 0.1)))
		3: # snow drift + icicle rock
			_sph(h, 1.25, Vector3(0, 0.25, 0), snow, Vector3(1.35, 0.5, 1.1))
			_sph(h, 0.8, Vector3(0.3, 0.85, 0), rock, Vector3(1.1, 0.95, 1))
			for i in 4:
				_cone(h, 0.11, _rng.randf_range(0.6, 1.1), Vector3(-0.45 + float(i) * 0.3, 0.75, -0.72), _mat("ice", Color(0.65, 0.88, 1.0), 0.18), Vector3(180, 0, 0))
		4: # ski poles + flags gate
			for sx in [-1.1, 1.1]:
				_cyl(h, 0.04, 0.04, 2.0, Vector3(sx, 1.0, 0), _mat("pole", Color(0.6, 0.62, 0.66), 0.4), Vector3(0, 0, sx * 6.0))
				_box(h, Vector3(0.62, 0.45, 0.03), Vector3(sx * 0.82, 1.72, 0), _mat("skiFlag", Color(0.95, 0.3, 0.15), 0.6))
			_sph(h, 0.7, Vector3(0, 0.12, 0.5), snow, Vector3(1.5, 0.35, 1))


static func _volcano(h: Node3D, v: int) -> void:
	var basalt := _mat("basalt", Color(0.16, 0.13, 0.15))
	var lava := _mat("lavaGlow", Color(1.0, 0.38, 0.06), 0.35, 2.2)
	match v % 5:
		0: # obsidian crystal cluster
			for i in 5:
				var p := Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))
				var hh := _rng.randf_range(1.2, 2.6)
				_cone(h, 0.34, hh, p + Vector3(0, hh * 0.5, 0), _mat("obsidian", Color(0.10, 0.07, 0.16), 0.22), Vector3(_rng.randf_range(-14, 14), 0, _rng.randf_range(-14, 14)))
			_sph(h, 0.22, Vector3(0, 0.5, 0), lava)
		1: # lava pool
			_cyl(h, 1.55, 1.75, 0.22, Vector3(0, 0.1, 0), basalt)
			_cyl(h, 1.3, 1.3, 0.1, Vector3(0, 0.24, 0), lava)
			for i in 5:
				_sph(h, _rng.randf_range(0.12, 0.3), Vector3(_rng.randf_range(-0.9, 0.9), 0.34, _rng.randf_range(-0.9, 0.9)), _mat("lavaHot", Color(1.0, 0.75, 0.2), 0.3, 2.6), Vector3(1, 0.55, 1))
		2: # ribcage bones
			for i in 4:
				_torus(h, 0.95 - float(i) * 0.12, 1.08 - float(i) * 0.12, Vector3(0, 0.15, -0.9 + float(i) * 0.6), _mat("bone", Color(0.92, 0.88, 0.78), 0.7))
			_cyl(h, 0.12, 0.12, 2.6, Vector3(0, 1.12, 0), _mat("bone", Color(0.92, 0.88, 0.78), 0.7), Vector3(90, 0, 0))
		3: # torch pair
			for sx in [-0.85, 0.85]:
				_cyl(h, 0.07, 0.1, 2.2, Vector3(sx, 1.1, 0), basalt)
				_cyl(h, 0.24, 0.14, 0.4, Vector3(sx, 2.35, 0), _mat("iron", Color(0.25, 0.25, 0.3), 0.45))
				_cone(h, 0.24, 0.75, Vector3(sx, 2.85, 0), _mat("flame", Color(1.0, 0.55, 0.1), 0.3, 2.8))
				_cone(h, 0.13, 0.5, Vector3(sx, 2.8, 0), _mat("flameCore", Color(1.0, 0.88, 0.35), 0.3, 3.0))
		4: # runestone with glowing cracks
			_box(h, Vector3(1.0, 2.3, 0.55), Vector3(0, 1.15, 0), basalt, Vector3(0, _rng.randf_range(-15, 15), 3))
			for i in 4:
				_box(h, Vector3(0.09, _rng.randf_range(0.5, 1.1), 0.06), Vector3(_rng.randf_range(-0.32, 0.32), _rng.randf_range(0.6, 1.9), -0.3), lava, Vector3(0, 0, _rng.randf_range(-35, 35)))
			_sph(h, 0.65, Vector3(0.7, 0.18, 0.5), _mat("ash", Color(0.42, 0.4, 0.42)), Vector3(1.3, 0.4, 1.1))


static func _bedroom(h: Node3D, v: int) -> void:
	var cols := [Color(0.95, 0.3, 0.3), Color(0.2, 0.55, 0.95), Color(1.0, 0.8, 0.15), Color(0.3, 0.8, 0.4), Color(0.65, 0.4, 0.95)]
	match v % 5:
		0: # toy block tower
			for i in 4:
				_box(h, Vector3(1.05, 1.05, 1.05), Vector3(_rng.randf_range(-0.14, 0.14), 0.53 + float(i) * 1.06, 0), _mat("block%d" % (i % 5), cols[i % 5], 0.5), Vector3(0, _rng.randf_range(-16, 16), 0))
		1: # giant crayons
			for i in 3:
				var p := Vector3(-0.55 + float(i) * 0.55, 0, 0)
				_cyl(h, 0.2, 0.2, 2.3, p + Vector3(0, 1.15, 0), _mat("block%d" % i, cols[i], 0.45), Vector3(0, 0, _rng.randf_range(-9, 9)))
				_cone(h, 0.2, 0.55, p + Vector3(0, 2.58, 0), _mat("cream", Color(0.95, 0.9, 0.78), 0.6), Vector3(0, 0, _rng.randf_range(-9, 9)))
		2: # marble cluster
			for i in 6:
				_sph(h, _rng.randf_range(0.32, 0.55), Vector3(_rng.randf_range(-1.1, 1.1), 0.4, _rng.randf_range(-1.1, 1.1)), _mat("marble%d" % (i % 5), cols[i % 5], 0.12))
		3: # book stack
			for i in 4:
				_box(h, Vector3(1.9 - float(i) * 0.22, 0.34, 1.4 - float(i) * 0.14), Vector3(0, 0.18 + float(i) * 0.35, 0), _mat("block%d" % ((i + 2) % 5), cols[(i + 2) % 5], 0.65), Vector3(0, _rng.randf_range(-14, 14), 0))
				_box(h, Vector3(1.78 - float(i) * 0.22, 0.26, 1.3 - float(i) * 0.14), Vector3(0.05, 0.18 + float(i) * 0.35, 0), _mat("pages", Color(0.97, 0.95, 0.88), 0.8), Vector3(0, _rng.randf_range(-14, 14), 0))
		4: # dice + star nightlight
			_box(h, Vector3(1.25, 1.25, 1.25), Vector3(-0.5, 0.63, 0), _mat("white", Color(1, 1, 1), 0.4), Vector3(0, 24, 0))
			for p in [Vector3(-0.85, 1.28, -0.3), Vector3(-0.5, 1.28, 0.05), Vector3(-0.15, 1.28, 0.4)]:
				_sph(h, 0.13, p, _mat("dark", Color(0.08, 0.08, 0.1)), Vector3(1, 0.35, 1))
			_sph(h, 0.55, Vector3(0.95, 1.5, 0.3), _mat("starlight", Color(1.0, 0.85, 0.3), 0.35, 1.9), Vector3(1, 1, 0.45))
			_cyl(h, 0.05, 0.07, 1.5, Vector3(0.95, 0.75, 0.3), _mat("pole", Color(0.6, 0.62, 0.66), 0.4))


static func _beach(h: Node3D, v: int) -> void:
	var cols := [Color(0.95, 0.35, 0.4), Color(0.15, 0.7, 0.85), Color(1.0, 0.75, 0.2), Color(0.4, 0.85, 0.5)]
	match v % 5:
		0: # beach umbrella + towel
			_cyl(h, 0.05, 0.05, 2.7, Vector3(0, 1.35, 0), _mat("white", Color(1, 1, 1), 0.5), Vector3(0, 0, 9))
			_cone(h, 1.65, 0.65, Vector3(-0.22, 2.85, 0), _mat("umb%d" % (v % 4), cols[v % 4], 0.6), Vector3(0, 0, 9))
			_box(h, Vector3(1.15, 0.06, 2.1), Vector3(0.75, 0.05, 0.35), _mat("umb%d" % ((v + 1) % 4), cols[(v + 1) % 4], 0.8), Vector3(0, 18, 0))
		1: # sandcastle
			_cyl(h, 0.75, 0.95, 0.85, Vector3(0, 0.42, 0), _mat("sand", Color(0.92, 0.8, 0.55), 0.95))
			for sx in [-0.85, 0.85]:
				_cyl(h, 0.38, 0.48, 1.25, Vector3(sx, 0.62, 0.25), _mat("sand", Color(0.92, 0.8, 0.55), 0.95))
				_cone(h, 0.45, 0.5, Vector3(sx, 1.5, 0.25), _mat("sandDark", Color(0.85, 0.7, 0.45), 0.95))
			_cyl(h, 0.03, 0.03, 1.0, Vector3(0, 1.3, 0), _mat("wood", Color(0.45, 0.3, 0.16)))
			_box(h, Vector3(0.55, 0.36, 0.03), Vector3(0.3, 1.65, 0), _mat("umb0", cols[0], 0.6))
		2: # bucket + spade + starfish
			_cyl(h, 0.42, 0.32, 0.65, Vector3(-0.4, 0.33, 0), _mat("umb1", cols[1], 0.5))
			_torus(h, 0.36, 0.42, Vector3(-0.4, 0.72, 0), _mat("umb2", cols[2], 0.5), Vector3(0, 0, 0))
			_cyl(h, 0.045, 0.045, 0.95, Vector3(0.55, 0.5, 0.2), _mat("umb2", cols[2], 0.5), Vector3(0, 0, -38))
			_box(h, Vector3(0.34, 0.5, 0.07), Vector3(0.88, 0.14, 0.2), _mat("umb0", cols[0], 0.5), Vector3(0, 0, -38))
			for i in 5:
				var a := TAU * float(i) / 5.0
				_cone(h, 0.14, 0.55, Vector3(-0.15 + cos(a) * 0.3, 0.1, 0.95 + sin(a) * 0.3), _mat("starfish", Color(1.0, 0.55, 0.25), 0.7), Vector3(90, 0, rad_to_deg(-a)))
		3: # tiki torch pair
			for sx in [-0.9, 0.9]:
				_cyl(h, 0.06, 0.08, 2.3, Vector3(sx, 1.15, 0), _mat("bamboo", Color(0.75, 0.62, 0.35), 0.8))
				_cyl(h, 0.2, 0.13, 0.45, Vector3(sx, 2.5, 0), _mat("bamboo", Color(0.75, 0.62, 0.35), 0.8))
				_cone(h, 0.2, 0.62, Vector3(sx, 3.0, 0), _mat("flame", Color(1.0, 0.55, 0.1), 0.3, 2.8))
		4: # lifebuoy post
			_cyl(h, 0.07, 0.09, 2.1, Vector3(0, 1.05, 0), _mat("wood", Color(0.45, 0.3, 0.16)))
			_torus(h, 0.42, 0.62, Vector3(0, 1.95, -0.12), _mat("white", Color(1, 1, 1), 0.5))
			for i in 4:
				var a := TAU * float(i) / 4.0 + 0.4
				_box(h, Vector3(0.3, 0.3, 0.24), Vector3(cos(a) * 0.52, 1.95 + sin(a) * 0.52, -0.12), _mat("umb0", cols[0], 0.5), Vector3(0, 0, rad_to_deg(a)))


static func _freezer(h: Node3D, v: int) -> void:
	var ice := _mat("ice", Color(0.65, 0.88, 1.0), 0.18)
	var snow := _mat("snow", Color(0.95, 0.97, 1.0), 0.55)
	match v % 5:
		0: # ice crystal cluster
			for i in 5:
				var p := Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))
				var hh := _rng.randf_range(1.1, 2.5)
				_cone(h, 0.32, hh, p + Vector3(0, hh * 0.5, 0), _mat("iceGlow", Color(0.55, 0.9, 1.0), 0.15, 0.7), Vector3(_rng.randf_range(-16, 16), 0, _rng.randf_range(-16, 16)))
		1: # snowman
			_sph(h, 0.72, Vector3(0, 0.6, 0), snow)
			_sph(h, 0.5, Vector3(0, 1.55, 0), snow)
			_sph(h, 0.36, Vector3(0, 2.28, 0), snow)
			_cone(h, 0.09, 0.5, Vector3(0, 2.28, -0.5), _mat("carrot", Color(1.0, 0.5, 0.1), 0.6), Vector3(-90, 0, 0))
			for sx in [-0.13, 0.13]:
				_sph(h, 0.055, Vector3(sx, 2.42, -0.32), _mat("dark", Color(0.08, 0.08, 0.1)))
			_torus(h, 0.3, 0.42, Vector3(0, 1.95, 0), _mat("scarf", Color(0.9, 0.2, 0.3), 0.7), Vector3(90, 0, 0))
			for sx in [-1.0, 1.0]:
				_cyl(h, 0.035, 0.05, 1.0, Vector3(sx * 0.72, 1.75, 0), _mat("wood", Color(0.45, 0.3, 0.16)), Vector3(0, 0, sx * 55.0))
		2: # igloo
			_sph(h, 1.35, Vector3(0, 0.15, 0), snow, Vector3(1.15, 0.85, 1.15))
			_cyl(h, 0.42, 0.48, 0.95, Vector3(0, 0.48, -1.35), ice, Vector3(90, 0, 0))
			_sph(h, 0.34, Vector3(0, 0.48, -1.78), _mat("dark", Color(0.08, 0.1, 0.16)), Vector3(1, 1.15, 0.4))
		3: # ice lanterns
			for sx in [-0.85, 0.85]:
				_cyl(h, 0.06, 0.08, 2.1, Vector3(sx, 1.05, 0), _mat("pole", Color(0.6, 0.62, 0.66), 0.4))
				_sph(h, 0.34, Vector3(sx, 2.35, 0), _mat("iceLantern", Color(0.7, 0.95, 1.0), 0.2, 2.0), Vector3(1, 1.2, 1))
		4: # frozen fish + ice hole
			_cyl(h, 1.15, 1.15, 0.08, Vector3(0, 0.05, 0), ice)
			_sph(h, 0.42, Vector3(0.15, 0.42, -0.2), _mat("fish", Color(0.45, 0.75, 0.9), 0.3), Vector3(0.55, 1.15, 1.0))
			_cone(h, 0.3, 0.55, Vector3(0.15, 0.95, -0.2), _mat("fish", Color(0.45, 0.75, 0.9), 0.3), Vector3(180, 0, 0))
			_sph(h, 0.08, Vector3(0.32, 0.55, -0.48), _mat("dark", Color(0.08, 0.08, 0.1)))


static func _neon(h: Node3D, v: int) -> void:
	var dark := _mat("cityDark", Color(0.13, 0.14, 0.22), 0.5)
	match v % 5:
		0: # hologram billboard
			_cyl(h, 0.09, 0.11, 3.4, Vector3(0, 1.7, 0), dark)
			_box(h, Vector3(2.3, 1.45, 0.08), Vector3(0, 3.9, 0), _mat("holo%d" % (v % 3), [Color(0.15, 0.9, 1.0), Color(1.0, 0.25, 0.85), Color(0.5, 1.0, 0.35)][v % 3], 0.25, 1.9))
			_sph(h, 0.42, Vector3(-0.55, 3.9, -0.1), _mat("white", Color(1, 1, 1), 0.3, 1.2), Vector3(1, 1, 0.3))
			_box(h, Vector3(0.95, 0.16, 0.06), Vector3(0.5, 4.15, -0.1), _mat("white", Color(1, 1, 1), 0.3, 1.2))
			_box(h, Vector3(0.75, 0.16, 0.06), Vector3(0.42, 3.82, -0.1), _mat("white", Color(1, 1, 1), 0.3, 1.2))
		1: # vending machine
			_box(h, Vector3(1.15, 2.3, 0.85), Vector3(0, 1.15, 0), _mat("vend", Color(0.85, 0.16, 0.28), 0.35))
			_box(h, Vector3(0.78, 1.55, 0.06), Vector3(-0.1, 1.45, -0.45), _mat("vendGlass", Color(0.55, 0.9, 1.0), 0.15, 1.1))
			for i in 6:
				_cyl(h, 0.09, 0.09, 0.3, Vector3(-0.36 + float(i % 3) * 0.27, 1.95 - float(i / 3) * 0.62, -0.5), _mat("can%d" % (i % 3), [Color(1, 0.8, 0.15), Color(0.2, 0.9, 0.5), Color(0.3, 0.55, 1)][i % 3], 0.35))
			_box(h, Vector3(0.7, 0.4, 0.06), Vector3(-0.1, 0.42, -0.45), dark)
		2: # street lamp pair
			for sx in [-1.0, 1.0]:
				_cyl(h, 0.06, 0.08, 3.6, Vector3(sx, 1.8, 0), dark)
				_cyl(h, 0.05, 0.05, 0.95, Vector3(sx * 0.72, 3.62, 0), dark, Vector3(0, 0, 90))
				_sph(h, 0.2, Vector3(sx * 0.32, 3.55, 0), _mat("lampGlow", Color(1.0, 0.85, 0.55), 0.3, 2.4), Vector3(1.5, 0.6, 1))
		3: # steam vent + cones
			_cyl(h, 0.85, 0.95, 0.22, Vector3(0, 0.11, 0), dark)
			for i in 5:
				_sph(h, _rng.randf_range(0.3, 0.55), Vector3(_rng.randf_range(-0.4, 0.4), 0.7 + float(i) * 0.55, _rng.randf_range(-0.4, 0.4)), _mat("steam", Color(0.85, 0.9, 1.0, 0.55), 0.9))
			for sx in [-1.25, 1.25]:
				_cone(h, 0.3, 0.75, Vector3(sx, 0.38, 0.5), _mat("coneOrange", Color(1.0, 0.45, 0.1), 0.6))
				_cyl(h, 0.21, 0.25, 0.16, Vector3(sx, 0.42, 0.5), _mat("white", Color(1, 1, 1), 0.5))
		4: # neon sign shapes on planter
			_box(h, Vector3(1.7, 0.55, 0.8), Vector3(0, 0.28, 0), dark)
			_sph(h, 0.55, Vector3(0, 0.8, 0), _mat("leaf", Color(0.16, 0.55, 0.22)), Vector3(1.5, 0.7, 0.8))
			_torus(h, 0.5, 0.62, Vector3(0, 2.0, 0), _mat("holo1", Color(1.0, 0.25, 0.85), 0.25, 2.2))
			_cyl(h, 0.05, 0.05, 1.1, Vector3(0, 1.15, 0), dark)


static func _kitchen(h: Node3D, v: int) -> void:
	match v % 5:
		0: # giant spoon + fork in a mug
			_cyl(h, 0.72, 0.6, 1.25, Vector3(0, 0.63, 0), _mat("mug", Color(0.2, 0.6, 0.9), 0.35))
			_torus(h, 0.34, 0.46, Vector3(0.78, 0.68, 0), _mat("mug", Color(0.2, 0.6, 0.9), 0.35), Vector3(0, 90, 0))
			_cyl(h, 0.06, 0.06, 2.2, Vector3(-0.25, 2.0, 0), _mat("steel", Color(0.85, 0.88, 0.92), 0.2), Vector3(0, 0, 14))
			_sph(h, 0.34, Vector3(-0.52, 3.15, 0), _mat("steel", Color(0.85, 0.88, 0.92), 0.2), Vector3(0.85, 1.25, 0.35))
			_cyl(h, 0.06, 0.06, 2.1, Vector3(0.3, 1.95, 0.1), _mat("steel", Color(0.85, 0.88, 0.92), 0.2), Vector3(0, 0, -12))
			for i in 3:
				_box(h, Vector3(0.09, 0.55, 0.05), Vector3(0.42 + float(i) * 0.14, 3.15, 0.1), _mat("steel", Color(0.85, 0.88, 0.92), 0.2), Vector3(0, 0, -12))
		1: # spice jars
			var cols := [Color(0.9, 0.25, 0.15), Color(0.95, 0.65, 0.1), Color(0.35, 0.7, 0.3)]
			for i in 3:
				var p := Vector3(-0.85 + float(i) * 0.85, 0, _rng.randf_range(-0.2, 0.2))
				_cyl(h, 0.36, 0.36, 1.05, p + Vector3(0, 0.53, 0), _mat("spice%d" % i, cols[i], 0.5))
				_cyl(h, 0.39, 0.39, 0.2, p + Vector3(0, 1.16, 0), _mat("lid", Color(0.25, 0.25, 0.3), 0.4))
				_box(h, Vector3(0.45, 0.4, 0.04), p + Vector3(0, 0.55, -0.37), _mat("pages", Color(0.97, 0.95, 0.88), 0.8))
		2: # tomato + cheese wedge
			_sph(h, 0.72, Vector3(-0.55, 0.68, 0), _mat("tomato", Color(0.92, 0.16, 0.12), 0.3), Vector3(1, 0.92, 1))
			_cone(h, 0.3, 0.35, Vector3(-0.55, 1.42, 0), _mat("leaf", Color(0.16, 0.55, 0.22)), Vector3(180, 0, 0))
			var prism_mesh := _meshes.get("cheese_prism") as PrismMesh
			if prism_mesh == null:
				prism_mesh = PrismMesh.new()
				prism_mesh.size = Vector3(1.25, 0.85, 1.15)
				_meshes["cheese_prism"] = prism_mesh
			_add(h, prism_mesh, Vector3(0.85, 0.43, 0.25), _mat("cheese", Color(1.0, 0.78, 0.18), 0.5), Vector3(0, -24, 0))
			for p in [Vector3(0.6, 0.55, -0.28), Vector3(1.05, 0.35, -0.2), Vector3(0.85, 0.72, 0.05)]:
				_sph(h, 0.14, p, _mat("cheeseHole", Color(0.9, 0.62, 0.1), 0.6), Vector3(1, 1, 0.4))
		3: # egg carton eggs
			_box(h, Vector3(1.9, 0.35, 1.25), Vector3(0, 0.18, 0), _mat("carton", Color(0.78, 0.68, 0.55), 0.9))
			for ix in 3:
				for iz in 2:
					_sph(h, 0.3, Vector3(-0.6 + float(ix) * 0.6, 0.58, -0.3 + float(iz) * 0.6), _mat("egg", Color(0.98, 0.94, 0.86), 0.45), Vector3(0.9, 1.15, 0.9))
		4: # herb pot
			_cyl(h, 0.55, 0.42, 0.85, Vector3(0, 0.43, 0), _mat("terracotta", Color(0.8, 0.42, 0.25), 0.8))
			_cyl(h, 0.58, 0.58, 0.16, Vector3(0, 0.9, 0), _mat("terracotta", Color(0.8, 0.42, 0.25), 0.8))
			for i in 9:
				var a := TAU * float(i) / 9.0
				_cone(h, 0.16, _rng.randf_range(0.8, 1.4), Vector3(cos(a) * 0.3, 1.45, sin(a) * 0.3), _mat("herb", Color(0.22, 0.68, 0.3), 0.7), Vector3(sin(a) * 22.0, 0, cos(a) * 22.0))
