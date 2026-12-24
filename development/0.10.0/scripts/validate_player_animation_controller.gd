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
	combat.call("_attack")
	if animator.current_animation != "attack" or not bool(controller.get("attack_locked")):
		_fail("ação real de combate não acionou a animação de ataque")
		return

	player.queue_free()
	await process_frame
	print("PLAYER_ANIMATION_CONTROLLER_OK: idle, walk, run, hit, death and recovery transitions.")
	quit(0)

func _fail(message: String) -> void:
	push_error("PLAYER_ANIMATION_CONTROLLER_FAILED: " + message)
	quit(1)
