## PersonalRecordNetworkHandler — ported from src/game/profile/personal-record/network/PersonalRecordNetworkHandler.js
## (+ PersonalRecordNetworkProtocol.js). PERSONAL_RECORD_INFO is protobuf (profile.ResponsePersonalRecordInfo):
## records of this year, the selected title, records per year. PERSONAL_RECORD_NOTIFY (byte id, byte level): a new
## record -> shown in the room / mini-game, auto-select a first title, info again, kept for the congratulation popup.
## PERSONAL_RECORD_CHANGE_TITLE (byte id, byte result 1 = ok) -> CustomEvent.ON_CHANGE_TITLE_RECORD.
## Records not shown in a room / mini-game: NotificationLayer.notifyPersonalRecordComplete (through NotifyUtil);
## after login the login / millionaire records that grew: notify1stLogin (NotificationLayer.notifyPersonalRecord1stLogin).
class_name PersonalRecordNetworkHandler
extends RootNetworkHandler

const ID := PersonalRecordUtils.ID
## PERSONAL_RECORD_INFO parsed (profile tab, red dots)
const EVENT_INFO_UPDATED := "PERSONAL_RECORD_INFO_UPDATED"
## records shown as a title in the fishing room
const ROOM_IDS := [5, 6, 7, 8, 9, 10, 11, 12, 28, 29, 30, 17, 14]

static var _instance: PersonalRecordNetworkHandler = null

var _checked1stLogin := false


static func getInstance() -> PersonalRecordNetworkHandler:
	if _instance == null:
		_instance = PersonalRecordNetworkHandler.new()
	return _instance


func onDisconnect() -> void:
	PersonalRecordData.getInstance().clearOnLogin()
	_checked1stLogin = false


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.PERSONAL_RECORD_INFO:
			onPersonalRecordInfoResponse(Proto.decode("profile.ResponsePersonalRecordInfo", InPacket.new(data).getFlatBuffer()))
			return true
		PacketId.PERSONAL_RECORD_NOTIFY:
			var r := ByteResponse.new(data)
			onPersonalRecordCompleteResponse(r.a, r.b)
			return true
		PacketId.PERSONAL_RECORD_CHANGE_TITLE:
			var r := ByteResponse.new(data)
			onPersonalChooseRecordTitleResponse(r.a, r.b)
			return true
	return false


func sendPersonalRecordInfoRequest() -> void:
	sendPacketId(PacketId.PERSONAL_RECORD_INFO)


func sendPersonalRecordEnterRequest() -> void:
	sendPacketId(PacketId.PERSONAL_RECORD_ENTER_FEATURE)


func sendChooseRecordTitleRequest(id: int, isAutoChoose: bool) -> void:
	if id == ID.NONE:
		return
	var req := ChooseRecordTitleRequest.new()
	req.id = id
	req.isAutoChoose = isAutoChoose
	sendPacket(req)


## the shown title in the room / mini-game on entering it
func checkAndShowTitleDefault(screenId: int) -> void:
	var id := PersonalRecordData.getInstance().getPersonalRecordShowOff()
	var m := PersonalRecordData.getInstance().getMilestone(id)
	if m == null:
		return
	_showTitleOn(screenId, id, m.getLevel())


func _showTitleOn(screenId: int, id: int, level: int) -> void:
	var S := ScreenMgr.SCREEN_ID
	if screenId in [S.ROOM_VIP, S.ROOM_NORMAL, S.ROOM_VIP_ROYAL, S.ROOM_AQUARIUM, S.ROOM_DRAGON_PALACE]:
		_call(RoomModule.getInstance(), &"cmdSendShowTitle", [id, level, false])
	elif screenId == S.BAUCUA:
		_call(BCModule.getInstance(), &"userShowTitle", [id, level])
		_call(BCModule.getInstance(), &"sendMG2ShowTitleRequest", [id, level, false])
	elif screenId == S.LATCA:
		_call(LatCaModule.getInstance(), &"userShowTitle", [id, level])
		_call(LatCaModule.getInstance(), &"sendMG3ShowTitleRequest", [id, level, false])
	elif screenId == S.BINGO:
		_call(BingoScene.instance, &"userShowTitle", [id, level])
		_call(BingoNetworkHandler.getInstance(), &"sendBingoShowTitleRequest", [id, level, false])


static func _call(obj, method: StringName, args: Array) -> void:
	if is_instance_valid(obj) and obj.has_method(method):
		obj.callv(method, args)


func onPersonalRecordInfoResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	var data := PersonalRecordData.getInstance()
	var list := []
	for info in r.get("records", []):
		list.append(_parseMilestone(info, true))
	data.setMilestones(list)
	data.setPersonalRecordIdShowOff(int(r.get("selectTitleId", 0)))
	var years := {}
	for y in r.get("yearlyRecords", []):
		var recs := []
		for info in y.get("records", []):
			recs.append(_parseMilestone(info, false))
		years[int(y.get("year", 0))] = recs
	data.setYearlyRecords(years)
	EventBus.dispatchCustomEvent(EVENT_INFO_UPDATED)
	# MenuLayer._checkNotifyPersonalRecord: once per login, the first info
	if not _checked1stLogin:
		_checked1stLogin = true
		if hasNotify1stLogin():
			notify1stLogin.call_deferred()


static func _parseMilestone(info: Dictionary, withSubActions: bool) -> PersonalRecordData.Milestone:
	var m := PersonalRecordData.Milestone.new()
	m.setID(int(info.get("id", 0)))
	m.setLevel(int(info.get("level", 0)))
	m.setMaxLevel(int(info.get("requireCount", 0)))  # require_count = max level
	m.setCurrentAccumulate(float(info.get("amount", 0)))
	m.setNextAccumulate(float(info.get("nextRequire", 0)))
	var atts := []
	for b in info.get("buffs", []):
		atts.append({"type": int(b.get("skill", 0)), "value": float(b.get("value", 0))})
	m.setAttributes(atts)
	if withSubActions:
		var subs := []
		for s in info.get("subRecords", []):
			var a := PersonalRecordData.SubAction.new()
			a.setID(int(s.get("id", 0)))
			a.setCurrentAccumulate(float(s.get("amount", 0)))
			a.setNextAccumulate(float(s.get("nextRequire", 0)))
			subs.append(a)
		m.setSubActions(subs)
	return m


func onPersonalRecordCompleteResponse(id: int, level: int) -> void:
	if id in ROOM_IDS:
		if RoomScene.instance:
			_call(RoomModule.getInstance(), &"cmdSendShowTitle", [id, level, false])
	elif id == ID.WIN_GOURD_CRAB:
		if BCScene.instance:
			_showTitleOn(ScreenMgr.SCREEN_ID.BAUCUA, id, level)
	elif id == ID.WIN_FLIP_FISH:
		if LatCaScene.instance:
			_showTitleOn(ScreenMgr.SCREEN_ID.LATCA, id, level)
	elif id != ID.WIN_RAPID_BINGO:
		NotifyUtil.call_layer(&"notifyPersonalRecordComplete", [id, level])
	elif id == ID.WIN_RAPID_BINGO:
		if BingoScene.instance:
			_showTitleOn(ScreenMgr.SCREEN_ID.BINGO, id, level)
	if not PersonalRecordData.getInstance().hasTitle():
		sendChooseRecordTitleRequest(id, true)
	sendPersonalRecordInfoRequest()
	PersonalRecordData.getInstance().setUpdated(true)
	var m := PersonalRecordData.Milestone.new()
	m.setID(id)
	m.setLevel(level)
	PersonalRecordData.getInstance().addNewRecords(m)


func onPersonalChooseRecordTitleResponse(id: int, result: int) -> void:
	if result == 1:
		PersonalRecordData.getInstance().setPersonalRecordIdShowOff(id)
		EventBus.dispatchCustomEvent(CustomEvent.ON_CHANGE_TITLE_RECORD)


func hasNotify1stLogin() -> bool:
	var data := PersonalRecordData.getInstance()
	for id in PersonalRecordUtils.IDS_NOTIFY_1ST_LOGIN:
		var m := data.getMilestone(id)
		if m and m.canNotify1stLogin():
			return true
	return false


## notify1stLogin: each login-type record that grew since the last time it was shown
func notify1stLogin() -> void:
	var data := PersonalRecordData.getInstance()
	for id in PersonalRecordUtils.IDS_NOTIFY_1ST_LOGIN:
		var m := data.getMilestone(id)
		if m and m.canNotify1stLogin():
			if NotifyUtil.call_layer(&"notifyPersonalRecord1stLogin", [m]):
				m.saveNotify1stLogin()


## PersonalRecordNotifyCompleteResponse / PersonalRecordChangeTitleResponse: two bytes
class ByteResponse extends InPacket:
	var a := 0
	var b := 0

	func readData() -> void:
		a = getByte()
		b = getByte()


class ChooseRecordTitleRequest extends OutPacket:
	var id := 0
	var isAutoChoose := false

	func getId() -> int:
		return PacketId.PERSONAL_RECORD_CHANGE_TITLE

	func writeData() -> void:
		putByte(id)
		putByte(1 if isAutoChoose else 0)
