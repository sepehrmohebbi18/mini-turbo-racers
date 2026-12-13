extends Node3D
## Dev-only: loads every track's race scene, reports detail-prop counts,
## optionally screenshots each track (non-headless), then quits.

const RACE_SCENE := preload("res://scenes/track_race.tscn")


func _ready() -> void:
	var shot_dir := ProjectSettings.globalize_path("res://../map-screenshots")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var only := OS.get_environment("VERIFY_TRACK")
	for t in GameState.tracks_catalog:
		if only != "" and str(t["id"]) != only:
			continue
		var tid := str(t["id"])
		GameState.selected_track_id = tid
		var race := RACE_SCENE.instantiate()
		add_child(race)
		for f in 8:
			await get_tree().process_frame
		var detail := race.find_child("DetailPass_" + tid, true, false)
		var props := 0
		if detail != null:
			props = detail.get_child_count()
		print("[VERIFY-MAP] ", tid, " (", t["name"], ") detail_holders=", props)
		if DisplayServer.get_name() != "headless":
			for f in 4:
				await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			if img != null:
				var out := shot_dir + "/" + tid + ".png"
				img.save_png(out)
				print("[VERIFY-MAP] screenshot ", out)
		remove_child(race)
		race.queue_free()
		for f in 5:
			await get_tree().process_frame
	print("[VERIFY-MAP] ALL TRACKS LOADED")
	get_tree().quit(0)
