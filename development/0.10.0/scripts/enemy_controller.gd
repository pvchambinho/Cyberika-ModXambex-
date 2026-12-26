extends CharacterBody3D
## Inimigo raider: perseguição, ataque, vida e recompensas persistentes.

@export var max_health: int = 90
@export var move_speed: float = 2.25
@export var detection_range: float = 10.0
@export var attack_range: float = 1.45
@export var attack_damage: int = 8
@export var attack_interval: float = 1.45
@export var xp_reward: int = 35
@export var credit_reward: int = 45
@export var gang_id: String = ""
@export var gang_name: String = ""
@export var faction_name: String = ""
@export var gang_color: Color = Color(1.0, 0.35, 0.28)
@export var combat_archetype: String = "raider"
@export var patrol_radius: float = 3.0
@export var patrol_pause_min: float = 0.8
@export var patrol_pause_max: float = 2.0

var health: int
var attack_timer := 0.0
var ranged_windup_left := 0.0
var ranged_windup_damage := 0
var ranged_windup_range := 0.0
var ranged_telegraph: Label3D
var ranged_telegraph_elapsed := 0.0
var melee_windup_left := 0.0
var melee_windup_damage := 0
var melee_windup_range := 0.0
var melee_telegraph: Label3D
var melee_telegraph_elapsed := 0.0
var hit_stun_left := 0.0
const HIT_STUN_DURATION := 0.24
const HIT_KNOCKBACK_SPEED := 3.4
const MAX_SAFE_BALANCE := 9223372036854775807

func _can_add_nonnegative(current: int, amount: int) -> bool:
	return current >= 0 and amount >= 0 and amount <= MAX_SAFE_BALANCE - current
var patrol_origin: Vector3
var patrol_destination: Vector3
var patrol_pause_left := 0.0
var target: CharacterBody3D
var animator: AnimationPlayer
var current_animation := ""
var health_label: Label3D
var combat_label_font: Font

@onready var visual_root: Node3D = $VisualRoot

func _ready() -> void:
	# Valores exportados podem ser alterados por cenas ou ferramentas; normalize-os
	# antes de iniciar IA, colisões e recompensas para evitar estados inválidos.
	max_health = maxi(1, max_health)
	move_speed = maxf(0.1, move_speed)
	detection_range = maxf(0.5, detection_range)
	attack_range = maxf(0.25, attack_range)
	attack_damage = maxi(1, attack_damage)
	attack_interval = maxf(0.2, attack_interval)
	xp_reward = maxi(0, xp_reward)
	credit_reward = maxi(0, credit_reward)
	patrol_radius = maxf(0.0, patrol_radius)
	patrol_pause_min = maxf(0.0, patrol_pause_min)
	patrol_pause_max = maxf(patrol_pause_min, patrol_pause_max)
	health = max_health
	combat_label_font = _create_combat_label_font()
	patrol_origin = global_position
	_choose_patrol_destination()
	add_to_group("enemies")
	health_label = Label3D.new()
	health_label.name = "HealthLabel"
	health_label.position = Vector3(0, 2.25, 0)
	health_label.font = combat_label_font
	health_label.font_size = 24
	health_label.pixel_size = 0.006
	health_label.outline_size = 8
	health_label.outline_modulate = Color(0.012, 0.018, 0.03, 0.98)
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_label.modulate = gang_color
	add_child(health_label)
	_update_health_label()
	var candidates := get_tree().get_nodes_in_group("player")
	if not candidates.is_empty():
		target = candidates[0] as CharacterBody3D
	var players := find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animator = players[0] as AnimationPlayer
		animator.animation_finished.connect(_on_animation_finished)
		for one_shot in ["attack", "hit", "death"]:
			if animator.has_animation(one_shot):
				animator.get_animation(one_shot).loop_mode = Animation.LOOP_NONE
		if animator.has_animation("idle"):
			animator.play("idle")
			current_animation = "idle"

func _physics_process(delta: float) -> void:
	attack_timer = maxf(0.0, attack_timer - delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	# Resolver a validade do alvo antes do hit-stun: perder o jogador durante
	# uma preparação deve cancelar o ataque imediatamente, mesmo sob interrupção.
	if not is_instance_valid(target):
		var candidates := get_tree().get_nodes_in_group("player")
		if not candidates.is_empty():
			target = candidates[0] as CharacterBody3D
	if not is_instance_valid(target):
		if melee_windup_left > 0.0:
			melee_windup_left = 0.0
			melee_windup_damage = 0
			melee_windup_range = 0.0
			_set_melee_telegraph(false)
		if ranged_windup_left > 0.0:
			ranged_windup_left = 0.0
			ranged_windup_damage = 0
			ranged_windup_range = 0.0
			_set_ranged_telegraph(false)
	# Um impacto deve conservar seu deslocamento mesmo quando não há alvo válido.
	# Primeiro processamos o hit-stun; só depois deixamos o inimigo sem alvo parado.
	if hit_stun_left > 0.0:
		hit_stun_left = maxf(0.0, hit_stun_left - delta)
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 8.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 8.0)
		_play("hit")
		move_and_slide()
		return
	if not is_instance_valid(target):
		velocity = Vector3.ZERO
		move_and_slide()
		return
	if melee_windup_left > 0.0:
		melee_telegraph_elapsed += delta
		if is_instance_valid(melee_telegraph):
			melee_telegraph.modulate.a = 0.65 + 0.35 * absf(sin(melee_telegraph_elapsed * 12.0))
		melee_windup_left = maxf(0.0, melee_windup_left - delta)
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 8.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 8.0)
		var melee_offset := target.global_position - global_position
		var melee_distance := Vector2(melee_offset.x, melee_offset.z).length()
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-melee_offset.x, -melee_offset.z), minf(delta * 8.0, 1.0))
		if melee_windup_left <= 0.0:
			_set_melee_telegraph(false)
			if melee_distance <= melee_windup_range and _has_line_of_sight_to_target() and target.has_method("apply_damage"):
				target.call("apply_damage", melee_windup_damage)
			melee_windup_damage = 0
			melee_windup_range = 0.0
		move_and_slide()
		return
	# Especialistas anunciam o disparo antes de causar dano. O jogador pode
	# quebrar linha de visão ou sair do alcance durante essa janela de reação.
	if ranged_windup_left > 0.0:
		ranged_telegraph_elapsed += delta
		if is_instance_valid(ranged_telegraph):
			ranged_telegraph.modulate.a = 0.65 + 0.35 * absf(sin(ranged_telegraph_elapsed * 12.0))
		ranged_windup_left = maxf(0.0, ranged_windup_left - delta)
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 8.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 8.0)
		var windup_offset := target.global_position - global_position
		var windup_distance := Vector2(windup_offset.x, windup_offset.z).length()
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-windup_offset.x, -windup_offset.z), minf(delta * 8.0, 1.0))
		if ranged_windup_left <= 0.0:
			_set_ranged_telegraph(false)
			if windup_distance <= ranged_windup_range and _has_line_of_sight_to_target() and target.has_method("apply_damage"):
				_show_ranged_attack()
				target.call("apply_damage", ranged_windup_damage)
			ranged_windup_damage = 0
			ranged_windup_range = 0.0
		move_and_slide()
		return
	var offset := target.global_position - global_position
	var distance := Vector2(offset.x, offset.z).length()
	var profile := _archetype_profile()
	var effective_detection := detection_range * float(profile.get("detection", 1.0))
	var effective_speed := move_speed * float(profile.get("speed", 1.0))
	var effective_attack_range := attack_range * float(profile.get("range", 1.0))
	if distance > effective_detection:
		_patrol(delta)
	elif distance > effective_attack_range:
		var direction := Vector3(offset.x, 0.0, offset.z).normalized()
		velocity.x = direction.x * effective_speed
		velocity.z = direction.z * effective_speed
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-direction.x, -direction.z), minf(delta * 8.0, 1.0))
		_play("walk")
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 4.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 4.0)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-offset.x, -offset.z), minf(delta * 8.0, 1.0))
		if attack_timer <= 0.0 and _has_line_of_sight_to_target():
			attack_timer = attack_interval * float(profile.get("interval", 1.0))
			_play("attack")
			if target.has_method("apply_damage"):
				var effective_damage := maxi(1, roundi(float(attack_damage) * float(profile.get("damage", 1.0))))
				if _is_ranged_archetype():
					ranged_windup_left = 0.32 if combat_archetype == "technician" else 0.42
					ranged_windup_damage = effective_damage
					ranged_windup_range = effective_attack_range
					_set_ranged_telegraph(true)
				else:
					melee_windup_left = 0.28
					melee_windup_damage = effective_damage
					melee_windup_range = effective_attack_range
					_set_melee_telegraph(true)
	move_and_slide()

func _archetype_profile() -> Dictionary:
	# Cada gangue preserva seus atributos-base do roster e recebe uma assinatura
	# tática legível, sem depender de recursos externos ou conectividade.
	match combat_archetype:
		"scout":
			return {"speed": 1.18, "detection": 1.35, "range": 0.9, "damage": 0.85, "interval": 0.9}
		"armored_guard":
			return {"speed": 0.72, "detection": 1.05, "range": 1.12, "damage": 1.2, "interval": 1.18}
		"technician":
			return {"speed": 0.9, "detection": 1.12, "range": 2.8, "damage": 0.95, "interval": 0.92}
		"bruiser":
			return {"speed": 0.72, "detection": 0.92, "range": 0.92, "damage": 1.45, "interval": 1.28}
		"disruptor":
			return {"speed": 1.0, "detection": 1.22, "range": 3.5, "damage": 0.88, "interval": 0.86}
		"infiltrator":
			return {"speed": 1.28, "detection": 1.08, "range": 0.88, "damage": 1.12, "interval": 0.82}
		"roadblocker":
			return {"speed": 0.78, "detection": 0.95, "range": 1.18, "damage": 1.18, "interval": 1.15}
		"raider":
			return {"speed": 1.0, "detection": 1.0, "range": 1.0, "damage": 1.0, "interval": 1.0}
		_:
			# Arquétipos desconhecidos permanecem no perfil-base, sem quebrar a IA.
			return {"speed": 1.0, "detection": 1.0, "range": 1.0, "damage": 1.0, "interval": 1.0}

func _is_ranged_archetype() -> bool:
	return combat_archetype in ["technician", "disruptor"]

func _set_ranged_telegraph(active: bool) -> void:
	# O marcador pulsante torna a janela de esquiva/interrupção legível no combate.
	if not active:
		if is_instance_valid(ranged_telegraph):
			ranged_telegraph.queue_free()
		ranged_telegraph = null
		ranged_telegraph_elapsed = 0.0
		return
	if is_instance_valid(ranged_telegraph):
		return
	ranged_telegraph = Label3D.new()
	ranged_telegraph.name = "RangedWindupTelegraph"
	ranged_telegraph.text = "!"
	ranged_telegraph.position = Vector3(0.0, 2.65, 0.0)
	ranged_telegraph.font = combat_label_font
	ranged_telegraph.font_size = 72
	ranged_telegraph.pixel_size = 0.008
	ranged_telegraph.outline_size = 10
	ranged_telegraph.outline_modulate = Color(0.04, 0.06, 0.12, 1.0)
	ranged_telegraph.modulate = Color(0.25, 0.85, 1.0, 1.0) if combat_archetype == "technician" else Color(0.7, 0.4, 1.0, 1.0)
	add_child(ranged_telegraph)

func _show_ranged_attack() -> void:
	# Um pulso luminoso curto comunica o disparo dos especialistas sem criar
	# projéteis persistentes ou depender de recursos externos.
	if not is_instance_valid(target):
		return
	var beam_material := StandardMaterial3D.new()
	beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_material.albedo_color = Color(0.55, 0.35, 1.0, 0.95) if combat_archetype == "disruptor" else Color(0.25, 0.85, 1.0, 0.95)
	beam_material.emission_enabled = true
	beam_material.emission = beam_material.albedo_color
	beam_material.emission_energy_multiplier = 3.0
	var beam_mesh := ImmediateMesh.new()
	beam_mesh.surface_begin(Mesh.PRIMITIVE_LINES, beam_material)
	beam_mesh.surface_add_vertex(Vector3(0.0, 1.0, 0.0))
	beam_mesh.surface_add_vertex(to_local(target.global_position + Vector3.UP))
	beam_mesh.surface_end()
	var beam := MeshInstance3D.new()
	beam.name = "RangedAttackPulse"
	beam.mesh = beam_mesh
	add_child(beam)
	get_tree().create_timer(0.14).timeout.connect(beam.queue_free)

func _set_melee_telegraph(active: bool) -> void:
	# Ataques corpo a corpo também anunciam o impacto, permitindo recuo antes do golpe.
	if not active:
		if is_instance_valid(melee_telegraph):
			melee_telegraph.queue_free()
		melee_telegraph = null
		melee_telegraph_elapsed = 0.0
		return
	if is_instance_valid(melee_telegraph):
		return
	melee_telegraph = Label3D.new()
	melee_telegraph.name = "MeleeWindupTelegraph"
	melee_telegraph.text = "!"
	melee_telegraph.position = Vector3(0.0, 2.65, 0.0)
	melee_telegraph.font = combat_label_font
	melee_telegraph.font_size = 72
	melee_telegraph.pixel_size = 0.008
	melee_telegraph.outline_size = 10
	melee_telegraph.outline_modulate = Color(0.04, 0.06, 0.12, 1.0)
	melee_telegraph.modulate = Color(1.0, 0.28, 0.18, 1.0)
	add_child(melee_telegraph)

func _patrol(delta: float) -> void:
	var offset := patrol_destination - global_position
	offset.y = 0.0
	if offset.length() <= 0.65:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 3.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 3.0)
		_play("idle")
		if patrol_pause_left <= 0.0:
			patrol_pause_left = randf_range(patrol_pause_min, patrol_pause_max)
		else:
			patrol_pause_left = maxf(0.0, patrol_pause_left - delta)
			if patrol_pause_left <= 0.0:
				_choose_patrol_destination()
		return
	patrol_pause_left = 0.0
	var direction := offset.normalized()
	var patrol_speed := move_speed * float(_archetype_profile().get("speed", 1.0))
	velocity.x = direction.x * patrol_speed
	velocity.z = direction.z * patrol_speed
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-direction.x, -direction.z), minf(delta * 6.0, 1.0))
	_play("walk")

func _choose_patrol_destination() -> void:
	var angle := randf() * TAU
	var radius := randf_range(maxf(0.5, patrol_radius * 0.35), maxf(0.6, patrol_radius))
	patrol_destination = patrol_origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)

func _play(clip: String) -> void:
	if not is_instance_valid(animator) or current_animation == clip or not animator.has_animation(clip):
		return
	current_animation = clip
	animator.play(clip, 0.12)

func _on_animation_finished(clip: StringName) -> void:
	if clip == &"death":
		queue_free()
	elif clip == &"attack":
		current_animation = ""
		if is_instance_valid(animator) and animator.has_animation("idle"):
			animator.play("idle", 0.12)
			current_animation = "idle"

func take_damage(amount: int, source_position: Vector3 = Vector3.ZERO) -> void:
	if amount <= 0 or health <= 0:
		return
	health = maxi(0, health - amount)
	_update_health_label()
	_show_damage_number(amount)
	if health > 0:
		# Sofrer um golpe cancela o disparo anunciado: o jogador ganha uma
		# interrupção real, em vez de apenas atrasar um ataque já enfileirado.
		ranged_windup_left = 0.0
		ranged_windup_damage = 0
		ranged_windup_range = 0.0
		_set_ranged_telegraph(false)
		melee_windup_left = 0.0
		melee_windup_damage = 0
		melee_windup_range = 0.0
		_set_melee_telegraph(false)
		hit_stun_left = HIT_STUN_DURATION
		# O impacto empurra o raider para longe da origem do golpe durante o hit-stun.
		var knockback_direction := global_position - source_position
		knockback_direction.y = 0.0
		if knockback_direction.length_squared() > 0.0001:
			knockback_direction = knockback_direction.normalized()
			velocity.x = knockback_direction.x * HIT_KNOCKBACK_SPEED
			velocity.z = knockback_direction.z * HIT_KNOCKBACK_SPEED
		_play("hit")
	if health <= 0:
		_defeat()

func _show_damage_number(amount: int) -> void:
	# Dano flutuante confirma cada acerto mesmo quando a barra de vida está distante.
	var popup := Label3D.new()
	popup.name = "DamageNumber"
	popup.text = "-%d" % amount
	popup.position = Vector3(randf_range(-0.18, 0.18), 2.8, randf_range(-0.12, 0.12))
	popup.font = combat_label_font
	popup.font_size = 36
	popup.pixel_size = 0.007
	popup.outline_size = 8
	popup.outline_modulate = Color(0.08, 0.04, 0.06, 1.0)
	popup.modulate = Color(1.0, 0.38, 0.28, 1.0)
	add_child(popup)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", 3.55, 0.6)
	tween.tween_property(popup, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(popup.queue_free)


func _create_combat_label_font() -> Font:
	# A fonte do sistema deve permitir fallback para famílias instaladas no host
	# (DejaVu Sans no CI/Linux e Roboto no Android), evitando Label3D sem fonte.
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Roboto", "DejaVu Sans", "Arial", "Liberation Sans"])
	system_font.allow_system_fallback = true
	return system_font

func _update_health_label() -> void:
	if is_instance_valid(health_label):
		var display_name := gang_name if not gang_name.is_empty() else "RAIDER"
		health_label.text = "%s  %d / %d" % [display_name, health, max_health]

func _defeat() -> void:
	# Uma derrota concede XP, créditos, progresso de missão e pontos do Anjo
	# como uma única transação. Se o save falhar, nenhum prêmio parcial fica em memória.
	var save_manager := get_node_or_null("/root/SaveManager")
	var mission_manager := get_node_or_null("/root/MissionManager")
	var angel_manager := get_node_or_null("/root/AngelGameManager")
	var premium_manager := get_node_or_null("/root/PremiumPassManager")
	if save_manager == null or mission_manager == null or angel_manager == null or premium_manager == null:
		push_warning("EnemyController: serviços de progressão indisponíveis; derrota cancelada.")
		health = 1
		_update_health_label()
		return
	print("DEFEAT_TRACE: entry enemy_id=", get_instance_id(), " save_manager_id=", save_manager.get_instance_id(), " blocked=", save_manager.get("save_write_blocked"), " health=", health)
	var current_state: Dictionary = save_manager.get("state")
	var previous_state: Dictionary = current_state.duplicate(true)
	var player: Dictionary = current_state.get("player", {}).duplicate(true)
	var current_credits := int(player.get("credits", 0))
	var current_kills := int(player.get("kills", 0))
	if not _can_add_nonnegative(current_credits, credit_reward) or not _can_add_nonnegative(current_kills, 1):
		health = 1
		_update_health_label()
		push_warning("EnemyController: recompensa cancelada para proteger saldos inteiros inválidos ou saturados.")
		return
	mission_manager.call("grant_experience", player, xp_reward)
	player["credits"] = current_credits + credit_reward
	player["kills"] = current_kills + 1
	current_state["player"] = player
	save_manager.set("state", current_state)
	print("DEFEAT_TRACE: before_mission save_manager_id=", save_manager.get_instance_id(), " blocked=", save_manager.get("save_write_blocked"))
	mission_manager.call("report_event", "raider_defeated", 1, false)
	print("DEFEAT_TRACE: after_mission save_manager_id=", save_manager.get_instance_id(), " blocked=", save_manager.get("save_write_blocked"))
	if not gang_id.is_empty():
		mission_manager.call("report_event", "gang_defeated_" + gang_id, 1, false)
		print("DEFEAT_TRACE: after_gang_mission save_manager_id=", save_manager.get_instance_id(), " blocked=", save_manager.get("save_write_blocked"))
	# Serviços secundários também fazem parte da transação: uma falha não pode
	# conceder XP/créditos sem os pontos do Anjo ou o progresso do Passe Premium.
	print("DEFEAT_TRACE: before_angel save_manager_id=", save_manager.get_instance_id(), " blocked=", save_manager.get("save_write_blocked"))
	var progression_ok := bool(angel_manager.call("add_points", 25, "enemy elimination", false))
	print("DEFEAT_TRACE: after_angel result=", progression_ok, " save_manager_id=", save_manager.get_instance_id(), " blocked=", save_manager.get("save_write_blocked"))
	var premium_ok := bool(premium_manager.call("add_progress", xp_reward, "combat", false))
	print("DEFEAT_TRACE: after_premium result=", premium_ok, " save_manager_id=", save_manager.get_instance_id(), " blocked=", save_manager.get("save_write_blocked"))
	progression_ok = premium_ok and progression_ok
	if randf() < 0.55:
		var inventory_ok := bool(save_manager.call("add_inventory_item", "scrap", 1))
		print("DEFEAT_TRACE: after_inventory result=", inventory_ok, " save_manager_id=", save_manager.get_instance_id(), " blocked=", save_manager.get("save_write_blocked"))
		progression_ok = inventory_ok and progression_ok
	if not progression_ok:
		save_manager.set("state", previous_state)
		health = 1
		_update_health_label()
		push_warning("EnemyController: recompensa revertida porque um serviço de progressão falhou.")
		return
	print("DEFEAT_SAVE_DIAGNOSTIC: manager=", save_manager.get_instance_id(), " blocked_before_save=", save_manager.get("save_write_blocked"), " health=", health)
	var defeat_save_ok := bool(save_manager.call("save_game"))
	print("DEFEAT_SAVE_DIAGNOSTIC: save_ok=", defeat_save_ok, " blocked_after_save=", save_manager.get("save_write_blocked"), " health=", health)
	if defeat_save_ok:
		# A derrota permanece visível até o clip terminar; a colisão e o alvo
		# de combate são removidos imediatamente para impedir dano/recompensa duplicados.
		remove_from_group("enemies")
		set_physics_process(false)
		velocity = Vector3.ZERO
		if is_instance_valid(health_label):
			health_label.visible = false
		for collider in find_children("*", "CollisionShape3D", true, false):
			(collider as CollisionShape3D).set_deferred("disabled", true)
		if is_instance_valid(animator) and animator.has_animation("death"):
			_play("death")
		else:
			queue_free()
		return
	save_manager.set("state", previous_state)
	health = 1
	_update_health_label()
	push_warning("EnemyController: recompensa revertida porque o salvamento falhou; inimigo permanece no mundo.")


func _has_line_of_sight_to_target() -> bool:
	# O ataque corpo a corpo também respeita obstáculos do cenário.
	var origin := global_position + Vector3.UP * 1.0
	var destination := target.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == target
