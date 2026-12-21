extends Area3D
## Ponto de descanso da residência: recupera a vida e aplica intervalo persistente.

const REST_COOLDOWN_SECONDS := 4 * 60 * 60
var nearby_player: CharacterBody3D
var prompt: Label3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt = Label3D.new()
	prompt.text = "E — DESCANSAR"
	prompt.font_size = 26
	prompt.pixel_size = 0.01
	prompt.modulate = Color(0.55, 0.92, 1.0)
	prompt.position = Vector3(0.0, 2.0, 0.0)
	prompt.visible = false
	add_child(prompt)

func _process(_delta: float) -> void:
	if is_instance_valid(prompt):
		prompt.visible = is_instance_valid(nearby_player)
	if is_instance_valid(nearby_player) and Input.is_action_just_pressed("interact"):
		_rest()

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("player"):
		nearby_player = body

func _on_body_exited(body: Node3D) -> void:
	if body == nearby_player:
		nearby_player = null

func _rest() -> void:
	var player: Dictionary = SaveManager.state.get("player", {})
	var current_hp := int(player.get("hp", 100))
	var max_hp := maxi(1, int(player.get("max_hp", 100)))
	if current_hp >= max_hp:
		prompt.text = "INTEGRIDADE JÁ ESTÁ COMPLETA"
		return

	var home: Dictionary = SaveManager.state.get("home", {})
	var now := int(Time.get_unix_time_from_system())
	var last_rest := int(home.get("last_rest_unix", 0))
	var elapsed := now - last_rest
	if last_rest > 0 and elapsed < REST_COOLDOWN_SECONDS:
		var remaining := REST_COOLDOWN_SECONDS - maxi(0, elapsed)
		prompt.text = "DESCANSO EM %02d:%02d" % [int(remaining / 3600), int((remaining % 3600) / 60)]
		return

	var previous_state: Dictionary = SaveManager.state.duplicate(true)
	var restored := max_hp - current_hp
	player["hp"] = max_hp
	home["last_rest_unix"] = now
	SaveManager.state["player"] = player
	SaveManager.state["home"] = home
	if not SaveManager.save_game():
		SaveManager.state = previous_state
		prompt.text = "NÃO FOI POSSÍVEL SALVAR O DESCANSO"
		return
	prompt.text = "DESCANSO CONCLUÍDO • +%d VIDA" % restored
