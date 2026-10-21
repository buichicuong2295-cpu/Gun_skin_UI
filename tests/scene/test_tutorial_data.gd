## TutorialData offline: version 2 / version 1 info -> inTutorial(); finish; disconnect clears.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_tutorial_data.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var td := TutorialData.getInstance()
	td.clearLogin()
	_check("not in tutorial by default", not td.inTutorial())
	td.onInfoResponse({"isTutorial": true, "isFinished": false, "currentStepIndex": 1, "steps": [{}, {}, {}]})
	_check("version 2 in tutorial", td.inTutorial() and td.getVersionTut() == TutorialData.VERSION_2 and not td.canUseItemFreeMode())
	td.onGameMessage(ProtoCmd.TUTORIAL_FINISH, PackedByteArray())
	_check("finished", not td.inTutorial())
	td.onDisconnect()
	td.onInfoResponseV1(true, false, 1)
	_check("version 1 in tutorial (step 2)", td.inTutorial() and td.inTutorialV1() and td.getStepV1() == 2)
	td.onInfoResponseV1(true, true, 0)
	_check("version 1 finished", not td.inTutorial())
	td.clearLogin()
	return _fail
