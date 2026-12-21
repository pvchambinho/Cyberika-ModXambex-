extends CharacterBody3D
## Controlador reutilizável do protagonista. O modelo humano GLB é instanciado sob VisualRoot;
## colisão, física e persistência permanecem independentes da camada visual. Testado no pipeline 0.10.0.

@export var walk_speed: float = 4.2
@export var acceleration: float = 18.0
@export var gravity: float = 18.0
@export var turn_speed: float = 12.0
@export var scene_id: String = "lagoa_da_porta_outside"

var autosave_elapsed := 0.0
const AUTOSAVE_INTERVAL := 15.0

func _ready() -> void:
	if SaveManager.state.get("player", {}).get("scene_id", "") == scene_id:
		global_position = SaveManager.get_player_position()
		visual_root.rotation.y = float(SaveManager.state["player"].get("rotation_y", 0.0))

@onready var visual_root: Node3D = $VisualRoot

func _physics_process(delta: float) -> void:
	var input_2d := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Vector3(input_2d.x, 0.0, input_2d.y)
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	var target_velocity := direction * walk_speed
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
	if amount <= 0:
		return
	var player_data: Dictionary = SaveManager.state.get("player", {})
	var protection := int(player_data.get("armor_level", 0))
	var hp := int(player_data.get("hp", 100))
	var max_hp := int(player_data.get("max_hp", 100))
	hp = maxi(0, hp - maxi(1, amount - protection))
	if hp <= 0:
		hp = max_hp
		player_data["credits"] = maxi(0, int(player_data.get("credits", 0)) - 50)
		global_position = Vector3(0, 0, 3)
		velocity = Vector3.ZERO
	player_data["hp"] = hp
	SaveManager.state["player"] = player_data
	# Persistir o ponto de reaparecimento evita voltar ao local da derrota após reiniciar.
	SaveManager.set_player_transform(scene_id, global_position, visual_root.rotation.y)
	SaveManager.save_game()
