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

const WHEEL_SPORT_SCENE := "res://assets/models/toy_car_wheel.glb"
const WHEEL_OFFROAD_SCENE := "res://assets/models/toy_car_wheel_offroad.glb"

static var _scene_cache: Dictionary = {}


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
	trail_id: String = "none"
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
		var built: Dictionary = CarModels.build(car_data, mats)
		var root_node := built.get("root") as Node3D
		if root_node != null:
			for c in car_body_root.get_children():
				if c.name != "CosmeticTopper" and c.name != "CosmeticTrail" and c.name != "ContactAO":
					car_body_root.remove_child(c)
					c.queue_free()
			car_body_root.add_child(root_node)
			car_body_root.set_meta("applied_car", build_key)
			car_body_root.set_meta("wheel_style", str(built.get("wheel_style", "sport")))
			car_body_root.set_meta("wheel_scale", float(built.get("wheel_scale", 1.0)))
		else:
			var target_body_path: String = str(ARCHETYPE_BODY_SCENES.get(arch, ARCHETYPE_BODY_SCENES["Speedster"]))
			var packed := _get_packed(target_body_path)
			if packed:
				for c in car_body_root.get_children():
					if c.name != "CosmeticTopper" and c.name != "CosmeticTrail" and c.name != "ContactAO":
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

	# Determine colors
	var body_hex := str(car_data.get("body", "#F0242E"))
	if paint_override != "default" and paint_override != "":
		for p in GameState.cosmetics_catalog.get("paints", []):
			if str(p["id"]) == paint_override and str(p.get("color", "")) != "":
				body_hex = str(p["color"])
				break

	var body_col := Color.from_string(body_hex, Color(0.94, 0.14, 0.18))
	var accent_col := Color.from_string(str(car_data.get("accent", "#FFC714")), Color(1.0, 0.78, 0.08))
	var wheel_col := Color.from_string(str(car_data.get("wheel", "#FFE040")), Color(1.0, 0.85, 0.2))

	# Subtle per-car scale variation on top of distinct archetype silhouettes
	var sc_arr: Array = car_data.get("scale", [1.0, 1.0, 1.0])
	if sc_arr.size() >= 3:
		var sx := lerpf(1.0, float(sc_arr[0]), 0.45)
		var sy := lerpf(1.0, float(sc_arr[1]), 0.45)
		var sz := lerpf(1.0, float(sc_arr[2]), 0.45)
		car_body_root.scale = Vector3(sx, sy, sz)

	# Glossy automotive clearcoat & metallic-flake PBR materials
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

	# Realistic tinted automotive glass with crisp sky/environment reflections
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

	# Apply materials to body meshes by semantic prefix (legacy GLB fallback only;
	# procedural models already carry their final materials)
	var _legacy: Array[MeshInstance3D] = []
	if car_body_root.get_node_or_null("ProceduralBody") == null:
		_legacy = _all_mesh_children(car_body_root)
	for child in _legacy:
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

	# Apply materials to wheels (legacy GLB wheels only)
	for w in (wheel_nodes if car_body_root.get_node_or_null("ProceduralBody") == null else []):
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

	# Grounded soft contact AO shadow under the car chassis
	var old_ao := car_body_root.get_node_or_null("ContactAO")
	if old_ao == null:
		var ao_mesh := MeshInstance3D.new()
		ao_mesh.name = "ContactAO"
		var qm := PlaneMesh.new()
		qm.size = Vector2(2.45, 3.85)
		ao_mesh.mesh = qm
		ao_mesh.position = Vector3(0.0, -0.32, 0.0)
		ao_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ao_mat := StandardMaterial3D.new()
		ao_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ao_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ao_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		ao_mat.albedo_texture = PBR.get_contact_ao_texture()
		ao_mat.render_priority = -1
		ao_mesh.material_override = ao_mat
		car_body_root.add_child(ao_mesh)

	# Attach 3D Toy Topper cosmetic
	var old_topper := car_body_root.get_node_or_null("CosmeticTopper")
	if old_topper:
		old_topper.queue_free()
	if topper_id != "none" and topper_id != "":
		var topper := _build_topper(topper_id)
		topper.name = "CosmeticTopper"
		topper.position.y = 1.38 if arch == "Off-Roader" else (1.26 if arch == "Brawler" else 1.20)
		car_body_root.add_child(topper)

	# Attach 3D Trail cosmetic
	var old_trail := car_body_root.get_node_or_null("CosmeticTrail")
	if old_trail:
		old_trail.queue_free()
	if trail_id != "none" and trail_id != "":
		var trail := _build_trail(trail_id)
		trail.name = "CosmeticTrail"
		car_body_root.add_child(trail)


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
				eye.mesh = sp
				eye.material_override = white_m
				eye.position = Vector3(sx, 0.14, -0.18)
				holder.add_child(eye)

				var pupil := MeshInstance3D.new()
				var psp := SphereMesh.new()
				psp.radius = 0.09
				psp.height = 0.18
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
			base.mesh = c
			base.position = Vector3(0, 0.16, 0.06)
			base.material_override = gold
			holder.add_child(base)

	return holder


static func _build_trail(trail_id: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.position = Vector3(0.0, 0.30, 1.38)
	p.amount = 22
	p.lifetime = 0.45
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.1, 1)
	pm.spread = 18.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0, 0.4, 0)
	pm.scale_min = 0.18
	pm.scale_max = 0.36
	p.process_material = pm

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
	p.draw_pass_1 = sp
	return p
