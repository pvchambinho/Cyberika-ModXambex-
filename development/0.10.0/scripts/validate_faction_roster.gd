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
	if str(parsed.get("schema_version", "")) != "1.0" or str(parsed.get("design_note", "")).is_empty():
		_fail("O roster deve declarar versão de esquema e nota de escopo ficcional.")
		return
	if str(parsed.get("status", "") ) != "creative_draft_pending_user_review":
		_fail("O roster deve permanecer identificado como rascunho aguardando revisão do usuário.")
		return
	var world_rules: Dictionary = parsed.get("world_rules", {})
	if int(world_rules.get("faction_count", 0)) != 4 or int(world_rules.get("gang_count", 0)) != 8 or int(world_rules.get("gangs_per_faction", 0)) != 2:
		_fail("As regras declaradas devem corresponder a quatro facções, oito gangues e duas por facção.")
		return
	if world_rules.get("neighborhood_assignments", "") != "pending_verified_cartography" or world_rules.get("central_core_is_not_a_faction_zone", false) != true:
		_fail("O roster não pode atribuir bairros reais nem transformar o Centro em zona de facção.")
		return
	var factions: Array = parsed.get("factions", [])
	var gangs: Array = parsed.get("gangs", [])
	if factions.size() != 4 or gangs.size() != 8:
		_fail("O rascunho precisa manter quatro facções e oito gangues.")
		return
	var faction_ids: Dictionary = {}
	var expected_faction_ids := ["faction_a", "faction_b", "faction_c", "faction_d"]
	var expected_zone_ids := ["zone_a", "zone_b", "zone_c", "zone_d"]
	var expected_gang_pairs := [["gang_a1", "gang_a2"], ["gang_b1", "gang_b2"], ["gang_c1", "gang_c2"], ["gang_d1", "gang_d2"]]
	for faction_index in range(factions.size()):
		var faction: Dictionary = factions[faction_index]
		var faction_id := str(faction.get("id", ""))
		if faction_id.is_empty() or faction_ids.has(faction_id):
			_fail("ID de facção vazio ou duplicado.")
			return
		if faction_id != expected_faction_ids[faction_index] or str(faction.get("zone_id", "")) != expected_zone_ids[faction_index]:
			_fail("IDs e zonas das quatro facções devem permanecer no pareamento canônico.")
			return
		for field in ["name", "identity", "visual_language", "combat_profile", "street_presence", "internal_tension"]:
			if str(faction.get(field, "")).strip_edges().is_empty():
				_fail("Campo criativo obrigatório ausente na facção %s: %s" % [faction_id, field])
				return
		faction_ids[faction_id] = 0
		var expected_pair: Array = expected_gang_pairs[faction_index]
		if faction.get("gang_ids", []) != expected_pair:
			_fail("Cada facção deve manter seu par canônico de gangues.")
			return
	var gang_ids: Dictionary = {}
	var allowed_archetypes := ["scout", "armored_guard", "technician", "bruiser", "disruptor", "infiltrator", "roadblocker", "raider"]
	var enemy_script: Script = load("res://scripts/enemy_controller.gd")
	if enemy_script == null:
		_fail("EnemyController não pôde ser carregado para validar os arquétipos.")
		return
	var expected_profile_keys := ["speed", "detection", "range", "damage", "interval"]
	var profile_signatures: Dictionary = {}
	var ranged_archetypes := ["technician", "disruptor"]
	for archetype in allowed_archetypes:
		var probe: CharacterBody3D = enemy_script.new()
		probe.set("combat_archetype", archetype)
		var profile: Dictionary = probe.call("_archetype_profile")
		var is_ranged := bool(probe.call("_is_ranged_archetype"))
		probe.free()
		if is_ranged != ranged_archetypes.has(archetype):
			_fail("Classificação de ataque à distância incorreta: " + archetype)
			return
		if profile.size() != expected_profile_keys.size():
			_fail("Perfil tático incompleto para o arquétipo: " + archetype)
			return
		var signature_parts: Array[String] = []
		for profile_key in expected_profile_keys:
			var multiplier := float(profile.get(profile_key, 0.0))
			if not profile.has(profile_key) or not is_finite(multiplier) or multiplier <= 0.0:
				_fail("Multiplicador tático inválido em %s: %s" % [archetype, profile_key])
				return
			signature_parts.append(str(multiplier))
		var signature := "|".join(signature_parts)
		if profile_signatures.has(signature):
			_fail("Dois arquétipos compartilham o mesmo perfil tático: " + archetype)
			return
		profile_signatures[signature] = archetype
		if archetype in ["technician", "disruptor"] and float(profile.get("range", 0.0)) < 2.5:
			_fail("Especialista de longo alcance sem distância tática suficiente: " + archetype)
			return
	var faction_membership: Dictionary = {}
	var archetype_counts: Dictionary = {}
	for faction in factions:
		var faction_id := str(faction.get("id", ""))
		var listed_gangs: Array = faction.get("gang_ids", [])
		if listed_gangs.size() != 2 or listed_gangs[0] == listed_gangs[1]:
			_fail("A lista de gangues da facção está vazia, duplicada ou incompleta: " + faction_id)
			return
		for listed_id in listed_gangs:
			var gang_key := str(listed_id)
			if faction_membership.has(gang_key):
				_fail("Uma gangue foi atribuída a mais de uma facção: " + gang_key)
				return
			faction_membership[gang_key] = faction_id
	for gang in gangs:
		var gang_id := str(gang.get("id", ""))
		var faction_id := str(gang.get("faction_id", ""))
		if gang_id.is_empty() or gang_ids.has(gang_id) or not faction_ids.has(faction_id):
			_fail("Gangue duplicada ou facção de referência inexistente.")
			return
		gang_ids[gang_id] = true
		for field in ["name", "role", "signature"]:
			if str(gang.get(field, "")).strip_edges().is_empty():
				_fail("Campo obrigatório ausente na gangue %s: %s" % [gang_id, field])
				return
		if str(faction_membership.get(gang_id, "")) != faction_id:
			_fail("A lista de membros da facção diverge da gangue: " + gang_id)
			return
		if str(gang.get("zone_id", "")) != str(_faction_zone(factions, faction_id)):
			_fail("Gangue atribuída a uma zona diferente da sua facção: " + gang_id)
			return
		var archetype := str(gang.get("combat_archetype", ""))
		if not allowed_archetypes.has(archetype):
			_fail("Arquétipo de combate não implementado no EnemyController: " + gang_id)
			return
		archetype_counts[archetype] = int(archetype_counts.get(archetype, 0)) + 1
		faction_ids[faction_id] = int(faction_ids[faction_id]) + 1
	for archetype in allowed_archetypes:
		if int(archetype_counts.get(archetype, 0)) != 1:
			_fail("Cada arquétipo deve pertencer a exatamente uma gangue; ocorrência inválida: " + archetype)
			return
	if faction_membership.size() != gangs.size():
		_fail("A lista de membros das facções não corresponde ao total de gangues.")
		return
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
		if atlas_faction.is_empty() or str(atlas_faction.get("name", "")) != str(faction.get("name", "")) or str(atlas_faction.get("dominant_zone_id", "")) != str(faction.get("zone_id", "")) or atlas_faction.get("gang_ids", []) != faction.get("gang_ids", []):
			_fail("Nome ou zona da facção diverge entre roster e atlas: " + str(faction.get("id", "")))
			return
	for gang in gangs:
		var atlas_gang: Dictionary = {}
		for candidate in atlas_gangs:
			if str(candidate.get("id", "")) == str(gang.get("id", "")):
				atlas_gang = candidate
				break
		if atlas_gang.is_empty() or str(atlas_gang.get("name", "")) != str(gang.get("name", "")) or str(atlas_gang.get("faction_id", "")) != str(gang.get("faction_id", "")) or str(atlas_gang.get("zone_id", "")) != str(gang.get("zone_id", "")):
			_fail("Nome ou facção da gangue diverge entre roster e atlas: " + str(gang.get("id", "")))
			return
	print("FACTION_ROSTER_OK: 4 fictional factions, 8 gangs, 2 per faction; cartography untouched.")
	quit(0)

func _faction_zone(factions: Array, faction_id: String) -> String:
	for faction in factions:
		if str(faction.get("id", "")) == faction_id:
			return str(faction.get("zone_id", ""))
	return ""

func _fail(message: String) -> void:
	push_error("FACTION_ROSTER_VALIDATION_FAILED: " + message)
	quit(1)
