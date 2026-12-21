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
	var timestamp := int(Time.get_unix_time_from_system())
	var filename := _next_filename(timestamp)
	var envelope := {
		"backup_version": BACKUP_VERSION,
		"created_at_unix": timestamp,
		"reason": reason,
		"checksum": _checksum(payload),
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
	if int(envelope.get("backup_version", -1)) != BACKUP_VERSION:
		return {"valid": false}
	var payload: Variant = envelope.get("save_data", null)
	if not payload is Dictionary or not _valid_save_payload(payload):
		return {"valid": false}
	if str(envelope.get("checksum", "")) != _checksum(payload):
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
	if int(payload.get("save_version", -1)) < 1 or int(payload.get("save_version", -1)) > int(SaveManager.SAVE_VERSION):
		return false
	if not payload.get("player", null) is Dictionary or not payload.get("world", null) is Dictionary:
		return false
	var player: Dictionary = payload["player"]
	if not player.get("position", null) is Array or player["position"].size() != 3:
		return false
	return true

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
	if backups.size() <= MAX_BACKUPS:
		return
	for index in range(MAX_BACKUPS, backups.size()):
		var filename := str(backups[index].get("filename", ""))
		if _safe_filename(filename):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP_DIR + "/" + filename))

func _set_error(message: String) -> bool:
	last_error = message
	push_warning("BackupManager: " + message)
	return false
