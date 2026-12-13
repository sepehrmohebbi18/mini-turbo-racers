class_name CarIcon
extends TextureRect

## Garage/shop icon rendered from the actual procedural 3D car model,
## baked once per car through a single pooled SubViewport and cached as an ImageTexture.

const CarModels := preload("res://scripts/car_models.gd")

static var _icon_cache: Dictionary = {} # car_id -> ImageTexture
static var _queue: Array[Dictionary] = [] # [{icon, data}]
static var _baker: _IconBaker = null

var _car_data: Dictionary = {}


static func make(car_data: Dictionary) -> CarIcon:
	var icon := CarIcon.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon._car_data = car_data
	var cid := str(car_data.get("id", ""))
	if _icon_cache.has(cid):
		icon.texture = _icon_cache[cid] as Texture2D
	return icon


static func clear_cache() -> void:
	_icon_cache.clear()


func _ready() -> void:
	var cid := str(_car_data.get("id", ""))
	if _icon_cache.has(cid):
		texture = _icon_cache[cid] as Texture2D
		return
	if _car_data.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		return
	_queue.append({"icon": self, "data": _car_data})
	if _baker == null or not is_instance_valid(_baker):
		_baker = _IconBaker.new()
		get_tree().root.add_child(_baker)


class _IconBaker extends Node:
	var _vp: SubViewport
	var _car_holder: Node3D
	var _running: bool = false

	func _ready() -> void:
		_build_studio()
		_process_queue()

	func _build_studio() -> void:
		_vp = SubViewport.new()
		_vp.size = Vector2i(256, 170)
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.msaa_3d = Viewport.MSAA_2X
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_vp)

		var world := Node3D.new()
		_vp.add_child(world)

		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.78, 0.84, 1.0)
		e.ambient_light_energy = 0.95
		e.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.environment = e
		world.add_child(env)

		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-48, -35, 0)
		sun.light_energy = 1.35
		sun.shadow_enabled = false
		world.add_child(sun)

		var fill := OmniLight3D.new()
		fill.position = Vector3(-3, 2.5, -3)
		fill.light_energy = 0.7
		fill.omni_range = 12.0
		fill.shadow_enabled = false
		world.add_child(fill)

		var ground := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 1.85
		disc.bottom_radius = 1.95
		disc.height = 0.08
		disc.radial_segments = 20
		ground.mesh = disc
		ground.position = Vector3(0, -0.04, 0)
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.16, 0.18, 0.30, 0.9)
		gm.roughness = 0.6
		ground.material_override = gm
		world.add_child(ground)

		_car_holder = Node3D.new()
		_car_holder.rotation_degrees = Vector3(0, 24, 0)
		world.add_child(_car_holder)

		var cam := Camera3D.new()
		cam.fov = 38.0
		world.add_child(cam)
		cam.look_at_from_position(Vector3(3.6, 2.3, -4.6), Vector3(0, 0.72, 0), Vector3.UP)
		cam.current = true

	func _process_queue() -> void:
		if _running:
			return
		_running = true
		while not CarIcon._queue.is_empty():
			if not is_inside_tree():
				break
			var item: Dictionary = CarIcon._queue.pop_front()
			var icon := item.get("icon") as CarIcon
			var data: Dictionary = item.get("data", {})
			var cid := str(data.get("id", ""))
			if cid == "":
				continue
			if CarIcon._icon_cache.has(cid):
				if is_instance_valid(icon):
					icon.texture = CarIcon._icon_cache[cid] as Texture2D
				continue
			if not is_instance_valid(icon):
				continue

			for c in _car_holder.get_children():
				_car_holder.remove_child(c)
				c.queue_free()

			var mats := CarModels.make_materials(data)
			var built: Dictionary = CarModels.build(data, mats)
			_car_holder.add_child(built["root"])
			var style := str(built.get("wheel_style", "sport"))
			if style != "hidden":
				var ws := float(built.get("wheel_scale", 1.0))
				for sx: float in [-0.82, 0.82]:
					for sz: float in [-0.78, 0.78]:
						var w := CarModels.build_wheel(style, mats)
						w.scale = Vector3.ONE * ws
						w.position = Vector3(sx, 0.42 + 0.4 * (ws - 1.0), sz)
						_car_holder.add_child(w)

			_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			await get_tree().process_frame
			await get_tree().process_frame

			if is_instance_valid(_vp):
				var img := _vp.get_texture().get_image()
				if img != null and not img.is_empty():
					var tex := ImageTexture.create_from_image(img)
					CarIcon._icon_cache[cid] = tex
					if is_instance_valid(icon):
						icon.texture = tex

		_running = false
		CarIcon._baker = null
		queue_free()
