## TutorialRoom — the tutorial part of src/game/room/ui/RoomScene.js (_checkTutorial, _startTutorial,
## _addNewTutorialLayer, _onTutorialFinished, onTutorialStepFinished, checkNewbieGift, setDistractionVisible,
## onFishAppear / onFishCaught / fire tutorial calls) kept in the tutorial module: RoomScene.gd (another session's)
## calls these one-liners. The layer is held by TutorialManager (JS RoomScene._tutorialLayer + setLayerTut).
## The room parts (RoomScene.setDistractionVisible: seats untouchable, "add player" buttons hidden;
## BotFreemodeManager.checkAddBotForTut; guiSkillItemList.startTutorial) are in the room scripts.
class_name TutorialRoom
extends RefCounted


static func _layer():
	return TutorialManager.getInstance().getLayerTut()


## _checkTutorial: in the tutorial -> start it (true); else the caller shows the distractions / unlock icon
static func checkTutorial(room: RoomScene) -> bool:
	if not TutorialData.getInstance().inTutorial():
		return false
	startTutorial(room)
	return true


## _startTutorial
static func startTutorial(room: RoomScene, runSteps: bool = true) -> void:
	setDistractionVisible(room, false)
	_addNewTutorialLayer(room)
	if room.guiSkillItemList:
		room.guiSkillItemList.startTutorial()
	if room._featureLayout:
		room._featureLayout.visible = false
	if not runSteps:
		return
	var td := TutorialData.getInstance()
	if td.inTutorialV2():
		TutorialManager.getInstance().runCurrentStep()
	elif td.inTutorialV1():
		var layer = _layer()
		if layer == null:
			return
		if td.getStepV1() < 1:
			room.get_tree().create_timer(TutorialData.V1_CONFIG.TUT_DELAY).timeout.connect(func():
				if is_instance_valid(layer):
					layer.run(td.getStepV1()))
		else:
			layer.run(td.getStepV1())


## _addNewTutorialLayer: the layer over the game frame (imageInGame, zOrder 102), turned back upright
static func _addNewTutorialLayer(room: RoomScene) -> void:
	if _layer() != null:
		return
	var td := TutorialData.getInstance()
	var layer: NewTutorialLayer = null
	if td.inTutorialV1():
		layer = NewTutorialLayer.new()
		layer.setSteps(td.getStepsV1())
	elif td.inTutorialV2():
		layer = TutorialLayerVersion2.new()
	else:
		return
	layer.name = "_tutorialLayer"
	var parent: Control = room.imageInGame
	layer.size = parent.size
	layer.pivot_offset = parent.size * 0.5
	layer.rotation_degrees = room.myRotation
	layer.z_index = RoomScene.Z_GAME_TOP
	parent.add_child(layer)
	layer.setOnFinishCallback(onTutorialFinished.bind(room))
	layer.setPlayerPosition(room.myGun._chair if room.myGun else 0)
	TutorialManager.getInstance().setLayerTut(layer)


## _onTutorialFinished
static func onTutorialFinished(room: RoomScene) -> void:
	if not is_instance_valid(room):
		return
	if room._featureLayout:
		room._featureLayout.show_(true)
	setDistractionVisible(room, true)
	if room.myGun and room.myGun.has_method(&"setReddotGunVisible"):
		room.myGun.setReddotGunVisible(true)
	var td := TutorialData.getInstance()
	if td.getVersionTut() == TutorialData.VERSION_1:
		td.setFinishedV1(true)
		td.setRunningV1(false)
		if room.guiSkillItemList:
			room.guiSkillItemList.refreshItemsAfterTutorial()
		td.sendTutorialFinish()
		if room.has_method(&"showHintExitRoom"):
			room.showHintExitRoom()
		var layer = _layer()
		if layer:
			layer.queue_free()
		TutorialManager.getInstance().setLayerTut(null)
	elif td.getVersionTut() == TutorialData.VERSION_2:
		TutorialManager.getInstance().hideSkipButton()
		var myGun = room.myGun  # null when the room was reset before the rewards popup called back
		if myGun and not myGun.haveBuff():
			TutorialManager.getInstance().checkPlayTipsChangeGun()
	if room.guiSkillItemList:  # ad3af17844: the quick buy "+" comes back after the tutorial
		room.guiSkillItemList.showQuickBuyButton()
	room.showFreemodeStreakIcon()


## setDistractionVisible (the room hides its buttons / item bar / unlock icon during the tutorial)
static func setDistractionVisible(room: RoomScene, visible: bool) -> void:
	if room.has_method(&"setDistractionVisible"):
		room.setDistractionVisible(visible)
		return
	if room.guiSkillItemList:
		room.guiSkillItemList.visible = visible
	for b in [room.btnChat, room.btnQuit]:
		if b:
			b.visible = visible
	room.checkAndSetBtnCameraVisible(visible)
	if room._iconUnlockFeature and is_instance_valid(room._iconUnlockFeature):
		room._iconUnlockFeature.visible = visible
	if room._itemCollecter:
		room._itemCollecter.visible = visible
	if room._featureLayout:
		room._featureLayout.visible = visible and room._featureLayout.get_child_count() > 0


## onTutorialStepFinished: the item bar / collector come back from step 2
static func onTutorialStepFinished(room: RoomScene) -> void:
	var visible := TutorialData.getInstance().canUseItemFreeMode()
	if room._itemCollecter:
		room._itemCollecter.visible = visible
	if room.guiSkillItemList:
		room.guiSkillItemList.visible = visible
	if visible:
		room.updateItemsIngame()


static func canUseItemFreeMode(room: RoomScene, itemID: int) -> bool:
	return room.guiSkillItemList != null and room.guiSkillItemList.canUseItem(itemID)


## checkNewbieGift (the welcome gift step): the start-up gold popup; OK -> the begin effect + the step is done.
## true = the popup is up (the caller shows the begin effect otherwise)
static func checkNewbieGift(room: RoomScene) -> bool:
	var td := TutorialData.getInstance()
	var hasPopupNewbieGift := false
	if td.inTutorialV1():
		# game.userData.isRegister (USER_INFO_REQ) && !isShownNewbieGift
		var lm := LobbyModule.getInstance()
		hasPopupNewbieGift = bool(lm.getMyUserInfo().get("isRegister", false)) and not lm.isShownNewbieGift()
	elif td.inTutorialV2():
		var curStep := td.getCurrentStep()
		hasPopupNewbieGift = curStep != null and curStep.getAction() == TutorialData.ACTION.WELCOME_GIFT
	if not hasPopupNewbieGift:
		return false
	var gold := float(LobbyModule.getInstance().getMyUserInfo().get("gold", 0))
	var goldStr := "<shadow = 0;-2;#000000;1><stroke = 1;#000000><color = #FFFF00> " + MeowUtils.formatNumber(gold, 10, true) 		+ "</color></stroke></shadow>"  # CustomRichText markup (setRichTextEnabled)
	var msg := Localization.text("txt_newbie_gift").replace("@num@", goldStr)
	var popup := PopupManager.inform(msg, "emo_2.png", func():
		if is_instance_valid(room):
			room.showBeginEffect()
		TutorialManager.getInstance().finishAction(TutorialData.ACTION.WELCOME_GIFT))
	if popup:
		popup.setRichTextEnabled(true)
	LobbyModule.getInstance().cacheShowNewbieGift()
	return true


## the first live fish of a type (FishManager.getAliveFish)
static func getAliveFish(room: RoomScene, fishType: int) -> Fish:
	if room == null:
		return null
	for f in room.fishManager.liveFish:
		if is_instance_valid(f) and f.type == fishType and f.isAlive():
			return f
	return null


## RoomScene.onFishAppear tutorial part
static func onFishAppear(fish: Fish) -> void:
	var layer = _layer()
	if layer == null or fish == null:
		return
	layer.onFishAppear(fish.type)
	layer.fishAppear(fish)


static func onFishCaught(fishType: int) -> void:
	var layer = _layer()
	if layer:
		layer.onFishCaught(fishType)


## RoomScene.fire: the golden mermaid quest counts my bullets
static func onPlayerFire() -> void:
	var layer = _layer()
	if layer:
		layer.onPlayerFire()


## RoomModule (my buff gold ended, no skill left): the change gun step can start
static func onBuffGoldEnded() -> void:
	TutorialManager.getInstance().checkPlayStep(TutorialData.ACTION.HINT_CHANGE_GUN)
