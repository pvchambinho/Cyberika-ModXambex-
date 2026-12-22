extends SceneTree
## Testa gravação, restauração e recuperação por backup.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var manager_script: Script = load("res://scripts/save_manager.gd")
	var first: Node = manager_script.new()
	root.add_child(first)
	await process_frame
	first.new_game()
	if first.get_inventory_quantity("medkit") != 2 or first.get_inventory_quantity("scrap") != 3:
		_fail("inventário inicial da campanha não foi configurado")
		return
	# Stack arithmetic must reject signed 64-bit overflow without mutating state.
	var max_item_quantity: int = 9223372036854775807
	var overflow_player: Dictionary = first.state.get("player", {}).duplicate(true)
	var overflow_inventory: Array = overflow_player.get("inventory", []).duplicate(true)
	overflow_inventory[0]["quantity"] = max_item_quantity - 2
	overflow_player["inventory"] = overflow_inventory
	first.state["player"] = overflow_player
	if not first.add_inventory_item("medkit", 2) or first.get_inventory_quantity("medkit") != max_item_quantity:
		_fail("inventário não aceitou corretamente o limite inteiro válido")
		return
	var inventory_at_limit: Dictionary = first.state.duplicate(true)
	if first.add_inventory_item("medkit", 1) or first.state != inventory_at_limit:
		_fail("inventário permitiu overflow ou alterou o estado após rejeitar a soma")
		return
	var overflow_home: Dictionary = first.state.get("home", {}).duplicate(true)
	overflow_home["storage"] = [{"id": "overflow_probe", "quantity": max_item_quantity}]
	first.state["home"] = overflow_home
	var home_at_limit: Dictionary = first.state.duplicate(true)
	if first.store_home_item("overflow_probe", 1) or first.state != home_at_limit:
		_fail("armazenamento residencial permitiu overflow ou alterou o estado após rejeitar a soma")
		return
	var corrupt_player: Dictionary = first.state.get("player", {}).duplicate(true)
	var corrupt_inventory: Array = corrupt_player.get("inventory", []).duplicate(true)
	corrupt_inventory[0]["quantity"] = -1
	corrupt_player["inventory"] = corrupt_inventory
	first.state["player"] = corrupt_player
	if first.remove_inventory_item("medkit", 1):
		_fail("inventário permitiu consumir uma pilha com quantidade corrompida")
		return
	var corrupt_home: Dictionary = first.state.get("home", {}).duplicate(true)
	corrupt_home["storage"] = [{"id": "corrupt_probe", "quantity": -1}]
	first.state["home"] = corrupt_home
	if first.take_home_item("corrupt_probe", 1):
		_fail("armazenamento residencial permitiu retirar uma pilha com quantidade corrompida")
		return
	first.new_game()
	# Nested save fields with the wrong JSON type must be reset safely,
	# while valid sibling progress is preserved.
	var malformed_save: Dictionary = {
		"player": {"inventory": "corrupted", "credits": 321},
		"home": "corrupted",
		"premium_pass": {"xp": "not-a-number"},
		"world": {"completed_missions": 17}
	}
	first.call("_merge_defaults", malformed_save, first.call("_default_state"))
	var normalized_player: Dictionary = malformed_save.get("player", {})
	var normalized_pass: Dictionary = malformed_save.get("premium_pass", {})
	var normalized_world: Dictionary = malformed_save.get("world", {})
	if not normalized_player.get("inventory", null) is Array or int(normalized_player.get("credits", 0)) != 321:
		_fail("normalização do inventário inválido falhou ou apagou créditos válidos")
		return
	if not malformed_save.get("home", null) is Dictionary or not normalized_pass.get("xp", null) is int:
		_fail("normalização de estruturas residenciais ou Premium Pass falhou")
		return
	if not normalized_world.get("completed_missions", null) is Array:
		_fail("normalização de progresso de missões inválido falhou")
		return
	var numeric_save: Dictionary = {
		"player": {"credits": 321.0},
		"premium_pass": {"xp": 125.0, "level": 1.0}
	}
	first.call("_merge_defaults", numeric_save, first.call("_default_state"))
	var numeric_player: Dictionary = numeric_save.get("player", {})
	var numeric_pass: Dictionary = numeric_save.get("premium_pass", {})
	if int(numeric_player.get("credits", 0)) != 321 or int(numeric_pass.get("xp", 0)) != 125 or int(numeric_pass.get("level", 0)) != 1:
		_fail("normalização descartou valores numéricos JSON decodificados como float")
		return
	# Residential storage rejects invalid requests and enforces unique-slot capacity.
	var storage_probe: Node = manager_script.new()
	root.add_child(storage_probe)
	await process_frame
	storage_probe.new_game()
	var storage_before: Array = storage_probe.get_home_storage()
	if storage_probe.store_home_item("", 1) or storage_probe.store_home_item("   ", 1) or storage_probe.store_home_item("medkit", 0) or storage_probe.store_home_item("medkit", -1):
		_fail("armazenamento aceitou identificador vazio ou quantidade inválida")
		return
	if storage_probe.get_home_storage() != storage_before:
		_fail("solicitação inválida alterou o armazenamento residencial")
		return
	for slot_index in range(40):
		if not storage_probe.store_home_item("capacity_probe_%02d" % slot_index, 1):
			_fail("armazenamento recusou um slot válido antes de atingir a capacidade")
			return
	if storage_probe.store_home_item("capacity_overflow", 1):
		_fail("armazenamento excedeu a capacidade de 40 slots únicos")
		return
	if storage_probe.store_home_item("capacity_probe_00", 2) != true or int(storage_probe.get_home_storage()[0].get("quantity", 0)) != 3:
		_fail("armazenamento não permitiu empilhar itens em um slot já existente")
		return
	if storage_probe.get_home_storage().size() != 40:
		_fail("operação de capacidade alterou a quantidade de slots")
		return
	var stacked_before: Array = storage_probe.get_home_storage()
	if storage_probe.take_home_item("capacity_probe_00", 0) or storage_probe.take_home_item("capacity_probe_00", -1) or storage_probe.take_home_item("missing_capacity_item", 1) or storage_probe.take_home_item("capacity_probe_00", 4):
		_fail("retirada residencial aceitou quantidade inválida, item ausente ou saldo insuficiente")
		return
	if storage_probe.get_home_storage() != stacked_before:
		_fail("retirada residencial inválida alterou o armazenamento")
		return
	if not storage_probe.take_home_item("capacity_probe_00", 2) or int(storage_probe.get_home_storage()[0].get("quantity", 0)) != 1:
		_fail("retirada parcial não preservou o saldo do slot")
		return
	if not storage_probe.take_home_item("capacity_probe_00", 1) or storage_probe.get_home_storage().size() != 39:
		_fail("retirada integral não removeu o slot vazio")
		return
	storage_probe.queue_free()
	first.set_player_transform("lagoa_da_porta_home", Vector3(12.5, 0.0, -7.25), 1.2)
	first.set_currency(1250, 3, 9)
	if not first.store_home_item("medkit", 4):
		_fail("não foi possível guardar item residencial")
		return
	if not first.save_game():
		_fail("save_game retornou false")
		return
	var save_path := ProjectSettings.globalize_path("user://tobias_city_save.json")
	var backup_path := ProjectSettings.globalize_path("user://tobias_city_save.bak")
	var updated_player: Dictionary = first.state.get("player", {}).duplicate(true)
	updated_player["credits"] = 1300
	first.state["player"] = updated_player
	if not first.save_game():
		_fail("segunda gravação não conseguiu atualizar o save.")
		return
	var backup_source := FileAccess.open("user://tobias_city_save.bak", FileAccess.READ)
	if backup_source == null:
		_fail("segunda gravação não manteve o save anterior como backup.")
		return
	var backup_json := backup_source.get_as_text()
	backup_source.close()
	var backup_data = JSON.parse_string(backup_json)
	if not backup_data is Dictionary or int(backup_data.get("player", {}).get("credits", -1)) != 1250:
		_fail("backup automático não preservou a versão anterior do progresso.")
		return
	var damaged := FileAccess.open("user://tobias_city_save.json", FileAccess.WRITE)
	damaged.store_string("{corrupted save")
	damaged.close()
	var second: Node = manager_script.new()
	root.add_child(second)
	await process_frame
	var restored: Vector3 = second.get_player_position()
	var player_data: Dictionary = second.state.get("player", {})
	if not restored.is_equal_approx(Vector3(12.5, 0.0, -7.25)):
		_fail("posição não foi recuperada do backup")
		return
	if int(player_data.get("credits", -1)) != 1250 or int(player_data.get("hypercoins", -1)) != 3 or int(player_data.get("angel_tokens", -1)) != 9:
		_fail("moedas não foram recuperadas do backup")
		return
	if not FileAccess.file_exists("user://tobias_city_save.json") or not FileAccess.file_exists("user://tobias_city_save.bak"):
		_fail("recuperação não restaurou o arquivo principal e preservou o backup.")
		return
	var repaired_file := FileAccess.open("user://tobias_city_save.json", FileAccess.READ)
	var repaired_data = JSON.parse_string(repaired_file.get_as_text())
	repaired_file.close()
	if not repaired_data is Dictionary or int(repaired_data.get("player", {}).get("credits", -1)) != 1250:
		_fail("arquivo principal não foi reparado a partir do backup.")
		return
	var stored: Array = second.get_home_storage()
	if stored.size() != 1 or stored[0].get("id", "") != "medkit" or int(stored[0].get("quantity", 0)) != 4:
		_fail("armazenamento residencial não foi persistido")
		return
	if not second.withdraw_home_item("medkit", 2) or int(second.get_home_storage()[0].get("quantity", 0)) != 2:
		_fail("transferência do armazenamento para o inventário falhou")
		return
	if second.get_inventory_quantity("medkit") != 4:
		_fail("inventário não recebeu os itens retirados da residência")
		return
	if not second.deposit_inventory_item("scrap", 2) or second.get_inventory_quantity("scrap") != 1:
		_fail("depósito do inventário no armazenamento falhou")
		return
	# Failed persistence must roll back both sides of each residential transfer.
	second.set("save_write_blocked", true)
	var transfer_state_before: Dictionary = second.state.duplicate(true)
	if second.withdraw_home_item("medkit", 1):
		_fail("retirada residencial ignorou bloqueio de gravação")
		return
	if second.state != transfer_state_before:
		_fail("retirada residencial não reverteu o estado após falha de gravação")
		return
	if second.deposit_inventory_item("scrap", 1):
		_fail("depósito residencial ignorou bloqueio de gravação")
		return
	if second.state != transfer_state_before:
		_fail("depósito residencial não reverteu o estado após falha de gravação")
		return
	second.set("save_write_blocked", false)
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(backup_path)
	var legacy_file := FileAccess.open("user://tobias_city_save.json", FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({"save_version": 1, "player": {"credits": 999, "scene_id": "lagoa_da_porta_outside"}}))
	legacy_file.close()
	var migrated: Node = manager_script.new()
	root.add_child(migrated)
	await process_frame
	var migrated_player: Dictionary = migrated.state.get("player", {})
	if int(migrated.state.get("save_version", 0)) != 2 or int(migrated_player.get("credits", 0)) != 999:
		_fail("migração de salvamento v1 para v2 perdeu dados.")
		return
	if int(migrated_player.get("hp", 0)) != 100 or migrated.get_inventory_quantity("medkit") != 2:
		_fail("migração não preencheu os novos dados de campanha.")
		return
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(backup_path)
	migrated.queue_free()

	# Fixture in the exact flat save_schema_version format written by 0.9.3.
	var legacy_backup_path := ProjectSettings.globalize_path("user://tobias_city_save.0.9.3.bak")
	if FileAccess.file_exists("user://tobias_city_save.0.9.3.bak"):
		DirAccess.remove_absolute(legacy_backup_path)
	var legacy_fixture := {
		"save_schema_version": 2,
		"hp": 67,
		"max_hp": 120,
		"credits": 4321,
		"hypercoins": 7,
		"archangel_tokens": 19,
		"angel_points": 840,
		"angel_shared_points": 5100,
		"angel_personal_claimed": true,
		"angel_shared_claimed": false,
		"angel_rank_reward_claimed": true,
		"angel_week_id": "WEEK-2026-12-14",
		"angel_week_history": [{"week": "WEEK-2026-12-07", "points": 650}],
		"searched_spots": ["bin_01", "container_04"],
		"mod_assist_enabled": false,
		"xp": 275,
		"level": 4,
		"kills": 23,
		"mission_complete": true,
		"razor_reward_claimed": true,
		"player_x": 14.5,
		"player_y": 8.25,
		"district_id": "industrial",
		"interior_id": "workshop",
		"outdoor_x": 12.0,
		"outdoor_y": 9.0,
		"interior_rewards": {"workshop": true},
		"district_kills": {"centro": 3, "industrial": 8, "porto": 2},
		"district_contract_claimed": {"centro": true, "industrial": false, "porto": true},
		"inventory": [{"id": "medkit", "name": "Injetor médico", "description": "Recupera 45 pontos de vida.", "qty": 5}, {"id": "scrap", "name": "Sucata eletrônica", "description": "Peças para fabricação.", "qty": 11}],
		"equipped_weapon": "pistol_mk2",
		"armor_level": 6
	}
	var legacy_text := JSON.stringify(legacy_fixture)
	var legacy_093_file := FileAccess.open("user://tobias_city_save.json", FileAccess.WRITE)
	legacy_093_file.store_string(legacy_text)
	legacy_093_file.close()
	var legacy_manager: Node = manager_script.new()
	root.add_child(legacy_manager)
	await process_frame
	var legacy_player: Dictionary = legacy_manager.state.get("player", {})
	var legacy_world: Dictionary = legacy_manager.state.get("world", {})
	var legacy_angel: Dictionary = legacy_manager.state.get("angel_game", {})
	if int(legacy_manager.state.get("save_version", 0)) != 2:
		_fail("save flat 0.9.3 não foi convertido para o schema 0.10.0")
		return
	if int(legacy_player.get("credits", 0)) != 4321 or int(legacy_player.get("angel_tokens", 0)) != 19 or int(legacy_player.get("experience", 0)) != 275:
		_fail("migração 0.9.3 perdeu moedas, Fichas do Arcanjo ou XP")
		return
	if int(legacy_player.get("hp", 0)) != 67 or int(legacy_player.get("max_hp", 0)) != 120 or legacy_manager.get_inventory_quantity("medkit") != 5 or legacy_manager.get_inventory_quantity("scrap") != 11:
		_fail("migração 0.9.3 perdeu vida ou inventário")
		return
	if str(legacy_world.get("district_id", "")) != "industrial" or not bool(legacy_world.get("mission_complete", false)) or str(legacy_world.get("legacy_interior_id", "")) != "workshop":
		_fail("migração 0.9.3 perdeu distrito, missão ou interior")
		return
	if int(legacy_angel.get("points", 0)) != 840 or int(legacy_angel.get("shared_points", 0)) != 5100 or not bool(legacy_angel.get("personal_claimed", false)):
		_fail("migração 0.9.3 perdeu progresso ou resgates do Jogo do Anjo")
		return
	if not FileAccess.file_exists("user://tobias_city_save.0.9.3.bak"):
		_fail("o arquivo legado original não foi preservado em backup permanente")
		return
	var preserved := FileAccess.open("user://tobias_city_save.0.9.3.bak", FileAccess.READ)
	var preserved_text := preserved.get_as_text()
	preserved.close()
	if preserved_text != legacy_text:
		_fail("o backup permanente não corresponde ao save original 0.9.3")
		return
	if not legacy_manager.save_game():
		_fail("não foi possível gravar o save já migrado")
		return
	var migrated_disk := FileAccess.open("user://tobias_city_save.json", FileAccess.READ)
	var migrated_disk_parser := JSON.new()
	var migrated_disk_result := migrated_disk_parser.parse(migrated_disk.get_as_text())
	migrated_disk.close()
	if migrated_disk_result != OK or not migrated_disk_parser.data is Dictionary or not migrated_disk_parser.data.has("player"):
		_fail("o novo save não foi gravado no schema aninhado 0.10.0")
		return
	# Saves antigos inconsistentes não podem carregar HP acima do máximo.
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(backup_path)
	DirAccess.remove_absolute(legacy_backup_path)
	var overcap_legacy: Dictionary = legacy_fixture.duplicate(true)
	overcap_legacy["hp"] = 150
	overcap_legacy["max_hp"] = 120
	var overcap_file := FileAccess.open("user://tobias_city_save.json", FileAccess.WRITE)
	overcap_file.store_string(JSON.stringify(overcap_legacy))
	overcap_file.close()
	var overcap_manager: Node = manager_script.new()
	root.add_child(overcap_manager)
	await process_frame
	var overcap_player: Dictionary = overcap_manager.state.get("player", {})
	if int(overcap_player.get("hp", -1)) != 120 or int(overcap_player.get("max_hp", -1)) != 120:
		_fail("migração permitiu integridade acima do máximo")
		return
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(backup_path)
	DirAccess.remove_absolute(legacy_backup_path)
	overcap_manager.queue_free()
	legacy_manager.queue_free()
	first.queue_free()
	second.queue_free()
	# Dedicated BackupManager integrity, restore and retention coverage.
	var save_singleton: Node = root.get_node_or_null("SaveManager")
	if save_singleton == null:
		_fail("autoload SaveManager indisponível para validar BackupManager")
		return
	var backup_script: Script = load("res://scripts/backup_manager.gd")
	var backup_manager: Node = backup_script.new()
	root.add_child(backup_manager)
	await process_frame
	save_singleton.call("new_game")
	save_singleton.call("set_currency", 777, 4, 12)
	if not bool(save_singleton.call("save_game")):
		_fail("não foi possível preparar o save para o teste de backup")
		return
	if not bool(backup_manager.call("create_backup", "validacao")):
		_fail("BackupManager não criou uma cópia válida")
		return
	var initial_backups: Array = backup_manager.call("list_backups")
	if initial_backups.is_empty():
		_fail("BackupManager não listou a cópia recém-criada")
		return
	var protected_filename := str(initial_backups[0].get("filename", ""))
	if not bool(backup_manager.call("verify_backup", protected_filename)):
		_fail("checksum SHA-256 rejeitou um backup recém-criado")
		return
	# Envelope metadata is part of backup integrity, not merely display information.
	var envelope_probe := FileAccess.open("user://backups/" + protected_filename, FileAccess.READ)
	if envelope_probe == null:
		_fail("não foi possível abrir o envelope para validar metadados")
		return
	var envelope_parser := JSON.new()
	var envelope_parse_result := envelope_parser.parse(envelope_probe.get_as_text())
	envelope_probe.close()
	if envelope_parse_result != OK or not envelope_parser.data is Dictionary:
		_fail("envelope recém-criado não pôde ser analisado")
		return
	var metadata_envelope: Dictionary = envelope_parser.data.duplicate(true)
	metadata_envelope["backup_version"] = "1"
	var metadata_file := FileAccess.open("user://backups/metadata_probe.json", FileAccess.WRITE)
	metadata_file.store_string(JSON.stringify(metadata_envelope))
	metadata_file.close()
	if bool(backup_manager.call("verify_backup", "metadata_probe.json")):
		_fail("BackupManager aceitou versão de schema com tipo inválido")
		return
	metadata_envelope = envelope_parser.data.duplicate(true)
	metadata_envelope["checksum"] = "not-a-sha256"
	metadata_file = FileAccess.open("user://backups/metadata_probe.json", FileAccess.WRITE)
	metadata_file.store_string(JSON.stringify(metadata_envelope))
	metadata_file.close()
	if bool(backup_manager.call("verify_backup", "metadata_probe.json")):
		_fail("BackupManager aceitou checksum com formato inválido")
		return
	metadata_envelope = envelope_parser.data.duplicate(true)
	metadata_envelope["created_at_unix"] = "timestamp-invalido"
	metadata_file = FileAccess.open("user://backups/metadata_probe.json", FileAccess.WRITE)
	metadata_file.store_string(JSON.stringify(metadata_envelope))
	metadata_file.close()
	if bool(backup_manager.call("verify_backup", "metadata_probe.json")):
		_fail("BackupManager aceitou timestamp inválido no envelope")
		return
	metadata_envelope = envelope_parser.data.duplicate(true)
	metadata_envelope["reason"] = "   "
	metadata_file = FileAccess.open("user://backups/metadata_probe.json", FileAccess.WRITE)
	metadata_file.store_string(JSON.stringify(metadata_envelope))
	metadata_file.close()
	if bool(backup_manager.call("verify_backup", "metadata_probe.json")):
		_fail("BackupManager aceitou motivo vazio no envelope")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://backups/metadata_probe.json"))
	var malformed_backup: Dictionary = save_singleton.get("state").duplicate(true)
	var malformed_player: Dictionary = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["hp"] = "vida-invalida"
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou campos internos incompatíveis no save")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["position"] = [0.0, "coordenada-invalida", 3.0]
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou coordenada inválida na posição do jogador")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["scene_id"] = 42
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou identificador de cena com tipo inválido")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["rotation_y"] = INF
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou rotação não finita do jogador")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["credits"] = 777.5
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou saldo fracionário de créditos")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["position"] = [0.0, INF, 3.0]
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou coordenada não finita na posição do jogador")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["inventory"] = [{"id": "medkit", "quantity": -4}]
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou quantidade negativa no inventário")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["inventory"] = [{"id": "medkit", "quantity": 1.5}]
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou quantidade fracionária no inventário")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["level"] = 0
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou nível de jogador abaixo do mínimo")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_player = malformed_backup.get("player", {}).duplicate(true)
	malformed_player["level"] = 1000
	malformed_backup["player"] = malformed_player
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou nível de jogador acima do limite")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	var malformed_home: Dictionary = malformed_backup.get("home", {}).duplicate(true)
	malformed_home["storage"] = [{"id": "medkit", "quantity": 0}]
	malformed_backup["home"] = malformed_home
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou quantidade inválida no armazenamento residencial")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_home = malformed_backup.get("home", {}).duplicate(true)
	malformed_home["storage"] = [{"id": "medkit", "quantity": 1}, {"id": "medkit", "quantity": 2}]
	malformed_backup["home"] = malformed_home
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou slots residenciais duplicados para o mesmo item")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_home = malformed_backup.get("home", {}).duplicate(true)
	var oversized_storage: Array = []
	for storage_index in range(41):
		oversized_storage.append({"id": "storage_probe_%02d" % storage_index, "quantity": 1})
	malformed_home["storage"] = oversized_storage
	malformed_backup["home"] = malformed_home
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou armazenamento acima do limite de 40 slots")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	var malformed_world: Dictionary = malformed_backup.get("world", {}).duplicate(true)
	malformed_world["completed_missions"] = ["mission_intro", ""]
	malformed_backup["world"] = malformed_world
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou identificador vazio no progresso de missões")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	var malformed_angel: Dictionary = malformed_backup.get("angel_game", {}).duplicate(true)
	malformed_angel["searched_spots"] = ["container_01", 42]
	malformed_backup["angel_game"] = malformed_angel
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou tipo inválido no histórico de contentores")
		return

	malformed_backup = save_singleton.get("state").duplicate(true)
	var malformed_pass: Dictionary = malformed_backup.get("premium_pass", {}).duplicate(true)
	malformed_pass["xp"] = "xp-invalido"
	malformed_backup["premium_pass"] = malformed_pass
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou XP inválido no Passe Premium")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	var valid_claim_pass: Dictionary = malformed_backup.get("premium_pass", {}).duplicate(true)
	valid_claim_pass["claimed_free"] = [1, 2, 50]
	valid_claim_pass["claimed_premium"] = [1, 25, 50]
	malformed_backup["premium_pass"] = valid_claim_pass
	if not bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager rejeitou níveis inteiros válidos de recompensas resgatadas")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_pass = malformed_backup.get("premium_pass", {}).duplicate(true)
	malformed_pass["claimed_premium"] = [51]
	malformed_backup["premium_pass"] = malformed_pass
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou nível fora do Passe Premium nas recompensas resgatadas")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_pass = malformed_backup.get("premium_pass", {}).duplicate(true)
	malformed_pass["claimed_free"] = [1, 1]
	malformed_backup["premium_pass"] = malformed_pass
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou nível duplicado nas recompensas resgatadas")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_pass = malformed_backup.get("premium_pass", {}).duplicate(true)
	malformed_pass["xp"] = 5001
	malformed_backup["premium_pass"] = malformed_pass
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou XP acima do limite de 5.000")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_pass = malformed_backup.get("premium_pass", {}).duplicate(true)
	malformed_pass["level"] = 51
	malformed_backup["premium_pass"] = malformed_pass
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou nível acima do limite 50 do Passe Premium")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_angel = malformed_backup.get("angel_game", {}).duplicate(true)
	malformed_angel["points"] = -1
	malformed_backup["angel_game"] = malformed_angel
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou pontuação negativa no Jogo do Anjo")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_angel = malformed_backup.get("angel_game", {}).duplicate(true)
	malformed_angel["personal_claimed"] = "true"
	malformed_backup["angel_game"] = malformed_angel
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou estado de resgate com tipo inválido no Jogo do Anjo")
		return
	malformed_backup = save_singleton.get("state").duplicate(true)
	malformed_angel = malformed_backup.get("angel_game", {}).duplicate(true)
	malformed_angel["week_history"] = "historico-invalido"
	malformed_backup["angel_game"] = malformed_angel
	if bool(backup_manager.call("_valid_save_payload", malformed_backup)):
		_fail("BackupManager aceitou histórico semanal com tipo inválido")
		return
	save_singleton.call("set_currency", 111, 1, 1)
	if not bool(backup_manager.call("restore_backup", protected_filename)):
		_fail("restauração do backup válido falhou: " + str(backup_manager.get("last_error")))
		return
	var restored_player: Dictionary = save_singleton.get("state").get("player", {})
	if int(restored_player.get("credits", -1)) != 777 or int(restored_player.get("hypercoins", -1)) != 4 or int(restored_player.get("angel_tokens", -1)) != 12:
		_fail("restauração do backup não recuperou os dados originais")
		return
	# Tampering with the checksum must make verification and restore fail closed.
	var tamper_path := "user://backups/" + protected_filename
	var tamper_file := FileAccess.open(tamper_path, FileAccess.READ)
	if tamper_file == null:
		_fail("não foi possível abrir o backup para o teste de integridade")
		return
	var tamper_parser := JSON.new()
	var tamper_parse_result := tamper_parser.parse(tamper_file.get_as_text())
	tamper_file.close()
	if tamper_parse_result != OK or not tamper_parser.data is Dictionary:
		_fail("envelope do backup não pôde ser analisado no teste de integridade")
		return
	var tampered_envelope: Dictionary = tamper_parser.data
	tampered_envelope["checksum"] = "checksum-adulterado"
	var tampered_file := FileAccess.open(tamper_path, FileAccess.WRITE)
	if tampered_file == null:
		_fail("não foi possível adulterar a cópia de teste")
		return
	tampered_file.store_string(JSON.stringify(tampered_envelope))
	tampered_file.close()
	if bool(backup_manager.call("verify_backup", protected_filename)) or bool(backup_manager.call("restore_backup", protected_filename)):
		_fail("BackupManager aceitou um checksum adulterado")
		return
	if int(save_singleton.get("state").get("player", {}).get("credits", -1)) != 777:
		_fail("tentativa de restaurar backup adulterado alterou o progresso atual")
		return
	# A protected save must refuse both new backups and restore attempts.
	var valid_entries: Array = backup_manager.call("list_backups")
	if valid_entries.is_empty():
		_fail("nenhum backup íntegro permaneceu após o teste de adulteração")
		return
	var valid_filename := str(valid_entries[0].get("filename", ""))
	save_singleton.set("save_write_blocked", true)
	if bool(backup_manager.call("create_backup", "save_protegido")) or bool(backup_manager.call("restore_backup", valid_filename)):
		_fail("BackupManager ignorou a proteção contra gravação do SaveManager")
		return
	save_singleton.set("save_write_blocked", false)
	# Rotation must retain no more than MAX_BACKUPS files, including corrupt files.
	for index in range(7):
		if not bool(backup_manager.call("create_backup", "rotacao_%d" % index)):
			_fail("falha ao criar backup durante teste de rotação")
			return
	var retained_backups: Array = backup_manager.call("list_backups")
	if retained_backups.size() > 5:
		_fail("rotação excedeu o limite configurado de backups válidos")
		return
	var backup_directory := DirAccess.open("user://backups")
	if backup_directory != null:
		var json_backup_count := 0
		for filename in backup_directory.get_files():
			if str(filename).begins_with("tobias_city_") and str(filename).ends_with(".json"):
				json_backup_count += 1
		if json_backup_count > 5:
			_fail("rotação deixou arquivos inválidos além do limite de cinco cópias")
			return
	backup_directory = DirAccess.open("user://backups")
	if backup_directory != null:
		for backup_filename in backup_directory.get_files():
			if str(backup_filename).ends_with(".json") or str(backup_filename).ends_with(".tmp"):
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://backups/" + str(backup_filename)))
	backup_manager.queue_free()
	print("BackupManager SHA-256 integrity, restore, tamper rejection and retention passed.")
	print("Save manager round-trip, backup recovery, inventory transfer, v1 migration and full 0.9.3 legacy migration passed.")
	quit(0)

func _fail(message: String) -> void:
	push_error("SAVE_VALIDATION_FAILED: " + message)
	quit(1)
