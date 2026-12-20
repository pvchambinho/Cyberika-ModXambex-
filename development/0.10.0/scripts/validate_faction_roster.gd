extends SceneTree
## Valida o rascunho das quatro facções e oito gangues sem atribuir bairros reais.

func _initialize() -> void:
	var file := FileAccess.open("res://data/world/faction_roster_draft.json", FileAccess.READ)
	if file == null:
		_fail("Arquivo de facções não encontrado.")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		_fail("JSON de facções inválido.")
		return
	var factions: Array = parsed.get("factions", [])
	var gangs: Array = parsed.get("gangs", [])
	if factions.size() != 4 or gangs.size() != 8:
		_fail("O rascunho precisa manter quatro facções e oito gangues.")
		return
	var faction_ids: Dictionary = {}
	for faction in factions:
		var faction_id := str(faction.get("id", ""))
		if faction_id.is_empty() or faction_ids.has(faction_id):
			_fail("ID de facção vazio ou duplicado.")
			return
		faction_ids[faction_id] = 0
		if str(faction.get("zone_id", "")).is_empty() or faction.get("gang_ids", []).size() != 2:
			_fail("Cada facção deve dominar uma zona e conter duas gangues.")
			return
	var gang_ids: Dictionary = {}
	for gang in gangs:
		var gang_id := str(gang.get("id", ""))
		var faction_id := str(gang.get("faction_id", ""))
		if gang_id.is_empty() or gang_ids.has(gang_id) or not faction_ids.has(faction_id):
			_fail("Gangue duplicada ou facção de referência inexistente.")
			return
		gang_ids[gang_id] = true
		faction_ids[faction_id] = int(faction_ids[faction_id]) + 1
	for faction_id in faction_ids:
		if int(faction_ids[faction_id]) != 2:
			_fail("Uma facção não possui exatamente duas gangues.")
			return
	var atlas_file := FileAccess.open("res://data/world/territorial_atlas.json", FileAccess.READ)
	if atlas_file == null:
		_fail("Atlas territorial não encontrado.")
		return
	var atlas = JSON.parse_string(atlas_file.get_as_text())
	atlas_file.close()
	if not atlas is Dictionary:
		_fail("Atlas territorial inválido.")
		return
	var atlas_factions: Array = atlas.get("world_model", {}).get("factions", [])
	var atlas_gangs: Array = atlas.get("world_model", {}).get("gangs", [])
	for faction in factions:
		var atlas_faction: Dictionary = {}
		for candidate in atlas_factions:
			if str(candidate.get("id", "")) == str(faction.get("id", "")):
				atlas_faction = candidate
				break
		if atlas_faction.is_empty() or str(atlas_faction.get("name", "")) != str(faction.get("name", "")) or str(atlas_faction.get("dominant_zone_id", "")) != str(faction.get("zone_id", "")):
			_fail("Nome ou zona da facção diverge entre roster e atlas: " + str(faction.get("id", "")))
			return
	for gang in gangs:
		var atlas_gang: Dictionary = {}
		for candidate in atlas_gangs:
			if str(candidate.get("id", "")) == str(gang.get("id", "")):
				atlas_gang = candidate
				break
		if atlas_gang.is_empty() or str(atlas_gang.get("name", "")) != str(gang.get("name", "")) or str(atlas_gang.get("faction_id", "")) != str(gang.get("faction_id", "")):
			_fail("Nome ou facção da gangue diverge entre roster e atlas: " + str(gang.get("id", "")))
			return
	print("FACTION_ROSTER_OK: 4 fictional factions, 8 gangs, 2 per faction; cartography untouched.")
	quit(0)

func _fail(message: String) -> void:
	push_error("FACTION_ROSTER_VALIDATION_FAILED: " + message)
	quit(1)
