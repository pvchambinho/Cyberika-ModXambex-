extends Node
## Missões e contratos locais da campanha 0.10.0.
## O estado é persistido no save; eventos só avançam objetivos ativos e recompensas são resgatáveis uma vez.

const CONFIG_PATH := "res://data/systems/missions.json"
const MAX_CAMPAIGN_LEVEL := 999
const MAX_XP_GRANT := 50000000
const MAX_PLAYER_HP := 1000000000
const MAX_SAFE_BALANCE := 9223372036854775807

func _can_add_nonnegative(current: int, amount: int) -> bool:
	return current >= 0 and amount >= 0 and amount <= MAX_SAFE_BALANCE - current
var config: Dictionary = {}

func _ready() -> void:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		push_error("MissionManager: catálogo de missões não encontrado.")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or not parsed.get("missions", {}) is Dictionary:
		push_error("MissionManager: catálogo de missões inválido.")
		return
	config = parsed
	initialize_campaign()

func _world() -> Dictionary:
	if SaveManager.state.is_empty():
		SaveManager.new_game()
	var world: Dictionary = SaveManager.state.get("world", {}).duplicate(true)
	if not world.get("missions", {}) is Dictionary:
		world["missions"] = {}
	if not world.get("completed_missions", []) is Array:
		world["completed_missions"] = []
	return world

func _store_world(world: Dictionary, save_now: bool = true) -> bool:
	var previous_state := SaveManager.state.duplicate(true)
	SaveManager.state["world"] = world
	if not save_now:
		return true
	if SaveManager.save_game():
		return true
	SaveManager.state = previous_state
	return false

func initialize_campaign() -> bool:
	# A 0.9.3 já concedia a recompensa do contrato principal ao concluir três abates.
	# Marcar esse marco como concluído evita que a migração faça o jogador repetir e duplicar a recompensa.
	# A aceitação automática também precisa ser persistida antes de a campanha ficar jogável.
	var previous_state := SaveManager.state.duplicate(true)
	var world := _world()
	if bool(world.get("mission_complete", false)):
		var completed: Array = world.get("completed_missions", [])
		if not completed.has("first_contact"):
			completed.append("first_contact")
		world["completed_missions"] = completed
		var states: Dictionary = world.get("missions", {})
		states["first_contact"] = {
			"accepted": true,
			"objectives": {"raiders": 3},
			"ready_to_claim": false,
			"claimed": true
		}
		world["missions"] = states
		if not _store_world(world, false):
			SaveManager.state = previous_state
			return false
	_start_unlocked_auto_missions()
	if not SaveManager.save_game():
		SaveManager.state = previous_state
		push_error("MissionManager: não foi possível persistir a inicialização da campanha; estado anterior restaurado.")
		return false
	return true

func _start_unlocked_auto_missions() -> void:
	var missions: Dictionary = config.get("missions", {})
	for mission_id in missions:
		var definition: Dictionary = missions[mission_id]
		if bool(definition.get("auto_accept", false)):
			accept_mission(str(mission_id), false)

func accept_mission(mission_id: String, save_now: bool = true) -> bool:
	var definitions: Dictionary = config.get("missions", {})
	if not definitions.has(mission_id):
		return false
	var world := _world()
	var completed: Array = world.get("completed_missions", [])
	if completed.has(mission_id):
		return false
	var mission_states: Dictionary = world.get("missions", {})
	if mission_states.has(mission_id):
		return false
	var definition: Dictionary = definitions[mission_id]
	for prerequisite in definition.get("prerequisites", []):
		if not completed.has(str(prerequisite)):
			return false
	var objective_progress: Dictionary = {}
	for objective in definition.get("objectives", []):
		if objective is Dictionary:
			objective_progress[str(objective.get("id", ""))] = 0
	mission_states[mission_id] = {
		"accepted": true,
		"objectives": objective_progress,
		"ready_to_claim": false,
		"claimed": false
	}
	world["missions"] = mission_states
	return _store_world(world, save_now)

func report_event(event_id: String, amount: int = 1, save_now: bool = true) -> int:
	if event_id.strip_edges().is_empty() or amount <= 0:
		return 0
	var definitions: Dictionary = config.get("missions", {})
	var world := _world()
	var mission_states: Dictionary = world.get("missions", {})
	var changed := 0
	for mission_id in mission_states:
		var progress: Dictionary = mission_states[mission_id]
		if not bool(progress.get("accepted", false)) or bool(progress.get("claimed", false)) or bool(progress.get("ready_to_claim", false)):
			continue
		var objectives: Dictionary = progress.get("objectives", {})
		var definition: Dictionary = definitions.get(mission_id, {})
		for objective in definition.get("objectives", []):
			if not objective is Dictionary or str(objective.get("event", "")) != event_id:
				continue
			var objective_id := str(objective.get("id", ""))
			if objective_id.is_empty():
				continue
			var target := maxi(1, int(objective.get("target", 1)))
			var current := int(objectives.get(objective_id, 0))
			# Limita pelo saldo restante antes da soma: current + amount pode transbordar int.
			var remaining := maxi(0, target - current)
			var updated := current + mini(amount, remaining)
			if updated != current:
				objectives[objective_id] = updated
				changed += updated - current
		progress["objectives"] = objectives
		var all_complete := true
		for objective in definition.get("objectives", []):
			if objective is Dictionary and int(objectives.get(str(objective.get("id", "")), 0)) < maxi(1, int(objective.get("target", 1))):
				all_complete = false
		progress["ready_to_claim"] = all_complete and not definition.get("objectives", []).is_empty()
		mission_states[mission_id] = progress
	if changed > 0:
		world["missions"] = mission_states
		if not _store_world(world, save_now):
			return 0
	return changed

func claim_reward(mission_id: String) -> bool:
	var definitions: Dictionary = config.get("missions", {})
	if not definitions.has(mission_id):
		return false
	var world := _world()
	var mission_states: Dictionary = world.get("missions", {})
	if not mission_states.has(mission_id):
		return false
	var progress: Dictionary = mission_states[mission_id]
	if not bool(progress.get("ready_to_claim", false)) or bool(progress.get("claimed", false)):
		return false
	var definition: Dictionary = definitions[mission_id]
	var previous_state := SaveManager.state.duplicate(true)
	var rewards: Dictionary = definition.get("rewards", {})
	var player: Dictionary = SaveManager.state.get("player", {})
	var current_credits := int(player.get("credits", 0))
	var current_hypercoins := int(player.get("hypercoins", 0))
	var current_tokens := int(player.get("angel_tokens", 0))
	var credit_reward := maxi(0, int(rewards.get("credits", 0)))
	var hypercoin_reward := maxi(0, int(rewards.get("hypercoins", 0)))
	var token_reward := maxi(0, int(rewards.get("angel_tokens", 0)))
	if not _can_add_nonnegative(current_credits, credit_reward) or not _can_add_nonnegative(current_hypercoins, hypercoin_reward) or not _can_add_nonnegative(current_tokens, token_reward):
		return false
	player["credits"] = current_credits + credit_reward
	player["hypercoins"] = current_hypercoins + hypercoin_reward
	player["angel_tokens"] = current_tokens + token_reward
	var mission_xp := maxi(0, int(rewards.get("xp", 0)))
	grant_experience(player, mission_xp)
	if mission_xp > 0 and not PremiumPassManager.add_progress(mission_xp, "mission:" + mission_id, false):
		SaveManager.state = previous_state
		return false
	SaveManager.state["player"] = player
	for item in rewards.get("items", []):
		if item is Dictionary:
			if not SaveManager.add_inventory_item(str(item.get("id", "")), int(item.get("quantity", 0))):
				SaveManager.state = previous_state
				return false
	progress["claimed"] = true
	progress["ready_to_claim"] = false
	mission_states[mission_id] = progress
	world["missions"] = mission_states
	var completed: Array = world.get("completed_missions", [])
	if not completed.has(mission_id):
		completed.append(mission_id)
	world["completed_missions"] = completed
	if mission_id == "first_contact":
		world["mission_complete"] = true
	SaveManager.state["world"] = world
	_start_unlocked_auto_missions()
	if not SaveManager.save_game():
		SaveManager.state = previous_state
		return false
	return true

func grant_experience(player: Dictionary, amount: int) -> void:
	var level := clampi(int(player.get("level", 1)), 1, MAX_CAMPAIGN_LEVEL)
	var current_threshold := level * 100
	var experience := clampi(int(player.get("experience", 0)), 0, current_threshold - 1)
	if level >= MAX_CAMPAIGN_LEVEL:
		experience = 0
	else:
		# O total necessário para alcançar o nível máximo cabe neste teto; limitar
		# antes da soma protege saves corrompidos e recompensas fora da faixa.
		var safe_amount := mini(maxi(0, amount), MAX_XP_GRANT)
		experience = mini(experience + safe_amount, MAX_XP_GRANT)
	while level < MAX_CAMPAIGN_LEVEL and experience >= level * 100:
		experience -= level * 100
		level += 1
		var new_max_hp := mini(clampi(int(player.get("max_hp", 100)), 1, MAX_PLAYER_HP), MAX_PLAYER_HP - 10) + 10
		player["max_hp"] = new_max_hp
		player["hp"] = new_max_hp
	if level >= MAX_CAMPAIGN_LEVEL:
		experience = 0
	player["level"] = level
	player["experience"] = experience

func get_mission_snapshot() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	var world := _world()
	var definitions: Dictionary = config.get("missions", {})
	var states: Dictionary = world.get("missions", {})
	var completed: Array = world.get("completed_missions", [])
	for mission_id in definitions:
		var definition: Dictionary = definitions[mission_id]
		var status := "locked"
		var progress: Dictionary = states.get(mission_id, {})
		if completed.has(mission_id):
			status = "completed"
		elif bool(progress.get("ready_to_claim", false)):
			status = "ready"
		elif bool(progress.get("accepted", false)):
			status = "active"
		else:
			var unlocked := true
			for prerequisite in definition.get("prerequisites", []):
				if not completed.has(str(prerequisite)):
					unlocked = false
			status = "available" if unlocked else "locked"
		var objective_lines: Array[String] = []
		for objective in definition.get("objectives", []):
			if objective is Dictionary:
				var objective_id := str(objective.get("id", ""))
				var current := int(progress.get("objectives", {}).get(objective_id, 0))
				objective_lines.append("%s: %d/%d" % [str(objective.get("description", objective_id)), current, int(objective.get("target", 1))])
		snapshot.append({
			"id": str(mission_id),
			"title": str(definition.get("title", mission_id)),
			"description": str(definition.get("description", "")),
			"status": status,
			"objectives": objective_lines
		})
	return snapshot
