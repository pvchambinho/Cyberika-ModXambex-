extends Area3D
## Ponto de armazenamento residencial com transferência persistente entre inventário e casa.

var nearby_player: CharacterBody3D
var prompt: Label3D
var panel: PanelContainer
var item_list: VBoxContainer
var status_label: Label
var catalog: Dictionary = {}

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_load_catalog()
	_build_prompt()
	_build_panel()

func _process(_delta: float) -> void:
	if is_instance_valid(prompt):
		prompt.visible = is_instance_valid(nearby_player) and not panel.visible
	if is_instance_valid(nearby_player) and Input.is_action_just_pressed("interact"):
		panel.visible = not panel.visible
		if panel.visible:
			_refresh_panel()
	if panel.visible and Input.is_action_just_pressed("ui_cancel"):
		panel.visible = false

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("player"):
		nearby_player = body

func _on_body_exited(body: Node3D) -> void:
	if body == nearby_player:
		nearby_player = null
		panel.visible = false

func _load_catalog() -> void:
	var file := FileAccess.open("res://data/items/item_catalog.json", FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		catalog = parsed.get("items", {})

func _build_prompt() -> void:
	prompt = Label3D.new()
	prompt.text = "E — ARMAZENAMENTO"
	prompt.font_size = 26
	prompt.pixel_size = 0.01
	prompt.modulate = Color(0.55, 0.92, 1.0)
	prompt.position = Vector3(0, 2.1, 0)
	prompt.visible = false
	add_child(prompt)

func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "StorageInterface"
	add_child(layer)
	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.position = Vector2(-230, -220)
	panel.add_theme_stylebox_override("panel", _panel_style())
	get_viewport().size_changed.connect(_fit_panel_to_viewport)
	_fit_panel_to_viewport()
	layer.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	margin.add_child(stack)
	var heading := Label.new()
	heading.text = "RESIDÊNCIA // ARMAZENAMENTO"
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	stack.add_child(heading)
	status_label = Label.new()
	stack.add_child(status_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	item_list = VBoxContainer.new()
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(item_list)
	var close := Button.new()
	close.text = "FECHAR"
	close.pressed.connect(func() -> void: panel.visible = false)
	stack.add_child(close)
	panel.visible = false

func _fit_panel_to_viewport() -> void:
	if not is_instance_valid(panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var panel_size := Vector2(
		maxf(1.0, minf(460.0, viewport_size.x - 32.0)),
		maxf(1.0, minf(440.0, viewport_size.y - 64.0))
	)
	panel.custom_minimum_size = panel_size
	panel.position = -panel_size * 0.5

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.035, 0.065, 0.97)
	style.border_color = Color(0.12, 0.62, 0.78, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	return style

func _refresh_panel() -> void:
	for child in item_list.get_children():
		child.queue_free()
	var inventory: Array = SaveManager.state.get("player", {}).get("inventory", [])
	var storage := SaveManager.get_home_storage()
	var capacity := int(SaveManager.state.get("home", {}).get("storage_capacity", 40))
	status_label.text = "Inventário: %d tipos  •  Casa: %d/%d espaços" % [inventory.size(), storage.size(), capacity]
	_add_section_label("GUARDAR NA RESIDÊNCIA")
	if inventory.is_empty():
		_add_section_label("Inventário vazio.")
	else:
		for item in inventory:
			if item is Dictionary:
				var item_id := str(item.get("id", ""))
				var quantity := int(item.get("quantity", 0))
				_add_transfer_button("GUARDAR  %s  x%d" % [_item_name(item_id), quantity], _deposit.bind(item_id, quantity))
	_add_section_label("RETIRAR DO ARMAZENAMENTO")
	if storage.is_empty():
		_add_section_label("Armazenamento vazio.")
	else:
		for item in storage:
			if item is Dictionary:
				var item_id := str(item.get("id", ""))
				var quantity := int(item.get("quantity", 0))
				_add_transfer_button("RETIRAR  %s  x%d" % [_item_name(item_id), quantity], _withdraw.bind(item_id, quantity))

func _item_name(item_id: String) -> String:
	return str(catalog.get(item_id, {}).get("name", item_id))

func _add_section_label(value: String) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", Color(0.82, 0.9, 0.97))
	item_list.add_child(label)

func _add_transfer_button(value: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0, 34)
	button.pressed.connect(callback)
	item_list.add_child(button)

func _deposit(item_id: String, quantity: int) -> void:
	if not SaveManager.deposit_inventory_item(item_id, quantity):
		status_label.text = "Não foi possível guardar este item."
		return
	_refresh_panel()

func _withdraw(item_id: String, quantity: int) -> void:
	if not SaveManager.withdraw_home_item(item_id, quantity):
		status_label.text = "Não foi possível retirar este item."
		return
	_refresh_panel()
