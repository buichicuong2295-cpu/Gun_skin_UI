## Event33Manager — ported from src/game/event/event33/Event33Manager.js (+ network/Event33NetworkHandler.js as the
## inner Network). Wheel event: Event33Popup (the gift wheel x the multiplier wheel), the grand prize milestones.
## ResourceDownloader / LoaderJS groups: everything ships with the build.
## TODO(GĐ3): PopupRuleManager.popupPayForToken (out of token "buy more").
class_name Event33Manager
extends RootEventManager

const LOG_TAG := "[Event33Manager]"
const POPUP_NAME := "Event33Popup"

static var _instance: Event33Manager = null

var _milestonePopup: Node = null


static func getInstance() -> Event33Manager:
	if _instance == null:
		_instance = Event33Manager.new()
	return _instance


func _init() -> void:
	_data = Event33Data.new()
	_network = Network.new()
	_network._manager = self
	InboxRewardLayer.addEventDelegateProvider(getPopup)


func clearLogin() -> void:
	_data.clearLogin()


func getData() -> Event33Data: return _data
func getNetwork() -> Network: return _network


func goToEvent() -> void:
	_network.sendEnterRequest()


## added once to the running scene, fades in
func showPopup() -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node(POPUP_NAME):
		return
	var popup := Event33Popup.new()
	popup.name = POPUP_NAME
	popup.modulate.a = 0
	parent.add_child(popup)
	popup.create_tween().tween_property(popup, "modulate:a", 1.0, 0.2)


## PopupManager.showPopupOutOfFreemodeEventToken("") with the event 33 token
func showPopupOutOfToken() -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node("PopupOutOfFreemodeEventToken"):
		return
	var popup := PopupConfirmWithEmo.new()
	popup.name = "PopupOutOfFreemodeEventToken"
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setMessage(Localization.text("txt_notify_not_enough_token").replace("@token@", Localization.text("")))
	popup.setStringYes(Localization.text("TXT_BUY_MORE"))
	popup.setStringNo(Localization.text("TXT_SHOOT_FISH"))
	popup.setNoFunc(func(): RoomModule.getInstance().checkGoToFreemode())
	popup.setEmo("event33_token.png")
	if popup.imageEmo:  # getEmoObject().setScale(1.4)
		popup.imageEmo.scale = Vector2(1.4, 1.4)
	popup.setYesFunc(func(): PopupManager.showPopupUnavailable())  # TODO(GĐ3): PopupRuleManager.popupPayForToken()


## true (and the popup shown) when the token is under the mode's cost
func checkNotEnoughToken(modeId: int) -> bool:
	var modeInfo = getData().getModeInfo(modeId)
	if modeInfo and getData().getToken() < float(modeInfo.get("cost", 0)):
		showPopupOutOfToken()
		return true
	return false


func showMilestonesPopup() -> void:
	var scene := PopupManager.getParentForPopup()
	var popupName := "milestone_popup"
	if scene == null or scene.has_node(popupName):
		return
	var layer := Event33Views.MilestonePopup.new()
	layer.name = popupName
	layer.z_index = 100
	scene.add_child(layer)
	layer.show_popup()


func getMilestonePopup() -> Node:
	return _milestonePopup if is_instance_valid(_milestonePopup) else null


func setMilestonePopup(popup: Node) -> void:
	_milestonePopup = popup


func refreshReddot() -> void:
	var icon = EventManager.getInstance().getEventIcon(EventConstant.EVENT_ID.EVENT_33)
	if icon:
		icon.setRedDotVisible(getData().hasReddot())
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_ALL)


# ──────────────────────── Event33NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[Event33NetworkHandler]"
	var _manager: Event33Manager = null

	func _init() -> void:
		for cmd in [ProtoCmd.EVENT_33_INFO, ProtoCmd.EVENT_33_ENTER, ProtoCmd.EVENT_33_TURN, ProtoCmd.EVENT_33_CHANGE_GIFT]:
			_cmdFlag[cmd] = false

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("event33." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.EVENT_33_INFO:
				onInfoResponse(_decode("ResponseInfo", data))
			ProtoCmd.EVENT_33_ENTER:
				onEnterResponse(_decode("ResponseEnter", data))
			ProtoCmd.EVENT_33_TURN:
				onTurnResponse(_decode("ResponseTurn", data))
			ProtoCmd.EVENT_33_CHANGE_GIFT:
				onChangeGiftResponse(_decode("ResponseChangeGift", data))
			_:
				return false
		return true

	# ── requests ──

	func sendInfoRequest() -> void:
		if not canSendCmd(ProtoCmd.EVENT_33_INFO):
			return
		sendProtobuf(ProtoCmd.EVENT_33_INFO)
		onSendCmd(ProtoCmd.EVENT_33_INFO)

	func sendEnterRequest() -> void:
		if not canSendCmd(ProtoCmd.EVENT_33_ENTER):
			return
		sendProtobuf(ProtoCmd.EVENT_33_ENTER)
		onSendCmd(ProtoCmd.EVENT_33_ENTER)

	## turnCount -1: quick play (every token)
	func sendTurnRequest(modeId: int, turnCount: int = -1) -> void:
		if not canSendCmd(ProtoCmd.EVENT_33_TURN):
			return
		if _manager.checkNotEnoughToken(modeId):
			return
		sendProtobuf(ProtoCmd.EVENT_33_TURN, Proto.encode("event33.RequestTurn", {"modeId": modeId, "turnCount": turnCount}))
		onSendCmd(ProtoCmd.EVENT_33_TURN)

	func sendChangeGift(wheelItemId: int, newItemId: int) -> void:
		if not canSendCmd(ProtoCmd.EVENT_33_CHANGE_GIFT):
			return
		sendProtobuf(ProtoCmd.EVENT_33_CHANGE_GIFT, Proto.encode("event33.RequestChangeGift",
			{"wheelItemId": wheelItemId, "itemId": newItemId}))
		onSendCmd(ProtoCmd.EVENT_33_CHANGE_GIFT)

	# ── responses ──

	static func updateContentInfo(data: Event33Data, contentInfo: Dictionary) -> void:
		data.setWheelGifts(contentInfo.get("wheelGifts", []))
		data.setWheelMultiples(contentInfo.get("wheelMultiples", []))
		data.setCurrentModeId(int(contentInfo.get("currentModeId", 0)))
		data.setModeInfos(contentInfo.get("modeInfos", []))
		data.setGrandPrizeData(Event33Data.grandPrizeFromProtobuf(contentInfo.get("grandPrizeInfo", {})))

	func onInfoResponse(response: Dictionary) -> void:
		resetCmd(ProtoCmd.EVENT_33_INFO)
		var data := _manager.getData()
		data.setEnabled(true)
		data.setEXP(float(response.get("endTime", 0)))
		data.setToken(float(response.get("token", 0)))
		data.setUnitPrice(float(response.get("unitPrice", 0)))
		updateContentInfo(data, response.get("contentInfo", {}))
		# freemode collect milestone
		var accumulations: Array = response.get("accumulations", [])
		FreemodeData.getInstance().addMilestone(ItemConstants.ITEM_ID.EVENT_33_TOKEN, accumulations, float(response.get("endTime", 0)))
		if RoomScene.instance and RoomScene.instance.has_method("addItemCollectMilestones"):
			RoomScene.instance.addItemCollectMilestones(ItemConstants.ITEM_ID.EVENT_33_TOKEN, accumulations)

	func onEnterResponse(response: Dictionary) -> void:
		resetCmd(ProtoCmd.EVENT_33_ENTER)
		var data := _manager.getData()
		data.setToken(float(response.get("token", 0)))
		updateContentInfo(data, response.get("contentInfo", {}))
		_manager.showPopup()

	## 3+ turns: quick play (frenzy, then the claim layer); otherwise the turns spin one after another
	func onTurnResponse(response: Dictionary) -> void:
		var data := _manager.getData()
		var popup = _manager.getPopup()
		var token := float(response.get("token", 0))
		var spentToken := data.getToken() - token
		var resultCode := int(response.get("resultCode", 0))
		if resultCode != 1:
			resetCmd(ProtoCmd.EVENT_33_TURN)
			PopupManager.showPopupSomethingWentWrong(resultCode)
			return
		data.setToken(token)
		var turnResults: Array = response.get("turnResults", [])
		var turnCount := turnResults.size() if turnResults.size() > 0 else 1
		var rewards := ItemGiftData.createFromDataGifts(response.get("rewards", []))
		var subTokenAmount := Event33Data.getSubTokenAmount(rewards)
		var isQuickPlay := turnCount >= 3
		if not popup:
			resetCmd(ProtoCmd.EVENT_33_TURN)
			return
		popup.spentToken(spentToken)
		popup.setToken(token)
		if isQuickPlay:
			popup.playQuickPlayFrenzy({"totalDuration": 5.0, "rewardAt": 4.0}, func():
				var milestoneGift := data.getMilestoneEarnGift(subTokenAmount)
				var gifts := EventRewardUtils.convertEventGiftDataToRewardItemData(rewards + milestoneGift)
				RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(gifts))
				data.addMilestoneScore(subTokenAmount)
				if is_instance_valid(popup):
					popup.updateInfo()
					popup.updateGrandPrizeProgress()
				resetCmd(ProtoCmd.EVENT_33_TURN))
		else:
			popup.onSpin(turnResults, func():
				onAllTurnsCompleted(response, rewards)
				resetCmd(ProtoCmd.EVENT_33_TURN), {"speedScale": turnCount})
		if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
			LobbyModule.getInstance().call("sendUpdateProfileUserInfo")

	## after the last spin and its reward flight
	func onAllTurnsCompleted(_response: Dictionary, rewards: Array) -> void:
		var subTokenAmount := Event33Data.getSubTokenAmount(rewards)
		var popup = _manager.getPopup()
		if popup:
			if subTokenAmount > 0:
				popup.earnScore(subTokenAmount)
			popup.updateInfo()
			popup.updateGrandPrizeProgress()

	func onChangeGiftResponse(response: Dictionary) -> void:
		resetCmd(ProtoCmd.EVENT_33_CHANGE_GIFT)
		var resultCode := int(response.get("resultCode", 0))
		if resultCode == 1:
			var popup = _manager.getPopup()
			if popup:
				popup.onChangeGift(int(response.get("wheelItemId", 0)), int(response.get("itemId", 0)))
		else:
			PopupManager.showPopupSomethingWentWrong(resultCode)  # failed('TXT_SOMETHING_WENT_WRONG', code)
