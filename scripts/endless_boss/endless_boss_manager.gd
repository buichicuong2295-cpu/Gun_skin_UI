## EndlessBossManager — ported from src/game/endless-boss/EndlessBossManager.js (+ EndlessBossTutManager.js, mixed in)
## Data + network of the boss mode, the open layers (main / play / ranking / payment), play entry checks (energy, gear
## not worn), the tutorial stages (server steps, dialogs on the tutorial layer).
## The views are kept untyped (main layer, play layer, tutorial layer...): they call back into this manager.
## TODO(GĐ3): payment layer (ShopModule.cmdSendShopInfo(SHOP_ENDLESS_BOSS) then EndlessBossPaymentLayer)
class_name EndlessBossManager
extends RefCounted

## after an info response (lobby red dot / mini-game menu)
const EV_INFO := "EndlessBossInfo"
const TS := EndlessBossData.TutorialStage
const TSTEP := EndlessBossData.TutorialStep

static var _instance: EndlessBossManager = null

var _data: EndlessBossData = null
var _network: EndlessBossNetworkHandler = null
var _layer = null
var _playLayer = null
var _rankingPopup = null
var _paymentLayer = null
var _paymentIcon = null
var _currentRankingType := ProtoEnum.common.RankingType.RankingTypeNone
# EndlessBossTutManager
var _tutorialLayer = null
## stage -> RewardItemData[]
var _stageGifts := {}


static func getInstance() -> EndlessBossManager:
	if _instance == null:
		_instance = EndlessBossManager.new()
	return _instance


func _init() -> void:
	_data = EndlessBossData.new()
	_network = EndlessBossNetworkHandler.new()
	_network.setManager(self)
	_network.initOnLogin()


func clearOnLogin() -> void:
	_data.initOnLogin()
	_network.initOnLogin()


func getData() -> EndlessBossData: return _data
func getNetwork() -> EndlessBossNetworkHandler: return _network
func getLayer(): return _layer if is_instance_valid(_layer) else null
func setLayer(layer) -> void: _layer = layer
func getPlayLayer(): return _playLayer if is_instance_valid(_playLayer) else null
func setPlayLayer(layer) -> void: _playLayer = layer
func getRankingPopup(): return _rankingPopup if is_instance_valid(_rankingPopup) else null
func setRankingPopup(layer) -> void: _rankingPopup = layer


func isUnlocked() -> bool:
	return UnlockFeatureData.getInstance().isFeatureUnlocked(UnlockFeatureData.FEATURE_ID.ENDLESS_BOSS)


func isAvailable() -> bool:
	return isEnabled() and isUnlocked()


func isEnabled() -> bool:
	return SystemModule.isOn("USE_ENDLESS_BOSS")


func canPlay() -> bool:
	if not isEnabled() or not isUnlocked():
		return false
	return _data.getInventory().getEnergyData().canPlay()


## play / continue: first a reminder when a gear type is not worn (once per login)
func play() -> void:
	var inventory := _data.getInventory()
	if _data.isPlayInProgress() or inventory.getEnergyData().canPlay():
		var popupType: int = EndlessBossData.PopupType.ForgotEquip
		if not _data.hasShownPopup(popupType) and inventory.hasUnequippedGear():
			_data.addShownPopup(popupType)
			_showForgotEquipPopup(_processPlayEnter)
			return
		_processPlayEnter()
	else:
		showNotEnoughEnergyPopup()


func _processPlayEnter() -> void:
	showDisableScreen()
	var layer = getLayer()
	if layer:
		layer.setEnabledNoTouching(true)
	EventBus.dispatchCustomEvent(CustomEvent.ENDLESS_BOSS_HAND_TAP, null)
	_network.sendPlayEnterRequest()


func _showForgotEquipPopup(noCallback: Callable) -> void:
	var yesCallback := func():
		var layer = getLayer()
		if layer:
			layer.gotoEquipmentTab()
	var popup := EndlessBossConfirmPopup.showPopupConfirm(null, yesCallback, noCallback, "txt_endless_boss_forgot_equip")
	popup.setStringYes("txt_equip")
	popup.setStringNo("txt_play_now")


func showNotEnoughEnergyPopup() -> void:
	var popup := _showPopupOutOfToken("txt_energy")
	if not popup:
		return
	popup.setEmo("emo_10.png")
	if _data.getShop().canBuyEnergy():
		popup.setStringYes(Localization.text("TXT_BUY_MORE"))
		popup.setYesFunc(func():
			var layer = getLayer()
			if layer:
				layer.showBuyEnergyPopup())
	else:
		var strComeback := Localization.text("txt_comeback_after_to_play") \
			.replace("{time}", _data.getInventory().getEnergyData().getStrEnergyTimeToFull())
		popup.setMessage(popup.getMessage() + "\n" + strComeback)
		popup.setBtnNoVisible(true)
		popup.setStringNo(Localization.text("TXT_BUY_MORE"))
		popup.setNoFunc(func(): showPaymentLayer(Callable(), null, "EndlessBossPaymentShow_NotEnoughEnergy"))


## PopupManager.showPopupOutOfToken(tokenNameKey)
func _showPopupOutOfToken(tokenNameKey: String) -> PopupConfirmWithEmo:
	var childName := "PopupOutOfToken"
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var old := parent.get_node_or_null(childName)
	if old is PopupConfirmWithEmo:
		return old
	var popup := PopupConfirmWithEmo.new()
	popup.name = childName
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setMessage(Localization.text("txt_notify_not_enough_token").replace("@token@", Localization.text(tokenNameKey)))
	popup.setBtnNoVisible(false)
	popup.setStringYes(Localization.text("txt_ok"))
	return popup


## SystemModule.showDisableScreen / hideDisableScreen
func showDisableScreen() -> void:
	SystemManager.showProcessing("")


func hideDisableScreen() -> void:
	SystemManager.hideProcessing()


func isPlayInProgress() -> bool: return _data.isPlayInProgress()
func getCurrentMapID() -> int: return _data.getCurrentMapID()
func getCurrentScenarioID() -> int: return _data.getCurrentScenarioID()
func getFinishedScenarioID() -> int: return _data.getFinishedScenarioID()
func getPaymentLayer(): return _paymentLayer if is_instance_valid(_paymentLayer) else null
func setPaymentLayer(layer) -> void: _paymentLayer = layer
func getPaymentIcon(): return _paymentIcon if is_instance_valid(_paymentIcon) else null
func setPaymentIcon(icon) -> void: _paymentIcon = icon


## TODO(GĐ3): the forge (payment) layer needs ShopModule
func showPaymentLayer(closeCallback: Callable = Callable(), _parent = null, _logKey: String = "") -> void:
	PopupManager.showPopupUnavailable()
	if closeCallback.is_valid():
		closeCallback.call()


func getPaymentData() -> EndlessBossPaymentData: return _data.getPayment()


## the forge icon red dot (the boss button and the lobby mini-game button)
func hasPaymentReddot() -> bool:
	if not isAvailable() or not _data:
		return false
	var payment := _data.getPayment()
	return payment != null and payment.hasReddot()


## the lobby inventory changed (skins): stats again
func onNormalInventoryResponse() -> void:
	var layer = getLayer()
	if not layer or not _data.getScenarioInfo():
		return
	_data.getInventory().updateStats()
	layer.onNormalInventoryResponse()


func setCurrentRankingType(type: int) -> void: _currentRankingType = type
func getCurrentRankingType() -> int: return _currentRankingType
func getCurrentRanking() -> RankingDataBehavior: return _data.getRankingData(_currentRankingType)


## the views loaded by path (not referenced by class name while they are being ported)
const PLAY_LAYER_SCRIPT := "res://scripts/endless_boss/view/play/EndlessBossPlayLayer.gd"
const TUT_LAYER_SCRIPT := "res://scripts/endless_boss/view/tutorial/EndlessBossTutLayer.gd"


static func _loadView(path: String):
	return load(path) if ResourceLoader.exists(path) else null


## the play screen (EndlessBossPlayLayer.showLayer)
func showPlayLayer():
	var cls = _loadView(PLAY_LAYER_SCRIPT)
	return cls.showLayer() if cls else null


# ──────────────────────── EndlessBossTutManager ────────────────────────

func responseUpdate(stageID: int, gifts: Array) -> void:
	_data.addStepFinish(stageID)
	if not gifts.is_empty() and stageID == TS.UNLOCK:
		_stageGifts[TS.REWARDS_SKIN] = gifts
		var skinIDs := gifts.map(func(g): return g.getID())
		_network.sendSkinSelect(skinIDs, func(): LobbyModule.getInstance().sendUpdateInventory())


## the stages played during a fight (pauseForTutorial)
func _isPlayStage(stageID: int) -> bool:
	return stageID in [TS.MOVEMENT_GUIDE, TS.BOSS_GUIDE, TS.POWER_UP, TS.END_GAME]


## skip it all: every stage left told finished to the server (no skip command; the steps are what we control)
func skip(stageID: int) -> void:
	for id in range(TS.UNLOCK, TS.END_GAME + 1):
		if stageIsFinished(id):
			continue
		_network.sendTutorialUpdateRequest(id, _giftTypeOf(id))
		_data.addStepFinish(id)
	removeTutorialLayer()
	if _isPlayStage(stageID):
		var playLayer = getPlayLayer()
		if playLayer:
			playLayer.onResumed()


func _giftTypeOf(stageID: int) -> int:
	var G := ProtoEnum.endless_boss.TutorialGiftType
	return G.TutorialGiftGunSkin if stageID == TS.UNLOCK else G.TutorialGiftNone


func finishStage(stageID: int) -> void:
	if stageIsFinished(stageID):
		return
	_network.sendTutorialUpdateRequest(stageID, _giftTypeOf(stageID))
	if stageID == TS.END_GAME:
		(Engine.get_main_loop() as SceneTree).create_timer(3.0).timeout.connect(func():
			var layer = getLayer()
			if layer:
				layer.showTipsExit())


## the node a step points at
func getNodeNeedHighLightForStep(stageID: int, stepID: int):
	var playLayer = getPlayLayer()
	match stageID:
		TS.UNLOCK:
			var lobby := ScreenMgr.getCurrScreen()
			if is_instance_valid(lobby) and lobby.has_method(&"getBtnMinigame"):
				return lobby.getBtnMinigame()
		TS.PLAY_NOW_GUIDE:
			var layer = getLayer()
			if layer:
				return layer.getBtnPlaynow()
		TS.MOVEMENT_GUIDE:
			if playLayer and stepID == TSTEP.STEP_1:
				return playLayer.getPlayer()
		TS.BOSS_GUIDE:
			if playLayer and stepID == TSTEP.STEP_1:
				return playLayer.getBarBossHPBgr()
			if playLayer and stepID == TSTEP.STEP_2:
				return playLayer.getBoss()
		TS.POWER_UP:
			if playLayer and stepID == TSTEP.STEP_1:
				return playLayer.getOrbForTut()
		TS.END_GAME:
			if playLayer and stepID == TSTEP.STEP_1:
				return playLayer.getBoss()
			if playLayer and stepID == TSTEP.STEP_3:
				return playLayer.getPlayer()
	return null


func stageIsFinished(stageID: int) -> bool:
	if _data.isTutorialFinished():
		return true
	return _data.stepIsFinished(stageID)


func hideAllLastDialog() -> void:
	if is_instance_valid(_tutorialLayer):
		_tutorialLayer.hideAllLastDialog()


func clearNodeHighLight() -> void:
	if is_instance_valid(_tutorialLayer):
		_tutorialLayer.clearNodeHighLight()


func removeTutorialLayer() -> void:
	clearNodeHighLight()
	if is_instance_valid(_tutorialLayer):
		_tutorialLayer.queue_free()
	_tutorialLayer = null


func getTutorialLayer(): return _tutorialLayer if is_instance_valid(_tutorialLayer) else null


## dialogs of the stage on the tutorial layer (created on demand); the fight stages pause the play
func playTutorial(stageID: int, stepID: int = TSTEP.STEP_1) -> void:
	if stageIsFinished(stageID):
		return
	if not is_instance_valid(_tutorialLayer):
		var cls = _loadView(TUT_LAYER_SCRIPT)
		_tutorialLayer = cls.showLayer() if cls else null
	if not _tutorialLayer:
		return
	if _isPlayStage(stageID):
		getPlayLayer().pauseForTutorial()
	var dialogs: Array = _tutorialLayer.createDialogs(self, stageID, stepID, _stageGifts)
	if stageID == TS.INTRODUCTION:
		_tutorialLayer.addIntroLayer()
	_tutorialLayer.addDialogs(dialogs)
	_tutorialLayer.startStage(stageID)
	if dialogs.is_empty():
		_tutorialLayer.finishStage(stageID)
