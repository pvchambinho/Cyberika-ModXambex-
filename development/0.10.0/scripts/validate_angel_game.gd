extends SceneTree
## Testa progressão, metas, ranking local e resgate do Jogo do Anjo.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	SaveManager.new_game()
	var sunday := {"year": 2026, "month": 12, "day": 20, "weekday": 0, "hour": 23, "minute": 59, "second": 0}
	if AngelGameManager._week_id_for_datetime(sunday) != "WEEK-2026-12-14":
		_fail("ciclo semanal não identificou a segunda-feira anterior ao domingo.")
		return
	var new_year_friday := {"year": 2027, "month": 1, "day": 1, "weekday": 5, "hour": 12, "minute": 0, "second": 0}
	if AngelGameManager._week_id_for_datetime(new_year_friday) != "WEEK-2026-12-28":
		_fail("ciclo semanal falhou ao atravessar a virada do ano.")
		return
	AngelGameManager.reset_week_if_needed()
	AngelGameManager.add_points(300, "test")
	if AngelGameManager.get_rank() != 4 or not AngelGameManager.claim_reward("ranking"):
		_fail("ranking inicial e resgate de participação falharam")
		return
	AngelGameManager.add_points(700, "test")
	if not AngelGameManager.claim_reward("personal"):
		_fail("meta pessoal de 1.000 pontos não foi resgatada")
		return
	AngelGameManager.add_points(4000, "test")
	if not AngelGameManager.claim_reward("shared"):
		_fail("meta compartilhada offline de 5.000 pontos não foi resgatada")
		return
	if int(SaveManager.state["player"].get("angel_tokens", 0)) != 35:
		_fail("saldo de Fichas do Arcanjo incorreto")
		return
	if not AngelGameManager.search_spot("centro_test_bin", "bin"):
		_fail("busca de lixeira não foi registrada")
		return
	if AngelGameManager.search_spot("centro_test_bin", "bin"):
		_fail("mesmo ponto de busca foi premiado duas vezes")
		return
	if not AngelGameManager.purchase_exclusive_reward("medkit"):
		_fail("loja exclusiva não aceitou compra válida")
		return
	if int(SaveManager.state["player"].get("angel_tokens", 0)) != 27 or SaveManager.get_inventory_quantity("medkit") != 3:
		_fail("compra exclusiva não atualizou fichas e inventário")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	print("ANGEL_GAME_OK: offline score, local ranking, weekly rewards, search and exclusive shop.")
	quit(0)

func _fail(message: String) -> void:
	push_error("ANGEL_GAME_VALIDATION_FAILED: " + message)
	quit(1)
