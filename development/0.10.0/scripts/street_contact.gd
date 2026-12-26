extends Area3D
## Personagem de contato estilizado, com identidade visual por função e interação preservada.

@export var contact_id: String = ""
@export var display_name: String = "CONTATO"
@export_multiline var dialogue_line: String = ""
@export var outfit_color: Color = Color(0.25, 0.55, 0.72)

var nearby_player := false
var prompt: Label3D
var _contact_idle_time := 0.0
var _contact_arm_left: MeshInstance3D
var _contact_arm_right: MeshInstance3D
var _contact_torso: MeshInstance3D
var _contact_head: MeshInstance3D
var _contact_eye_left: MeshInstance3D
var _contact_eye_right: MeshInstance3D
var _contact_brow_left: MeshInstance3D
var _contact_brow_right: MeshInstance3D
var _contact_mouth: MeshInstance3D
var _contact_leg_left: MeshInstance3D
var _contact_leg_right: MeshInstance3D
var _blink_remaining := 0.0
var _blink_cooldown := 2.4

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
	var skin_tone := Color(0.68, 0.48, 0.35)
	if contact_id == "maya":
		skin_tone = Color(0.58, 0.36, 0.25)
	elif contact_id == "razor":
		skin_tone = Color(0.43, 0.29, 0.24)
	elif contact_id == "dr_icaro":
		skin_tone = Color(0.76, 0.57, 0.43)
	elif contact_id == "angel_owner":
		skin_tone = Color(0.62, 0.43, 0.34)
	skin.albedo_color = skin_tone
	skin.roughness = 0.86
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.28
	body_mesh.height = 1.25
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.95, 0.0)
	body.material_override = outfit
	add_child(body)
	# Silhueta humana completa para substituir a leitura de manequim cilíndrico.
	var trousers := StandardMaterial3D.new()
	trousers.albedo_color = Color(0.075, 0.095, 0.12)
	trousers.roughness = 0.9
	var footwear := StandardMaterial3D.new()
	footwear.albedo_color = Color(0.035, 0.045, 0.055)
	footwear.roughness = 0.82
	for side in [-1.0, 1.0]:
		var side_suffix := "Left" if side < 0.0 else "Right"
		_add_contact_capsule("ContactLeg" + side_suffix, 0.105, 0.72, Vector3(side * 0.14, 0.39, 0.0), Vector3.ZERO, trousers)
		_add_contact_capsule("ContactArm" + side_suffix, 0.085, 0.68, Vector3(side * 0.37, 1.03, 0.015), Vector3(0.0, 0.0, -side * 0.42), skin)
		_add_contact_box("ContactBoot" + side_suffix, Vector3(0.22, 0.13, 0.34), Vector3(side * 0.14, 0.105, 0.065), footwear.albedo_color)
	_contact_arm_left = get_node_or_null("ContactArmLeft") as MeshInstance3D
	_contact_arm_right = get_node_or_null("ContactArmRight") as MeshInstance3D
	_contact_torso = body
	_contact_leg_left = get_node_or_null("ContactLegLeft") as MeshInstance3D
	_contact_leg_right = get_node_or_null("ContactLegRight") as MeshInstance3D
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.23
	head_mesh.height = 0.46
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.72, 0.0)
	head.material_override = skin
	_contact_head = head
	add_child(head)
	# Rosto, cabelo e gola dão identidade legível aos contatos sem trocar o rig simples.
	var hair_color := Color(0.055, 0.045, 0.065)
	if contact_id == "maya":
		hair_color = Color(0.12, 0.065, 0.045)
	elif contact_id == "razor":
		hair_color = Color(0.075, 0.035, 0.09)
	elif contact_id == "dr_icaro":
		hair_color = Color(0.48, 0.52, 0.55)
	elif contact_id == "angel_owner":
		hair_color = Color(0.035, 0.045, 0.075)
	_add_contact_box("ContactHairCap", Vector3(0.39, 0.13, 0.39), Vector3(0.0, 1.91, -0.015), hair_color)
	_add_contact_box("ContactHairBack", Vector3(0.34, 0.22, 0.12), Vector3(0.0, 1.76, -0.17), hair_color)
	_add_contact_box("ContactEyeLeft", Vector3(0.045, 0.035, 0.025), Vector3(-0.078, 1.75, 0.205), Color(0.025, 0.035, 0.045))
	_add_contact_box("ContactEyeRight", Vector3(0.045, 0.035, 0.025), Vector3(0.078, 1.75, 0.205), Color(0.025, 0.035, 0.045))
	# Pequenos relevos faciais acrescentam volume e leitura lateral ao rosto isométrico.
	_add_contact_box("ContactEyeHighlightLeft", Vector3(0.012, 0.012, 0.009), Vector3(-0.086, 1.758, 0.222), Color(0.72, 0.9, 0.96))
	_add_contact_box("ContactEyeHighlightRight", Vector3(0.012, 0.012, 0.009), Vector3(0.070, 1.758, 0.222), Color(0.72, 0.9, 0.96))
	_add_contact_box("ContactNose", Vector3(0.052, 0.075, 0.065), Vector3(0.0, 1.715, 0.225), skin.albedo_color.lightened(0.035))
	_add_contact_box("ContactEarLeft", Vector3(0.055, 0.105, 0.075), Vector3(-0.218, 1.72, 0.005), skin.albedo_color.darkened(0.04))
	_add_contact_box("ContactEarRight", Vector3(0.055, 0.105, 0.075), Vector3(0.218, 1.72, 0.005), skin.albedo_color.darkened(0.04))
	_add_contact_box("ContactBrowLeft", Vector3(0.065, 0.018, 0.025), Vector3(-0.078, 1.795, 0.207), hair_color.darkened(0.12))
	_add_contact_box("ContactBrowRight", Vector3(0.065, 0.018, 0.025), Vector3(0.078, 1.795, 0.207), hair_color.darkened(0.12))
	_add_contact_box("ContactMouth", Vector3(0.095, 0.026, 0.022), Vector3(0.0, 1.665, 0.222), Color(0.16, 0.055, 0.065))
	# Resolver as referências faciais somente depois de criar as malhas.
	_contact_eye_left = get_node_or_null("ContactEyeLeft") as MeshInstance3D
	_contact_eye_right = get_node_or_null("ContactEyeRight") as MeshInstance3D
	_contact_brow_left = get_node_or_null("ContactBrowLeft") as MeshInstance3D
	_contact_brow_right = get_node_or_null("ContactBrowRight") as MeshInstance3D
	_contact_mouth = get_node_or_null("ContactMouth") as MeshInstance3D
	_add_contact_box("ContactCollar", Vector3(0.34, 0.13, 0.24), Vector3(0.0, 1.48, 0.025), outfit_color.darkened(0.28))
	_add_contact_box("ContactWaistBelt", Vector3(0.48, 0.09, 0.31), Vector3(0.0, 0.55, 0.015), Color(0.045, 0.055, 0.065))
	# Acabamento de alfaiataria: costuras de ombro, punhos e laterais da calça.
	var seam_color := outfit_color.lightened(0.22)
	_add_contact_box("ContactShoulderSeam", Vector3(0.58, 0.045, 0.30), Vector3(0.0, 1.49, 0.015), seam_color)
	_add_contact_box("ContactCuffLeft", Vector3(0.20, 0.12, 0.20), Vector3(-0.37, 0.72, 0.015), outfit_color.darkened(0.24))
	_add_contact_box("ContactCuffRight", Vector3(0.20, 0.12, 0.20), Vector3(0.37, 0.72, 0.015), outfit_color.darkened(0.24))
	_add_contact_box("ContactTrouserStripeLeft", Vector3(0.035, 0.54, 0.13), Vector3(-0.235, 0.40, 0.0), outfit_color.lightened(0.12))
	_add_contact_box("ContactTrouserStripeRight", Vector3(0.035, 0.54, 0.13), Vector3(0.235, 0.40, 0.0), outfit_color.lightened(0.12))
	# Acabamento adicional de volume: gola interna, ombreiras, costura frontal,
	# fecho técnico, joelheiras e solas reforçadas. Tudo permanece visual-only.
	_add_contact_capsule("ContactNeck", 0.095, 0.22, Vector3(0.0, 1.57, 0.0), Vector3.ZERO, skin)
	_add_contact_box("ContactShoulderPadLeft", Vector3(0.25, 0.17, 0.29), Vector3(-0.27, 1.48, 0.015), outfit_color.darkened(0.16))
	_add_contact_box("ContactShoulderPadRight", Vector3(0.25, 0.17, 0.29), Vector3(0.27, 1.48, 0.015), outfit_color.darkened(0.16))
	_add_contact_box("ContactFrontSeam", Vector3(0.025, 0.48, 0.025), Vector3(0.0, 1.12, 0.17), outfit_color.lightened(0.3))
	_add_contact_box("ContactBeltBuckle", Vector3(0.12, 0.105, 0.035), Vector3(0.0, 0.55, 0.18), Color(0.24, 0.72, 0.82))
	_add_contact_box("ContactKneeGuardLeft", Vector3(0.19, 0.16, 0.16), Vector3(-0.14, 0.34, 0.105), outfit_color.darkened(0.12))
	_add_contact_box("ContactKneeGuardRight", Vector3(0.19, 0.16, 0.16), Vector3(0.14, 0.34, 0.105), outfit_color.darkened(0.12))
	_add_contact_box("ContactBootSoleLeft", Vector3(0.23, 0.045, 0.36), Vector3(-0.14, 0.045, 0.075), Color(0.018, 0.025, 0.032))
	_add_contact_box("ContactBootSoleRight", Vector3(0.23, 0.045, 0.36), Vector3(0.14, 0.045, 0.075), Color(0.018, 0.025, 0.032))
	_add_contact_box("ContactHairFringe", Vector3(0.31, 0.12, 0.17), Vector3(0.0, 1.84, 0.145), hair_color)
	# Silhuetas capilares distintas ajudam a reconhecer os contatos à distância.
	if contact_id == "maya":
		_add_contact_capsule("MayaSideLockLeft", 0.055, 0.34, Vector3(-0.19, 1.78, -0.025), Vector3(0.0, 0.0, -0.12), _contact_hair_material(hair_color))
		_add_contact_capsule("MayaSideLockRight", 0.055, 0.34, Vector3(0.19, 1.78, -0.025), Vector3(0.0, 0.0, 0.12), _contact_hair_material(hair_color))
	elif contact_id == "razor":
		_add_contact_box("RazorMohawk", Vector3(0.13, 0.28, 0.28), Vector3(0.0, 2.02, -0.005), hair_color)
	elif contact_id == "dr_icaro":
		_add_contact_box("IcaroSidePart", Vector3(0.36, 0.075, 0.24), Vector3(0.0, 1.98, 0.015), hair_color)
	elif contact_id == "angel_owner":
		_add_contact_box("AngelSweptHair", Vector3(0.38, 0.09, 0.25), Vector3(0.0, 1.96, -0.065), hair_color)
	# Cada contato recebe acessórios de leitura imediata, sem alterar interação ou colisões.
	if contact_id == "maya":
		_add_contact_box("MarketApron", Vector3(0.54, 0.48, 0.12), Vector3(0.0, 0.78, 0.19), Color(0.28, 0.18, 0.11))
		_add_contact_box("MarketUtilityPouch", Vector3(0.24, 0.22, 0.16), Vector3(-0.29, 0.72, 0.10), Color(0.12, 0.19, 0.22))
		_add_contact_box("MarketDataSlate", Vector3(0.19, 0.28, 0.045), Vector3(0.34, 0.88, 0.22), Color(0.035, 0.12, 0.16))
	elif contact_id == "razor":
		_add_contact_box("RazorShoulderArmor", Vector3(0.38, 0.22, 0.34), Vector3(-0.29, 1.42, 0.0), Color(0.16, 0.08, 0.22))
		_add_contact_box("RazorChestHarness", Vector3(0.12, 0.62, 0.07), Vector3(0.08, 0.98, 0.19), Color(0.12, 0.08, 0.17))
		_add_contact_box("RazorFactionMark", Vector3(0.17, 0.17, 0.045), Vector3(0.22, 1.18, 0.25), Color(0.88, 0.28, 0.72))
	elif contact_id == "angel_owner":
		_add_contact_box("AngelOwnerVest", Vector3(0.52, 0.62, 0.12), Vector3(0.0, 1.02, 0.17), Color(0.055, 0.075, 0.14))
		_add_contact_box("AngelOwnerTie", Vector3(0.09, 0.42, 0.045), Vector3(0.0, 1.05, 0.255), Color(0.12, 0.78, 0.94))
		_add_contact_box("AngelOwnerLapels", Vector3(0.12, 0.42, 0.055), Vector3(-0.18, 1.1, 0.245), Color(0.24, 0.32, 0.48))
	# Dr. Ícaro recebe silhueta clínica própria, distinta dos contatos genéricos.
	if contact_id == "dr_icaro":
		_add_contact_box("ClinicUniform", Vector3(0.48, 0.68, 0.22), Vector3(0.0, 0.98, 0.20), Color(0.82, 0.91, 0.86))
		_add_contact_box("ClinicMedicalBadge", Vector3(0.15, 0.18, 0.045), Vector3(0.13, 1.18, 0.335), Color(0.08, 0.55, 0.43))
		_add_contact_box("ClinicBadgeCrossHorizontal", Vector3(0.09, 0.025, 0.012), Vector3(0.13, 1.18, 0.362), Color(0.92, 1.0, 0.94))
		_add_contact_box("ClinicBadgeCrossVertical", Vector3(0.025, 0.09, 0.012), Vector3(0.13, 1.18, 0.362), Color(0.92, 1.0, 0.94))
		_add_contact_box("ClinicPatientTablet", Vector3(0.22, 0.30, 0.045), Vector3(0.34, 0.86, 0.20), Color(0.035, 0.09, 0.12))
	# Comunicador de pulso: detalhe tecnológico discreto e legível na câmera isométrica.
	# O acessório é puramente visual e não altera a área de interação nem a colisão.
	var wrist_accent := Color(0.25, 0.82, 0.92)
	if contact_id == "maya":
		wrist_accent = Color(0.96, 0.62, 0.22)
	elif contact_id == "razor":
		wrist_accent = Color(0.88, 0.28, 0.72)
	elif contact_id == "dr_icaro":
		wrist_accent = Color(0.28, 0.82, 0.58)
	_add_contact_box("ContactWristTerminal", Vector3(0.16, 0.20, 0.10), Vector3(0.37, 0.79, 0.13), Color(0.035, 0.065, 0.085))
	_add_contact_box("ContactWristTerminalScreen", Vector3(0.115, 0.135, 0.025), Vector3(0.37, 0.80, 0.195), wrist_accent)
	_add_contact_box("ContactWristTerminalStrap", Vector3(0.19, 0.055, 0.12), Vector3(0.37, 0.70, 0.12), Color(0.045, 0.055, 0.07))
	var nameplate := Label3D.new()
	nameplate.name = "ContactNameplate"
	nameplate.text = display_name
	nameplate.outline_size = 8
	nameplate.outline_modulate = Color(0.012, 0.018, 0.03, 0.96)
	nameplate.position = Vector3(0.0, 2.15, 0.0)
	nameplate.font_size = 25
	nameplate.pixel_size = 0.007
	nameplate.modulate = outfit_color.lightened(0.45)
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(nameplate)
	prompt = Label3D.new()
	prompt.name = "ContactInteractionPrompt"
	prompt.text = "E  •  CONVERSAR"
	prompt.outline_size = 6
	prompt.outline_modulate = Color(0.012, 0.025, 0.04, 0.96)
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
	_load_production_contact_model()

func _load_production_contact_model() -> void:
	# O rig e os clips GLB substituem a silhueta procedural quando o asset
	# original do contato estiver importado; interações e colisões permanecem aqui.
	var model_path := "res://art/characters/contacts/%s.glb" % contact_id
	if not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		push_warning("Modelo 3D de contato indisponível; mantendo visual procedural: " + contact_id)
		return
	for child in get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).visible = false
	var model := packed.instantiate() as Node3D
	if model == null:
		push_warning("Modelo 3D de contato não instanciou; mantendo visual procedural: " + contact_id)
		return
	model.name = "ProductionContactModel"
	model.rotation.y = PI
	add_child(model)
	var animators := model.find_children("*", "AnimationPlayer", true, false)
	if not animators.is_empty():
		var animator := animators[0] as AnimationPlayer
		if animator.has_animation("idle"):
			animator.play("idle")

func _contact_hair_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.74
	return material


func _add_contact_box(node_name: String, box_size: Vector3, local_position: Vector3, color: Color) -> void:
	var visual := MeshInstance3D.new()
	visual.name = node_name
	var box := BoxMesh.new()
	box.size = box_size
	visual.mesh = box
	visual.position = local_position
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.68
	visual.material_override = material
	add_child(visual)


func _add_contact_capsule(node_name: String, radius: float, height: float, local_position: Vector3, local_rotation: Vector3, material: StandardMaterial3D) -> void:
	var limb := MeshInstance3D.new()
	limb.name = node_name
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = height
	limb.mesh = capsule
	limb.position = local_position
	limb.rotation = local_rotation
	limb.material_override = material
	add_child(limb)


func _process(delta: float) -> void:
	_contact_idle_time += delta
	# Ciclo de repouso procedural: respiração, transferência de peso, gestos e
	# microexpressões. Somente malhas visuais são animadas; raiz, colisões e área
	# de interação permanecem imóveis.
	var breath := sin(_contact_idle_time * 1.8)
	var sway := sin(_contact_idle_time * 0.9)
	if is_instance_valid(_contact_torso):
		_contact_torso.scale.y = 1.0 + breath * 0.009
	if is_instance_valid(_contact_head):
		_contact_head.rotation.x = sin(_contact_idle_time * 0.72 + 0.4) * 0.025
		_contact_head.rotation.y = sin(_contact_idle_time * 0.48) * 0.035
	if is_instance_valid(_contact_arm_left):
		_contact_arm_left.rotation.z = -0.42 + sin(_contact_idle_time * 1.25) * 0.025
	if is_instance_valid(_contact_arm_right):
		_contact_arm_right.rotation.z = 0.42 - sin(_contact_idle_time * 1.25 + 0.35) * 0.025
	if is_instance_valid(_contact_leg_left):
		_contact_leg_left.position.x = -0.14 - sway * 0.012
	if is_instance_valid(_contact_leg_right):
		_contact_leg_right.position.x = 0.14 - sway * 0.012
	# Assinaturas de postura: Maya consulta o terminal, Ícaro mantém gesto clínico
	# sereno e Razor sustenta uma postura mais defensiva.
	if contact_id == "maya":
		if is_instance_valid(_contact_arm_right):
			_contact_arm_right.rotation.x = -0.10 + sin(_contact_idle_time * 0.65) * 0.035
		if is_instance_valid(_contact_brow_left):
			_contact_brow_left.rotation.z = sin(_contact_idle_time * 0.8) * 0.025
	elif contact_id == "dr_icaro":
		if is_instance_valid(_contact_arm_left):
			_contact_arm_left.rotation.z = -0.34 + sin(_contact_idle_time * 0.8) * 0.018
		if is_instance_valid(_contact_mouth):
			_contact_mouth.scale.y = 1.0 + maxf(0.0, breath) * 0.08
	elif contact_id == "razor":
		if is_instance_valid(_contact_arm_left):
			_contact_arm_left.rotation.z = -0.48 + sin(_contact_idle_time * 1.55) * 0.035
		if is_instance_valid(_contact_brow_right):
			_contact_brow_right.rotation.z = -0.06 + sin(_contact_idle_time * 0.7) * 0.018
	# Piscada sincronizada e curta, sem alterar a geometria do rosto.
	_blink_cooldown -= delta
	if _blink_cooldown <= 0.0 and _blink_remaining <= 0.0:
		_blink_remaining = 0.12
		_blink_cooldown = 2.6 + fposmod(float(contact_id.hash()), 13.0) * 0.08
	if _blink_remaining > 0.0:
		_blink_remaining = maxf(0.0, _blink_remaining - delta)
	if _blink_remaining > 0.0:
		if is_instance_valid(_contact_eye_left):
			_contact_eye_left.scale.y = 0.12
		if is_instance_valid(_contact_eye_right):
			_contact_eye_right.scale.y = 0.12
	else:
		if is_instance_valid(_contact_eye_left):
			_contact_eye_left.scale.y = 1.0
		if is_instance_valid(_contact_eye_right):
			_contact_eye_right.scale.y = 1.0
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
