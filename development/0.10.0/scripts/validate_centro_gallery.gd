extends SceneTree
## Valida entrada, circulação física, serviços, cardápio e saída da Galeria Centro.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var save_manager = load("res://scripts/save_manager.gd").new()
	root.add_child(save_manager)
	save_manager.new_game()
	var packed: PackedScene = load("res://scenes/centro_gallery_interior.tscn")
	if packed == null:
		_fail("A cena da Galeria Centro não foi importada.")
		return
	var gallery := packed.instantiate()
	root.add_child(gallery)
	await process_frame
	await physics_frame

	var stores := get_nodes_in_group("gallery_storefronts")
	var access_points := get_nodes_in_group("gallery_shop_points")
	var colliders := get_nodes_in_group("gallery_interior_colliders")
	if stores.size() != 3 or access_points.size() != 3:
		_fail("A Galeria Centro precisa de três lojas com pontos de serviço.")
		return
	if colliders.size() != 2:
		_fail("Piso e paredes precisam manter seus conjuntos de colisão.")
		return

	var exit_portal := gallery.get_node_or_null("GalleryExitPortal") as Area3D
	if exit_portal == null or str(exit_portal.get("destination_scene")) != "res://scenes/visual_foundation.tscn" or str(exit_portal.get("destination_scene_id")) != "lagoa_da_porta_outside":
		_fail("A saída da Galeria precisa retornar à rua com destino persistente válido.")
		return
	var router = load("res://scripts/scene_router.gd").new()
	if str(router.get_scene_path("centro_gallery_interior")) != "res://scenes/centro_gallery_interior.tscn":
		_fail("O roteador não reconhece o interior salvo da Galeria Centro.")
		return

	var player_nodes := get_nodes_in_group("player_character")
	if player_nodes.size() != 1:
		_fail("O interior precisa instanciar exatamente um protagonista.")
		return
	var player := player_nodes[0] as CharacterBody3D
	if player == null or player.global_position.distance_to(Vector3(0.0, 0.0, -5.0)) > 0.1:
		_fail("A entrada da Galeria não posicionou o protagonista no ponto interno configurado.")
		return
	player.set_physics_process(false)

	var hud := get_first_node_in_group("game_hud")
	if hud == null or not hud.has_method("_open_economy_panel"):
		_fail("HUD de serviços não foi instanciada no interior.")
		return

	# O caminho entra pelo corredor lateral, contorna o fundo do balcão central
	# e percorre o eixo livre diante das três lojas usando a física do CharacterBody3D.
	if not await _walk_to(player, Vector3(3.5, 0.0, -5.0)):
		_fail("Protagonista não conseguiu contornar o acesso interno.")
		return
	if not await _walk_to(player, Vector3(3.5, 0.0, 0.4)):
		_fail("Protagonista não alcançou o corredor comercial.")
		return

	var expected_positions := {
		"Mercado Nexo": -7.0,
		"Café da Praça": 0.0,
		"Ateliê Digital": 7.0
	}
	var expected_modes := {
		"Mercado Nexo": "shop",
		"Café da Praça": "cafe",
		"Ateliê Digital": "crafting"
	}
	var cafe_actions := 0
	for store_name in ["Mercado Nexo", "Café da Praça", "Ateliê Digital"]:
		var access: Area3D
		for candidate in access_points:
			if str(candidate.get_meta("store_name", "")) == store_name:
				access = candidate as Area3D
				break
		if access == null:
			_fail("Ponto de serviço ausente: " + store_name)
			return
		var target := Vector3(float(expected_positions[store_name]), 0.0, 0.4)
		if not await _walk_to(player, target):
			_fail("Protagonista não conseguiu alcançar fisicamente: " + store_name)
			return
		await physics_frame
		await physics_frame
		if gallery.get("nearby_shop") != access:
			_fail("A área física de atendimento não detectou o protagonista em: " + store_name)
			return
		gallery.call("_open_shop", access)
		var mode := str(expected_modes[store_name])
		if str(hud.get("economy_mode")) != mode or not bool(hud.get("economy_panel").visible):
			_fail("A loja não abriu o painel econômico esperado: " + store_name)
			return
		if mode == "cafe":
			for child in hud.get("economy_list").get_children():
				if child is Button and str(child.text).begins_with("PEDIR "):
					cafe_actions += 1

	if cafe_actions != 3:
		_fail("O Café da Praça precisa oferecer três itens próprios no cardápio.")
		return

	var economy_manager = load("res://scripts/economy_manager.gd").new()
	root.add_child(economy_manager)
	await process_frame
	var cafe_catalog: Dictionary = economy_manager.get_catalog()
	for cafe_item in ["cafe_cafezinho", "cafe_pao_chapa", "cafe_marmita"]:
		if not cafe_catalog.has(cafe_item) or str(cafe_catalog[cafe_item].get("shop_category", "")) != "cafe" or str(cafe_catalog[cafe_item].get("category", "")) != "consumable":
			_fail("Item próprio do cardápio ausente ou inválido: " + cafe_item)
			return

	# Retorna pelo corredor lateral e confirma a ativação física da área de saída.
	if not await _walk_to(player, Vector3(3.5, 0.0, 0.4)):
		_fail("Protagonista não conseguiu retornar ao corredor de saída.")
		return
	if not await _walk_to(player, Vector3(3.5, 0.0, -6.55)):
		_fail("Protagonista não conseguiu alcançar a área de saída.")
		return
	if not await _walk_to(player, Vector3(0.0, 0.0, -6.55)):
		_fail("Protagonista não conseguiu alcançar a porta de saída.")
		return
	await physics_frame
	await physics_frame
	if exit_portal.get("nearby_player") != player:
		_fail("A saída física da Galeria não detectou o protagonista.")
		return

	# Verifica também a área de entrada externa, sem executar a troca de cena
	# nem iniciar qualquer teste em aparelho Android.
	gallery.queue_free()
	await process_frame
	# A validação anterior de restauração pode deixar o autoload em uma cena interna.
	# A cena externa só constrói jogador e portais quando o estado persistido aponta para a rua.
	var active_save_manager := root.get_node_or_null("SaveManager")
	if active_save_manager != null:
		var active_state: Dictionary = active_save_manager.get("state")
		if active_state.has("player") and active_state["player"] is Dictionary:
			active_state["player"]["scene_id"] = "lagoa_da_porta_outside"
			active_save_manager.set("state", active_state)
	var exterior_scene: PackedScene = load("res://scenes/visual_foundation.tscn")
	if exterior_scene == null:
		_fail("A cena externa da rua não foi importada.")
		return
	var exterior: Node3D = exterior_scene.instantiate() as Node3D
	if exterior == null:
		_fail("A cena externa da rua não pôde ser instanciada como Node3D.")
		return
	root.add_child(exterior)
	await process_frame
	await physics_frame
	var entry_portal := exterior.get_node_or_null("CentroGalleryEntryPortal") as Area3D
	var street_player := exterior.get_node_or_null("Player") as CharacterBody3D
	if entry_portal == null or street_player == null:
		_fail("A rua não instanciou o portal de entrada da Galeria e o protagonista.")
		return
	var entry_spawn: Vector3 = entry_portal.get("destination_spawn")
	if str(entry_portal.get("destination_scene")) != "res://scenes/centro_gallery_interior.tscn" or str(entry_portal.get("destination_scene_id")) != "centro_gallery_interior" or entry_spawn.distance_to(Vector3(0.0, 0.0, -5.0)) > 0.1:
		_fail("O portal externo não aponta para a cena e o ponto de chegada internos corretos.")
		return
	street_player.set_physics_process(false)
	street_player.global_position = entry_portal.global_position
	await physics_frame
	await physics_frame
	await physics_frame
	if entry_portal.get("nearby_player") != street_player:
		_fail("A área física do portal externo não detectou o protagonista.")
		return

	print("GALLERY_MOVEMENT_OK: street entry trigger, corridor navigation, three physical shop areas, cafe catalog, collision-safe route and exit trigger validated.")
	quit(0)

func _walk_to(player: CharacterBody3D, target: Vector3) -> bool:
	for frame_index in range(360):
		var offset := Vector3(target.x - player.global_position.x, 0.0, target.z - player.global_position.z)
		if offset.length() <= 0.14:
			player.velocity = Vector3.ZERO
			await physics_frame
			player.move_and_slide()
			await physics_frame
			return true
		player.velocity = offset.normalized() * float(player.get("walk_speed"))
		await physics_frame
		player.move_and_slide()
	return false

func _fail(message: String) -> void:
	push_error("GALLERY_INTERIOR_VALIDATION_FAILED: " + message)
	quit(1)
