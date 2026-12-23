extends Node
## Valida a boate de Downtown, o proprietário e a integração com o Jogo do Anjo.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	SaveManager.new_game()
	var packed: PackedScene = load("res://scenes/angel_club.tscn")
	if packed == null:
		_fail("cena da Boate do Anjo não carregou")
		return
	var club: Node3D = packed.instantiate()
	add_child(club)
	await get_tree().process_frame
	await get_tree().physics_frame
	var dressing := club.get_node_or_null("AngelClubVisualDressing")
	if dressing == null or not dressing.is_in_group("angel_club_visual_dressing"):
		_fail("camada de ambientação visual da boate não foi criada")
		return
	for required_visual in ["AngelOwnerNeonSign", "DanceFloorLabel"]:
		if club.find_child(required_visual, true, false) == null:
			_fail("acabamento visual ausente: " + required_visual)
			return
	if dressing.get_child_count() < 35:
		_fail("ambientação da boate está incompleta")
		return
	var player := club.get_node_or_null("Player")
	var exit_portal := club.get_node_or_null("ClubExitPortal")
	var angel_contact := club.get_node_or_null("AngelClubOwner")
	if player == null or not player.is_in_group("player"):
		_fail("protagonista não foi instanciado na boate")
		return
	if exit_portal == null or not exit_portal is Area3D:
		_fail("portal de saída da boate não foi criado")
		return
	if str(exit_portal.get("destination_scene")) != "res://scenes/visual_foundation.tscn":
		_fail("portal da boate não retorna à rua de Tobias City")
		return
	if str(exit_portal.get("destination_scene_id")) != "lagoa_da_porta_outside":
		_fail("portal da boate não grava o identificador correto da rua")
		return
	var exit_collisions := exit_portal.find_children("*", "CollisionShape3D", true, false)
	if exit_collisions.is_empty():
		_fail("portal de saída não possui CollisionShape3D")
		return
	var exit_collision := exit_collisions[0] as CollisionShape3D
	if exit_collision.shape == null or exit_collision.disabled:
		_fail("colisão física do portal de saída está sem forma ou desativada")
		return
	if angel_contact == null or not angel_contact.is_in_group("street_contacts"):
		_fail("proprietário do Anjo não foi instanciado como contato interativo")
		return
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud == null or not hud.has_method("open_contact"):
		_fail("HUD de campanha não foi conectado à boate")
		return
	angel_contact.call("interact_with_contact")
	var panel := hud.get_node_or_null("EconomyServicesPanel")
	if panel == null or not panel.visible:
		_fail("interação com o Anjo não abriu o painel do Jogo do Anjo")
		return
	var dialogue_visible := false
	var economy_list: VBoxContainer = hud.get("economy_list")
	for dialogue_node in economy_list.get_children():
		if dialogue_node is Label and str((dialogue_node as Label).text).contains(str(angel_contact.get("dialogue_line"))):
			dialogue_visible = true
			break
	if not dialogue_visible:
		_fail("interação com o Anjo não exibiu o diálogo configurado para o proprietário")
		return
	var router_script: Script = load("res://scripts/scene_router.gd")
	var router: RefCounted = router_script.new()
	if str(router.call("get_scene_path", "downtown_angel_club")) != "res://scenes/angel_club.tscn":
		_fail("restauração de save não retorna à boate")
		return
	print("ANGEL_CLUB_OK: interior, player, exit portal, owner interaction, weekly game HUD and scene restore.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("ANGEL_CLUB_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
