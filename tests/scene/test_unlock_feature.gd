## Feature unlock popup offline: level saved at 15 (entering a room), now 30 -> the features unlocked at 20 / 25 / 30
## (wheel, medal shop, inbox) pop on the next lobby enter; closing flies the icons to their buttons and sets the dots.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_unlock_feature.gd [shot_dir]
extends Node

const F := UnlockFeatureData.FEATURE_ID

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


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	var me := lm.getMyUserInfo()
	me["userId"] = 779000 + randi() % 1000
	me["level"] = 15
	var d := UnlockFeatureData.getInstance()
	d.setListLevelFeature([{"featureId": F.WHEEL, "level": 20}, {"featureId": F.SHOP, "level": 25},
		{"featureId": F.INBOX, "level": 30}, {"featureId": F.RANKING, "level": 40}])
	d.saveCurrentLevel()
	me["level"] = 30
	_check("unlocked since 15: wheel, shop, inbox", d.getUnlockedFeatures(false) == [F.WHEEL, F.SHOP, F.INBOX])
	_check("names / groups", d.getFeatureNameById(F.WHEEL) == "txt_title_diamond_slot" and d.getGroupById(F.EXP_100) == F.SHOP)
	lm.getData()["timesEnterMenu"] = 1
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.2).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	var popup: PopupUnlockFeature = null
	for c in lobby.get_children():
		if c is PopupUnlockFeature:
			popup = c
	_check("popup with 3 icons", popup != null and popup.getListIconFeature().size() == 3)
	_check("last level consumed", d.getUnlockedFeatures(false) == null)
	await _shot("unlock_feature")
	popup._onBtnCloseClicked()
	await get_tree().create_timer(0.4).timeout
	await _shot("unlock_feature_fly")
	await get_tree().create_timer(1.2).timeout
	_check("shop dot", d.checkRedDotFeature(F.SHOP) and d.checkRedDotFeature(F.WHEEL) and d.checkRedDotFeature(F.INBOX))
	_check("icons gone", not lobby.get_children().any(func(c): return c is PopupUnlockFeature.IconFeature))
	return _fail
