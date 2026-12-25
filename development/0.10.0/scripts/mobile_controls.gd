extends CanvasLayer
## Controles táteis: analógico virtual 360 graus e botões de ação.

const BUTTON_SIZE := Vector2(76.0, 76.0)
const BUTTON_COLOR := Color(0.08, 0.13, 0.2, 0.82)
const ACTIVE_COLOR := Color(0.12, 0.55, 0.72, 0.96)

class VirtualJoystick extends Control:
	signal vector_changed(value: Vector2)
	var active := false
	var vector := Vector2.ZERO
	var knob_position := Vector2.ZERO
	var radius := 62.0
	var touch_index := -1
	var mouse_active := false

	func _ready() -> void:
		custom_minimum_size = Vector2(154, 154)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_STOP
		knob_position = size * 0.5
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		radius = minf(size.x, size.y) * 0.5 - 10.0
		draw_circle(center, radius + 7.0, Color(0.01, 0.025, 0.045, 0.72))
		draw_arc(center, radius, 0.0, TAU, 64, Color(0.22, 0.72, 0.9, 0.85), 3.0, true)
		draw_circle(center, radius - 3.0, Color(0.05, 0.12, 0.19, 0.45))
		draw_circle(knob_position, 27.0, Color(0.08, 0.42, 0.58, 0.96) if active else Color(0.12, 0.25, 0.34, 0.96))
		draw_arc(knob_position, 27.0, 0.0, TAU, 48, Color(0.48, 0.88, 1.0, 0.95), 2.0, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and touch_index == -1 and not mouse_active:
				touch_index = event.index
				active = true
				_update_vector(event.position)
			elif not event.pressed and event.index == touch_index:
				touch_index = -1
				active = false
				_update_vector(size * 0.5)
			accept_event()
		elif event is InputEventScreenDrag and active and event.index == touch_index:
			_update_vector(event.position)
			accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and touch_index == -1:
				mouse_active = true
				active = true
				_update_vector(event.position)
			elif not event.pressed and mouse_active:
				mouse_active = false
				active = false
				_update_vector(size * 0.5)
			accept_event()
		elif event is InputEventMouseMotion and mouse_active:
			_update_vector(event.position)
			accept_event()

	func cancel_input() -> void:
		touch_index = -1
		mouse_active = false
		active = false
		_update_vector(size * 0.5)

	func _update_vector(pointer: Vector2) -> void:
		var center := size * 0.5
		var offset := pointer - center
		if offset.length() > radius:
			offset = offset.normalized() * radius
		var strength := clampf(offset.length() / radius, 0.0, 1.0) if active else 0.0
		if strength <= 0.12:
			vector = Vector2.ZERO
		else:
			vector = offset.normalized() * ((strength - 0.12) / 0.88)
		knob_position = center + (vector * radius if active else Vector2.ZERO)
		vector_changed.emit(vector)
		queue_redraw()

var movement_joystick: VirtualJoystick
var action_buttons: Dictionary = {}

func _ready() -> void:
	add_to_group("mobile_controls")
	var joystick := VirtualJoystick.new()
	movement_joystick = joystick
	joystick.name = "MovementJoystick"
	joystick.anchor_left = 0.0
	joystick.anchor_top = 1.0
	joystick.anchor_right = 0.0
	joystick.anchor_bottom = 1.0
	joystick.vector_changed.connect(_set_move_vector)
	add_child(joystick)
	_build_action_button("interact", "E", Vector2.ZERO)
	_build_action_button("attack", "⚔", Vector2.ZERO)
	_build_action_button("run", "RUN", Vector2.ZERO)
	get_viewport().size_changed.connect(_layout_controls)
	_layout_controls()

func _layout_controls() -> void:
	if not is_instance_valid(movement_joystick):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var joystick_size := clampf(viewport_size.x * 0.40, 112.0, 154.0)
	var button_size := clampf(viewport_size.x * 0.20, 56.0, 76.0)
	movement_joystick.custom_minimum_size = Vector2.ONE * joystick_size
	movement_joystick.size = movement_joystick.custom_minimum_size
	movement_joystick.radius = joystick_size * 0.5 - 10.0
	movement_joystick.position = Vector2(20.0, -joystick_size - 20.0)
	var button_offsets := {
		"interact": Vector2(-button_size - 20.0, -button_size - 24.0),
		"attack": Vector2(-button_size - 20.0, -button_size * 2.0 - 34.0),
		"run": Vector2(-button_size * 2.0 - 32.0, -button_size - 24.0)
	}
	for action in button_offsets:
		var button: Button = action_buttons.get(action)
		if is_instance_valid(button):
			button.custom_minimum_size = Vector2.ONE * button_size
			button.size = button.custom_minimum_size
			button.add_theme_font_size_override("font_size", int(clampf(button_size * 0.34, 18.0, 26.0)))
			button.position = button_offsets[action]

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_instance_valid(movement_joystick):
			movement_joystick.cancel_input()
		for action in ["move_left", "move_right", "move_up", "move_down", "interact", "attack", "run"]:
			Input.action_release(action)

func _set_move_vector(value: Vector2) -> void:
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)
	if value.x < 0.0:
		Input.action_press("move_left", absf(value.x))
	elif value.x > 0.0:
		Input.action_press("move_right", absf(value.x))
	if value.y < 0.0:
		Input.action_press("move_up", absf(value.y))
	elif value.y > 0.0:
		Input.action_press("move_down", absf(value.y))

func _build_action_button(action: String, caption: String, offset: Vector2) -> void:
	var button := Button.new()
	button.name = action.capitalize() + "Button"
	button.text = caption
	button.custom_minimum_size = BUTTON_SIZE
	button.size = BUTTON_SIZE
	action_buttons[action] = button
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
	for action in ["move_left", "move_right", "move_up", "move_down", "interact", "attack", "run"]:
		Input.action_release(action)
