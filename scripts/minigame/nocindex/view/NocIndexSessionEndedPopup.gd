## NocIndexSessionEndedPopup — ported from src/game/mini-game/menu/nocindex/view/market/NocIndexSessionEndedPopup.js
## (layout Ccs.NocIndexSessionEndedPopup) "Phiên đã kết thúc" (the price tick said SESSION_ENDED); OK / tap / back
## closes and the scene asks the info again.
class_name NocIndexSessionEndedPopup
extends NocIndexPopup

const SCENE_NAME := "NocIndexSessionEndedPopup"


static func create() -> NocIndexSessionEndedPopup:
	var p := NocIndexSessionEndedPopup.new()
	p.syncAllChild(Ccs.NocIndexSessionEndedPopup)
	p._initPopup(180)
	NocIndexUi.pressable(p.ui("_layoutOk"), p.hidePopup)
	return p


func setDesc(text: String) -> void:
	if text != "":
		(ui("_txtDesc") as Label).text = text


func showPopup(parent: Node = null) -> void:
	_showIn(SCENE_NAME, 102, parent)
