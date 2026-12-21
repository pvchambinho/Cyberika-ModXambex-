extends SceneTree
## Garante que saves retomem o interior residencial ou a rua inicial de forma segura.

func _initialize() -> void:
	var router_script: Script = load("res://scripts/scene_router.gd")
	var router: RefCounted = router_script.new()
	if str(router.call("get_scene_path", "lagoa_da_porta_home")) != "res://scenes/home_interior.tscn":
		_fail("save residencial não direciona para o interior da casa")
		return
	if str(router.call("get_scene_path", "lagoa_da_porta_outside")) != "res://scenes/visual_foundation.tscn":
		_fail("save externo não direciona para a rua")
		return
	if str(router.call("get_scene_path", "downtown_angel_club")) != "res://scenes/angel_club.tscn":
		_fail("save da boate de Downtown não direciona para o interior do Anjo")
		return
	if str(router.call("get_scene_path", "legacy_unknown_interior")) != "res://scenes/visual_foundation.tscn":
		_fail("interior legado desconhecido não foi tratado com fallback seguro")
		return
	print("SCENE_ROUTER_OK: home restore, outside restore and safe legacy fallback.")
	quit(0)

func _fail(message: String) -> void:
	push_error("SCENE_ROUTER_VALIDATION_FAILED: " + message)
	quit(1)
