extends Area3D
## Porta interativa entre a rua e o interior residencial.

@export_file("*.tscn") var destination_scene: String
@export var destination_scene_id: String = ""
@export var destination_spawn: Vector3 = Vector3.ZERO
@export var prompt_text: String = "E — Interagir"

var nearby_player: CharacterBody3D
var transition_started := false
var prompt: Label3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt = Label3D.new()
	prompt.text = prompt_text
	prompt.font_size = 30
	prompt.pixel_size = 0.01
	prompt.modulate = Color(0.55, 0.9, 1.0)
	prompt.position = Vector3(0, 2.3, 0)
	prompt.visible = false
	add_child(prompt)

func _process(_delta: float) -> void:
	if is_instance_valid(prompt):
		prompt.visible = is_instance_valid(nearby_player) and not transition_started
	if is_instance_valid(nearby_player) and not transition_started and Input.is_action_just_pressed("interact"):
		_transition()

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("player"):
		nearby_player = body

func _on_body_exited(body: Node3D) -> void:
	if body == nearby_player:
		nearby_player = null

func _transition() -> void:
	if transition_started:
		return
	if not is_instance_valid(nearby_player) or not nearby_player.is_in_group("player"):
		return
	if destination_scene.is_empty() or destination_scene_id.is_empty():
		push_error("DoorPortal: destino não configurado.")
		return
	if not ResourceLoader.exists(destination_scene):
		push_error("DoorPortal: cena de destino inexistente: " + destination_scene)
		return

	var player := nearby_player
	var previous_scene_id: String = player.scene_id
	var previous_position: Vector3 = player.global_position
	var previous_rotation_y := 0.0
	if is_instance_valid(player.visual_root):
		previous_rotation_y = player.visual_root.rotation.y
	transition_started = true
	SaveManager.set_player_transform(destination_scene_id, destination_spawn, 0.0)
	if not SaveManager.save_game():
		# A gravação pode falhar antes de qualquer troca de cena; restaura também
		# o estado em memória para não deixar um destino fantasma no próximo save.
		SaveManager.set_player_transform(previous_scene_id, previous_position, previous_rotation_y)
		transition_started = false
		return
	player.scene_id = destination_scene_id
	player.global_position = destination_spawn
	var result := get_tree().change_scene_to_file(destination_scene)
	if result != OK:
		player.scene_id = previous_scene_id
		player.global_position = previous_position
		SaveManager.set_player_transform(previous_scene_id, previous_position, previous_rotation_y)
		SaveManager.save_game()
		transition_started = false
		push_error("DoorPortal: falha ao abrir destino: " + destination_scene)
