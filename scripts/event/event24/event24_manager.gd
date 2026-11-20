## Event24Manager — ported from src/game/event/event24/Event24Manager.js (+ network/Event24NetworkHandler.js as the
## inner Network, FlatBuffers ica.protocol.event24).
## TODO(GĐ3): MemberShip refresh after a membership card reward.
class_name Event24Manager
extends RefCounted

static var _instance: Event24Manager = null

var _layer: Node = null
var _data := Event24Data.new()
var _network := Network.new()
var _ignoreRefreshUIOnInfoResponse := false
var _refreshGen := 0


static func getInstance() -> Event24Manager:
	if _instance == null:
		_instance = Event24Manager.new()
	return _instance


func getLayer() -> Node: return _layer if is_instance_valid(_layer) else null
func setLayer(v: Node) -> void: _layer = v
func getData() -> Event24Data: return _data
func getNetworkHandler() -> Network: return _network


func showPopup() -> Node:
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var layer = parent.get_node_or_null("Event24Popup")
	if not layer:
		layer = Event24Popup.new()
		layer.name = "Event24Popup"
		parent.add_child(layer)
	layer.show_popup()
	return layer


func resetOnLogin() -> void:
	_data.clearLogin()


## flat event24.ResponseEvent24Info
func onEventInfo(r: Dictionary) -> void:
	_data.setEnabled(true)
	_data.setIsUnlockedPass(bool(r.get("isUnlockedPass", false)))
	_data.setEXP(float(r.get("timeEnd", 0)))
	var actions := []
	for q in r.get("quests", []):
		actions.append(Event24Data.Action.createFromFlatObject(q))
	_data.setActions(actions)
	var milestones := []
	for m in r.get("milestones", []):
		milestones.append(Event24Data.Milestone.createFromFlatObject(m))
	_data.setMilestones(milestones)
	_data.setCurrentActionPoint(float(r.get("currentActionPoint", 0)))
	_data.setClaimedMilestoneId(Event24Data.MILESTONE_TYPE.Free, int(r.get("receivedMilestoneFree", 0)))
	_data.setClaimedMilestoneId(Event24Data.MILESTONE_TYPE.Pass, int(r.get("receivedMilestonePass", 0)))
	_data.setUnlockPrice(float(r.get("priceUnlockPass", 0)))
	_data.updateMilestoneState()
	var layer = getLayer()
	if not _ignoreRefreshUIOnInfoResponse and layer:
		layer.refreshUI()
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_24)


func sendUpdateInfo(ignoreRefreshUI: bool = false) -> void:
	if not _data.isAvailable():
		return
	_ignoreRefreshUIOnInfoResponse = ignoreRefreshUI
	_network.sendInfoRequest()


## flat event24.ResponseEvent24ClaimMS {msType, msReceivedId (an id, not an index), rewards}
func claimMilestone(r: Dictionary) -> void:
	var milestoneType := int(r.get("msType", 0))
	var claimedMilestoneId := int(r.get("msReceivedId", 0))
	var rewards := EventRewardUtils.collapseGifts(RewardItemData.createFromProtoObjectArr(r.get("rewards", [])))
	LobbyModule.getInstance().addItemsToInventory(rewards)
	_data.claimMilestone(milestoneType, claimedMilestoneId)
	var layer = getLayer()
	if layer:
		layer.claimMilestone(milestoneType, claimedMilestoneId, rewards)
	refreshReddot()


## flat event24.ResponseEvent24ClaimQuest {questMS, actionPoint}; questId < 0: claim all
func claimQuest(r: Dictionary, questId: int) -> void:
	var questMilestones: Array = r.get("questMS", [])
	if questMilestones.is_empty():
		onClaimFail()
		return
	var action_point := float(r.get("actionPoint", 0))
	var previous_action_point := _data.getCurrentActionPoint()
	_data.setCurrentActionPoint(action_point)
	_data.updateMilestoneState()
	if action_point > previous_action_point:
		const SkinPearlProgress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
		var claims: Array = []
		for index in questMilestones.size():
			if int(questMilestones[index].get("status", 0)) == Event24Data.STATUS.Done:
				claims.append("%d/%s/%d" % [int(_data.getEXP()), str(action_point), index])
		SkinPearlProgress.reward_activity("event24_quest", claims)
	var gifts := []
	for m in questMilestones:
		gifts.append(RewardItemData.createWithData(ItemConstants.ITEM_ID.GOLD, float(m.get("gold", 0))))
		gifts.append(RewardItemData.createWithData(ItemConstants.ITEM_ID.EVENT24_ACTION_POINT, float(m.get("actionPoint", 0))))
	var finalGifts := EventRewardUtils.collapseGifts(gifts)
	LobbyModule.getInstance().addItemsToInventory(finalGifts)
	if questId > 0:
		if int(questMilestones[0].get("status", 0)) != Event24Data.STATUS.Done:
			onClaimFail()
			return
		_data.claimAction(questId)
		var layer = getLayer()
		if layer:
			layer.claimAction(questId, finalGifts)
	else:
		_data.claimAllAction()
		var layer = getLayer()
		if layer:
			layer.claimAll(finalGifts)
	refreshReddot()


func onClaimFail() -> void:
	PopupManager.alert(Localization.text("TXT_SOMETHING_WENT_WRONG"))  # PopupManager.failed


## flat event24.ResponseEvent24Update {questId, newValue}: notify, then a debounced info refresh
func onUpdateResponse(r: Dictionary) -> void:
	EventActionUtils.notifyAccumulateComplete(int(r.get("questId", 0)), float(r.get("newValue", 0)), "TXT_EVENT24")
	_refreshGen += 1
	var gen := _refreshGen
	Engine.get_main_loop().create_timer(0.1).timeout.connect(func():
		if gen == _refreshGen:
			sendUpdateInfo())


func refreshReddot() -> void:
	var icon = EventManager.getInstance().getEventIcon(EventConstant.EVENT_ID.EVENT_24)
	if icon:
		icon.setRedDotVisible(_data.hasReddot())
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_ALL)


func onActivePassResponse(r: Dictionary) -> void:
	if not bool(r.get("isUnlockedPass", false)):
		return
	_data.setIsUnlockedPass(true, true)
	showPopupUnlock()


## the "pass unlocked" popup; on close its ticket flies to the event popup's pass (or the lobby icon)
func showPopupUnlock() -> void:
	var popup := Event24Popups.UnlockPassPopup.new()
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	parent.add_child(popup)
	popup.show_popup()
	popup.setCloseCallback(func():
		var callback2 := Callable()
		var target: Node = null
		var host: Node = null
		var eventPopup = getLayer()
		if eventPopup:
			target = eventPopup.getLayoutPass()
			host = eventPopup
			callback2 = func(): sendUpdateInfo()
		else:
			var icon = EventManager.getInstance().getEventIcon(EventConstant.EVENT_ID.EVENT_24)
			if icon:
				target = icon
				host = icon.get_tree().current_scene
				callback2 = refreshReddot
		if not target or not host:
			return
		var img: Control = popup.getImgPass()
		img.reparent(host, true)
		var dest := GameUtils.toLocal(host, GameUtils.getWorldPosition(target)) - img.pivot_offset
		var t := img.create_tween()
		t.tween_interval(0.3)
		t.tween_property(img, "position:y", img.position.y - 25, 0.3)
		t.tween_property(img, "position", dest, 0.4)
		t.parallel().tween_property(img, "scale", Vector2(0.8, 0.8), 0.4)
		t.tween_callback(func():
			if callback2.is_valid():
				callback2.call())
		t.tween_callback(img.queue_free))


# ──────────────────────── Event24NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[Event24NetworkHandler]"
	var _waitingQuestId := 0

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return FlatBuf.decode("event24." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		var m := Event24Manager.getInstance()
		match id:
			PacketId.EVENT24_INFO:
				m.onEventInfo(_decode("ResponseEvent24Info", data))
			PacketId.EVENT24_CLAIM_MS:
				m.claimMilestone(_decode("ResponseEvent24ClaimMS", data))
			PacketId.EVENT24_CLAIM_QUEST:
				var questId := _waitingQuestId
				_waitingQuestId = 0
				m.claimQuest(_decode("ResponseEvent24ClaimQuest", data), questId)
			PacketId.EVENT24_UPDATE:
				m.onUpdateResponse(_decode("ResponseEvent24Update", data))
			PacketId.EVENT24_PASS_ACTIVE:
				m.onActivePassResponse(_decode("ResponseEvent24NotifyPassActive", data))
			_:
				return false
		return true

	func sendInfoRequest() -> void:
		sendFlat(PacketId.EVENT24_INFO)

	## questId -1 = claim every finished action
	func sendClaimActionRequest(questId: int) -> void:
		addTimeout(PacketId.EVENT24_CLAIM_QUEST, func(): _waitingQuestId = 0, 3000)
		if _waitingQuestId != 0:
			return
		_waitingQuestId = questId
		sendFlat(PacketId.EVENT24_CLAIM_QUEST, FlatBuf.encode("event24.RequestEvent24ClaimQuest", {"questId": questId}))

	func sendClaimMilestoneRequest(msType: int) -> void:
		sendFlat(PacketId.EVENT24_CLAIM_MS, FlatBuf.encode("event24.RequestEvent24ClaimMS", {"msType": msType}))
