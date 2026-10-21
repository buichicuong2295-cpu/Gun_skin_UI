## LuckyStarFailPopup — ported from src/game/luckyStar/view/LuckyStarFailPopup.js (LuckyStarFailPopup2, layout
## Ccs.LuckyStarFailPopup2): the quest failed (time out); the quest ends and the next one is asked.
class_name LuckyStarFailPopup
extends PopupBehavior


static func create() -> LuckyStarFailPopup:
	return LuckyStarFailPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.LuckyStarFailPopup2)
	_initPopup(180)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	var t = ui("_txtContent")
	if t is Label:
		t.text = Localization.text("TXT_LUCKY_STAR_CONTENT_FAIL")
	elif t != null and t.has_method(&"setString"):
		t.setString(Localization.text("TXT_LUCKY_STAR_CONTENT_FAIL"))
	Utility.reloadImageTexture(ui("_imgTitle"), "TiecQua_2.png")
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if info:
		info.setStatus(LuckyStarConstants.STATUS_END)


func show_popup() -> void:
	super()
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if info:
		info.setStatus(LuckyStarConstants.STATUS_END)
		LuckyStarNetworkHandler.getInstance().sendLuckyStarNextRequest()
