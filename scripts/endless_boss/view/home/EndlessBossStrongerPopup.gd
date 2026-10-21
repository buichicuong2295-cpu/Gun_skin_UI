## EndlessBossStrongerPopup — ported from src/game/endless-boss/view/home/EndlessBossStrongerPopup.js
## After a lost play: forge gear / upgrade gear / own a skin shortcuts.
class_name EndlessBossStrongerPopup
extends PopupBehavior


static func showPopup(parent: Node) -> EndlessBossStrongerPopup:
	var p := EndlessBossStrongerPopup.new()
	p.syncAllChild(Ccs.EndlessBossStrongerPopup)
	p._initPopup(0)
	var tips := Localization.text("txt_endless_boss_stronger_tips").replace("@color@", "#FFE400")
	p.ui("_txtTips").setString(HtmlText.richTextStrToHtmlStr(tips))
	GameUtils.initPressableWidget(p.ui("_imgBtnCraftGear"), p._onBtnCraftGearPressed)
	GameUtils.initPressableWidget(p.ui("_imgBtnUpgradeGear"), p._onBtnUpgradeGearPressed)
	GameUtils.initPressableWidget(p.ui("_imgBtnOwnSkin"), p._onBtnOwnSkinPressed)
	EndlessBossUtils.sendLogViewUI("Stronger")
	PopupManager.showLayer(p, "EndlessBossStrongerPopup", parent)
	return p


func _onBtnCraftGearPressed() -> void:
	EndlessBossManager.getInstance().showPaymentLayer(Callable(), null, "EndlessBossPaymentShow_StrongerPopup")
	_onBtnCloseClicked()


func _onBtnUpgradeGearPressed() -> void:
	var layer = EndlessBossManager.getInstance().getLayer()
	if layer:
		layer.gotoEquipmentTab()
	_onBtnCloseClicked()


func _onBtnOwnSkinPressed() -> void:
	var layer = EndlessBossManager.getInstance().getLayer()
	if layer:
		layer.gotoShopSkinTab()
	_onBtnCloseClicked()
