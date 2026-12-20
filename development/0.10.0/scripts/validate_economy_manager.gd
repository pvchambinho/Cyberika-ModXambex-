extends Node
## Testa transações de mercado, fabricação e tratamento médico.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
 	SaveManager.new_game()
	await get_tree().process_frame
	var credits_before := int(SaveManager.state.get("player", {}).get("credits", 0))
	if not EconomyManager.buy_item("medkit", 1):
		_fail("compra válida de injetor foi recusada")
		return
	if int(SaveManager.state["player"].get("credits", 0)) != credits_before - 65 or SaveManager.get_inventory_quantity("medkit") != 3:
		_fail("compra não debitou créditos e adicionou item corretamente")
		return
	var credits_after_buy := int(SaveManager.state["player"].get("credits", 0))
	if EconomyManager.buy_item("pistol_mk2", 1):
		_fail("mercado permitiu compra sem saldo suficiente")
		return
	if int(SaveManager.state["player"].get("credits", 0)) != credits_after_buy:
		_fail("compra recusada alterou o saldo")
		return
	if not EconomyManager.craft_item("medkit"):
		_fail("fabricação válida de injetor foi recusada")
		return
	if SaveManager.get_inventory_quantity("scrap") != 1 or SaveManager.get_inventory_quantity("medkit") != 4:
		_fail("fabricação não consumiu ingredientes ou não produziu o item")
		return
	var player: Dictionary = SaveManager.state.get("player", {})
	player["hp"] = 50
	SaveManager.state["player"] = player
	if not EconomyManager.clinic_treatment():
		_fail("clínica recusou tratamento válido")
		return
	player = SaveManager.state.get("player", {})
	if int(player.get("hp", 0)) != int(player.get("max_hp", 100)):
		_fail("tratamento não restaurou a integridade")
		return
	var credits_after_treatment := int(player.get("credits", 0))
	if EconomyManager.clinic_treatment() or int(SaveManager.state["player"].get("credits", 0)) != credits_after_treatment:
		_fail("clínica cobrou novamente sem necessidade")
		return
	if EconomyManager.craft_item("armor_patch"):
		_fail("fabricação permitiu consumir sucata insuficiente")
		return
	if SaveManager.get_inventory_quantity("scrap") != 1:
		_fail("receita inválida alterou o inventário")
		return
	var manager_script: Script = load("res://scripts/save_manager.gd")
	var restored: Node = manager_script.new()
	get_tree().root.add_child(restored)
	await get_tree().process_frame
	if restored.get_inventory_quantity("medkit") != 4 or restored.get_inventory_quantity("scrap") != 1:
		_fail("transações concluídas não sobreviveram ao reload")
		return
	restored.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.bak"))
	print("ECONOMY_MANAGER_OK: purchases, insufficient-funds guard, crafting, clinic and persistence.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("ECONOMY_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
