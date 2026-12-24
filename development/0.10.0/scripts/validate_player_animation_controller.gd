extends SceneTree
## Exercita as transições reais do AnimationController no protagonista instanciado.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed: PackedScene = load("res://scenes/player.tscn")
	if packed == null:
		_fail("cena do protagonista não pôde ser carregada")
		return
	var player := packed.instantiate() as CharacterBody3D
	if player == null:
		_fail("cena do protagonista não instanciou CharacterBody3D")
		return
	root.add_child(player)
	await process_frame
	var controller := player.get_node_or_null("AnimationController")
	if controller == null:
		_fail("AnimationController ausente na cena do protagonista")
		return
	var animators := player.find_children("*", "AnimationPlayer", true, false)
	if animators.is_empty():
		_fail("modelo do protagonista não contém AnimationPlayer")
		return
	var animator := animators[0] as AnimationPlayer
	for clip in ["idle", "walk", "run", "attack", "hit", "death"]:
		if not animator.has_animation(clip):
			_fail("clip obrigatório ausente no modelo: " + clip)
			return

	player.velocity = Vector3.ZERO
	controller.call("_physics_process", 0.016)
	if animator.current_animation != "idle":
		_fail("protagonista parado não selecionou idle")
		return
	player.velocity = Vector3(0.0, 0.0, -float(player.get("walk_speed")))
	controller.call("_physics_process", 0.016)
	if animator.current_animation != "walk":
		_fail("movimento normal não selecionou walk")
		return
	player.velocity = Vector3(0.0, 0.0, -float(player.get("run_speed")))
	controller.call("_physics_process", 0.016)
	if animator.current_animation != "run":
		_fail("movimento acelerado não selecionou run")
		return

	controller.call("play_attack")
	if animator.current_animation != "attack" or not bool(controller.get("attack_locked")):
		_fail("ataque não acionou attack ou não bloqueou a transição")
		return
	controller.call("play_attack")
	if animator.current_animation != "attack" or not bool(controller.get("attack_locked")):
		_fail("ataque repetido interrompeu o estado de animação já ativo")
		return
	controller.call("_on_animation_finished", &"attack")
	if bool(controller.get("attack_locked")):
		_fail("fim da animação de ataque não liberou o controle")
		return

	controller.call("play_hit")
	if animator.current_animation != "hit" or not bool(controller.get("reaction_locked")):
		_fail("dano recebido não acionou hit ou não bloqueou a transição")
		return
	controller.call("play_death")
	if animator.current_animation != "death" or not bool(controller.get("death_locked")):
		_fail("derrota não acionou death ou não bloqueou a transição")
		return
	controller.call("play_idle")
	if animator.current_animation != "idle" or bool(controller.get("death_locked")) or bool(controller.get("reaction_locked")):
		_fail("retorno ao estado ativo não restaurou idle e liberou os bloqueios")
		return

	var combat := player.get_node_or_null("PlayerCombat")
	if combat == null:
		_fail("PlayerCombat ausente na cena do protagonista")
		return
	# Integração de ponta a ponta: o ataque deve atingir um raider real e
	# reproduzir a animação correspondente, não apenas trocar o estado visual.
	var enemy_scene: PackedScene = load("res://scenes/raider.tscn")
	if enemy_scene == null:
		_fail("cena do raider não pôde ser carregada para o teste de combate")
		return
	var enemy := enemy_scene.instantiate() as CharacterBody3D
	if enemy == null:
		_fail("cena do raider não instanciou CharacterBody3D")
		return
	enemy.set_physics_process(false)
	root.add_child(enemy)
	# A posição é relativa ao protagonista, que pode ter restaurado uma
	# transformação de save durante _ready(); alinhar também a direção da mira.
	player.global_position = Vector3.ZERO
	(player.get_node("VisualRoot") as Node3D).rotation.y = 0.0
	enemy.global_position = player.global_position + Vector3(0.0, 0.0, -1.0)
	await physics_frame
	await physics_frame
	var health_before := int(enemy.get("health"))
	combat.call("_attack")
	if int(enemy.get("health")) >= health_before:
		_fail("ataque do protagonista não reduziu a vida do raider")
		return
	if animator.current_animation != "attack" or not bool(controller.get("attack_locked")):
		_fail("ataque que causou dano não acionou a animação attack")
		return

	# Dano recebido também deve atravessar o controlador de vida real, persistir
	# e acionar hit/death, em vez de validar apenas chamadas visuais isoladas.
	var save_manager := root.get_node_or_null("SaveManager")
	if not is_instance_valid(save_manager):
		_fail("SaveManager ausente no teste de dano recebido")
		return
	var save_state: Dictionary = save_manager.get("state")
	var player_data: Dictionary = save_state.get("player", {})
	var armor := int(player_data.get("armor_level", 0))
	var max_hp := maxi(1, int(player_data.get("max_hp", 100)))
	var hp_before_hit := int(player_data.get("hp", max_hp))
	player.call("apply_damage", 1)
	if animator.current_animation != "hit" or not bool(controller.get("reaction_locked")):
		_fail("dano real recebido não acionou a animação hit")
		return
	player_data = (save_manager.get("state") as Dictionary).get("player", {})
	if int(player_data.get("hp", hp_before_hit)) >= hp_before_hit:
		_fail("dano recebido não reduziu nem persistiu a vida do protagonista")
		return
	if bool(player_data.get("death_pending", false)):
		_fail("dano não letal marcou indevidamente a derrota como pendente")
		return
	player.call("apply_damage", max_hp + armor + 1)
	if animator.current_animation != "death" or not bool(controller.get("death_locked")) or not bool(player.get("is_dead")):
		_fail("dano letal real não acionou a animação death ou não registrou derrota")
		return
	player_data = (save_manager.get("state") as Dictionary).get("player", {})
	if int(player_data.get("hp", 1)) != 0 or not bool(player_data.get("death_pending", false)):
		_fail("derrota não persistiu HP zero e death_pending no save")
		return

	player.queue_free()
	enemy.queue_free()
	await process_frame
	print("PLAYER_ANIMATION_CONTROLLER_OK: idle, walk, run, hit, death and recovery transitions.")
	quit(0)

func _fail(message: String) -> void:
	push_error("PLAYER_ANIMATION_CONTROLLER_FAILED: " + message)
	quit(1)
