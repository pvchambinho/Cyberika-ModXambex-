extends Node
## Persistência local da campanha 0.10.0. O arquivo fica no user:// do jogo.
## Estrutura versionada para permitir migrações sem perder progresso.

const SAVE_PATH := "user://tobias_city_save.json"
const TEMP_PATH := "user://tobias_city_save.tmp"
const BACKUP_PATH := "user://tobias_city_save.bak"
const LEGACY_BACKUP_PATH := "user://tobias_city_save.0.9.3.bak"
const SAVE_VERSION := 2
const MAX_ITEM_QUANTITY := 9223372036854775807

var state: Dictionary = {}
var save_write_blocked := false

func _ready() -> void:
	load_game()

func new_game() -> void:
	save_write_blocked = false
	state = _default_state()

func _default_state() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"player": {
			"scene_id": "lagoa_da_porta_outside",
			"position": [0.0, 0.0, 3.0],
			"rotation_y": 0.0,
			"hp": 100,
			"max_hp": 100,
			"credits": 250,
			"hypercoins": 0,
			"angel_tokens": 0,
			"inventory": [
				{"id": "medkit", "quantity": 2},
				{"id": "scrap", "quantity": 3}
			],
			"equipped_weapon": "pistol_mk1",
			"weapon_damage": 28,
			"weapon_range": 14.0,
			"equipped_armor": "",
			"armor_level": 0,
			"level": 1,
			"experience": 0,
			"kills": 0
		},
		"home": {
			"unlocked": true,
			"storage": [],
			"storage_capacity": 40,
			"customization": {}
		},
		"world": {
			"district_id": "centro",
			"completed_missions": [],
			"discovered_locations": ["lagoa_da_porta"],
			"district_kills": {"centro": 0, "industrial": 0, "porto": 0},
			"district_contract_claimed": {"centro": false, "industrial": false, "porto": false},
			"interior_rewards": {},
			"mission_complete": false,
			"razor_reward_claimed": false
		},
		"premium_pass": {"season_id": "TOBIAS-01", "xp": 0, "level": 0, "premium_unlocked": false, "claimed_free": [], "claimed_premium": []},
		"angel_game": {
			"points": 0,
			"shared_points": 0,
			"personal_claimed": false,
			"shared_claimed": false,
			"rank_reward_claimed": false,
			"week_id": "",
			"week_history": [],
			"searched_spots": []
		},
		"modxambex": {"assist_enabled": true},
		"updated_at_unix": 0
	}

func _merge_defaults(target: Dictionary, defaults: Dictionary) -> void:
	for key in defaults:
		var default_value: Variant = defaults[key]
		if not target.has(key) or not _save_value_type_compatible(target[key], default_value):
			target[key] = default_value.duplicate(true) if default_value is Dictionary or default_value is Array else default_value
		elif target[key] is Dictionary and default_value is Dictionary:
			_merge_defaults(target[key], default_value)

func _save_value_type_compatible(value: Variant, default_value: Variant) -> bool:
	var value_type := typeof(value)
	var default_type := typeof(default_value)
	# JSON numeric values may be decoded as either int or float. Both are
	# compatible with numeric defaults; strings and containers are not.
	var value_is_number := value_type == TYPE_INT or value_type == TYPE_FLOAT
	var default_is_number := default_type == TYPE_INT or default_type == TYPE_FLOAT
	if value_is_number and default_is_number:
		return true
	return value_type == default_type

func load_game() -> bool:
	save_write_blocked = false
	if not FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BACKUP_PATH):
			if _restore_from_backup():
				return true
			new_game()
			save_write_blocked = true
			return false
		new_game()
		return true
	if _load_from_path(SAVE_PATH):
		return true
	push_warning("SaveManager: tentando recuperar o backup.")
	if FileAccess.file_exists(BACKUP_PATH) and _restore_from_backup():
		return true
	# Never replace an unreadable or unsupported existing save with a fresh game.
	new_game()
	save_write_blocked = true
	return false

func _restore_from_backup() -> bool:
	if not _load_from_path(BACKUP_PATH):
		return false
	# Promote the verified backup back to the primary path while retaining the
	# backup itself. If repair fails, keep the loaded state but block writes so
	# a later save cannot rotate a corrupt primary over the only good backup.
	var backup_file := FileAccess.open(BACKUP_PATH, FileAccess.READ)
	if backup_file == null:
		save_write_blocked = true
		push_error("SaveManager: backup foi lido, mas não pôde ser reaberto para restauração.")
		return true
	var backup_text := backup_file.get_as_text()
	backup_file.close()
	var temp_file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if temp_file == null:
		save_write_blocked = true
		push_error("SaveManager: não foi possível preparar a restauração do backup.")
		return true
	temp_file.store_string(backup_text)
	temp_file.flush()
	temp_file.close()
	var save_abs := ProjectSettings.globalize_path(SAVE_PATH)
	var temp_abs := ProjectSettings.globalize_path(TEMP_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		var remove_result := DirAccess.remove_absolute(save_abs)
		if remove_result != OK:
			DirAccess.remove_absolute(temp_abs)
			save_write_blocked = true
			push_error("SaveManager: não foi possível substituir o arquivo corrompido pelo backup.")
			return true
	var restore_result := DirAccess.rename_absolute(temp_abs, save_abs)
	if restore_result != OK:
		save_write_blocked = true
		push_error("SaveManager: backup carregado, mas a restauração do arquivo principal falhou.")
	return true

func _load_from_path(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var raw_text := file.get_as_text()
	var parser := JSON.new()
	var parse_result := parser.parse(raw_text)
	file.close()
	if parse_result != OK or not parser.data is Dictionary:
		return false
	var loaded: Dictionary = parser.data
	# 0.9.3 used a flat save_schema_version payload rather than the nested
	# save_version/player schema. Preserve the original bytes before migration.
	if not loaded.has("save_version") and loaded.has("save_schema_version") and not loaded.has("player"):
		if not _preserve_legacy_save(raw_text):
			push_error("SaveManager: não foi possível preservar o save 0.9.3 original; migração cancelada.")
			return false
		state = _migrate_legacy_093(loaded)
		return true
	var version := int(loaded.get("save_version", -1))
	if version < 1 or version > SAVE_VERSION:
		return false
	if not loaded.has("player") or not loaded["player"] is Dictionary:
		return false
	_merge_defaults(loaded, _default_state())
	loaded["save_version"] = SAVE_VERSION
	state = loaded
	return true

func _preserve_legacy_save(raw_text: String) -> bool:
	if FileAccess.file_exists(LEGACY_BACKUP_PATH):
		var existing := FileAccess.open(LEGACY_BACKUP_PATH, FileAccess.READ)
		if existing != null:
			var same_content := existing.get_as_text() == raw_text
			existing.close()
			if same_content:
				return true
			push_error("SaveManager: já existe um backup legado diferente; não será sobrescrito.")
			return false
	var backup := FileAccess.open(LEGACY_BACKUP_PATH, FileAccess.WRITE)
	if backup == null:
		return false
	backup.store_string(raw_text)
	backup.flush()
	backup.close()
	return FileAccess.file_exists(LEGACY_BACKUP_PATH)

func _migrate_legacy_093(legacy: Dictionary) -> Dictionary:
	var migrated := _default_state()
	var player: Dictionary = migrated["player"]
	player["max_hp"] = clampi(int(legacy.get("max_hp", player["max_hp"])), 1, 9999)
	player["hp"] = clampi(int(legacy.get("hp", player["hp"])), 0, int(player["max_hp"]))
	player["credits"] = maxi(0, int(legacy.get("credits", player["credits"])))
	player["hypercoins"] = maxi(0, int(legacy.get("hypercoins", player["hypercoins"])))
	player["angel_tokens"] = maxi(0, int(legacy.get("archangel_tokens", player["angel_tokens"])))
	player["inventory"] = _migrate_legacy_inventory(legacy.get("inventory", player["inventory"]))
	player["equipped_weapon"] = str(legacy.get("equipped_weapon", player["equipped_weapon"]))
	player["weapon_damage"] = 42 if player["equipped_weapon"] == "pistol_mk2" else int(player.get("weapon_damage", 28))
	player["armor_level"] = maxi(0, int(legacy.get("armor_level", player["armor_level"])))
	player["equipped_armor"] = "legacy_armor" if int(player["armor_level"]) > 0 else ""
	player["level"] = clampi(int(legacy.get("level", player["level"])), 1, 999)
	player["experience"] = clampi(int(legacy.get("xp", player["experience"])), 0, 999999)
	player["kills"] = maxi(0, int(legacy.get("kills", player["kills"])))
	migrated["player"] = player

	var world: Dictionary = migrated["world"]
	var old_district := str(legacy.get("district_id", "centro"))
	world["district_id"] = old_district if ["centro", "industrial", "porto"].has(old_district) else "centro"
	world["district_kills"] = legacy.get("district_kills", world["district_kills"]).duplicate(true) if legacy.get("district_kills", world["district_kills"]) is Dictionary else world["district_kills"]
	world["district_contract_claimed"] = legacy.get("district_contract_claimed", world["district_contract_claimed"]).duplicate(true) if legacy.get("district_contract_claimed", world["district_contract_claimed"]) is Dictionary else world["district_contract_claimed"]
	world["interior_rewards"] = legacy.get("interior_rewards", {}).duplicate(true) if legacy.get("interior_rewards", {}) is Dictionary else {}
	world["mission_complete"] = bool(legacy.get("mission_complete", false))
	world["razor_reward_claimed"] = bool(legacy.get("razor_reward_claimed", false))
	world["legacy_position_2d"] = {
		"x": float(legacy.get("player_x", 11.0)),
		"y": float(legacy.get("player_y", 11.0))
	}
	world["legacy_outdoor_position_2d"] = {
		"x": float(legacy.get("outdoor_x", 11.0)),
		"y": float(legacy.get("outdoor_y", 11.0))
	}
	world["legacy_interior_id"] = str(legacy.get("interior_id", ""))
	migrated["world"] = world

	var angel: Dictionary = migrated["angel_game"]
	angel["points"] = maxi(0, int(legacy.get("angel_points", 0)))
	angel["shared_points"] = maxi(0, int(legacy.get("angel_shared_points", 0)))
	angel["personal_claimed"] = bool(legacy.get("angel_personal_claimed", false))
	angel["shared_claimed"] = bool(legacy.get("angel_shared_claimed", false))
	angel["rank_reward_claimed"] = bool(legacy.get("angel_rank_reward_claimed", false))
	angel["week_id"] = str(legacy.get("angel_week_id", ""))
	angel["week_history"] = legacy.get("angel_week_history", []).duplicate(true) if legacy.get("angel_week_history", []) is Array else []
	angel["searched_spots"] = legacy.get("searched_spots", []).duplicate(true) if legacy.get("searched_spots", []) is Array else []
	migrated["angel_game"] = angel
	migrated["modxambex"] = {"assist_enabled": bool(legacy.get("mod_assist_enabled", true))}
	# Keep the complete source payload for audit/recovery, including future fields.
	migrated["legacy_0_9_3"] = legacy.duplicate(true)
	return migrated


func _migrate_legacy_inventory(raw_inventory: Variant) -> Array:
	var migrated_inventory: Array = []
	if not raw_inventory is Array:
		return migrated_inventory
	for raw_item in raw_inventory:
		if not raw_item is Dictionary:
			continue
		var item: Dictionary = raw_item.duplicate(true)
		var item_id := str(item.get("id", "")).strip_edges()
		var quantity := maxi(0, int(item.get("qty", item.get("quantity", 0))))
		if item_id.is_empty() or quantity <= 0:
			continue
		item.erase("qty")
		item["id"] = item_id
		item["quantity"] = quantity
		migrated_inventory.append(item)
	return migrated_inventory

func save_game() -> bool:
	if save_write_blocked:
		push_warning("SaveManager: gravação bloqueada para proteger um salvamento existente que não pôde ser lido.")
		return false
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
	if not _verify_temporary_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))
		push_error("SaveManager: arquivo temporário não passou na verificação; salvamento anterior preservado.")
		return false

	var save_abs := ProjectSettings.globalize_path(SAVE_PATH)
	var temp_abs := ProjectSettings.globalize_path(TEMP_PATH)
	var backup_abs := ProjectSettings.globalize_path(BACKUP_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BACKUP_PATH):
			var remove_backup_result := DirAccess.remove_absolute(backup_abs)
			if remove_backup_result != OK:
				push_error("SaveManager: não foi possível substituir o backup anterior.")
				return false
		var backup_result := DirAccess.rename_absolute(save_abs, backup_abs)
		if backup_result != OK:
			push_error("SaveManager: não foi possível proteger o salvamento anterior.")
			return false
	var write_result := DirAccess.rename_absolute(temp_abs, save_abs)
	if write_result != OK:
		if FileAccess.file_exists(BACKUP_PATH) and not FileAccess.file_exists(SAVE_PATH):
			DirAccess.rename_absolute(backup_abs, save_abs)
		push_error("SaveManager: falha ao concluir a gravação.")
		return false
	# Keep the previous valid save as the recovery backup after a successful write.
	return true

func _verify_temporary_save() -> bool:
	var temp_file := FileAccess.open(TEMP_PATH, FileAccess.READ)
	if temp_file == null:
		return false
	var parser := JSON.new()
	var parse_result := parser.parse(temp_file.get_as_text())
	temp_file.close()
	if parse_result != OK or not parser.data is Dictionary:
		return false
	var candidate: Dictionary = parser.data
	return int(candidate.get("save_version", -1)) == SAVE_VERSION and candidate.get("player", null) is Dictionary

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
			var available := int(item.get("quantity", 0))
			if available <= 0 or available > MAX_ITEM_QUANTITY or quantity > MAX_ITEM_QUANTITY - available:
				return false
			item["quantity"] = available + quantity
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
			if available <= 0 or available > MAX_ITEM_QUANTITY or available < quantity:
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


func add_inventory_item(item_id: String, quantity: int = 1) -> bool:
	if item_id.strip_edges().is_empty() or quantity <= 0:
		return false
	if state.is_empty():
		new_game()
	var player: Dictionary = state.get("player", {})
	var inventory: Array = player.get("inventory", [])
	for item in inventory:
		if item is Dictionary and item.get("id", "") == item_id:
			var available := int(item.get("quantity", 0))
			if available <= 0 or available > MAX_ITEM_QUANTITY or quantity > MAX_ITEM_QUANTITY - available:
				return false
			item["quantity"] = available + quantity
			player["inventory"] = inventory
			state["player"] = player
			return true
	inventory.append({"id": item_id, "quantity": quantity})
	player["inventory"] = inventory
	state["player"] = player
	return true

func remove_inventory_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0 or not state.has("player"):
		return false
	var player: Dictionary = state["player"]
	var inventory: Array = player.get("inventory", [])
	for index in range(inventory.size()):
		var item = inventory[index]
		if item is Dictionary and item.get("id", "") == item_id:
			var available := int(item.get("quantity", 0))
			if available <= 0 or available > MAX_ITEM_QUANTITY or available < quantity:
				return false
			available -= quantity
			if available == 0:
				inventory.remove_at(index)
			else:
				item["quantity"] = available
			player["inventory"] = inventory
			state["player"] = player
			return true
	return false

func get_inventory_quantity(item_id: String) -> int:
	var player: Dictionary = state.get("player", {})
	for item in player.get("inventory", []):
		if item is Dictionary and item.get("id", "") == item_id:
			return int(item.get("quantity", 0))
	return 0

func deposit_inventory_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0 or get_inventory_quantity(item_id) < quantity:
		return false
	var previous_state: Dictionary = state.duplicate(true)
	if not store_home_item(item_id, quantity):
		return false
	if not remove_inventory_item(item_id, quantity):
		state = previous_state
		return false
	if save_game():
		return true
	state = previous_state
	return false

func withdraw_home_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0:
		return false
	var previous_state: Dictionary = state.duplicate(true)
	if not take_home_item(item_id, quantity):
		return false
	if not add_inventory_item(item_id, quantity):
		state = previous_state
		return false
	if save_game():
		return true
	state = previous_state
	return false
