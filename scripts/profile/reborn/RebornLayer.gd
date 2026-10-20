## RebornLayer — ported from src/game/profile/reborn/view/RebornLayer.js (layout Res.REBORN_LAYER_CCS)
## Reborn confirmation: the next rank's badge and name, buffs now -> after (EXP, quest reward, endless boss attack),
## notes. OK closes it and the profile and sends DO_REBORN.
class_name RebornLayer
extends PopupBehavior

var _mainPos := Vector2.ZERO
var _nodeEffect: RebornEffectWidget = null
var _imgRank: RebornArmorial = null


func _init() -> void:
	super()
	syncAllChild(Res.REBORN_LAYER_CCS)
	_initPopup()
	var popup: Control = ui("_imgPopup")
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_mainPos = InventoryItemUI._anchorCenter(ui("_imgMain"))
	ui("_imgMain").visible = false
	_nodeEffect = RebornEffectWidget.new()
	popup.add_child(_nodeEffect)
	_nodeEffect.position = Vector2(popup.size.x * 0.5, popup.size.y * (1 - 0.3))
	_localize()


func _ready() -> void:
	super()
	_setData()


func _localize() -> void:
	InventoryItemUI._setText(ui("_labelOK"), Localization.text("txt_ok"))
	InventoryItemUI._setText(ui("_labelNote"), Localization.text("txt_reborn_note"))
	InventoryItemUI._setText(ui("_labelNote2"), Localization.text("txt_reborn_subnote_2"))
	InventoryItemUI._fitWidth(ui("_labelNote"), (ui("_imgPopup") as Control).size.x - 40)
	Utility.reloadImageTexture(ui("_imgTitle"), "title_reborn.png")


func _setData() -> void:
	var data := RebornData.getInstance()
	var me := LobbyModule.getInstance().getMyUserInfo()
	var rewardBuff := int(me.get("rebornRewardBuff", 0))
	var bossBuff := int(me.get("rebornEndlessBossAttackBuff", 0))
	InventoryItemUI._setText(ui("_labelName"), RebornUtils.getRebornName(data.nextLevel, true))
	_nodeEffect.setDataExp({"name": "EXP", "value": data.expBuff + data.nextExpBuff, "prevValue": data.expBuff,
		"scaleName": 0.8})
	_nodeEffect.setDataQuest({"name": Localization.text("txt_reborn_buff_quest"), "value": rewardBuff + data.getNextRewardBuff(),
		"prevValue": rewardBuff, "scaleName": 0.8})
	_nodeEffect.setDataEndlessBossAttack({"name": Localization.text("txt_reborn_buff_endless_boss_attack"),
		"value": bossBuff + data.getNextEndlessBossAttackBuff(), "prevValue": bossBuff, "scaleName": 0.8})
	if is_instance_valid(_imgRank):
		_imgRank.queue_free()
	_imgRank = RebornArmorial.new(data.nextLevel, RebornArmorial.TYPE_NORMAL, 0.75)
	_imgRank.position = _mainPos
	ui("_imgPopup").add_child(_imgRank)
	var w := _imgRank.getSize().x
	if w > 0:
		_imgRank.scale = Vector2.ONE * minf(_imgRank.scale.x, 368 * 0.75 / w)
	(ui("_labelName") as CanvasItem).z_index = 1


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnOK"):
		_onBtnOKClicked()


func _onBtnOKClicked() -> void:
	_onHideAll()
	RebornNetworkHandler.getInstance().sendDoRebornRequest()


## hide this and the profile popup it lives in
func _onHideAll() -> void:
	hide_popup()
	var parent := get_parent()
	if parent is PopupBehavior:
		(parent as PopupBehavior).hide_popup()
