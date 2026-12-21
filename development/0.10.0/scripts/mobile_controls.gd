extends CanvasLayer
## Controles táteis provisórios para validar movimentação no Android.
## Os botões alimentam as mesmas Input Actions usadas pelo teclado.

const BUTTON_SIZE := Vector2(66.0, 66.0)
const BUTTON_COLOR := Color(0.08, 0.13, 0.2, 0.82)
const ACTIVE_COLOR := Color(0.12, 0.55, 0.72, 0.96)

func _ready() -> void:
	_build_direction_button("move_left", "‹", Vector2(24, -140))
	_build_direction_button("move_right", "›", Vector2(164, -140))
	_build_direction_button("move_up", "⌃", Vector2(94, -210))
	_build_direction_button("move_down", "⌄", Vector2(94, -70))
	_build_action_button("interact", "E", Vector2(-104, -142))
	_build_action_button("attack", "⚔", Vector2(-104, -230))

func _build_direction_button(action: String, caption: String, offset: Vector2) -> void:
	var button := Button.new()
	var button_names := {
		"move_left": "MoveLeft",
		"move_right": "MoveRight",
		"move_up": "MoveUp",
		"move_down": "MoveDown"
	}
	button.name = str(button_names.get(action, action))
	button.text = caption
	button.custom_minimum_size = BUTTON_SIZE
	button.size = BUTTON_SIZE
	button.anchor_left = 0.0
	button.anchor_top = 1.0
	button.anchor_right = 0.0
	button.anchor_bottom = 1.0
	button.position = offset
	button.add_theme_font_size_override("font_size", 30)
	button.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	button.add_theme_stylebox_override("normal", _style(BUTTON_COLOR))
	button.add_theme_stylebox_override("hover", _style(BUTTON_COLOR.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", _style(ACTIVE_COLOR))
	button.button_down.connect(func() -> void: Input.action_press(action))
	button.button_up.connect(func() -> void: Input.action_release(action))
	add_child(button)

func _build_action_button(action: String, caption: String, offset: Vector2) -> void:
	var button := Button.new()
	button.name = action.capitalize() + "Button"
	button.text = caption
	button.custom_minimum_size = Vector2(76, 76)
	button.size = Vector2(76, 76)
	button.anchor_left = 1.0
	button.anchor_top = 1.0
	button.anchor_right = 1.0
	button.anchor_bottom = 1.0
	button.position = offset
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	button.add_theme_stylebox_override("normal", _style(BUTTON_COLOR))
	button.add_theme_stylebox_override("pressed", _style(ACTIVE_COLOR))
	button.button_down.connect(func() -> void: Input.action_press(action))
	button.button_up.connect(func() -> void: Input.action_release(action))
	add_child(button)

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 18
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_left = 18
	style.corner_radius_bottom_right = 18
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.3, 0.75, 0.9, 0.65)
	return style

func _exit_tree() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down", "interact", "attack"]:
		Input.action_release(action)
