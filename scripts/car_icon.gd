class_name CarIcon
extends TextureRect

## Garage/shop icon rendered from the actual 3D car model using a single
## shared studio SubViewport queued 1 car per frame and cached as ImageTexture,
## preventing multi-viewport VRAM/shader stalls on mobile WebGL2.

const CarModels := preload("res://scripts/car_models.gd")
const CarVisuals := preload("res://scripts/car_visuals.gd")

static var _thumb_cache: Dictionary = {} # car_id -> ImageTexture
static var _studio_vp: SubViewport = null
static var _studio_car_root: Node3D = null
static var _queue: Array[Dictionary] = []
static var _worker_busy: bool = false


static func make(car_data: Dictionary) -> CarIcon:
	var icon := CarIcon.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cid := str(car_data.get("id", ""))
	if _thumb_cache.has(cid):
		icon.texture = _thumb_cache[cid] as Texture2D
		return icon
	_queue.append({"icon": icon, "data": car_data})
	icon.tree_entered.connect(_on_icon_entered.bind(icon))
	return icon


static func _on_icon_entered(icon: CarIcon) -> void:
	var tree := icon.get_tree()
	if tree == null:
		return
	if DisplayServer.get_name() == "headless":
		# Build studio viewport once if missing so headless tests exercise the path cleanly
		_ensure_studio(tree)
		_queue.clear()
		return
	if not _worker_busy:
		_worker_busy = true
		_process_queue_async(tree)


static func _ensure_studio(tree: SceneTree) -> void:
	if _studio_vp != null and is_instance_valid(_studio_vp):
		return
	_studio_vp = SubViewport.new()
	_studio_vp.name = "SharedCarIconStudio"
	_studio_vp.size = Vector2i(320, 196)
	_studio_vp.own_world_3d = true
	_studio_vp.transparent_bg = true
	_studio_vp.msaa_3d = Viewport.MSAA_DISABLED
	_studio_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	tree.root.add_child(_studio_vp)

	var world := Node3D.new()
	_studio_vp.add_child(world)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.84, 0.88, 1.0)
	e.ambient_light_energy = 1.25
	e.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	e.glow_enabled = false
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.75
	sun.shadow_enabled = false
	world.add_child(sun)

	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.05
	disc.bottom_radius = 2.18
	disc.height = 0.08
	ground.mesh = disc
	ground.position = Vector3(0, -0.04, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.10, 0.14, 0.28, 0.96)
	gm.roughness = 0.24
	gm.metallic = 0.38
	ground.material_override = gm
	world.add_child(ground)

	_studio_car_root = Node3D.new()
	_studio_car_root.rotation_degrees = Vector3(0, 26, 0)
	world.add_child(_studio_car_root)

	var cam := Camera3D.new()
	cam.fov = 32.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(3.25, 2.05, -4.35), Vector3(0, 0.60, 0), Vector3.UP)
	cam.current = true


static func _process_queue_async(tree: SceneTree) -> void:
	_ensure_studio(tree)
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		var icon := item.get("icon") as CarIcon
		var car_data: Dictionary = item.get("data", {})
		var cid := str(car_data.get("id", ""))
		if _thumb_cache.has(cid):
			if icon != null and is_instance_valid(icon):
				icon.texture = _thumb_cache[cid] as Texture2D
			continue
		if icon == null or not is_instance_valid(icon):
			continue
		for c in _studio_car_root.get_children():
			_studio_car_root.remove_child(c)
			c.queue_free()

		if CarVisuals.is_blender_car(cid):
			_studio_car_root.scale = Vector3.ONE * 0.92
			var glb_car := CarVisuals.make_blender_car(cid)
			if glb_car:
				_studio_car_root.add_child(glb_car)
		else:
			_studio_car_root.scale = Vector3.ONE * 1.04
			var mats := CarModels.make_materials(car_data)
			var built: Dictionary = CarModels.build(car_data, mats)
			if built.get("root") != null:
				_studio_car_root.add_child(built["root"])
			var style := str(built.get("wheel_style", "sport"))
			if style != "hidden":
				var ws := float(built.get("wheel_scale", 1.0))
				for sx in [-0.82, 0.82]:
					for sz in [-0.78, 0.78]:
						var w := CarModels.build_wheel(style, mats)
						w.scale = Vector3.ONE * ws
						w.position = Vector3(sx, 0.42 + 0.4 * (ws - 1.0), sz)
						_studio_car_root.add_child(w)

		_studio_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await tree.process_frame
		await tree.process_frame
		if not is_instance_valid(_studio_vp):
			break
		var img := _studio_vp.get_texture().get_image()
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_thumb_cache[cid] = tex
			if is_instance_valid(icon):
				icon.texture = tex
	_worker_busy = false
