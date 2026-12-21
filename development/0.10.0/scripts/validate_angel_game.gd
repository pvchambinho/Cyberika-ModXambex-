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
	var before_invalid_inputs: Dictionary = SaveManager.state.duplicate(true)
	if AngelGameManager.add_points(0, "zero") or AngelGameManager.add_points(-5, "negative"):
		_fail("pontuação zero ou negativa foi aceita")
		return
	if AngelGameManager.search_spot("", "bin") or AngelGameManager.search_spot("   ", "container"):
		_fail("busca sem identificador válido foi aceita")
		return
	if AngelGameManager.search_spot("invalid_kind_test", "vehicle"):
		_fail("tipo de ponto de busca desconhecido foi aceito")
		return
	if SaveManager.state != before_invalid_inputs:
		_fail("entrada inválida alterou o estado do Jogo do Anjo")
		return
	var before_failed_points: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if AngelGameManager.add_points(10, "blocked_test"):
		_fail("pontuação foi confirmada mesmo quando o salvamento falhou")
		return
	if SaveManager.state != before_failed_points:
		_fail("falha ao salvar pontuação não restaurou o estado")
		return
	SaveManager.save_write_blocked = false
	AngelGameManager.add_points(300, "test")
	if AngelGameManager.get_rank() != 4:
		_fail("ranking inicial incorreto")
		return
	var before_failed_reward: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if AngelGameManager.claim_reward("ranking"):
		_fail("recompensa de ranking foi confirmada sem persistência")
		return
	if SaveManager.state != before_failed_reward:
		_fail("falha no resgate de ranking não restaurou fichas e estado semanal")
		return
	SaveManager.save_write_blocked = false
	if not AngelGameManager.claim_reward("ranking"):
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
	var before_failed_search: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if AngelGameManager.search_spot("centro_test_bin", "bin"):
		_fail("busca foi premiada mesmo quando o salvamento falhou")
		return
	if SaveManager.state != before_failed_search:
		_fail("falha na busca não restaurou pontos, créditos, missão e inventário")
		return
	SaveManager.save_write_blocked = false
	if not AngelGameManager.search_spot("centro_test_bin", "bin"):
		_fail("busca de lixeira não foi registrada")
		return
	if AngelGameManager.search_spot("centro_test_bin", "bin"):
		_fail("mesmo ponto de busca foi premiado duas vezes")
		return
	var after_duplicate_search: Dictionary = SaveManager.state.duplicate(true)
	if AngelGameManager.search_spot("centro_test_bin", "container"):
		_fail("mesmo ponto recebeu prêmio ao ser repetido com outro tipo")
		return
	if SaveManager.state != after_duplicate_search:
		_fail("busca duplicada alterou pontos ou recompensas")
		return
	if int(PremiumPassManager.get_snapshot().get("xp", 0)) != 20:
		_fail("busca no Jogo do Anjo não concedeu XP ao Passe de Temporada")
		return
	var before_failed_purchase: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if AngelGameManager.purchase_exclusive_reward("medkit"):
		_fail("compra exclusiva foi confirmada sem persistência")
		return
	if SaveManager.state != before_failed_purchase:
		_fail("falha na compra não restaurou fichas e inventário")
		return
	SaveManager.save_write_blocked = false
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
