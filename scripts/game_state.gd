extends Node

signal settings_changed
signal profile_changed

const SAVE_KEY := "mini_turbo_racers_profile_v2"
const LOCAL_SAVE_PATH := "user://save_data.json"
const CAPSULE_PRICE := 150
const UPGRADE_COSTS := [80, 160, 280, 450] # Lv1->2, 2->3, 3->4, 4->5

## Settings
var steering_mode: String = "buttons" # "buttons", "joystick", "off"
var auto_accelerate: bool = true
var music_enabled: bool = true
var sfx_enabled: bool = true
var music_volume: float = 0.80
var sfx_volume: float = 0.85
var total_laps: int = 3

## Catalog Data (loaded from data/cars_catalog.json)
var cars_catalog: Array[Dictionary] = []
var cosmetics_catalog: Dictionary = {}
var abilities_catalog: Array[Dictionary] = []
var tracks_catalog: Array[Dictionary] = []
var shop_items: Array[ShopItemDefinition] = []

## Player Progression State
var coins: int = 500
var selected_car_id: String = "flash_buggy"
var selected_track_id: String = "forest"
var game_mode: String = "race_solo" # "race_solo", "race_coop", "race_2v2", "time_trial", "sumo", "boss_finale"
var unlocked_cars: Array[String] = ["flash_buggy"]
var car_upgrades: Dictionary = {} # car_id -> {"engine":1,"tires":1,"suspension":1,"armor":1}
var unlocked_paints: Array[String] = ["default"]
var unlocked_toppers: Array[String] = ["none"]
var unlocked_trails: Array[String] = ["none"]
var equipped_paint: String = "default"
var equipped_topper: String = "none"
var equipped_trail: String = "none"
var ability_levels: Dictionary = {} # ability_id -> int (1..3)
var equipped_abilities: Array[String] = ["", ""] # 2 slots
var best_times: Dictionary = {} # track_id -> float
var best_race_time: float = -1.0
var ghost_recordings: Dictionary = {} # track_id -> Array of [x,y,z,yaw]
var daily_missions: Array[Dictionary] = [
	{"id": "hit_rivals", "title": "Blast 3 Rivals with Power-Ups", "progress": 0.0, "target": 3.0, "reward": 150, "claimed": false},
	{"id": "air_time", "title": "Stay Airborne for 4 Seconds", "progress": 0.0, "target": 4.0, "reward": 120, "claimed": false},
	{"id": "coop_match", "title": "Complete 1 Co-Op or Boss Match", "progress": 0.0, "target": 1.0, "reward": 200, "claimed": false},
]

var _unsub_auto_save: Callable


func _ready() -> void:
	_load_catalog()
	_build_shop_definitions()
	_load_local_fallback()
	_load_platform_save()
	_register_auto_save()


func _exit_tree() -> void:
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()


func _load_catalog() -> void:
	var f := FileAccess.open("res://data/cars_catalog.json", FileAccess.READ)
	if f == null:
		push_error("Failed to open res://data/cars_catalog.json")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var d := parsed as Dictionary
	for c in d.get("cars", []):
		if c is Dictionary:
			cars_catalog.append(c)
	cosmetics_catalog = d.get("cosmetics", {})
	for a in d.get("abilities", []):
		if a is Dictionary:
			abilities_catalog.append(a)
	for t in d.get("tracks", []):
		if t is Dictionary:
			tracks_catalog.append(t)


func _build_shop_definitions() -> void:
	shop_items.clear()
	shop_items.append(ShopItemDefinition.new(
		"toy_capsule", "Mystery Toy Capsule", "capsule", CAPSULE_PRICE, "coins",
		"Pop open a plastic toy capsule for a random Car or Cosmetic!"
	))
	for c in cars_catalog:
		shop_items.append(ShopItemDefinition.new(
			"car_" + str(c["id"]), str(c["name"]), "car", int(c["price"]), "coins",
			str(c["archetype"]) + " toy racer", c
		))
	for p in cosmetics_catalog.get("paints", []):
		shop_items.append(ShopItemDefinition.new(
			"paint_" + str(p["id"]), str(p["name"]), "cosmetic", int(p["price"]), "coins",
			"Glossy body paint", {"slot": "paint", "data": p}
		))
	for tp in cosmetics_catalog.get("toppers", []):
		shop_items.append(ShopItemDefinition.new(
			"topper_" + str(tp["id"]), str(tp["name"]), "cosmetic", int(tp["price"]), "coins",
			"Roof toy accessory", {"slot": "topper", "data": tp}
		))
	for tr in cosmetics_catalog.get("trails", []):
		shop_items.append(ShopItemDefinition.new(
			"trail_" + str(tr["id"]), str(tr["name"]), "cosmetic", int(tr["price"]), "coins",
			"Exhaust trail effect", {"slot": "trail", "data": tr}
		))
	for ab in abilities_catalog:
		shop_items.append(ShopItemDefinition.new(
			"ability_" + str(ab["id"]), str(ab["name"]), "ability", int(ab["price"]), "coins",
			str(ab["desc"]), ab
		))


func _serialize_profile() -> Dictionary:
	return {
		"schemaVersion": 2,
		"coins": coins,
		"selected_car_id": selected_car_id,
		"selected_track_id": selected_track_id,
		"unlocked_cars": unlocked_cars.duplicate(),
		"car_upgrades": car_upgrades.duplicate(true),
		"unlocked_paints": unlocked_paints.duplicate(),
		"unlocked_toppers": unlocked_toppers.duplicate(),
		"unlocked_trails": unlocked_trails.duplicate(),
		"equipped_paint": equipped_paint,
		"equipped_topper": equipped_topper,
		"equipped_trail": equipped_trail,
		"ability_levels": ability_levels.duplicate(true),
		"equipped_abilities": equipped_abilities.duplicate(),
		"best_times": best_times.duplicate(true),
		"steering_mode": steering_mode,
		"auto_accelerate": auto_accelerate,
		"music_enabled": music_enabled,
		"sfx_enabled": sfx_enabled,
		"music_volume": snappedf(music_volume, 0.01),
		"sfx_volume": snappedf(sfx_volume, 0.01),
	}


func _finite_float(val: Variant, fallback: float) -> float:
	if val is int or val is float:
		var f := float(val)
		if not is_nan(f) and not is_inf(f):
			return f
	return fallback


func _hydrate_profile(raw: Dictionary) -> void:
	if raw.has("coins"):
		coins = maxi(0, int(raw["coins"]))
	var sc := str(raw.get("selected_car_id", selected_car_id))
	if get_car_data(sc).size() > 0:
		selected_car_id = sc
	var st := str(raw.get("selected_track_id", selected_track_id))
	if get_track_data(st).size() > 0:
		selected_track_id = st
	if raw.get("unlocked_cars") is Array:
		unlocked_cars.clear()
		for id in raw["unlocked_cars"]:
			unlocked_cars.append(str(id))
		if not unlocked_cars.has("flash_buggy"):
			unlocked_cars.append("flash_buggy")
	if raw.get("car_upgrades") is Dictionary:
		car_upgrades = raw["car_upgrades"].duplicate(true)
	if raw.get("unlocked_paints") is Array:
		unlocked_paints.clear()
		for id in raw["unlocked_paints"]:
			unlocked_paints.append(str(id))
	if raw.get("unlocked_toppers") is Array:
		unlocked_toppers.clear()
		for id in raw["unlocked_toppers"]:
			unlocked_toppers.append(str(id))
	if raw.get("unlocked_trails") is Array:
		unlocked_trails.clear()
		for id in raw["unlocked_trails"]:
			unlocked_trails.append(str(id))
	equipped_paint = str(raw.get("equipped_paint", "default"))
	equipped_topper = str(raw.get("equipped_topper", "none"))
	equipped_trail = str(raw.get("equipped_trail", "none"))
	if raw.get("ability_levels") is Dictionary:
		ability_levels = raw["ability_levels"].duplicate(true)
	if raw.get("equipped_abilities") is Array and raw["equipped_abilities"].size() >= 2:
		equipped_abilities = [str(raw["equipped_abilities"][0]), str(raw["equipped_abilities"][1])]
	if raw.get("best_times") is Dictionary:
		best_times = raw["best_times"].duplicate(true)
		if best_times.has("bedroom"):
			best_race_time = float(best_times["bedroom"])
	steering_mode = str(raw.get("steering_mode", steering_mode))
	auto_accelerate = bool(raw.get("auto_accelerate", auto_accelerate))
	music_enabled = bool(raw.get("music_enabled", music_enabled))
	sfx_enabled = bool(raw.get("sfx_enabled", sfx_enabled))
	music_volume = clampf(_finite_float(raw.get("music_volume"), music_volume), 0.0, 1.0)
	sfx_volume = clampf(_finite_float(raw.get("sfx_volume"), sfx_volume), 0.0, 1.0)
	settings_changed.emit()
	profile_changed.emit()


func _load_local_fallback() -> void:
	if not FileAccess.file_exists(LOCAL_SAVE_PATH):
		return
	var f := FileAccess.open(LOCAL_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_hydrate_profile(parsed)


func _load_platform_save() -> void:
	var res: Dictionary = await PillowfortStorage.get_value(SAVE_KEY, null)
	if res.get("ok", false) and res.get("data") is Dictionary:
		_hydrate_profile(res["data"])


func _register_auto_save() -> void:
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		return { SAVE_KEY: _serialize_profile() }
	, {"intervalMs": 12000})


func save_profile() -> void:
	var data := _serialize_profile()
	var f := FileAccess.open(LOCAL_SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()
	PillowfortStorage.set_value(SAVE_KEY, data)
	profile_changed.emit()


# --- Query Helpers ---
func get_car_data(car_id: String) -> Dictionary:
	for c in cars_catalog:
		if str(c["id"]) == car_id:
			return c
	return cars_catalog[0] if cars_catalog.size() > 0 else {}


func get_track_data(track_id: String) -> Dictionary:
	for t in tracks_catalog:
		if str(t["id"]) == track_id:
			return t
	return tracks_catalog[0] if tracks_catalog.size() > 0 else {}


func get_car_upgrades(car_id: String) -> Dictionary:
	if not car_upgrades.has(car_id):
		return {"engine": 1, "tires": 1, "suspension": 1, "armor": 1}
	var u: Dictionary = car_upgrades[car_id]
	return {
		"engine": clampi(int(u.get("engine", 1)), 1, 5),
		"tires": clampi(int(u.get("tires", 1)), 1, 5),
		"suspension": clampi(int(u.get("suspension", 1)), 1, 5),
		"armor": clampi(int(u.get("armor", 1)), 1, 5),
	}


func get_effective_car_stats(car_id: String) -> Dictionary:
	var base: Dictionary = get_car_data(car_id).get("stats", {})
	var up := get_car_upgrades(car_id)
	var eng_bonus := (int(up["engine"]) - 1) * 5
	var tire_bonus := (int(up["tires"]) - 1) * 5
	var susp_bonus := (int(up["suspension"]) - 1) * 5
	var arm_bonus := (int(up["armor"]) - 1) * 5
	return {
		"top_speed": mini(115, int(base.get("top_speed", 75)) + eng_bonus),
		"accel": mini(115, int(base.get("accel", 75)) + eng_bonus),
		"handling": mini(115, int(base.get("handling", 75)) + tire_bonus),
		"stability": mini(115, int(base.get("stability", 75)) + susp_bonus),
		"weight": mini(115, int(base.get("weight", 65)) + arm_bonus),
	}


func get_upgrade_cost(car_id: String, stat_key: String) -> int:
	var lv: int = int(get_car_upgrades(car_id).get(stat_key, 1))
	if lv >= 5:
		return -1
	return UPGRADE_COSTS[lv - 1]


func upgrade_car(car_id: String, stat_key: String) -> bool:
	var cost := get_upgrade_cost(car_id, stat_key)
	if cost < 0 or coins < cost:
		return false
	coins -= cost
	var up := get_car_upgrades(car_id)
	up[stat_key] = int(up[stat_key]) + 1
	car_upgrades[car_id] = up
	save_profile()
	return true


func add_coins(amount: int) -> void:
	coins = maxi(0, coins + amount)
	save_profile()


func buy_car(car_id: String) -> bool:
	if unlocked_cars.has(car_id):
		return false
	var c := get_car_data(car_id)
	var price := int(c.get("price", 0))
	if coins < price:
		return false
	coins -= price
	unlocked_cars.append(car_id)
	selected_car_id = car_id
	save_profile()
	return true


func buy_or_equip_cosmetic(slot: String, item_id: String, price: int) -> bool:
	var list_arr: Array[String]
	match slot:
		"paint": list_arr = unlocked_paints
		"topper": list_arr = unlocked_toppers
		"trail": list_arr = unlocked_trails
		_: return false

	if not list_arr.has(item_id):
		if coins < price:
			return false
		coins -= price
		list_arr.append(item_id)

	match slot:
		"paint": equipped_paint = item_id
		"topper": equipped_topper = item_id
		"trail": equipped_trail = item_id
	save_profile()
	return true


func roll_toy_capsule() -> Dictionary:
	if coins < CAPSULE_PRICE:
		return {"ok": false, "reason": "Not enough coins!"}
	coins -= CAPSULE_PRICE

	var locked_cars: Array[Dictionary] = []
	for c in cars_catalog:
		if not unlocked_cars.has(str(c["id"])):
			locked_cars.append(c)

	var locked_cosmetics: Array[Dictionary] = []
	for p in cosmetics_catalog.get("paints", []):
		if not unlocked_paints.has(str(p["id"])):
			locked_cosmetics.append({"slot": "paint", "data": p})
	for tp in cosmetics_catalog.get("toppers", []):
		if not unlocked_toppers.has(str(tp["id"])):
			locked_cosmetics.append({"slot": "topper", "data": tp})
	for tr in cosmetics_catalog.get("trails", []):
		if not unlocked_trails.has(str(tr["id"])):
			locked_cosmetics.append({"slot": "trail", "data": tr})

	var result := {"ok": true, "kind": "coins", "name": "Bonus 200 Coins!", "sub": "All toys owned!"}
	var pick_car := locked_cars.size() > 0 and (locked_cosmetics.is_empty() or randf() < 0.65)
	if pick_car:
		var chosen: Dictionary = locked_cars[randi() % locked_cars.size()]
		var cid := str(chosen["id"])
		unlocked_cars.append(cid)
		selected_car_id = cid
		result = {"ok": true, "kind": "car", "id": cid, "name": str(chosen["name"]), "sub": str(chosen["archetype"]) + " Unlocked!"}
	elif locked_cosmetics.size() > 0:
		var cos: Dictionary = locked_cosmetics[randi() % locked_cosmetics.size()]
		var slot := str(cos["slot"])
		var d: Dictionary = cos["data"]
		var id := str(d["id"])
		match slot:
			"paint":
				unlocked_paints.append(id)
				equipped_paint = id
			"topper":
				unlocked_toppers.append(id)
				equipped_topper = id
			"trail":
				unlocked_trails.append(id)
				equipped_trail = id
		result = {"ok": true, "kind": "cosmetic", "slot": slot, "id": id, "name": str(d["name"]), "sub": slot.capitalize() + " Cosmetic Unlocked!"}
	else:
		coins += 200

	save_profile()
	return result


# --- Abilities ---
func get_ability_data(ab_id: String) -> Dictionary:
	for a in abilities_catalog:
		if str(a["id"]) == ab_id:
			return a
	return {}


func get_ability_level(ab_id: String) -> int:
	return int(ability_levels.get(ab_id, 0))


func has_equipped_ability(ab_id: String) -> bool:
	return equipped_abilities.has(ab_id) and get_ability_level(ab_id) > 0


func get_active_equipped_ability() -> String:
	for ab_id in equipped_abilities:
		if ab_id != "" and get_ability_level(ab_id) > 0:
			var d := get_ability_data(ab_id)
			if str(d.get("kind", "")) == "Active":
				return ab_id
	return ""


func buy_or_upgrade_ability(ab_id: String) -> bool:
	var d := get_ability_data(ab_id)
	if d.is_empty():
		return false
	var lv := get_ability_level(ab_id)
	var cost := 0
	if lv == 0:
		cost = int(d.get("price", 120))
	elif lv < 3:
		var costs: Array = d.get("upgrade_costs", [160, 280])
		cost = int(costs[lv - 1])
	else:
		return false
	if coins < cost:
		return false
	coins -= cost
	ability_levels[ab_id] = lv + 1
	if lv == 0:
		# Auto-equip into first empty slot
		if equipped_abilities[0] == "":
			equipped_abilities[0] = ab_id
		elif equipped_abilities[1] == "":
			equipped_abilities[1] = ab_id
	save_profile()
	return true


func equip_ability_slot(slot_idx: int, ab_id: String) -> void:
	if slot_idx < 0 or slot_idx > 1:
		return
	if ab_id != "" and get_ability_level(ab_id) <= 0:
		return
	var other := 1 - slot_idx
	if equipped_abilities[other] == ab_id:
		equipped_abilities[other] = ""
	equipped_abilities[slot_idx] = ab_id
	save_profile()


func record_track_time(track_id: String, elapsed: float) -> bool:
	var prev := float(best_times.get(track_id, -1.0))
	if prev < 0.0 or elapsed < prev:
		best_times[track_id] = elapsed
		if track_id == "bedroom":
			best_race_time = elapsed
		save_profile()
		return true
	return false


func set_steering_mode(mode: String) -> void:
	if steering_mode == mode:
		return
	steering_mode = mode
	settings_changed.emit()
	save_profile()


func cycle_steering_mode() -> String:
	match steering_mode:
		"buttons":
			steering_mode = "joystick"
		"joystick":
			steering_mode = "off"
		_:
			steering_mode = "buttons"
	settings_changed.emit()
	save_profile()
	return steering_mode


func set_auto_accelerate(enabled: bool) -> void:
	if auto_accelerate == enabled:
		return
	auto_accelerate = enabled
	settings_changed.emit()
	save_profile()


func add_mission_progress(mission_id: String, amount: float) -> void:
	var changed := false
	for m in daily_missions:
		if str(m["id"]) == mission_id and not bool(m["claimed"]):
			var prev := float(m["progress"])
			var tgt := float(m["target"])
			m["progress"] = minf(tgt, prev + amount)
			if m["progress"] >= tgt and prev < tgt:
				# Auto-reward bonus coins on completion!
				m["claimed"] = true
				coins += int(m["reward"])
				changed = true
			elif m["progress"] != prev:
				changed = true
	if changed:
		save_profile()


func save_ghost_recording(track_id: String, frames: Array) -> void:
	if frames.size() < 5:
		return
	# Cap frames to 450 samples (~45s at 10Hz) to stay well within storage quota
	var trimmed := frames.slice(0, mini(frames.size(), 450))
	ghost_recordings[track_id] = trimmed
	save_profile()


func get_ghost_recording(track_id: String) -> Array:
	var g: Variant = ghost_recordings.get(track_id, [])
	return g if g is Array else []


func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--.--"
	var mins := int(seconds / 60.0)
	var secs := int(seconds) % 60
	var cs := int((seconds - floor(seconds)) * 100.0)
	return "%02d:%02d.%02d" % [mins, secs, cs]
