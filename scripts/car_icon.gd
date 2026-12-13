class_name CarIcon
extends TextureRect

## Garage/shop icon rendered from the actual procedural 3D car model,
## so every car's icon shows its own distinct design exactly as in game.

const CarModels := preload("res://scripts/car_models.gd")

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
	_viewport.size = Vector2i(384, 256)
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
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	world.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	world.add_child(sun)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-3, 2.5, -3)
	fill.light_energy = 0.7
	fill.omni_range = 12.0
	world.add_child(fill)

	# Soft ground disc so the car sits on something.
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.85
	disc.bottom_radius = 1.95
	disc.height = 0.08
	ground.mesh = disc
	ground.position = Vector3(0, -0.04, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.16, 0.18, 0.30, 0.9)
	gm.roughness = 0.6
	ground.material_override = gm
	world.add_child(ground)

	var mats := CarModels.make_materials(car_data)
	var built: Dictionary = CarModels.build(car_data, mats)
	var car_root := Node3D.new()
	car_root.rotation_degrees = Vector3(0, 24, 0)
	world.add_child(car_root)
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
	cam.fov = 38.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(3.6, 2.3, -4.6), Vector3(0, 0.72, 0), Vector3.UP)
	cam.current = true


func _ready() -> void:
	# Render a few frames, then freeze: 30 live viewports would be wasteful.
	for i in 4:
		await get_tree().process_frame
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
