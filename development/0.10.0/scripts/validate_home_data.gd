extends SceneTree
## Confere a residência da Lagoa da Porta, seus cômodos e os limites da referência cartográfica.

func _initialize() -> void:
	var file := FileAccess.open("res://data/world/home_lagoa_da_porta.json", FileAccess.READ)
	if file == null:
		_fail("Arquivo de residência ausente.")
		return
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		_fail("JSON da residência inválido.")
		return

	if data.get("id", "") != "lagoa_da_porta_home" or data.get("display_name", "") != "Residência — Lagoa da Porta":
		_fail("Identidade e nome de exibição da residência divergentes.")
		return
	var expected := ["living_room", "bedroom", "kitchen", "bathroom"]
	var expected_names := ["Sala", "Quarto", "Cozinha", "Banheiro"]
	var expected_purposes := ["social_and_mission_hub", "rest_and_character_customization", "crafting_and_consumables", "residential_detail"]
	var actual: Array = []
	var actual_names: Array = []
	for room in data.get("rooms", []):
		if not room is Dictionary:
			_fail("Definição de cômodo inválida.")
			return
		var room_id := str(room.get("id", ""))
		if room_id.is_empty() or actual.has(room_id):
			_fail("Identificador de cômodo vazio ou duplicado: " + room_id)
			return
		actual.append(room_id)
		var room_name := str(room.get("name", ""))
		if room_name.is_empty() or actual_names.has(room_name):
			_fail("Nome de cômodo vazio ou duplicado: " + room_name)
			return
		actual_names.append(room_name)
		var expected_index := expected.find(room_id)
		if expected_index < 0 or room_name != expected_names[expected_index] or str(room.get("purpose", "")) != expected_purposes[expected_index]:
			_fail("Nome ou função do cômodo diverge do projeto residencial: " + room_id)
			return
	if actual.size() != expected.size():
		_fail("A residência deve conter exatamente quatro cômodos.")
		return
	for room_id in expected:
		if not actual.has(room_id):
			_fail("Cômodo obrigatório ausente: " + room_id)
			return

	var anchor: Dictionary = data.get("geographic_anchor", {})
	if anchor.get("neighborhood", "") != "Lagoa da Porta":
		_fail("A residência deve permanecer ancorada na Lagoa da Porta.")
		return
	if anchor.get("municipality", "") != "Tobias Barreto" or anchor.get("state", "") != "Sergipe":
		_fail("Município ou estado da âncora residencial incorreto.")
		return
	if anchor.get("street_reference", "") != "Travessa Maria Alves de Menezes (Maria Mulata)":
		_fail("Referência cartográfica da residência divergente.")
		return
	if anchor.get("street_reference_usage", "") != "cartographic_reference_only":
		_fail("A referência da travessa deve permanecer exclusivamente cartográfica.")
		return
	if anchor.get("coordinates", "missing") != null or anchor.get("mapping_status", "") != "pending_verified_cartography":
		_fail("Coordenadas ou estado cartográfico residencial foram tratados como verificados sem evidência.")
		return
	if data.get("art_status", "") != "graybox_layout_only":
		_fail("O estado visual residencial precisa refletir o acabamento ainda pendente.")
		return

	var storage: Dictionary = data.get("storage", {})
	if storage.get("id", "") != "home_storage" or storage.get("name", "") != "Armário de armazenamento" or int(storage.get("capacity", 0)) != 40:
		_fail("Armazenamento residencial ausente ou com capacidade divergente.")
		return
	var required_resources := [
		"res://scenes/home_interior.tscn",
		"res://scripts/home_interior.gd",
		"res://scripts/door_portal.gd",
		"res://scripts/home_rest_station.gd",
		"res://scripts/home_storage_interaction.gd",
		"res://scripts/home_kitchen_station.gd",
		"res://scenes/player.tscn",
		"res://scripts/player_controller.gd",
		"res://scripts/player_animation_controller.gd",
		"res://scripts/player_combat.gd",
		"res://art/characters/player/player.glb",
		"res://scripts/mobile_controls.gd",
		"res://scripts/modxambex_menu.gd",
		"res://scripts/game_hud.gd",
		"res://art/environment/home/home_furniture.glb"
	]
	for resource_path in required_resources:
		if not FileAccess.file_exists(resource_path):
			_fail("Recurso exigido pela integração residencial ausente: " + resource_path)
			return
	if data.get("entry_scene", "") != "res://scenes/home_interior.tscn" or data.get("outside_scene_id", "") != "lagoa_da_porta_outside":
		_fail("Destino de entrada ou identificador do exterior residencial divergente.")
		return

	var transitions: Dictionary = data.get("transitions", {})
	if transitions.get("entry_action", "") != "interact" or transitions.get("exit_action", "") != "interact":
		_fail("Entrada e saída da residência devem permanecer baseadas em interação.")
		return
	if transitions.get("continuous_world_goal", false) != true or transitions.get("teleport_menu_required", true) != false:
		_fail("A residência não pode exigir menu de teleporte e deve preservar a integração com o mundo contínuo.")
		return

	var customization: Dictionary = data.get("customization", {})
	if typeof(customization.get("unlocked_items", null)) != TYPE_ARRAY or typeof(customization.get("placed_items", null)) != TYPE_ARRAY:
		_fail("Os dados de personalização residencial devem manter listas válidas de itens.")
		return
	print("HOME_OK: Lagoa da Porta, referência cartográfica restrita, quatro cômodos e armazenamento.")
	quit(0)

func _fail(message: String) -> void:
	push_error("HOME_VALIDATION_FAILED: " + message)
	quit(1)
