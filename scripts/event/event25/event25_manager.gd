## Event25Manager — ported from src/game/event/event25/Event25Manager.js (+ network/Event25NetworkHandler.js as
## the inner Network, FlatBuffers ica.protocol.event25).
## TODO(GĐ3): auto popup tracking (LogUtils.sendAutoPopupTracking), payments (OfferNodePay).
class_name Event25Manager
extends RefCounted

const LAYER_NAME := "EVENT25_LAYER"

static var _inst: Event25Manager = null

var _popup: Node = null
var _isAuto := true
var _network := Network.new()


static func getInstance() -> Event25Manager:
	if _inst == null:
		_inst = Event25Manager.new()
	return _inst


func getNetworkHandler() -> Network: return _network
func iSAuto() -> bool: return _isAuto
func setPopup(p: Node) -> void: _popup = p
func getPopup() -> Node: return _popup if is_instance_valid(_popup) else null


func showLayer(closeCallback: Callable = Callable(), isAuto: bool = true, fromFlow = null) -> Node:
	_isAuto = isAuto
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var layer = parent.get_node_or_null(LAYER_NAME)
	if layer:
		parent.move_child(layer, 0)  # reorderChild(layer, 0)
	else:
		layer = Event25Layer.new()
		layer.setCloseCallback(closeCallback)
		layer.name = LAYER_NAME
		parent.add_child(layer)
	layer.setIsAuto(isAuto)
	layer.setTrackingFromFlow(fromFlow)
	layer.show_popup()
	layer.updateList()
	return layer


func reset() -> void:
	clearOnLogin()
	Event25Data.getInstance().clearLogin()


func clearOnLogin() -> void:
	_isAuto = true
	_popup = null


# ──────────────────────── Event25NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOGTAG := "[Event25NetworkHandler]"

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return FlatBuf.decode("event25." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			PacketId.EVENT25_INFO:
				onEvent25InfoResponse(_decode("ResponseEvent25Info", data))
			PacketId.EVENT25_CLAIM:
				onEvent25ClaimResponse(_decode("ResponseEvent25ClaimMS", data))
			_:
				return false
		return true

	func onEvent25InfoResponse(r: Dictionary) -> void:
		if r.is_empty():
			return
		var data := Event25Data.getInstance()
		data.setEnabled(true)
		data.setEXP(float(r.get("timeEnd", 0)))
		data.setFinishedToday(bool(r.get("isTodayFinished", false)))
		data.setMinTransactionValue(float(r.get("priceMin", 0)))
		var milestones := []
		for m in r.get("milestones", []):
			milestones.append(Event25Data.Milestone.createFromFlatObject(m))
		data.setMilestones(milestones)
		EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_25)
		var popup = Event25Manager.getInstance().getPopup()
		if popup:
			popup.updateInfoResponse()
			popup.updatePaymentState()

	func sendInfoRequest() -> void:
		sendFlat(PacketId.EVENT25_INFO)

	func sendEvent25ClaimRequest(milestoneID: int = -1) -> void:
		sendFlat(PacketId.EVENT25_CLAIM, FlatBuf.encode("event25.RequestEvent25ClaimMS", {"milestoneId": milestoneID}))

	func onEvent25ClaimResponse(r: Dictionary) -> void:
		var rewards := RewardItemData.createFromProtoObjectArr(r.get("rewards", []))
		var ids: Array = r.get("msReceivedIds", [])
		var data := Event25Data.getInstance()
		for id in ids:
			data.claimMilestone(int(id))
		var popup = Event25Manager.getInstance().getPopup()
		if popup:
			popup.get_tree().create_timer(0.8).timeout.connect(func():
				if is_instance_valid(popup):
					RewardManager.showClaimItemLayer(rewards))
			popup.claimMilestones(ids)
		EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_25)
