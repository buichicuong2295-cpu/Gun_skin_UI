## ExpMinigameDataModule — ported from src/game/mini-game/ExpMinigameDataModule.js
## Exp earned per mini-game this session (shown by the lobby when the player comes back).
class_name ExpMinigameDataModule
extends RefCounted

static var _instance: ExpMinigameDataModule = null

var _sessionExp := {}


static func getInstance() -> ExpMinigameDataModule:
	if _instance == null:
		_instance = ExpMinigameDataModule.new()
	return _instance


func resetSessionData() -> void:
	_sessionExp = {}


func setSessionExp(minigameId: int, exp: float) -> void:
	_sessionExp[minigameId] = exp


func getSessionExp(minigameId: int, shouldReset: bool = false) -> float:
	var res: float = _sessionExp.get(minigameId, 0)
	if shouldReset:
		_sessionExp[minigameId] = 0
	return res
