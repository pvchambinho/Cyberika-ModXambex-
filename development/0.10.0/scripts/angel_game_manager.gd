extends Node
## Sistema offline do Jogo do Anjo, separado da interface e persistido pelo SaveManager.

const CONFIG_PATH := "res://data/systems/angel_game.json"
var config: Dictionary = {}

func _ready() -> void:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file != null:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			config = parsed
	reset_week_if_needed()

func _angel_state() -> Dictionary:
	return SaveManager.state.get("angel_game", {}).duplicate(true)

func _store_angel_state(angel: Dictionary, save_now: bool = true) -> void:
	SaveManager.state["angel_game"] = angel
	if save_now:
		SaveManager.save_game()

func add_points(points: int, _activity: String = "") -> void:
	if points <= 0:
		return
	var angel := _angel_state()
	angel["points"] = int(angel.get("points", 0)) + points
	angel["shared_points"] = int(angel.get("shared_points", 0)) + points
	_store_angel_state(angel)

func search_spot(spot_id: String, kind: String) -> bool:
	if spot_id.strip_edges().is_empty():
		return false
	var angel := _angel_state()
	var searched: Array = angel.get("searched_spots", [])
	if searched.has(spot_id):
		return false
	var activity_points := 40 if kind == "container" else 20 if kind == "bin" else 0
	if activity_points <= 0:
		return false
	searched.append(spot_id)
	angel["searched_spots"] = searched
	angel["points"] = int(angel.get("points", 0)) + activity_points
	angel["shared_points"] = int(angel.get("shared_points", 0)) + activity_points
	SaveManager.state["angel_game"] = angel
	var player: Dictionary = SaveManager.state.get("player", {})
	player["credits"] = int(player.get("credits", 0)) + randi_range(8, 24)
	SaveManager.state["player"] = player
	MissionManager.report_event("street_search_completed", 1)
	if randf() < 0.55:
		SaveManager.add_inventory_item("scrap", 1)
	SaveManager.save_game()
	return true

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
	var player: Dictionary = SaveManager.state.get("player", {})
	player["angel_tokens"] = int(player.get("angel_tokens", 0)) + tokens
	SaveManager.state["player"] = player
	_store_angel_state(angel)
	return true

func purchase_exclusive_reward(item_id: String) -> bool:
	var shop: Dictionary = config.get("exclusive_shop", {})
	if not shop.has(item_id):
		return false
	var offer: Dictionary = shop[item_id]
	var player: Dictionary = SaveManager.state.get("player", {})
	var tokens := int(player.get("angel_tokens", 0))
	var price := int(offer.get("price_tokens", 0))
	if tokens < price:
		return false
	player["angel_tokens"] = tokens - price
	if offer.has("item_id"):
		SaveManager.state["player"] = player
		SaveManager.add_inventory_item(str(offer["item_id"]), int(offer.get("quantity", 1)))
	else:
		player["credits"] = int(player.get("credits", 0)) + int(offer.get("credits", 0))
		SaveManager.state["player"] = player
		SaveManager.add_inventory_item("scrap", int(offer.get("scrap", 0)))
	SaveManager.save_game()
	return true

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
		var limit := int(config.get("weekly_cycle", {}).get("history_limit", 8))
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
	_store_angel_state(angel, false)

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
