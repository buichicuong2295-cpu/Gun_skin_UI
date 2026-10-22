## EndlessBossManager — ported from src/game/endless-boss/EndlessBossManager.js (+ EndlessBossTutManager.js, mixed in)
## Data + network of the boss mode, the open layers (main / play / ranking / payment), play entry checks (energy, gear
## not worn), the tutorial stages (server steps, dialogs on the tutorial layer).
## The views are kept untyped (main layer, play layer, tutorial layer...): they call back into this manager.
## The boss offer (PersonalizedOffer, placement endless-boss-lobby): the PERSONALIZED_OFFER_* packets come to the
## shared ProphecyNetworkHandler, which routes them here by placement / offer id (OFFER_PLACEMENT, onOfferResponse,
## isOwnOffer, onSelectPaymentRewardResponse); the shop calls onOfferPaymentSuccess on a SHOP_OFFER payment.
## The offer is a Dictionary shaped as ica.proto.payment.PersonalizedOffer (see parseOffer).
class_name EndlessBossManager
extends RefCounted

## after an info response (lobby red dot / mini-game menu)
const EV_INFO := "EndlessBossInfo"
const OFFER_PLACEMENT := "endless-boss-lobby"
const OFFER_UPDATED_EVENT := "endless_boss_offer_updated"
## data: the offer just paid (fired before OFFER_UPDATED_EVENT)
const OFFER_PAID_EVENT := "endless_boss_offer_paid"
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
## the active boss offer (Dictionary, parseOffer) or null
var _offer = null
## "offerID_expiry" of the offers already auto shown this session (each offer auto shows once)
var _autoShownOfferKeys := {}
## {offerID, price} of the offer payment begun (beginOfferPayment), null otherwise
var _pendingOfferPayment = null
## Home is replaying the ascension milestones (EndlessBossHomeTab._playAscensionMilestones): play() is blocked so
## no other play layer runs in parallel and breaks the animation / state
var _isPlayingAscensionMilestones := false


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
	_isPlayingAscensionMilestones = false
	_autoShownOfferKeys = {}
	_pendingOfferPayment = null
	_offer = EndlessBossOfferFakeData.create() if EndlessBossOfferFakeData.isEnabled() else null


func isPlayingAscensionMilestones() -> bool: return _isPlayingAscensionMilestones
func setPlayingAscensionMilestones(v: bool) -> void: _isPlayingAscensionMilestones = v


## leaving the boss screen: drop the milestones not replayed + the milestone boxes waiting (a late response goes the
## normal blind box popup way), unlock play() if a replay was running
func clearAscensionMilestones() -> void:
	_data.clearAscensionMilestones()
	_isPlayingAscensionMilestones = false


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
	if not _data or _isPlayingAscensionMilestones:
		return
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
		popup.setNoFunc(func():
			var layer = getLayer()
			if layer:
				layer.gotoPaymentTab())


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


func getPaymentData() -> EndlessBossPaymentData: return _data.getPayment()


# ──────────────────────── the boss offer (PersonalizedOffer, placement endless-boss-lobby) ────────────────────────

## the offer still valid, null when none or expired
func getOffer():
	if _offer != null and float(_offer.get("expiresAtMillis", 0)) <= Time.get_unix_time_from_system() * 1000.0:
		_offer = null
	return _offer


## a buyable offer not auto shown yet: returned and marked shown. The key holds the expiry: the same offerID
## (template) issued again after the cooldown is a new offer
func consumeAutoShowOffer():
	var offer = getOffer()
	if offer == null or float(offer.get("price", 0)) <= 0:
		return null
	var key := str(offer.get("offerID", 0)) + "_" + str(offer.get("expiresAtMillis", 0))
	if _autoShownOfferKeys.has(key):
		return null
	_autoShownOfferKeys[key] = true
	return offer


## the server issues the offer itself on a lose / time out: the list asked again for the new contract (not with
## fake data)
func requestOffer() -> void:
	if EndlessBossOfferFakeData.isEnabled():
		return
	ProphecyManager.getInstance().getNetworkHandler().sendOfferRequest(OFFER_PLACEMENT)


## response: ica.proto.payment.ResponsePersonalizedOfferList
func onOfferResponse(response: Dictionary) -> void:
	var found = null
	for o in response.get("offers", []):
		# price 0: not buyable in the channels of the user -> no offer (the server should not have sent it)
		if str(o.get("placement", "")) == OFFER_PLACEMENT and float(o.get("price", 0)) > 0:
			found = o
			break
	_offer = parseOffer(found) if found != null else null
	_bindOfferGearBuffs()
	EventBus.dispatchCustomEvent(OFFER_UPDATED_EVENT)


## the offer gear stats = the maxBuffs of GearPreview (5069), as the shop: read from the inventory preview cache
## (offerGearBuffs); none yet -> 5069 sent, its response fires OFFER_UPDATED_EVENT again
func _bindOfferGearBuffs() -> void:
	if _offer == null:
		return
	var config = null
	for g in _offer.get("rewards", []):
		config = EndlessBossUtils.getGearAndRarityConfig(int(g.get("itemId", 0)))
		if config:
			break
	if not config:
		return
	var gearType: int = config.gearConfig.type
	var rarityType: int = config.rarityConfig.type
	_offer["gear"]["gearKey"] = [gearType, rarityType]
	if not _data.getInventory().hasGearPreview(gearType, rarityType):
		_network.sendGearPreview([{gearType = gearType, rarityType = rarityType}], "EndlessBossOfferPopup")


## the stats of the offer gear (BuffInfo[]): the GearPreview max buffs once bound, else the offer own ones (fake data)
func offerGearBuffs(offer) -> Array:
	if offer == null:
		return []
	var gear: Dictionary = offer.get("gear", {})
	var key = gear.get("gearKey")
	if key is Array and key.size() == 2:
		return _data.getInventory().getPreviewedGearMaxBuffs(key[0], key[1])
	return gear.get("buffs", [])


## the Gold / Gem received with the offer. The server takes it only while the contract is PENDING; it also marks the
## boss offer as the pack about to be paid (the IAP carries no offerID), so it is sent before paying
## (beginOfferPayment)
func selectOfferPaymentReward(itemId: int) -> void:
	if _offer == null:
		return
	_offer["selectedPaymentRewardItemId"] = itemId
	if EndlessBossOfferFakeData.isEnabled():
		return
	ProphecyManager.getInstance().getNetworkHandler().sendSelectPaymentReward(int(_offer.get("offerID", 0)), itemId, true)


## response: ica.proto.payment.ResponsePersonalizedOfferSelectPaymentReward
func onSelectPaymentRewardResponse(response: Dictionary) -> void:
	if _offer == null or int(_offer.get("offerID", 0)) != int(response.get("offerID", 0)):
		return
	_offer["selectedPaymentRewardItemId"] = int(response.get("paymentRewardItemId", 0))
	if int(response.get("resultCode", 0)) != 0:
		EventBus.dispatchCustomEvent(OFFER_UPDATED_EVENT)


func cancelOfferPayment() -> void:
	_pendingOfferPayment = null


## this offerID is the boss offer held (to route the shared packets)
func isOwnOffer(offerID: int) -> bool:
	return _offer != null and int(_offer.get("offerID", 0)) == offerID


## right before PaymentQuickPayAPI.onPay(..., SHOP_OFFER): the Gold / Gem choice sent again so the server knows the
## next IAP is the boss offer one (when Xin Xam has an offer too). false = the offer is gone
func beginOfferPayment(offerID: int, price: float) -> bool:
	if getOffer() == null or int(_offer.get("offerID", 0)) != offerID:
		return false
	_pendingOfferPayment = {"offerID": offerID, "price": float(price)}
	ProphecyManager.getInstance().cancelOfferPayment()
	selectOfferPaymentReward(int(_offer.get("selectedPaymentRewardItemId", 0)))
	return true


## (tests)
func getPendingOfferPayment(): return _pendingOfferPayment


## ShopModule, a SHOP_OFFER payment done. The server granted the gifts from the snapshot; the offer popup gets
## OFFER_PAID_EVENT to show them + fly them (not depending on the offer still in the manager).
## true = the payment is the boss offer one
func onOfferPaymentSuccess(paymentGross: float) -> bool:
	var pending = _pendingOfferPayment
	if pending == null or float(paymentGross) != float(pending["price"]):
		return false
	# the offer ran out / changed since the pay tap: not the payment of the offer held (as ProphecyManager)
	if _offer == null or int(_offer.get("offerID", 0)) != int(pending["offerID"]):
		return false
	_pendingOfferPayment = null
	EventBus.dispatchCustomEvent(OFFER_PAID_EVENT, _offer)
	_offer = null
	EventBus.dispatchCustomEvent(OFFER_UPDATED_EVENT)
	requestOffer()
	# the new gear reaches the inventory only through the info response snapshot (the offer returns no inventory)
	if not EndlessBossOfferFakeData.isEnabled():
		_network.sendInfoRequest()
	return true


## PersonalizedOffer (proto) -> the boss offer. The gear is always a new level 1 gear; its stats are the GearPreview
## max buffs (offerGearBuffs). bonusPercent is offer data (GMTools), locked by the server at issue.
static func parseOffer(offer: Dictionary) -> Dictionary:
	var rewards := []
	for g in offer.get("rewards", []):
		rewards.append({"itemId": int(g.get("itemId", 0)), "amount": float(g.get("amount", 0))})
	var paymentRewardItemIds := []
	for i in offer.get("paymentRewardItemIds", []):
		paymentRewardItemIds.append(int(i))
	return {
		"offerID": int(offer.get("offerID", 0)),
		"placement": str(offer.get("placement", "")),
		"expiresAtMillis": float(offer.get("expiresAtMillis", 0)),
		"shopType": int(offer.get("shopType", 0)),
		"rewards": rewards,
		# the key of the payment pack, converted by the server for the user (VN only, 0 elsewhere -> no buy button)
		"price": float(offer.get("price", 0)),
		"priceVnd": float(offer.get("priceVnd", 0)),
		"paymentRewardItemIds": paymentRewardItemIds,
		"selectedPaymentRewardItemId": int(offer.get("selectedPaymentRewardItemId", 0)),
		"bonusPercent": float(offer.get("bonusPercent", 0)),
		"gear": {"level": 1, "buffs": []},
	}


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
	# (the exit tips 3 s after END_GAME are commented out in the JS)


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
