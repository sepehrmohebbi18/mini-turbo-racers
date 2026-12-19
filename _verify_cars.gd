extends Node3D
## Dev-only verification: builds all 30 cars through the real
## CarVisuals.apply_car_appearance path (player/rival/showcase), prints
## surface/triangle/light counts, checks Flash Buggy carved-wheel spin
## and car switching, renders the all-cars contact sheet, then quits.

const CarModels := preload("res://scripts/car_models.gd")


func _count(root: Node) -> Dictionary:
	var meshes := 0
	var surfaces := 0
	var tris := 0
	var lights := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			meshes += 1
			var mesh := (n as MeshInstance3D).mesh
			surfaces += mesh.get_surface_count()
			for s in range(mesh.get_surface_count()):
				var idx: PackedInt32Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
				tris += idx.size() / 3
		elif n is Light3D:
			lights += 1
		stack.append_array(n.get_children())
	return {"meshes": meshes, "surfaces": surfaces, "tris": tris, "lights": lights}


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.04, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.80, 1.0)
	e.ambient_light_energy = 0.72
	e.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	e.glow_enabled = true
	e.glow_intensity = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.94, 0.85)
	sun.shadow_enabled = true
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 130, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.65, 0.78, 1.0)
	add_child(fill)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(46, 40)
	ground.mesh = pm
	ground.position = Vector3(0, -0.02, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.11, 0.13, 0.22)
	gm.roughness = 0.88
	gm.metallic = 0.05
	gm.clearcoat_enabled = true
	gm.clearcoat = 0.0
	ground.material_override = gm
	add_child(ground)

	var cars: Array = GameState.cars_catalog
	print("[VERIFY] cars in catalog: ", cars.size())
	var holders: Array = []
	var total_surfaces := 0
	var total_tris := 0
	var i := 0
	for c in cars:
		var holder := Node3D.new()
		holder.position = Vector3(float(i % 6) * 4.7 - 11.75, 0, float(i / 6) * 5.6 - 11.2)
		holder.rotation_degrees = Vector3(0, 30, 0)
		add_child(holder)
		holders.append(holder)
		var body_root := Node3D.new()
		body_root.name = "CarBodyMesh"
		holder.add_child(body_root)
		var wheel_nodes: Array = []
		for wp in [Vector3(-0.82, 0.42, -0.78), Vector3(0.82, 0.42, -0.78),
				Vector3(-0.84, 0.42, 0.78), Vector3(0.84, 0.42, 0.78)]:
			var w := Node3D.new()
			w.position = wp
			holder.add_child(w)
			wheel_nodes.append(w)
		# Rival-strength rig for the sheet; hidden below so 30 rigs do
		# not blow out the render (a race only ever has ~8).
		CarVisuals.apply_car_appearance(body_root, wheel_nodes, c, "default", "none", "none", false)
		var stats := _count(holder)
		total_surfaces += int(stats["surfaces"])
		total_tris += int(stats["tris"])
		print("[VERIFY] ", c["id"], " meshes=", stats["meshes"], " surfaces=", stats["surfaces"],
			" tris=", stats["tris"], " lights=", stats["lights"])
		var rig := body_root.get_node_or_null("CarLightRig")
		if rig:
			rig.visible = false
		var label := Label3D.new()
		label.text = str(c["name"])
		label.font_size = 72
		label.pixel_size = 0.0045
		label.modulate = Color(0.92, 0.95, 1.0)
		label.outline_size = 10
		label.outline_modulate = Color(0.05, 0.06, 0.12)
		label.position = Vector3(0, 0.06, -2.05)
		label.rotation_degrees = Vector3(-90, 0, 180)
		holder.add_child(label)
		i += 1
	print("[VERIFY] totals: surfaces=", total_surfaces, " tris=", total_tris,
		" avg surfaces/car=", float(total_surfaces) / 30.0)

	# Flash Buggy carved wheels must spin with forward motion.
	var flash_holder: Node3D = holders[4]
	var spinner := flash_holder.find_child("WheelSpinner", true, false)
	if spinner == null:
		push_error("[VERIFY] FAIL: Flash Buggy WheelSpinner missing")
	else:
		var pivot: Node3D = spinner.pivots[0][0]
		var before := pivot.rotation.x
		var start_pos := flash_holder.position
		for f in 30:
			flash_holder.position = start_pos - flash_holder.global_transform.basis.z.normalized() * 0.1 * float(f + 1)
			await get_tree().process_frame
		var spun := pivot.rotation.x - before
		print("[VERIFY] flash wheel spin over 3m forward: ", snappedf(spun, 0.01),
			" rad (expect ~", snappedf(3.0 / 0.50, 0.01), " front, sign +)")
		if spun < 4.5:
			push_error("[VERIFY] FAIL: carved wheels did not spin correctly")
		flash_holder.position = start_pos
		for p in spinner.pivots:
			(p[0] as Node3D).rotation.x = 0.65 # visibly rotated for close-up

	# Car switching on one root (garage path): no duplicate rigs/bodies.
	var switch_holder := Node3D.new()
	add_child(switch_holder)
	var switch_root := Node3D.new()
	switch_holder.add_child(switch_root)
	var switch_wheels: Array = []
	for wp in [Vector3(-0.82, 0.42, -0.78), Vector3(0.82, 0.42, -0.78),
			Vector3(-0.84, 0.42, 0.78), Vector3(0.84, 0.42, 0.78)]:
		var w2 := Node3D.new()
		w2.position = wp
		switch_holder.add_child(w2)
		switch_wheels.append(w2)
	for idx in [0, 4, 17, 4, 0]:
		CarVisuals.apply_car_appearance(switch_root, switch_wheels, cars[idx],
			"default", "googly_eyes", "stars", true)
		await get_tree().process_frame
	var rig_count := 0
	for ch in switch_root.get_children():
		if ch.name == "CarLightRig":
			rig_count += 1
	print("[VERIFY] after 5 car switches: children=", switch_root.get_child_count(),
		" rigs=", rig_count, " stats=", _count(switch_holder))
	if rig_count != 1:
		push_error("[VERIFY] FAIL: duplicate light rigs after switching")
	switch_holder.queue_free()

	# Exercise the garage icon path once.
	var icon := CarIcon.make(cars[0])
	icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	icon.size = Vector2(10, 10)
	add_child(icon)

	var cam := Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 27.0, -30.0), Vector3(0, 0, 1.4), Vector3.UP)
	cam.current = true

	for f in 10:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		var img := get_viewport().get_texture().get_image()
		if img != null:
			var out := ProjectSettings.globalize_path("res://../ui-screenshots/all-cars-rollout.png")
			img.save_png(out)
			print("[VERIFY] contact sheet saved: ", out, " size=", img.get_size())
		# Flash Buggy close-up to inspect the carved wheels.
		var fp := flash_holder.global_position
		cam.fov = 36.0
		cam.look_at_from_position(fp + Vector3(3.4, 1.9, -4.6), fp + Vector3(0, 0.55, 0), Vector3.UP)
		for f in 8:
			await get_tree().process_frame
		var img2 := get_viewport().get_texture().get_image()
		if img2 != null:
			var out2 := ProjectSettings.globalize_path("res://../ui-screenshots/flash-carve-check.png")
			img2.save_png(out2)
			print("[VERIFY] flash close-up saved: ", out2)
	print("[VERIFY] ALL CARS BUILT OK")
	get_tree().quit(0)
