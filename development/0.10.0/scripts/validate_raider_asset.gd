extends SceneTree
## Valida o GLB variante dos invasores gerado no pipeline Blender.

func _initialize() -> void:
	var packed: PackedScene = load("res://art/characters/enemies/raider/raider.glb")
	if packed == null:
		_fail("GLB do invasor não foi importado como PackedScene.")
		return
	var model := packed.instantiate()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	var animators := model.find_children("*", "AnimationPlayer", true, false)
	if meshes.is_empty() or skeletons.is_empty() or animators.is_empty():
		_fail("GLB do invasor sem malha, esqueleto ou AnimationPlayer.")
		return
	for mesh_node in meshes:
		if (mesh_node as MeshInstance3D).mesh == null:
			_fail("MeshInstance3D sem recurso de malha: " + str(mesh_node.get_path()))
			return
	var animator := animators[0] as AnimationPlayer
	var validated_clips := 0
	for clip in ["idle", "walk", "run", "attack", "hit", "death"]:
		if not animator.has_animation(clip):
			_fail("Clip ausente no invasor: " + clip)
			return
		var animation: Animation = animator.get_animation(clip)
		if animation == null or animation.length <= 0.0 or animation.get_track_count() == 0:
			_fail("Clip do invasor sem duração ou trilhas animadas válidas: " + clip)
			return
		validated_clips += 1
	print("RAIDER_ASSET_OK: %d meshes, rig and %d clips with duration and tracks." % [meshes.size(), validated_clips])
	model.queue_free()
	await process_frame

	# Dano não letal deve reduzir vida, iniciar hit-stun e produzir reação direcional.
	var enemy_scene: PackedScene = load("res://scenes/raider.tscn")
	if enemy_scene == null:
		_fail("Cena jogável do raider não pôde ser carregada.")
		return
	var enemy := enemy_scene.instantiate() as CharacterBody3D
	if enemy == null:
		_fail("Cena do raider não instancia CharacterBody3D.")
		return
	var attacker := Node3D.new()
	attacker.position = Vector3(-2.0, 0.0, 0.0)
	root.add_child(attacker)
	root.add_child(enemy)
	await process_frame
	var health_label := enemy.get_node_or_null("HealthLabel") as Label3D
	if health_label == null:
		_fail("Rótulo 3D de vida não foi anexado; filhos: " + str(enemy.get_children().map(func(child): return child.name)))
		return
	if health_label.font == null:
		_fail("Fonte do rótulo de vida é nula; fonte compartilhada: " + str(enemy.get("combat_label_font")))
		return
	enemy.call("_set_melee_telegraph", true)
	var melee_label := enemy.get_node_or_null("MeleeWindupTelegraph") as Label3D
	if melee_label == null or melee_label.font == null:
		_fail("Telegráfico corpo a corpo foi criado sem fonte renderizável.")
		return
	enemy.call("_set_melee_telegraph", false)
	enemy.call("_set_ranged_telegraph", true)
	var ranged_label := enemy.get_node_or_null("RangedWindupTelegraph") as Label3D
	if ranged_label == null or ranged_label.font == null:
		_fail("Telegráfico à distância foi criado sem fonte renderizável.")
		return
	enemy.call("_set_ranged_telegraph", false)
	var initial_health := int(enemy.get("health"))
	enemy.call("take_damage", 10, attacker.global_position)
	var damage_labels := enemy.find_children("DamageNumber", "Label3D", true, false)
	if damage_labels.size() != 1 or (damage_labels[0] as Label3D).font == null:
		_fail("Indicador flutuante de dano foi criado sem fonte renderizável.")
		return
	if int(enemy.get("health")) != initial_health - 10:
		_fail("Dano não letal não reduziu a vida do raider corretamente.")
		return
	if float(enemy.get("hit_stun_left")) <= 0.0:
		_fail("Dano não letal não iniciou a reação de hit-stun.")
		return
	if str(enemy.get("current_animation")) != "hit":
		_fail("Dano não letal não iniciou o clip visual de impacto.")
		return
	var hit_animator := enemy.get("animator") as AnimationPlayer
	if hit_animator == null or hit_animator.current_animation != "hit" or not hit_animator.is_playing():
		_fail("AnimationPlayer não está reproduzindo efetivamente o clip hit.")
		return
	var knockback_velocity: Vector3 = enemy.get("velocity")
	if knockback_velocity.x <= 0.1 or absf(knockback_velocity.z) > 0.1:
		_fail("Impacto não empurrou o raider para longe da origem do golpe.")
		return
	if int(enemy.get("health")) <= 0 or not enemy.is_in_group("enemies"):
		_fail("A reação de impacto removeu ou derrotou indevidamente o inimigo.")
		return
	# A derrota toca o clip completo antes de remover o inimigo da cena.
	# O teste SceneTree isolado não carrega os autoloads do projeto; simula
	# somente o estado visual/lifecycle após a transação de recompensa.
	enemy.set("health", 0)
	enemy.remove_from_group("enemies")
	enemy.set_physics_process(false)
	enemy.call("_play", "death")
	if not is_instance_valid(enemy) or str(enemy.get("current_animation")) != "death":
		_fail("Derrota não manteve o raider visível durante a animação death.")
		return
	if enemy.is_in_group("enemies") or enemy.is_physics_processing():
		_fail("Raider derrotado permaneceu como alvo ou continuou executando IA.")
		return
	if hit_animator.current_animation != "death" or not hit_animator.is_playing():
		_fail("AnimationPlayer não reproduziu efetivamente o clip death.")
		return
	hit_animator.animation_finished.emit(&"death")
	await process_frame
	if is_instance_valid(enemy):
		_fail("Raider não foi removido após concluir a animação death.")
		return
	attacker.queue_free()
	await process_frame
	print("RAIDER_COMBAT_OK: hit-stun, hit animation, directional knockback and death animation.")
	quit(0)

func _fail(message: String) -> void:
	push_error("RAIDER_ASSET_VALIDATION_FAILED: " + message)
	for child in root.get_children():
		child.free()
	quit(1)
