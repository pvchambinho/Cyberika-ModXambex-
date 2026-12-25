extends CharacterBody3D
## Controlador reutilizável do protagonista. O modelo humano GLB é instanciado sob VisualRoot;
## colisão, física e persistência permanecem independentes da camada visual. Testado no pipeline 0.10.0.

@export var walk_speed: float = 4.2
@export var run_speed: float = 6.0
@export var acceleration: float = 18.0
@export var gravity: float = 18.0
@export var turn_speed: float = 12.0
@export var scene_id: String = "lagoa_da_porta_outside"

var autosave_elapsed := 0.0
var is_dead := false
var death_position := Vector3.ZERO
const AUTOSAVE_INTERVAL := 15.0
const REVIVE_HYPERCOIN_COST := 2
const DEATH_CREDIT_PENALTY := 50
var home_scene_path := "res://scenes/home_interior.tscn"
var home_scene_transition_override: Callable

func _ready() -> void:
	add_to_group("player_character")
	var saved_player: Dictionary = SaveManager.state.get("player", {})
	if saved_player.get("scene_id", "") == scene_id:
		global_position = SaveManager.get_player_position()
		visual_root.rotation.y = float(saved_player.get("rotation_y", 0.0))
	if bool(saved_player.get("death_pending", false)):
		var saved_death: Variant = saved_player.get("death_position", [global_position.x, global_position.y, global_position.z])
		if saved_death is Array and saved_death.size() == 3:
			death_position = Vector3(float(saved_death[0]), float(saved_death[1]), float(saved_death[2]))
		else:
			death_position = global_position
		is_dead = true
		velocity = Vector3.ZERO
		call_deferred("_present_pending_death")

@onready var visual_root: Node3D = $VisualRoot

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector3.ZERO
		return
	var input_2d := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Vector3(input_2d.x, 0.0, input_2d.y)
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	var movement_speed := run_speed if Input.is_action_pressed("run") else walk_speed
	var target_velocity := direction * movement_speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if direction.length_squared() > 0.0025:
		var target_yaw := atan2(-direction.x, -direction.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(turn_speed * delta, 1.0))

	move_and_slide()
	autosave_elapsed += delta
	if autosave_elapsed >= AUTOSAVE_INTERVAL:
		_save_player_state()
		autosave_elapsed = 0.0

func _save_player_state() -> void:
	if Engine.is_editor_hint():
		return
	SaveManager.set_player_transform(scene_id, global_position, visual_root.rotation.y)
	SaveManager.save_game()

func _exit_tree() -> void:
	_save_player_state()

func _notification(what: int) -> void:
	# O Android pode suspender o processo sem encerrar a cena; salvar no pause
	# reduz a perda de posição/progresso entre autosaves de 15 segundos.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_player_state()


func apply_damage(amount: int) -> void:
	if amount <= 0 or is_dead:
		return
	# Dano, derrota e posição de morte formam uma única transação persistente.
	# Se a gravação falhar, o jogador não pode ficar ferido/morto apenas em memória.
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	var previous_is_dead := is_dead
	var previous_death_position := death_position
	var previous_velocity := velocity
	var player_data: Dictionary = SaveManager.state.get("player", {})
	var protection := int(player_data.get("armor_level", 0))
	var hp := int(player_data.get("hp", 100))
	var max_hp := maxi(1, int(player_data.get("max_hp", 100)))
	hp = maxi(0, hp - maxi(1, amount - protection))
	player_data["hp"] = hp
	if hp <= 0:
		is_dead = true
		velocity = Vector3.ZERO
		death_position = global_position
		player_data["death_pending"] = true
		player_data["death_position"] = [death_position.x, death_position.y, death_position.z]
		# Persist the exact defeat location before the application can be suspended.
		SaveManager.set_player_transform(scene_id, death_position, visual_root.rotation.y)
	SaveManager.state["player"] = player_data
	if not SaveManager.save_game():
		SaveManager.state = previous_state
		is_dead = previous_is_dead
		death_position = previous_death_position
		velocity = previous_velocity
		push_warning("PlayerController: dano revertido porque não foi possível persistir o estado.")
		return
	if hp <= 0:
		_play_death_animation()
		_present_pending_death()
	else:
		_play_hit_animation()
		var hud := get_tree().get_first_node_in_group("game_hud")
		if is_instance_valid(hud) and hud.has_method("show_damage_feedback"):
			hud.call("show_damage_feedback", amount)

func _present_pending_death() -> void:
	var hud := get_tree().get_first_node_in_group("game_hud")
	if is_instance_valid(hud) and hud.has_method("open_death_choices"):
		hud.call("open_death_choices", self)

func revive_at_death() -> bool:
	if not is_dead:
		return false
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	var previous_position := global_position
	var previous_velocity := velocity
	var player_data: Dictionary = SaveManager.state.get("player", {})
	var balance := int(player_data.get("hypercoins", 0))
	if balance < REVIVE_HYPERCOIN_COST:
		return false
	player_data["hypercoins"] = balance - REVIVE_HYPERCOIN_COST
	player_data["hp"] = maxi(1, int(player_data.get("max_hp", 100)))
	player_data["death_pending"] = false
	player_data.erase("death_position")
	SaveManager.state["player"] = player_data
	global_position = death_position
	velocity = Vector3.ZERO
	SaveManager.set_player_transform(scene_id, global_position, visual_root.rotation.y)
	if not SaveManager.save_game():
		SaveManager.state = previous_state
		global_position = previous_position
		velocity = previous_velocity
		return false
	is_dead = false
	_play_idle_animation()
	return true

func return_home_after_death(transition_scene: bool = true) -> bool:
	if not is_dead:
		return false
	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	var previous_scene_id := scene_id
	var previous_position := global_position
	var previous_velocity := velocity
	var player_data: Dictionary = SaveManager.state.get("player", {})
	player_data["hp"] = maxi(1, int(player_data.get("max_hp", 100)))
	player_data["death_pending"] = false
	player_data.erase("death_position")
	player_data["credits"] = maxi(0, int(player_data.get("credits", 0)) - DEATH_CREDIT_PENALTY)
	SaveManager.state["player"] = player_data
	var home_spawn := Vector3(0, 0, 1.0)
	SaveManager.set_player_transform("lagoa_da_porta_home", home_spawn, 0.0)
	if not SaveManager.save_game():
		SaveManager.state = previous_state
		return false
	# Move the outgoing node to the destination identity first so it cannot
	# overwrite the saved home spawn during its final autosave.
	scene_id = "lagoa_da_porta_home"
	global_position = home_spawn
	velocity = Vector3.ZERO
	if not transition_scene:
		is_dead = false
		_play_idle_animation()
		return true
	var result: Error = home_scene_transition_override.call() if home_scene_transition_override.is_valid() else get_tree().change_scene_to_file(home_scene_path)
	if result != OK:
		scene_id = previous_scene_id
		global_position = previous_position
		velocity = previous_velocity
		SaveManager.state = previous_state
		SaveManager.set_player_transform(previous_scene_id, previous_position, visual_root.rotation.y)
		SaveManager.save_game()
		push_warning("PlayerController: retorno à residência cancelado; estado anterior restaurado.")
		return false
	return true

func _play_hit_animation() -> void:
	var animation_controller := get_node_or_null("AnimationController")
	if is_instance_valid(animation_controller) and animation_controller.has_method("play_hit"):
		animation_controller.call("play_hit")

func _play_death_animation() -> void:
	var animation_controller := get_node_or_null("AnimationController")
	if is_instance_valid(animation_controller) and animation_controller.has_method("play_death"):
		animation_controller.call("play_death")

func _play_idle_animation() -> void:
	var animation_controller := get_node_or_null("AnimationController")
	if is_instance_valid(animation_controller) and animation_controller.has_method("play_idle"):
		animation_controller.call("play_idle")
