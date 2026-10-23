## Room free item trial offline (feat/fix(free-item-trial)): the server responses are fed to RoomModule —
## expireAt in client time, NONE / EXPIRED cleared, the PENDING choice popup, SELECT -> the gun change held until the
## gun icon lands -> the free item flies to the bar (Free badge, no amount taken), auto use off when leaving the trial
## gun, a failed SELECT releases the held gun change, the leave warning popup, the dismiss confirm, the 3 popups and
## the 2 nodes built from their scenes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_free_item_trial.gd [shot_dir]
extends Node

const ID := ItemConstants.ITEM_ID
const STATE := ProtoEnum.ingame.FreeItemTrialState
const TRIAL_GUN := 15
var _fail := 0
var _updates: Array = []


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	lobby.cmdReceiveInventory({"simpleItems": [{"itemId": ID.FREEZE, "quantity": 3}, {"itemId": ID.X2EXP, "quantity": 2}]})
	lobby.onItemInfoResponseNew({"inventories": [
		{"itemId": ID.FREEZE, "skill": {"time": 6, "cooldown": 3}}, {"itemId": ID.X2EXP, "skill": {"time": 30, "cooldown": 2}}]})
	var rm := RoomModule.getInstance()
	rm.initDefaultGunList()  # 1, 2, 4, 8, 15, ...
	var sys := SystemModule.getInstance()
	sys.timeServer = SystemModule._nowMs() + 5000.0  # the server clock runs 5 s ahead
	sys.currTime = SystemModule._nowMs()
	var scene0 := get_tree().current_scene
	if scene0 == null:  # the popups go on the current scene (the runner clears it)
		get_tree().current_scene = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
	EventBus.addListenerToNode(self, RoomModule.FREE_ITEM_TRIAL_UPDATED, func(r): _updates.append(int(r.get("state", -1))))

	_testNodesFromScenes()

	var room := RoomScene.new()
	add_child(room)
	room.onZoneInfo(_zoneInfo())
	await get_tree().process_frame
	var bar := room.guiSkillItemList
	_check("my gun 1", room.myGun != null and room.myGun.getPower() == 1)

	# PENDING: the choice popup with both options
	rm.onFreeItemTrialResponse(_trial(STATE.FREE_ITEM_TRIAL_STATE_PENDING))
	await get_tree().process_frame
	var choice := _popup(FreeItemTrialChoicePopup.POPUP_NAME) as FreeItemTrialChoicePopup
	_check("pending -> choice popup", choice != null)
	_check("pending kept", rm.freeItemTrial != null and _updates.back() == STATE.FREE_ITEM_TRIAL_STATE_PENDING)
	if choice:
		_check("2 options", choice._optionRight.node.visible)
		_check("title has the item name", (choice.ui("_txtTitle") as Label).text.contains(ItemUtils.getName(ID.FREEZE)))
		_check("gun text", choice._optionLeft._txtGun.text.contains(str(TRIAL_GUN)))
		_check("duration +2p", choice._optionLeft._itemInfo._txtDuration.text.contains("2"))
		choice._onOptionPressed(1)
		_check("option 2 selected", choice._selectedOptionIndex == 1 and choice._optionRight._imgCheck.visible
			and not choice._optionLeft._imgCheck.visible)
		choice._onOptionPressed(0)
		await get_tree().create_timer(0.5).timeout
		await _shot(shots, "trial_choice.png")
		# close -> the dismiss confirm; No keeps the choice
		choice._onBtnCloseClicked()
		await get_tree().process_frame
		var dismiss := _popup(FreeItemTrialDismissConfirmPopup.POPUP_NAME) as FreeItemTrialDismissConfirmPopup
		_check("close -> dismiss confirm", dismiss != null)
		if dismiss:
			_check("dismiss title has the item", (dismiss.ui("_txtTitle") as Label).text.contains(ItemUtils.getName(ID.FREEZE)))
			await get_tree().create_timer(0.5).timeout
			await _shot(shots, "trial_dismiss.png")
			dismiss._onBtnNoPressed()
			await get_tree().create_timer(0.5).timeout
		_check("No keeps the choice popup", is_instance_valid(choice) and choice.is_inside_tree())

		# SELECT: the flight start stored, the server gun change held until the gun icon lands
		choice._onBtnConfirmPressed()
		_check("select -> effect prepared", rm._freeItemTrialSelectionEffect != null
			and rm._freeItemTrialSelectionEffect["gunPower"] == TRIAL_GUN)
		_check("select locks the popup", choice._isSubmitting and choice._btnConfirm.disabled)
	rm.onIngameChangeGunPower({"userId": 1, "gunPower": TRIAL_GUN})
	_check("gun change held", room.myGun.getPower() == 1 and rm._freeItemTrialSelectionEffect != null
		and rm._freeItemTrialSelectionEffect["pendingGunResponse"] != null)
	rm.onIngameChangeGunPower({"userId": 2, "gunPower": TRIAL_GUN})  # not mine: not held
	_check("other user change not held", rm._freeItemTrialSelectionEffect["pendingGunResponse"]["userId"] == 1)
	var active := _trial(STATE.FREE_ITEM_TRIAL_STATE_ACTIVE)
	var serverExpire: float = active["expireAt"]
	rm.onFreeItemTrialResponse(active)
	var expectExpire := serverExpire - 5000.0
	_check("expireAt in client time", absf(float(rm.freeItemTrial["expireAt"]) - expectExpire) < 500)
	_check("active -> gun flight", rm._freeItemTrialSelectionEffect != null and rm._freeItemTrialSelectionEffect["isAnimating"])
	_check("freeze reveal pending", bar.isFreeItemTrialRevealPending(ID.FREEZE))
	await get_tree().process_frame
	_check("active -> choice popup gone", _popup(FreeItemTrialChoicePopup.POPUP_NAME) == null)
	await get_tree().create_timer(0.3).timeout
	await _shot(shots, "trial_gun_flight.png")
	await get_tree().create_timer(0.6).timeout
	_check("gun landed -> the held change applied", room.myGun.getPower() == TRIAL_GUN)
	await get_tree().create_timer(1.3).timeout
	var freeze := bar.getSkillById(ID.FREEZE)
	_check("item landed -> effect done", rm._freeItemTrialSelectionEffect == null and not bar.isFreeItemTrialRevealPending(ID.FREEZE))
	_check("freeze is free", freeze != null and freeze.isFreeTrialItem())
	_check("Free badge + countdown", freeze != null and freeze.freeTrialBadge.visible and freeze.txtFreeTrialTime.text.contains(":"))
	_check("amount hidden", freeze != null and not freeze.item.labelQuantity.visible)
	_check("x2 exp not free", not bar.getSkillById(ID.X2EXP).isFreeTrialItem())
	await _shot(shots, "trial_hud.png")
	# a free use does not take an item
	bar.startUsingItem(ID.FREEZE)
	_check("free use keeps the amount", freeze.getAmount() == 3)
	bar.coolDown(ID.FREEZE)

	# leaving the trial gun turns its items' auto use off, not the others
	freeze.enableAutoUse(true)
	bar.getSkillById(ID.X2EXP).enableAutoUse(true)
	rm.clearAutoUseForGunTransition(1, TRIAL_GUN)  # same gun: kept
	_check("same gun keeps auto use", freeze.isAutoUse)
	rm.doChangeGun(0)
	_check("away from the trial gun -> free item auto use off", not freeze.isAutoUse)
	_check("normal item auto use kept", bar.getSkillById(ID.X2EXP).isAutoUse)
	_check("off the trial gun -> not free", not freeze.isFreeTrialItem())
	await get_tree().create_timer(1.1).timeout  # the badge goes on its next 1 s countdown tick (as in the JS)
	_check("off the trial gun -> badge gone", not freeze.freeTrialBadge.visible and freeze.item.labelQuantity.visible)
	freeze.enableAutoUse(true)
	rm.clearAutoUseForGunTransition(1, 2)  # normal -> normal
	_check("normal -> normal keeps auto use", freeze.isAutoUse)
	freeze.enableAutoUse(false)

	# the leave warning while the trial has more than exitWarningRemainingSeconds left
	room.onUserChangeGunPower(1, TRIAL_GUN)
	var left := [false]
	room.onBtnQuitClicked(false, func(): left[0] = true)
	await get_tree().process_frame
	var warn := _popup(FreeItemTrialConfirmPopup.POPUP_NAME) as FreeItemTrialConfirmPopup
	_check("leave -> trial warning", warn != null and _popup("leave_zone") == null)
	if warn:
		_check("warning names the item", warn._txtWarning.get_parsed_text().contains(ItemUtils.getName(ID.FREEZE)))
		_check("warning countdown", warn._itemInfo._txtDuration.text.contains(":"))
		await get_tree().create_timer(0.5).timeout
		await _shot(shots, "trial_leave_warning.png")
		warn._onBtnNoPressed()
		_check("No stays", not left[0])
		await get_tree().create_timer(0.5).timeout
		room.onBtnQuitClicked(false, func(): left[0] = true)
		await get_tree().create_timer(0.5).timeout
		warn = _popup(FreeItemTrialConfirmPopup.POPUP_NAME) as FreeItemTrialConfirmPopup
		if warn:
			warn._onBtnYesPressed()
		_check("Yes leaves", left[0])
		await get_tree().create_timer(0.5).timeout
	# close to the end: the normal leave popup
	rm.freeItemTrial["expireAt"] = RoomModule.nowMs() + 10000.0
	room.onBtnQuitClicked()
	await get_tree().process_frame
	_check("near the end -> normal leave popup", _popup("leave_zone") != null and _popup(FreeItemTrialConfirmPopup.POPUP_NAME) == null)
	var lz := _popup("leave_zone")
	if lz:
		lz.queue_free()

	# a SELECT that does not become ACTIVE releases the held gun change
	room.onUserChangeGunPower(1, 1)
	rm.prepareFreeItemTrialSelectionEffect({"optionIndex": 0, "gunPower": 2, "itemId": ID.FREEZE, "gunWorldPos": Vector2(320, 568)})
	rm.onIngameChangeGunPower({"userId": 1, "gunPower": 2})
	_check("held again", room.myGun.getPower() == 1)
	rm.onFreeItemTrialResponse(_trial(STATE.FREE_ITEM_TRIAL_STATE_PENDING))
	_check("not active -> released + applied", rm._freeItemTrialSelectionEffect == null and room.myGun.getPower() == 2)
	await get_tree().process_frame
	var p2 := _popup(FreeItemTrialChoicePopup.POPUP_NAME)
	if p2:
		p2.queue_free()

	# EXPIRED / NONE: dispatched, then cleared
	rm.onFreeItemTrialResponse(_trial(STATE.FREE_ITEM_TRIAL_STATE_EXPIRED))
	_check("expired dispatched then cleared", _updates.back() == STATE.FREE_ITEM_TRIAL_STATE_EXPIRED and rm.freeItemTrial == null)
	rm.onFreeItemTrialResponse(_trial(STATE.FREE_ITEM_TRIAL_STATE_ACTIVE))
	rm.onFreeItemTrialResponse({"resultCode": 0, "state": STATE.FREE_ITEM_TRIAL_STATE_NONE, "options": [], "selectedGunPower": 0,
		"expireAt": 0, "exitWarningRemainingSeconds": 0, "freeItemIds": []})
	_check("none cleared", rm.freeItemTrial == null)

	# super mode effect callback, quick buy after the tutorial
	var done := [false]
	room.playEffectChangSuperMode(func(): done[0] = true)
	await get_tree().create_timer(1.6).timeout
	_check("super mode effect onFinish", done[0])
	bar.btnQuickBuy.visible = false
	TutorialRoom.onTutorialFinished(room)
	_check("tutorial end shows quick buy", bar.btnQuickBuy.visible)

	# the request encodes (the server would answer with ResponseFreeItemTrial)
	var enc := Proto.encode("ingame.RequestFreeItemTrial", {"action": ProtoEnum.ingame.FreeItemTrialAction.FREE_ITEM_TRIAL_ACTION_SELECT, "optionIndex": 1})
	var dec := Proto.decode("ingame.RequestFreeItemTrial", enc)
	_check("request round trip", dec.get("action") == 1 and dec.get("optionIndex") == 1)

	# the trial goes with the room
	rm.onFreeItemTrialResponse(_trial(STATE.FREE_ITEM_TRIAL_STATE_ACTIVE))
	room.queue_free()
	await get_tree().process_frame
	_check("room exit clears the trial", rm.freeItemTrial == null and rm._freeItemTrialSelectionEffect == null)
	get_tree().current_scene = scene0
	return _fail


func _testNodesFromScenes() -> void:
	var item := FreeItemTrialItemNode.create()
	_check("item node from its scene", item.node != null and item._imgItem != null and item._txtDuration != null)
	item.setDurationSeconds(61)
	_check("duration rounds up to 2 min", item._txtDuration.text == Localization.text("txt_free_item_trial_duration_format").replace("@minutes@", "2"))
	item.setCountdownSeconds(75.2)
	_check("countdown mm:ss", item._txtDuration.text == "01:16")
	item.node.free()
	var opt := FreeItemTrialOptionNode.create()
	_check("option node from its scene", opt.node != null and opt._imgGun != null and opt._itemInfo != null and opt._itemInfo._imgItem != null)
	opt.node.free()
	for cls in [FreeItemTrialChoicePopup, FreeItemTrialConfirmPopup, FreeItemTrialDismissConfirmPopup]:
		var p: PopupBehavior = cls.new()
		_check("popup from its scene: " + p.get_script().resource_path.get_file(), p.getRootNode() != null and p.ovr_rootNode() != null)
		p.free()


func _trial(state: int) -> Dictionary:
	return {"resultCode": 0, "state": state,
		"options": [{"gunPower": TRIAL_GUN, "durationSeconds": 120}, {"gunPower": 30, "durationSeconds": 120}],
		"selectedGunPower": TRIAL_GUN if state == STATE.FREE_ITEM_TRIAL_STATE_ACTIVE else 0,
		"expireAt": SystemModule.getInstance().getTimeServer() + 120000.0 if state == STATE.FREE_ITEM_TRIAL_STATE_ACTIVE else 0,
		"exitWarningRemainingSeconds": 30, "freeItemIds": [ID.FREEZE]}


func _popup(n: String) -> Node:
	var parent := PopupManager.getParentForPopup()
	var p := parent.get_node_or_null(NodePath(n)) if parent else null
	return p if is_instance_valid(p) and not p.is_queued_for_deletion() else null


func _zoneInfo() -> RoomPackets.CmdReceiveIngameZoneInfoNew:
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	return z


func _shot(dir: String, file: String) -> void:
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file))
	print("SHOT ", file)
