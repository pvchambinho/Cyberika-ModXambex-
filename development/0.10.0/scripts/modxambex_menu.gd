extends CanvasLayer
## Menu flutuante ModXambex. Assistência é opcional e não bloqueia progressão.

var panel: PanelContainer
var status_label: Label
var panel_open := false
var mute_button: Button

const ASSIST_CREDITS := 1000000
const ASSIST_HYPERCOINS := 10000
const ASSIST_ANGEL_TOKENS := 10000

func _ready() -> void:
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var toggle := Button.new()
	toggle.name = "ModXambexToggle"
	toggle.text = "MX"
	toggle.custom_minimum_size = Vector2(64, 54)
	toggle.anchor_left = 1.0
	toggle.anchor_right = 1.0
	toggle.anchor_top = 0.0
	toggle.anchor_bottom = 0.0
	toggle.position = Vector2(-82, 20)
	toggle.add_theme_font_size_override("font_size", 22)
	toggle.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0))
	toggle.add_theme_stylebox_override("normal", _style(Color(0.025, 0.09, 0.14, 0.94)))
	toggle.add_theme_stylebox_override("hover", _style(Color(0.04, 0.2, 0.28, 0.98)))
	toggle.pressed.connect(_toggle_panel)
	add_child(toggle)

	panel = PanelContainer.new()
	panel.name = "ModXambexPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.position = Vector2(-326, 84)
	panel.custom_minimum_size = Vector2(306, 520)
	panel.add_theme_stylebox_override("panel", _style(Color(0.018, 0.035, 0.065, 0.96)))
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	margin.add_child(stack)

	var title := Label.new()
	title.text = "MODXAMBEX // ASSISTÊNCIA"
	title.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0))
	title.add_theme_font_size_override("font_size", 17)
	stack.add_child(title)
	status_label = Label.new()
	status_label.add_theme_color_override("font_color", Color(0.86, 0.91, 0.98))
	stack.add_child(status_label)
	_add_audio_controls(stack)
	_add_button(stack, "ATIVAR / DESATIVAR", _toggle_assistance)
	_add_button(stack, "+1.000.000 CRÉDITOS", _emergency_credits)
	_add_button(stack, "+10.000 HYPERCOINS", _emergency_hypercoins)
	_add_button(stack, "+10.000 FICHAS DO ARCANJO", _emergency_angel_tokens)
	_add_button(stack, "FECHAR PAINEL", _toggle_panel)
	panel.visible = false

func _add_audio_controls(parent: VBoxContainer) -> void:
	var heading := Label.new()
	heading.text = "ÁUDIO // CONFIGURAÇÕES"
	heading.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0))
	heading.add_theme_font_size_override("font_size", 14)
	parent.add_child(heading)
	_add_audio_slider(parent, "GERAL", "Master")
	_add_audio_slider(parent, "MÚSICA", "Music")
	_add_audio_slider(parent, "EFEITOS", "SFX")
	_add_audio_slider(parent, "INTERFACE", "UI")
	mute_button = Button.new()
	mute_button.name = "AudioMuteToggle"
	mute_button.custom_minimum_size = Vector2(0, 34)
	mute_button.add_theme_font_size_override("font_size", 12)
	mute_button.pressed.connect(_toggle_audio_mute)
	parent.add_child(mute_button)
	_refresh_audio_mute_button()


func _add_audio_slider(parent: VBoxContainer, caption: String, bus_name: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(82, 0)
	label.add_theme_font_size_override("font_size", 11)
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = "Audio" + bus_name + "Volume"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.custom_minimum_size = Vector2(0.0, 28.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = AudioManager.get_volume(bus_name)
	row.custom_minimum_size.y = 30.0
	row.add_child(slider)
	var value_label := Label.new()
	value_label.name = "Audio" + bus_name + "Value"
	value_label.custom_minimum_size = Vector2(40.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override("font_size", 11)
	value_label.text = "%d%%" % roundi(slider.value * 100.0)
	row.add_child(value_label)
	slider.value_changed.connect(_set_audio_volume.bind(bus_name, value_label))


func _set_audio_volume(value: float, bus_name: String, value_label: Label) -> void:
	AudioManager.set_volume(bus_name, value)
	if is_instance_valid(value_label):
		value_label.text = "%d%%" % roundi(value * 100.0)


func _toggle_audio_mute() -> void:
	AudioManager.set_muted(not AudioManager.is_muted())
	_refresh_audio_mute_button()


func _refresh_audio_mute_button() -> void:
	if is_instance_valid(mute_button):
		mute_button.text = "ATIVAR SOM" if AudioManager.is_muted() else "SILENCIAR ÁUDIO"


func _add_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 36)
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	button.add_theme_stylebox_override("normal", _style(Color(0.045, 0.085, 0.13, 0.98)))
	button.add_theme_stylebox_override("hover", _style(Color(0.06, 0.22, 0.29, 0.98)))
	button.pressed.connect(callback)
	parent.add_child(button)

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.12, 0.62, 0.78, 0.72)
	return style

func _toggle_panel() -> void:
	panel_open = not panel_open
	panel.visible = panel_open
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(status_label):
		return
	var enabled := bool(SaveManager.state.get("modxambex", {}).get("assist_enabled", true))
	status_label.text = "ASSISTÊNCIA: " + ("ATIVADA" if enabled else "DESATIVADA") + "\nFerramentas locais opcionais."

func _toggle_assistance() -> void:
	var settings: Dictionary = SaveManager.state.get("modxambex", {})
	settings["assist_enabled"] = not bool(settings.get("assist_enabled", true))
	SaveManager.state["modxambex"] = settings
	SaveManager.save_game()
	_refresh()

func _assistance_enabled() -> bool:
	return bool(SaveManager.state.get("modxambex", {}).get("assist_enabled", true))


func _grant_assistance_currency(field: String, amount: int) -> void:
	if not _assistance_enabled():
		return
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	player[field] = int(player.get(field, 0)) + amount
	SaveManager.state["player"] = player
	SaveManager.save_game()
	_refresh()

func _emergency_credits() -> void:
	_grant_assistance_currency("credits", ASSIST_CREDITS)

func _emergency_hypercoins() -> void:
	_grant_assistance_currency("hypercoins", ASSIST_HYPERCOINS)

func _emergency_angel_tokens() -> void:
	_grant_assistance_currency("angel_tokens", ASSIST_ANGEL_TOKENS)
