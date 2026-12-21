extends Area3D
## Contato de rua graybox. Serviços e contratos abrem na HUD; visual será substituído por personagens finais.

@export var contact_id: String = ""
@export var display_name: String = "CONTATO"
@export_multiline var dialogue_line: String = ""
@export var outfit_color: Color = Color(0.25, 0.55, 0.72)

var nearby_player := false
var prompt: Label3D

func _ready() -> void:
	add_to_group("street_contacts")
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_visual()
	var area_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.8
	area_shape.shape = sphere
	area_shape.position = Vector3(0.0, 1.0, 0.0)
	add_child(area_shape)

func _build_visual() -> void:
	var outfit := StandardMaterial3D.new()
	outfit.albedo_color = outfit_color
	outfit.roughness = 0.82
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.68, 0.48, 0.35)
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.28
	body_mesh.height = 1.25
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.95, 0.0)
	body.material_override = outfit
	add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.23
	head_mesh.height = 0.46
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.72, 0.0)
	head.material_override = skin
	add_child(head)
	var nameplate := Label3D.new()
	nameplate.text = display_name
	nameplate.position = Vector3(0.0, 2.15, 0.0)
	nameplate.font_size = 25
	nameplate.pixel_size = 0.007
	nameplate.modulate = outfit_color.lightened(0.45)
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(nameplate)
	prompt = Label3D.new()
	prompt.text = "E  •  CONVERSAR"
	prompt.position = Vector3(0.0, 2.55, 0.0)
	prompt.font_size = 22
	prompt.pixel_size = 0.008
	prompt.modulate = Color(0.55, 0.92, 1.0)
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.visible = false
	add_child(prompt)
	var blocker := StaticBody3D.new()
	blocker.name = "ContactCollision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position = Vector3(0.0, 0.9, 0.0)
	blocker.add_child(collision)
	add_child(blocker)

func _process(_delta: float) -> void:
	if nearby_player and Input.is_action_just_pressed("interact"):
		interact_with_contact()

## Entrada única para interação física e testes de progressão dos contatos.
func interact_with_contact() -> int:
	var changed := 0
	if contact_id == "angel_owner":
		changed = MissionManager.report_event("angel_owner_contacted", 1)
	elif not contact_id.is_empty():
		# Contatos de serviços também avançam a campanha quando a missão está ativa.
		changed = MissionManager.report_event("contact_" + contact_id, 1)
	var hud: Node = null
	if is_inside_tree():
		hud = get_tree().get_first_node_in_group("game_hud")
	if is_instance_valid(hud) and hud.has_method("open_contact"):
		hud.call("open_contact", contact_id, dialogue_line)
	return changed

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		nearby_player = true
		prompt.visible = true

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		nearby_player = false
		prompt.visible = false
