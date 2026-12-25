extends Node
## Backups locais independentes do arquivo transacional do SaveManager.
## Mantém cópias verificáveis, rotativas e totalmente offline.

const BACKUP_DIR := "user://backups"
const BACKUP_VERSION := 1
const MAX_BACKUPS := 5
const AUTO_INTERVAL_SECONDS := 900.0
const FILE_PREFIX := "tobias_city_"

var _auto_elapsed := 0.0
var last_error := ""

func _ready() -> void:
	var absolute_dir := ProjectSettings.globalize_path(BACKUP_DIR)
	DirAccess.make_dir_recursive_absolute(absolute_dir)

func _process(delta: float) -> void:
	_auto_elapsed += delta
	if _auto_elapsed < AUTO_INTERVAL_SECONDS:
		return
	_auto_elapsed = 0.0
	if not is_instance_valid(SaveManager) or SaveManager.state.is_empty():
		return
	if not FileAccess.file_exists("user://tobias_city_save.json"):
		return
	create_backup("automatico")

func create_backup(reason: String = "manual") -> bool:
	last_error = ""
	if not is_instance_valid(SaveManager) or SaveManager.state.is_empty():
		return _set_error("Não há progresso válido para copiar.")
	if SaveManager.save_write_blocked:
		return _set_error("O salvamento está protegido contra gravação; backup cancelado.")
	var payload: Dictionary = SaveManager.state.duplicate(true)
	if not _valid_save_payload(payload):
		return _set_error("O estado atual não passou na validação.")
	var checksum := _checksum(payload)
	if checksum.is_empty():
		return _set_error("Não foi possível calcular a assinatura SHA-256 do backup.")
	var timestamp := int(Time.get_unix_time_from_system())
	var filename := _next_filename(timestamp)
	var envelope := {
		"backup_version": BACKUP_VERSION,
		"created_at_unix": timestamp,
		"reason": reason,
		"checksum": checksum,
		"save_data": payload
	}
	var temporary_path := BACKUP_DIR + "/" + filename + ".tmp"
	var final_path := BACKUP_DIR + "/" + filename
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return _set_error("Não foi possível criar o arquivo temporário do backup.")
	file.store_string(JSON.stringify(envelope, "\t"))
	file.flush()
	file.close()
	if not _read_backup(temporary_path).get("valid", false):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		return _set_error("A verificação do backup recém-criado falhou.")
	var rename_result := DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary_path), ProjectSettings.globalize_path(final_path))
	if rename_result != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		return _set_error("Não foi possível finalizar o arquivo de backup.")
	_prune_backups()
	return true

func list_backups() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var absolute_dir := ProjectSettings.globalize_path(BACKUP_DIR)
	var directory := DirAccess.open(BACKUP_DIR)
	if directory == null:
		return result
	for filename in directory.get_files():
		if not filename.begins_with(FILE_PREFIX) or not filename.ends_with(".json"):
			continue
		var info := _read_backup(BACKUP_DIR + "/" + filename)
		if not bool(info.get("valid", false)):
			continue
		var file := FileAccess.open(BACKUP_DIR + "/" + filename, FileAccess.READ)
		var size := file.get_length() if file != null else 0
		if file != null:
			file.close()
		result.append({
			"filename": filename,
			"created_at_unix": int(info.get("created_at_unix", 0)),
			"reason": str(info.get("reason", "backup")),
			"size_bytes": size
		})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("created_at_unix", 0)) > int(b.get("created_at_unix", 0))
	)
	return result

func verify_backup(filename: String) -> bool:
	if not _safe_filename(filename):
		return false
	return bool(_read_backup(BACKUP_DIR + "/" + filename).get("valid", false))

func restore_backup(filename: String) -> bool:
	last_error = ""
	if not _safe_filename(filename):
		return _set_error("Nome de backup inválido.")
	var info := _read_backup(BACKUP_DIR + "/" + filename)
	if not bool(info.get("valid", false)):
		return _set_error("Backup ausente, corrompido ou incompatível.")
	if not is_instance_valid(SaveManager) or SaveManager.save_write_blocked:
		return _set_error("O salvamento atual está protegido; restauração cancelada.")
	# Preserve the current state as a separate recovery point before replacing it.
	if not create_backup("antes_da_restauracao"):
		return _set_error("Não foi possível preservar o progresso atual; restauração cancelada.")
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.state = (info.get("save_data", {}) as Dictionary).duplicate(true)
	if SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return _set_error("A gravação restaurada falhou; o estado em memória foi revertido.")

func _read_backup(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"valid": false}
	var raw := file.get_as_text()
	file.close()
	var parsed := JSON.new()
	if parsed.parse(raw) != OK or not parsed.data is Dictionary:
		return {"valid": false}
	var envelope: Dictionary = parsed.data
	var backup_version: Variant = envelope.get("backup_version", null)
	if not _is_integer_number(backup_version) or int(backup_version) != BACKUP_VERSION:
		return {"valid": false}
	var created_at: Variant = envelope.get("created_at_unix", null)
	var reason: Variant = envelope.get("reason", null)
	if not _is_integer_number(created_at) or int(created_at) <= 0:
		return {"valid": false}
	if not reason is String or str(reason).strip_edges().is_empty():
		return {"valid": false}
	var payload: Variant = envelope.get("save_data", null)
	if not payload is Dictionary or not _valid_save_payload(payload):
		return {"valid": false}
	var stored_checksum := str(envelope.get("checksum", ""))
	if stored_checksum.length() != 64 or not stored_checksum.is_valid_hex_number():
		return {"valid": false}
	var calculated_checksum := _checksum(payload)
	if calculated_checksum.is_empty() or stored_checksum != calculated_checksum:
		return {"valid": false}
	return {
		"valid": true,
		"save_data": payload,
		"created_at_unix": int(envelope.get("created_at_unix", 0)),
		"reason": str(envelope.get("reason", "backup"))
	}

func _checksum(payload: Dictionary) -> String:
	var context := HashingContext.new()
	if context.start(HashingContext.HASH_SHA256) != OK:
		return ""
	if context.update(JSON.stringify(payload).to_utf8_buffer()) != OK:
		return ""
	return context.finish().hex_encode()

func _valid_save_payload(payload: Dictionary) -> bool:
	var version: Variant = payload.get("save_version", -1)
	if not _is_integer_number(version) or int(version) < 1 or int(version) > int(SaveManager.SAVE_VERSION):
		return false
	for section in ["player", "world", "home", "premium_pass", "angel_game"]:
		if not payload.get(section, null) is Dictionary:
			return false
	var player: Dictionary = payload["player"]
	var scene_id: Variant = player.get("scene_id", null)
	if not scene_id is String or str(scene_id).strip_edges().is_empty():
		return false
	if not _is_number(player.get("rotation_y", null)):
		return false
	var position: Variant = player.get("position", null)
	if not position is Array or position.size() != 3:
		return false
	for coordinate in position:
		if not _is_number(coordinate):
			return false
	for numeric_field in ["hp", "max_hp", "credits", "hypercoins", "angel_tokens", "level", "experience"]:
		if not _is_integer_number(player.get(numeric_field, null)):
			return false
	if int(player.get("max_hp", 0)) <= 0 or int(player.get("hp", -1)) < 0 or int(player.get("hp", 0)) > int(player.get("max_hp", 0)):
		return false
	if int(player.get("level", 0)) < 1 or int(player.get("level", 0)) > 999:
		return false
	for currency_field in ["credits", "hypercoins", "angel_tokens", "experience"]:
		if int(player.get(currency_field, -1)) < 0:
			return false
	if not player.get("inventory", null) is Array:
		return false
	for item in player["inventory"]:
		if not item is Dictionary or not item.get("id", null) is String or str(item.get("id", "")).strip_edges().is_empty() or not _is_integer_number(item.get("quantity", null)) or int(item.get("quantity", 0)) <= 0:
			return false
	var home: Dictionary = payload["home"]
	var storage: Variant = home.get("storage", null)
	if not storage is Array or storage.size() > 40:
		return false
	var storage_ids: Dictionary = {}
	for stored_item in storage:
		if not stored_item is Dictionary:
			return false
		if not stored_item.get("id", null) is String or str(stored_item.get("id", "")).strip_edges().is_empty():
			return false
		if not _is_integer_number(stored_item.get("quantity", null)) or int(stored_item.get("quantity", 0)) <= 0:
			return false
		var storage_id := str(stored_item.get("id", "")).strip_edges()
		if storage_ids.has(storage_id):
			return false
		storage_ids[storage_id] = true
	var world: Dictionary = payload["world"]
	if not _is_nonempty_string_array(world.get("completed_missions", null)) or not _is_nonempty_string_array(world.get("discovered_locations", null)):
		return false
	var premium_pass: Dictionary = payload["premium_pass"]
	if not premium_pass.get("season_id", null) is String or str(premium_pass.get("season_id", "")).strip_edges().is_empty():
		return false
	for numeric_field in ["xp", "level"]:
		if not _is_integer_number(premium_pass.get(numeric_field, null)) or int(premium_pass.get(numeric_field, -1)) < 0:
			return false
	if int(premium_pass.get("xp", -1)) > 5000 or int(premium_pass.get("level", -1)) > 50:
		return false
	if typeof(premium_pass.get("premium_unlocked", null)) != TYPE_BOOL:
		return false
	if not _is_valid_claimed_levels(premium_pass.get("claimed_free", null)) or not _is_valid_claimed_levels(premium_pass.get("claimed_premium", null)):
		return false
	var angel_game: Dictionary = payload["angel_game"]
	for numeric_field in ["points", "shared_points"]:
		if not _is_integer_number(angel_game.get(numeric_field, null)) or int(angel_game.get(numeric_field, -1)) < 0:
			return false
	for boolean_field in ["personal_claimed", "shared_claimed", "rank_reward_claimed"]:
		if typeof(angel_game.get(boolean_field, null)) != TYPE_BOOL:
			return false
	if not angel_game.get("week_id", null) is String or not angel_game.get("week_history", null) is Array:
		return false
	if not _is_nonempty_string_array(angel_game.get("searched_spots", null)):
		return false
	return true

func _is_valid_claimed_levels(value: Variant) -> bool:
	if not value is Array:
		return false
	var seen: Dictionary = {}
	for entry in value:
		if not _is_integer_number(entry):
			return false
		var level := int(entry)
		if level < 1 or level > 50 or seen.has(level):
			return false
		seen[level] = true
	return true

func _is_nonempty_string_array(value: Variant) -> bool:
	if not value is Array:
		return false
	for entry in value:
		if not entry is String or str(entry).strip_edges().is_empty():
			return false
	return true

func _is_number(value: Variant) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value))

func _is_integer_number(value: Variant) -> bool:
	return _is_number(value) and is_equal_approx(float(value), floor(float(value)))

func _safe_filename(filename: String) -> bool:
	return filename.begins_with(FILE_PREFIX) and filename.ends_with(".json") and not filename.contains("/") and not filename.contains("\\") and not filename.contains("..")

func _next_filename(timestamp: int) -> String:
	var suffix := 0
	while true:
		var candidate := "%s%d_%02d.json" % [FILE_PREFIX, timestamp, suffix]
		if not FileAccess.file_exists(BACKUP_DIR + "/" + candidate):
			return candidate
		suffix += 1
	return ""

func _prune_backups() -> void:
	var backups := list_backups()
	var retained: Dictionary = {}
	for index in range(mini(MAX_BACKUPS, backups.size())):
		retained[str(backups[index].get("filename", ""))] = true
	var directory := DirAccess.open(BACKUP_DIR)
	if directory == null:
		return
	for filename in directory.get_files():
		var is_backup_file := filename.begins_with(FILE_PREFIX) and (filename.ends_with(".json") or filename.ends_with(".tmp"))
		if not is_backup_file:
			continue
		if filename.ends_with(".json") and retained.has(filename):
			continue
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP_DIR + "/" + filename))

func _set_error(message: String) -> bool:
	last_error = message
	push_warning("BackupManager: " + message)
	return false
