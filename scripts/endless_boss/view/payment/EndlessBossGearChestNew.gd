## EndlessBossGearChestNew — ported from src/game/endless-boss/view/payment/EndlessBossGearChestNew.js
## A chest picture (+ its light) from the chest config.
class_name EndlessBossGearChestNew
extends BaseNode

var _itemID := 0


static func adoptFrom(placeholder: Control) -> EndlessBossGearChestNew:
	var c := EndlessBossGearChestNew.new()
	EventUiUtils.adopt(c, placeholder)
	return c


func setItemID(itemID: int) -> void:
	_itemID = itemID
	var config = EndlessBossConfig.EBChest.getConfig(itemID)
	if config == null:
		return
	if config.get("img"):
		Utility.reloadImageTexture(ui("_imgChest"), config.img)
	if config.get("img_light"):
		Utility.reloadImageTexture(ui("_imgGlow"), config.img_light)


func enableGlow(enabled: bool) -> void:
	(ui("_imgGlow") as Control).visible = enabled
