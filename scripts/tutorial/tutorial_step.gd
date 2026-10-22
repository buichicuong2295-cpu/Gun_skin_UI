## TutorialStep — ported from src/game/tutorial_new/data/tutorialStep.js
## One step of the version 2 tutorial (ica.proto.tutorial.TutorialStep): its action (TutorialData.ACTION) and quest.
class_name TutorialStep
extends RefCounted

var _action := 0
var _quest: TutorialQuest = null
var _isFinished := false


func reset() -> void:
	_action = 0
	_quest = null


func setFinished(v: bool) -> void: _isFinished = v
func isFinished() -> bool: return _isFinished
func setAction(v: int) -> void: _action = v
func getAction() -> int: return _action
func setQuest(q: TutorialQuest) -> void: _quest = q
func getQuest() -> TutorialQuest: return _quest


## updateQuest: the new progress of the same quest (JS passes the getter as the target: the target is kept here)
func updateQuest(quest: TutorialQuest) -> void:
	if _quest == null or quest == null:
		return
	_quest.setAction(quest.getAction())
	_quest.setRequire(quest.getRequire())
	_quest.setProgress(quest.getProgress())
	_quest.setClaimed(quest.isClaimed())
	_quest.setGifts(quest.getGifts())


static func createFromObject(o: Dictionary) -> TutorialStep:
	var step := TutorialStep.new()
	step.setAction(int(o.get("action", 0)))
	if o.get("quest") is Dictionary and not (o["quest"] as Dictionary).is_empty():
		step.setQuest(TutorialQuest.createFromObject(o["quest"]))
	return step


static func createArrayFromObject(objects: Array) -> Array:
	var out := []
	for o in objects:
		out.append(createFromObject(o))
	return out
