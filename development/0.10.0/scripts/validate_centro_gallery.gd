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
	if gallery.get_node_or_null("GalleryExitPortal") == null:
		_fail("A Galeria Centro não possui saída interativa para a rua.")
		return
	var player_nodes := get_nodes_in_group("player_character")
	if player_nodes.size() != 1:
		_fail("O interior precisa instanciar exatamente um protagonista.")
		return
	var hud := get_first_node_in_group("game_hud")
	if hud == null or not hud.has_method("_open_economy_panel"):
		_fail("HUD de serviços não foi instanciada no interior.")
		return
	var expected_modes := {"shop": false, "crafting": false}
	var seen_modes: Dictionary = {}
	for point in access_points:
		var mode := str(point.get_meta("shop_mode",""))
		var store_name := str(point.get_meta("store_name",""))
		if not ["shop","consumables","crafting"].has(mode) or store_name.is_empty():
			_fail("Ponto comercial sem identificação ou serviço reconhecido.")
			return
		gallery.call("_open_shop",point)
		var resolved_mode := "shop" if mode == "consumables" else mode
		if str(hud.get("economy_mode")) != resolved_mode or not bool(hud.get("economy_panel").visible):
			_fail("A loja não abriu o painel econômico esperado: " + store_name)
			return
		seen_modes[resolved_mode] = true
	if not seen_modes.has("shop") or not seen_modes.has("crafting"):
		_fail("Mercado e Ateliê Digital precisam abrir serviços reais de economia.")
		return
	print("GALLERY_INTERIOR_OK: three storefronts, shop/crafting panels, player, exit and collision groups validated.")
	quit(0)

func _fail(message: String) -> void:
	push_error("GALLERY_INTERIOR_VALIDATION_FAILED: " + message)
	quit(1)
