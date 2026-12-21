extends Node
## Testa transações de mercado, fabricação e tratamento médico.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	SaveManager.new_game()
	await get_tree().process_frame
	var catalog := EconomyManager.get_catalog()
	for item_id in catalog:
		var item: Dictionary = catalog[item_id]
		var level := clampi(int(item.get("item_level", 1)), 1, 4)
		var limits := {1: 1000, 2: 5000, 3: 12000, 4: 20000}
		if int(item.get("price", -1)) < 0 or int(item.get("price", 0)) > int(limits[level]) or int(item.get("price", 0)) > 20000:
			_fail("preço fora do limite de nível para o item: " + str(item_id))
			return
	if catalog.size() < 15:
		_fail("catálogo de itens ainda não oferece variedade mínima de equipamentos")
		return
	for item_id in catalog:
		var item: Dictionary = catalog[item_id]
		if str(item.get("category", "")) == "weapon" and (int(item.get("weapon_damage", 0)) <= 0 or float(item.get("weapon_range", 0.0)) <= 0.0):
			_fail("arma sem dano ou alcance válidos: " + str(item_id))
			return
		if str(item.get("category", "")) == "equipment" and int(item.get("armor_level", 0)) <= 0:
			_fail("blindagem sem nível de proteção válido: " + str(item_id))
			return
	var recipes := EconomyManager.get_recipes()
	for recipe_id in recipes:
		var recipe: Dictionary = recipes[recipe_id]
		if int(recipe.get("credits", -1)) < 0 or not catalog.has(str(recipe.get("result_item", ""))) or int(recipe.get("result_quantity", 0)) <= 0:
			_fail("receita possui custo ou resultado inválido: " + str(recipe_id))
			return
		for ingredient in recipe.get("ingredients", []):
			if not ingredient is Dictionary or not catalog.has(str(ingredient.get("id", ""))) or int(ingredient.get("quantity", 0)) <= 0:
				_fail("receita possui ingrediente inválido: " + str(recipe_id))
				return
	var credits_before := int(SaveManager.state.get("player", {}).get("credits", 0))
	if not EconomyManager.buy_item("medkit", 1):
		_fail("compra válida de injetor foi recusada")
		return
	if int(SaveManager.state["player"].get("credits", 0)) != credits_before - 25 or SaveManager.get_inventory_quantity("medkit") != 3:
		_fail("compra divergente: créditos esperados=%d atuais=%d; injetores esperados=3 atuais=%d" % [credits_before - 25, int(SaveManager.state["player"].get("credits", 0)), SaveManager.get_inventory_quantity("medkit")])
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
	if int(player.get("credits", 0)) != credits_after_buy - 40:
		_fail("tratamento médico não aplicou o preço reduzido de 20 créditos")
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
	# Consumíveis e equipamento passam pelo gerenciador transacional.
	player = SaveManager.state.get("player", {}).duplicate(true)
	player["hp"] = 40
	SaveManager.state["player"] = player
	if not EquipmentManager.use_consumable("medkit"):
		_fail("injetor médico válido não foi usado")
		return
	if int(SaveManager.state["player"].get("hp", 0)) != 85 or SaveManager.get_inventory_quantity("medkit") != 3:
		_fail("uso do injetor não restaurou vida ou consumiu quantidade incorreta")
		return
	player = SaveManager.state.get("player", {}).duplicate(true)
	player["hp"] = 20
	SaveManager.state["player"] = player
	var before_failed_consumable: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if EquipmentManager.use_consumable("medkit") or SaveManager.state != before_failed_consumable:
		_fail("falha ao persistir consumível não restaurou o estado anterior")
		return
	SaveManager.save_write_blocked = false
	if not SaveManager.add_inventory_item("pistol_mk2", 1) or not SaveManager.add_inventory_item("armor_patch", 1):
		_fail("não foi possível preparar itens de equipamento")
		return
	var before_failed_weapon: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if EquipmentManager.equip_item("pistol_mk2") or SaveManager.state != before_failed_weapon:
		_fail("falha ao persistir arma equipada não restaurou inventário e atributos")
		return
	SaveManager.save_write_blocked = false
	if not EquipmentManager.equip_item("pistol_mk2"):
		_fail("equipamento de arma válido foi recusado")
		return
	if str(SaveManager.state["player"].get("equipped_weapon", "")) != "pistol_mk2" or int(SaveManager.state["player"].get("weapon_damage", 0)) != 42 or SaveManager.get_inventory_quantity("pistol_mk2") != 0:
		_fail("arma equipada não atualizou dano ou inventário")
		return
	if not SaveManager.add_inventory_item("smg_harpoon", 1) or not EquipmentManager.equip_item("smg_harpoon"):
		_fail("submetralhadora Arpão não pôde ser equipada")
		return
	if int(SaveManager.state["player"].get("weapon_damage", 0)) != 32 or not is_equal_approx(float(SaveManager.state["player"].get("weapon_range", 0.0)), 10.0):
		_fail("equipar a submetralhadora não atualizou dano e alcance")
		return
	var before_failed_armor: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if EquipmentManager.equip_item("armor_patch") or SaveManager.state != before_failed_armor:
		_fail("falha ao persistir blindagem equipada não restaurou o estado")
		return
	SaveManager.save_write_blocked = false
	if not EquipmentManager.equip_item("armor_patch"):
		_fail("instalação de placa balística válida foi recusada")
		return
	if int(SaveManager.state["player"].get("armor_level", 0)) != 5 or str(SaveManager.state["player"].get("equipped_armor", "")) != "armor_patch" or SaveManager.get_inventory_quantity("armor_patch") != 0:
		_fail("blindagem instalada não atualizou proteção ou inventário")
		return
	var manager_script: Script = load("res://scripts/save_manager.gd")
	var restored: Node = manager_script.new()
	get_tree().root.add_child(restored)
	await get_tree().process_frame
	if restored.get_inventory_quantity("medkit") != 3 or restored.get_inventory_quantity("scrap") != 1 or int(restored.state["player"].get("weapon_damage", 0)) != 32 or not is_equal_approx(float(restored.state["player"].get("weapon_range", 0.0)), 10.0) or int(restored.state["player"].get("armor_level", 0)) != 5:
		_fail("transações concluídas não sobreviveram ao reload")
		return
	restored.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.bak"))
	print("ECONOMY_MANAGER_OK: purchases, crafting, clinic, consumables, equipment, transaction rollback and persistence.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("ECONOMY_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
