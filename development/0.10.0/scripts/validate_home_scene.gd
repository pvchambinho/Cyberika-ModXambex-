extends SceneTree
## Instancia a residência de verdade em headless e verifica jogador, câmera, colisões e porta.
## Esta integração complementa a validação estática do JSON residencial e do salvamento.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed: PackedScene = load("res://scenes/home_interior.tscn")
	if packed == null:
		_fail("Não foi possível carregar a cena da residência.")
		return
	var home: Node3D = packed.instantiate()
	root.add_child(home)
	await process_frame
	await physics_frame
	var player := home.get_node_or_null("Player")
	if player == null or not player.is_in_group("player"):
		_fail("Protagonista não foi instanciado no interior.")
		return
	var portals := home.find_children("*", "Area3D", true, false)
	if portals.is_empty():
		_fail("Porta de saída não foi instanciada.")
		return
	var bodies := home.find_children("*", "StaticBody3D", true, false)
	if bodies.size() < 2:
		_fail("Piso e paredes físicas não foram instanciados.")
		return
	var mod_menu := home.get_node_or_null("ModXambexMenu")
	if mod_menu == null:
		_fail("Menu flutuante ModXambex não foi instanciado no interior.")
		return
	var cameras := home.find_children("*", "Camera3D", true, false)
	if cameras.is_empty():
		_fail("Câmera isométrica da residência ausente.")
		return
	home.queue_free()
	await process_frame
	print("HOME_SCENE_OK: player, portal, collision bodies and camera instantiated.")
	quit(0)

func _fail(message: String) -> void:
	push_error("HOME_SCENE_VALIDATION_FAILED: " + message)
	quit(1)
