extends Control

var finger := -1
var value := Vector2.ZERO
var base_radius := 68.0
var knob_radius := 27.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger == -1:
			finger = event.index
			_update_value(event.position)
		elif not event.pressed and event.index == finger:
			finger = -1
			value = Vector2.ZERO
			get_parent().get_parent().set_joystick(value)
			queue_redraw()
	elif event is InputEventScreenDrag and event.index == finger:
		_update_value(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			finger = 0
			_update_value(event.position)
		else:
			finger = -1
			value = Vector2.ZERO
			get_parent().get_parent().set_joystick(value)
			queue_redraw()
	elif event is InputEventMouseMotion and finger == 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_value(event.position)

func _update_value(pos: Vector2) -> void:
	value = ((pos - size * 0.5) / base_radius).limit_length(1.0)
	get_parent().get_parent().set_joystick(value)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, base_radius, Color(0.12,0.24,0.34,0.55))
	draw_arc(center, base_radius, 0, TAU, 48, Color("62e9f4",0.8), 3.0)
	draw_circle(center + value * base_radius, knob_radius, Color(0.22,0.82,0.9,0.8))
