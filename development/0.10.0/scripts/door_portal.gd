extends Area3D
## Portal de porta interativa. A malha/arte da porta pode ser substituída sem alterar a lógica.

@export_file("*.tscn") var destination_scene: String
@export var destination_scene_id: String = ""
@export var destination_spawn: Vector3 = Vector3.ZERO
@export var prompt_text: String = "E — Entrar"

var nearby_player: CharacterBody3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(_delta: float) -> void:
	if is_instance_valid(nearby_player) and Input.is_action_just_pressed("interact"):
		_transition()

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("player"):
		nearby_player = body

func _on_body_exited(body: Node3D) -> void:
	if body == nearby_player:
		nearby_player = null

func _transition() -> void:
	if destination_scene.is_empty() or destination_scene_id.is_empty():
		push_error("DoorPortal: destino não configurado.")
		return
	var player := nearby_player
	SaveManager.set_player_transform(destination_scene_id, destination_spawn, 0.0)
	SaveManager.save_game()
	player.scene_id = destination_scene_id
	player.global_position = destination_spawn
	player.set_physics_process(false)
	var result := get_tree().change_scene_to_file(destination_scene)
	if result != OK:
		player.set_physics_process(true)
		push_error("DoorPortal: falha ao abrir destino: " + destination_scene)