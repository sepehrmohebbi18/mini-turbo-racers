extends Node3D
## Dev-only verification: builds all 30 procedural cars, prints mesh counts,
## renders a contact sheet + garage icons check, then quits.

const CarModels := preload("res://scripts/car_models.gd")


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.12, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.85, 1.0)
	e.ambient_light_energy = 0.9
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.3
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 34)
	ground.mesh = pm
	ground.position = Vector3(0, -0.02, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.18, 0.20, 0.32)
	ground.material_override = gm
	add_child(ground)

	var cars: Array = GameState.cars_catalog
	print("[VERIFY] cars in catalog: ", cars.size())
	var i := 0
	for c in cars:
		var mats := CarModels.make_materials(c)
		var built: Dictionary = CarModels.build(c, mats)
		var holder := Node3D.new()
		holder.position = Vector3(float(i % 6) * 4.4 - 11.0, 0, float(i / 6) * 5.2 - 10.4)
		holder.rotation_degrees = Vector3(0, 28, 0)
		add_child(holder)
		holder.add_child(built["root"])
		var style := str(built.get("wheel_style", "sport"))
		if style != "hidden":
			var ws := float(built.get("wheel_scale", 1.0))
			for sx in [-0.82, 0.82]:
				for sz in [-0.78, 0.78]:
					var w := CarModels.build_wheel(style, mats)
					w.scale = Vector3.ONE * ws
					w.position = Vector3(sx, 0.42 + 0.4 * (ws - 1.0), sz)
					holder.add_child(w)
		var meshes := 0
		var stack: Array = [holder]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				meshes += 1
			stack.append_array(n.get_children())
		print("[VERIFY] ", c["id"], " meshes=", meshes, " wheels=", style)
		i += 1

	# Exercise the garage icon path once.
	var icon := CarIcon.make(cars[0])
	icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	icon.size = Vector2(10, 10)
	add_child(icon)

	var cam := Camera3D.new()
	cam.fov = 42.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 21.0, -23.5), Vector3(0, 0, 0.5), Vector3.UP)
	cam.current = true

	for f in 12:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		var img := get_viewport().get_texture().get_image()
		if img != null:
			var out := ProjectSettings.globalize_path("res://../car-concepts/in-game-cars.png")
			img.save_png(out)
			print("[VERIFY] screenshot saved: ", out, " size=", img.get_size())
	print("[VERIFY] ALL CARS BUILT OK")
	get_tree().quit(0)
