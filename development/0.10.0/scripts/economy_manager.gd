extends Node
## Transações locais de mercado, fabricação e clínica.
## Cada operação valida todos os custos antes de alterar o save e reverte a memória se a gravação falhar.

const CATALOG_PATH := "res://data/items/item_catalog.json"
const RECIPES_PATH := "res://data/systems/crafting_recipes.json"
const TIER_PRICE_LIMITS := {1: 1000, 2: 5000, 3: 12000, 4: 20000}
const ABSOLUTE_PRICE_LIMIT := 20000
var catalog: Dictionary = {}
var recipes: Dictionary = {}

func _ready() -> void:
	catalog = _read_dictionary(CATALOG_PATH).get("items", {})
	recipes = _read_dictionary(RECIPES_PATH).get("recipes", {})

func _read_dictionary(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("EconomyManager: arquivo não encontrado: " + path)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}

func _begin_transaction() -> Dictionary:
	return SaveManager.state.duplicate(true)

func _commit_transaction(previous_state: Dictionary) -> bool:
	if SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return false

func buy_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0 or quantity > 999 or not catalog.has(item_id):
		return false
	var item: Dictionary = catalog[item_id]
	var price := int(item.get("price", -1))
	var item_level := clampi(int(item.get("item_level", 1)), 1, 4)
	var tier_limit := int(TIER_PRICE_LIMITS.get(item_level, ABSOLUTE_PRICE_LIMIT))
	if price < 0 or price > mini(tier_limit, ABSOLUTE_PRICE_LIMIT):
		return false
	var total := price * quantity
	var player: Dictionary = SaveManager.state.get("player", {})
	if int(player.get("credits", 0)) < total:
		return false
	var previous := _begin_transaction()
	player["credits"] = int(player.get("credits", 0)) - total
	SaveManager.state["player"] = player
	if not SaveManager.add_inventory_item(item_id, quantity):
		SaveManager.state = previous
		return false
	return _commit_transaction(previous)

func craft_item(recipe_id: String) -> bool:
	if not recipes.has(recipe_id):
		return false
	var recipe: Dictionary = recipes[recipe_id]
	var credits_cost := maxi(0, int(recipe.get("credits", 0)))
	var player: Dictionary = SaveManager.state.get("player", {})
	if int(player.get("credits", 0)) < credits_cost:
		return false
	var ingredients: Array = recipe.get("ingredients", [])
	for ingredient in ingredients:
		if not ingredient is Dictionary:
			return false
		if SaveManager.get_inventory_quantity(str(ingredient.get("id", ""))) < maxi(1, int(ingredient.get("quantity", 1))):
			return false
	var result_id := str(recipe.get("result_item", ""))
	var result_quantity := int(recipe.get("result_quantity", 1))
	if result_id.is_empty() or result_quantity <= 0 or not catalog.has(result_id):
		return false
	var previous := _begin_transaction()
	for ingredient in ingredients:
		if not SaveManager.remove_inventory_item(str(ingredient.get("id", "")), maxi(1, int(ingredient.get("quantity", 1)))):
			SaveManager.state = previous
			return false
	player = SaveManager.state.get("player", {})
	player["credits"] = int(player.get("credits", 0)) - credits_cost
	SaveManager.state["player"] = player
	if not SaveManager.add_inventory_item(result_id, result_quantity):
		SaveManager.state = previous
		return false
	return _commit_transaction(previous)

func clinic_treatment() -> bool:
	var player: Dictionary = SaveManager.state.get("player", {})
	var hp := int(player.get("hp", 100))
	var max_hp := maxi(1, int(player.get("max_hp", 100)))
	var price := 30
	if hp >= max_hp or int(player.get("credits", 0)) < price:
		return false
	var previous := _begin_transaction()
	player["credits"] = int(player.get("credits", 0)) - price
	player["hp"] = max_hp
	SaveManager.state["player"] = player
	return _commit_transaction(previous)

func get_catalog() -> Dictionary:
	return catalog.duplicate(true)

func get_recipes() -> Dictionary:
	return recipes.duplicate(true)
