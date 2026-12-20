extends Node
## Persistência local da campanha 0.10.0. O arquivo fica no user:// do jogo.
## Estrutura versionada para permitir migrações sem perder progresso.

const SAVE_PATH := "user://tobias_city_save.json"
const TEMP_PATH := "user://tobias_city_save.tmp"
const BACKUP_PATH := "user://tobias_city_save.bak"
const SAVE_VERSION := 1

var state: Dictionary = {}

func _ready() -> void:
	load_game()

func new_game() -> void:
	state = {
		"save_version": SAVE_VERSION,
		"player": {
			"scene_id": "lagoa_da_porta_outside",
			"position": [0.0, 0.0, 0.0],
			"rotation_y": 0.0,
			"credits": 0,
			"hypercoins": 0,
			"angel_tokens": 0,
			"level": 1,
			"experience": 0
		},
		"home": {
			"unlocked": true,
			"storage": [],
			"customization": {}
		},
		"world": {
			"completed_missions": [],
			"discovered_locations": ["lagoa_da_porta"]
		},
		"updated_at_unix": 0
	}

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BACKUP_PATH):
			return _load_from_path(BACKUP_PATH)
		new_game()
		return true
	if _load_from_path(SAVE_PATH):
		return true
	push_warning("SaveManager: tentando recuperar o backup.")
	if FileAccess.file_exists(BACKUP_PATH) and _load_from_path(BACKUP_PATH):
		return true
	new_game()
	return false

func _load_from_path(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parser := JSON.new()
	var parse_result := parser.parse(file.get_as_text())
	file.close()
	if parse_result != OK or not parser.data is Dictionary:
		return false
	var parsed: Variant = parser.data
	var loaded: Dictionary = parsed
	if int(loaded.get("save_version", -1)) != SAVE_VERSION:
		return false
	if not loaded.has("player") or not loaded["player"] is Dictionary:
		return false
	state = loaded
	return true

func save_game() -> bool:
	if state.is_empty():
		new_game()
	state["save_version"] = SAVE_VERSION
	state["updated_at_unix"] = int(Time.get_unix_time_from_system())
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: não foi possível criar arquivo temporário.")
		return false
	file.store_string(JSON.stringify(state, "\t"))
	file.flush()
	file.close()

	var save_abs := ProjectSettings.globalize_path(SAVE_PATH)
	var temp_abs := ProjectSettings.globalize_path(TEMP_PATH)
	var backup_abs := ProjectSettings.globalize_path(BACKUP_PATH)
	if FileAccess.file_exists(BACKUP_PATH):
		DirAccess.remove_absolute(backup_abs)
	if FileAccess.file_exists(SAVE_PATH):
		var backup_result := DirAccess.rename_absolute(save_abs, backup_abs)
		if backup_result != OK:
			push_error("SaveManager: não foi possível proteger o salvamento anterior.")
			return false
	var write_result := DirAccess.rename_absolute(temp_abs, save_abs)
	if write_result != OK:
		if FileAccess.file_exists(BACKUP_PATH):
			DirAccess.rename_absolute(backup_abs, save_abs)
		push_error("SaveManager: falha ao concluir a gravação.")
		return false
	if FileAccess.file_exists(BACKUP_PATH):
		DirAccess.remove_absolute(backup_abs)
	return true

func set_player_transform(scene_id: String, position: Vector3, rotation_y: float) -> void:
	if state.is_empty():
		new_game()
	var player: Dictionary = state.get("player", {})
	player["scene_id"] = scene_id
	player["position"] = [position.x, position.y, position.z]
	player["rotation_y"] = rotation_y
	state["player"] = player

func get_player_position() -> Vector3:
	var player: Dictionary = state.get("player", {})
	var raw: Variant = player.get("position", [0.0, 0.0, 0.0])
	if raw is Array and raw.size() == 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3.ZERO

func set_currency(credits: int, hypercoins: int, angel_tokens: int) -> void:
	if state.is_empty():
		new_game()
	var player: Dictionary = state.get("player", {})
	player["credits"] = maxi(credits, 0)
	player["hypercoins"] = maxi(hypercoins, 0)
	player["angel_tokens"] = maxi(angel_tokens, 0)
	state["player"] = player


func store_home_item(item_id: String, quantity: int = 1) -> bool:
	if item_id.strip_edges().is_empty() or quantity <= 0:
		return false
	if state.is_empty():
		new_game()
	var home: Dictionary = state.get("home", {})
	var storage: Array = home.get("storage", [])
	for item in storage:
		if item is Dictionary and item.get("id", "") == item_id:
			item["quantity"] = int(item.get("quantity", 0)) + quantity
			home["storage"] = storage
			state["home"] = home
			return true
	var capacity := int(home.get("storage_capacity", 40))
	if storage.size() >= capacity:
		return false
	storage.append({"id": item_id, "quantity": quantity})
	home["storage"] = storage
	state["home"] = home
	return true

func take_home_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0 or not state.has("home"):
		return false
	var home: Dictionary = state["home"]
	var storage: Array = home.get("storage", [])
	for index in range(storage.size()):
		var item = storage[index]
		if item is Dictionary and item.get("id", "") == item_id:
			var available := int(item.get("quantity", 0))
			if available < quantity:
				return false
			available -= quantity
			if available == 0:
				storage.remove_at(index)
			else:
				item["quantity"] = available
			home["storage"] = storage
			state["home"] = home
			return true
	return false

func get_home_storage() -> Array:
	var home: Dictionary = state.get("home", {})
	return home.get("storage", []).duplicate(true)
