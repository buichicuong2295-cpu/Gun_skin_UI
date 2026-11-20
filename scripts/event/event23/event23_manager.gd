## Event23Manager — ported from src/game/event/event23/Event23Manager.js (+ network/Event23NetworkHandler.js as the
## inner Network, FlatBuffers ica.protocol.event23). Daily quests: claim one quest, a milestone, or everything.
class_name Event23Manager
extends RefCounted

const POPUP_NAME := "Event23Popup"  # CONSTANTS.NODE_NAME.EVENT23_POPUP

static var _instance: Event23Manager = null

var _layer: Node = null
var _data := Event23Data.new()
var _network := Network.new()


static func getInstance() -> Event23Manager:
	if _instance == null:
		_instance = Event23Manager.new()
	return _instance


func getLayer() -> Node: return _layer if is_instance_valid(_layer) else null
func setLayer(v: Node) -> void: _layer = v
func getData() -> Event23Data: return _data
func getNetworkHandler() -> Network: return _network


## the popup is kept (setKeepOnHide): shown again on the current day
func showPopup() -> Node:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var layer = parent.get_node_or_null(POPUP_NAME)
	if not layer:
		layer = Event23Popup.new()
		layer.name = POPUP_NAME
		parent.add_child(layer)
	layer.resetSelectedDay()
	layer.show_popup()
	return layer


## flat event23.ResponseEvent23Info
func onEventInfo(r: Dictionary) -> void:
	_data.setEnabled(true)
	_data.setEXP(float(r.get("timeEnd", 0)))
	var actions := []
	for q in r.get("dailyQuests", []):
		actions.append(Event23Data.Action.createFromFlatObject(q))
	_data.setActions(actions)
	_data.setCurrentDayIndex(int(r.get("currentDay", 0)) - Event23Data.NORMALIZE_DAY_INDEX)
	var milestones := []
	for m in r.get("milestones", []):
		milestones.append(Event23Data.Milestone.createFromFlatObject(m))
	_data.setMilestones(milestones)
	_data.setCurrentActionPoint(float(r.get("currentActionPoint", 0)))
	_data.setClaimedMilestoneIndex(int(r.get("receivedMilestone", 0)) - Event23Data.NORMALIZE_DAY_INDEX)
	_data.updateMilestoneState()
	var layer = getLayer()
	if layer:
		layer.refreshUI()
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_23)


## flat event23.ResponseEvent23Claim {type, questClaim: [{id, day, result, gifts}], actionPoint}
func onClaimResponse(r: Dictionary) -> void:
	var claimType := int(r.get("type", 0))
	var tmpQuests: Array = r.get("questClaim", [])
	var newActionPoint := float(r.get("actionPoint", 0))
	if tmpQuests.is_empty():
		onClaimFail()
		return
	var claimInfo: Dictionary = tmpQuests[0]
	var claimId := int(claimInfo.get("id", 0))  # the action id or the milestone id, by type
	var dayIndex := int(claimInfo.get("day", 0)) - Event23Data.NORMALIZE_DAY_INDEX  # (quest claims only)
	if int(claimInfo.get("result", 0)) != Event23Data.QUEST_STATUS.Done:
		onClaimFail()
		return
	var gifts := []
	for q in tmpQuests:
		gifts.append_array(RewardItemData.createFromFlatObjectArr(q.get("gifts", [])))
	gifts = EventRewardUtils.collapseGifts(gifts)  # ItemUtils.mergeItems
	_data.updateActionPoint(newActionPoint)
	if claimType in [Event23Data.CLAIM_TYPE.Quest, Event23Data.CLAIM_TYPE.All]:
		const SkinPearlProgress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
		var claims: Array = []
		for quest in tmpQuests:
			if int(quest.get("result", 0)) == Event23Data.QUEST_STATUS.Done:
				claims.append("%d/%d/%d" % [int(_data.getEXP()), int(quest.get("day", 0)), int(quest.get("id", 0))])
		SkinPearlProgress.reward_activity("event23_quest", claims)
	match claimType:
		Event23Data.CLAIM_TYPE.Quest:
			var quest := _data.claimAction(claimId, dayIndex)
			if quest and gifts.size() == 1:
				gifts.append(RewardItemData.createWithData(ItemConstants.ITEM_ID.EVENT_ACTION_POINT, quest.getActionPointReward()))
		Event23Data.CLAIM_TYPE.Milestone:
			_data.claimMilestone(claimId - 1)
		Event23Data.CLAIM_TYPE.All:
			_data.claimAllAction()
	LobbyModule.getInstance().addItemsToInventory(gifts)
	var layer = getLayer()
	if layer:
		match claimType:
			Event23Data.CLAIM_TYPE.Quest:
				layer.claimAction(claimId, dayIndex, gifts)
			Event23Data.CLAIM_TYPE.Milestone:
				layer.claimMilestone(gifts)
			Event23Data.CLAIM_TYPE.All:
				layer.claimAll(gifts)
				var popup := InboxRewardLayer.showLayer(gifts)
				if popup:
					popup.z_index = 100
		layer.updateMilestone(_data)
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_23)


func onClaimFail() -> void:
	PopupManager.alert(Localization.text("TXT_SOMETHING_WENT_WRONG"))  # PopupManager.failed


func sendUpdateInfo() -> void:
	if _data.isAvailable():
		_network.sendInfoRequest()


## flat event23.ResponseEvent23Update {questId, newValue}: the notification, then a fresh info
func onUpdateResponse(r: Dictionary) -> void:
	EventActionUtils.notifyAccumulateComplete(int(r.get("questId", 0)), float(r.get("newValue", 0)))
	sendUpdateInfo()
	var layer = getLayer()
	if layer:
		layer.refreshUI()


func resetOnLogin() -> void:
	_data.clearLogin()


# ──────────────────────── Event23NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[Event23NetworkHandler]"

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return FlatBuf.decode("event23." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		var m := Event23Manager.getInstance()
		match id:
			PacketId.EVENT23_INFO:
				m.onEventInfo(_decode("ResponseEvent23Info", data))
			PacketId.EVENT23_CLAIM:
				m.onClaimResponse(_decode("ResponseEvent23Claim", data))
			PacketId.EVENT23_UPDATE:
				m.onUpdateResponse(_decode("ResponseEvent23Update", data))
			_:
				return false
		return true

	## dayIdx 0-based (sent + 1); the milestone / all claims send the defaults (-1)
	func sendClaimRequest(type: int, questId: int = -1, dayIdx: int = -2) -> void:
		var day := dayIdx + Event23Data.NORMALIZE_DAY_INDEX
		sendFlat(PacketId.EVENT23_CLAIM, FlatBuf.encode("event23.RequestEvent23Claim", {"type": type, "id": questId, "day": day}))

	func sendInfoRequest() -> void:
		sendFlat(PacketId.EVENT23_INFO)
