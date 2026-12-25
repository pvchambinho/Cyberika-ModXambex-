extends Node
## Uso de consumíveis e instalação de equipamento com transações persistentes.
## Toda falha de gravação restaura inventário, vida e atributos do jogador.

func use_consumable(item_id: String) -> bool:
	var catalog: Dictionary = EconomyManager.get_catalog()
	if not catalog.has(item_id):
		return false
	var item: Dictionary = catalog[item_id]
	if str(item.get("category", "")) != "consumable":
		return false
	var heal_amount := int(item.get("heal_amount", 0))
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	var hp := int(player.get("hp", 100))
	var max_hp := maxi(1, int(player.get("max_hp", 100)))
	if heal_amount <= 0 or hp >= max_hp or SaveManager.get_inventory_quantity(item_id) <= 0:
		return false
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	if not SaveManager.remove_inventory_item(item_id, 1):
		return false
	player = SaveManager.state.get("player", {}).duplicate(true)
	player["hp"] = mini(max_hp, hp + heal_amount)
	SaveManager.state["player"] = player
	if SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return false

func equip_item(item_id: String) -> bool:
	var catalog: Dictionary = EconomyManager.get_catalog()
	if not catalog.has(item_id) or SaveManager.get_inventory_quantity(item_id) <= 0:
		return false
	var item: Dictionary = catalog[item_id]
	var category := str(item.get("category", ""))
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	if category == "weapon":
		var damage := int(item.get("weapon_damage", 0))
		if damage <= 0 or str(player.get("equipped_weapon", "")) == item_id:
			return false
	elif category == "equipment":
		var armor := int(item.get("armor_level", 0))
		if armor <= int(player.get("armor_level", 0)) or armor <= 0:
			return false
	else:
		return false
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	if not SaveManager.remove_inventory_item(item_id, 1):
		return false
	player = SaveManager.state.get("player", {}).duplicate(true)
	if category == "weapon":
		player["equipped_weapon"] = item_id
		player["weapon_damage"] = int(item.get("weapon_damage", 0))
		player["weapon_range"] = float(item.get("weapon_range", 14.0))
	else:
		player["equipped_armor"] = item_id
		player["armor_level"] = int(item.get("armor_level", 0))
	SaveManager.state["player"] = player
	if SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return false
