extends Node

signal lobby_updated
signal match_started(mode: String, track_id: String)

const DEFAULT_PORT := 24567

var room_code: String = ""
var is_host: bool = true
var is_in_lobby: bool = false
var peer: ENetMultiplayerPeer = null
var members: Array[Dictionary] = [] # [{"id": int, "name": String, "car_id": String, "team": int, "is_bot": bool}]


func generate_room_code() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out := ""
	for i in range(5):
		out += chars[randi() % chars.length()]
	return out


func host_private_room() -> String:
	leave_room()
	room_code = generate_room_code()
	is_host = true
	is_in_lobby = true

	# Attempt ENet server on desktop/mobile native builds; web uses local/bot-backfilled room cleanly
	if not OS.has_feature("web"):
		peer = ENetMultiplayerPeer.new()
		var err := peer.create_server(DEFAULT_PORT, 4)
		if err == OK:
			multiplayer.multiplayer_peer = peer
		else:
			peer = null

	_reset_members_with_local_player()
	backfill_bots()
	lobby_updated.emit()
	return room_code


func join_private_room(code: String, host_ip: String = "127.0.0.1") -> bool:
	var clean := code.strip_edges().to_upper()
	if clean.length() < 3:
		return false
	leave_room()
	room_code = clean
	is_host = true # Allow immediate start with AI backfill when offline/solo
	is_in_lobby = true

	if not OS.has_feature("web") and host_ip != "":
		peer = ENetMultiplayerPeer.new()
		var err := peer.create_client(host_ip, DEFAULT_PORT)
		if err == OK:
			multiplayer.multiplayer_peer = peer
		else:
			peer = null

	_reset_members_with_local_player()
	backfill_bots()
	lobby_updated.emit()
	return true


func leave_room() -> void:
	if peer != null:
		peer.close()
		peer = null
		multiplayer.multiplayer_peer = null
	room_code = ""
	is_in_lobby = false
	members.clear()
	lobby_updated.emit()


func _reset_members_with_local_player() -> void:
	members.clear()
	members.append({
		"id": 1,
		"name": "YOU",
		"car_id": GameState.selected_car_id,
		"team": 0,
		"is_bot": false,
		"upgrades": GameState.get_car_upgrades(GameState.selected_car_id),
		"abilities": GameState.equipped_abilities.duplicate(),
	})


func backfill_bots() -> void:
	var bot_names: Array[String] = ["Buddy Pip", "Rival Zip", "Rival Chomper"]
	var bot_cars: Array[String] = ["spring_bean", "comet_mini", "bumper_tank"]
	var bot_teams: Array[int] = [0, 1, 1] # 1 Co-Op Buddy on Team 0 + 2 Rivals on Team 1
	while members.size() < 4:
		var idx := members.size() - 1
		members.append({
			"id": 100 + idx,
			"name": bot_names[idx % bot_names.size()],
			"car_id": bot_cars[idx % bot_cars.size()],
			"team": bot_teams[idx % bot_teams.size()],
			"is_bot": true,
		})


func start_lobby_match(mode: String, track_id: String) -> void:
	GameState.game_mode = mode
	GameState.selected_track_id = track_id
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_rpc_start_match.rpc(mode, track_id)
	else:
		_rpc_start_match(mode, track_id)


@rpc("any_peer", "call_local", "reliable")
func _rpc_start_match(mode: String, track_id: String) -> void:
	GameState.game_mode = mode
	GameState.selected_track_id = track_id
	match_started.emit(mode, track_id)
