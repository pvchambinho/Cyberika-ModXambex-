extends SceneTree
## Confere os quatro cômodos, armazenamento e ausência de coordenadas inventadas.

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
		actual.append(room.get("id", ""))
	for room_id in expected:
		if not actual.has(room_id):
			_fail("Cômodo obrigatório ausente: " + room_id)
			return
	var anchor: Dictionary = data.get("geographic_anchor", {})
	if anchor.get("neighborhood", "") != "Lagoa da Porta" or anchor.get("coordinates", "missing") != null:
		_fail("Âncora geográfica incorreta ou coordenadas não verificadas.")
		return
	if data.get("storage", {}).get("id", "") != "home_storage":
		_fail("Armazenamento residencial não configurado.")
		return
	if not FileAccess.file_exists("res://scenes/home_interior.tscn") or not FileAccess.file_exists("res://scripts/door_portal.gd"):
		_fail("Cena ou lógica de porta ausente.")
		return
	print("HOME_OK: Lagoa da Porta, quatro cômodos, armazenamento e transição por porta.")
	quit(0)

func _fail(message: String) -> void:
	push_error("HOME_VALIDATION_FAILED: " + message)
	quit(1)