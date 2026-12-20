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
	var source := FileAccess.open("user://tobias_city_save.json", FileAccess.READ)
	var valid_json := source.get_as_text()
	source.close()
	var backup := FileAccess.open("user://tobias_city_save.bak", FileAccess.WRITE)
	backup.store_string(valid_json)
	backup.close()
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
	print("Save manager round-trip, backup recovery, inventory transfer, v1 migration and full 0.9.3 legacy migration passed.")
	quit(0)

func _fail(message: String) -> void:
	push_error("SAVE_VALIDATION_FAILED: " + message)
	quit(1)
