## TutorialLayerVersion2 — ported from src/game/tutorial_new/view/TutorialLayerVersion2.js
## The version 2 room tutorial over the game frame: each step (TutorialData.ACTION) shows the quest widget + the
## mermaid's hint (shoot, quests, double bullet / tracker items with a hand on the item, change gun with a hand on my
## avatar); the quest fish get the crosshair and "catch me". A done quest -> TUTORIAL_STEP_FINISH; the gifts fly to
## where they live (claimQuest). Skip ("Bỏ qua") after timeToShowQuickFinish. The end: the rewards popup, then the
## change gun tip (finished, no buff) and the layer goes.
## Arrows / tip live on RoomScene.imageBgr (getImgBg) like the JS.
## fish.chat ("catch me" bubble) and RoomModule.sendNewbieBuffRequest come from the room; _addBlackLayer returns at once
## in the JS (kept off).
class_name TutorialLayerVersion2
extends NewTutorialLayer

const ACT := TutorialData.ACTION
const IID := ItemConstants.ITEM_ID
const FT := RoomConstants.FishType

var _data: TutorialData = null
var _questWidget: TutorialQuestWidget = null
var _arrow: Node2D = null
var _blackLayer: ColorRect = null
var _panelSkip: Control = null
var tip: NotificationItem = null
var _callbackTipsChangeGun := Callable()
var _numFish := 0
var _fireCountForBuff := 0
var _newbieBuffSent := false
var _popupRewards: TutorialPopupRewards = null


func _init() -> void:
	super()
	_data = TutorialManager.getInstance().getData()
	_fishType = -1


func _ready() -> void:
	super()
	_addListeners()
	var remainTime := 0.0
	if _data.getTimeToShowQuickFinish() != 0:
		remainTime = _data.getTimeToShowQuickFinish() - TimeUtil.now()
	if remainTime > 0:
		_scheduleOnce(showSkipButton, remainTime)
	elif remainTime < 0:
		showSkipButton()


func _addListeners() -> void:
	EventBus.addListenerToNode(self, "FINISHED_CLAIM_ITEMS", func(_d): _onFinishClaimItems())
	EventBus.addListenerToNode(self, "FINISHED_HAND_TIPS", func(d): _onFinishHandTips(d, true))
	EventBus.addListenerToNode(self, "UPDATE_HAND_TIPS", func(d): _onUpdatePositionHandTips(d))


func _imgBg() -> Control:
	var room := RoomScene.instance
	return room.imageBgr if is_instance_valid(room) else self


## addTip: the "bigger gun, more gold" toast at a quarter of the room, 20 s; then the change gun callback
func addTip() -> void:
	var parent := _imgBg()
	tip = NotificationItem.new("system_toast_bg.png")
	tip.setContentSize(Vector2(360, 140))
	tip.setMessageFontName(Utility.getDefaultFont())
	tip.setMessageFontSize(25)
	tip.setMargin(15)
	tip.setLifeTime(20)
	tip.setType(NotificationItem.TYPE_MESSAGE_ONLY)
	tip.setMessage(Localization.text("TUTORIAL_TIPS_CHANGE_GUN"))
	tip.adjustSize()
	tip.name = "tip"
	tip.z_index = 10
	parent.add_child(tip)
	tip.position = Vector2(parent.size.x * 0.5, parent.size.y * 0.75) - tip.size * 0.5  # origin top-left
	var time := tip.getLifeTime()
	tip.modulate.a = 0
	var t := tip.create_tween()
	t.tween_property(tip, "modulate:a", 1.0, 0.1)
	t.parallel().tween_property(tip, "scale", Vector2.ONE * 1.1, 0.2)
	t.chain().tween_property(tip, "scale", Vector2.ONE, 0.2)
	t.tween_interval(time)
	t.tween_property(tip, "modulate:a", 0.0, 0.2)
	t.parallel().tween_property(tip, "scale", Vector2.ONE * 1.1, 0.2)
	t.tween_callback(func():
		if _callbackTipsChangeGun.is_valid():
			var cb := _callbackTipsChangeGun
			_callbackTipsChangeGun = Callable()
			cb.call()
		_onFinishHandTips())


func showTipsChangeGun(callback: Callable) -> void:
	if _panelSkip:
		_panelSkip.visible = false
	var room := RoomScene.instance
	var desNode: CanvasItem = room.myGun.avatar if is_instance_valid(room) and room.myGun else null
	if desNode:
		showArrow(desNode, Vector2(70, 70), -50)
	addTip()
	_callbackTipsChangeGun = callback


## the mermaid spine (0.5) at (-0.15 w, -0.20 h) of the mascot node
func _createMascot() -> void:
	var spine := SpineUtils.createFromAtlas(Res.spine_tien_ca_atlas)
	if spine == null:
		return
	spine.name = "spine"
	spine.scale = Vector2.ONE * 0.5
	spine.get_animation_state().set_animation("animation", true, 0)
	spine.position = Vector2(-size.x * 0.15, size.y * 0.20)
	nodeMascot.add_child(spine)
	mascotCaNoc = spine


func hideSkipButton() -> void:
	if _panelSkip:
		_panelSkip.visible = false


## the yellow "Skip" with a blue line under it at (0.5, 0.625): quick finish
func showSkipButton() -> void:
	if not TutorialData.getInstance().inTutorialV2() or _panelSkip:
		return
	_panelSkip = Control.new()
	_panelSkip.name = "_panelSkip"
	_panelSkip.size = Vector2(150, 50)
	_panelSkip.pivot_offset = _panelSkip.size * 0.5
	_panelSkip.z_index = 4
	_panelSkip.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panelSkip)
	_panelSkip.position = _cc(size.x * 0.5, size.y * 0.625) - _panelSkip.pivot_offset
	var line := _image("line_light_blue.png", "Image_2")  # 120 x 3 at (0.5, 0.21)
	if line.texture:
		line.scale = Vector2(120, 3) / line.size
	line.position = Vector2(_panelSkip.size.x * 0.5 - 60, _panelSkip.size.y * (1 - 0.21) - 1.5)
	_panelSkip.add_child(line)
	var text := Utility.createText(Localization.text("txt_skip"), 30)
	LabelStyle.setTextColor(text, Color("#FFFF00"))
	LabelStyle.enableOutline(text, Color("#453121"), 2)
	_panelSkip.add_child(text)
	Utility.setCenter(text, _panelSkip.size * 0.5, _panelSkip.size.y)
	GameUtils.initPressableWidget(_panelSkip, _onSkipClicked)


func _onSkipClicked() -> void:
	if is_instance_valid(_questWidget):
		_questWidget.visible = false
	_panelSkip.visible = false
	TutorialManager.getInstance().sendQuickFinish()


func getPanelSkip() -> Control:
	return _panelSkip


func getQuestWidget() -> TutorialQuestWidget:
	return _questWidget


func getArrow() -> Node2D:
	return _arrow if is_instance_valid(_arrow) else null


func _onFinishClaimItems() -> void:
	if is_instance_valid(_questWidget):
		_questWidget.finishClaimGifts()


func _onUpdatePositionHandTips(node) -> void:
	if is_instance_valid(_arrow) and node != null and node == (_arrow.get_meta(&"desNode") if _arrow.has_meta(&"desNode") else null):
		_arrow.position = _arrowPosOf(node)


## the arrow goes when its node was used (or always without a node); the tip goes with it
func _onFinishHandTips(node = null, fromEvent := false) -> void:
	if not is_instance_valid(_arrow):
		return
	var remove := true
	if fromEvent:
		remove = node != null and node == (_arrow.get_meta(&"desNode") if _arrow.has_meta(&"desNode") else null)
	if remove:
		_arrow.queue_free()
		_arrow = null
		if is_instance_valid(_questWidget):
			_questWidget.hideTalk()
	if is_instance_valid(tip):
		tip.queue_free()
		tip = null


func run(_step: int = 0) -> void:
	var curStep := _data.getCurrentStep()
	if curStep == null:
		return
	var action := curStep.getAction()
	var room := RoomScene.instance
	if _data.canUseItemFreeMode() and is_instance_valid(room):
		TutorialRoom.onTutorialStepFinished(room)
	match action:
		ACT.HINT_SHOOT:
			_runActionHintShoot(TutorialData.HINT_TIME_SHOOT)
		ACT.HINT_QUEST, ACT.HINT_AUTO_AIM, ACT.HINT_DOUBLE_BULLET, ACT.HINT_FOX, ACT.HINT_GOLDEN_MERMAID:
			_runActionHintQuest(TutorialData.HINT_TIME_QUEST)
		ACT.HINT_CHANGE_GUN:
			if is_instance_valid(room) and room.myGun and not room.myGun.haveBuff():
				EventBus.dispatchCustomEvent(CustomEvent.TUT_VERSION_2_CAN_CHANGE_GUN)
				_runActionHintQuest(TutorialData.HINT_TIME_QUEST)
		ACT.POPUP_FINISH:
			reportAndNext()


## the version 1 shoot hint, then the step is reported when its quest is done
func _runActionHintShoot(stepTime: float) -> void:
	_showTutorialShoot(TutorialData.HINT_TIME_SHOOT)
	_scheduleOnce(func(): reportAndNext(stepTime), stepTime)


func _runActionHintQuest(stepTime: float) -> void:
	_showTutorialQuest(TutorialData.HINT_TIME_QUEST)
	_scheduleOnce(func(): reportAndNext(stepTime), stepTime)


static func _yellow(t: String) -> String:
	return "<font color=#FFFF00>%s</font>" % t  # HtmlTextBuilder.color(cc.color.YELLOW).text(t)


func _showTutorialQuest(_time: float) -> void:
	currHint = Localization.text("TUTORIAL_QUEST")
	_createQuestWidget()
	var timeMascot: float = CFG.DELAY_FISH_TALK
	var curStep := _data.getCurrentStep()
	var action := curStep.getAction()
	var room := RoomScene.instance
	var hasRoom := is_instance_valid(room)
	var desNode: CanvasItem = null
	var vec2 = null
	var rot := 50.0
	match action:
		ACT.HINT_DOUBLE_BULLET:
			currHint = Localization.text("TUTORIAL_ITEM_DOUBLE_BULLET") % _yellow(ItemUtils.getName(IID.SPEED_UP))
			if hasRoom and TutorialRoom.canUseItemFreeMode(room, IID.SPEED_UP):
				desNode = room.getDesNode(IID.SPEED_UP)
			vec2 = Vector2(50, -20)
			rot = 10
		ACT.HINT_AUTO_AIM:
			currHint = Localization.text("TUTORIAL_ITEM_TRACKER") % _yellow(ItemUtils.getName(IID.TRACKER))
			if hasRoom and TutorialRoom.canUseItemFreeMode(room, IID.TRACKER):
				desNode = room.getDesNode(IID.TRACKER)
			vec2 = Vector2(50, -20)
			rot = 10
			_addBlackLayer()
		ACT.HINT_FOX, ACT.HINT_GOLDEN_MERMAID:
			var fish := FT.FISH_FOX if action == ACT.HINT_FOX else FT.FISH_TIENCAVANG
			currHint = Localization.text("TUTORIAL_ITEM_TRACKER_FISH") % [_yellow(ItemUtils.getName(IID.TRACKER)),
				_yellow(Localization.text(QuestUtils.getFishName(fish)))]
			if hasRoom and TutorialRoom.canUseItemFreeMode(room, IID.TRACKER):
				desNode = room.getDesNode(IID.TRACKER)
			vec2 = Vector2(50, -20)
			rot = 10
			_addBlackLayer()
		ACT.HINT_CHANGE_GUN:
			currHint = Localization.text("TUTORIAL_CHANGE_GUN")
			if hasRoom and room.myGun:
				desNode = room.myGun.avatar
			vec2 = Vector2(70, 70)
			rot = -50
	if desNode:
		showArrow(desNode, vec2, rot)
	timeFishHint = CFG.DELAY_FISH_TALK
	var quest := curStep.getQuest()
	if _questWidget == null:
		return
	if quest == null:
		_fishType = -1
		_questWidget.visible = false
		return
	_questWidget.setInfo(quest)
	_questWidget.visible = true
	_fishType = -1
	if quest.getAction() == QuestConstants.QUEST_ACTION.FISH_CATCH:
		var fishTarget := quest.getTarget()
		_fishType = fishTarget
		_numFish = 0
		# the newbie buff (a hit kills) only after 20 bullets without the quest done: the count starts over here
		_fireCountForBuff = 0
		_newbieBuffSent = false
		BotConstants.addFishToBotCanNotCatch(fishTarget)
		if is_instance_valid(_arrow):
			_arrow.visible = false
		if fishTarget == FT.FISH_TIENCAVANG or fishTarget == FT.FISH_FOX:
			var fish := TutorialRoom.getAliveFish(room, fishTarget) if hasRoom else null
			if fish:
				fish.showSpriteHongTam(true)
				fish.updatePosHongTamSprite(0)
				_fishChat(fish, 15)
				_questWidget.talk(currHint, timeMascot)
				if is_instance_valid(_arrow):
					_arrow.visible = true
	if _fishType == -1:
		_questWidget.talk(currHint, timeMascot)
		if is_instance_valid(_arrow):
			_arrow.visible = true


func _fishChat(fish: Fish, time: float) -> void:
	if fish.has_method(&"chat"):
		fish.chat(Localization.text("TXT_CATCH_ME_TUT"), time)


## RoomScene.fire: the golden mermaid quest not done after 20 bullets -> the newbie buff (once per quest)
func onPlayerFire() -> void:
	if _newbieBuffSent or _fishType != FT.FISH_TIENCAVANG:
		return
	_fireCountForBuff += 1
	if _fireCountForBuff > 20:
		_newbieBuffSent = true
		_sendNewbieBuff(_fishType)


func onFishAppear(_fishType_: int) -> void:
	pass


func isWaitingForCatchingFish(fishType: int) -> bool:
	return _fishType == fishType


## a quest fish appears: the crosshair + "catch me" (3 fish, then a 20 s pause), the mermaid repeats the hint
func fishAppear(fish: Fish) -> void:
	if fish == null or fish.type != _fishType:
		return
	if _numFish >= 3:
		_scheduleOnce(func(): _numFish = 0, 20.0)
		return
	_numFish += 1
	if _fishType == FT.FISH_CAXANH:
		fish.showSpriteHongTam(true, null, 0.45)
	else:
		fish.showSpriteHongTam(true, null)
	fish.updatePosHongTamSprite(0)
	_fishChat(fish, 15)
	if is_instance_valid(_questWidget):
		_questWidget.talk(currHint, 10)
		if is_instance_valid(_arrow):
			_arrow.visible = true


func onFishCaught(_fishType_: int) -> void:
	pass


func _finishHighlight() -> void:
	if _blackLayer:
		_blackLayer.visible = false


func _arrowPosOf(desNode: CanvasItem) -> Vector2:
	var parent := _imgBg()
	var c := Vector2.ZERO
	if desNode is Control:
		c = (desNode as Control).size * 0.5
	return parent.get_global_transform_with_canvas().affine_inverse() * (desNode.get_global_transform_with_canvas() * c)


## showArrow(desNode, vec2, rotation): AnimationUtils.createHandTips("room_guideline.png", "tut_high_light.png") on the
## node (in the room's imgBg, zOrder 200), the hand 0.8, rotated, anchor (0.25, 0.5)
func showArrow(desNode: CanvasItem, vec2 = null, rot: float = 50) -> void:
	var dpos: Vector2 = vec2 if vec2 is Vector2 else Vector2(50, -50)
	if is_instance_valid(_arrow):
		_arrow.queue_free()
	var parent := _imgBg()
	var n := Node2D.new()
	n.name = "_arrow"
	n.z_index = 20
	parent.add_child(n)
	n.position = _arrowPosOf(desNode)
	n.set_meta(&"desNode", desNode)
	var glow := Sprite2D.new()
	glow.name = "glow"
	glow.texture = ResMgr.getFrame("tut_high_light.png")
	glow.scale = Vector2.ZERO
	n.add_child(glow)
	var gt := glow.create_tween().set_loops()
	gt.tween_interval(0.5)
	gt.tween_callback(func():
		glow.scale = Vector2.ZERO
		glow.modulate.a = 1.0)
	gt.tween_property(glow, "scale", Vector2.ONE, 0.5)
	gt.parallel().tween_property(glow, "modulate:a", 0.0, 0.5)
	var hand := Sprite2D.new()
	hand.name = "hand"
	hand.texture = ResMgr.getFrame("room_guideline.png")
	hand.centered = false
	if hand.texture:
		var sz := hand.texture.get_size()
		hand.offset = Vector2(-0.25 * sz.x, -0.5 * sz.y)
	hand.scale = Vector2.ONE * 0.8
	hand.rotation_degrees = rot
	var d := Vector2(dpos.x, -dpos.y)
	hand.position = d
	n.add_child(hand)
	var ht := hand.create_tween().set_loops()
	ht.tween_property(hand, "position", Vector2.ZERO, 0.5)
	ht.tween_property(hand, "position", d, 0.5)
	n.scale = Vector2.ZERO
	n.create_tween().tween_property(n, "scale", Vector2.ONE, 0.15)
	_arrow = n


func _exit_tree() -> void:
	super()
	if is_instance_valid(_arrow):
		_arrow.queue_free()
	if is_instance_valid(tip):
		tip.queue_free()


## the quest widget at (0.5, 0.69) of the layer (zOrder 200)
func _createQuestWidget() -> void:
	if _questWidget:
		return
	_questWidget = TutorialQuestWidget.create()
	_questWidget.name = "_questWidget"
	_questWidget.z_index = 3
	add_child(_questWidget)
	_questWidget.position = _cc(size.x * 0.5, size.y * 0.69)


func updateQuest(quest: TutorialQuest) -> void:
	if quest == null or _questWidget == null:
		return
	_questWidget.updateInfo(quest)
	_questWidget.updateProgress()
	if quest.isFinished() and not quest.isClaimed():
		reportAndNext()


func next() -> void:
	if _data.isFinishAllSteps():
		_finish()


## the rewards popup 3 s later (0.5 s after a skip); OK -> playEffectUnlockFeatures
func _finish(gifts: Array = [], isSendQuickFinish := false) -> void:
	var time := 0.5 if isSendQuickFinish else 3.0
	_scheduleOnce(func():
		if is_instance_valid(_questWidget):
			_questWidget.visible = false
		var popup := TutorialManager.getInstance().popupFinishRewards(null, playEffectUnlockFeatures, gifts)
		if popup:
			popup.z_index = 100  # setLocalZOrder(1000)
			_popupRewards = popup, time)


func _addBlackLayer() -> void:
	return  # the JS returns before creating it


## OK of the rewards popup: the finish callback, the feature icons fly to the room (none in the room), the gifts go
## into the inventory and the item bar refreshes
func playEffectUnlockFeatures() -> void:
	if _onFinish.is_valid():
		_onFinish.call()
	if not is_instance_valid(_popupRewards):
		return
	var room := RoomScene.instance
	var dtime := 0.15
	for featureIcon in _popupRewards.getListIconFeature():
		var icon: Control = featureIcon
		if not is_instance_valid(icon) or not is_instance_valid(room):
			continue
		var desNode = room.getDesNode(icon.getFeatureId())
		var gpos := icon.get_global_transform_with_canvas().origin
		icon.owner = null
		icon.reparent(room, false)
		icon.position = room.get_global_transform_with_canvas().affine_inverse() * gpos
		icon.z_index = 100
		var t := icon.create_tween()
		t.tween_interval(dtime)
		if desNode is CanvasItem:
			var to: Vector2 = room.get_global_transform_with_canvas().affine_inverse() * (desNode as CanvasItem).get_global_transform_with_canvas().origin
			t.tween_property(icon, "position", to, 0.5)
		t.tween_interval(0.1)
		t.tween_callback(icon.queue_free)
		dtime += 0.25
	for g in _popupRewards.getGifts():
		ItemsManager.getInstance().addItemInventoryAmount(g.getID(), g.getAmount())
	if is_instance_valid(room):
		room.updateItemsIngame()


## a done quest: the arrow goes, the fish is free for the bots again, TUTORIAL_STEP_FINISH
func reportAndNext(_time: float = 0) -> void:
	var finished := false
	var curStep := _data.getCurrentStep()
	if curStep:
		var quest := curStep.getQuest()
		if quest == null or quest.isFinished():
			finished = true
			_onFinishHandTips()
			if quest and quest.getAction() == QuestConstants.QUEST_ACTION.FISH_CATCH:
				BotConstants.removeFishFromBotCanNotCatch(quest.getTarget())
	if finished:
		TutorialManager.getInstance().finishCurrentStep()


## claimQuest(gifts, runCurStep): the gifts into the inventory, the first one flies from the quest widget's gift
func claimQuest(gifts: Array, runCurStep: bool) -> void:
	var room := RoomScene.instance
	if gifts.size() > 0 and is_instance_valid(room):
		for g in gifts:
			ItemsManager.getInstance().addItemInventoryAmount(g.getID(), g.getAmount())
		TutorialRoom.onTutorialStepFinished(room)
		var posFrom := Vector2(size.x * 0.5, size.y * 0.75)
		if is_instance_valid(_questWidget):
			posFrom = _questWidget.getPosItem()
		room.collectItem({"id": gifts[0].getID(), "amount": gifts[0].getAmount()}, posFrom)
	if runCurStep:
		run()
