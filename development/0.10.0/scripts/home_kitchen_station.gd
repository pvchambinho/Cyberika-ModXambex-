extends Area3D
## Bancada da cozinha residencial, conectada ao sistema central de fabricação.

var nearby_player: CharacterBody3D
var prompt: Label3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt = Label3D.new()
	prompt.text = "E — USAR BANCADA"
	prompt.font_size = 26
	prompt.pixel_size = 0.01
	prompt.modulate = Color(0.55, 0.92, 1.0)
	prompt.position = Vector3(0.0, 1.9, 0.0)
	prompt.visible = false
	add_child(prompt)

func _process(_delta: float) -> void:
	if is_instance_valid(prompt):
		prompt.visible = is_instance_valid(nearby_player)
	if is_instance_valid(nearby_player) and Input.is_action_just_pressed("interact"):
		_open_workshop()

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("player"):
		nearby_player = body

func _on_body_exited(body: Node3D) -> void:
	if body == nearby_player:
		nearby_player = null

func _open_workshop() -> bool:
	for candidate in get_tree().get_nodes_in_group("game_hud"):
		if is_instance_valid(candidate) and candidate.has_method("_open_economy_panel"):
			candidate.call("_open_economy_panel", "crafting")
			return true
	return false
