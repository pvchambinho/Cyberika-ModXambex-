extends Node
## Valida 50 níveis, XP integrado, resgates únicos, trilha Premium e persistência.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	SaveManager.new_game()
	var initial: Dictionary = PremiumPassManager.get_snapshot()
	if int(initial.get("level", -1)) != 0 or int(initial.get("xp", -1)) != 0 or bool(initial.get("premium_unlocked", true)):
		_fail("estado inicial do Passe Premium inválido")
		return
	if int(initial.get("premium_unlock_cost", -1)) != PremiumPassManager.PREMIUM_UNLOCK_COST:
		_fail("custo de desbloqueio exibido pelo Passe diverge do valor efetivo do sistema")
		return
	if not PremiumPassManager.add_progress(99, "test"):
		_fail("progresso deveria ficar abaixo do nível 1 sem atingir o limite")
		return
	if int(PremiumPassManager.get_snapshot().get("level", -1)) != 0:
		_fail("nível avançou antes de acumular 100 XP")
		return
	var before_blocked_progress: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	if PremiumPassManager.add_progress(1, "blocked_save") or SaveManager.state != before_blocked_progress:
		_fail("falha ao salvar XP não restaurou o estado anterior do Passe")
		return
	SaveManager.save_write_blocked = false
	if not PremiumPassManager.add_progress(1, "test"):
		_fail("não foi possível registrar XP do Passe")
		return
	if int(PremiumPassManager.get_snapshot().get("level", -1)) != 1:
		_fail("100 XP não avançaram para o nível 1")
		return
	var before_overflow_claim: Dictionary = SaveManager.state.duplicate(true)
	var overflow_player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	overflow_player["credits"] = 9223372036854775807
	SaveManager.state["player"] = overflow_player
	var overflow_state: Dictionary = SaveManager.state.duplicate(true)
	if PremiumPassManager.claim_reward("free", 1) or SaveManager.state != overflow_state:
		_fail("resgate do Passe permitiu overflow de Créditos ou mutação parcial")
		return
	SaveManager.state = before_overflow_claim
	if not PremiumPassManager.claim_reward("free", 1):
		_fail("recompensa gratuita do nível 1 não foi resgatada")
		return
	if PremiumPassManager.claim_reward("free", 1):
		_fail("recompensa gratuita foi resgatada mais de uma vez")
		return
	var credits_after_free := int(SaveManager.state.get("player", {}).get("credits", 0))
	if credits_after_free != 390:
		_fail("créditos da recompensa gratuita incorretos")
		return
	var before_unlock_attempt: Dictionary = SaveManager.state.duplicate(true)
	if PremiumPassManager.unlock_premium() or SaveManager.state != before_unlock_attempt:
		_fail("Passe Premium foi desbloqueado sem saldo suficiente ou alterou o estado")
		return
	var player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	player["credits"] = PremiumPassManager.PREMIUM_UNLOCK_COST
	SaveManager.state["player"] = player
	if not PremiumPassManager.unlock_premium():
		_fail("desbloqueio Premium com saldo suficiente falhou")
		return
	if PremiumPassManager.unlock_premium():
		_fail("trilha Premium foi desbloqueada duas vezes")
		return
	if not PremiumPassManager.claim_reward("premium", 1):
		_fail("recompensa Premium do nível 1 não foi resgatada")
		return
	if PremiumPassManager.claim_reward("premium", 1):
		_fail("recompensa Premium foi resgatada mais de uma vez")
		return
	if not PremiumPassManager.add_progress(2147483647, "test_integer_overflow"):
		_fail("progresso com XP extremo deveria ser limitado sem overflow")
		return
	var capped: Dictionary = PremiumPassManager.get_snapshot()
	if int(capped.get("level", 0)) != 50 or int(capped.get("xp", 0)) != 5000:
		_fail("Passe não respeitou limite de 50 níveis e 5.000 XP")
		return
	if PremiumPassManager.claim_reward("free", 51) or PremiumPassManager.claim_reward("premium", 51):
		_fail("recompensa acima do nível 50 foi aceita")
		return
	var saved_state: Dictionary = SaveManager.state.duplicate(true)
	if not SaveManager.save_game():
		_fail("não foi possível persistir progresso e resgates")
		return
	SaveManager.state = {}
	if not SaveManager.load_game():
		_fail("não foi possível recarregar o progresso salvo")
		return
	var restored: Dictionary = PremiumPassManager.get_snapshot()
	if int(restored.get("level", 0)) != 50 or int(restored.get("xp", 0)) != 5000 or not bool(restored.get("premium_unlocked", false)) or int(restored.get("claimed_free", 0)) != 1 or int(restored.get("claimed_premium", 0)) != 1:
		_fail("XP, nível, desbloqueio ou resgates não sobreviveram ao recarregamento")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.bak"))
	print("PREMIUM_PASS_OK: 50 levels, XP progression, free/premium claims, unlock, cap and save persistence.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("PREMIUM_PASS_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
