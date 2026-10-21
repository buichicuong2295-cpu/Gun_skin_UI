## StreakUpPopup offline: the quest done in the room (pending streak up) -> lobby check shows the popup; it cannot
## close while the number rolls 4 -> 5, then marks the streak shown and hides itself after 3 s; no second time.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_streak_up.gd [shot_dir]
extends Node

const TestStreak := preload("res://tests/scene/test_streak.gd")

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return StreakManager.getInstance().getNetworkHandler().onGameMessage(cmd, TestStreak._proto(cmd, "streak." + type, msg))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	LobbyModule.getInstance().getMyUserInfo()["userId"] = 999006
	UserData.setNumberFromKey(StreakData.CACHE_LAST_STREAK, 4, true)
	UserData.setNumberFromKey(StreakData.CACHE_LAST_SHOWN_STREAK, 4, true)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var m := StreakManager.getInstance()
	m.clearOnLogin()
	var info: Dictionary = TestStreak.new()._info(4, 1, 12, 0)
	_send(ProtoCmd.STREAK_INFO, "ResponseStreakInfo", info)
	m.getData().setLastShownStreak(4)
	_check("no streak up yet", StreakUpPopup.check(scene) == null)
	_send(ProtoCmd.STREAK_QUEST_UPDATE, "ResponseStreakQuestUpdate", {"progress": 15, "currentStreak": 5, "topPercent": 8})
	var p := StreakUpPopup.check(scene)
	_check("popup shown, old number", p != null and (p.ui("_txtStreakNumber") as Label).text == "4")
	await get_tree().create_timer(0.8).timeout
	p.hide_popup()
	await get_tree().process_frame
	_check("cannot close while rolling", is_instance_valid(p) and p.visible and not p.isStreakUpDone())
	await get_tree().create_timer(1.6).timeout
	await _shot("streak_up")
	_check("rolled to 5, shown marked", p.isStreakUpDone() and (p.ui("_txtStreakNumber") as Label).text == "5" \
		and m.getData().getLastShownStreak() == 5)
	await get_tree().create_timer(3.8).timeout
	_check("auto hidden", not is_instance_valid(p))
	_check("not again", StreakUpPopup.check(scene) == null)
	return _fail
