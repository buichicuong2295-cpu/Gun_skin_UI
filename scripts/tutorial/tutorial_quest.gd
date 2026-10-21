## TutorialQuest — ported from src/game/tutorial_new/data/tutorialQuest.js
## The quest of a tutorial step (ica.proto.tutorial.TutorialQuest): catch `require` fish of `target` (any when <= 0),
## or use a gun of power `target`. The description is an HtmlText string (the fish icon after it).
class_name TutorialQuest
extends RefCounted

const A := QuestConstants.QUEST_ACTION

var _action := 0
var _target := 0
var _require := 0
var _progress := 0
var _claimed := false
var _gifts: Array = []  # ItemGiftData
var _description := ""
var _icon := ""


func reset() -> void:
	_action = 0
	_target = 0
	_require = 0
	_progress = 0
	_claimed = false
	_gifts = []
	_description = ""
	_icon = ""


func getDescription() -> String: return _description
func getIcon() -> String: return _icon
func isFinished() -> bool: return _progress >= _require

func setClaimed(v: bool) -> void: _claimed = v
func isClaimed() -> bool: return _claimed
func setAction(v: int) -> void: _action = v
func getAction() -> int: return _action
func setTarget(v: int) -> void: _target = v
func getTarget() -> int: return _target
func setRequire(v: int) -> void: _require = v
func getRequire() -> int: return _require
func setProgress(v: int) -> void: _progress = v
func getProgress() -> int: return _progress
func setGifts(v: Array) -> void: _gifts = v
func getGifts() -> Array: return _gifts


func updateDescription() -> void:
	var description := ""
	match _action:
		A.FISH_CATCH:
			description = Localization.text("TUTORIAL_QUEST_CATCH_FISH")
			var fishName := ""
			if _target <= 0:
				fishName = Localization.text("TUTORIAL_ANY_FISH")
			else:
				var fishId := MapSagaModule.getInstance().getSuitableMapFish(_target)
				fishName = Localization.text(QuestUtils.getFishName(fishId))
			description = description % [str(_require), fishName]
			if getIcon() != "":
				description += "<img src=\"#%s\" scale=0.6/>" % getIcon()  # HtmlTextBuilder.appendImage(icon, 0.6)
		A.GUN_CATCH:
			description = Localization.text("TUTORIAL_QUEST_CHANGE_GUN") % str(_target)
	_description = description


func updateIcon() -> void:
	match _action:
		A.FISH_CATCH:
			_icon = ItemUtils.getIconLuckyStar(MapSagaModule.getInstance().getSuitableMapFish(_target))
		A.GUN_CATCH:
			_icon = "new_gun_small_%d.png" % RoomModule.getInstance().getGunIdImage(_target)


## TutorialQuest.createFromObject(ica.proto.tutorial.TutorialQuest)
static func createFromObject(o: Dictionary) -> TutorialQuest:
	var q := TutorialQuest.new()
	q.setAction(int(o.get("action", 0)))
	q.setTarget(int(o.get("target", 0)))
	q.setRequire(int(o.get("require", 0)))
	q.setProgress(int(o.get("progress", 0)))
	q.setClaimed(bool(o.get("claimed", false)))
	q.setGifts(ItemGiftData.createFromDataGifts(o.get("gift", [])))
	q.updateIcon()
	q.updateDescription()
	return q
