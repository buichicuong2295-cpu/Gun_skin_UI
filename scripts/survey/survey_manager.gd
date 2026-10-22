## SurveyManager — ported from src/game/survey/SurveyManager.js + network/SurveyNetworkHandler.js
## The surveys (VIP, piggy bank voucher, world boss) from SurveyConfig; the server sends each one's expire time and gifts
## (5031). Answers go as 5032 (choices) / 5033 (text); the gifts come back with 5034. A finished survey is cleared and
## SurveyConfig.COMPLETE_SURVEY hides its lobby icon.
## TODO(GĐ4): the offline survey (SurveyOfflinePopup / OfflineSurveyIcon, binary 3022) is not shown by the JS lobby.
## TODO(GĐ4): StepTracking.logSurveySMMS (renamed from logSurveySMS; tracking is not ported).
class_name SurveyManager
extends RefCounted

const SurveyID := ProtoEnum.survey.SurveyID

static var _instance: SurveyManager = null

var _surveyMap: Dictionary = {}  # SurveyID -> SurveyData (null once done)
var _network: Network = null


static func getInstance() -> SurveyManager:
	if _instance == null:
		_instance = SurveyManager.new()
	_instance.checkAndInitSurvey()
	return _instance


func getNetwork() -> Network:
	if _network == null:
		_network = Network.new()
	return _network


func clearOnLogin() -> void:
	_surveyMap = {}


func checkAndInitSurvey() -> void:
	if _surveyMap.is_empty():
		_initSurveys()


func _initSurveys() -> void:
	_surveyMap[SurveyID.VIP] = SurveyData.parseConfig(SurveyConfig.SurveyUserMembership1)
	_surveyMap[SurveyID.PIGGY_BANK_VOUCHER] = SurveyData.parseConfig(SurveyConfig.SurveyPiggyBankVoucher)
	_surveyMap[SurveyID.WORLD_BOSS] = SurveyData.parseConfig(SurveyConfig.SurveyWorldBoss)


func clearSurvey(surveyId: int) -> void:
	_surveyMap[surveyId] = null


func getSurveyData(surveyId: int) -> SurveyData:
	return _surveyMap.get(surveyId)


class Network extends RootNetworkHandler:
	func onDisconnect() -> void:
		SurveyManager.getInstance().clearOnLogin()

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.SURVEY_INFO:
				onSurveysInfoResponse(Proto.decode("survey.ResponseSurveysInfo", InPacket.new(data).getFlatBuffer()))
				return true
			ProtoCmd.SURVEY_CLAIM_GIFT:
				onSurveyClaimGiftResponse(Proto.decode("survey.ResponseSurveyClaimGift", InPacket.new(data).getFlatBuffer()))
				return true
		return false

	## questions: SurveyPopup.QuestionUI (choice questions)
	func sendSurveyAnswerRequest(surveyID: int, questions: Array) -> void:
		var answers := []
		for q in questions:
			answers.append({"questionId": q.getID(), "answers": q.getSelectedAnswers()})
		sendProtobuf(ProtoCmd.SURVEY_ANSWER, Proto.encode("survey.RequestSurveyAnswer", {"surveyID": surveyID, "answers": answers}))

	## questions: SurveyPopup.QuestionUI (text questions)
	func sendSurveyAnswerOptionalRequest(surveyID: int, questions: Array) -> void:
		if questions.is_empty():
			return
		var answers := []
		for q in questions:
			answers.append({"questionId": q.getID(), "answer": q.getTextOptional()})
		sendProtobuf(ProtoCmd.SURVEY_ANSWER_WITH_TEXT, Proto.encode("survey.RequestSurveyOptionalAnswer",
			{"surveyID": surveyID, "answers": answers}))

	func onSurveysInfoResponse(r: Dictionary) -> void:
		var m := SurveyManager.getInstance()
		for s in r.get("surveys", []):
			var info := m.getSurveyData(int(s.get("id", 0)))
			if info:
				info.setGifts(ItemGiftData.createFromDataGifts(s.get("rewards", [])))
				info.setExpireTime(float(s.get("expireTime", 0)))

	func onSurveyClaimGiftResponse(r: Dictionary) -> void:
		RewardManager.showClaimItemLayer(RewardItemData.createFromProtoObjectArr(r.get("gifts", [])))
