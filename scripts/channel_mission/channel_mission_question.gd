## ChannelMissionQuestion — ported from src/game/channelMission/data/channelMissionQuestion.js
## A question of the channel quiz (MISSION_QUIZ_INFO): its text, the choices, the right one (1-based).
class_name ChannelMissionQuestion
extends RefCounted

var _id := -111
var _question := ""
var _choices: Array = []  # String
var _answerID := -1


func setId(id: int) -> void: _id = id
func getId() -> int: return _id
func setQuestion(question: String) -> void: _question = question
func getQuestion() -> String: return _question
func setAnswerID(id: int) -> void: _answerID = id
func getAnswerID() -> int: return _answerID
func setChoices(choices: Array) -> void: _choices = choices
func getChoices() -> Array: return _choices


func fakeData() -> void:
	var CH := ShopConstant.CHANNEL
	_question = "kenh nap nao?"
	for ch in [CH.ZING, CH.ATM, CH.ZLP, CH.IAP_GOOGLE]:
		_choices.append(Localization.text(ShopConstant.getChannelNameKey(ch)))
	setAnswerID(2)
