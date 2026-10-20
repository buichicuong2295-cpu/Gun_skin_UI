## BCUtils — ported from src/game/mini-game/menu/baucua/logic/BCUtils.js (+ BC_MODE from BCConstants.js)
## Gem / gold mode icons of Bầu Cua ("Máy Gắp Thú").
class_name BCUtils
extends RefCounted

## BC_MODE
const BC_MODE := {GOLD = 1, GEM = 2}


static func getIconNameByMode(mode: int) -> String:
	return "common_gold.png" if mode == BC_MODE.GOLD else "common_small_diamond.png"


## icon of the interact menu / gift (rings in gold mode)
static func getIconNameInteractByMode(mode: int) -> String:
	return "common_small_ring.png" if mode == BC_MODE.GOLD else "common_small_diamond.png"


static func getGiftNameByMode(mode: int) -> String:
	return Localization.text("txt_item_ring" if mode == BC_MODE.GOLD else "txt_item_gem")


static func reloadTextureByMode(image: Control, mode: int) -> void:
	if image:
		reloadTextureByIcon(image, getIconNameByMode(mode))


## keeps the displayed size: reload the frame, then scale to cover the old size
static func reloadTextureByIcon(image: Control, iconName: String) -> void:
	if not is_instance_valid(image):
		return
	var w := image.size.x * image.scale.x
	var h := image.size.y * image.scale.y
	Utility.reloadImageTexture(image, iconName)
	if image.size.x <= 0 or image.size.y <= 0:
		return
	var s := maxf(w / image.size.x, h / image.size.y)
	image.pivot_offset = image.size * 0.5 if image.pivot_offset == Vector2.ZERO else image.pivot_offset
	image.scale = Vector2(s, s)


static func getIconScaleByMode(mode: int) -> float:
	return 0.6 if mode == BC_MODE.GOLD else 0.8


static func getIconFinalScaleByMode(mode: int) -> float:
	return 0.4 if mode == BC_MODE.GOLD else 0.7
