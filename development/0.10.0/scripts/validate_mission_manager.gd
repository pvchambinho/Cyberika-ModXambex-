extends Node
## Valida aceitação, progressão, desbloqueio e resgate idempotente de missões.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	SaveManager.new_game()
	MissionManager.initialize_campaign()
	await get_tree().process_frame
	var snapshot := MissionManager.get_mission_snapshot()
	if snapshot.size() != 11 or snapshot[0].get("status", "") != "active":
		_fail("a missão introdutória não foi aceita automaticamente")
		return
	if MissionManager.report_event("unrelated_event", 1) != 0:
		_fail("evento desconhecido avançou missão")
		return
	var before_invalid_events: Dictionary = SaveManager.state.duplicate(true)
	if MissionManager.report_event("raider_defeated", 0) != 0 or MissionManager.report_event("raider_defeated", -2) != 0:
		_fail("evento com quantidade zero ou negativa foi aceito")
		return
	if SaveManager.state != before_invalid_events:
		_fail("evento inválido alterou o progresso salvo")
		return
	if MissionManager.accept_mission("street_cleanup") or MissionManager.accept_mission("mission_that_does_not_exist"):
		_fail("missão bloqueada ou inexistente foi aceita")
		return
	var before_failed_event: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if MissionManager.report_event("raider_defeated", 3) != 0:
		_fail("evento foi aceito mesmo quando a persistência falhou")
		return
	if SaveManager.state != before_failed_event:
		_fail("falha ao persistir evento não restaurou o estado anterior")
		return
	SaveManager.save_write_blocked = false
	if MissionManager.report_event("raider_defeated", 3) != 3:
		_fail("derrotar três saqueadores não avançou o objetivo")
		return
	if MissionManager.get_mission_snapshot()[0].get("status", "") != "ready":
		_fail("objetivo concluído não liberou resgate")
		return
	var before_overflow_claim: Dictionary = SaveManager.state.duplicate(true)
	var overflow_player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	overflow_player["credits"] = 9223372036854775807
	SaveManager.state["player"] = overflow_player
	var overflow_state: Dictionary = SaveManager.state.duplicate(true)
	if MissionManager.claim_reward("first_contact") or SaveManager.state != overflow_state:
		_fail("recompensa de missão permitiu overflow de Créditos ou mutação parcial")
		return
	SaveManager.state = before_overflow_claim
	var credits_before := int(SaveManager.state.get("player", {}).get("credits", 0))
	var level_before := int(SaveManager.state.get("player", {}).get("level", 1))
	var max_hp_before := int(SaveManager.state.get("player", {}).get("max_hp", 100))
	var state_before_failed_claim := SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if MissionManager.claim_reward("first_contact"):
		_fail("resgate foi aceito mesmo com gravação bloqueada")
		return
	if SaveManager.state != state_before_failed_claim:
		_fail("falha de gravação não reverteu créditos, XP, itens e estado da missão")
		return
	SaveManager.save_write_blocked = false
	if not MissionManager.claim_reward("first_contact"):
		_fail("recompensa da missão introdutória não foi resgatada")
		return
	if MissionManager.claim_reward("first_contact"):
		_fail("recompensa da missão foi duplicada")
		return
	var player: Dictionary = SaveManager.state.get("player", {})
	if int(player.get("credits", 0)) != credits_before + 300 or int(player.get("level", 1)) != level_before + 1 or int(player.get("max_hp", 100)) != max_hp_before + 10:
		_fail("créditos ou XP da missão não foram concedidos corretamente")
		return
	if SaveManager.get_inventory_quantity("scrap") != 5:
		_fail("itens da recompensa não foram adicionados ao inventário")
		return
	if int(PremiumPassManager.get_snapshot().get("xp", 0)) != 100:
		_fail("resgate da missão introdutória não concedeu XP ao Passe")
		return
	snapshot = MissionManager.get_mission_snapshot()
	if snapshot[0].get("status", "") != "completed" or snapshot[1].get("status", "") != "active":
		_fail("missão seguinte não foi desbloqueada após resgate")
		return
	if MissionManager.report_event("street_search_completed", 2) != 2:
		_fail("evento de busca não avançou a missão seguinte")
		return
	if not MissionManager.claim_reward("street_cleanup"):
		_fail("recompensa do contrato de rua não pôde ser resgatada")
		return
	if SaveManager.get_inventory_quantity("ammo_cell") != 2:
		_fail("recompensa de células de energia não foi adicionada")
		return
	if int(PremiumPassManager.get_snapshot().get("xp", 0)) != 160:
		_fail("resgate do contrato de rua não concedeu XP ao Passe")
		return
	# Quatro contratos territoriais são desbloqueados após a limpeza de rua.
	var faction_contracts := {
		"north_gate_clearance": ["gang_defeated_gang_a1", "gang_defeated_gang_a2"],
		"east_scrap_route": ["gang_defeated_gang_b1", "gang_defeated_gang_b2"],
		"south_signal_break": ["gang_defeated_gang_c1", "gang_defeated_gang_c2"],
		"west_tide_route": ["gang_defeated_gang_d1", "gang_defeated_gang_d2"]
	}
	var contract_status: Dictionary = {}
	for entry in MissionManager.get_mission_snapshot():
		contract_status[str(entry.get("id", ""))] = str(entry.get("status", ""))
	for contract_id in faction_contracts:
		if str(contract_status.get(contract_id, "")) != "active":
			_fail("Contrato territorial não foi desbloqueado: " + str(contract_id))
			return
		for event_id in faction_contracts[contract_id]:
			if MissionManager.report_event(str(event_id), 1) != 1:
				_fail("Derrotar a gangue não avançou o contrato: " + str(event_id))
				return
		if not MissionManager.claim_reward(str(contract_id)):
			_fail("Recompensa do contrato territorial não foi resgatada: " + str(contract_id))
			return
	var contact_script: Script = load("res://scripts/street_contact.gd")
	# A campanha territorial desbloqueia a história de Downtown e a primeira noite no Jogo do Anjo.
	var post_contract_status: Dictionary = {}
	for entry in MissionManager.get_mission_snapshot():
		post_contract_status[str(entry.get("id", ""))] = str(entry.get("status", ""))
	if str(post_contract_status.get("angel_welcome", "")) != "active":
		_fail("concluir as quatro facções não desbloqueou o encontro com o Anjo")
		return
	var angel_contact = contact_script.new()
	angel_contact.contact_id = "angel_owner"
	if angel_contact.interact_with_contact() != 1:
		_fail("conversa com o Anjo não avançou a missão de Downtown")
		return
	angel_contact.free()
	if not MissionManager.claim_reward("angel_welcome"):
		_fail("recompensa do encontro com o Anjo não foi resgatada")
		return
	post_contract_status.clear()
	for entry in MissionManager.get_mission_snapshot():
		post_contract_status[str(entry.get("id", ""))] = str(entry.get("status", ""))
	if str(post_contract_status.get("angel_search_challenge", "")) != "active":
		_fail("encontro com o Anjo não desbloqueou o desafio de busca")
		return
	if MissionManager.report_event("street_search_completed", 3) != 3:
		_fail("buscas não avançaram o desafio da primeira noite")
		return
	if not MissionManager.claim_reward("angel_search_challenge"):
		_fail("recompensa da primeira noite não foi resgatada")
		return
	if int(PremiumPassManager.get_snapshot().get("xp", 0)) != 1020:
		_fail("recompensas da campanha e do encontro com Tio Lulu não acumularam XP correto no Passe")
		return
	# A campanha segue com três encontros de serviço, acionados pela interação real dos contatos.
	var post_angel_status: Dictionary = {}
	for entry in MissionManager.get_mission_snapshot():
		post_angel_status[str(entry.get("id", ""))] = str(entry.get("status", ""))
	if str(post_angel_status.get("market_introduction", "")) != "active":
		_fail("concluir a primeira noite não desbloqueou a apresentação de Maya")
		return
	var maya_contact = contact_script.new()
	maya_contact.contact_id = "maya"
	if maya_contact.interact_with_contact() != 1 or not MissionManager.claim_reward("market_introduction"):
		_fail("interação com Maya não concluiu a missão do mercado")
		return
	maya_contact.free()
	post_angel_status.clear()
	for entry in MissionManager.get_mission_snapshot():
		post_angel_status[str(entry.get("id", ""))] = str(entry.get("status", ""))
	if str(post_angel_status.get("clinic_introduction", "")) != "active":
		_fail("conversar com Maya não desbloqueou a apresentação de Dr. Ícaro")
		return
	var doctor_contact = contact_script.new()
	doctor_contact.contact_id = "dr_icaro"
	if doctor_contact.interact_with_contact() != 1 or not MissionManager.claim_reward("clinic_introduction"):
		_fail("interação com Dr. Ícaro não concluiu a missão da clínica")
		return
	doctor_contact.free()
	post_angel_status.clear()
	for entry in MissionManager.get_mission_snapshot():
		post_angel_status[str(entry.get("id", ""))] = str(entry.get("status", ""))
	if str(post_angel_status.get("razor_contract_board", "")) != "active":
		_fail("conversar com Dr. Ícaro não desbloqueou a apresentação de Razor")
		return
	var razor_contact = contact_script.new()
	razor_contact.contact_id = "razor"
	if razor_contact.interact_with_contact() != 1 or not MissionManager.claim_reward("razor_contract_board"):
		_fail("interação com Razor não concluiu a missão do quadro de contratos")
		return
	razor_contact.free()
	if int(PremiumPassManager.get_snapshot().get("xp", 0)) != 1280:
		_fail("as três missões de contato não concederam o XP esperado ao Passe")
		return
	var manager_script: Script = load("res://scripts/save_manager.gd")
	var restored: Node = manager_script.new()
	get_tree().root.add_child(restored)
	await get_tree().process_frame
	var completed: Array = restored.state.get("world", {}).get("completed_missions", [])
	if not completed.has("first_contact") or not completed.has("street_cleanup") or completed.size() != 11:
		_fail("missões concluídas não sobreviveram ao recarregamento do save")
		return
	restored.queue_free()
	# Quantidades extremas devem completar objetivos sem overflow nem progresso negativo.
	SaveManager.new_game()
	if not MissionManager.initialize_campaign():
		_fail("não foi possível reinicializar campanha para teste de quantidade extrema")
		return
	if MissionManager.report_event("raider_defeated", 1) != 1:
		_fail("evento inicial não avançou antes do teste de quantidade extrema")
		return
	if MissionManager.report_event("raider_defeated", 2147483647) != 2:
		_fail("quantidade extrema não foi limitada ao progresso restante do objetivo")
		return
	var extreme_snapshot := MissionManager.get_mission_snapshot()
	if extreme_snapshot[0].get("status", "") != "ready" or str(extreme_snapshot[0].get("objectives", [])[0]) != "Saqueadores derrotados: 3/3":
		_fail("quantidade extrema corrompeu o progresso ou não concluiu o objetivo")
		return
	# XP e HP corrompidos próximos ao limite de int64 não podem transbordar durante o level-up.
	var extreme_player := {"level": 1, "experience": 9223372036854775807, "max_hp": 9223372036854775807, "hp": 9223372036854775807}
	MissionManager.grant_experience(extreme_player, 9223372036854775807)
	if int(extreme_player.get("level", 0)) != 999 or int(extreme_player.get("experience", -1)) != 0 or int(extreme_player.get("max_hp", 0)) > MissionManager.MAX_PLAYER_HP:
		_fail("recompensa extrema de XP ou HP ultrapassou os limites seguros da campanha")
		return
	# Simula um save 0.9.3 que já concluiu o contrato principal.
	SaveManager.new_game()
	var legacy_world: Dictionary = SaveManager.state.get("world", {})
	legacy_world["mission_complete"] = true
	legacy_world["missions"] = {}
	legacy_world["completed_missions"] = []
	SaveManager.state["world"] = legacy_world
	MissionManager.initialize_campaign()
	snapshot = MissionManager.get_mission_snapshot()
	if snapshot[0].get("status", "") != "completed" or snapshot[1].get("status", "") != "active":
		_fail("save legado com contrato concluído não foi preservado sem repetição")
		return
	if MissionManager.claim_reward("first_contact"):
		_fail("migração concedeu novamente a recompensa do contrato legado")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.bak"))
	print("MISSION_MANAGER_OK: campaign, faction contracts, Downtown story, contact events, rewards, anti-duplication and persistence.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("MISSION_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
