class_name CarVisuals
extends RefCounted

const PBR := preload("res://scripts/pbr_material_factory.gd")
const CarModels := preload("res://scripts/car_models.gd")

const ARCHETYPE_BODY_SCENES := {
	"Speedster": "res://assets/models/car_speedster.glb",
	"Off-Roader": "res://assets/models/car_offroader.glb",
	"Brawler": "res://assets/models/car_brawler.glb",
	"Trickster": "res://assets/models/car_trickster.glb",
}

## Blender GLB cars (tools/model_cars.py + model_sample.py for Flash):
## id -> [glb path, uniform scale, y offset, topper height]. The GLBs are
## lightened (body joined by material, no textures) and carry named
## WheelFL/FR/RL/RR nodes with axle-centre pivots that spin in game.
## Flash Buggy keeps its carved-wheel build (joined opt GLB, no pivots).
const BLENDER_CARS := {
	"flash_buggy": ["res://assets/models/flash_buggy_real_opt.glb", 0.82, 0.02, 1.72],
	"turbo_zip": ["res://assets/models/turbo_zip_blender.glb", 0.80, 0.02, 1.92],
	"comet_mini": ["res://assets/models/comet_mini_blender.glb", 0.82, 0.02, 2.08],
	"neon_dart": ["res://assets/models/neon_dart_blender.glb", 0.82, 0.02, 2.02],
	"hyper_streak": ["res://assets/models/hyper_streak_blender.glb", 0.85, 0.02, 1.62],
	"laser_coupe": ["res://assets/models/laser_coupe_blender.glb", 0.84, 0.02, 1.52],
}

const WHEEL_SPORT_SCENE := "res://assets/models/toy_car_wheel.glb"
const WHEEL_OFFROAD_SCENE := "res://assets/models/toy_car_wheel_offroad.glb"

static var _scene_cache: Dictionary = {}
static var _ao_mesh: PlaneMesh = null
static var _ao_mat: StandardMaterial3D = null
static var _flash_mats: Dictionary = {}
static var _flash_geo_cache: Dictionary = {}
static var _blender_mats: Dictionary = {}


## Rotates the Flash Buggy's carved GLB wheels. The GLB wheelbase does
## not match the physics wheel nodes, so the carved pivots live on the
## body and spin from the car's actual world velocity (forward speed /
## wheel radius), which works identically for player, rivals, garage
## and menu (stationary = still). Inner class so no extra script file.
class WheelSpinner:
	extends Node3D
	var pivots: Array = [] # [[pivot Node3D, radius float], ...]
	var _prev_pos := Vector3.ZERO
	var _has_prev := false

	func _process(delta: float) -> void:
		if delta <= 0.0 or pivots.is_empty():
			return
		var pos := global_position
		if _has_prev:
			var step := pos - _prev_pos
			# Ignore teleports/respawns; clamp to sane arcade speeds.
			if step.length() < 3.0:
				# Parent GLB instance is rotated PI about Y, so local
				# +Z (GLB nose) is the car's forward direction.
				var fwd := global_transform.basis.z.normalized()
				var speed := clampf(step.dot(fwd) / delta, -42.0, 42.0)
				if absf(speed) > 0.02:
					for p in pivots:
						(p[0] as Node3D).rotation.x += speed / float(p[1]) * delta
		_prev_pos = pos
		_has_prev = true


static func _get_packed(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		if ResourceLoader.exists(path):
			_scene_cache[path] = load(path)
		else:
			_scene_cache[path] = null
	return _scene_cache[path] as PackedScene


static func apply_car_appearance(
	car_body_root: Node3D,
	wheel_nodes: Array,
	car_data: Dictionary,
	paint_override: String = "default",
	topper_id: String = "none",
	trail_id: String = "none",
	hero_lights: bool = false,
	skip_light_rig: bool = false
) -> void:
	if car_body_root == null or car_data.is_empty():
		return

	var arch := str(car_data.get("archetype", "Speedster"))
	var car_id := str(car_data.get("id", ""))
	var build_key := car_id + "|" + paint_override
	var mats := CarModels.make_materials(car_data, paint_override)

	# Build the approved per-car procedural model (30 distinct silhouettes).
	# Falls back to the archetype GLB only if the builder returns nothing.
	if str(car_body_root.get_meta("applied_car", "")) != build_key:
		var glb_applied := false
		# Free-route real models: Blender GLB cars (Flash Buggy + 5 more).
		if BLENDER_CARS.has(car_id):
			var inst_glb := make_blender_car(car_id, paint_override)
			if inst_glb:
				for c in car_body_root.get_children():
					if c.name != "CosmeticTopper" and c.name != "CosmeticTrail" and c.name != "ContactAO" and c.name != "CarLightRig":
						car_body_root.remove_child(c); c.queue_free()
				car_body_root.add_child(inst_glb)
				car_body_root.set_meta("applied_car", build_key)
				car_body_root.set_meta("wheel_style", "hidden")
				car_body_root.set_meta("wheel_scale", 1.0)
				glb_applied = true
		var built: Dictionary = {} if glb_applied else CarModels.build(car_data, mats)
		var root_node := built.get("root") as Node3D
		if root_node != null:
			for c in car_body_root.get_children():
				if c.name != "CosmeticTopper" and c.name != "CosmeticTrail" and c.name != "ContactAO" and c.name != "CarLightRig":
					car_body_root.remove_child(c)
					c.queue_free()
			car_body_root.add_child(root_node)
			car_body_root.set_meta("applied_car", build_key)
			car_body_root.set_meta("wheel_style", str(built.get("wheel_style", "sport")))
			car_body_root.set_meta("wheel_scale", float(built.get("wheel_scale", 1.0)))
		elif not glb_applied:
			var target_body_path: String = str(ARCHETYPE_BODY_SCENES.get(arch, ARCHETYPE_BODY_SCENES["Speedster"]))
			var packed := _get_packed(target_body_path)
			if packed:
				for c in car_body_root.get_children():
					if c.name != "CosmeticTopper" and c.name != "CosmeticTrail" and c.name != "ContactAO" and c.name != "CarLightRig":
						c.queue_free()
				var inst := packed.instantiate() as Node3D
				if inst:
					inst.name = "ArchetypeBody"
					car_body_root.add_child(inst)
				car_body_root.set_meta("applied_car", build_key)
				car_body_root.set_meta("wheel_style", "offroad" if (arch == "Off-Roader" or arch == "Brawler") else "sport")
				car_body_root.set_meta("wheel_scale", 1.0)

	# Procedural wheels per design; tracked/disc cars hide the wheel meshes
	# (physics wheel nodes stay untouched).
	var wheel_style := str(car_body_root.get_meta("wheel_style", "sport"))
	var wheel_scale := float(car_body_root.get_meta("wheel_scale", 1.0))
	for w in wheel_nodes:
		if w is Node3D:
			w.visible = wheel_style != "hidden"
			if str(w.get_meta("wheel_kind", "")) != build_key:
				for c in w.get_children():
					w.remove_child(c)
					c.queue_free()
				if wheel_style != "hidden":
					var w_inst := CarModels.build_wheel(wheel_style, mats)
					w_inst.scale = Vector3.ONE * wheel_scale
					# Keep the tire contact patch on the ground when scaled.
					w_inst.position.y = 0.4 * (wheel_scale - 1.0)
					w.add_child(w_inst)
				w.set_meta("wheel_kind", build_key)

	# Legacy GLB fallback only; procedural models already carry their cached materials
	if car_body_root.get_node_or_null("ProceduralBody") == null and car_body_root.get_node_or_null("RealModelBody") == null:
		var body_hex := str(car_data.get("body", "#F0242E"))
		if paint_override != "default" and paint_override != "":
			for p in GameState.cosmetics_catalog.get("paints", []):
				if str(p["id"]) == paint_override and str(p.get("color", "")) != "":
					body_hex = str(p["color"])
					break

		var body_col := Color.from_string(body_hex, Color(0.94, 0.14, 0.18))
		var accent_col := Color.from_string(str(car_data.get("accent", "#FFC714")), Color(1.0, 0.78, 0.08))
		var wheel_col := Color.from_string(str(car_data.get("wheel", "#FFE040")), Color(1.0, 0.85, 0.2))

		var mat_body := StandardMaterial3D.new()
		mat_body.albedo_color = body_col
		mat_body.roughness = 0.11
		mat_body.metallic = 0.65 if paint_override == "gold_trophy" else 0.32
		mat_body.clearcoat_enabled = true
		mat_body.clearcoat = 1.0
		mat_body.clearcoat_roughness = 0.035
		mat_body.rim_enabled = true
		mat_body.rim = 0.22
		mat_body.rim_tint = 0.45

		var mat_accent := StandardMaterial3D.new()
		mat_accent.albedo_color = accent_col
		mat_accent.roughness = 0.14
		mat_accent.metallic = 0.24
		mat_accent.clearcoat_enabled = true
		mat_accent.clearcoat = 0.88
		mat_accent.clearcoat_roughness = 0.05

		var mat_glass := StandardMaterial3D.new()
		mat_glass.albedo_color = Color(0.03, 0.06, 0.11, 1.0)
		mat_glass.roughness = 0.02
		mat_glass.metallic = 0.82
		mat_glass.clearcoat_enabled = true
		mat_glass.clearcoat = 1.0
		mat_glass.clearcoat_roughness = 0.01
		mat_glass.rim_enabled = true
		mat_glass.rim = 0.42
		mat_glass.rim_tint = 0.70

		var mat_trim := StandardMaterial3D.new()
		mat_trim.albedo_color = Color(0.09, 0.10, 0.13)
		mat_trim.roughness = 0.42
		mat_trim.metallic = 0.18
		mat_trim.normal_enabled = true
		mat_trim.normal_texture = PBR.get_carbon_weave_normal()
		mat_trim.normal_scale = 0.55
		mat_trim.uv1_scale = Vector3(8.0, 8.0, 8.0)

		var mat_chrome := StandardMaterial3D.new()
		mat_chrome.albedo_color = Color(0.90, 0.93, 0.98)
		mat_chrome.metallic = 0.94
		mat_chrome.roughness = 0.08
		mat_chrome.clearcoat_enabled = true
		mat_chrome.clearcoat = 0.50

		var mat_headlight := StandardMaterial3D.new()
		mat_headlight.albedo_color = Color(1.0, 0.98, 0.90)
		mat_headlight.roughness = 0.05
		mat_headlight.metallic = 0.2
		mat_headlight.emission_enabled = true
		mat_headlight.emission = Color(1.0, 0.95, 0.82)
		mat_headlight.emission_energy_multiplier = 2.1

		var mat_taillight := StandardMaterial3D.new()
		mat_taillight.albedo_color = Color(0.95, 0.06, 0.06)
		mat_taillight.roughness = 0.06
		mat_taillight.emission_enabled = true
		mat_taillight.emission = Color(1.0, 0.08, 0.06)
		mat_taillight.emission_energy_multiplier = 1.85

		var mat_tire := StandardMaterial3D.new()
		mat_tire.albedo_color = Color(0.075, 0.08, 0.09)
		mat_tire.roughness = 0.74
		mat_tire.metallic = 0.02
		mat_tire.normal_enabled = true
		mat_tire.normal_texture = PBR.get_tire_tread_normal()
		mat_tire.normal_scale = 0.90
		mat_tire.uv1_scale = Vector3(3.0, 3.0, 3.0)

		var mat_rim := StandardMaterial3D.new()
		mat_rim.albedo_color = wheel_col
		mat_rim.roughness = 0.14
		mat_rim.metallic = 0.86
		mat_rim.clearcoat_enabled = true
		mat_rim.clearcoat = 0.72
		mat_rim.clearcoat_roughness = 0.05

		var mat_brake := StandardMaterial3D.new()
		mat_brake.albedo_color = Color(0.76, 0.12, 0.10)
		mat_brake.roughness = 0.24
		mat_brake.metallic = 0.72
		mat_brake.clearcoat_enabled = true
		mat_brake.clearcoat = 0.50

		for child in _all_mesh_children(car_body_root):
			var n := child.name
			if n.begins_with("Chassis") or n.begins_with("Roof") or n.begins_with("Fender") or (n.begins_with("Hood") and not n.begins_with("HoodStripe")):
				child.set_surface_override_material(0, mat_body)
			elif n.begins_with("Spoiler") or n.begins_with("Bumper") or n.begins_with("Stripe") or n.begins_with("Accent") or n.begins_with("HoodStripe") or n.begins_with("FrontBumper") or n.begins_with("RearBumper"):
				child.set_surface_override_material(0, mat_accent)
			elif n.begins_with("Glass"):
				child.set_surface_override_material(0, mat_glass)
			elif n.begins_with("Trim") or n.begins_with("Grille"):
				child.set_surface_override_material(0, mat_trim)
			elif n.begins_with("Chrome") or n.begins_with("Exhaust"):
				child.set_surface_override_material(0, mat_chrome)
			elif n.begins_with("Headlight"):
				child.set_surface_override_material(0, mat_headlight)
			elif n.begins_with("Taillight"):
				child.set_surface_override_material(0, mat_taillight)

		for w in wheel_nodes:
			if w is Node3D:
				for m in _all_mesh_children(w):
					if m.name.begins_with("Rim"):
						m.set_surface_override_material(0, mat_rim)
					elif m.name.begins_with("Chrome"):
						m.set_surface_override_material(0, mat_chrome)
					elif m.name.begins_with("Tire"):
						m.set_surface_override_material(0, mat_tire)
					elif m.name.begins_with("Brake"):
						m.set_surface_override_material(0, mat_brake)
					elif m.name.begins_with("Trim"):
						m.set_surface_override_material(0, mat_trim)

	# Subtle per-car scale variation on top of distinct archetype silhouettes
	var sc_arr: Array = car_data.get("scale", [1.0, 1.0, 1.0])
	if sc_arr.size() >= 3:
		var sx := lerpf(1.0, float(sc_arr[0]), 0.45)
		var sy := lerpf(1.0, float(sc_arr[1]), 0.45)
		var sz := lerpf(1.0, float(sc_arr[2]), 0.45)
		car_body_root.scale = Vector3(sx, sy, sz)

	# Grounded soft contact AO shadow under the car chassis (cached mesh + material)
	var old_ao := car_body_root.get_node_or_null("ContactAO")
	if old_ao == null:
		if _ao_mesh == null:
			_ao_mesh = PlaneMesh.new()
			_ao_mesh.size = Vector2(2.45, 3.85)
		if _ao_mat == null:
			_ao_mat = StandardMaterial3D.new()
			_ao_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_ao_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_ao_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			_ao_mat.albedo_texture = PBR.get_contact_ao_texture()
			_ao_mat.render_priority = -1
		var ao_mesh := MeshInstance3D.new()
		ao_mesh.name = "ContactAO"
		ao_mesh.mesh = _ao_mesh
		ao_mesh.position = Vector3(0.0, -0.32, 0.0)
		ao_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ao_mesh.material_override = _ao_mat
		car_body_root.add_child(ao_mesh)

	# Attach 3D Toy Topper cosmetic
	var old_topper := car_body_root.get_node_or_null("CosmeticTopper")
	if old_topper:
		car_body_root.remove_child(old_topper)
		old_topper.queue_free()
	if topper_id != "none" and topper_id != "":
		var topper := _build_topper(topper_id)
		topper.name = "CosmeticTopper"
		topper.position.y = float(BLENDER_CARS[car_id][3]) if BLENDER_CARS.has(car_id) else (1.38 if arch == "Off-Roader" else (1.26 if arch == "Brawler" else 1.20))
		car_body_root.add_child(topper)

	# Attach 3D Trail cosmetic
	var old_trail := car_body_root.get_node_or_null("CosmeticTrail")
	if old_trail:
		car_body_root.remove_child(old_trail)
		old_trail.queue_free()
	if trail_id != "none" and trail_id != "":
		var trail := _build_trail(trail_id)
		trail.name = "CosmeticTrail"
		car_body_root.add_child(trail)

	# Per-car lighting rig (skipped on WebGL2 mobile to avoid multi-light shader stalls).
	if skip_light_rig or OS.has_feature("web"):
		var old_rig := car_body_root.get_node_or_null("CarLightRig")
		if old_rig:
			car_body_root.remove_child(old_rig)
			old_rig.queue_free()
	else:
		_attach_light_rig(car_body_root, car_data, hero_lights)


static func is_blender_car(car_id: String) -> bool:
	return BLENDER_CARS.has(car_id)


## Build a ready-to-show Blender GLB car: scaled/rotated instance with
## polished materials and a WheelSpinner driving its named wheel pivots
## (Flash Buggy: carved pivots). Used by apply_car_appearance (player,
## rivals, menu, garage showcase) and by CarIcon (garage thumbnails),
## so every surface shows the same model. Null if the GLB is missing.
static func make_blender_car(car_id: String, paint_override: String = "default") -> Node3D:
	if not BLENDER_CARS.has(car_id):
		return null
	var spec: Array = BLENDER_CARS[car_id]
	var glb_path := str(spec[0])
	if car_id == "flash_buggy" and not ResourceLoader.exists(glb_path):
		glb_path = "res://assets/models/flash_buggy_real.glb"
	var packed := _get_packed(glb_path)
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	inst.name = "RealModelBody"
	inst.scale = Vector3.ONE * float(spec[1])
	inst.position.y = float(spec[2])
	inst.rotation.y = PI # GLB nose is +Z; car forward is -Z
	if car_id == "flash_buggy":
		_build_flash_buggy(inst) # polish + carve rotating wheels
	else:
		_polish_blender_car(inst, _paint_override_color(paint_override))
		_attach_wheel_spinner(inst)
	return inst


static func _paint_override_color(paint_override: String) -> Color:
	if paint_override != "default" and paint_override != "":
		for p in GameState.cosmetics_catalog.get("paints", []):
			if str(p["id"]) == paint_override and str(p.get("color", "")) != "":
				return Color.from_string(str(p["color"]), Color.TRANSPARENT)
	return Color.TRANSPARENT


## Spin the GLB's named wheel nodes (axle-centre pivots from Blender).
## Radius comes from each wheel mesh AABB, so big rear / thin / slick
## wheels all roll at their true rate.
static func _attach_wheel_spinner(inst: Node3D) -> void:
	var spinner := WheelSpinner.new()
	spinner.name = "WheelSpinner"
	inst.add_child(spinner)
	for wheel_name in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var pivot := inst.get_node_or_null(wheel_name) as Node3D
		if pivot == null:
			push_warning("[CarVisuals] Blender car missing wheel node " + wheel_name)
			continue
		var radius := 0.5
		var mi := pivot as MeshInstance3D
		if mi != null and mi.mesh != null:
			var aabb := mi.get_aabb()
			radius = maxf(aabb.size.y, aabb.size.z) * 0.5
		spinner.pivots.append([pivot, radius])


## Same material family as the Flash Buggy polish, generic over the
## shared Blender material names; albedo/emission hues come from the
## GLB, so each car keeps its concept colours. A paint cosmetic
## recolours only the main Paint surfaces.
static func _blender_mat(orig: Material, paint: Color) -> Material:
	if orig == null:
		return null
	var key := orig.resource_name + "|" + (orig as StandardMaterial3D).albedo_color.to_html() if orig is StandardMaterial3D else orig.resource_name
	if orig.resource_name == "Paint" and paint.a > 0.0:
		key += "|paint:" + paint.to_html()
	if _blender_mats.has(key):
		return _blender_mats[key]
	var m: StandardMaterial3D
	if orig is StandardMaterial3D:
		m = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		m = StandardMaterial3D.new()
	match orig.resource_name:
		"Paint", "PaintAccent", "White":
			if orig.resource_name == "Paint" and paint.a > 0.0:
				m.albedo_color = paint
			m.metallic = 0.08
			m.roughness = 0.28
			m.roughness_texture = PBR.get_wet_puddle_roughness()
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.06
			m.rim_enabled = true
			m.rim = 0.45
			m.rim_tint = 0.65
		"PaintDark", "PaintFacet":
			m.metallic = 0.35
			m.roughness = 0.34
			m.clearcoat_enabled = true
			m.clearcoat = 0.7
			m.clearcoat_roughness = 0.10
			m.rim_enabled = true
			m.rim = 0.5
			m.rim_tint = 0.6
		"Chrome":
			m.albedo_color = Color(0.56, 0.60, 0.67)
			m.metallic = 0.62
			m.roughness = 0.24
			m.rim_enabled = true
			m.rim = 0.45
			m.rim_tint = 0.6
		"Gold":
			m.metallic = 0.55
			m.roughness = 0.30
			m.clearcoat_enabled = true
			m.clearcoat = 0.6
			m.rim_enabled = true
			m.rim = 0.4
			m.rim_tint = 0.6
		"Steel":
			m.albedo_color = Color(0.48, 0.52, 0.60)
			m.metallic = 0.60
			m.roughness = 0.46
			m.albedo_texture = null
			m.metallic_texture = null
			m.roughness_texture = null
			m.normal_enabled = false
			m.normal_texture = null
		"DarkMetal":
			m.albedo_color = Color(0.24, 0.27, 0.34)
			m.metallic = 0.55
			m.roughness = 0.38
			m.rim_enabled = true
			m.rim = 0.45
			m.rim_tint = 0.6
		"Headlamp":
			m.albedo_color = Color(1.0, 0.92, 0.74)
			m.roughness = 0.08
			m.emission_enabled = true
			m.emission = Color(1.0, 0.80, 0.46)
			m.emission_energy_multiplier = 4.2
		"Tail":
			m.albedo_color = Color(0.75, 0.03, 0.04)
			m.roughness = 0.12
			m.clearcoat_enabled = true
			m.clearcoat = 0.8
			m.emission_enabled = true
			m.emission = Color(1.0, 0.06, 0.07)
			m.emission_energy_multiplier = 3.6
		"Neon":
			m.roughness = 0.25
			m.clearcoat_enabled = true
			m.clearcoat = 0.8
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 3.2
		"Seat":
			m.roughness = 0.88
			m.metallic = 0.0
		"Whitewall":
			m.roughness = 0.52
			m.metallic = 0.0
			m.clearcoat_enabled = true
			m.clearcoat = 0.35
			m.clearcoat_roughness = 0.15
		"Rubber":
			m.albedo_color = Color(0.075, 0.078, 0.09)
			m.roughness = 0.82
			m.metallic = 0.0
			m.normal_enabled = true
			m.normal_texture = PBR.get_tire_tread_normal()
			m.normal_scale = 0.85
			m.uv1_scale = Vector3(6.0, 2.0, 1.0)
		"Glass":
			var tint := m.albedo_color
			m.albedo_color = Color(tint.r, tint.g, tint.b, 0.42)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.85
			m.roughness = 0.06
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.03
			m.emission_enabled = true
			m.emission = Color(tint.r, tint.g, tint.b)
			m.emission_energy_multiplier = 0.38
	_blender_mats[key] = _optimize_mat_for_web(m)
	return _blender_mats[key]


static func _optimize_mat_for_web(m: StandardMaterial3D) -> StandardMaterial3D:
	if OS.has_feature("web"):
		# WebGL2 Compatibility compiles massive multi-second FXC/mobile shaders per Clearcoat+Rim+Normal+Tex variant.
		# Keep glossy wet-paint sheen via low roughness + metallic_specular while collapsing shader variants.
		if m.clearcoat_enabled:
			m.roughness = minf(m.roughness, 0.18)
			m.metallic_specular = maxf(m.metallic_specular, 0.68)
		m.clearcoat_enabled = false
		m.rim_enabled = false
		m.roughness_texture = null
		m.metallic_texture = null
		m.normal_enabled = false
		m.normal_texture = null
		if m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


static func _polish_blender_car(root: Node3D, paint: Color) -> void:
	for mi in _all_mesh_children(root):
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var orig := mi.mesh.surface_get_material(s)
			if orig != null:
				mi.set_surface_override_material(s, _blender_mat(orig, paint))


## Cheap shadowless lighting rig carried by every car: headlight spot(s)
## pooling on the road ahead, red tail glow, warm key + accent-tinted
## rim omnis so paint/cage/glass read from the chase cam at night, plus
## a cool fill for the hero car (player / menu / garage, one car only).
## Rivals get the lean version (1 spot, no fill): 4 lights vs hero 6,
## all short-range, no shadows, no extra draw calls. Dimmed on bright
## tracks so daylight is never washed out.
static func _attach_light_rig(car_body_root: Node3D, car_data: Dictionary, hero: bool) -> void:
	var old := car_body_root.get_node_or_null("CarLightRig")
	if old:
		car_body_root.remove_child(old)
		old.queue_free()
	var night := GameState.selected_track_id in ["neon", "volcano"]
	var rig := 1.0 if night else 0.35 # key/rim/fill strength
	var lamp := 1.0 if night else 0.45 # head/tail lamp strength
	var accent_col := Color.from_string(str(car_data.get("accent", "#FFC714")), Color(1.0, 0.78, 0.08))
	var lights := Node3D.new()
	lights.name = "CarLightRig"
	car_body_root.add_child(lights)

	var spot_xs := [-0.49, 0.49] if hero else [0.0]
	for sx in spot_xs:
		var spot := SpotLight3D.new()
		spot.position = Vector3(sx, 0.72, -1.62)
		spot.rotation.x = -0.12 # pool centre lands ~6 m ahead
		spot.light_color = Color(1.0, 0.84, 0.58)
		spot.light_energy = (30.0 if hero else 18.0) * lamp
		spot.light_specular = 0.65 # wet-asphalt streak
		spot.spot_range = 30.0 if night else 17.0
		spot.spot_angle = 33.0 if hero else 39.0
		spot.spot_attenuation = 0.85
		spot.shadow_enabled = false
		lights.add_child(spot)

	var tail := OmniLight3D.new()
	tail.position = Vector3(0.0, 0.74, 2.05)
	tail.light_color = Color(1.0, 0.10, 0.10)
	tail.light_energy = 0.95 * lamp
	tail.omni_range = 4.0
	tail.omni_attenuation = 1.3
	tail.shadow_enabled = false
	lights.add_child(tail)

	# Key: warm, high rear-left (chase-cam side) — main paint lift.
	# Rim: accent-tinted, low rear-right — coloured edge on body/wheels.
	# Fill (hero only): cool, front-above — hood/side readability in 3/4.
	var omni_specs := [
		[Vector3(-2.6, 3.4, 2.4), Color(1.0, 0.88, 0.72), 2.2, 9.0],
		[Vector3(2.8, 1.9, 3.0), accent_col.lightened(0.35), 1.7, 8.0],
	]
	if hero:
		omni_specs.append([Vector3(0.0, 2.6, -3.4), Color(0.75, 0.85, 1.0), 0.9, 8.0])
	for spec in omni_specs:
		var omni := OmniLight3D.new()
		omni.position = spec[0]
		omni.light_color = spec[1]
		omni.light_energy = float(spec[2]) * rig
		omni.omni_range = float(spec[3])
		omni.omni_attenuation = 1.45
		omni.shadow_enabled = false
		lights.add_child(omni)


# --- Flash Buggy (Blender GLB) material polish -------------------------------
# The joined GLB carries 12 named materials; swap each surface to a cached,
# richer PBR variant (clearcoat paint, tread-normal rubber, emissive lamps,
# see-through glass so seats/harness/cage read). Textures (Steel) preserved
# by duplicating the imported material before tweaking.
static func _flash_mat(orig: Material) -> Material:
	if orig == null:
		return null
	var key := orig.resource_name
	if _flash_mats.has(key):
		return _flash_mats[key]
	var m: StandardMaterial3D
	if orig is StandardMaterial3D:
		m = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		m = StandardMaterial3D.new()
	match key:
		"PaintYellow":
			m.albedo_color = Color(1.0, 0.66, 0.05)
			m.metallic = 0.08
			m.roughness = 0.28
			m.roughness_texture = PBR.get_wet_puddle_roughness() # subtle wear/dirt variation
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.06
			m.rim_enabled = true
			m.rim = 0.45
			m.rim_tint = 0.65
		"PaintBlack":
			m.albedo_color = Color(0.10, 0.115, 0.16)
			m.metallic = 0.35
			m.roughness = 0.32
			m.clearcoat_enabled = true
			m.clearcoat = 0.7
			m.clearcoat_roughness = 0.10
			m.rim_enabled = true
			m.rim = 0.5
			m.rim_tint = 0.6
		"Red":
			m.albedo_color = Color(0.88, 0.05, 0.06)
			m.metallic = 0.12
			m.roughness = 0.20
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.05
		"DarkMetal":
			m.albedo_color = Color(0.24, 0.27, 0.34)
			m.metallic = 0.55
			m.roughness = 0.38
			m.rim_enabled = true
			m.rim = 0.45
			m.rim_tint = 0.6
		"Chrome":
			m.albedo_color = Color(0.38, 0.42, 0.50)
			m.metallic = 0.75
			m.roughness = 0.28
		"Gold":
			m.metallic = 0.55
			m.roughness = 0.30
			m.clearcoat_enabled = true
			m.clearcoat = 0.6
			m.rim_enabled = true
			m.rim = 0.4
			m.rim_tint = 0.6
		"Steel":
			m.albedo_color = Color(0.48, 0.52, 0.60)
			m.metallic = 0.60
			m.roughness = 0.46
			m.albedo_texture = null
			m.metallic_texture = null
			m.roughness_texture = null
			m.normal_enabled = false
			m.normal_texture = null
		"Headlamp":
			m.albedo_color = Color(1.0, 0.92, 0.74)
			m.roughness = 0.08
			m.emission_enabled = true
			m.emission = Color(1.0, 0.80, 0.46)
			m.emission_energy_multiplier = 4.2
		"Tail":
			m.albedo_color = Color(0.75, 0.03, 0.04)
			m.roughness = 0.12
			m.clearcoat_enabled = true
			m.clearcoat = 0.8
			m.emission_enabled = true
			m.emission = Color(1.0, 0.06, 0.07)
			m.emission_energy_multiplier = 3.6
		"Seat":
			m.albedo_color = Color(0.11, 0.12, 0.19)
			m.roughness = 0.86
			m.metallic = 0.0
		"Gauge":
			m.emission_enabled = true
			m.emission = Color(0.20, 0.75, 1.0)
			m.emission_energy_multiplier = 1.7
		"Rubber":
			m.albedo_color = Color(0.075, 0.078, 0.09)
			m.roughness = 0.82
			m.metallic = 0.0
			m.normal_enabled = true
			m.normal_texture = PBR.get_tire_tread_normal()
			m.normal_scale = 0.85
			m.uv1_scale = Vector3(6.0, 2.0, 1.0)
		"Glass":
			m.albedo_color = Color(0.17, 0.33, 0.53, 0.38)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.85
			m.roughness = 0.06
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.03
			m.emission_enabled = true
			m.emission = Color(0.10, 0.28, 0.50)
			m.emission_energy_multiplier = 0.38
	_flash_mats[key] = _optimize_mat_for_web(m)
	return _flash_mats[key]


static func _polish_flash_buggy(root: Node3D) -> void:
	for mi in _all_mesh_children(root):
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var orig := mi.mesh.surface_get_material(s)
			if orig != null:
				mi.set_surface_override_material(s, _flash_mat(orig))


# Flash Buggy GLB wheel geometry (GLB local space, nose +Z): the joined
# mesh merges tires/paddles/spokes/hubs into the Rubber/Chrome/Steel/Red
# surfaces, so wheels are carved back out by triangle centroid: material
# in the wheel set, |x| outboard of the suspension coils, and radial
# distance to an axle centre within the tire radius. Centres/radii come
# from the un-joined source model (front r=0.50, rear r=0.57).
const _FLASH_WHEELS := [
	[Vector3(-1.02, 0.49, 1.38), 0.50], # front left (GLB space)
	[Vector3(1.02, 0.49, 1.38), 0.50], # front right
	[Vector3(-1.02, 0.56, -1.32), 0.57], # rear left
	[Vector3(1.02, 0.56, -1.32), 0.57], # rear right
]
const _FLASH_WHEEL_MATS := ["Rubber", "Chrome", "Steel", "Red"]


static func _flash_acc() -> Dictionary:
	return {
		"verts": PackedVector3Array(), "normals": PackedVector3Array(),
		"tangents": PackedFloat32Array(), "uvs": PackedVector2Array(),
		"indices": PackedInt32Array(), "remap": {},
	}


## Append one triangle (3 source vertex indices of one source mesh) to a
## bucket accumulator, remapping vertices so the result stays indexed.
static func _flash_push_tri(acc: Dictionary, src_id: int, tri: Array, xf: Transform3D,
		nbasis: Basis, offset: Vector3, arr: Array) -> void:
	var src_v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var src_t: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
	var src_uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var remap: Dictionary = acc["remap"]
	var verts: PackedVector3Array = acc["verts"]
	var normals: PackedVector3Array = acc["normals"]
	var tangents: PackedFloat32Array = acc["tangents"]
	var uvs: PackedVector2Array = acc["uvs"]
	var indices: PackedInt32Array = acc["indices"]
	for vi in tri:
		var key := (src_id << 20) | int(vi)
		if not remap.has(key):
			remap[key] = verts.size()
			verts.append(xf * src_v[vi] - offset)
			normals.append((nbasis * src_n[vi]).normalized())
			if src_t.size() >= (vi + 1) * 4:
				var t := (xf.basis * Vector3(src_t[vi * 4], src_t[vi * 4 + 1], src_t[vi * 4 + 2])).normalized()
				tangents.append(t.x)
				tangents.append(t.y)
				tangents.append(t.z)
				tangents.append(src_t[vi * 4 + 3])
			else:
				tangents.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
			uvs.append(src_uv[vi] if vi < src_uv.size() else Vector2.ZERO)
		indices.append(int(remap[key]))
	acc["verts"] = verts
	acc["normals"] = normals
	acc["tangents"] = tangents
	acc["uvs"] = uvs
	acc["indices"] = indices
	acc["remap"] = remap


static func _flash_bucket_mesh(buckets: Dictionary) -> Dictionary:
	# buckets: mat_name -> accumulator. Returns {mesh, mat_names, tris}.
	var mesh := ArrayMesh.new()
	var names: Array = []
	var tris := 0
	for mat_name in buckets:
		var acc: Dictionary = buckets[mat_name]
		if (acc["indices"] as PackedInt32Array).is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = acc["verts"]
		arrays[Mesh.ARRAY_NORMAL] = acc["normals"]
		arrays[Mesh.ARRAY_TANGENT] = acc["tangents"]
		arrays[Mesh.ARRAY_TEX_UV] = acc["uvs"]
		arrays[Mesh.ARRAY_INDEX] = acc["indices"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		names.append(mat_name)
		tris += (acc["indices"] as PackedInt32Array).size() / 3
	return {"mesh": mesh, "mat_names": names, "tris": tris}


## Build the Flash Buggy from its GLB instance: polished materials, body
## as one merged mesh, and the four wheels carved into pivots that
## actually rotate (WheelSpinner). Geometry is carved once and cached;
## later instances reuse it. Falls back to the plain polished GLB if
## the carve ever finds no wheel triangles (model changed upstream).
static func _build_flash_buggy(inst: Node3D) -> void:
	if _flash_geo_cache.is_empty():
		var body_buckets: Dictionary = {}
		var wheel_buckets: Array = [{}, {}, {}, {}]
		var src_id := 0
		for c in inst.get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			src_id += 1
			var xf := mi.transform
			var nbasis := xf.basis.inverse().transposed()
			for s in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var mat_name := orig.resource_name if orig != null else "PaintBlack"
				_flash_mat(orig) # populate polished-material cache
				var arr := mi.mesh.surface_get_arrays(s)
				var src_v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var src_i: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				var tri_count := src_i.size() / 3 if src_i != null and not src_i.is_empty() else src_v.size() / 3
				for t in range(tri_count):
					var tri := [src_i[t * 3], src_i[t * 3 + 1], src_i[t * 3 + 2]] if src_i != null and not src_i.is_empty() else [t * 3, t * 3 + 1, t * 3 + 2]
					var centroid := (xf * src_v[tri[0]] + xf * src_v[tri[1]] + xf * src_v[tri[2]]) / 3.0
					var wheel_idx := -1
					if mat_name in _FLASH_WHEEL_MATS and absf(centroid.x) > 0.86:
						for wi in range(_FLASH_WHEELS.size()):
							var centre: Vector3 = _FLASH_WHEELS[wi][0]
							if signf(centroid.x) != signf(centre.x):
								continue
							var radial := Vector2(centroid.y - centre.y, centroid.z - centre.z).length()
							if radial < float(_FLASH_WHEELS[wi][1]) + 0.045:
								wheel_idx = wi
								break
					if wheel_idx >= 0:
						var wb: Dictionary = wheel_buckets[wheel_idx]
						if not wb.has(mat_name):
							wb[mat_name] = _flash_acc()
						_flash_push_tri(wb[mat_name], src_id, tri, xf, nbasis, _FLASH_WHEELS[wheel_idx][0], arr)
					else:
						if not body_buckets.has(mat_name):
							body_buckets[mat_name] = _flash_acc()
						_flash_push_tri(body_buckets[mat_name], src_id, tri, xf, nbasis, Vector3.ZERO, arr)
		var wheels: Array = []
		var carved_tris := 0
		for wi in range(4):
			var w := _flash_bucket_mesh(wheel_buckets[wi])
			w["centre"] = _FLASH_WHEELS[wi][0]
			w["radius"] = _FLASH_WHEELS[wi][1]
			wheels.append(w)
			carved_tris += int(w["tris"])
		var body := _flash_bucket_mesh(body_buckets)
		if carved_tris == 0 or int(body["tris"]) == 0:
			push_warning("[CarVisuals] Flash Buggy wheel carve found nothing; using plain GLB")
			_polish_flash_buggy(inst)
			return
		_flash_geo_cache = {"body": body, "wheels": wheels}
		print("[CarVisuals] Flash Buggy: body ", body["tris"], " tris / ", (body["mat_names"] as Array).size(),
			" surfaces, wheels carved ", carved_tris, " tris into 4 rotating pivots")

	for c in inst.get_children():
		inst.remove_child(c)
		c.queue_free()
	var body_geo: Dictionary = _flash_geo_cache["body"]
	var body_mi := MeshInstance3D.new()
	body_mi.name = "MergedFlashBody"
	body_mi.mesh = body_geo["mesh"]
	for s in range((body_geo["mat_names"] as Array).size()):
		body_mi.set_surface_override_material(s, _flash_mats[body_geo["mat_names"][s]])
	inst.add_child(body_mi)
	var spinner := WheelSpinner.new()
	spinner.name = "WheelSpinner"
	inst.add_child(spinner)
	# Names in car space (GLB instance is rotated PI, flipping x/z).
	var wheel_names := ["WheelFR", "WheelFL", "WheelRR", "WheelRL"]
	for wi in range(4):
		var w: Dictionary = (_flash_geo_cache["wheels"] as Array)[wi]
		var pivot := Node3D.new()
		pivot.name = wheel_names[wi]
		pivot.position = w["centre"]
		var wmi := MeshInstance3D.new()
		wmi.name = "CarvedWheel"
		wmi.mesh = w["mesh"]
		for s in range((w["mat_names"] as Array).size()):
			wmi.set_surface_override_material(s, _flash_mats[w["mat_names"][s]])
		pivot.add_child(wmi)
		spinner.add_child(pivot)
		spinner.pivots.append([pivot, float(w["radius"])])


static func _all_mesh_children(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in root.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_all_mesh_children(c))
	return out


static func _build_topper(topper_id: String) -> Node3D:
	var holder := Node3D.new()
	holder.position = Vector3(0.0, 1.24, -0.05)

	match topper_id:
		"googly_eyes":
			var white_m := StandardMaterial3D.new()
			white_m.albedo_color = Color(1, 1, 1)
			white_m.roughness = 0.15
			var black_m := StandardMaterial3D.new()
			black_m.albedo_color = Color(0.05, 0.05, 0.08)
			for sx in [-0.26, 0.26]:
				var eye := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.18
				sp.height = 0.36
				sp.radial_segments = 18
				sp.rings = 12
				eye.mesh = sp
				eye.material_override = white_m
				eye.position = Vector3(sx, 0.14, -0.18)
				holder.add_child(eye)

				var pupil := MeshInstance3D.new()
				var psp := SphereMesh.new()
				psp.radius = 0.09
				psp.height = 0.18
				psp.radial_segments = 18
				psp.rings = 12
				pupil.mesh = psp
				pupil.material_override = black_m
				pupil.position = Vector3(sx, 0.14, -0.32)
				holder.add_child(pupil)

		"spring_antenna":
			var stem := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.035
			cyl.bottom_radius = 0.05
			cyl.height = 0.80
			cyl.radial_segments = 10
			stem.mesh = cyl
			stem.position = Vector3(0, 0.38, 0.22)
			var m1 := StandardMaterial3D.new()
			m1.albedo_color = Color(0.85, 0.88, 0.92)
			m1.metallic = 0.7
			stem.material_override = m1
			holder.add_child(stem)

			var ball := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.16
			sp.height = 0.32
			sp.radial_segments = 18
			sp.rings = 12
			ball.mesh = sp
			ball.position = Vector3(0, 0.80, 0.22)
			var m2 := StandardMaterial3D.new()
			m2.albedo_color = Color(1.0, 0.28, 0.75)
			m2.emission_enabled = true
			m2.emission = Color(1.0, 0.25, 0.7)
			m2.emission_energy_multiplier = 0.9
			ball.material_override = m2
			holder.add_child(ball)

		"propeller_hat":
			var dome := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.30
			sp.height = 0.34
			sp.radial_segments = 18
			sp.rings = 12
			dome.mesh = sp
			dome.position = Vector3(0, 0.10, 0.08)
			var dm := StandardMaterial3D.new()
			dm.albedo_color = Color(0.18, 0.65, 1.0)
			dome.material_override = dm
			holder.add_child(dome)

			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.90, 0.05, 0.16)
			blade.mesh = bm
			blade.position = Vector3(0, 0.32, 0.08)
			var ym := StandardMaterial3D.new()
			ym.albedo_color = Color(1.0, 0.84, 0.12)
			blade.material_override = ym
			holder.add_child(blade)

		"toy_crown":
			var gold := StandardMaterial3D.new()
			gold.albedo_color = Color(1.0, 0.80, 0.14)
			gold.metallic = 0.78
			gold.roughness = 0.16
			var base := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.34
			c.bottom_radius = 0.28
			c.height = 0.30
			c.radial_segments = 18
			base.mesh = c
			base.position = Vector3(0, 0.16, 0.06)
			base.material_override = gold
			holder.add_child(base)

	return holder


static func _build_trail(trail_id: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = Vector3(0.0, 0.30, 1.38)
	p.amount = 18
	p.lifetime = 0.45
	p.direction = Vector3(0, 0.1, 1)
	p.spread = 18.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.36
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match trail_id:
		"rainbow":
			mat.albedo_color = Color(1.0, 0.35, 0.85)
			mat.emission_enabled = true
			mat.emission = Color(0.35, 0.92, 1.0)
			mat.emission_energy_multiplier = 1.6
		"stars":
			mat.albedo_color = Color(1.0, 0.90, 0.20)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.85, 0.15)
			mat.emission_energy_multiplier = 1.8
		"bubbles":
			mat.albedo_color = Color(0.65, 0.92, 1.0, 0.75)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var sp := SphereMesh.new()
	sp.radius = 0.18
	sp.height = 0.36
	sp.radial_segments = 8
	sp.rings = 6
	sp.material = mat
	p.mesh = sp
	return p
