extends Node
## Passe offline de 50 níveis com trilhas gratuita e Premium resgatáveis.

const MAX_LEVEL := 50
const XP_PER_LEVEL := 100
const PREMIUM_UNLOCK_COST := 8000
const MAX_SAFE_BALANCE := 9223372036854775807

func _can_add_nonnegative(current: int, amount: int) -> bool:
	return current >= 0 and amount >= 0 and amount <= MAX_SAFE_BALANCE - current

func _state() -> Dictionary:
	if SaveManager.state.is_empty():
		SaveManager.new_game()
	var raw: Variant = SaveManager.state.get("premium_pass", {})
	return raw.duplicate(true) if raw is Dictionary else {}

func _store(next_state: Dictionary, previous: Dictionary, save_now: bool = true) -> bool:
	SaveManager.state["premium_pass"] = next_state.duplicate(true)
	if not save_now or SaveManager.save_game():
		return true
	SaveManager.state = previous
	return false

func add_progress(amount: int, _source: String = "", save_now: bool = true) -> bool:
	if amount <= 0:
		return false
	var previous := SaveManager.state.duplicate(true)
	var pass_state := _state()
	var current := clampi(int(pass_state.get("xp", 0)), 0, MAX_LEVEL * XP_PER_LEVEL)
	var safe_amount := mini(amount, MAX_LEVEL * XP_PER_LEVEL)
	pass_state["xp"] = mini(MAX_LEVEL * XP_PER_LEVEL, current + safe_amount)
	pass_state["level"] = clampi(floori(float(pass_state["xp"]) / float(XP_PER_LEVEL)), 0, MAX_LEVEL)
	pass_state["season_id"] = str(pass_state.get("season_id", "TOBIAS-01"))
	return _store(pass_state, previous, save_now)

func unlock_premium() -> bool:
	var pass_state := _state()
	if bool(pass_state.get("premium_unlocked", false)):
		return false
	var previous := SaveManager.state.duplicate(true)
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	if int(player.get("credits", 0)) < PREMIUM_UNLOCK_COST:
		return false
	player["credits"] = int(player.get("credits", 0)) - PREMIUM_UNLOCK_COST
	SaveManager.state["player"] = player
	pass_state["premium_unlocked"] = true
	return _store(pass_state, previous)

func reward_for(track: String, level: int) -> Dictionary:
	if level < 1 or level > MAX_LEVEL or not ["free", "premium"].has(track):
		return {}
	if track == "free":
		var reward := {"credits": 120 + level * 20, "hypercoins": 0, "items": []}
		if level % 10 == 0:
			reward["hypercoins"] = 5
		if level % 5 == 0:
			reward["items"] = [{"id": "medkit", "quantity": 1}]
		elif level % 2 == 0:
			reward["items"] = [{"id": "scrap", "quantity": 2}]
		return reward
	var premium := {"credits": 300 + level * 40, "hypercoins": 0, "items": []}
	if level % 5 == 0:
		premium["hypercoins"] = 15
	if level % 3 == 0:
		premium["items"] = [{"id": "medkit", "quantity": 2}]
	elif level % 2 == 0:
		premium["items"] = [{"id": "ammo_cell", "quantity": 4}]
	else:
		premium["items"] = [{"id": "armor_patch", "quantity": 1}]
	return premium

func claim_reward(track: String, level: int) -> bool:
	if not ["free", "premium"].has(track) or level < 1:
		return false
	var previous := SaveManager.state.duplicate(true)
	var pass_state := _state()
	var current_level := clampi(floori(float(pass_state.get("xp", 0)) / float(XP_PER_LEVEL)), 0, MAX_LEVEL)
	if level > current_level:
		return false
	if track == "premium" and not bool(pass_state.get("premium_unlocked", false)):
		return false
	var claimed_key := "claimed_" + track
	var claimed: Array = pass_state.get(claimed_key, [])
	if claimed.has(level):
		return false
	var reward := reward_for(track, level)
	if reward.is_empty():
		return false
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	var current_credits := int(player.get("credits", 0))
	var current_hypercoins := int(player.get("hypercoins", 0))
	var credit_reward := int(reward.get("credits", 0))
	var hypercoin_reward := int(reward.get("hypercoins", 0))
	if not _can_add_nonnegative(current_credits, credit_reward) or not _can_add_nonnegative(current_hypercoins, hypercoin_reward):
		return false
	player["credits"] = current_credits + credit_reward
	player["hypercoins"] = current_hypercoins + hypercoin_reward
	SaveManager.state["player"] = player
	for item in reward.get("items", []):
		if item is Dictionary and not SaveManager.add_inventory_item(str(item.get("id", "")), int(item.get("quantity", 0))):
			SaveManager.state = previous
			return false
	claimed.append(level)
	pass_state[claimed_key] = claimed
	return _store(pass_state, previous)

func get_snapshot() -> Dictionary:
	var pass_state := _state()
	var xp := clampi(int(pass_state.get("xp", 0)), 0, MAX_LEVEL * XP_PER_LEVEL)
	var level := clampi(int(xp / XP_PER_LEVEL), 0, MAX_LEVEL)
	var claimed_free: Array = pass_state.get("claimed_free", [])
	var claimed_premium: Array = pass_state.get("claimed_premium", [])
	var available_free: Array[int] = []
	var available_premium: Array[int] = []
	for reward_level in range(1, level + 1):
		if not claimed_free.has(reward_level):
			available_free.append(reward_level)
		if bool(pass_state.get("premium_unlocked", false)) and not claimed_premium.has(reward_level):
			available_premium.append(reward_level)
	return {
		"season_id": str(pass_state.get("season_id", "TOBIAS-01")),
		"xp": xp,
		"level": level,
		"level_xp": xp % XP_PER_LEVEL,
		"xp_to_next": 0 if level >= MAX_LEVEL else XP_PER_LEVEL - (xp % XP_PER_LEVEL),
		"premium_unlocked": bool(pass_state.get("premium_unlocked", false)),
		"premium_unlock_cost": PREMIUM_UNLOCK_COST,
		"claimed_free": claimed_free.size(),
		"claimed_premium": claimed_premium.size(),
		"available_free": available_free,
		"available_premium": available_premium
	}
