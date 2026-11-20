## EndlessBossNetworkHandler — ported from src/game/endless-boss/network/EndlessBossNetworkHandler.js
## Protobuf package endless_boss (ENDLESS_BOSS_* commands): general info, enter / play, gears, shop, ranking, tutorial,
## skins, forge purchases, other players. Responses go into EndlessBossData then to the open layers (untyped: they
## are the views of this module) and the CustomEvent.ENDLESS_BOSS_* events.
## TODO(GĐ6): ResourceDownloader group ENDLESS_BOSS before the enter request
class_name EndlessBossNetworkHandler
extends RootNetworkHandler

const LOG_TAG := "[EndlessBossNetworkHandler]"
const RT := ProtoEnum.common.RankingType

var _manager = null  # EndlessBossManager
var _data: EndlessBossData = null
var _inventory: EndlessBossInventoryData = null
var _shop: EndlessBossShopData = null
var _payment: EndlessBossPaymentData = null
var _responseInfoCallback: Callable = Callable()
var _responseEnterCallback: Callable = Callable()
var _responseSkinSelectCallback: Callable = Callable()
var _responseGearUpgradeWithResetPreviewCallback: Callable = Callable()
var _prefetchShopOnPurchaseInfo := true
## cmd id -> handler
var _handlers := {}


func _init() -> void:
	initHandlers()


func setManager(manager) -> void:
	_manager = manager


func onDisconnect() -> void:
	EndlessBossManager.getInstance().clearOnLogin()


func initOnLogin() -> void:
	_data = _manager.getData()
	_inventory = _data.getInventory()
	_shop = _data.getShop()
	_payment = _data.getPayment()


func initHandlers() -> void:
	_handlers = {
		ProtoCmd.ENDLESS_BOSS_INFO: onInfoResponse,
		ProtoCmd.ENDLESS_BOSS_ENTER: onEnterResponse,
		ProtoCmd.ENDLESS_BOSS_PLAY_ENTER: onPlayEnterResponse,
		ProtoCmd.ENDLESS_BOSS_PLAY_START: onPlayStartResponse,
		ProtoCmd.ENDLESS_BOSS_TIMESTAMPS: onTimestampsResponse,
		ProtoCmd.ENDLESS_BOSS_PLAY_RESULT: onPlayResultResponse,
		ProtoCmd.ENDLESS_BOSS_ERROR: onErrorResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_SELECT: onGearSelectResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_DESELECT: onGearDeselectResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE: onGearUpgradeResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_MAX_UPGRADE: onGearMaxUpgradeResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_EVOLVE: onGearEvolveResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_QUICK_EVOLVE_PREVIEW: onGearQuickEvolvePreviewResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_QUICK_EVOLVE: onGearQuickEvolveResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_PREVIEW: onGearPreviewResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_RESET: onGearResetResponse,
		ProtoCmd.ENDLESS_BOSS_SHOP_BUY: onShopBuyResponse,
		ProtoCmd.ENDLESS_BOSS_RANKING_INFO: onRankingInfoResponse,
		ProtoCmd.ENDLESS_BOSS_RANKING_TABLE: onRankingTableResponse,
		ProtoCmd.ENDLESS_BOSS_RANKING_CLAIM: onRankingClaimResponse,
		ProtoCmd.ENDLESS_BOSS_TUTORIAL_UPDATE: onTutorialUpdateResponse,
		ProtoCmd.ENDLESS_BOSS_SKIN_SELECT: onSkinSelectResponse,
		ProtoCmd.ENDLESS_BOSS_PURCHASE_INFO: onPaymentInfoResponse,
		ProtoCmd.ENDLESS_BOSS_PURCHASE_USE: onPurchaseUseResponse,
		ProtoCmd.ENDLESS_BOSS_PURCHASE_BUY: onPaymentBuyResponse,
		ProtoCmd.ENDLESS_BOSS_PURCHASE_CHANGE_SHOP: onPaymentChangeShopResponse,
		ProtoCmd.ENDLESS_BOSS_OTHER_USER_INFO: onResponseOtherUserInfo,
		ProtoCmd.ENDLESS_BOSS_PURCHASE_CHANGE_GEAR_TYPE: onPurchaseChangeGearType,
		ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE_WITH_RESET_PREVIEW: onGearUpgradeWithResetPreviewResponse,
		ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE_WITH_RESET: onGearUpgradeWithResetResponse,
	}


## the response message type of each command
const RESPONSE_TYPES := {
	ProtoCmd.ENDLESS_BOSS_INFO: "ResponseInfo", ProtoCmd.ENDLESS_BOSS_ENTER: "ResponseEnter",
	ProtoCmd.ENDLESS_BOSS_PLAY_ENTER: "ResponsePlayEnter", ProtoCmd.ENDLESS_BOSS_PLAY_START: "ResponsePlayStart",
	ProtoCmd.ENDLESS_BOSS_TIMESTAMPS: "ResponseTimestamps", ProtoCmd.ENDLESS_BOSS_PLAY_RESULT: "ResponsePlayResult",
	ProtoCmd.ENDLESS_BOSS_ERROR: "ResponseError", ProtoCmd.ENDLESS_BOSS_GEAR_SELECT: "ResponseGearSelect",
	ProtoCmd.ENDLESS_BOSS_GEAR_DESELECT: "ResponseGearDeselect", ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE: "ResponseGearUpgrade",
	ProtoCmd.ENDLESS_BOSS_GEAR_MAX_UPGRADE: "ResponseGearMaxUpgrade", ProtoCmd.ENDLESS_BOSS_GEAR_EVOLVE: "ResponseGearEvolve",
	ProtoCmd.ENDLESS_BOSS_GEAR_QUICK_EVOLVE_PREVIEW: "ResponseGearQuickEvolvePreview",
	ProtoCmd.ENDLESS_BOSS_GEAR_QUICK_EVOLVE: "ResponseGearQuickEvolve", ProtoCmd.ENDLESS_BOSS_GEAR_PREVIEW: "ResponseGearPreview",
	ProtoCmd.ENDLESS_BOSS_GEAR_RESET: "ResponseGearReset", ProtoCmd.ENDLESS_BOSS_SHOP_BUY: "ResponseShopBuy",
	ProtoCmd.ENDLESS_BOSS_RANKING_INFO: "ResponseRankingInfo", ProtoCmd.ENDLESS_BOSS_RANKING_TABLE: "ResponseRankingTable",
	ProtoCmd.ENDLESS_BOSS_RANKING_CLAIM: "ResponseRankingClaim", ProtoCmd.ENDLESS_BOSS_TUTORIAL_UPDATE: "ResponseTutorialUpdate",
	ProtoCmd.ENDLESS_BOSS_SKIN_SELECT: "ResponseSkinSelect", ProtoCmd.ENDLESS_BOSS_PURCHASE_INFO: "ResponsePurchaseInfo",
	ProtoCmd.ENDLESS_BOSS_PURCHASE_USE: "ResponsePurchaseUse", ProtoCmd.ENDLESS_BOSS_PURCHASE_BUY: "ResponsePurchaseBuy",
	ProtoCmd.ENDLESS_BOSS_PURCHASE_CHANGE_SHOP: "ResponsePurchaseChangeShop",
	ProtoCmd.ENDLESS_BOSS_OTHER_USER_INFO: "ResponseOtherUserInfo",
	ProtoCmd.ENDLESS_BOSS_PURCHASE_CHANGE_GEAR_TYPE: "ResponsePurchaseChangeGearType",
	ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE_WITH_RESET_PREVIEW: "ResponseGearUpgradeWithResetPreview",
	ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE_WITH_RESET: "ResponseGearUpgradeWithReset",
}


static func decode(type: String, msg: PackedByteArray) -> Dictionary:
	return Proto.decode("endless_boss." + type, InPacket.new(msg).getFlatBuffer())


func onGameMessage(id: int, msg: PackedByteArray) -> bool:
	var handler: Callable = _handlers.get(id, Callable())
	if not handler.is_valid():
		return false
	handler.call(decode(RESPONSE_TYPES[id], msg))
	return true


func _send(cmd: int, type: String, msg: Dictionary) -> void:
	sendProtobuf(cmd, Proto.encode("endless_boss." + type, msg))


func _layer():
	var l = _manager.getLayer() if _manager else null
	return l if is_instance_valid(l) else null


func _fire(ev: String, data = null) -> void:
	EventBus.dispatchCustomEvent(ev, data)


# ──────────────────────── Requests ────────────────────────

func sendInfoRequest(callback: Callable = Callable()) -> void:
	_responseInfoCallback = callback
	sendProtobuf(ProtoCmd.ENDLESS_BOSS_INFO)


## callback: once the boss screen is shown (ScreenMgr entered callback)
func sendEnterRequest(callback: Callable = Callable()) -> void:
	_responseEnterCallback = callback
	sendProtobuf(ProtoCmd.ENDLESS_BOSS_ENTER)


func sendPlayEnterRequest() -> void:
	sendProtobuf(ProtoCmd.ENDLESS_BOSS_PLAY_ENTER)


func sendPlayStartRequest() -> void:
	var vs := EndlessBossUtils.visibleSize()
	_send(ProtoCmd.ENDLESS_BOSS_PLAY_START, "RequestPlayStart",
		{sceneInfo = {sceneWidth = vs.x, sceneHeight = vs.y, sceneScale = EndlessBossUtils.getPlayElementsScale()}})


func sendRankingInfoRequest(type: int = RT.RankingTypeEndlessBossMembership) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_RANKING_INFO, "RequestRankingInfo", {type = type})


func sendRequestRankingTable(type: int = RT.RankingTypeEndlessBossMembership) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_RANKING_TABLE, "RequestRankingTable", {type = type})


func sendRankingClaimRequest(type: int = RT.RankingTypeEndlessBossMembership) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_RANKING_CLAIM, "RequestRankingClaim", {type = type})


func sendTutorialUpdateRequest(step: int, tutorialGiftType: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_TUTORIAL_UPDATE, "RequestTutorialUpdate", {step = step, giftType = tutorialGiftType})


## ActionTimestamp[]: the list bytes are HMAC'd with the play's secret key
func sendTimestampsRequest(timestamps: Array) -> void:
	var timestampList := {timestamps = timestamps}
	var byteArray := Proto.encode("endless_boss.ActionTimestampList", timestampList)
	var hmac := EndlessBossUtils.getHmac(byteArray, _data.getSecretKey())
	_send(ProtoCmd.ENDLESS_BOSS_TIMESTAMPS, "RequestTimestamps", {timestampList = timestampList, hmac = hmac})


func sendPlayResultRequest(resultType: int, timestamp: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_PLAY_RESULT, "RequestPlayResult", {resultType = resultType, timestamp = timestamp})


func sendClientStatusRequest(status: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_CLIENT_STATUS, "RequestClientStatus", {status = status})


func sendGearSelect(gearID: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_SELECT, "RequestGearSelect", {gearID = gearID})


func sendGearDeselect(gearType: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_DESELECT, "RequestGearDeselect", {type = gearType})


func sendGearUpgrade(gearID: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE, "RequestGearUpgrade", {gearID = gearID})


func sendGearMaxUpgrade(gearID: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_MAX_UPGRADE, "RequestGearMaxUpgrade", {gearID = gearID})


func sendGearEvolve(gearIDs: Array) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_EVOLVE, "RequestGearEvolve", {gearIDs = gearIDs})


func sendGearQuickEvolve() -> void:
	sendProtobuf(ProtoCmd.ENDLESS_BOSS_GEAR_QUICK_EVOLVE)


func sendGearQuickEvolvePreview() -> void:
	sendProtobuf(ProtoCmd.ENDLESS_BOSS_GEAR_QUICK_EVOLVE_PREVIEW)


## only the keys without a preview yet; GearKey {gearType, rarityType}
func sendGearPreview(gearKeys: Array, uiKey: String) -> void:
	var filtered := gearKeys.filter(func(k): return not _inventory.hasGearPreview(k.gearType, k.rarityType))
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_PREVIEW, "RequestGearPreview", {gearKeys = filtered, uiKey = uiKey})


## true = sent (no preview yet)
func sendGearPreviewOne(gearType: int, rarityType: int, uiKey: String) -> bool:
	if _inventory.hasGearPreview(gearType, rarityType):
		return false
	sendGearPreview([{gearType = gearType, rarityType = rarityType}], uiKey)
	return true


func sendGearReset(gearID: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_RESET, "RequestGearReset", {gearID = gearID})


## which same-type gears the server would reset to pay this upgrade; callback(response or null)
func sendGearUpgradeWithResetPreview(upgradeGearID: int, isMax: bool, callback: Callable = Callable()) -> void:
	_responseGearUpgradeWithResetPreviewCallback = callback
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE_WITH_RESET_PREVIEW, "RequestGearUpgradeWithResetPreview",
		{upgradeGearID = upgradeGearID, isMax = isMax})


func sendGearUpgradeWithReset(upgradeGearID: int, isMax: bool) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE_WITH_RESET, "RequestGearUpgradeWithReset", {upgradeGearID = upgradeGearID, isMax = isMax})


func sendShopBuy(packID: int, amount: int) -> void:
	if not canSendCmd(ProtoCmd.ENDLESS_BOSS_SHOP_BUY):
		return
	onSendCmd(ProtoCmd.ENDLESS_BOSS_SHOP_BUY)
	_send(ProtoCmd.ENDLESS_BOSS_SHOP_BUY, "RequestShopBuy", {packID = packID, amount = amount})


func sendSkinSelect(skinIDs: Array, callback: Callable = Callable()) -> void:
	_responseSkinSelectCallback = callback
	_send(ProtoCmd.ENDLESS_BOSS_SKIN_SELECT, "RequestSkinSelect", {skinIDs = skinIDs})


func sendRequestOtherUserInfo(userID: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_OTHER_USER_INFO, "RequestOtherUserInfo", {userID = userID})


func sendPurchaseChangeGearType(gearType: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_PURCHASE_CHANGE_GEAR_TYPE, "RequestPurchaseChangeGearType", {gearType = gearType})


## prefetchShop off from the lobby (ShopModule keeps one shop-info callback)
func sendPaymentPurchaseInfoRequest(prefetchShop: bool = true) -> void:
	_prefetchShopOnPurchaseInfo = prefetchShop
	sendProtobuf(ProtoCmd.ENDLESS_BOSS_PURCHASE_INFO)


func sendPaymentPurchaseUseRequest(packID: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_PURCHASE_USE, "RequestPurchaseUse", {packID = packID})


func sendPaymentPurchaseChangeShopRequest(resourceID: int) -> void:
	_send(ProtoCmd.ENDLESS_BOSS_PURCHASE_CHANGE_SHOP, "RequestPurchaseChangeShop", {resourceID = resourceID})


func sendPaymentPurchaseBuyGemRequest() -> void:
	sendProtobuf(ProtoCmd.ENDLESS_BOSS_PURCHASE_BUY_GEM)


# ──────────────────────── Responses ────────────────────────

func onInfoResponse(response: Dictionary) -> void:
	var generalInfo: Dictionary = response.generalInfo
	_parseGeneralInfo(generalInfo)
	if _responseInfoCallback.is_valid():
		var cb := _responseInfoCallback
		_responseInfoCallback = Callable()
		cb.call()
	var layer = _layer()
	if layer:
		layer.onInfoResponse(response)
	var unlockFeature = generalInfo.get("unlockFeature")
	if unlockFeature:
		UnlockFeatureData.getInstance().addFeatureRequired(UnlockFeatureData.FEATURE_ID.ENDLESS_BOSS, unlockFeature.minLevel)
		UnlockFeatureData.getInstance().sortListLevelFeature()
	var tutorial = generalInfo.get("tutorial")
	if not tutorial:
		tutorial = {finished = false, steps = []}
	_data.setTutorialFinished(tutorial.finished)
	_data.setStepsFinished(Array(tutorial.steps))
	_fire(EndlessBossManager.EV_INFO)


func onEnterResponse(response: Dictionary) -> void:
	_parseGeneralInfo(response.generalInfo)
	var callback := _responseEnterCallback
	_responseEnterCallback = Callable()
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.ENDLESS_BOSS, callback)
	sendRankingInfoRequest(RT.RankingTypeEndlessBossMembership)
	sendRankingInfoRequest(RT.RankingTypeEndlessBossPower)
	sendPaymentPurchaseInfoRequest()
	_manager.finishStage(EndlessBossData.TutorialStage.UNLOCK)


## endless_boss.GeneralInfo
func _parseGeneralInfo(generalInfo: Dictionary) -> void:
	_data.setScenarioInfo(generalInfo.scenarioInfo)
	_data.setPlayInProgress(generalInfo.isPlayInProgress)
	_data.setStreakInfo(generalInfo.streakInfo)
	_inventory.parseProtoInventory(generalInfo.inventory)
	_inventory.parseProtoPlayer(generalInfo.player)
	_inventory.parseConstants(generalInfo.consts if generalInfo.get("consts") else {})
	_shop.parseProtoShop(generalInfo.shop)
	_payment.setRandomItemIdMap(generalInfo.randomPacks)
	_payment.setChestItemIdMap(generalInfo.chestPacks)


## a new play (stage config) or a play to continue (current stage info)
func onPlayEnterResponse(response: Dictionary) -> void:
	_manager.hideDisableScreen()
	var stageConfig = response.get("stageConfig")
	var currentStageInfo = response.get("currentStageInfo")
	if not stageConfig and not currentStageInfo:
		PopupManager.showPopupSomethingWentWrong(0)
		return
	var layer = _manager.getPlayLayer()
	if is_instance_valid(layer):
		layer.newGame()
	else:
		layer = _manager.showPlayLayer()
	if stageConfig:
		_applyStageConfig(stageConfig)
		layer.updateStageConfig(stageConfig)
	else:
		if currentStageInfo.get("stageConfig"):
			_applyStageConfig(currentStageInfo.stageConfig)
		layer.updateCurrentStageInfo(currentStageInfo)
	_data.setSecretKey(response.secretKey)
	_data.setRandomConfig(response.randomConfig)
	_inventory.parseProtoEnergyInfo(response.energyInfo)
	_manager.setPlayLayer(layer)
	var mainLayer = _layer()
	if mainLayer:
		mainLayer.updateEnergy()
	for ranking in _data.getAllRankingData():
		ranking.updateLastScore()
	_manager.finishStage(EndlessBossData.TutorialStage.PLAY_NOW_GUIDE)


static func _applyStageConfig(stageConfig: Dictionary) -> void:
	EndlessBossConfig.EBSkill.updateServerConfig(stageConfig.skills)
	EndlessBossConfig.EBOrb.updateOverflowSkillConfig(stageConfig.orbConfigs)
	EndlessBossConfig.EBOrbOverflowSkill.updateServerConfig(stageConfig.overflowSkillConfigs)


func onPlayStartResponse(_response: Dictionary) -> void:
	var playLayer = _manager.getPlayLayer()
	if is_instance_valid(playLayer):
		playLayer.startPlaying()


## debug only: no rollback (the server decides)
func onTimestampsResponse(response: Dictionary) -> void:
	if response.returnCode != ProtoEnum.endless_boss.ReturnCode.Success:
		print(LOG_TAG, " onTimestampsResponse FAIL ", response.lastTimestamp, " ", response.lastActionID, " ",
			response.returnCode, " ", response.get("actionDetail", ""))
		return
	_data.addRandomConfig(response.randomConfig)


func onPlayResultResponse(response: Dictionary) -> void:
	# the map / loop / previous milestone just played, cached BEFORE setScenarioInfo overwrites them (no other
	# response touches the scenario between 2 play results)
	var wonMap := _data.getAscensionMap()
	var wonLoop := _data.getAscensionLoop()
	var wonPrevMilestone := _data.getPrevMilestoneMap()
	_data.setPlayInProgress(false)
	_data.setLastPlayResultType(response.resultType)
	_data.setScenarioInfo(response.scenarioInfo)
	_data.setStreakInfo(response.streakInfo)
	_inventory.setPearl(float(response.pearl))
	_inventory.setFlame(float(response.flame))
	_inventory.parseProtoEnergyInfo(response.energyInfo)
	_inventory.setPlayResultRewards(ItemGiftData.createFromDataGifts(response.rewards))
	_onAscensionMilestoneGranted(response, wonMap, wonLoop, wonPrevMilestone)
	var P := ProtoEnum.endless_boss.PlayResultType
	var resultType := int(response.get("resultType", 0))
	if resultType == P.PlayResultTypeLose or resultType == P.PlayResultTypeTimeRunOut:
		_manager.requestOffer()  # the server issues the boss offer on these 2 results
	var playLayer = _manager.getPlayLayer()
	if is_instance_valid(playLayer):
		playLayer.onPlayResultResponse(response)


## the milestone queued and its blind boxes sent to open AT ONCE ("Continue" plays several maps; Home replays them
## only once the play layer exits, too late to open them then)
func _onAscensionMilestoneGranted(response: Dictionary, map: int, loop: int, prevMilestone: int) -> void:
	var rewards := ItemGiftData.createFromDataGifts(response.get("ascensionMilestoneRewards", []))
	if rewards.is_empty():
		return
	const SkinPearlProgress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
	SkinPearlProgress.reward_activity("boss_milestone", ["%d/%d" % [loop, map]])
	var milestone := _data.addAscensionMilestone(map, loop, rewards, prevMilestone)
	for box in milestone.blindBoxes:
		BlindBoxManager.getInstance().getNetwork().sendOpenBlindBox(box.boxId, 1)


func onErrorResponse(response: Dictionary) -> void:
	print(LOG_TAG, " error cmd ", response.cmdId, " ", response.error)
	# the upgrade-with-reset popup waits on the preview callback: free it
	if response.cmdId in [ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE_WITH_RESET_PREVIEW, ProtoCmd.ENDLESS_BOSS_GEAR_UPGRADE_WITH_RESET]:
		var pending := _responseGearUpgradeWithResetPreviewCallback
		_responseGearUpgradeWithResetPreviewCallback = Callable()
		if pending.is_valid():
			pending.call(null)
	var layer = _layer()
	match int(response.cmdId):
		ProtoCmd.ENDLESS_BOSS_PLAY_ENTER:
			_manager.hideDisableScreen()
			if layer:
				layer.setEnabledNoTouching(false)
			if response.error == ProtoEnum.endless_boss.ReturnCode.FailNotEnough:
				_manager.showNotEnoughEnergyPopup()
			else:
				PopupManager.showPopupSomethingWentWrong(response.error)
		ProtoCmd.ENDLESS_BOSS_SHOP_BUY:
			resetCmd(ProtoCmd.ENDLESS_BOSS_SHOP_BUY)
			if response.error == ProtoEnum.endless_boss.ReturnCode.FailNotEnough:
				PopupManager.showPopupOutOfGem()
	if layer:
		layer.onErrorResponse(response)


func onGearSelectResponse(response: Dictionary) -> void:
	_inventory.addSelectedGear(response.gearID)
	var layer = _layer()
	if layer:
		layer.onGearSelectResponse(response)


func onGearDeselectResponse(response: Dictionary) -> void:
	_inventory.removeSelectedGear(response.type)
	var layer = _layer()
	if layer:
		layer.onGearDeselectResponse(response)


func onGearUpgradeResponse(response: Dictionary) -> void:
	_inventory.setPearl(float(response.pearl))
	_inventory.updateProtoGear(response.gear)
	var layer = _layer()
	if layer:
		layer.onGearUpgrade(response.gear)


func onGearMaxUpgradeResponse(response: Dictionary) -> void:
	onGearUpgradeResponse(response)


func onGearEvolveResponse(response: Dictionary) -> void:
	_inventory.parseProtoEvolve(response)
	var layer = _layer()
	if layer:
		layer.onGearEvolve(response)


func onGearQuickEvolvePreviewResponse(response: Dictionary) -> void:
	_inventory.parseProtoQuickEvolvePreview(response)
	var layer = _layer()
	if layer:
		layer.onGearQuickEvolvePreview()


func onGearQuickEvolveResponse(response: Dictionary) -> void:
	_inventory.parseProtoQuickEvolve(response)
	var layer = _layer()
	if layer:
		layer.onGearQuickEvolve(response)


func onGearPreviewResponse(response: Dictionary) -> void:
	_inventory.parseProtoGearPreview(response)
	if _manager.getOffer():
		EventBus.dispatchCustomEvent(EndlessBossManager.OFFER_UPDATED_EVENT)
	var layer = _layer()
	if layer:
		layer.onGearPreview(response)


func onGearResetResponse(response: Dictionary) -> void:
	_inventory.setPearl(float(response.pearl))
	_inventory.updateProtoGear(response.gear)
	var layer = _layer()
	if layer:
		layer.onGearReset(response)


func onGearUpgradeWithResetPreviewResponse(response: Dictionary) -> void:
	var callback := _responseGearUpgradeWithResetPreviewCallback
	_responseGearUpgradeWithResetPreviewCallback = Callable()
	if callback.is_valid():
		callback.call(response)


func onGearUpgradeWithResetResponse(response: Dictionary) -> void:
	_inventory.parseProtoGearUpgradeWithReset(response)
	var layer = _layer()
	if layer:
		layer.onGearUpgradeWithReset(response)


## the energy pack refreshes the profile (gems); other rewards go to the inventory (refreshed from the server)
func onShopBuyResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.ENDLESS_BOSS_SHOP_BUY)
	var packID: int = response.packID
	_inventory.parseProtoInventory(response.inventory)
	_shop.increaseTodayBuyCount(packID, int(response.amount))
	if _shop.isBuyEnergyPack(packID):
		LobbyModule.getInstance().sendUpdateProfileUserInfo()
	else:
		var hasNormal: bool = response.rewards.any(func(r): return not EndlessBossUtils.isEndlessBossItem(r.itemId))
		if hasNormal:  # game.userData.addItemsToInventory
			LobbyModule.getInstance().sendUpdateInventory()
	var layer = _layer()
	if layer:
		layer.onShopBuy(response)


func onRankingInfoResponse(response: Dictionary) -> void:
	var rankingType: int = response.type
	var dataRanking := _data.getRankingData(rankingType)
	if not dataRanking:
		var ranking := _data.addRankingData(rankingType)
		if ranking:
			ranking.setHasCurrentTable(response.hasCurrentTable)
			ranking.setHasReward(response.hasReward)
			if ranking.hasCurrentTable():
				sendRequestRankingTable(rankingType)
	else:
		if not dataRanking.hasCurrentTable() and response.hasCurrentTable:
			sendRequestRankingTable(rankingType)
		dataRanking.setHasCurrentTable(response.hasCurrentTable)
		dataRanking.setHasReward(response.hasReward)
	_fire(CustomEvent.ENDLESS_BOSS_RANKING_INFO, false)


func onRankingTableResponse(response: Dictionary) -> void:
	rankingTableResponse(response)
	var ranking := _data.getRankingData(response.type)
	if ranking and not ranking.hasCurrentTable():
		sendRankingInfoRequest(response.type)
	_fire(CustomEvent.ENDLESS_BOSS_RANKING_TABLE, false)


## endless_boss.ResponseRankingTable: users by score (earlier update first on ties), rewards per rank
func rankingTableResponse(response) -> void:
	if not response:
		return
	var rewardsByRank := {}
	for rewardInfo in response.rewards:
		var rewards := RewardItemData.createFromProtoObjectArr(rewardInfo.rewards)
		for i in range(int(rewardInfo.rankFrom), int(rewardInfo.rankTo) + 1):
			rewardsByRank[i] = rewards
	var users: Array = response.users.duplicate()
	users.sort_custom(func(a, b):
		if a.score != b.score:
			return a.score > b.score
		return a.lastUpdated < b.lastUpdated)
	var list := []
	for i in users.size():
		var userData := UserRankingData.createFromProtoObj(users[i])
		userData.setRank(i + 1)
		userData.setRewards(rewardsByRank.get(i + 1, []))
		list.append(userData)
	var ranking := _data.getRankingData(response.type)
	if not ranking:
		return
	ranking.setRankingUsers(list)
	ranking.setGroupId(response.groupID)
	ranking.setEXP(float(response.timeEnd))
	ranking.setMinUserRanking(response.minUser)


func onRankingClaimResponse(response: Dictionary) -> void:
	if response.returnCode != 1:
		return
	rankingTableResponse(response.table)
	_inventory.setPearl(float(response.pearl))
	_inventory.setFlame(float(response.flame))
	_fire(CustomEvent.ENDLESS_BOSS_RANKING_CLAIM, response)
	var rankingData := _data.getRankingData(response.type)
	if rankingData:
		rankingData.setHasReward(false)
		rankingData.resetLastScore()


func onTutorialUpdateResponse(response: Dictionary) -> void:
	_manager.responseUpdate(response.step, RewardItemData.createFromProtoObjectArr(response.gifts))


func onSkinSelectResponse(response: Dictionary) -> void:
	_inventory.parseSelectedSkins(response.skinIDs)
	if _responseSkinSelectCallback.is_valid():
		var cb := _responseSkinSelectCallback
		_responseSkinSelectCallback = Callable()
		cb.call()


## the forge pay channels / packs (SHOP_ENDLESS_BOSS shop info, EndlessBossPaymentData.checkShopResponse) asked
## right after, unless asked from the lobby (prefetchShop false: ShopModule keeps one shop info callback slot)
func onPaymentInfoResponse(response: Dictionary) -> void:
	_payment.updateFromResponse(response)
	if _prefetchShopOnPurchaseInfo:
		ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS)
	_fire(CustomEvent.ENDLESS_BOSS_PAYMENT_REFRESH_REDDOT)


## non boss items: game.userData.addItemToInventory (refreshed from the server here)
func onPurchaseUseResponse(response: Dictionary) -> void:
	_inventory.parseProtoInventory(response.inventory)
	_payment.onPurchaseUseResponse(response)
	var itemRewards := RewardItemData.createFromProtoObjectArr(response.gifts)
	if itemRewards.any(func(i): return not EndlessBossUtils.isEndlessBossItem(i.getID())):
		LobbyModule.getInstance().sendUpdateInventory()
	var layer = _layer()
	if layer:
		layer.onPurchaseUse(response)
	_fire(CustomEvent.ENDLESS_BOSS_PAYMENT_PURCHASE_USE, response)
	_fire(CustomEvent.ENDLESS_BOSS_PAYMENT_REFRESH_REDDOT)


func onPaymentBuyResponse(response: Dictionary) -> void:
	_payment.onPaymentBuyResponse(response)
	_fire(CustomEvent.ENDLESS_BOSS_PAYMENT_PURCHASE_BUY, response)
	_fire(CustomEvent.ENDLESS_BOSS_PAYMENT_REFRESH_REDDOT)


func onPaymentChangeShopResponse(response: Dictionary) -> void:
	_payment.onPaymentChangeShopResponse(response)
	_fire(CustomEvent.ENDLESS_BOSS_PAYMENT_CHANGE_SHOP, response)


func onResponseOtherUserInfo(response: Dictionary) -> void:
	_data.addOtherUserInfo(EndlessBossOtherUserInfo.createFromProto(response.get("info")))
	_fire(CustomEvent.ENDLESS_BOSS_RANKING_USER_INFO)


func onPurchaseChangeGearType(response: Dictionary) -> void:
	_payment.setChosenGear(response.chosenGearType)
	var paymentLayer = _manager.getPaymentLayer()
	if is_instance_valid(paymentLayer):
		paymentLayer.syncChosenGear()
