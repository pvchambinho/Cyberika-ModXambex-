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

	var expected := ["living_room", "bedroom", "kitchen", "bathroom"]
	var actual: Array = []
	for room in data.get("rooms", []):
		if not room is Dictionary:
			_fail("Definição de cômodo inválida.")
			return
		var room_id := str(room.get("id", ""))
		if room_id.is_empty() or actual.has(room_id):
			_fail("Identificador de cômodo vazio ou duplicado: " + room_id)
			return
		actual.append(room_id)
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
	if storage.get("id", "") != "home_storage" or int(storage.get("capacity", 0)) != 40:
		_fail("Armazenamento residencial ausente ou com capacidade divergente.")
		return
	if not FileAccess.file_exists("res://scenes/home_interior.tscn") or not FileAccess.file_exists("res://scripts/door_portal.gd"):
		_fail("Cena ou lógica de porta ausente.")
		return
	print("HOME_OK: Lagoa da Porta, referência cartográfica restrita, quatro cômodos e armazenamento.")
	quit(0)

func _fail(message: String) -> void:
	push_error("HOME_VALIDATION_FAILED: " + message)
	quit(1)
