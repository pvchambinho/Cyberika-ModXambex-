extends SceneTree
## Teste headless do ciclo de salvamento/carregamento e restauração de posição.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var manager_script: Script = load("res://scripts/save_manager.gd")
	var first: Node = manager_script.new()
	root.add_child(first)
	await process_frame
	first.new_game()
	first.set_player_transform("lagoa_da_porta_home", Vector3(12.5, 0.0, -7.25), 1.2)
	first.set_currency(1250, 3, 9)
	if not first.save_game():
		push_error("Save validation failed: save_game returned false")
		quit(1)
		return
	var second: Node = manager_script.new()
	root.add_child(second)
	await process_frame
	var restored: Vector3 = second.get_player_position()
	var player_data: Dictionary = second.state.get("player", {})
	if not restored.is_equal_approx(Vector3(12.5, 0.0, -7.25)):
		push_error("Save validation failed: player position did not round-trip")
		quit(1)
		return
	if int(player_data.get("credits", -1)) != 1250 or int(player_data.get("hypercoins", -1)) != 3 or int(player_data.get("angel_tokens", -1)) != 9:
		push_error("Save validation failed: currency values did not round-trip")
		quit(1)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	first.queue_free()
	second.queue_free()
	print("Save manager round-trip passed.")
	quit()
