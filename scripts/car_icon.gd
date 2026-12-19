class_name CarIcon
extends TextureRect

## Garage/shop icon rendered from the actual procedural 3D car model,
## so every car's icon shows its own distinct design exactly as in game.

const CarModels := preload("res://scripts/car_models.gd")
const CarVisuals := preload("res://scripts/car_visuals.gd")

var _viewport: SubViewport


static func make(car_data: Dictionary) -> CarIcon:
	var icon := CarIcon.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon._build(car_data)
	return icon


func _build(car_data: Dictionary) -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(720, 440)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	texture = _viewport.get_texture()

	var world := Node3D.new()
	_viewport.add_child(world)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.82, 1.0)
	e.ambient_light_energy = 1.15
	e.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	world.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	world.add_child(sun)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-3, 2.5, -3)
	fill.light_energy = 1.0
	fill.light_color = Color(0.75, 0.88, 1.0)
	fill.omni_range = 12.0
	world.add_child(fill)

	# Soft ground disc so the car sits on something.
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.05
	disc.bottom_radius = 2.18
	disc.height = 0.08
	ground.mesh = disc
	ground.position = Vector3(0, -0.04, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.10, 0.13, 0.28, 0.98)
	gm.roughness = 0.16
	gm.metallic = 0.45
	gm.clearcoat_enabled = true
	gm.clearcoat = 0.8
	ground.material_override = gm
	world.add_child(ground)

	var body_col := Color.from_string(str(car_data.get("body", "#F0242E")), Color(0.94, 0.14, 0.18))
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.96
	torus.outer_radius = 2.14
	torus.rings = 48
	torus.ring_segments = 8
	ring.mesh = torus
	ring.position = Vector3(0, 0.02, 0)
	ring.scale = Vector3(1, 0.35, 1)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = body_col.lightened(0.25)
	rm.emission_enabled = true
	rm.emission = body_col
	rm.emission_energy_multiplier = 0.9
	ring.material_override = rm
	world.add_child(ring)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(3.2, 2.2, 3.4)
	rim_light.light_color = body_col.lightened(0.45)
	rim_light.light_energy = 1.35
	rim_light.omni_range = 11.0
	world.add_child(rim_light)

	# Glossy studio backdrop glow behind the car.
	var glow_disc := MeshInstance3D.new()
	var gd := CylinderMesh.new()
	gd.top_radius = 2.5
	gd.bottom_radius = 2.5
	gd.height = 0.05
	glow_disc.mesh = gd
	glow_disc.position = Vector3(0, 1.45, 2.35)
	glow_disc.rotation_degrees = Vector3(90, 0, 0)
	var gdm := StandardMaterial3D.new()
	gdm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gdm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gdm.albedo_color = Color(body_col.r, body_col.g, body_col.b, 0.20)
	glow_disc.material_override = gdm
	world.add_child(glow_disc)
	for i in 16:
		var seg := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.42, 0.045, 0.3)
		seg.mesh = sb
		var a := TAU * float(i) / 16.0
		seg.position = Vector3(cos(a) * 1.88, 0.045, sin(a) * 1.88)
		seg.rotation_degrees = Vector3(0, -rad_to_deg(a), 0)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.95, 0.95, 0.97) if i % 2 == 0 else Color(0.07, 0.08, 0.12)
		sm.roughness = 0.3
		seg.material_override = sm
		world.add_child(seg)

	var car_root := Node3D.new()
	car_root.rotation_degrees = Vector3(0, 26, 0)
	world.add_child(car_root)

	# Blender GLB cars show their real model (same node the game uses);
	# the rest keep the procedural model + separate wheel meshes.
	var car_id := str(car_data.get("id", ""))
	if CarVisuals.is_blender_car(car_id):
		car_root.scale = Vector3.ONE * 0.92
		var glb_car := CarVisuals.make_blender_car(car_id)
		if glb_car:
			car_root.add_child(glb_car)
	else:
		car_root.scale = Vector3.ONE * 1.04
		var mats := CarModels.make_materials(car_data)
		var built: Dictionary = CarModels.build(car_data, mats)
		car_root.add_child(built["root"])
		var style := str(built.get("wheel_style", "sport"))
		if style != "hidden":
			var ws := float(built.get("wheel_scale", 1.0))
			for sx in [-0.82, 0.82]:
				for sz in [-0.78, 0.78]:
					var w := CarModels.build_wheel(style, mats)
					w.scale = Vector3.ONE * ws
					w.position = Vector3(sx, 0.42 + 0.4 * (ws - 1.0), sz)
					car_root.add_child(w)

	var cam := Camera3D.new()
	cam.fov = 32.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(3.25, 2.05, -4.35), Vector3(0, 0.60, 0), Vector3.UP)
	cam.current = true


func _ready() -> void:
	# Render a few frames, then freeze: 30 live viewports would be wasteful.
	for i in 4:
		await get_tree().process_frame
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
