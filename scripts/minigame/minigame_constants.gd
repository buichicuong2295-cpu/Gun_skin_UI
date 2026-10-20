## MiniGameConstants — ported from src/game/mini-game/model/MiniGameConstants.js (MINIGAME_ID)
class_name MiniGameConstants
extends RefCounted

## MINIGAME_ID
const MINIGAME_ID := {
	DICE_GAME_GEM = 1,
	DICE_GAME_GOLD = 2,
	FLIP_FISH = 3,
	BINGO = 4,
	SLOT_THREE = 5,
	POKER = 6,
	ENDLESS_BOSS = 7,
	NOC_INDEX = 8,
}


## MINIGAME_ID.keyOf(id): 8 -> "NOC_INDEX" (node names / logs)
static func keyOf(id: int) -> String:
	for key in MINIGAME_ID:
		if MINIGAME_ID[key] == id:
			return key
	return str(id)
