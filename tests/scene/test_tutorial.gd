## The version 2 new-player tutorial offline (fake TUTORIAL_* packets): a new account accepts the tutorial instead of
## opening the lobby; in an offline room the welcome gift popup, the layer (shoot hint, quest widget + progress, item /
## change gun arrows, skip), the finish rewards and the change gun tip; back in the lobby the unlocked features popup
## (quest / streak fly to their buttons), the continue / new account checks, the confirm popup.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_tutorial.gd [shot_dir]
extends Node

const ACT := TutorialData.ACTION
const IID := ItemConstants.ITEM_ID
const QA := QuestConstants.QUEST_ACTION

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


static func _proto(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var b := PackedByteArray([1, cmd >> 8, cmd & 255, 0])
	var n := PackedByteArray()
	n.resize(4)
	n.encode_s32(0, body.size())
	return b + n + body


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return TutorialData.getInstance().onGameMessage(cmd, _proto(cmd, Proto.encode(type, msg)))


func _steps() -> Array:
	return [
		{"action": ACT.WELCOME_GIFT},
		{"action": ACT.HINT_SHOOT},
		{"action": ACT.HINT_QUEST, "quest": {"action": QA.FISH_CATCH, "target": 0, "require": 3, "progress": 0,
			"gift": [{"itemId": IID.SPEED_UP, "amount": 2}]}},
		{"action": ACT.HINT_DOUBLE_BULLET, "quest": {"action": QA.FISH_CATCH, "target": RoomConstants.FishType.FISH_CAXANH,
			"require": 2, "progress": 0, "gift": [{"itemId": IID.TRACKER, "amount": 1}]}},
		{"action": ACT.HINT_CHANGE_GUN, "quest": {"action": QA.GUN_CATCH, "target": 10, "require": 1, "progress": 0,
			"gift": [{"itemId": IID.GOLD, "amount": 5000}]}},
		{"action": ACT.POPUP_FINISH},
	]


func _info(step: int) -> bool:
	return _send(ProtoCmd.TUTORIAL_INFO_NEW, "tutorial.ResponseTutorialInfo", {"currentStepIndex": step,
		"steps": _steps(), "isTutorial": true, "isFinished": false, "timeToShowQuickFinish": 1000})


func _stepFinish(index: int, gifts: Array) -> void:
	_send(ProtoCmd.TUTORIAL_STEP_FINISH, "tutorial.ResponseTutorialStepFinish", {"stepIndex": index, "gift": gifts})


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var tm := TutorialManager.getInstance()
	var td := TutorialData.getInstance()
	td.clearLogin()
	var uid := 786000 + randi() % 1000
	LobbyModule.getInstance().myUserInfo = {"userId": uid, "gold": 30000, "ticket": 0, "medal": 0, "avatar": "", "level": 1, "levelReborn": 0}
	var key := str(uid) + "_playFeatureUnlockForNewUser"
	UserData.setNumberFromKey(key, 0)

	# ── login: a new account (step -1) accepts the tutorial instead of opening the lobby
	_check("TUTORIAL_INFO_NEW handled", _info(-1))
	_check("new account: in the tutorial, step -1", td.inTutorialV2() and td.getCurrentStepIndex() == -1
		and td.getSteps().size() == 6 and tm.isNewAccount())
	_check("quest parsed", td.getSteps()[2].getQuest() != null and td.getSteps()[2].getQuest().getRequire() == 3
		and td.getSteps()[2].getQuest().getGifts().size() == 1 and td.getSteps()[2].getQuest().getDescription() != "")
	_check("new account: the lobby does not open (TUTORIAL_ACCEPT)", tm.checkNewAccount() and tm.isFinishedFirstLoadRes())
	_info(0)
	_check("accepted: step 0, not new any more", td.getCurrentStepIndex() == 0 and not tm.isNewAccount())

	# ── the room: welcome gift, then the layer
	var room := RoomScene.new()
	get_tree().root.add_child.call_deferred(room)  # the root is busy while the runner sets up
	await get_tree().process_frame
	get_tree().current_scene = room  # popups (PopupManager.getParentForPopup) go on the room
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": uid, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 30000, "gunPower": 1, "level": 1}]
	room.onZoneInfo(z)
	room.checkForNew()
	await get_tree().create_timer(0.6).timeout
	var gift := room.find_children("*", "PopupInformWithEmo", false, false)
	_check("welcome gift popup", gift.size() == 1)
	await _shot("tut_1_welcome_gift")
	if gift.size() == 1:
		(gift[0] as PopupInformWithEmo).onBtnOkClicked()
	await get_tree().create_timer(2.2).timeout
	var layer := room.imageInGame.get_node_or_null("_tutorialLayer") as TutorialLayerVersion2
	_check("tutorial layer in the game frame", layer != null and tm.getLayerTut() == layer)
	_check("distractions hidden", not room.btnQuit.visible and not room.guiSkillItemList.visible)
	_check("skip shown (quick finish time passed)", layer != null and layer.getPanelSkip() != null and layer.getPanelSkip().visible)
	_stepFinish(1, [{"itemId": IID.GOLD, "amount": 1000}])
	await get_tree().create_timer(0.6).timeout
	_check("shoot hint: hand + mascot", layer.find_child("hand", false, false) != null and layer.nodeMascot.visible)
	await _shot("tut_2_hint_shoot")
	_stepFinish(2, [])
	await get_tree().create_timer(1.3).timeout
	var w := layer.getQuestWidget()
	_check("quest widget", w != null and w.visible and w.getInfo() == td.getCurrentStep().getQuest())
	_check("items back from step 2", room.guiSkillItemList.visible)
	await _shot("tut_3_quest")
	var q: Dictionary = _steps()[2]["quest"].duplicate(true)
	q["progress"] = 2
	_send(ProtoCmd.TUTORIAL_STEP_UPDATE, "tutorial.ResponseTutorialStepUpdate", {"step": {"action": ACT.HINT_QUEST, "quest": q}})
	_check("progress 2/3", td.getCurrentStep().getQuest().getProgress() == 2 and _htmlText(w.ui("_txtProgress")) == "2/3")
	await _shot("tut_4_quest_progress")
	_stepFinish(3, [{"itemId": IID.SPEED_UP, "amount": 2}])
	await get_tree().create_timer(1.3).timeout
	_check("double bullet step: quest of 2 fish", w.getInfo() == td.getCurrentStep().getQuest() and w.getInfo().getRequire() == 2)
	await _shot("tut_5_double_bullet")
	_stepFinish(4, [{"itemId": IID.TRACKER, "amount": 1}])
	await get_tree().create_timer(1.3).timeout
	_check("change gun step: arrow on my avatar", layer.getArrow() != null
		and layer.getArrow().get_meta(&"desNode", null) == room.myGun.avatar)
	await _shot("tut_6_change_gun")

	# ── finish in the room: the rewards popup (no features in the room), OK -> the change gun tip
	_send(ProtoCmd.TUTORIAL_FINISH, "tutorial.ResponseTutorialFinish", {"gift": [{"itemId": IID.GOLD, "amount": 20000},
		{"itemId": IID.SPEED_UP, "amount": 3}, {"itemId": IID.TRACKER, "amount": 2}]})
	_check("finished, the lobby key set", not td.inTutorial() and int(UserData.getNumberFromKey(key, 0)) == 1)
	await get_tree().create_timer(3.5).timeout
	var rewards := room.get_node_or_null(TutorialPopupRewards.POPUP_NAME) as TutorialPopupRewards
	_check("rewards popup: gifts, no features in the room", rewards != null and rewards.getGifts().size() == 3
		and rewards.getListIconFeature().is_empty() and not rewards.ui("_pnlFeature").visible)
	await _shot("tut_7_rewards_room")
	if rewards:
		rewards.onBtnOkClicked()
	await get_tree().create_timer(0.8).timeout
	_check("distractions back", room.btnQuit.visible)
	_check("change gun tip + arrow", room.imageBgr.get_node_or_null("tip") != null and layer.getArrow() != null)
	await _shot("tut_8_tip_change_gun")

	# ── the lobby: the unlocked features popup (first enter, key 1)
	room.queue_free()
	await get_tree().process_frame
	LobbyModule.getInstance().getData()["timesEnterMenu"] = 0
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.6).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	var unlock := lobby.get_node_or_null(TutorialPopupRewards.POPUP_NAME) as TutorialPopupRewards if lobby else null
	_check("lobby: features popup queued from the key", unlock != null and int(UserData.getNumberFromKey(key, 0)) == 2)
	_check("features popup: quest + streak, no gifts", unlock != null and unlock.getListIconFeature().size() >= 2
		and not unlock.ui("_pnlGifts").visible)
	await _shot("tut_9_unlock_features")
	if unlock:
		var icons: Array = unlock.getListIconFeature().duplicate()
		unlock.onBtnOkClicked()
		await get_tree().create_timer(0.45).timeout
		_check("icons fly in the lobby", icons.size() > 0 and is_instance_valid(icons[0]) and icons[0].get_parent() == lobby)
		await _shot("tut_10_features_fly")
		await get_tree().create_timer(1.2).timeout
		_check("icons gone", not is_instance_valid(icons[0]))

	# ── continue / new account checks, the confirm popup
	_check("finished: lobby popups run", not tm.checkContinueInLobby(lobby))
	_info(3)
	_check("left in the middle: continue (no lobby popups)", tm.checkContinueInLobby(lobby))
	_info(-1)
	_check("new account in the lobby: nothing", tm.checkContinueInLobby(lobby) and tm.isNewAccount())
	var confirm := tm.popupConfirm(lobby)
	await get_tree().create_timer(0.5).timeout
	_check("confirm popup", confirm != null and is_instance_valid(confirm))
	await _shot("tut_11_confirm")
	if confirm:
		confirm.onBtnNoClicked()
	td.clearLogin()
	return _fail


static func _htmlText(n: Node) -> String:
	if n is HtmlText:
		return (n as HtmlText).getPlainString()
	if n is Label:
		return (n as Label).text
	return ""
