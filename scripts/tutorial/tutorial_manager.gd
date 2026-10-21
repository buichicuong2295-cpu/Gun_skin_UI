## TutorialManager — ported from src/game/tutorial_new/tutorialManager.js
## The version 2 new-player tutorial. Flow (JS client):
##  login -> TUTORIAL_INFO_NEW (isTutorial, currentStepIndex -1 for a new account) -> USER_INFO: a new account (level 1,
##  not reborn, step <= -1) does not open the lobby, it sends TUTORIAL_ACCEPT(true) (checkNewAccount, LobbyModule
##  ._checkNewAccount); the server answers TUTORIAL_INFO_NEW (step 0) -> checkContinueTut joins a room. In the room
##  (TutorialRoom) the steps run one by one: the welcome gift popup, then quests (catch fish / use an item / change
##  gun) shown by TutorialLayerVersion2; a quest done -> TUTORIAL_STEP_FINISH (gifts fly in) -> next step; the last
##  -> TUTORIAL_FINISH: the rewards popup (no features in the room), the key <userId>_playFeatureUnlockForNewUser = 1.
##  Back in the lobby that key queues popupUnlockFeature (quest / streak / event 23 icons fly to their buttons).
##  A player who left in the middle: the lobby calls checkContinueTut (a room again). Skip appears after
##  timeToShowQuickFinish (TUTORIAL_QUICK_FINISH).
## Lobby / room glue that JS keeps in LobbyModule / MenuLayer is here too: checkNewAccount, checkContinueInLobby.
class_name TutorialManager
extends RefCounted

const ACTION := TutorialData.ACTION

static var _inst: TutorialManager = null

var _data: TutorialData = null
var _layerTut = null  # TutorialLayerVersion2 / NewTutorialLayer (untyped: the views extend each other)
var _isSendQuickFinish := false
var _popupRewards: TutorialPopupRewards = null
var _firstLoadResDone := false  # LobbyModule._firstLoadResDone


static func getInstance() -> TutorialManager:
	if _inst == null:
		_inst = TutorialManager.new()
	return _inst


func _init() -> void:
	_data = TutorialData.getInstance()


func clearLogin() -> void:
	_data.clearLogin()
	_isSendQuickFinish = false
	_firstLoadResDone = false


func onDisconnect() -> void:
	_isSendQuickFinish = false
	_firstLoadResDone = false
	_data.clearLogin()


func getNetworkHandler() -> TutorialNetworkHandler:
	return TutorialNetworkHandler.getInstance()


func getData() -> TutorialData:
	return _data


func sendQuickFinish() -> void:
	_isSendQuickFinish = true
	getNetworkHandler().sendQuickFinishTut()


# ──────────────────────── Lobby glue (LobbyModule._checkNewAccount, MenuLayer.onEnterTransitionDidFinish) ────────────────────────

func isFinishedFirstLoadRes() -> bool:
	return _firstLoadResDone


## the new account check of LobbyModule._checkNewAccount / MenuLayer: in the tutorial, not started, level 1, not reborn
func isNewAccount() -> bool:
	var me := LobbyModule.getInstance().getMyUserInfo()
	var level := int(me.get("level", 0))
	var reborn := int(me.get("levelReborn", 0))
	if level > 1 or reborn > 0:
		return false
	if _data.inTutorialV2() and _data.getCurrentStepIndex() <= -1:
		return true
	return _data.inTutorialV1() and _data.getStepV1() <= 0


## LobbyModule._checkNewAccount (the first user info after login): a new account accepts the tutorial (the room
## comes with the next TUTORIAL_INFO_NEW) instead of opening the lobby. true = the lobby must not open.
func checkNewAccount() -> bool:
	_firstLoadResDone = true
	if isNewAccount():
		getNetworkHandler().sendRequestTutorialAccept(true)
		return true
	return false


## MenuLayer.onEnterTransitionDidFinish: in the tutorial the lobby does not run its popups; a player who left the
## tutorial goes on with it (next frame). A new account does nothing (JS popupConfirm is commented out).
## true = in the tutorial (no lobby popups).
func checkContinueInLobby(lobby: Node) -> bool:
	if isNewAccount():
		return true
	if _data.inTutorialV2():
		lobby.get_tree().process_frame.connect(func():
			if is_instance_valid(lobby):
				checkContinueTut(), CONNECT_ONE_SHOT)
		return true
	if _data.inTutorialV1():
		lobby.get_tree().process_frame.connect(func():
			if is_instance_valid(lobby):
				_data.checkContinueTutV1(), CONNECT_ONE_SHOT)
		return true
	return false


## MenuLayer._checkFeatureUnlocked new-user path: the key is 1 after the tutorial -> 2, popupUnlockFeature queued.
## true = queued (the normal feature unlock check is skipped).
static func checkFeatureUnlockForNewUser(lobby: LobbyLayer) -> bool:
	var key := str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)) + "_playFeatureUnlockForNewUser"
	if int(UserData.getNumberFromKey(key, 0)) != 1:
		return false
	UserData.setNumberFromKey(key, 2)
	lobby._addFuncToQueue(func(): getInstance().popupUnlockFeature())  # MenuLayer.popupFeatureUnlockForNewUser
	return true


# ──────────────────────── Popups ────────────────────────

func popupConfirm(parent: Node) -> TutorialConfirmPopup:
	var popup := TutorialConfirmPopup.showPopup(parent,
		func(): getNetworkHandler().sendRequestTutorialAccept(true),
		func(): getNetworkHandler().sendRequestTutorialAccept(false))
	if popup:
		popup.setMessage(Localization.text("txt_tut_mess_confirm"))
	return popup


## popupFinishRewards(parent, yesCallback, gifts): the rewards + the unlocked features (none in the room)
func popupFinishRewards(parent: Node, yesCallback: Callable, gifts: Array) -> TutorialPopupRewards:
	var F := UnlockFeatureData.FEATURE_ID
	var listFeature := [F.QUEST, F.STREAK]
	if Event23Manager.getInstance().getData().isAvailable():
		listFeature.append(F.EVENT_23)
	var popup := TutorialPopupRewards.showPopup(parent, yesCallback)
	if popup:
		popup.setGifts(gifts)
		if is_instance_valid(RoomScene.instance):  # no features in the free mode
			popup.setListFeature([])
		else:
			popup.setListFeature(listFeature)
	return popup


## popupFinishRewardsCallback: each feature icon rises then flies to its lobby button (which pulses); the lobby queue
## goes on after the last one
func popupFinishRewardsCallback() -> void:
	if not is_instance_valid(_popupRewards):
		return
	var listFeatures: Array = _popupRewards.getListIconFeature()
	if listFeatures.is_empty():
		return
	var lobby := ScreenMgr.getCurrScreen() as LobbyLayer
	if not is_instance_valid(lobby):
		return
	var dtime := 0.15
	for featureIcon in listFeatures:
		var icon: Control = featureIcon
		if not is_instance_valid(icon):
			continue
		var desNode: Control = lobby.getDestinationNodeOfFeature(icon.getFeatureId())
		var from: Vector2 = lobby._centreOf(icon)
		var s := icon.get_global_transform_with_canvas().get_scale() / lobby.get_global_transform_with_canvas().get_scale()
		icon.owner = null
		icon.reparent(lobby, false)  # Utility.changeParent(featureIcon, parent, 1000)
		icon.position = from
		icon.scale = s
		icon.z_index = 60
		var t := icon.create_tween()
		t.tween_interval(dtime)
		t.tween_property(icon, "position", from - Vector2(0, 25), 0.2)
		if is_instance_valid(desNode):
			t.tween_property(icon, "position", lobby._centreOf(desNode), 0.5)
			t.parallel().tween_property(icon, "scale", Vector2.ONE, 0.5)
			t.tween_callback(func():
				if is_instance_valid(desNode):
					var currentScale := minf(desNode.scale.x, desNode.scale.y)
					desNode.pivot_offset = desNode.size * 0.5
					var p := desNode.create_tween()
					p.tween_property(desNode, "scale", Vector2.ONE * currentScale * 1.2, 0.2)
					p.tween_property(desNode, "scale", Vector2.ONE * currentScale, 0.2))
		t.tween_callback(icon.queue_free)
		dtime += 0.25
	lobby.get_tree().create_timer(dtime).timeout.connect(func():
		if is_instance_valid(lobby):
			lobby._checkFuncsQueue())


func popupUnlockFeature() -> TutorialPopupRewards:
	var popup := popupFinishRewards(null, popupFinishRewardsCallback, [])
	_popupRewards = popup
	return popup


func getPopupRewards() -> TutorialPopupRewards:
	return _popupRewards if is_instance_valid(_popupRewards) else null


# ──────────────────────── Room layer ────────────────────────

func checkPlayTipsChangeGun() -> void:
	if _data.getVersionTut() == TutorialData.VERSION_2 and _data.isFinished() and _isLayerValid():
		_layerTut.showTipsChangeGun(func():
			if _isLayerValid():
				_layerTut.queue_free()
			_layerTut = null)


func hideSkipButton() -> void:
	if _isLayerValid():
		_layerTut.hideSkipButton()


func _isLayerValid() -> bool:
	return _layerTut != null and is_instance_valid(_layerTut)


func getLayerTut():
	return _layerTut if _isLayerValid() else null


func setLayerTut(layer) -> void:
	_layerTut = layer


# ──────────────────────── Responses ────────────────────────

## ResponseTutorialInfo
func onInfoResponse(r: Dictionary) -> void:
	_data.onInfoResponse(r)
	checkContinueTut()


## in the tutorial, already started: back to a room
func checkContinueTut() -> void:
	if _data.isTutorial() and not _data.isFinished() and _data.getCurrentStepIndex() != -1:
		if isFinishedFirstLoadRes():
			RoomModule.getInstance().sendIngameJoinRoom()


## ResponseTutorialStepFinish: the next step index + the step's gifts (claimed in the room now, or when it shows)
func onStepFinishResponse(r: Dictionary) -> void:
	_data.setCurrentStepIndex(int(r.get("stepIndex", 0)))
	var gifts := ItemGiftData.createFromDataGifts(r.get("gift", []))
	if _isLayerValid():
		_layerTut.claimQuest(gifts, true)
	else:
		_data.setLastGifts(gifts)


## ResponseTutorialStepUpdate: the quest progress
func onStepUpdateResponse(r: Dictionary) -> void:
	if not (r.get("step") is Dictionary) or (r["step"] as Dictionary).is_empty():
		return
	_data.updateStep(TutorialStep.createFromObject(r["step"]))
	if _isLayerValid():
		var curStep := _data.getCurrentStep()
		if curStep and curStep.getQuest():
			_layerTut.updateQuest(curStep.getQuest())


## ResponseTutorialFinish: done; the lobby will show the unlocked features
func onTutFinishResponse(r: Dictionary) -> void:
	_data.setFinished(true)
	var key := str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)) + "_playFeatureUnlockForNewUser"
	UserData.setNumberFromKey(key, 1)
	var gifts := ItemGiftData.createFromDataGifts(r.get("gift", []))
	if _isLayerValid():
		_layerTut._finish(gifts, _isSendQuickFinish)
	else:
		_popupRewards = popupFinishRewards(null, popupFinishRewardsCallback, gifts)
	EventBus.dispatchCustomEvent(CustomEvent.TUT_VERSION_2_FINISHED)


func onTutCountUpdateResponse(r: Dictionary) -> void:
	_data.setMaxPopupShowGunInfo(int(r.get("maxPopupShowGunInfo", 0)))
	_data.setCurPopupShowGunInfo(int(r.get("curPopupShowGunInfo", 0)))


## ResponseTutorialBotInfo: the bots of the tutorial room and the fish they must not catch.
## TODO(bot): BotConstants.MAX_BOT_NUM is a const in the port (the server's botNum is not applied to the limit)
func onTutBotInfoResponse(r: Dictionary) -> void:
	var botNum := int(r.get("botNum", 0))
	BotConstants.fishesCanNotCatch = (r.get("fishesCanNotCatch", []) as Array).duplicate()
	if is_instance_valid(RoomScene.instance):
		for i in botNum:
			BotFreemodeManager.getInstance().addBotImmediately()


# ──────────────────────── Steps ────────────────────────

func finishCurrentStep() -> void:
	getNetworkHandler().sendRequestStepFinish(_data.getCurrentStepIndex())


func finishAction(actionID: int) -> void:
	var curStep := _data.getCurrentStep()
	if curStep == null or curStep.getAction() != actionID:
		return
	getNetworkHandler().sendRequestStepFinish(_data.getCurrentStepIndex())


func checkPlayStep(actionID: int) -> void:
	if not _data.isTutorial() or _data.isFinished():
		return
	var currentStep := _data.getCurrentStep()
	if currentStep and currentStep.getAction() == actionID:
		runCurrentStep()


func runCurrentStep() -> void:
	if _data.isFinished():
		return
	if not _isLayerValid():
		if not is_instance_valid(RoomScene.instance):
			return
		TutorialRoom.startTutorial(RoomScene.instance, false)
		if not _isLayerValid():
			return
	_layerTut.run()
	var lastGifts := _data.getLastGifts()
	if lastGifts.size() > 0:
		_layerTut.claimQuest(lastGifts, false)
		_data.setLastGifts([])


func runTutorial() -> void:
	if not _isLayerValid():
		if not is_instance_valid(RoomScene.instance):
			return
		TutorialRoom.startTutorial(RoomScene.instance, false)
		if not _isLayerValid():
			return
	_layerTut.next()
