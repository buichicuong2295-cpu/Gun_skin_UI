## RebornResultLayer — ported from src/game/profile/reborn/view/RebornResultLayer.js
## (layout Res.REBORN_RESULT_LAYER_CCS): reborn done. Full-screen: title, rank name and the new badge pop in
## (scale 3 -> 0.9 -> 1), sparkle wheels, blinking lights, buffs counting up from the old values. Tap closes;
## then the profile opens on the reborn tab.
class_name RebornResultLayer
extends PopupBehavior

var _mainPos := Vector2.ZERO
var _sparkle: RebornSparkle = null
var _nodeEffect: RebornEffectWidget = null
var _imgRank: RebornArmorial = null
var _deltaExp := 0.0
var _currExp := 0.0
var _deltaQuest := 0.0
var _currQuest := 0.0
var _deltaEndlessBossAttack := 0.0
var _currEndlessBossAttack := 0.0


## LobbyScene.popupRegeneratesSuccess(data): one at a time
static func showLayer(data) -> RebornResultLayer:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("popup_reborn_success"):
		return null
	var layer := RebornResultLayer.new(data)
	layer.z_index = 100
	PopupManager.showLayer(layer, "popup_reborn_success", parent)
	return layer


func _init(data = null) -> void:
	super()
	syncAllChild(Res.REBORN_RESULT_LAYER_CCS)
	_initPopup(0)
	var popup: Control = ui("_imgPopup")
	Utility.scaleBgrToFull(popup)
	_mainPos = InventoryItemUI._anchorCenter(ui("_imgMain"))
	ui("_imgMain").visible = false
	_sparkle = RebornSparkle.new()
	_sparkle.name = "_sparkle"
	popup.add_child(_sparkle)
	_sparkle.position = _mainPos
	_sparkle.doAction()
	_nodeEffect = RebornEffectWidget.new()
	_nodeEffect.name = "_nodeEffect"
	popup.add_child(_nodeEffect)
	_nodeEffect.position = Vector2(popup.size.x * 0.5, popup.size.y * (1 - 0.2))
	# _initZOrder
	for n in ["_imgBanner", "_labelName"]:
		(ui(n) as CanvasItem).z_index = 2
	_nodeEffect.z_index = 2
	for i in 4:
		(ui("_imgBlink%d" % i) as CanvasItem).z_index = 1
	ActionUtils.fadeIdle(ui("_txtClose"))
	for i in 4:
		ActionUtils.fadeIdle(ui("_imgBlink%d" % i), (randi() % 3 + 3) / 10.0)
	Utility.reloadImageTexture(ui("_imgTitle"), "title_reborn.png")
	InventoryItemUI._setText(ui("_txtClose"), Localization.text("TXT_TAP_TO_CLOSE"))
	_setData(data)


func _setData(data) -> void:
	var level: int = data.level if data else RebornData.getInstance().level
	var rd := RebornData.getInstance()
	var me := LobbyModule.getInstance().getMyUserInfo()
	var rewardBuff := int(me.get("rebornRewardBuff", 0))
	var bossBuff := int(me.get("rebornEndlessBossAttackBuff", 0))
	InventoryItemUI._setText(ui("_labelName"), RebornUtils.getRebornName(level, true))
	_nodeEffect.setDataExp({"name": "EXP", "value": rd.getExpBuff()})
	_nodeEffect.setDataQuest({"name": Localization.text("txt_reborn_buff_quest"), "value": rewardBuff})
	_nodeEffect.setDataEndlessBossAttack({"name": Localization.text("txt_reborn_buff_endless_boss_attack"), "value": bossBuff})
	_deltaExp = rd.getNextExpBuff()
	_currExp = rd.getExpBuff()
	_deltaQuest = rd.getNextRewardBuff()
	_currQuest = rewardBuff
	_deltaEndlessBossAttack = rd.getNextEndlessBossAttackBuff()
	_currEndlessBossAttack = bossBuff
	_imgRank = RebornArmorial.new(level, RebornArmorial.TYPE_NORMAL, 1.25)
	_imgRank.name = "_imgRank"
	ui("_imgPopup").add_child(_imgRank)
	_imgRank.position = _mainPos
	_imgRank.z_index = 3
	var w := _imgRank.getSize().x
	if w > 0:
		_imgRank.scale = Vector2.ONE * minf(_imgRank.scale.x, 368 * 1.25 / w)


## show(): fade in, then title, name, badge pop in 0.1 s apart, then the buffs
func playShowAnimation(callback: Callable) -> void:
	modulate.a = 0
	for n in [ui("_imgTitle"), _imgRank, ui("_labelName"), _nodeEffect, _sparkle]:
		n.visible = false
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.2)
	t.tween_callback(_popIn.bind(ui("_imgTitle")))
	t.tween_interval(0.1)
	t.tween_callback(_popIn.bind(ui("_labelName")))
	t.tween_interval(0.1)
	t.tween_callback(_popIn.bind(_imgRank))
	t.tween_interval(0.1)
	t.tween_callback(_showEffect)
	t.tween_callback(func(): _sparkle.visible = true)
	t.tween_callback(callback)


## setScale(3) -> scaleTo(0.2, 0.9) -> scaleTo(0.1, 1), keeping the node's own scale
func _popIn(n: CanvasItem) -> void:
	n.visible = true
	var s: Vector2 = n.scale
	if n is Control:
		(n as Control).pivot_offset = (n as Control).size * 0.5 if not (n is RebornArmorial) else Vector2.ZERO
	n.scale = s * 3.0
	var t := n.create_tween()
	t.tween_property(n, "scale", s * 0.9, 0.2)
	t.tween_property(n, "scale", s, 0.1)


func _showEffect() -> void:
	_nodeEffect.visible = true
	_nodeEffect.modulate.a = 0
	var t := _nodeEffect.create_tween()
	t.tween_property(_nodeEffect, "modulate:a", 1.0, 0.3)
	t.tween_callback(func():
		_countUp(_deltaExp, _currExp, _nodeEffect.getNodeEffectExp(), "EXP",
			RebornData.getInstance().getExpBuff())
		var me := LobbyModule.getInstance().getMyUserInfo()
		_countUp(_deltaQuest, _currQuest, _nodeEffect.getNodeEffectQuest(), Localization.text("txt_reborn_buff_quest"),
			int(me.get("rebornRewardBuff", 0)))
		_countUp(_deltaEndlessBossAttack, _currEndlessBossAttack, _nodeEffect.getNodeEffectEndlessBossAttack(),
			Localization.text("txt_reborn_buff_endless_boss_attack"), int(me.get("rebornEndlessBossAttackBuff", 0))))


## _showEffectUpExp / Quest / EndlessBossAttack: count from the old value by delta (at most 30 steps of 0.03 s),
## then the final value and the value grows 1.25x and back
func _countUp(delta: float, curr: float, row: RebornEffectMilestone, rowName: String, final: int) -> void:
	if delta <= 0:
		row.setData({"name": rowName, "value": final})
		return
	var n := int(delta)
	var step := 1.0
	if delta > 30:
		step = delta / 30
		n = 30
	var node := row.getNodeBuffValue()
	node.scale = Vector2.ONE
	var v := [curr]
	var t := node.create_tween()
	for i in n:
		t.tween_callback(func():
			v[0] += step
			row.setData({"name": rowName, "value": floori(v[0])}))
		t.tween_interval(0.03)
	t.tween_callback(func(): row.setData({"name": rowName, "value": final}))
	t.tween_property(node, "scale", Vector2.ONE * 1.25, 0.4)
	t.tween_interval(0.5)
	t.tween_property(node, "scale", Vector2.ONE, 0.4)


## onExit: stop the wheels and open the profile on the reborn tab
func _onHideDone() -> void:
	_sparkle.stopAction()
	super()
	ProfileLayer.showLayer(ProfileLayer.INDEX.REBORN)
