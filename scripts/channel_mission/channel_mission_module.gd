## ChannelMissionModule — ported from src/game/channelMission/channelMissionModule.js (+ protocol/channelMissionResponses.js)
## MISSION_INFO (the missions + milestones; asks for the quiz), MISSION_QUIZ_INFO (the quiz questions), MISSION_SUBMIT
## (a guide read / the quiz done), MISSION_CLAIM. showMissionHelpPopup(channel, isDoQuest): the payment guide of the
## shop's help button (GuiShopBase).
## Not ported: the mission popup / icon / item / milestone views (channelMissionPopup & co: nothing opens them in the
## JS, channelMissionIcon is never created), so showMissionPopup and the layer callbacks are left out.
class_name ChannelMissionModule
extends RootNetworkHandler

const HELP_POPUP_NAME := "mission_help_layer"

static var _instance: ChannelMissionModule = null

var _data: ChannelMissionData = null
var _layer = null  # the mission popup (not ported)


static func getInstance() -> ChannelMissionModule:
	if _instance == null:
		_instance = ChannelMissionModule.new()
	return _instance


func _init() -> void:
	_data = ChannelMissionData.getInstance()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.MISSION_INFO:
			onMissionInfoResponse(MissionInfoResponse.new(data))
		PacketId.MISSION_QUIZ_INFO:
			onMissionQuizInfoResponse(MissionQuizInfoResponse.new(data))
		PacketId.MISSION_SUBMIT:
			onMissionSubmitResponse(MissionSubmitResponse.new(data))
		PacketId.MISSION_CLAIM:
			onMissionClaimResponse(MissionClaimResponse.new(data))
		_:
			return false
	return true


func setLayer(layer) -> void:
	_layer = layer


func getLayer():
	return _layer


# ──────────────────────── Requests ────────────────────────

func sendQuizInfoRequest() -> void:
	sendPacketId(PacketId.MISSION_QUIZ_INFO)


## type 0: a guide read (channel), 1: the quiz done
func sendSubmitRequest(type: int = 0, channel: int = 0) -> void:
	var req := TwoBytesRequest.new(PacketId.MISSION_SUBMIT)
	req.a = type
	req.b = channel
	sendPacket(req)


## type 0: claim a mission, 1: claim a milestone; id: the mission / milestone id
func sendClaimRequest(type: int = 0, id: int = 0) -> void:
	var req := TwoBytesRequest.new(PacketId.MISSION_CLAIM)
	req.a = type
	req.b = id
	sendPacket(req)


# ──────────────────────── Responses ────────────────────────

func onMissionInfoResponse(_r: MissionInfoResponse) -> void:
	sendQuizInfoRequest()


func onMissionQuizInfoResponse(_r: MissionQuizInfoResponse) -> void:
	pass


func onMissionSubmitResponse(r: MissionSubmitResponse) -> void:
	if not r.result:
		return
	var mission := ChannelMissionData.getInstance().finishMission(r.type, r.channel)
	if mission and is_instance_valid(_layer) and _layer.has_method(&"finishMission"):
		_layer.finishMission(mission)


func onMissionClaimResponse(r: MissionClaimResponse) -> void:
	if not r.result:
		return
	if r.type == 1:  # a milestone
		if is_instance_valid(_layer) and _layer.has_method(&"claimMilestone"):
			_layer.claimMilestone(r.id)
	else:  # a mission
		ChannelMissionData.getInstance().claimMission(r.id)
		if is_instance_valid(_layer) and _layer.has_method(&"claimMission"):
			_layer.claimMission(r.id)


func closeMissionPopup() -> void:
	if is_instance_valid(_layer) and _layer.has_method(&"onClose"):
		_layer.onClose()


## the payment guide of a channel (ZLP / ZING / ATM pages + the quiz page when the server sent questions);
## isDoQuest: the "read the guide" mission (15 s countdown, the page locked, then MISSION_SUBMIT)
func showMissionHelpPopup(channel: int, isDoQuest: bool = false) -> ChannelMissionHelpPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(HELP_POPUP_NAME):
		return null
	var layer := ChannelMissionHelpPopup.new()
	layer.name = HELP_POPUP_NAME
	layer.z_index = 100
	parent.add_child(layer)
	layer.gotoChannel(channel)
	layer.setDoQuest(isDoQuest)
	layer.runActionAppear()
	return layer


# ──────────────────────── Packets ────────────────────────

class TwoBytesRequest extends OutPacket:
	var _cmd := 0
	var a := 0
	var b := 0

	func _init(cmd: int) -> void:
		super(cmd)
		_cmd = cmd

	func getId() -> int:
		return _cmd

	func writeData() -> void:
		putByte(a)
		putByte(b)


class MissionInfoResponse extends InPacket:
	func readData() -> void:
		var data := ChannelMissionData.getInstance()
		data.resetInfo()
		var missions := []
		var nMission := getByte()
		for i in nMission:
			var mission := ChannelMission.new()
			mission.setId(getByte())
			mission.setCount(getByte())
			mission.setNumClaimed(getByte())
			mission.setDescription(getString())
			mission.setNumStar(getByte())
			mission.setLimitClaim(getByte())
			mission.updateStatus()
			missions.append(mission)
		data.setMissions(missions)
		var nMilestone := getByte()
		for i in nMilestone:
			var id := getByte()
			var isClaimed := getBool()
			var required := getByte()
			var gifts := []
			var nGift := getByte()
			for j in nGift:
				gifts.append(ItemGiftData.create(getInt(), getInt()))
			data.addMilestone(id, required, gifts, isClaimed)
		data.setMilestoneCurrent(getByte())


class MissionQuizInfoResponse extends InPacket:
	func readData() -> void:
		var data := ChannelMissionData.getInstance()
		data.setQuestions([])
		var numQuiz := getByte()
		for i in numQuiz:
			var quiz := ChannelMissionQuestion.new()
			quiz.setId(getByte())
			quiz.setQuestion(getString())
			var choices := []
			var numChoice := getByte()
			for j in numChoice:
				choices.append(getString())
			quiz.setChoices(choices)
			quiz.setAnswerID(getByte())
			data.addQuestion(quiz)


class MissionSubmitResponse extends InPacket:
	var type := 0
	var channel := 0
	var result := false

	func readData() -> void:
		type = getByte()
		channel = getByte()
		result = getBool()


class MissionClaimResponse extends InPacket:
	var type := 0
	var id := 0
	var result := false

	func readData() -> void:
		type = getByte()
		id = getByte()
		result = getBool()
