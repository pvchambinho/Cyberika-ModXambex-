extends SceneTree
## Valida o interior comercial, circulação, portas e abertura dos três serviços.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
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
	var hud := get_first_node_in_group("game_hud")
	if hud == null or not hud.has_method("_open_economy_panel"):
		_fail("HUD de serviços não foi instanciada no interior.")
		return
	var seen_modes: Dictionary = {}
	var cafe_actions := 0
	for point in access_points:
		var mode := str(point.get_meta("shop_mode",""))
		var store_name := str(point.get_meta("store_name",""))
		if not ["shop","cafe","crafting"].has(mode) or store_name.is_empty():
			_fail("Ponto comercial sem identificação ou serviço reconhecido.")
			return
		gallery.call("_open_shop",point)
		if str(hud.get("economy_mode")) != mode or not bool(hud.get("economy_panel").visible):
			_fail("A loja não abriu o painel econômico esperado: " + store_name)
			return
		seen_modes[mode] = true
		if mode == "cafe":
			for child in hud.get("economy_list").get_children():
				if child is Button and str(child.text).begins_with("PEDIR "):
					cafe_actions += 1
	if not seen_modes.has("shop") or not seen_modes.has("cafe") or not seen_modes.has("crafting"):
		_fail("Mercado, Café e Ateliê precisam abrir painéis independentes.")
		return
	if cafe_actions != 3:
		_fail("O Café da Praça precisa oferecer três itens próprios no cardápio.")
		return
	var economy_manager = load("res://scripts/economy_manager.gd").new()
	root.add_child(economy_manager)
	await process_frame
	var cafe_catalog: Dictionary = economy_manager.get_catalog()
	for cafe_item in ["cafe_cafezinho","cafe_pao_chapa","cafe_marmita"]:
		if not cafe_catalog.has(cafe_item) or str(cafe_catalog[cafe_item].get("shop_category","")) != "cafe" or str(cafe_catalog[cafe_item].get("category","")) != "consumable":
			_fail("Item próprio do cardápio ausente ou inválido: " + cafe_item)
			return
	print("GALLERY_INTERIOR_OK: street entry route, saved scene route, exit portal, three service panels, three cafe products, player and collision groups validated.")
	quit(0)

func _fail(message: String) -> void:
	push_error("GALLERY_INTERIOR_VALIDATION_FAILED: " + message)
	quit(1)
