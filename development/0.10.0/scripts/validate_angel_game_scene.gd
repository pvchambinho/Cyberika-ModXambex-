extends Node
## Teste de integração do Jogo do Anjo com os autoloads reais do projeto.
## A execução ocorre por cena para inicializar os singletons do jogo.

func _ready() -> void:
	SaveManager.new_game()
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.bak"))
	print("ANGEL_GAME_OK: offline score, local ranking, weekly rewards, search and exclusive shop.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("ANGEL_GAME_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
