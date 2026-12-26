extends Node
## Testa entrada e saída reais da residência usando DoorPortal, Input e change_scene_to_file.
## O monitor é movido para SceneTree.root para sobreviver às duas trocas de cena.

var phase := 0
var _observed_scene: Node

func _ready() -> void:
	_boot.call_deferred()

func _boot() -> void:
	SaveManager.new_game()
	var tree := get_tree()
	var old_parent := get_parent()
	old_parent.remove_child(self)
	tree.root.add_child(self)
	_observed_scene = tree.current_scene
	var result := tree.change_scene_to_file("res://scenes/visual_foundation.tscn")
	if result != OK:
		_fail("Não foi possível iniciar a cena externa para testar o portal residencial.")

func _process(_delta: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var active_scene := tree.current_scene
	if active_scene == null or active_scene == _observed_scene:
		return
	_observed_scene = active_scene
	_on_scene_changed.call_deferred(active_scene)

func _on_scene_changed(scene: Node) -> void:
	await get_tree().process_frame
	if phase == 0:
		phase = 1
		var player := scene.get_node_or_null("Player") as CharacterBody3D
		var portal := scene.get_node_or_null("HomeEntryPortal") as Area3D
		if player == null or portal == null:
			_fail("Cena externa não instanciou protagonista ou portal de entrada residencial.")
			return
		player.global_position = portal.global_position
		for frame_index in range(3):
			await get_tree().physics_frame
		if portal.get("nearby_player") != player:
			_fail("Protagonista não ativou fisicamente a área do portal de entrada.")
			return
		Input.action_press("interact")
		await get_tree().process_frame
		Input.action_release("interact")
		return
	if phase == 1:
		phase = 2
		var player := scene.get_node_or_null("Player") as CharacterBody3D
		if player == null or str(player.get("scene_id")) != "lagoa_da_porta_home":
			_fail("Entrada não carregou a residência com o identificador de cena esperado.")
			return
		if player.global_position.distance_to(Vector3(0.0, 0.0, 1.0)) > 0.05:
			_fail("Entrada residencial não aplicou o ponto de chegada configurado.")
			return
		var exit_portal: Area3D
		var portal_script := load("res://scripts/door_portal.gd")
		for candidate in scene.find_children("*", "Area3D", true, false):
			if candidate.get_script() == portal_script:
				exit_portal = candidate as Area3D
				break
		if exit_portal == null:
			_fail("Residência não instanciou o DoorPortal de saída.")
			return
		player.global_position = exit_portal.global_position
		for frame_index in range(3):
			await get_tree().physics_frame
		if exit_portal.get("nearby_player") != player:
			_fail("Protagonista não ativou fisicamente a área do portal de saída.")
			return
		Input.action_press("interact")
		await get_tree().process_frame
		Input.action_release("interact")
		return
	if phase == 2:
		phase = 3
		var player := scene.get_node_or_null("Player") as CharacterBody3D
		if player == null or str(player.get("scene_id")) != "lagoa_da_porta_outside":
			_fail("Saída não retornou à rua com o identificador de cena esperado.")
			return
		if player.global_position.distance_to(Vector3(0.0, 0.0, 3.0)) > 0.05:
			_fail("Saída residencial não aplicou o ponto de chegada externo configurado.")
			return
		var saved_player: Dictionary = SaveManager.state.get("player", {})
		if str(saved_player.get("scene_id", "")) != "lagoa_da_porta_outside":
			_fail("A transição externa não persistiu o identificador da cena no salvamento.")
			return
		print("PORTAL_TRANSITION_OK: outside -> home -> outside; input, spawn and save validated.")
		get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("PORTAL_TRANSITION_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
