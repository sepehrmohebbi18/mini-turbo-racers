class_name CarModels
extends RefCounted

## Procedural builder for the 30 approved, individually-designed cars.
## Front of the car faces -Z, ground plane is y=0, wheels sit at
## x=+-0.82, z=+-0.78 (matching scenes/vehicle/toy_car.tscn).
## Every car gets its own silhouette built from primitives, matching the
## approved concept sheets in car-concepts/.

var _root: Node3D
var _m: Dictionary = {}
var _n: int = 0


static func make_materials(car_data: Dictionary, paint_override: String = "default") -> Dictionary:
	var body_hex := str(car_data.get("body", "#F0242E"))
	if paint_override != "default" and paint_override != "":
		for p in GameState.cosmetics_catalog.get("paints", []):
			if str(p["id"]) == paint_override and str(p.get("color", "")) != "":
				body_hex = str(p["color"])
				break
	var body_col := Color.from_string(body_hex, Color(0.94, 0.14, 0.18))
	var accent_col := Color.from_string(str(car_data.get("accent", "#FFC714")), Color(1.0, 0.78, 0.08))
	var wheel_col := Color.from_string(str(car_data.get("wheel", "#FFE040")), Color(1.0, 0.85, 0.2))

	var m: Dictionary = {}
	m["body"] = _paint(body_col, 0.32)
	m["accent"] = _paint(accent_col, 0.24)
	m["wheel"] = _paint(wheel_col, 0.5)
	m["glass"] = _glass()
	m["trim"] = _mat(Color(0.09, 0.10, 0.13), 0.42, 0.18)
	m["black"] = _mat(Color(0.05, 0.05, 0.07), 0.55, 0.05)
	m["tire"] = _mat(Color(0.075, 0.08, 0.09), 0.8, 0.0)
	m["chrome"] = _mat(Color(0.90, 0.93, 0.98), 0.08, 0.94)
	m["white"] = _paint(Color(0.96, 0.96, 0.98), 0.15)
	m["cream"] = _paint(Color(0.98, 0.94, 0.85), 0.1)
	m["wood"] = _mat(Color(0.55, 0.36, 0.18), 0.8, 0.0)
	m["brown"] = _mat(Color(0.36, 0.24, 0.14), 0.85, 0.0)
	m["head"] = _glow(Color(1.0, 0.95, 0.82), 2.1)
	m["tail"] = _glow(Color(1.0, 0.08, 0.06), 1.85)
	m["glow_accent"] = _glow(accent_col, 2.4)
	m["glow_wheel"] = _glow(wheel_col, 2.4)
	m["glow_green"] = _glow(Color(0.1, 1.0, 0.45), 2.6)
	m["glow_cyan"] = _glow(Color(0.2, 0.95, 1.0), 2.6)
	m["gold"] = _mat(Color(1.0, 0.8, 0.14), 0.16, 0.78)
	m["glass_light"] = _mat(Color(0.55, 0.78, 0.92), 0.05, 0.35)
	m["body_dark"] = _paint(body_col.darkened(0.28), 0.3)
	m["body_light"] = _paint(body_col.lightened(0.22), 0.3)
	m["accent_dark"] = _paint(accent_col.darkened(0.25), 0.24)
	m["steel"] = _mat(Color(0.55, 0.60, 0.66), 0.35, 0.8)
	m["dark_steel"] = _mat(Color(0.22, 0.25, 0.30), 0.45, 0.65)
	m["mud"] = _mat(Color(0.32, 0.20, 0.10), 0.95, 0.0)
	m["pink_soft"] = _paint(Color(0.98, 0.55, 0.72), 0.1)
	return m


static func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.roughness = rough
	s.metallic = metal
	return s


static func _paint(c: Color, metal: float) -> StandardMaterial3D:
	var s := _mat(c, 0.11, metal)
	s.clearcoat_enabled = true
	s.clearcoat = 1.0
	s.clearcoat_roughness = 0.035
	s.rim_enabled = true
	s.rim = 0.22
	s.rim_tint = 0.45
	return s


static func _glass() -> StandardMaterial3D:
	var s := _mat(Color(0.05, 0.10, 0.16), 0.02, 0.82)
	s.clearcoat_enabled = true
	s.clearcoat = 1.0
	s.clearcoat_roughness = 0.01
	s.rim_enabled = true
	s.rim = 0.42
	s.rim_tint = 0.7
	return s


static func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var s := _mat(c, 0.1, 0.1)
	s.emission_enabled = true
	s.emission = c
	s.emission_energy_multiplier = energy
	return s


## Returns {root: Node3D, wheel_style: String, wheel_scale: float}
static func build(car_data: Dictionary, mats: Dictionary = {}) -> Dictionary:
	var b := CarModels.new()
	b._m = mats if not mats.is_empty() else make_materials(car_data)
	b._root = Node3D.new()
	b._root.name = "ProceduralBody"
	var id := str(car_data.get("id", "turbo_zip"))
	var wheel_style := "sport"
	var wheel_scale := 1.0
	match id:
		"turbo_zip": b._turbo_zip(); wheel_scale = 1.05
		"comet_mini": b._comet_mini()
		"neon_dart": b._neon_dart(); wheel_style = "thin"
		"pocket_rocket": b._pocket_rocket(); wheel_scale = 0.8
		"flash_buggy": b._flash_buggy(); wheel_style = "paddle"; wheel_scale = 1.15
		"volt_racer": b._volt_racer(); wheel_style = "ring"
		"laser_coupe": b._laser_coupe(); wheel_style = "whitewall"
		"hyper_streak": b._hyper_streak(); wheel_style = "slick"; wheel_scale = 1.1
		"mud_hopper": b._mud_hopper(); wheel_style = "offroad"; wheel_scale = 1.1
		"dune_chomp": b._dune_chomp(); wheel_style = "offroad"; wheel_scale = 1.15
		"tread_tike": b._tread_tike(); wheel_style = "hidden"
		"baja_cub": b._baja_cub(); wheel_style = "offroad"
		"pebble_crawler": b._pebble_crawler(); wheel_style = "offroad"; wheel_scale = 1.35
		"swamp_bug": b._swamp_bug(); wheel_style = "hidden"
		"trail_rover": b._trail_rover(); wheel_style = "offroad"; wheel_scale = 1.1
		"canyon_kid": b._canyon_kid(); wheel_style = "offroad"
		"bumper_tank": b._bumper_tank(); wheel_style = "hidden"
		"chonk_crusher": b._chonk_crusher(); wheel_style = "offroad"; wheel_scale = 1.65
		"brick_rammer": b._brick_rammer(); wheel_style = "offroad"; wheel_scale = 1.1
		"tin_dozer": b._tin_dozer(); wheel_style = "hidden"
		"mega_block": b._mega_block(); wheel_scale = 1.1
		"anvil_kart": b._anvil_kart(); wheel_scale = 0.75
		"basher_bot": b._basher_bot(); wheel_scale = 1.05
		"spring_bean": b._spring_bean(); wheel_scale = 0.85
		"spin_top": b._spin_top(); wheel_style = "hidden"
		"bounce_beetle": b._bounce_beetle(); wheel_scale = 0.8
		"flipster": b._flipster()
		"yoyo_dash": b._yoyo_dash(); wheel_style = "hidden"
		"popup_van": b._popup_van(); wheel_scale = 0.9
		"jester_zip": b._jester_zip()
		_: b._turbo_zip()
	b._refine(id)
	return {"root": b._root, "wheel_style": wheel_style, "wheel_scale": wheel_scale}


## Procedural wheel matching each design; axis along X, radius ~0.4.
static func build_wheel(style: String, mats: Dictionary) -> Node3D:
	var b := CarModels.new()
	b._m = mats
	b._root = Node3D.new()
	b._root.name = "WheelMesh"
	match style:
		"ring":
			b.torus("AccentRing", 0.30, 0.40, Vector3.ZERO, "glow_wheel", Vector3(0, 0, 90))
			b.cyl("TrimHub", 0.10, 0.10, 0.16, Vector3.ZERO, "trim", Vector3(0, 0, 90))
		"whitewall":
			b.cyl("TireMain", 0.40, 0.40, 0.26, Vector3.ZERO, "tire", Vector3(0, 0, 90))
			b.cyl("AccentWall", 0.30, 0.30, 0.28, Vector3.ZERO, "white", Vector3(0, 0, 90))
			b.cyl("ChromeHub", 0.16, 0.16, 0.30, Vector3.ZERO, "chrome", Vector3(0, 0, 90))
		"thin":
			b.torus("TireMain", 0.34, 0.40, Vector3.ZERO, "tire", Vector3(0, 0, 90))
			for i in 6:
				var a := float(i) * 30.0
				b.box("ChromeSpoke", Vector3(0.04, 0.72, 0.04), Vector3.ZERO, "chrome", Vector3(a, 0, 0))
			b.cyl("AccentHub", 0.08, 0.08, 0.14, Vector3.ZERO, "glow_green", Vector3(0, 0, 90))
		"paddle", "offroad":
			b.cyl("TireMain", 0.40, 0.40, 0.34, Vector3.ZERO, "tire", Vector3(0, 0, 90), 18)
			var treads := 10 if style == "paddle" else 12
			for i in treads:
				var a := TAU * float(i) / float(treads)
				var p := Vector3(0, sin(a) * 0.41, cos(a) * 0.41)
				b.box("TireTread", Vector3(0.36, 0.09, 0.16), p, "tire", Vector3(rad_to_deg(-a), 0, 0))
			b.cyl("AccentRim", 0.20, 0.20, 0.36, Vector3.ZERO, "wheel", Vector3(0, 0, 90))
			b.cyl("ChromeHub", 0.08, 0.08, 0.40, Vector3.ZERO, "chrome", Vector3(0, 0, 90))
		"slick":
			b.cyl("TireMain", 0.40, 0.40, 0.38, Vector3.ZERO, "tire", Vector3(0, 0, 90))
			b.cyl("AccentRim", 0.22, 0.22, 0.40, Vector3.ZERO, "accent", Vector3(0, 0, 90))
			b.cyl("TrimHub", 0.09, 0.09, 0.42, Vector3.ZERO, "trim", Vector3(0, 0, 90))
		_:
			b.cyl("TireMain", 0.40, 0.40, 0.30, Vector3.ZERO, "tire", Vector3(0, 0, 90))
			b.cyl("TrimRimWell", 0.27, 0.27, 0.31, Vector3.ZERO, "trim", Vector3(0, 0, 90))
			for i in 5:
				b.box("AccentSpoke", Vector3(0.34, 0.46, 0.10), Vector3.ZERO, "wheel", Vector3(float(i) * 36.0, 0, 0))
			b.torus("AccentRimLip", 0.24, 0.29, Vector3.ZERO, "wheel", Vector3(0, 90, 0))
			b.cyl("ChromeHub", 0.09, 0.09, 0.36, Vector3.ZERO, "chrome", Vector3(0, 0, 90))
	return b._root


# ---------- primitive helpers ----------

func _add(mesh: Mesh, name: String, pos: Vector3, mat_key: String, rot: Vector3, scl: Vector3) -> MeshInstance3D:
	_n += 1
	var mi := MeshInstance3D.new()
	mi.name = "%s%d" % [name, _n]
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	if _m.has(mat_key):
		mi.material_override = _m[mat_key]
	_root.add_child(mi)
	return mi


func box(name: String, size: Vector3, pos: Vector3, mat_key: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add(m, name, pos, mat_key, rot, Vector3.ONE)


func sph(name: String, r: float, pos: Vector3, mat_key: String, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 32
	m.rings = 20
	return _add(m, name, pos, mat_key, rot, scl)


func cyl(name: String, rt: float, rb: float, h: float, pos: Vector3, mat_key: String, rot: Vector3 = Vector3.ZERO, sides: int = 24) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = sides
	return _add(m, name, pos, mat_key, rot, Vector3.ONE)


func cone(name: String, r: float, h: float, pos: Vector3, mat_key: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return cyl(name, 0.001, r, h, pos, mat_key, rot)


func prism(name: String, size: Vector3, pos: Vector3, mat_key: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	m.left_to_right = 0.5
	return _add(m, name, pos, mat_key, rot, Vector3.ONE)


func torus(name: String, inner: float, outer: float, pos: Vector3, mat_key: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 28
	m.ring_segments = 12
	return _add(m, name, pos, mat_key, rot, Vector3.ONE)


func capsule(name: String, r: float, h: float, pos: Vector3, mat_key: String, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 20
	return _add(m, name, pos, mat_key, rot, scl)


func bar(name: String, from: Vector3, to: Vector3, thickness: float, mat_key: String) -> MeshInstance3D:
	# Cylinder stretched between two points (roll cages, arms, rails).
	var mid := (from + to) * 0.5
	var dir := to - from
	var len := dir.length()
	var mi := cyl(name, thickness, thickness, len, mid, mat_key, Vector3.ZERO, 10)
	if len > 0.001:
		var up := Vector3.UP
		var axis := up.cross(dir.normalized())
		if axis.length() > 0.001:
			mi.transform.basis = Basis(axis.normalized(), up.angle_to(dir.normalized()))
		elif dir.y < 0.0:
			mi.rotation_degrees = Vector3(180, 0, 0)
	return mi


func lights(front_z: float, y: float, spread: float, r: float = 0.11) -> void:
	for sx in [-spread, spread]:
		sph("Headlight", r, Vector3(sx, y, front_z), "head", Vector3(1, 1, 0.55))
		sph("Taillight", r * 0.85, Vector3(sx, y, -front_z + 0.06), "tail", Vector3(1, 1, 0.55))


func fenders(y: float, mat_key: String = "body", r: float = 0.5) -> void:
	for sx in [-0.82, 0.82]:
		for sz in [-0.78, 0.78]:
			sph("Fender", r, Vector3(sx, y, sz), mat_key, Vector3(0.55, 0.75, 1.05))


func tracks(mat_key: String = "trim", accent_key: String = "accent") -> void:
	for sx in [-0.78, 0.78]:
		box("TrimTrack", Vector3(0.42, 0.62, 2.15), Vector3(sx, 0.36, 0), mat_key)
		for i in 6:
			var z := -0.9 + float(i) * 0.36
			cyl("AccentRoadWheel", 0.17, 0.17, 0.46, Vector3(sx, 0.32, z), accent_key, Vector3(0, 0, 90))
		for i in 9:
			var z2 := -0.96 + float(i) * 0.24
			box("TrimTread", Vector3(0.46, 0.08, 0.14), Vector3(sx, 0.70, z2), "black")
			box("TrimTread", Vector3(0.46, 0.08, 0.14), Vector3(sx, 0.04, z2), "black")


# ---------- the 30 cars ----------

func _turbo_zip() -> void:
	sph("Chassis", 0.72, Vector3(0, 0.58, 0.05), "body", Vector3(1.12, 0.78, 1.72))
	sph("GlassCanopy", 0.55, Vector3(0, 1.02, 0.28), "glass", Vector3(1.02, 1.25, 1.35))
	box("Stripe", Vector3(0.30, 0.10, 1.15), Vector3(0, 0.92, -0.62), "white", Vector3(-14, 0, 0))
	prism("AccentFin", Vector3(0.08, 0.42, 0.55), Vector3(0, 1.62, 0.72), "accent", Vector3(18, 0, 0))
	fenders(0.62)
	box("AccentGrille", Vector3(0.85, 0.30, 0.16), Vector3(0, 0.42, -1.18), "accent")
	for sx in [-0.55, 0.55]:
		sph("Headlight", 0.17, Vector3(sx, 0.72, -1.08), "black", Vector3(1, 1, 0.6))
		sph("Taillight", 0.12, Vector3(sx, 0.72, 1.22), "tail", Vector3(1, 1, 0.55))


func _comet_mini() -> void:
	prism("Chassis", Vector3(1.25, 0.62, 2.9), Vector3(0, 0.52, -0.15), "body", Vector3(-90, 0, 0))
	cone("ChassisNose", 0.34, 1.1, Vector3(0, 0.42, -1.55), "body", Vector3(-90, 0, 0))
	sph("GlassCanopy", 0.42, Vector3(0, 0.82, 0.42), "glass", Vector3(0.95, 0.72, 1.9))
	prism("AccentTailFin", Vector3(0.09, 1.35, 1.25), Vector3(0, 1.25, 0.95), "body", Vector3(28, 0, 0))
	box("Stripe", Vector3(0.16, 0.06, 2.2), Vector3(0, 0.80, -0.35), "white", Vector3(-7, 0, 0))
	for sx in [-0.62, 0.62]:
		sph("Fender", 0.48, Vector3(sx * 1.25, 0.55, -0.78), "body", Vector3(0.5, 0.8, 1.15))
		box("Headlight", Vector3(0.34, 0.07, 0.08), Vector3(sx, 0.42, -1.72), "glow_cyan")
		box("Taillight", Vector3(0.3, 0.07, 0.08), Vector3(sx, 0.62, 1.28), "tail")


func _neon_dart() -> void:
	# Faceted black dart; catalog body=green becomes the neon edge glow.
	for sx in [-0.34, 0.34]:
		prism("ChassisProng", Vector3(0.5, 0.4, 1.7), Vector3(sx, 0.42, -0.95), "black", Vector3(-90, sx * 18.0, 0))
		box("AccentEdge", Vector3(0.05, 0.05, 1.55), Vector3(sx * 1.45, 0.42, -0.95), "glow_green", Vector3(0, sx * 18.0, 0))
	prism("Chassis", Vector3(1.3, 0.75, 1.9), Vector3(0, 0.62, 0.35), "black", Vector3(0, 0, 0))
	prism("GlassCanopy", Vector3(0.95, 0.65, 1.35), Vector3(0, 1.08, 0.15), "glass")
	box("AccentEdge", Vector3(1.0, 0.05, 0.05), Vector3(0, 0.88, -0.52), "glow_green")
	box("SpoilerWing", Vector3(0.09, 1.25, 0.55), Vector3(0, 1.45, 1.05), "black", Vector3(12, 0, 0))
	box("AccentEdge", Vector3(0.05, 1.25, 0.05), Vector3(0, 1.45, 0.80), "glow_green", Vector3(12, 0, 0))
	for sx in [-0.72, 0.72]:
		prism("ChassisBlade", Vector3(0.08, 0.42, 1.0), Vector3(sx, 0.62, 0.85), "black", Vector3(0, sx * 24.0, 0))
	box("AccentUnderglow", Vector3(1.35, 0.06, 2.5), Vector3(0, 0.10, 0), "glow_green")
	lights(-1.35, 0.5, 0.4, 0.08)


func _pocket_rocket() -> void:
	capsule("Chassis", 0.56, 2.5, Vector3(0, 0.78, -0.05), "body", Vector3(90, 0, 0))
	cone("AccentNose", 0.50, 0.85, Vector3(0, 0.78, -1.45), "accent", Vector3(-90, 0, 0))
	sph("GlassBubble", 0.34, Vector3(0, 1.22, -0.55), "glass", Vector3(1, 0.85, 1.15))
	for i in 3:
		var a := deg_to_rad(90.0 + float(i) * 120.0)
		var p := Vector3(cos(a) * 0.62, 0.78 + sin(a) * 0.62, 1.05)
		box("AccentFin", Vector3(0.08, 0.72, 0.62), p, "accent", Vector3(0, 0, rad_to_deg(a) - 90.0))
	cyl("ChromeNozzle", 0.30, 0.46, 0.55, Vector3(0, 0.78, 1.38), "chrome", Vector3(90, 0, 0))
	cyl("TrimNozzleHole", 0.30, 0.30, 0.06, Vector3(0, 0.78, 1.64), "black", Vector3(90, 0, 0))
	for sx in [-0.57, 0.57]:
		for sz in [-0.35, 0.35]:
			cyl("GlassPorthole", 0.14, 0.14, 0.06, Vector3(sx, 0.92, sz), "glass", Vector3(0, 0, 90))
			torus("ChromeRing", 0.13, 0.17, Vector3(sx * 1.02, 0.92, sz), "chrome", Vector3(0, 90, 0))
	box("Stripe", Vector3(1.16, 0.20, 0.22), Vector3(0, 0.78, 0.55), "white")
	lights(-1.55, 0.78, 0.3, 0.09)


func _flash_buggy() -> void:
	box("Chassis", Vector3(1.25, 0.32, 2.3), Vector3(0, 0.48, 0), "body")
	prism("ChassisNose", Vector3(1.1, 0.4, 0.9), Vector3(0, 0.52, -1.25), "body", Vector3(-90, 0, 0))
	box("TrimSeat", Vector3(0.95, 0.55, 0.9), Vector3(0, 0.72, 0.35), "trim")
	for sx in [-0.58, 0.58]:
		bar("AccentCage", Vector3(sx, 0.6, -0.55), Vector3(sx, 1.35, -0.15), 0.05, "accent")
		bar("AccentCage", Vector3(sx, 1.35, -0.15), Vector3(sx, 1.35, 0.75), 0.05, "accent")
		bar("AccentCage", Vector3(sx, 1.35, 0.75), Vector3(sx, 0.6, 1.05), 0.05, "accent")
	bar("AccentCage", Vector3(-0.58, 1.35, -0.15), Vector3(0.58, 1.35, -0.15), 0.05, "accent")
	bar("AccentCage", Vector3(-0.58, 1.35, 0.75), Vector3(0.58, 1.35, 0.75), 0.05, "accent")
	bar("ChromeAntenna", Vector3(0.55, 0.7, 1.1), Vector3(0.55, 1.9, 1.25), 0.02, "chrome")
	box("AccentFlag", Vector3(0.05, 0.3, 0.45), Vector3(0.55, 1.78, 1.45), "accent")
	cyl("ChromeExhaust", 0.09, 0.11, 0.7, Vector3(-0.4, 0.85, 1.15), "chrome", Vector3(65, 0, 0))
	lights(-1.45, 0.62, 0.42, 0.13)


func _volt_racer() -> void:
	sph("Chassis", 0.72, Vector3(0, 0.55, 0), "body", Vector3(1.18, 0.72, 1.95))
	sph("ChassisTop", 0.55, Vector3(0, 0.88, 0.25), "body", Vector3(1.0, 0.62, 1.7))
	box("AccentLightStrip", Vector3(1.3, 0.07, 0.07), Vector3(0, 0.62, -1.32), "glow_cyan")
	box("AccentLightStrip", Vector3(1.3, 0.07, 0.07), Vector3(0, 0.62, 1.32), "glow_cyan")
	for sx in [-0.84, 0.84]:
		box("AccentLightStrip", Vector3(0.06, 0.06, 1.9), Vector3(sx, 0.55, 0), "glow_cyan")
	prism("AccentFin", Vector3(0.07, 0.5, 0.9), Vector3(0, 1.22, 0.85), "accent", Vector3(20, 0, 0))


func _laser_coupe() -> void:
	box("Chassis", Vector3(1.45, 0.5, 2.75), Vector3(0, 0.55, 0), "body")
	box("ChassisHood", Vector3(1.3, 0.28, 1.15), Vector3(0, 0.82, -0.85), "body", Vector3(4, 0, 0))
	sph("GlassCabin", 0.55, Vector3(0, 0.95, 0.45), "glass", Vector3(1.15, 0.8, 1.5))
	box("Roof", Vector3(1.05, 0.10, 1.05), Vector3(0, 1.34, 0.55), "white")
	for sx in [-0.68, 0.68]:
		prism("AccentTailfin", Vector3(0.12, 0.55, 0.95), Vector3(sx, 0.92, 1.15), "body", Vector3(14, 0, 0))
		box("ChromeTrim", Vector3(0.06, 0.10, 2.5), Vector3(sx * 1.08, 0.48, 0), "chrome")
	box("ChromeBumper", Vector3(1.5, 0.22, 0.18), Vector3(0, 0.38, -1.45), "chrome")
	box("ChromeBumper", Vector3(1.5, 0.22, 0.18), Vector3(0, 0.38, 1.45), "chrome")
	box("Grille", Vector3(0.9, 0.3, 0.1), Vector3(0, 0.62, -1.40), "chrome")
	lights(-1.42, 0.72, 0.55, 0.14)


func _hyper_streak() -> void:
	box("Chassis", Vector3(0.72, 0.34, 2.9), Vector3(0, 0.48, 0.1), "body")
	cone("ChassisNose", 0.26, 1.3, Vector3(0, 0.42, -1.55), "body", Vector3(-90, 0, 0))
	box("AccentFrontWing", Vector3(1.75, 0.07, 0.42), Vector3(0, 0.20, -1.85), "accent")
	for sx in [-0.85, 0.85]:
		box("AccentWingPlate", Vector3(0.06, 0.3, 0.42), Vector3(sx, 0.32, -1.85), "accent")
	sph("GlassCockpit", 0.34, Vector3(0, 0.78, 0.25), "glass", Vector3(0.95, 0.75, 1.7))
	torus("TrimHalo", 0.34, 0.42, Vector3(0, 1.02, 0.05), "trim", Vector3(90, 0, 0))
	box("AccentAirbox", Vector3(0.4, 0.5, 0.8), Vector3(0, 1.05, 0.75), "accent")
	box("SpoilerWing", Vector3(1.35, 0.07, 0.4), Vector3(0, 1.18, 1.45), "accent", Vector3(-12, 0, 0))
	for sx in [-0.62, 0.62]:
		box("SpoilerPlate", Vector3(0.06, 0.5, 0.45), Vector3(sx, 1.0, 1.45), "accent")
		box("ChassisSidepod", Vector3(0.42, 0.36, 1.3), Vector3(sx, 0.45, 0.55), "body")
	box("Stripe", Vector3(0.2, 0.06, 2.4), Vector3(0, 0.68, -0.2), "accent")


func _mud_hopper() -> void:
	sph("Chassis", 0.7, Vector3(0, 0.68, 0), "body", Vector3(1.15, 0.8, 1.75))
	sph("GlassCanopy", 0.5, Vector3(0, 1.08, 0.3), "glass", Vector3(1.05, 0.85, 1.3))
	for sx in [-0.42, 0.42]:
		bar("AccentStalk", Vector3(sx, 0.95, -0.95), Vector3(sx, 1.3, -1.05), 0.045, "accent")
		sph("Headlight", 0.17, Vector3(sx, 1.38, -1.08), "head")
		sph("TrimPupil", 0.07, Vector3(sx, 1.42, -1.22), "black")
		box("AccentMudflap", Vector3(0.4, 0.5, 0.07), Vector3(sx * 1.95, 0.35, 1.25), "accent")
		for sz in [-0.78, 0.78]:
			bar("ChromeSpring", Vector3(sx * 1.2, 0.75, sz), Vector3(sx * 1.95, 0.42, sz), 0.05, "chrome")
	box("AccentMouth", Vector3(0.8, 0.12, 0.1), Vector3(0, 0.5, -1.22), "accent")
	for sx in [-0.5, 0.5]:
		sph("Taillight", 0.11, Vector3(sx, 0.8, 1.2), "tail", Vector3(1, 1, 0.55))


func _dune_chomp() -> void:
	box("Chassis", Vector3(1.5, 0.72, 2.6), Vector3(0, 0.72, 0.1), "body")
	box("ChassisCab", Vector3(1.35, 0.72, 1.15), Vector3(0, 1.32, 0.35), "body")
	box("GlassWindshield", Vector3(1.2, 0.55, 0.08), Vector3(0, 1.38, -0.24), "glass", Vector3(-12, 0, 0))
	for sx in [-0.69, 0.69]:
		box("GlassWindow", Vector3(0.06, 0.45, 0.9), Vector3(sx, 1.4, 0.4), "glass")
	box("TrimMouth", Vector3(1.25, 0.5, 0.18), Vector3(0, 0.62, -1.28), "trim")
	for i in 7:
		var x := -0.54 + float(i) * 0.18
		cone("AccentTooth", 0.075, 0.24, Vector3(x, 0.78, -1.38), "white", Vector3(180, 0, 0))
		cone("AccentTooth", 0.075, 0.24, Vector3(x, 0.46, -1.38), "white")
	cyl("TireSpare", 0.42, 0.42, 0.3, Vector3(0, 1.85, 0.55), "tire")
	cyl("AccentSpareRim", 0.2, 0.2, 0.34, Vector3(0, 1.85, 0.55), "accent")
	bar("TrimSnorkel", Vector3(0.78, 0.8, -0.7), Vector3(0.78, 1.75, -0.7), 0.07, "trim")
	box("TrimSnorkelHead", Vector3(0.2, 0.16, 0.3), Vector3(0.78, 1.8, -0.78), "trim")
	fenders(0.78, "body", 0.54)
	lights(-1.34, 1.0, 0.58, 0.13)


func _tread_tike() -> void:
	tracks()
	box("Chassis", Vector3(1.15, 0.55, 2.0), Vector3(0, 0.85, 0), "body")
	prism("ChassisNose", Vector3(1.1, 0.55, 0.8), Vector3(0, 0.78, -1.2), "body", Vector3(-90, 0, 0))
	cyl("ChassisTurret", 0.48, 0.56, 0.5, Vector3(0, 1.32, 0.25), "body")
	sph("GlassDome", 0.36, Vector3(0, 1.62, 0.25), "glass", Vector3(1, 0.75, 1))
	cyl("AccentBarrel", 0.09, 0.11, 0.95, Vector3(0, 1.38, -0.55), "accent", Vector3(90, 0, 0))
	box("AccentStripe", Vector3(1.18, 0.16, 0.3), Vector3(0, 0.95, 0.85), "accent")
	lights(-1.45, 0.85, 0.4, 0.11)


func _baja_cub() -> void:
	sph("Chassis", 0.72, Vector3(0, 0.72, 0), "body", Vector3(1.12, 0.85, 1.8))
	sph("GlassCabin", 0.52, Vector3(0, 1.18, 0.15), "glass", Vector3(1.05, 0.9, 1.45))
	box("AccentBand", Vector3(1.52, 0.22, 2.2), Vector3(0, 0.52, 0), "cream")
	for sx in [-0.5, 0.5]:
		bar("ChromeRack", Vector3(sx, 1.62, -0.45), Vector3(sx, 1.62, 0.75), 0.035, "chrome")
	for sz in [-0.45, 0.15, 0.75]:
		bar("ChromeRack", Vector3(-0.5, 1.62, sz), Vector3(0.5, 1.62, sz), 0.035, "chrome")
	box("AccentLuggage", Vector3(0.8, 0.3, 0.9), Vector3(0, 1.78, 0.2), "accent")
	fenders(0.72, "body", 0.52)
	lights(-1.22, 0.85, 0.52, 0.16)


func _pebble_crawler() -> void:
	box("TrimChassis", Vector3(1.05, 0.28, 2.2), Vector3(0, 0.72, 0), "trim")
	box("ChassisHood", Vector3(1.0, 0.3, 0.95), Vector3(0, 0.95, -0.75), "body", Vector3(6, 0, 0))
	box("TrimSeat", Vector3(0.9, 0.6, 0.8), Vector3(0, 0.98, 0.45), "trim")
	for sx in [-0.55, 0.55]:
		bar("AccentCage", Vector3(sx, 0.85, -0.35), Vector3(sx, 1.65, 0.05), 0.055, "accent")
		bar("AccentCage", Vector3(sx, 1.65, 0.05), Vector3(sx, 1.65, 0.85), 0.055, "accent")
		bar("AccentCage", Vector3(sx, 1.65, 0.85), Vector3(sx, 0.85, 1.1), 0.055, "accent")
		bar("ChromeShock", Vector3(sx * 0.7, 0.85, -0.78), Vector3(sx * 1.5, 0.45, -0.78), 0.06, "chrome")
		bar("ChromeShock", Vector3(sx * 0.7, 0.85, 0.78), Vector3(sx * 1.5, 0.45, 0.78), 0.06, "chrome")
	bar("AccentCage", Vector3(-0.55, 1.65, 0.05), Vector3(0.55, 1.65, 0.05), 0.055, "accent")
	bar("AccentCage", Vector3(-0.55, 1.65, 0.85), Vector3(0.55, 1.65, 0.85), 0.055, "accent")
	box("TrimWinch", Vector3(0.6, 0.3, 0.25), Vector3(0, 0.72, -1.32), "trim")
	cyl("ChromeWinchDrum", 0.13, 0.13, 0.5, Vector3(0, 0.72, -1.42), "chrome", Vector3(0, 0, 90))
	lights(-1.28, 1.02, 0.4, 0.12)


func _swamp_bug() -> void:
	box("ChassisHull", Vector3(1.5, 0.42, 2.7), Vector3(0, 0.42, 0), "body")
	prism("ChassisBow", Vector3(1.45, 0.42, 0.8), Vector3(0, 0.5, -1.55), "body", Vector3(-90, 0, 0))
	for sx in [-0.85, 0.85]:
		capsule("AccentPontoon", 0.24, 2.5, Vector3(sx, 0.28, 0), "accent", Vector3(90, 0, 0))
	box("TrimSeat", Vector3(1.0, 0.55, 0.9), Vector3(0, 0.85, -0.25), "trim")
	sph("GlassWindscreen", 0.45, Vector3(0, 1.05, -0.75), "glass", Vector3(1.15, 0.8, 0.5))
	torus("TrimFanCage", 0.78, 0.88, Vector3(0, 1.25, 1.05), "trim")
	for i in 5:
		box("AccentFanBlade", Vector3(0.16, 1.45, 0.05), Vector3(0, 1.25, 1.05), "accent", Vector3(0, 0, float(i) * 72.0))
	cyl("ChromeFanHub", 0.16, 0.16, 0.22, Vector3(0, 1.25, 1.05), "chrome", Vector3(90, 0, 0))
	bar("TrimFanStand", Vector3(-0.5, 0.6, 1.0), Vector3(0, 1.2, 1.05), 0.05, "trim")
	bar("TrimFanStand", Vector3(0.5, 0.6, 1.0), Vector3(0, 1.2, 1.05), 0.05, "trim")
	lights(-1.75, 0.62, 0.45, 0.12)


func _trail_rover() -> void:
	box("Chassis", Vector3(1.5, 0.85, 2.65), Vector3(0, 0.82, 0), "body")
	box("ChassisCabin", Vector3(1.42, 0.8, 1.7), Vector3(0, 1.55, 0.25), "body")
	box("GlassWindshield", Vector3(1.25, 0.6, 0.08), Vector3(0, 1.6, -0.62), "glass", Vector3(-10, 0, 0))
	for sx in [-0.72, 0.72]:
		box("GlassWindow", Vector3(0.06, 0.52, 1.45), Vector3(sx, 1.62, 0.3), "glass")
		box("AccentJerryCan", Vector3(0.12, 0.45, 0.35), Vector3(sx * 1.06, 0.85, 0.95), "accent")
	prism("AccentRoofTent", Vector3(1.25, 0.55, 1.5), Vector3(0, 2.2, 0.35), "accent")
	for sx in [-0.55, 0.55]:
		bar("TrimBullBar", Vector3(sx, 0.35, -1.5), Vector3(sx, 1.05, -1.5), 0.05, "trim")
	bar("TrimBullBar", Vector3(-0.55, 1.05, -1.5), Vector3(0.55, 1.05, -1.5), 0.05, "trim")
	bar("TrimBullBar", Vector3(-0.55, 0.65, -1.5), Vector3(0.55, 0.65, -1.5), 0.05, "trim")
	for i in 4:
		box("ChromeLadder", Vector3(0.55, 0.06, 0.06), Vector3(0.45, 0.65 + float(i) * 0.38, 1.38), "chrome")
	fenders(0.72, "trim", 0.54)
	lights(-1.36, 0.95, 0.55, 0.15)


func _canyon_kid() -> void:
	box("Chassis", Vector3(1.45, 0.62, 2.7), Vector3(0, 0.68, 0), "body")
	box("ChassisCab", Vector3(1.35, 0.78, 1.1), Vector3(0, 1.3, -0.35), "body")
	box("GlassWindshield", Vector3(1.18, 0.55, 0.08), Vector3(0, 1.38, -0.92), "glass", Vector3(-12, 0, 0))
	for sx in [-0.69, 0.69]:
		box("GlassWindow", Vector3(0.06, 0.48, 0.85), Vector3(sx, 1.38, -0.3), "glass")
		for i in 4:
			box("WoodRail", Vector3(0.07, 0.09, 1.15), Vector3(sx, 0.95 + float(i) * 0.17, 0.85), "wood")
		for sz in [0.35, 0.85, 1.35]:
			box("WoodPost", Vector3(0.08, 0.62, 0.08), Vector3(sx, 1.2, sz), "wood")
	box("WoodBed", Vector3(1.3, 0.1, 1.2), Vector3(0, 0.92, 0.85), "wood")
	cyl("AccentHatBrim", 0.42, 0.42, 0.06, Vector3(0, 1.76, -0.35), "accent")
	cyl("AccentHatTop", 0.24, 0.28, 0.28, Vector3(0, 1.9, -0.35), "accent")
	for sx in [-1.0, 1.0]:
		bar("CreamHorn", Vector3(sx * 0.25, 0.95, -1.42), Vector3(sx * 0.85, 1.12, -1.42), 0.055, "cream")
		cone("CreamHornTip", 0.055, 0.3, Vector3(sx * 0.95, 1.2, -1.42), "cream", Vector3(0, 0, sx * -55.0))
	fenders(0.68, "body", 0.52)
	lights(-1.38, 0.78, 0.55, 0.14)


func _bumper_tank() -> void:
	tracks("trim", "accent")
	box("Chassis", Vector3(1.35, 0.62, 2.35), Vector3(0, 0.92, 0), "body")
	prism("ChassisArmor", Vector3(1.35, 0.6, 0.9), Vector3(0, 0.85, -1.35), "body", Vector3(-90, 0, 0))
	cyl("ChassisTurret", 0.52, 0.62, 0.5, Vector3(0, 1.45, 0.3), "body", Vector3.ZERO, 8)
	box("GlassSlit", Vector3(0.7, 0.14, 0.08), Vector3(0, 1.5, -0.28), "glass")
	bar("TrimPeriscope", Vector3(0.3, 1.7, 0.3), Vector3(0.3, 2.05, 0.3), 0.045, "trim")
	box("TrimPeriscopeHead", Vector3(0.16, 0.14, 0.3), Vector3(0.3, 2.08, 0.18), "trim")
	for sx in [-0.7, 0.7]:
		for i in 4:
			box("AccentArmorPlate", Vector3(0.08, 0.45, 0.5), Vector3(sx, 0.95, -0.85 + float(i) * 0.58), "accent", Vector3(0, 0, sx * 8.0))
	box("AccentBumper", Vector3(1.5, 0.35, 0.22), Vector3(0, 0.55, -1.62), "accent")
	lights(-1.62, 1.05, 0.45, 0.11)


func _chonk_crusher() -> void:
	sph("Chassis", 0.78, Vector3(0, 1.15, 0), "body", Vector3(1.05, 0.85, 1.55))
	sph("GlassCabin", 0.42, Vector3(0, 1.78, 0.1), "glass", Vector3(1.0, 0.85, 1.25))
	for sx in [-0.55, 0.55]:
		bar("AccentRollBar", Vector3(sx, 1.35, -0.6), Vector3(sx, 2.05, 0.1), 0.06, "accent")
		bar("AccentRollBar", Vector3(sx, 2.05, 0.1), Vector3(sx, 1.35, 0.85), 0.06, "accent")
		bar("ChromeShock", Vector3(sx * 0.8, 1.0, -0.78), Vector3(sx * 1.5, 0.55, -0.78), 0.07, "chrome")
		bar("ChromeShock", Vector3(sx * 0.8, 1.0, 0.78), Vector3(sx * 1.5, 0.55, 0.78), 0.07, "chrome")
	box("AccentGrille", Vector3(0.95, 0.42, 0.16), Vector3(0, 1.05, -1.18), "accent")
	lights(-1.22, 1.42, 0.48, 0.15)


func _brick_rammer() -> void:
	box("Chassis", Vector3(1.5, 1.15, 2.55), Vector3(0, 0.95, 0.15), "body")
	box("GlassWindshield", Vector3(1.25, 0.5, 0.08), Vector3(0, 1.28, -1.14), "glass")
	for sx in [-0.76, 0.76]:
		box("GlassWindow", Vector3(0.06, 0.45, 1.6), Vector3(sx, 1.3, 0.2), "glass")
		for i in 5:
			sph("ChromeRivet", 0.045, Vector3(sx, 0.55, -0.9 + float(i) * 0.5), "chrome")
	prism("AccentRam", Vector3(1.45, 0.95, 1.0), Vector3(0, 0.72, -1.55), "accent", Vector3(-90, 0, 0))
	box("TrimRamEdge", Vector3(1.45, 0.14, 0.14), Vector3(0, 0.72, -2.02), "trim")
	box("AccentRoofStripe", Vector3(0.5, 0.08, 2.3), Vector3(0, 1.56, 0.15), "accent")
	fenders(0.62, "trim", 0.54)
	lights(-1.18, 0.95, 0.58, 0.13)


func _tin_dozer() -> void:
	tracks("trim", "body")
	box("Chassis", Vector3(1.3, 0.75, 2.2), Vector3(0, 0.95, 0.25), "body")
	box("ChassisCab", Vector3(1.15, 0.85, 1.05), Vector3(0, 1.7, 0.55), "body")
	box("GlassCab", Vector3(1.0, 0.62, 0.9), Vector3(0, 1.75, 0.55), "glass")
	box("AccentBlade", Vector3(1.95, 0.85, 0.16), Vector3(0, 0.55, -1.55), "accent", Vector3(-14, 0, 0))
	for sx in [-0.62, 0.62]:
		bar("TrimBladeArm", Vector3(sx, 0.85, -0.75), Vector3(sx, 0.55, -1.5), 0.07, "trim")
		cyl("TrimStack", 0.09, 0.11, 0.95, Vector3(sx, 1.75, 1.15), "trim")
		cyl("BlackStackTip", 0.12, 0.09, 0.18, Vector3(sx, 2.28, 1.15), "black")
	lights(-1.0, 1.35, 0.5, 0.12)


func _mega_block() -> void:
	box("Chassis", Vector3(1.45, 0.62, 2.55), Vector3(0, 0.68, 0), "body")
	box("AccentBlock", Vector3(1.15, 0.55, 1.15), Vector3(0, 1.22, 0.45), "accent")
	box("GlassBlock", Vector3(0.95, 0.45, 0.75), Vector3(0, 1.68, 0.45), "glass")
	for ix in 3:
		for iz in 5:
			cyl("ChassisStud", 0.13, 0.13, 0.14, Vector3(-0.48 + float(ix) * 0.48, 1.05, -1.0 + float(iz) * 0.5), "body")
	for ix in 2:
		for iz in 2:
			cyl("AccentStud", 0.13, 0.13, 0.14, Vector3(-0.28 + float(ix) * 0.56, 1.56, 0.2 + float(iz) * 0.55), "accent")
	box("AccentBumper", Vector3(1.5, 0.3, 0.2), Vector3(0, 0.45, -1.35), "accent")
	lights(-1.32, 0.85, 0.52, 0.14)


func _anvil_kart() -> void:
	box("Chassis", Vector3(1.25, 0.5, 1.9), Vector3(0, 1.02, 0.1), "body")
	prism("ChassisHorn", Vector3(0.85, 0.55, 1.25), Vector3(0, 0.98, -1.35), "body", Vector3(-90, 0, 0))
	box("ChassisWaist", Vector3(0.75, 0.55, 1.1), Vector3(0, 0.52, 0.25), "body")
	box("AccentBase", Vector3(1.3, 0.28, 1.7), Vector3(0, 0.28, 0.25), "accent")
	sph("GlassDome", 0.36, Vector3(0, 1.45, 0.45), "glass", Vector3(1, 0.8, 1.2))
	box("GoldTrim", Vector3(1.3, 0.1, 0.24), Vector3(0, 1.3, -0.65), "gold")
	lights(-1.75, 0.98, 0.3, 0.1)


func _basher_bot() -> void:
	box("Chassis", Vector3(1.35, 0.95, 2.2), Vector3(0, 0.85, 0), "body")
	box("GlassChest", Vector3(0.95, 0.55, 0.1), Vector3(0, 0.95, -1.12), "glass")
	sph("HeadlightEye", 0.30, Vector3(0, 1.02, -1.18), "head", Vector3(1, 1, 0.55))
	sph("TrimPupil", 0.13, Vector3(0, 1.02, -1.34), "black", Vector3(1, 1, 0.5))
	box("ChassisHead", Vector3(0.8, 0.55, 0.8), Vector3(0, 1.62, 0.35), "body")
	box("GlassVisor", Vector3(0.68, 0.22, 0.08), Vector3(0, 1.68, -0.08), "glass")
	bar("ChromeAntenna", Vector3(0, 1.9, 0.35), Vector3(0, 2.35, 0.35), 0.03, "chrome")
	sph("AccentAntennaBall", 0.11, Vector3(0, 2.42, 0.35), "glow_accent")
	for sx in [-1.0, 1.0]:
		bar("TrimArm", Vector3(sx * 0.7, 1.05, -0.25), Vector3(sx * 1.12, 0.72, -0.45), 0.11, "trim")
		bar("TrimArm", Vector3(sx * 1.12, 0.72, -0.45), Vector3(sx * 1.18, 0.42, -0.85), 0.09, "trim")
		for f in [-0.16, 0.0, 0.16]:
			cone("ChromeClaw", 0.06, 0.34, Vector3(sx * 1.18 + f, 0.34, -1.05), "chrome", Vector3(-95, 0, f * 60.0))
	box("AccentBelt", Vector3(1.4, 0.2, 2.25), Vector3(0, 0.42, 0), "accent")


func _spring_bean() -> void:
	sph("Chassis", 0.72, Vector3(0, 1.05, 0), "body", Vector3(1.05, 0.95, 1.65))
	sph("GlassCanopy", 0.46, Vector3(0, 1.5, 0.25), "glass", Vector3(1.0, 0.85, 1.3))
	for sx in [-0.82, 0.82]:
		for sz in [-0.78, 0.78]:
			for i in 4:
				torus("AccentSpring", 0.13, 0.19, Vector3(sx, 0.52 + float(i) * 0.16, sz), "accent", Vector3(90, 0, 0))
	box("AccentMouth", Vector3(0.65, 0.14, 0.1), Vector3(0, 0.88, -1.14), "accent")
	lights(-1.12, 1.25, 0.42, 0.14)


func _spin_top() -> void:
	cone("Chassis", 1.05, 1.15, Vector3(0, 0.85, 0), "body", Vector3(180, 0, 0))
	torus("AccentRing", 0.92, 1.08, Vector3(0, 1.38, 0), "accent", Vector3(90, 0, 0))
	sph("GlassDome", 0.42, Vector3(0, 1.62, 0), "glass", Vector3(1, 0.85, 1))
	cone("AccentSpike", 0.16, 0.55, Vector3(0, 2.15, 0), "accent")
	for i in 8:
		var a := TAU * float(i) / 8.0
		sph("AccentDot", 0.11, Vector3(cos(a) * 0.88, 1.12, sin(a) * 0.88), "accent")
	cone("ChromeTip", 0.18, 0.4, Vector3(0, 0.18, 0), "chrome", Vector3(180, 0, 0))
	lights(-0.95, 1.15, 0.35, 0.11)


func _bounce_beetle() -> void:
	sph("ChassisShell", 0.75, Vector3(0, 0.78, 0.1), "body", Vector3(1.1, 0.9, 1.6))
	sph("GlassHead", 0.4, Vector3(0, 0.82, -0.95), "glass", Vector3(1.05, 0.9, 0.95))
	box("TrimShellSplit", Vector3(0.07, 0.1, 1.7), Vector3(0, 1.42, 0.25), "trim")
	for sx in [-0.42, 0.42]:
		sph("AccentWingCase", 0.55, Vector3(sx, 0.98, 0.45), "body", Vector3(0.78, 0.62, 1.45), Vector3(0, sx * 14.0, sx * 10.0))
		for i in 3:
			sph("AccentSpot", 0.13, Vector3(sx * 1.55, 1.12 - float(i) * 0.16, -0.15 + float(i) * 0.5), "accent", Vector3(0.35, 1, 1))
		bar("TrimAntenna", Vector3(sx * 0.6, 1.15, -1.15), Vector3(sx * 1.1, 1.6, -1.5), 0.03, "trim")
		sph("AccentAntennaBall", 0.09, Vector3(sx * 1.1, 1.63, -1.52), "accent")
		for sz in [-0.75, 0.0, 0.75]:
			bar("TrimLeg", Vector3(sx * 1.5, 0.62, sz), Vector3(sx * 2.05, 0.3, sz), 0.05, "trim")
	lights(-1.28, 0.9, 0.3, 0.12)


func _flipster() -> void:
	box("Chassis", Vector3(1.3, 0.42, 2.45), Vector3(0, 0.55, 0), "body")
	prism("ChassisNose", Vector3(1.15, 0.42, 0.95), Vector3(0, 0.52, -1.45), "body", Vector3(-90, 0, 0))
	sph("GlassCanopy", 0.46, Vector3(0, 0.92, 0.15), "glass", Vector3(1.05, 0.8, 1.5))
	torus("AccentRollLoop", 0.62, 0.72, Vector3(0, 1.05, 0.15), "accent", Vector3(0, 90, 0))
	box("SpoilerRamp", Vector3(1.45, 0.09, 1.05), Vector3(0, 1.25, 1.35), "accent", Vector3(-32, 0, 0))
	for sx in [-0.66, 0.66]:
		box("SpoilerPlate", Vector3(0.07, 0.62, 0.95), Vector3(sx, 1.02, 1.3), "accent", Vector3(-20, 0, 0))
		box("Stripe", Vector3(0.06, 0.16, 2.2), Vector3(sx * 1.02, 0.62, 0), "accent")
	lights(-1.72, 0.58, 0.42, 0.12)


func _yoyo_dash() -> void:
	for sx in [-0.62, 0.62]:
		cyl("ChassisDisc", 0.78, 0.78, 0.30, Vector3(sx, 0.82, 0), "body", Vector3(0, 0, 90), 32)
		cyl("AccentDiscFace", 0.52, 0.52, 0.34, Vector3(sx, 0.82, 0), "accent", Vector3(0, 0, 90), 32)
		cyl("ChromeAxle", 0.16, 0.16, 0.4, Vector3(sx, 0.82, 0), "chrome", Vector3(0, 0, 90))
	cyl("TrimGroove", 0.42, 0.42, 0.95, Vector3(0, 0.82, 0), "trim", Vector3(0, 0, 90), 24)
	sph("GlassCanopy", 0.4, Vector3(0, 1.45, -0.1), "glass", Vector3(0.95, 0.8, 1.3))
	box("AccentSeat", Vector3(0.75, 0.3, 0.95), Vector3(0, 1.18, 0.15), "accent")
	bar("ChromeString", Vector3(0.45, 1.25, 0.55), Vector3(0.95, 1.95, 1.25), 0.025, "chrome")
	lights(-0.78, 0.95, 0.3, 0.12)


func _popup_van() -> void:
	box("Chassis", Vector3(1.45, 1.05, 2.55), Vector3(0, 0.92, 0), "body")
	box("GlassWindshield", Vector3(1.22, 0.52, 0.08), Vector3(0, 1.18, -1.29), "glass", Vector3(-8, 0, 0))
	for sx in [-0.74, 0.74]:
		for sz in [-0.55, 0.25, 0.95]:
			cyl("GlassPorthole", 0.21, 0.21, 0.06, Vector3(sx, 1.12, sz), "glass", Vector3(0, 0, 90))
			torus("AccentRing", 0.2, 0.25, Vector3(sx * 1.01, 1.12, sz), "accent", Vector3(0, 90, 0))
	prism("AccentPopTop", Vector3(1.3, 0.72, 1.7), Vector3(0, 1.82, 0.3), "accent")
	box("CreamCanvas", Vector3(1.22, 0.42, 1.55), Vector3(0, 1.62, 0.3), "cream")
	capsule("AccentSurfboard", 0.30, 2.0, Vector3(0.86, 1.0, 0.1), "accent", Vector3(90, 0, 0), Vector3(0.28, 1, 1))
	box("AccentStripe", Vector3(1.48, 0.24, 2.58), Vector3(0, 0.52, 0), "accent")
	lights(-1.32, 0.82, 0.52, 0.15)


func _jester_zip() -> void:
	sph("Chassis", 0.72, Vector3(0, 0.68, 0), "body", Vector3(1.12, 0.85, 1.75))
	sph("GlassCanopy", 0.48, Vector3(0, 1.12, 0.25), "glass", Vector3(1.0, 0.9, 1.3))
	# Harlequin diamonds down both flanks.
	for sx in [-0.80, 0.80]:
		for i in 4:
			box("AccentDiamond", Vector3(0.06, 0.34, 0.34), Vector3(sx, 0.68, -0.85 + float(i) * 0.55), "accent", Vector3(45, 0, 0))
	# Three jester points with bells.
	var tips := [Vector3(-0.62, 1.95, 0.75), Vector3(0, 2.2, 0.45), Vector3(0.62, 1.95, 0.75)]
	for i in 3:
		var tip: Vector3 = tips[i]
		var base := Vector3(tip.x * 0.45, 1.42, 0.35)
		bar("ChassisPoint", base, tip, 0.13, "body" if i != 1 else "accent")
		sph("GoldBell", 0.14, tip + Vector3(0, 0.08, 0.05), "gold")
	box("AccentCollar", Vector3(1.25, 0.18, 0.5), Vector3(0, 0.95, -1.05), "accent", Vector3(18, 0, 0))
	lights(-1.2, 0.78, 0.48, 0.14)


# ---------- concept-fidelity refinement pass ----------
# Extra layered parts so each car reads like its approved concept image:
# fender arches, mirrors, exhausts, panel lines, decals, signature details.

func _mirrors(y: float, z: float, spread: float = 0.86, mat_key: String = "body") -> void:
	for sx in [-spread, spread]:
		bar("TrimMirrorArm", Vector3(sx * 0.82, y, z), Vector3(sx, y + 0.05, z), 0.025, "trim")
		sph("AccentMirror", 0.11, Vector3(sx, y + 0.06, z), mat_key, Vector3(0.55, 0.85, 1.15))


func _exhausts(z: float, y: float = 0.34, spread: float = 0.42, n: int = 2) -> void:
	var xs := [-spread, spread] if n == 2 else [0.0]
	for sx in xs:
		cyl("ChromeExhaust", 0.075, 0.09, 0.34, Vector3(sx, y, z), "chrome", Vector3(90, 0, 0))
		cyl("BlackExhaustHole", 0.055, 0.055, 0.04, Vector3(sx, y, z + 0.17), "black", Vector3(90, 0, 0))


func _arch_trim(y: float = 0.46, mat_key: String = "trim", r: float = 0.47) -> void:
	for sx in [-0.84, 0.84]:
		for sz in [-0.78, 0.78]:
			torus("TrimArch", r - 0.07, r, Vector3(sx, y, sz), mat_key, Vector3(0, 90, 0))


func _side_stripe(y: float, mat_key: String = "accent", len_z: float = 2.1, x: float = 0.80) -> void:
	for sx in [-x, x]:
		box("StripeSide", Vector3(0.04, 0.11, len_z), Vector3(sx, y, 0), mat_key)


func _door_lines(y: float, x: float = 0.80) -> void:
	for sx in [-x, x]:
		box("TrimDoorLine", Vector3(0.03, 0.62, 0.045), Vector3(sx, y, -0.28), "trim")
		box("TrimDoorLine", Vector3(0.03, 0.62, 0.045), Vector3(sx, y, 0.52), "trim")
		box("ChromeHandle", Vector3(0.04, 0.05, 0.24), Vector3(sx, y + 0.22, 0.34), "chrome")


func _refine(id: String) -> void:
	match id:
		"turbo_zip":
			# Smiling yellow grille teeth, big round eyes, side vents, rear haunches.
			for i in 5:
				sph("AccentTooth", 0.09, Vector3(-0.32 + float(i) * 0.16, 0.40, -1.27), "accent", Vector3(1, 0.9, 0.5))
			for sx in [-0.55, 0.55]:
				sph("ChromeEyeRing", 0.20, Vector3(sx, 0.72, -1.06), "chrome", Vector3(1, 1, 0.35))
				sph("WhiteEyeGlint", 0.055, Vector3(sx - 0.06, 0.80, -1.20), "white", Vector3(1, 1, 0.4))
				box("AccentSideVent", Vector3(0.05, 0.22, 0.5), Vector3(sx * 1.48, 0.48, 0.55), "accent")
				sph("FenderHaunch", 0.52, Vector3(sx * 1.45, 0.66, 0.82), "body", Vector3(0.55, 0.85, 1.1))
			box("AccentSkirt", Vector3(1.5, 0.16, 1.7), Vector3(0, 0.24, 0.1), "accent")
			_mirrors(0.98, -0.35, 0.82, "accent")
			_exhausts(1.28, 0.36, 0.4)
		"comet_mini":
			for sx in [-0.5, 0.5]:
				box("StripeComet", Vector3(0.10, 0.04, 1.9), Vector3(sx, 0.86, -0.25), "white", Vector3(-6, sx * 14.0, 0))
				sph("FenderRear", 0.5, Vector3(sx * 1.55, 0.58, 0.82), "body", Vector3(0.5, 0.8, 1.15))
			for i in 6:
				sph("WhiteSparkle", 0.045, Vector3(-0.45 + float(i % 3) * 0.45, 0.92, -0.9 + float(i / 3) * 0.9), "white", Vector3(1, 0.4, 1))
			box("AccentSplitter", Vector3(1.35, 0.07, 0.5), Vector3(0, 0.18, -1.75), "trim")
			_mirrors(0.86, -0.05, 0.72, "body")
			_exhausts(1.34, 0.42, 0.34)
		"neon_dart":
			for sx in [-0.66, 0.66]:
				box("AccentEdge", Vector3(0.045, 0.045, 1.7), Vector3(sx, 0.95, 0.35), "glow_green", Vector3(0, sx * 10.0, 0))
				box("AccentEdge", Vector3(0.045, 0.7, 0.045), Vector3(sx * 0.72, 0.75, -0.55), "glow_green", Vector3(18, 0, sx * 18.0))
			box("GlassFacet", Vector3(0.7, 0.05, 0.9), Vector3(0, 1.36, 0.12), "glass_light", Vector3(-16, 0, 0))
		"pocket_rocket":
			for sz in [-0.95, 0.05, 0.85]:
				torus("AccentBand", 0.55, 0.60, Vector3(0, 0.78, sz), "accent", Vector3(0, 0, 0))
			for sx in [-0.45, 0.45]:
				box("StripeFin", Vector3(0.05, 0.5, 0.4), Vector3(sx, 0.42, 1.08), "white")
			sph("GlassBubbleTop", 0.30, Vector3(0, 1.30, -0.55), "glass_light", Vector3(1, 0.8, 1.1))
		"flash_buggy":
			for sx in [-0.58, 0.58]:
				bar("AccentCage", Vector3(sx, 0.6, -0.9), Vector3(sx, 1.35, -0.15), 0.045, "body")
				bar("AccentCage", Vector3(sx, 1.35, 0.75), Vector3(sx, 0.65, 1.25), 0.045, "body")
				box("TrimSeatBack", Vector3(0.42, 0.62, 0.14), Vector3(sx * 0.55, 0.95, 0.72), "black", Vector3(-10, 0, 0))
			bar("ChromeBullBar", Vector3(-0.55, 0.42, -1.62), Vector3(0.55, 0.42, -1.62), 0.045, "chrome")
			bar("ChromeBullBar", Vector3(-0.55, 0.42, -1.62), Vector3(-0.55, 0.75, -1.45), 0.045, "chrome")
			bar("ChromeBullBar", Vector3(0.55, 0.42, -1.62), Vector3(0.55, 0.75, -1.45), 0.045, "chrome")
			box("TrimHoodVent", Vector3(0.16, 0.04, 0.6), Vector3(-0.3, 0.76, -1.05), "trim", Vector3(-8, 0, 0))
			box("TrimHoodVent", Vector3(0.16, 0.04, 0.6), Vector3(0.3, 0.76, -1.05), "trim", Vector3(-8, 0, 0))
			_mirrors(1.05, -0.55, 0.78, "trim")
		"volt_racer":
			for sx in [-0.72, 0.72]:
				box("AccentSwoosh", Vector3(0.05, 0.07, 1.5), Vector3(sx, 0.78, 0.15), "glow_cyan", Vector3(0, 0, sx * 8.0))
				box("TrimIntake", Vector3(0.06, 0.34, 0.85), Vector3(sx * 1.12, 0.52, 0.55), "black", Vector3(0, sx * 8.0, 0))
				box("HeadlightBlade", Vector3(0.3, 0.06, 0.5), Vector3(sx * 0.82, 0.66, -1.28), "glow_cyan", Vector3(0, sx * 24.0, 0))
			sph("GlassCanopy", 0.5, Vector3(0, 0.96, 0.05), "glass", Vector3(0.95, 0.55, 1.9))
			box("TrimSplitter", Vector3(1.55, 0.07, 0.45), Vector3(0, 0.16, -1.42), "trim")
		"laser_coupe":
			_arch_trim(0.46, "chrome", 0.5)
			_door_lines(0.72, 0.74)
			_side_stripe(0.62, "chrome", 2.6, 0.74)
			for i in 6:
				box("ChromeGrilleBar", Vector3(0.07, 0.26, 0.05), Vector3(-0.38 + float(i) * 0.15, 0.62, -1.46), "trim")
			for sx in [-0.55, 0.55]:
				sph("ChromeHeadRing", 0.17, Vector3(sx, 0.72, -1.40), "chrome", Vector3(1, 1, 0.4))
			_mirrors(1.08, -0.25, 0.86, "chrome")
			_exhausts(1.52, 0.3, 0.5)
		"hyper_streak":
			for sx in [-0.42, 0.42]:
				box("AccentMirrorWing", Vector3(0.34, 0.05, 0.16), Vector3(sx * 1.5, 0.92, -0.15), "accent")
				box("TrimBargeboard", Vector3(0.05, 0.34, 0.7), Vector3(sx * 1.65, 0.38, -0.55), "trim", Vector3(0, sx * 18.0, 0))
			box("AccentRearWing2", Vector3(1.25, 0.06, 0.34), Vector3(0, 1.34, 1.5), "body", Vector3(-16, 0, 0))
			cyl("TrimExhaust", 0.09, 0.09, 0.3, Vector3(0, 0.72, 1.55), "dark_steel", Vector3(90, 0, 0))
		"mud_hopper":
			for sx in [-0.42, 0.42]:
				sph("WhiteEye", 0.20, Vector3(sx, 1.42, -1.10), "white")
				sph("TrimPupil", 0.10, Vector3(sx, 1.46, -1.26), "black", Vector3(1, 1, 0.55))
				sph("WhiteGlint", 0.035, Vector3(sx - 0.04, 1.52, -1.34), "white")
			box("TrimSeatBack", Vector3(0.85, 0.65, 0.16), Vector3(0, 1.05, 0.78), "black", Vector3(-12, 0, 0))
			for sx in [-0.82, 0.82]:
				for sz in [-0.78, 0.78]:
					sph("MudSplash", 0.22, Vector3(sx, 0.16, sz + 0.25), "mud", Vector3(1.1, 0.35, 1.1))
			sph("AccentCheek", 0.13, Vector3(-0.62, 0.72, -1.02), "accent", Vector3(0.5, 1, 1))
			sph("AccentCheek", 0.13, Vector3(0.62, 0.72, -1.02), "accent", Vector3(0.5, 1, 1))
		"dune_chomp":
			for sx in [-0.45, 0.45]:
				box("TrimAngryBrow", Vector3(0.34, 0.07, 0.06), Vector3(sx, 1.12, -1.34), "trim", Vector3(0, 0, sx * -28.0))
				for i in 3:
					box("TrimGill", Vector3(0.04, 0.3, 0.07), Vector3(sx * 1.68, 0.82, -0.55 + float(i) * 0.18), "trim", Vector3(0, 0, 18))
			prism("AccentSharkFin", Vector3(0.09, 0.62, 0.7), Vector3(0, 1.55, 1.05), "body", Vector3(20, 0, 0))
			for sx in [-0.82, 0.82]:
				sph("MudSplash", 0.26, Vector3(sx, 0.2, 0.95), "mud", Vector3(1, 0.4, 1.2))
			_mirrors(1.42, -0.2, 0.88, "trim")
		"tread_tike":
			for sx in [-0.3, 0.3]:
				sph("GlassPeriscope", 0.14, Vector3(sx, 1.78, 0.25), "glass_light", Vector3(1, 0.8, 1))
			box("AccentHatch", Vector3(0.7, 0.08, 0.7), Vector3(0, 1.16, 0.85), "body_dark")
			for i in 5:
				sph("ChromeBolt", 0.04, Vector3(-0.5 + float(i) * 0.25, 1.02, -0.95), "steel")
		"baja_cub":
			for sx in [-0.78, 0.78]:
				box("CreamDoor", Vector3(0.05, 0.72, 1.05), Vector3(sx, 0.78, 0.25), "cream")
				sph("FenderRound", 0.5, Vector3(sx, 0.66, -0.8), "body", Vector3(0.45, 0.75, 1.05))
				sph("FenderRound", 0.5, Vector3(sx, 0.66, 0.82), "body", Vector3(0.45, 0.75, 1.05))
			box("CreamStripe", Vector3(0.14, 0.05, 1.5), Vector3(0, 1.18, -0.55), "cream", Vector3(-12, 0, 0))
			cyl("TireRoofSpare", 0.34, 0.34, 0.24, Vector3(0, 1.98, 0.2), "tire")
			bar("ChromeBumperBar", Vector3(-0.62, 0.42, -1.42), Vector3(0.62, 0.42, -1.42), 0.04, "chrome")
			_mirrors(1.22, -0.42, 0.84, "chrome")
			_exhausts(1.34, 0.34, 0.38)
		"pebble_crawler":
			for sx in [-0.55, 0.55]:
				bar("BrownCage", Vector3(sx, 0.85, -1.15), Vector3(sx, 1.35, -0.35), 0.05, "brown")
				bar("BrownCage", Vector3(sx, 1.65, 0.05), Vector3(sx, 0.85, 0.85), 0.05, "brown")
				bar("BrownCage", Vector3(sx, 0.85, -0.35), Vector3(sx, 1.65, 0.85), 0.04, "brown")
				box("BrownSeat", Vector3(0.42, 0.7, 0.16), Vector3(sx * 0.55, 1.18, 0.78), "brown", Vector3(-12, 0, 0))
			bar("BrownCage", Vector3(-0.55, 1.35, -0.35), Vector3(0.55, 1.35, -0.35), 0.05, "brown")
			torus("ChromeHook", 0.09, 0.14, Vector3(0, 0.48, -1.52), "chrome", Vector3(0, 90, 0))
		"swamp_bug":
			for i in 9:
				var a := TAU * float(i) / 9.0
				bar("SteelCageSpoke", Vector3(0, 1.25, 1.12), Vector3(cos(a) * 0.84, 1.25 + sin(a) * 0.84, 1.12), 0.018, "steel")
			for r in [0.35, 0.6, 0.84]:
				torus("SteelCageRing", r - 0.02, r, Vector3(0, 1.25, 1.12), "steel")
			box("TrimSeatBack", Vector3(0.9, 0.7, 0.16), Vector3(0, 1.12, 0.28), "body_dark", Vector3(-10, 0, 0))
			torus("TrimSteering", 0.2, 0.25, Vector3(-0.3, 1.12, -0.62), "trim", Vector3(65, 0, 0))
			for sx in [-0.6, 0.6]:
				box("AccentDeckStripe", Vector3(0.22, 0.05, 1.9), Vector3(sx, 0.66, -0.35), "body_dark")
		"trail_rover":
			_arch_trim(0.5, "trim", 0.52)
			_door_lines(1.05, 0.77)
			for i in 4:
				cyl("HeadlightRoof", 0.11, 0.11, 0.12, Vector3(-0.45 + float(i) * 0.3, 2.02, -0.55), "head", Vector3(90, 0, 0))
			box("CreamTentBox", Vector3(1.2, 0.34, 1.45), Vector3(0, 2.28, 0.4), "cream")
			box("TrimTentStrap", Vector3(1.26, 0.38, 0.14), Vector3(0, 2.28, 0.4), "trim")
			_mirrors(1.62, -0.55, 0.9, "trim")
			_exhausts(1.4, 0.36, 0.5, 1)
		"canyon_kid":
			_arch_trim(0.48, "body_dark", 0.52)
			_door_lines(0.95, 0.74)
			sph("CreamSkull", 0.24, Vector3(0, 0.98, -1.48), "cream", Vector3(0.85, 1.15, 0.55))
			for sx in [-0.12, 0.12]:
				sph("BlackEyeSocket", 0.055, Vector3(sx, 1.04, -1.62), "black", Vector3(1, 1, 0.5))
			for i in 5:
				box("ChromeGrilleBar", Vector3(0.08, 0.3, 0.05), Vector3(-0.36 + float(i) * 0.18, 0.68, -1.4), "steel")
			_mirrors(1.4, -0.8, 0.86, "chrome")
			_exhausts(1.44, 0.34, 0.48)
		"bumper_tank":
			cyl("AccentBarrel", 0.09, 0.12, 1.15, Vector3(0, 1.48, -0.75), "dark_steel", Vector3(90, 0, 0))
			box("ChassisMiniTurret", Vector3(0.55, 0.34, 0.7), Vector3(0, 1.88, 0.55), "body")
			cyl("TrimMiniBarrel", 0.05, 0.06, 0.6, Vector3(0, 1.92, 0.05), "dark_steel", Vector3(90, 0, 0))
			for sx in [-0.72, 0.72]:
				box("AccentStripe", Vector3(0.05, 0.5, 0.18), Vector3(sx, 0.92, -0.55), "accent", Vector3(0, 0, sx * 22.0))
				box("AccentStripe", Vector3(0.05, 0.5, 0.18), Vector3(sx, 0.92, 0.75), "accent", Vector3(0, 0, sx * 22.0))
		"chonk_crusher":
			sph("ChassisBelly", 0.72, Vector3(0, 1.02, -0.25), "body", Vector3(1.02, 0.9, 1.35))
			box("GlassWindshield", Vector3(0.62, 0.34, 0.07), Vector3(0, 1.92, -0.28), "glass_light", Vector3(-14, 0, 0))
			sph("AccentRoofLight", 0.1, Vector3(0, 2.28, 0.1), "glow_accent")
			for sx in [-0.82, 0.82]:
				bar("AccentRollBar", Vector3(sx, 1.3, -0.75), Vector3(sx, 2.0, 0.1), 0.055, "accent")
				bar("AccentRollBar", Vector3(sx, 2.0, 0.1), Vector3(sx, 1.3, 0.95), 0.055, "accent")
		"brick_rammer":
			for ix in 3:
				for iy in 3:
					box("ChassisBrick", Vector3(0.46, 0.34, 0.06), Vector3(-0.5 + float(ix) * 0.5, 0.62 + float(iy) * 0.38, 1.45), "body_dark" if (ix + iy) % 2 == 0 else "body")
			for sx in [-0.77, 0.77]:
				for i in 4:
					box("SteelPlate", Vector3(0.05, 0.4, 0.52), Vector3(sx, 0.62, -0.85 + float(i) * 0.62), "steel")
					sph("ChromeRivet", 0.04, Vector3(sx * 1.02, 1.42, -0.85 + float(i) * 0.62), "chrome")
			prism("SteelRamFace", Vector3(1.3, 1.25, 0.28), Vector3(0, 0.78, -1.95), "steel", Vector3(0, 0, 0))
			cone("SteelRamSpike", 0.16, 0.5, Vector3(0, 0.78, -2.25), "dark_steel", Vector3(-90, 0, 0))
		"tin_dozer":
			box("AccentBladeCurve", Vector3(1.95, 0.3, 0.3), Vector3(0, 0.28, -1.62), "body", Vector3(-24, 0, 0))
			for i in 8:
				sph("SteelBolt", 0.045, Vector3(-0.84 + float(i) * 0.24, 0.88, -1.66), "steel")
			for sx in [-0.62, 0.62]:
				bar("SteelStackBend", Vector3(sx, 2.32, 1.15), Vector3(sx, 2.48, 1.32), 0.075, "steel")
				box("TrimVent", Vector3(0.05, 0.3, 0.6), Vector3(sx * 1.08, 1.05, 0.15), "trim")
			box("GlassCabFront", Vector3(0.95, 0.55, 0.07), Vector3(0, 1.78, 0.0), "glass_light", Vector3(-8, 0, 0))
		"mega_block":
			for sx in [-0.74, 0.74]:
				box("ChassisBlockSide", Vector3(0.05, 0.5, 1.1), Vector3(sx, 0.68, -0.65), "body_dark")
				box("AccentBlockSide", Vector3(0.05, 0.44, 0.9), Vector3(sx * 0.82, 1.22, 0.45), "accent_dark")
			box("GlassWindshield", Vector3(0.9, 0.4, 0.07), Vector3(0, 1.66, 0.05), "glass_light", Vector3(-18, 0, 0))
			for sx in [-0.45, 0.45]:
				box("HeadlightBlock", Vector3(0.34, 0.22, 0.08), Vector3(sx, 0.78, -1.31), "head")
		"anvil_kart":
			box("GoldTopPlate", Vector3(1.3, 0.09, 1.95), Vector3(0, 1.31, 0.1), "gold")
			box("BlackHardyHole", Vector3(0.22, 0.05, 0.22), Vector3(0.35, 1.37, 0.75), "black")
			for i in 7:
				sph("GoldScallop", 0.07, Vector3(-0.55 + float(i) * 0.18, 0.16, -0.62), "gold", Vector3(1, 0.7, 0.6))
				sph("GoldScallop", 0.07, Vector3(-0.55 + float(i) * 0.18, 1.24, -0.88), "gold", Vector3(1, 0.7, 0.6))
			sph("GlassDomeTop", 0.3, Vector3(0, 1.52, 0.45), "glass_light", Vector3(1, 0.75, 1.15))
		"basher_bot":
			for sx in [-0.72, 0.72]:
				sph("AccentShoulder", 0.24, Vector3(sx, 1.08, -0.25), "body")
				sph("AccentElbow", 0.19, Vector3(sx * 1.55, 0.72, -0.45), "body")
			box("TrimGrille", Vector3(0.8, 0.3, 0.08), Vector3(0, 0.58, -1.13), "trim")
			for i in 4:
				box("ChromeGrilleBar", Vector3(0.72, 0.045, 0.04), Vector3(0, 0.48 + float(i) * 0.08, -1.18), "chrome")
			_arch_trim(0.46, "trim", 0.48)
		"spring_bean":
			# Seat scoop, face, cyan wave stripes, taller chrome springs.
			sph("PinkSeatScoop", 0.48, Vector3(0, 1.48, 0.62), "pink_soft", Vector3(0.95, 0.72, 1.05))
			sph("TrimSeatHole", 0.36, Vector3(0, 1.62, 0.62), "body_dark", Vector3(0.9, 0.55, 1.0))
			for sx in [-0.48, 0.48]:
				cyl("AccentEyeRing", 0.13, 0.13, 0.06, Vector3(sx, 1.22, -1.08), "accent", Vector3(90, 0, 0))
				sph("HeadlightEye", 0.09, Vector3(sx, 1.22, -1.13), "head", Vector3(1, 1, 0.5))
				box("AccentWave", Vector3(0.05, 0.12, 1.5), Vector3(sx * 1.52, 1.02, 0.15), "accent", Vector3(6, 0, 0))
				box("AccentWave", Vector3(0.05, 0.09, 1.3), Vector3(sx * 1.52, 0.82, 0.25), "accent", Vector3(-5, 0, 0))
			box("TrimSmile", Vector3(0.26, 0.045, 0.05), Vector3(0, 1.02, -1.18), "trim", Vector3(0, 0, -8))
		"spin_top":
			for i in 4:
				cyl("AccentTier", 0.92 - float(i) * 0.17, 1.0 - float(i) * 0.17, 0.16, Vector3(0, 1.18 + float(i) * 0.17, 0), "accent" if i % 2 == 0 else "body", Vector3.ZERO, 36)
			cone("GlassSpike", 0.17, 0.5, Vector3(0, 2.02, 0), "glass_light")
			for sx in [-1.05, 1.05]:
				cone("AccentFin", 0.16, 0.5, Vector3(sx, 1.05, 0.25), "body", Vector3(0, 0, sx * -95.0))
		"bounce_beetle":
			sph("ChassisFace", 0.42, Vector3(0, 0.86, -1.02), "body", Vector3(1.05, 0.95, 0.9))
			for sx in [-0.24, 0.24]:
				sph("WhiteEye", 0.16, Vector3(sx, 0.98, -1.34), "white", Vector3(1, 1.15, 0.55))
				sph("TrimPupil", 0.085, Vector3(sx, 0.98, -1.46), "black", Vector3(1, 1.15, 0.5))
				sph("WhiteGlint", 0.03, Vector3(sx - 0.03, 1.05, -1.52), "white")
			box("TrimSmile", Vector3(0.22, 0.04, 0.05), Vector3(0, 0.72, -1.42), "trim", Vector3(0, 0, 8))
			for sx in [-0.55, 0.55]:
				box("AccentWingRib", Vector3(0.5, 0.05, 1.25), Vector3(sx, 0.62, 0.95), "body_dark", Vector3(10, sx * 12.0, 0))
		"flipster":
			for sx in [-0.62, 0.62]:
				torus("AccentArch", 0.68, 0.76, Vector3(sx, 1.02, 0.25), "accent", Vector3(0, 90, 0))
				box("AccentSideBlade", Vector3(0.05, 0.3, 1.15), Vector3(sx * 1.08, 0.52, 0.35), "accent", Vector3(0, sx * 8.0, 0))
				box("HeadlightBlade", Vector3(0.32, 0.08, 0.42), Vector3(sx * 0.85, 0.66, -1.72), "glass_light", Vector3(0, sx * 22.0, 0))
			box("AccentHoodPanel", Vector3(0.62, 0.07, 0.95), Vector3(0, 0.82, -1.05), "accent", Vector3(-7, 0, 0))
			box("TrimSeat", Vector3(0.85, 0.55, 0.85), Vector3(0, 0.82, 0.42), "dark_steel")
			box("SpoilerRampLip", Vector3(1.45, 0.12, 0.18), Vector3(0, 1.72, 1.78), "accent", Vector3(-32, 0, 0))
		"yoyo_dash":
			for sx in [-0.80, 0.80]:
				torus("AccentRimRing", 0.62, 0.72, Vector3(sx, 0.82, 0), "accent", Vector3(0, 90, 0))
				cyl("ChassisCup", 0.55, 0.68, 0.14, Vector3(sx * 1.06, 0.82, 0), "body_dark", Vector3(0, 0, 90), 32)
			cyl("AccentHub", 0.34, 0.34, 1.0, Vector3(0, 0.82, 0), "accent", Vector3(0, 0, 90), 24)
		"popup_van":
			_arch_trim(0.46, "accent", 0.5)
			box("GlassWindshieldBig", Vector3(1.15, 0.62, 0.07), Vector3(0, 1.16, -1.30), "glass_light", Vector3(-6, 0, 0))
			for sx in [-0.55, 0.55]:
				cyl("AccentHeadRing", 0.17, 0.17, 0.07, Vector3(sx, 0.78, -1.31), "accent", Vector3(90, 0, 0))
			box("AccentBumper", Vector3(1.5, 0.18, 0.16), Vector3(0, 0.38, -1.34), "accent")
			box("CreamTentWindow", Vector3(0.75, 0.42, 0.06), Vector3(-0.35, 1.78, -0.42), "glass_light", Vector3(-18, 18, 0))
			box("AccentRoofLip", Vector3(1.42, 0.09, 1.85), Vector3(0, 2.16, 0.3), "body", Vector3(-7, 0, 0))
			_mirrors(1.18, -1.05, 0.88, "accent")
		"jester_zip":
			# Bigger curved points: segmented arcs ending in bells, diamond hood.
			var arcs := [[-0.85, 2.05, 0.95], [0.0, 2.45, 0.75], [0.85, 2.05, 0.95]]
			for i in 3:
				var a: Array = arcs[i]
				var tip := Vector3(float(a[0]), float(a[1]), float(a[2]))
				var mid := Vector3(tip.x * 0.72, tip.y + 0.28, tip.z - 0.35)
				bar("ChassisPointArc", Vector3(tip.x * 0.4, 1.5, 0.4), mid, 0.16, "body" if i != 1 else "accent")
				bar("ChassisPointArc", mid, tip, 0.13, "accent" if i != 1 else "body")
				sph("GoldBellBig", 0.17, tip + Vector3(0, -0.1, 0.08), "gold")
			for ix in 3:
				for iz in 3:
					box("AccentDiamondHood", Vector3(0.3, 0.05, 0.3), Vector3(-0.38 + float(ix) * 0.38, 1.02 - float(iz) * 0.1, -0.95 + float(iz) * 0.38), "accent", Vector3(-18, 45, 0))
			torus("AccentCollarRing", 0.52, 0.62, Vector3(0, 1.42, 0.35), "accent", Vector3(90, 0, 0))
