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
	first.queue_free()
	second.queue_free()
	print("Save manager round-trip, backup recovery, inventory transfer and v1-to-v2 migration passed.")
	quit(0)

func _fail(message: String) -> void:
	push_error("SAVE_VALIDATION_FAILED: " + message)
	quit(1)
