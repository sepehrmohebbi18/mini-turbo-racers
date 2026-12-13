class_name TrackAmbientLife
extends Node3D

const PBR := preload("res://scripts/pbr_material_factory.gd")
## Lightweight animated world-life details per track (zero shader stalls, zero shadow overhead).
## Adds track-specific alive motion: Neon City steam vents/beacons/traffic lights,
## Forest fireflies, Mountain drifting clouds & flags, Volcano pulsing crystals,
## Beach swaying palms & waves, Frostbite shimmering aurora, and Bedroom sunlit motes.

var _theme_id: String = ""
var _follow_target: Node3D = null
var _t: float = 0.0

var _follow_particles: CPUParticles3D = null
var _beacons: Array[Dictionary] = []        # {mat, phase, speed, base_col}
var _traffic_lights: Array[Dictionary] = [] # {r_mat, y_mat, g_mat, phase}
var _sway_nodes: Array[Dictionary] = []     # {node, base_rot, amp, freq, phase, axis}
var _drift_clouds: Array[Dictionary] = []   # {node, speed, radius, angle, y}
var _wave_nodes: Array[Dictionary] = []     # {node, base_pos, dir, amp, freq, phase}
var _aurora_nodes: Array[Dictionary] = []   # {node, mat, base_y, phase}


func setup(theme_id: String, road_pts: Array[Vector3], follow_target: Node3D) -> void:
	_theme_id = theme_id
	_follow_target = follow_target
	match theme_id:
		"neon":
			_build_neon_life(road_pts)
		"forest":
			_build_forest_life(road_pts)
		"mountain":
			_build_mountain_life(road_pts)
		"volcano":
			_build_volcano_life(road_pts)
		"beach":
			_build_beach_life(road_pts)
		"freezer":
			_build_freezer_life(road_pts)
		"kitchen":
			_build_kitchen_life(road_pts)
		_:
			_build_bedroom_life(road_pts)


func _process(delta: float) -> void:
	_t += delta

	# Keep ambient follow-particles (fireflies / sunlit motes) centered around the player
	if _follow_particles != null and _follow_target != null and is_instance_valid(_follow_target):
		var p := _follow_target.global_position
		_follow_particles.global_position = Vector3(p.x, p.y + 2.2, p.z)

	# Blinking rooftop beacons & pulsing crystals
	for b in _beacons:
		var mat := b["mat"] as StandardMaterial3D
		if mat == null:
			continue
		var s := 0.5 + 0.5 * sin(_t * float(b["speed"]) + float(b["phase"]))
		var pulse := s * s
		mat.emission_energy_multiplier = lerpf(float(b["min_e"]), float(b["max_e"]), pulse)

	# Neon City traffic light cycles (Green -> Amber -> Red)
	for tl in _traffic_lights:
		var cyc := fmod(_t * 0.45 + float(tl["phase"]), 3.0)
		(tl["g_mat"] as StandardMaterial3D).emission_energy_multiplier = 2.4 if cyc < 1.3 else 0.12
		(tl["y_mat"] as StandardMaterial3D).emission_energy_multiplier = 2.4 if (cyc >= 1.3 and cyc < 1.8) else 0.12
		(tl["r_mat"] as StandardMaterial3D).emission_energy_multiplier = 2.4 if cyc >= 1.8 else 0.12

	# Swaying palm trees & fluttering alpine flags
	for sw in _sway_nodes:
		var nd := sw["node"] as Node3D
		if nd == null or not is_instance_valid(nd):
			continue
		var ang := sin(_t * float(sw["freq"]) + float(sw["phase"])) * float(sw["amp"])
		var base_r: Vector3 = sw["base_rot"]
		var axis: int = int(sw["axis"])
		if axis == 0:
			nd.rotation = base_r + Vector3(ang, 0.0, ang * 0.45)
		else:
			nd.rotation = base_r + Vector3(0.0, ang, 0.0)

	# Drifting alpine clouds
	for cl in _drift_clouds:
		var nd := cl["node"] as Node3D
		if nd == null or not is_instance_valid(nd):
			continue
		var a: float = float(cl["angle"]) + _t * float(cl["speed"])
		var r: float = float(cl["radius"])
		nd.position = Vector3(40.0 + cos(a) * r, float(cl["y"]) + sin(_t * 0.4 + a) * 1.2, sin(a) * r)

	# Surging beach ocean waves
	for wv in _wave_nodes:
		var nd := wv["node"] as Node3D
		if nd == null or not is_instance_valid(nd):
			continue
		var offset: float = sin(_t * float(wv["freq"]) + float(wv["phase"])) * float(wv["amp"])
		var bp: Vector3 = wv["base_pos"]
		var dir: Vector3 = wv["dir"]
		nd.position = bp + dir * offset

	# Undulating Frostbite aurora ribbons
	for au in _aurora_nodes:
		var nd := au["node"] as Node3D
		var mat := au["mat"] as StandardMaterial3D
		if nd == null or not is_instance_valid(nd):
			continue
		var ph: float = float(au["phase"])
		nd.position.y = float(au["base_y"]) + sin(_t * 0.65 + ph) * 2.2
		nd.rotation.z = sin(_t * 0.35 + ph) * 0.05
		if mat != null:
			mat.emission_energy_multiplier = 1.15 + 0.55 * sin(_t * 1.25 + ph)


# ------------------------------------------------------------------------------
# 1. NEON CITY NIGHTS: Steam Vents, Traffic Signals, Rooftop Blinking Beacons
# ------------------------------------------------------------------------------
func _build_neon_life(road_pts: Array[Vector3]) -> void:
	var n := road_pts.size()
	if n < 12:
		return

	# A. 3 Roadside Rising Steam Vents (lightweight round CPUParticles3D)
	var steam_mat := StandardMaterial3D.new()
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	steam_mat.vertex_color_use_as_albedo = true
	steam_mat.albedo_color = Color(0.76, 0.88, 1.0, 0.34)
	var steam_mesh := SphereMesh.new()
	steam_mesh.radius = 0.42
	steam_mesh.height = 0.84
	steam_mesh.radial_segments = 8
	steam_mesh.rings = 4
	steam_mesh.material = steam_mat

	var steam_grad := Gradient.new()
	steam_grad.set_color(0, Color(0.75, 0.90, 1.0, 0.0))
	steam_grad.add_point(0.25, Color(0.75, 0.90, 1.0, 0.30))
	steam_grad.set_color(1, Color(0.65, 0.82, 1.0, 0.0))

	for k in range(3):
		var idx := (k * n) / 3 + 4
		if idx >= n:
			continue
		var p0 := road_pts[idx]
		var p1 := road_pts[(idx + 1) % n]
		var fwd := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var side := 1.0 if (k % 2 == 0) else -1.0
		var vpos := Vector3(p0.x, 3.75, p0.z) + right * (side * 10.2)
		if _min_road_dist_xz(vpos, road_pts) < 9.5:
			continue

		var cp := CPUParticles3D.new()
		cp.position = vpos
		cp.amount = 14
		cp.lifetime = 2.6
		cp.preprocess = 1.5
		cp.direction = Vector3(0.0, 1.0, 0.0)
		cp.spread = 16.0
		cp.initial_velocity_min = 1.6
		cp.initial_velocity_max = 2.8
		cp.gravity = Vector3(0.0, 0.25, 0.0)
		cp.scale_amount_min = 0.55
		cp.scale_amount_max = 1.65
		cp.color_ramp = steam_grad
		cp.mesh = steam_mesh
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cp)

	# B. 4 Animated Roadside Traffic Signals cycling Green / Amber / Red (set well back from camera sweep)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.24, 0.28, 0.38)
	pole_mat.roughness = 0.42
	pole_mat.metallic = 0.65
	var box_m := BoxMesh.new()
	var sph_m := SphereMesh.new()
	sph_m.radius = 0.20
	sph_m.height = 0.40
	sph_m.radial_segments = 8
	sph_m.rings = 4

	for k in range(4):
		var idx := (k * n) / 4 + 2
		if idx >= n:
			continue
		var p0 := road_pts[idx]
		var p1 := road_pts[(idx + 1) % n]
		var fwd := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var side := -1.0 if (k % 2 == 0) else 1.0
		var base_pos := p0 + right * (side * 9.8)
		if _min_road_dist_xz(base_pos, road_pts) < 9.2 or p0.y > 7.5:
			continue
		var t_root := Node3D.new()
		t_root.position = Vector3(base_pos.x, 3.6, base_pos.z)
		t_root.basis = Basis(right, Vector3.UP, -fwd).orthonormalized()
		add_child(t_root)

		var mast := MeshInstance3D.new()
		mast.mesh = box_m
		mast.scale = Vector3(0.22, 7.2, 0.22)
		mast.position = Vector3(0.0, 3.6, 0.0)
		mast.material_override = pole_mat
		mast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mast.visibility_range_end = 165.0
		t_root.add_child(mast)

		var housing := MeshInstance3D.new()
		housing.mesh = box_m
		housing.scale = Vector3(0.68, 1.85, 0.58)
		housing.position = Vector3(-side * 0.55, 6.2, 0.0)
		housing.material_override = pole_mat
		housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		housing.visibility_range_end = 165.0
		t_root.add_child(housing)

		var r_mat := _make_emissive_mat(Color(1.0, 0.16, 0.18), 2.0)
		var y_mat := _make_emissive_mat(Color(1.0, 0.78, 0.12), 0.12)
		var g_mat := _make_emissive_mat(Color(0.16, 0.96, 0.44), 0.12)
		var mats := [r_mat, y_mat, g_mat]
		var ys := [6.72, 6.20, 5.68]
		for li in range(3):
			var bulb := MeshInstance3D.new()
			bulb.mesh = sph_m
			bulb.position = Vector3(-side * 0.55, ys[li], 0.32)
			bulb.material_override = mats[li]
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bulb.visibility_range_end = 165.0
			t_root.add_child(bulb)
		_traffic_lights.append({"r_mat": r_mat, "y_mat": y_mat, "g_mat": g_mat, "phase": float(k) * 0.9})

	# C. 8 Blinking Rooftop Aviation Beacons & Animated Neon Accent Orbs
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.55
	beacon_mesh.height = 1.10
	beacon_mesh.radial_segments = 8
	beacon_mesh.rings = 5
	for k in range(8):
		var idx := (k * n) / 8 + 1
		if idx >= n:
			continue
		var p0 := road_pts[idx]
		var p1 := road_pts[(idx + 1) % n]
		var fwd := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var side := 1.0 if (k % 2 == 0) else -1.0
		var b_col := Color(1.0, 0.14, 0.24) if (k % 2 == 0) else Color(0.16, 0.96, 1.0)
		var b_mat := _make_emissive_mat(b_col, 2.2)
		var b_mi := MeshInstance3D.new()
		b_mi.mesh = beacon_mesh
		b_mi.position = p0 + right * (side * 24.0) + Vector3(0.0, 32.0 + float(k % 3) * 7.5, 0.0)
		b_mi.material_override = b_mat
		b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b_mi)
		_beacons.append({"mat": b_mat, "phase": float(k) * 0.85, "speed": 3.4, "min_e": 0.15, "max_e": 2.8})


# ------------------------------------------------------------------------------
# 2. EMERALD FOREST: Drifting Golden Fireflies & Fluttering Trail Pennants
# ------------------------------------------------------------------------------
func _build_forest_life(road_pts: Array[Vector3]) -> void:
	_follow_particles = _make_round_ambient_particles(
		36, 3.8, Vector3(16.0, 3.2, 22.0),
		Color(0.84, 1.0, 0.34, 0.92), Color(0.32, 0.96, 0.45, 0.0),
		0.11, Vector3(0.0, 0.12, 0.0), 0.35, 1.15
	)
	add_child(_follow_particles)
	_spawn_waving_pennants(road_pts, 5, 7.2, [Color(0.98, 0.78, 0.16), Color(0.24, 0.88, 0.46), Color(0.95, 0.36, 0.22)])


# ------------------------------------------------------------------------------
# 3. ALPINE MOUNTAIN PASS: Drifting Clouds & Fluttering Racing Pennants
# ------------------------------------------------------------------------------
func _build_mountain_life(road_pts: Array[Vector3]) -> void:
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.96, 0.98, 1.0)
	cloud_mat.roughness = 0.92
	var puff_m := SphereMesh.new()
	puff_m.radius = 1.0
	puff_m.height = 1.3
	puff_m.radial_segments = 8
	puff_m.rings = 5

	for k in range(8):
		var c_root := Node3D.new()
		for off in [Vector3(0, 0, 0), Vector3(3.8, -0.5, 0.6), Vector3(-3.6, -0.4, -0.5)]:
			var mi := MeshInstance3D.new()
			mi.mesh = puff_m
			mi.position = off
			mi.scale = Vector3(4.5, 2.2, 3.2) if off == Vector3.ZERO else Vector3(3.2, 1.6, 2.5)
			mi.material_override = cloud_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c_root.add_child(mi)
		add_child(c_root)
		_drift_clouds.append({
			"node": c_root,
			"angle": (float(k) / 8.0) * TAU,
			"radius": 115.0 + float(k % 3) * 28.0,
			"y": 46.0 + float(k % 4) * 8.0,
			"speed": 0.018 + float(k % 3) * 0.006,
		})

	# 6 Fluttering Alpine Pennant Flags along the pass
	var n := road_pts.size()
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.84, 0.87, 0.92)
	pole_mat.roughness = 0.35
	pole_mat.metallic = 0.5
	var flag_cols := [Color(0.96, 0.22, 0.24), Color(1.0, 0.82, 0.16), Color(0.18, 0.72, 0.98)]
	var box_m := BoxMesh.new()
	for k in range(6):
		var idx := (k * n) / 6 + 3
		if idx >= n:
			continue
		var p0 := road_pts[idx]
		var p1 := road_pts[(idx + 1) % n]
		var fwd := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var side := 1.0 if (k % 2 == 0) else -1.0
		# Mount pennant poles flush on the outer edge of the guardrail so they stay grounded even on elevated bridges
		var base := p0 + right * (side * 6.55)

		var pole := MeshInstance3D.new()
		pole.mesh = box_m
		pole.scale = Vector3(0.16, 5.2, 0.16)
		pole.position = base + Vector3(0.0, 2.6, 0.0)
		pole.material_override = pole_mat
		pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pole.visibility_range_end = 165.0
		add_child(pole)

		var flag_piv := Node3D.new()
		flag_piv.position = base + Vector3(0.0, 4.7, 0.0)
		flag_piv.basis = Basis(right, Vector3.UP, -fwd).orthonormalized()
		add_child(flag_piv)

		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = flag_cols[k % flag_cols.size()]
		fmat.roughness = 0.60
		var flag := MeshInstance3D.new()
		flag.mesh = box_m
		flag.scale = Vector3(2.0, 0.85, 0.06)
		flag.position = Vector3(side * 1.0, 0.0, 0.0)
		flag.material_override = fmat
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flag.visibility_range_end = 165.0
		flag_piv.add_child(flag)
		_sway_nodes.append({
			"node": flag_piv,
			"base_rot": flag_piv.rotation,
			"amp": 0.32,
			"freq": 3.8 + float(k % 3) * 0.6,
			"phase": float(k) * 1.1,
			"axis": 1,
		})


# ------------------------------------------------------------------------------
# 4. MOLTEN LAVA CAVERN: Pulsing Glowing Magma Crystals
# ------------------------------------------------------------------------------
static var _volc_cry_mesh: CylinderMesh = null
static var _volc_ped_mesh: CylinderMesh = null
static var _volc_ped_mat: StandardMaterial3D = null
static var _volc_cry_mats: Array[StandardMaterial3D] = []


func _build_volcano_life(road_pts: Array[Vector3]) -> void:
	var n := road_pts.size()
	if n < 12:
		return
	if _volc_cry_mesh == null:
		_volc_cry_mesh = CylinderMesh.new()
		_volc_cry_mesh.top_radius = 0.04
		_volc_cry_mesh.bottom_radius = 0.65
		_volc_cry_mesh.height = 3.2
		_volc_cry_mesh.radial_segments = 5
		_volc_cry_mesh.rings = 1
	if _volc_ped_mesh == null:
		_volc_ped_mesh = CylinderMesh.new()
		_volc_ped_mesh.top_radius = 1.45
		_volc_ped_mesh.bottom_radius = 2.15
		_volc_ped_mesh.height = 1.0
		_volc_ped_mesh.radial_segments = 6
	if _volc_ped_mat == null:
		_volc_ped_mat = StandardMaterial3D.new()
		if ResourceLoader.exists("res://assets/textures/cavern_basalt_wall.png"):
			var btex := ResourceLoader.load("res://assets/textures/cavern_basalt_wall.png") as Texture2D
			_volc_ped_mat.albedo_texture = btex
			_volc_ped_mat.uv1_scale = Vector3(2.0, 3.0, 1.0)
			PBR.apply_pbr_detail(_volc_ped_mat, btex, "volc_amb_ped", 2.2, 0.80, 0.55)
		_volc_ped_mat.albedo_color = Color(0.62, 0.44, 0.38)
		_volc_ped_mat.roughness = 0.84
		_volc_ped_mat.emission_enabled = true
		_volc_ped_mat.emission = Color(0.40, 0.12, 0.035)
		_volc_ped_mat.emission_energy_multiplier = 0.52
	if _volc_cry_mats.is_empty():
		_volc_cry_mats.append(_make_emissive_mat(Color(1.0, 0.42, 0.08), 1.65))
		_volc_cry_mats.append(_make_emissive_mat(Color(0.98, 0.24, 0.14), 1.65))

	# Pulse only the 2 shared materials instead of 8 separate material instances
	_beacons.append({"mat": _volc_cry_mats[0], "phase": 0.0, "speed": 2.2, "min_e": 1.15, "max_e": 2.25})
	_beacons.append({"mat": _volc_cry_mats[1], "phase": 1.6, "speed": 2.2, "min_e": 1.15, "max_e": 2.25})

	for k in range(8):
		var idx := (k * n) / 8 + 2
		if idx >= n:
			continue
		var p0 := road_pts[idx]
		var p1 := road_pts[(idx + 1) % n]
		var fwd := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var side := 1.0 if (k % 2 == 0) else -1.0
		var cpos := p0 + right * (side * 10.6)
		if _min_road_dist_xz(cpos, road_pts) < 9.8:
			continue
		var c_mat := _volc_cry_mats[k % 2]

		var cluster := Node3D.new()
		cluster.position = cpos
		add_child(cluster)
		# Grounded textured basalt rock spire extending deep into the lava floor (zero floating!)
		var ped_h := maxf(18.0, cpos.y + 10.0)
		var ped := MeshInstance3D.new()
		ped.mesh = _volc_ped_mesh
		ped.scale = Vector3(1.15, ped_h, 1.15)
		ped.position = Vector3(0.0, -ped_h * 0.5 + 0.25, 0.0)
		ped.material_override = _volc_ped_mat
		ped.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cluster.add_child(ped)
		for ci in range(2):
			var mi := MeshInstance3D.new()
			mi.mesh = _volc_cry_mesh
			mi.position = Vector3(float(ci * 2 - 1) * 0.45, 1.05, float(ci) * 0.35)
			mi.rotation = Vector3(0.16 * float(ci * 2 - 1), float(ci) * 1.1, -0.20 * side)
			mi.scale = Vector3(0.76, 0.78 + float(ci) * 0.24, 0.76)
			mi.material_override = c_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cluster.add_child(mi)


# ------------------------------------------------------------------------------
# 5. SANDY BEACH: Swaying Roadside Palms & Surging Ocean Foam Waves
# ------------------------------------------------------------------------------
func _build_beach_life(road_pts: Array[Vector3]) -> void:
	var n := road_pts.size()
	if n < 12:
		return
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.56, 0.38, 0.22)
	trunk_mat.roughness = 0.86
	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.18, 0.66, 0.24)
	frond_mat.roughness = 0.72
	var cyl_m := CylinderMesh.new()
	cyl_m.top_radius = 0.18
	cyl_m.bottom_radius = 0.36
	cyl_m.height = 6.5
	cyl_m.radial_segments = 6
	var box_m := BoxMesh.new()
	var center := Vector3(40.0, 0.0, 0.0)

	for k in range(8):
		var idx := (k * n) / 8 + 3
		if idx >= n:
			continue
		var p0 := road_pts[idx]
		var p1 := road_pts[(idx + 1) % n]
		var fwd := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var side := 1.0 if (k % 2 == 0) else -1.0
		# Place swaying palms well back from road edges (17.5m) & grounded firmly into the sand island (y=3.15)
		var palm_xz := Vector3(p0.x, 3.15, p0.z) + right * (side * 17.5)
		if _min_road_dist_xz(palm_xz, road_pts) < 16.0 or Vector2(palm_xz.x - center.x, palm_xz.z - center.z).length() > 168.0:
			continue

		var palm := Node3D.new()
		palm.position = palm_xz
		palm.basis = Basis(right, Vector3.UP, -fwd).orthonormalized()
		add_child(palm)

		var trunk := MeshInstance3D.new()
		trunk.mesh = cyl_m
		trunk.position = Vector3(0.0, 3.2, 0.0)
		# Lean gently AWAY from the road so trunks & fronds stay 100% clear of fence and road
		trunk.rotation.z = -side * 0.10
		trunk.material_override = trunk_mat
		trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		palm.add_child(trunk)

		var crown := Node3D.new()
		crown.position = Vector3(side * 0.45, 6.2, 0.0)
		palm.add_child(crown)
		for f in range(5):
			var fang := (float(f) / 5.0) * TAU
			var frond := MeshInstance3D.new()
			frond.mesh = box_m
			frond.scale = Vector3(3.0, 0.12, 0.74)
			frond.position = Vector3(cos(fang) * 1.3, -0.15, sin(fang) * 1.3)
			frond.rotation = Vector3(0.0, -fang, -0.24)
			frond.material_override = frond_mat
			frond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			crown.add_child(frond)

		_sway_nodes.append({
			"node": crown,
			"base_rot": Vector3.ZERO,
			"amp": 0.09,
			"freq": 1.85 + float(k % 3) * 0.25,
			"phase": float(k) * 0.75,
			"axis": 0,
		})

	# Surging white ocean foam wave ribbons along the outer ocean rim
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = Color(0.90, 0.98, 1.0, 0.72)
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.roughness = 0.22
	for w in range(6):
		var ang := (float(w) / 6.0) * TAU
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var bp := Vector3(40.0, 3.78, 0.0) + dir * 138.0
		var wave := MeshInstance3D.new()
		wave.mesh = box_m
		wave.scale = Vector3(42.0, 0.18, 3.2)
		wave.position = bp
		wave.rotation.y = -ang + PI * 0.5
		wave.material_override = foam_mat
		wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wave)
		_wave_nodes.append({"node": wave, "base_pos": bp, "dir": dir, "amp": 4.2, "freq": 1.35, "phase": float(w) * 1.05})


# ------------------------------------------------------------------------------
# 6. FROSTBITE CIRCUIT: Shimmering Northern Aurora Sky Ribbons
# ------------------------------------------------------------------------------
func _build_freezer_life(_road_pts: Array[Vector3]) -> void:
	var cols := [
		Color(0.18, 1.0, 0.68, 0.34),
		Color(0.22, 0.86, 1.0, 0.30),
		Color(0.66, 0.36, 1.0, 0.28),
	]
	var ribbon_m := BoxMesh.new()
	for k in range(3):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.albedo_color = cols[k]
		mat.emission_enabled = true
		mat.emission = Color(cols[k].r, cols[k].g, cols[k].b)
		mat.emission_energy_multiplier = 1.4

		var rib := MeshInstance3D.new()
		rib.mesh = ribbon_m
		rib.scale = Vector3(175.0, 14.0 + float(k) * 3.0, 1.4)
		var by := 68.0 + float(k) * 10.0
		rib.position = Vector3(40.0 + float(k - 1) * 45.0, by, -110.0 + float(k) * 35.0)
		rib.rotation.y = float(k) * 0.42 - 0.35
		rib.material_override = mat
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rib)
		_aurora_nodes.append({"node": rib, "mat": mat, "base_y": by, "phase": float(k) * 1.4})


# ------------------------------------------------------------------------------
# 7. GIANT KIDS' BEDROOM & KITCHEN: Floating Sunlit Motes & Fluttering Bunting
# ------------------------------------------------------------------------------
func _build_bedroom_life(road_pts: Array[Vector3] = []) -> void:
	_follow_particles = _make_round_ambient_particles(
		26, 4.2, Vector3(14.0, 4.0, 18.0),
		Color(1.0, 0.96, 0.78, 0.72), Color(1.0, 0.92, 0.65, 0.0),
		0.09, Vector3(0.0, 0.08, 0.0), 0.25, 0.85
	)
	add_child(_follow_particles)
	_spawn_waving_pennants(road_pts, 5, 6.8, [Color(0.96, 0.26, 0.28), Color(0.22, 0.62, 0.98), Color(1.0, 0.84, 0.16), Color(0.28, 0.86, 0.42)])


func _build_kitchen_life(road_pts: Array[Vector3]) -> void:
	_follow_particles = _make_round_ambient_particles(
		24, 4.4, Vector3(15.0, 4.2, 20.0),
		Color(1.0, 0.97, 0.84, 0.68), Color(1.0, 0.94, 0.72, 0.0),
		0.085, Vector3(0.0, 0.07, 0.0), 0.20, 0.75
	)
	add_child(_follow_particles)
	_spawn_waving_pennants(road_pts, 6, 7.1, [Color(0.92, 0.24, 0.20), Color(0.98, 0.96, 0.90), Color(0.20, 0.56, 0.88), Color(1.0, 0.80, 0.22)])


static var _pennant_box: BoxMesh = null


func _spawn_waving_pennants(road_pts: Array[Vector3], count: int, edge_off: float, cols: Array) -> void:
	var n := road_pts.size()
	if n < 12 or cols.is_empty():
		return
	if _pennant_box == null:
		_pennant_box = BoxMesh.new()
	var pole_mat := _make_emissive_mat(Color(0.84, 0.86, 0.90), 0.0)
	pole_mat.emission_enabled = false
	pole_mat.roughness = 0.45
	for k in range(count):
		var idx := (k * n) / count + 4
		if idx >= n:
			continue
		var p0 := road_pts[idx]
		var p1 := road_pts[(idx + 1) % n]
		var seg := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
		if seg.length_squared() < 0.05:
			continue
		var fwd := seg.normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var side := 1.0 if (k % 2 == 0) else -1.0
		var base := p0 + right * (side * edge_off)

		var pole := MeshInstance3D.new()
		pole.mesh = _pennant_box
		pole.scale = Vector3(0.13, 4.2, 0.13)
		pole.position = base + Vector3(0.0, 2.1, 0.0)
		pole.material_override = pole_mat
		pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pole.visibility_range_end = 155.0
		add_child(pole)

		var piv := Node3D.new()
		piv.position = base + Vector3(0.0, 3.85, 0.0)
		piv.basis = Basis(right, Vector3.UP, -fwd).orthonormalized()
		add_child(piv)

		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = cols[k % cols.size()] as Color
		fmat.roughness = 0.65
		var flag := MeshInstance3D.new()
		flag.mesh = _pennant_box
		flag.scale = Vector3(1.65, 0.72, 0.05)
		flag.position = Vector3(side * 0.82, 0.0, 0.0)
		flag.material_override = fmat
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flag.visibility_range_end = 155.0
		piv.add_child(flag)
		_sway_nodes.append({
			"node": piv,
			"base_rot": piv.rotation,
			"amp": 0.28,
			"freq": 3.4 + float(k % 3) * 0.55,
			"phase": float(k) * 1.15,
			"axis": 1,
		})


func _make_emissive_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.16
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


func _make_round_ambient_particles(amt: int, life: float, extents: Vector3, c_mid: Color, c_end: Color, rad: float, grav: Vector3, v_min: float, v_max: float) -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.amount = amt
	cp.lifetime = life
	cp.preprocess = 2.0
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = extents
	cp.direction = Vector3(0.0, 1.0, 0.0)
	cp.spread = 180.0
	cp.initial_velocity_min = v_min
	cp.initial_velocity_max = v_max
	cp.gravity = grav
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var grad := Gradient.new()
	grad.set_color(0, Color(c_mid.r, c_mid.g, c_mid.b, 0.0))
	grad.add_point(0.25, c_mid)
	grad.add_point(0.75, c_mid)
	grad.set_color(1, c_end)
	cp.color_ramp = grad

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE

	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 8
	sm.rings = 5
	sm.material = mat
	cp.mesh = sm
	return cp


func _min_road_dist_xz(pos: Vector3, road_pts: Array[Vector3]) -> float:
	var best_sq := 9999999.0
	for p in road_pts:
		var dx := pos.x - p.x
		var dz := pos.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 < best_sq:
			best_sq = d2
	return sqrt(best_sq)

