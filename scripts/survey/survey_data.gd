## SurveyData — ported from src/game/survey/data/SurveyData.js (+ SurveyUtils.parseConfig from SurveyConfig.js)
## One survey: its questions (SurveyQuestion, each with SurveyAnswer choices), the expire time (s), the gifts.
class_name SurveyData
extends RefCounted


class SurveyAnswer extends RefCounted:
	var _id := 0
	var _icon := ""
	var _answer := ""
	var _nextQuestionId = null  # String or null
	var _isSubmit := false
	var _removeQuestionIds: Array = []

	func _init(id: int, icon: String, answer: String, nextQuestionId, isSubmit: bool, removeQuestionIds: Array) -> void:
		_id = id
		_icon = icon
		_answer = answer
		_nextQuestionId = nextQuestionId
		_isSubmit = isSubmit
		_removeQuestionIds = removeQuestionIds

	func getID() -> int: return _id
	func getIcon() -> String: return _icon
	func getAnswer() -> String: return _answer
	func getNextQuestionId(): return _nextQuestionId
	func isSubmit() -> bool: return _isSubmit
	func getRemoveQuestionIds() -> Array: return _removeQuestionIds


class SurveyQuestion extends RefCounted:
	var _id := ""
	var _question := ""
	var _isMultiChoiceQuestion := false
	var _isTextQuestion := false
	var _isFilterNextQuestion := false
	var _parentQuestionId = null  # String or null
	var _selectIds: Array = []
	var _answers: Array = []  # SurveyAnswer

	func _init(id: String, question: String, isMultiChoiceQuestion: bool, isTextQuestion: bool,
			isFilterNextQuestion: bool, parentQuestionId) -> void:
		_id = id
		_question = question
		_isMultiChoiceQuestion = isMultiChoiceQuestion
		_isTextQuestion = isTextQuestion
		_isFilterNextQuestion = isFilterNextQuestion
		_parentQuestionId = parentQuestionId

	func setAnswer(answers: Array) -> void: _answers = answers
	func getAnswers() -> Array: return _answers
	func isTextQuestion() -> bool: return _isTextQuestion
	func isMultiChoice() -> bool: return _isMultiChoiceQuestion
	func isFilterNextQuestion() -> bool: return _isFilterNextQuestion
	func getID() -> String: return _id
	func getQuestion() -> String: return _question
	func getAnswerIds() -> Array: return _selectIds
	func setAnswerIds(ids: Array) -> void: _selectIds = ids
	func getParentQuestionId(): return _parentQuestionId


var _questions: Array = []  # SurveyQuestion
var _endTime := 0.0
var _gifts: Array = []  # ItemGiftData


static func create() -> SurveyData:
	return SurveyData.new()


## SurveyUtils.parseConfig(config): SurveyConfig.Survey* -> SurveyData (questions in the config's order)
static func parseConfig(config: Dictionary) -> SurveyData:
	if config.is_empty():
		return null
	var survey := SurveyData.new()
	var questions: Dictionary = config.get("questions", {})
	var questionsData := []
	for key in questions:
		var q: Dictionary = questions[key]
		var answersData := []
		var answers: Dictionary = q.get("answers", {})
		for answerIndex in answers:
			var a: Dictionary = answers[answerIndex]
			answersData.append(SurveyAnswer.new(int(answerIndex), a.get("icon", ""), a.get("name", ""), a.get("nextQuestionId"),
				bool(a.get("isSubmit", false)), a.get("removeQuestionIds", [])))
		var qd := SurveyQuestion.new(key, q.get("name", ""), bool(q.get("isMultiChoice", false)), bool(q.get("isTextQuestion", false)),
			bool(q.get("isFilterNextQuestion", false)), q.get("parentQuestionId"))
		qd.setAnswer(answersData)
		questionsData.append(qd)
	survey.setQuestions(questionsData)
	return survey


func setQuestions(questions: Array) -> void: _questions = questions
func getQuestions() -> Array: return _questions
func setExpireTime(exp: float) -> void: _endTime = exp
func getExpireTime() -> float: return _endTime
func getRemainTime() -> float: return _endTime - TimeUtil.now()
func isExpired() -> bool: return getRemainTime() <= 0
func setGifts(gifts: Array) -> void: _gifts = gifts
func getGifts() -> Array: return _gifts
