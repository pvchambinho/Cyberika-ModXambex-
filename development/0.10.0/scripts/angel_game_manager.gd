extends Node
## Sistema offline do Jogo do Anjo, separado da interface e persistido pelo SaveManager.

const CONFIG_PATH := "res://data/systems/angel_game.json"
var config: Dictionary = {}

const MAX_SAFE_BALANCE := 9223372036854775807

func _can_add_nonnegative(current: int, amount: int) -> bool:
	return current >= 0 and amount >= 0 and amount <= MAX_SAFE_BALANCE - current

func _ready() -> void:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file != null:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			config = parsed
	reset_week_if_needed()

func _angel_state() -> Dictionary:
	return SaveManager.state.get("angel_game", {}).duplicate(true)

func _store_angel_state(angel: Dictionary, save_now: bool = true) -> bool:
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.state["angel_game"] = angel.duplicate(true)
	if not save_now or SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return false

func add_points(points: int, _activity: String = "", save_now: bool = true) -> bool:
	if points <= 0:
		return false
	var angel := _angel_state()
	var current_points := int(angel.get("points", 0))
	var current_shared := int(angel.get("shared_points", 0))
	if not _can_add_nonnegative(current_points, points) or not _can_add_nonnegative(current_shared, points):
		return false
	angel["points"] = current_points + points
	angel["shared_points"] = current_shared + points
	return _store_angel_state(angel, save_now)

func search_spot(spot_id: String, kind: String, save_now: bool = true) -> bool:
	if spot_id.strip_edges().is_empty():
		return false
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	var angel := _angel_state()
	var searched: Array = angel.get("searched_spots", [])
	if searched.has(spot_id):
		return false
	var activity_points := 40 if kind == "container" else 20 if kind == "bin" else 0
	if activity_points <= 0:
		return false
	var current_points := int(angel.get("points", 0))
	var current_shared := int(angel.get("shared_points", 0))
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	var current_credits := int(player.get("credits", 0))
	var credit_reward := randi_range(8, 24)
	if not _can_add_nonnegative(current_points, activity_points) or not _can_add_nonnegative(current_shared, activity_points) or not _can_add_nonnegative(current_credits, credit_reward):
		return false
	searched.append(spot_id)
	angel["searched_spots"] = searched
	angel["points"] = current_points + activity_points
	angel["shared_points"] = current_shared + activity_points
	if not PremiumPassManager.add_progress(activity_points, "angel:" + spot_id, false):
		return false
	SaveManager.state["angel_game"] = angel
	player["credits"] = current_credits + credit_reward
	SaveManager.state["player"] = player
	MissionManager.report_event("street_search_completed", 1, false)
	if randf() < 0.55 and not SaveManager.add_inventory_item("scrap", 1):
		SaveManager.state = previous_state
		return false
	if not save_now or SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return false

func get_rank() -> int:
	var angel := _angel_state()
	var points := int(angel.get("points", 0))
	var rank := 1
	for rival_score in config.get("simulated_rival_scores", [860, 640, 410]):
		if int(rival_score) > points:
			rank += 1
	return rank

func get_rank_reward() -> int:
	var rewards: Dictionary = config.get("goals", {}).get("ranking_minimum", {}).get("rank_rewards", {})
	var rank_key := str(get_rank())
	return int(rewards.get(rank_key, rewards.get("other", 3)))

func claim_reward(goal: String) -> bool:
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	var angel := _angel_state()
	var goals: Dictionary = config.get("goals", {})
	var tokens := 0
	match goal:
		"personal":
			var personal_rule: Dictionary = goals.get("personal", {})
			if bool(angel.get("personal_claimed", false)) or int(angel.get("points", 0)) < int(personal_rule.get("points", 1000)):
				return false
			tokens = int(personal_rule.get("reward_tokens", 12))
			angel["personal_claimed"] = true
		"shared":
			var shared_rule: Dictionary = goals.get("shared_simulated", {})
			if bool(angel.get("shared_claimed", false)) or int(angel.get("shared_points", 0)) < int(shared_rule.get("points", 5000)):
				return false
			tokens = int(shared_rule.get("reward_tokens", 20))
			angel["shared_claimed"] = true
		"ranking":
			var ranking_rule: Dictionary = goals.get("ranking_minimum", {})
			if bool(angel.get("rank_reward_claimed", false)) or int(angel.get("points", 0)) < int(ranking_rule.get("points", 300)):
				return false
			tokens = get_rank_reward()
			angel["rank_reward_claimed"] = true
		_:
			return false
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	var current_tokens := int(player.get("angel_tokens", 0))
	if not _can_add_nonnegative(current_tokens, tokens):
		return false
	player["angel_tokens"] = current_tokens + tokens
	SaveManager.state["player"] = player
	SaveManager.state["angel_game"] = angel
	if SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return false

func purchase_exclusive_reward(item_id: String) -> bool:
	var shop: Dictionary = config.get("exclusive_shop", {})
	if not shop.has(item_id):
		return false
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	var offer: Dictionary = shop[item_id]
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	var tokens := int(player.get("angel_tokens", 0))
	var price := int(offer.get("price_tokens", 0))
	if price < 0 or tokens < price:
		return false
	player["angel_tokens"] = tokens - price
	SaveManager.state["player"] = player
	if offer.has("item_id"):
		if not SaveManager.add_inventory_item(str(offer["item_id"]), int(offer.get("quantity", 1))):
			SaveManager.state = previous_state
			return false
	else:
		player = SaveManager.state.get("player", {}).duplicate(true)
		var credit_reward := int(offer.get("credits", 0))
		var current_credits := int(player.get("credits", 0))
		var scrap_quantity := int(offer.get("scrap", 0))
		if not _can_add_nonnegative(current_credits, credit_reward) or scrap_quantity < 0:
			SaveManager.state = previous_state
			return false
		player["credits"] = current_credits + credit_reward
		SaveManager.state["player"] = player
		if scrap_quantity > 0 and not SaveManager.add_inventory_item("scrap", scrap_quantity):
			SaveManager.state = previous_state
			return false
	if SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return false

func reset_week_if_needed() -> void:
	if SaveManager.state.is_empty():
		SaveManager.new_game()
	var angel := _angel_state()
	# Usa diretamente o calendário local do aparelho; não depende do sinal de UTC bias,
	# que varia entre plataformas e pode deslocar a virada semanal para o dia errado.
	var local_now: Dictionary = Time.get_datetime_dict_from_system()
	var week_key := _week_id_for_datetime(local_now)
	var previous_week := str(angel.get("week_id", ""))
	if previous_week == "":
		angel["week_id"] = week_key
	elif previous_week != week_key:
		var history: Array = angel.get("week_history", [])
		history.append({
			"week": previous_week,
			"points": int(angel.get("points", 0)),
			"shared": int(angel.get("shared_points", 0)),
			"rank": get_rank()
		})
		var limit := clampi(int(config.get("weekly_cycle", {}).get("history_limit", 8)), 0, 64)
		while history.size() > limit:
			history.pop_front()
		angel["week_history"] = history
		angel["week_id"] = week_key
		angel["points"] = 0
		angel["shared_points"] = 0
		angel["personal_claimed"] = false
		angel["shared_claimed"] = false
		angel["rank_reward_claimed"] = false
		angel["searched_spots"] = []
	_store_angel_state(angel)

func _week_id_for_datetime(local_now: Dictionary) -> String:
	var weekday := int(local_now.get("weekday", 1))
	var days_since_monday := (weekday + 6) % 7
	var seconds_today := int(local_now.get("hour", 0)) * 3600 + int(local_now.get("minute", 0)) * 60 + int(local_now.get("second", 0))
	# Tratar a data civil local como UTC só para aritmética de calendário mantém
	# ano/mês/dia corretos ao atravessar domingo, mês e ano.
	var local_date_as_unix := Time.get_unix_time_from_datetime_dict(local_now)
	var monday_unix := local_date_as_unix - seconds_today - days_since_monday * 86400
	var monday: Dictionary = Time.get_datetime_dict_from_unix_time(monday_unix)
	return "WEEK-%04d-%02d-%02d" % [int(monday.year), int(monday.month), int(monday.day)]

func get_snapshot() -> Dictionary:
	var angel := _angel_state()
	return {
		"points": int(angel.get("points", 0)),
		"shared_points": int(angel.get("shared_points", 0)),
		"rank": get_rank(),
		"rank_reward": get_rank_reward(),
		"week_id": str(angel.get("week_id", "")),
		"week_history": angel.get("week_history", []).duplicate(true),
		"tokens": int(SaveManager.state.get("player", {}).get("angel_tokens", 0))
	}
