extends Node
## Testa a fatia de rua com protagonista, raider 3D e recompensas de combate.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	SaveManager.new_game()
	var credits_before := int(SaveManager.state["player"].get("credits", 0))
	var xp_before := int(SaveManager.state["player"].get("experience", 0))
	var packed: PackedScene = load("res://scenes/visual_foundation.tscn")
	if packed == null:
		_fail("Cena da rua não carregou.")
		return
	var world: Node3D = packed.instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().physics_frame
	var street_meshes := world.find_children("*", "MeshInstance3D", true, false)
	if street_meshes.size() < 200:
		_fail("Rua ainda não instanciou a arquitetura modular detalhada.")
		return
	var building_colliders := world.find_children("*_Collision", "StaticBody3D", true, false)
	if building_colliders.size() != 5:
		_fail("Os cinco edifícios modulares precisam de colisão física.")
		return
	var player := world.get_node_or_null("Player")
	var raider := world.get_node_or_null("Raider_Street_01")
	if player == null or raider == null:
		_fail("Protagonista ou raider não apareceu na rua.")
		return
	if not raider.is_in_group("enemies"):
		_fail("Raider não entrou no grupo de inimigos.")
		return
	raider.call("take_damage", 90)
	await get_tree().process_frame
	var player_data: Dictionary = SaveManager.state.get("player", {})
	if int(player_data.get("credits", 0)) != credits_before + 45:
		_fail("Derrotar raider não concedeu Créditos.")
		return
	if int(player_data.get("experience", 0)) != xp_before + 35:
		_fail("Derrotar raider não concedeu XP.")
		return
	if is_instance_valid(world.get_node_or_null("Raider_Street_01")):
		_fail("Raider derrotado não foi removido da cena.")
		return
	world.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.bak"))
	print("WORLD_SCENE_OK: player, animated raider, defeat, credits and XP.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("WORLD_SCENE_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
