extends SceneTree
## Validação estrutural do atlas territorial; não atribui bairros sem cartografia validada.

const ATLAS_PATH := "res://data/world/territorial_atlas.json"

func _initialize() -> void:
	var file := FileAccess.open(ATLAS_PATH, FileAccess.READ)
	if file == null:
		_fail("Não foi possível abrir o atlas: " + ATLAS_PATH)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("O atlas não contém um objeto JSON válido.")
		return
	var world: Dictionary = parsed.get("world_model", {})
	var zones: Array = world.get("zones", [])
	var factions: Array = world.get("factions", [])
	var gangs: Array = world.get("gangs", [])
	var neighborhoods: Array = world.get("neighborhoods", [])
	if zones.size() != 4:
		_fail("Esperadas 4 zonas; encontradas %d." % zones.size())
		return
	if factions.size() != 4:
		_fail("Esperadas 4 facções; encontradas %d." % factions.size())
		return
	if gangs.size() != 8:
		_fail("Esperadas 8 gangues; encontradas %d." % gangs.size())
		return
	if neighborhoods.size() != 15:
		_fail("Esperados 15 bairros fora do Centro; encontrados %d." % neighborhoods.size())
		return
	var zone_ids := {}
	for zone in zones:
		zone_ids[zone.get("id", "")] = true
		if not zone.has("faction_id") or zone.get("faction_id", "") == "":
			_fail("Zona sem facção dominante: " + str(zone))
			return
	var faction_ids := {}
	for faction in factions:
		faction_ids[faction.get("id", "")] = true
		if not zone_ids.has(faction.get("dominant_zone_id", "")):
			_fail("Facção aponta para zona inexistente: " + str(faction))
			return
		if faction.get("gang_ids", []).size() != 2:
			_fail("Cada facção deve conter exatamente duas gangues: " + str(faction.get("id", "")))
			return
	for gang in gangs:
		if not zone_ids.has(gang.get("zone_id", "")) or not faction_ids.has(gang.get("faction_id", "")):
			_fail("Gangue com vínculo territorial inválido: " + str(gang))
			return
	for neighborhood in neighborhoods:
		if neighborhood.get("zone_id", null) != null:
			_fail("Bairro foi atribuído antes da validação cartográfica: " + str(neighborhood.get("name", "")))
			return
	print("ATLAS_OK: Centro + 4 zonas + 4 facções + 8 gangues + 15 bairros pendentes de validação cartográfica.")
	quit(0)

func _fail(message: String) -> void:
	push_error("ATLAS_VALIDATION_FAILED: " + message)
	quit(1)
