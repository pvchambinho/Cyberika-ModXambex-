extends Area3D
## Ponto de busca do Jogo do Anjo integrado a objetos do cenário.

@export var spot_id: String = ""
@export_enum("container", "bin") var spot_kind: String = "bin"

var player_nearby := false
var prompt: Label3D

func _ready() -> void:
	add_to_group("angel_search_spots")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt = Label3D.new()
	prompt.text = "E  •  BUSCAR"
	prompt.font_size = 22
	prompt.pixel_size = 0.008
	prompt.modulate = Color(0.55, 0.92, 1.0)
	prompt.outline_size = 5
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.position = Vector3(0.0, 1.65, 0.0)
	prompt.visible = false
	add_child(prompt)

func _process(_delta: float) -> void:
	# Polling da Input Action também recebe Input.action_press dos botões táteis.
	if player_nearby and Input.is_action_just_pressed("interact"):
		try_search()

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_nearby = true
		prompt.text = "PONTO ESGOTADO" if _already_searched() else "E  •  BUSCAR"
		prompt.visible = true

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_nearby = false
		prompt.visible = false

func _already_searched() -> bool:
	var angel: Dictionary = SaveManager.state.get("angel_game", {})
	var searched: Array = angel.get("searched_spots", [])
	return searched.has(spot_id)

func try_search(save_now: bool = true) -> bool:
	if not player_nearby or spot_id.strip_edges().is_empty():
		return false
	var success := AngelGameManager.search_spot(spot_id, spot_kind, save_now)
	prompt.text = "BUSCA CONCLUÍDA" if success else "PONTO ESGOTADO"
	return success
