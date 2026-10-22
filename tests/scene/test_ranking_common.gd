## Ranking common offline: RANKING_INFO (priority + display types) and RANKING_DETAIL_INFO (royal: 20 players, me 5th,
## 3 reward ranges) built with Proto.encode -> parsed data, availability, red dot; the lobby icon (royal layout: rank,
## red dot, time); the hub popup (tabs in the bar, the choose frame, the royal table: podium, 17 rows, my row, notes,
## its close button closing the hub), not listed (poorer: the join note; richer: "?"), a reward hint, the free mode
## tab embedded (black layer off), the NocIndex tab embedded (empty: the entry button), outside tap / back closing,
## HIDE_RANKING_COMMON_POPUP, the event T1 pending flag, the cheat.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_ranking_common.gd [shot_dir]
extends Node

const T := ProtoEnum.ranking.RankingType
const ME := 777012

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


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


## 20 players, scores falling from 9 M; me at `myIndex` (-1: not listed)
static func _users(myIndex: int) -> Array:
	var out := []
	for i in 20:
		var uid := ME if i == myIndex else 900000 + i
		out.append({userID = uid, userName = "Royal %d" % (i + 1), score = 9000000 - i * 200000, lastUpdated = 1})
	return out


static func _detail(myIndex: int) -> Dictionary:
	return {type = T.Royal, royal = {commonInfo = {expireTime = int(TimeUtil.now()) + 7200, hasReward = true,
		hasCurrentTable = true, minUser = 10, users = _users(myIndex), rewards = [
			{rankFrom = 1, rankTo = 1, rewards = [{itemId = ItemConstants.ITEM_ID.GOLD, amount = 1000000},
				{itemId = ItemConstants.ITEM_ID.GEM, amount = 50}]},
			{rankFrom = 2, rankTo = 3, rewards = [{itemId = ItemConstants.ITEM_ID.GOLD, amount = 500000}]},
			{rankFrom = 4, rankTo = 10, rewards = [{itemId = ItemConstants.ITEM_ID.GOLD, amount = 200000}]}]}}}


static func _onScreen(c: Control, vp: Vector2) -> bool:
	var r := c.get_global_rect()
	return r.size.x > 0 and r.size.y > 0 and Rect2(Vector2.ZERO, vp).grow(2).encloses(r)


func _tap(target: Control, gp: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = target.get_global_transform().affine_inverse() * gp
	e.global_position = gp
	target.gui_input.emit(e)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = ME
	me["level"] = 50
	me["gold"] = 1000000.0
	me["userName"] = "Tester"
	UserData.currentUserId = ME
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var vp := scene.get_viewport_rect().size
	var m := RankingCommonModule.getInstance()
	var net := m.getNetwork()

	# ── data ──
	_check("no info yet: no icon type", not m.hasInfo() and RankingCommonIcon.create() == null)
	var types := [T.Royal, T.FreeMode, T.NocIndex, T.Guild, T.EventT1, T.EndlessBossPower, T.EndlessBossMemberShip]
	var infos := []
	EventBus.addListenerToNode(scene, RankingCommonConstants.Event.Info, func(d): infos.append(d))
	_check("RANKING_INFO handled", net.onGameMessage(ProtoCmd.RANKING_INFO, _proto(ProtoCmd.RANKING_INFO,
		"ranking.ResponseRankingInfo", {priorityType = T.Royal, types = types})))
	_check("info: priority royal, 7 types, event", m.hasInfo() and m.getPriorityType() == T.Royal
		and m.getDisplayTypes() == types and infos.size() == 1)
	_check("royal asked (one at a time)", not net.canSendCmd(ProtoCmd.RANKING_DETAIL_INFO))
	_check("royal not available before its detail", not m.isDisplayTypeAvailable(T.Royal))
	var details := []
	EventBus.addListenerToNode(scene, RankingCommonConstants.Event.DetailInfo, func(d): details.append(d))
	_check("RANKING_DETAIL_INFO handled", net.onGameMessage(ProtoCmd.RANKING_DETAIL_INFO, _proto(
		ProtoCmd.RANKING_DETAIL_INFO, "ranking.ResponseRankingDetailInfo", _detail(4))))
	var info = m.getRoyalCommonInfo()
	_check("detail: 20 users, 3 reward ranges, flag reset", info is Dictionary and info.users.size() == 20
		and info.rewards.size() == 3 and int(info.users[4].userID) == ME and int(info.users[0].score) == 9000000
		and net.canSendCmd(ProtoCmd.RANKING_DETAIL_INFO) and details.size() == 1)
	_check("royal available, priority, red dot", m.isDisplayTypeAvailable(T.Royal)
		and m.getAvailablePriorityType() == T.Royal and m.hasReddotByType(T.Royal) and m.hasAnyReddot())
	_check("NocIndex locked offline (feature off)", not m.isDisplayTypeAvailable(T.NocIndex))
	_check("icon class by type", RankingCommonIcon.getCCSClassName(T.FreeMode) == "RankingCommonFreemodeIcon"
		and RankingCommonIcon.getCCSClassName(T.EventT1, 30) == "RankingCommonEvent30Icon"
		and RankingCommonIcon.getCCSClassName(T.EndlessBossMemberShip) == "RankingCommonEndlessBossIcon"
		and RankingCommonIcon.getCCSClassName() == "RankingCommonRoyalIcon"
		and RankingCommonIcon.getCCSClassName(null) == "")
	_check("rewards by rank", RankingCommonRoyalMilestone.getRewardsByRank(1, info.rewards).size() == 2
		and RankingCommonRoyalMilestone.getRewardsByRank(7, info.rewards).size() == 1
		and RankingCommonRoyalMilestone.getRewardsByRank(11, info.rewards).is_empty()
		and RankingCommonRoyalMilestone.getRewardsByRank("1000+", info.rewards).is_empty())
	_check("titles by rank", RankingCommonRoyalMilestone.getTitleKeyByRank(2) == "txt_ranking_royal_title_top_2"
		and RankingCommonRoyalMilestone.getTitleKeyByRank(500) == "txt_ranking_royal_title_top_4"
		and RankingCommonRoyalMilestone.getTitleKeyByRank("1000+") == "txt_ranking_royal_title_top_5")

	# ── icon ──
	var icon := RankingCommonIcon.create()
	scene.add_child(icon)
	icon.position = Vector2(vp.x - 120, 300)
	await get_tree().process_frame
	_check("icon: royal layout, 100x90, visible", icon._ccsClassName == "RankingCommonRoyalIcon" and icon.visible
		and icon.size == RankingCommonIcon.ICON_SIZE and m.getIcon() == icon)
	_check("icon: rank 5, red dot, time", (icon.ui("_labelRank") as Label).text == "5" and icon.ui("_labelRank").visible
		and icon.ui("_imgReddot").visible and icon.ui("_labelTimeRemain").visible
		and (icon.ui("_labelTimeRemain") as Label).text != "")
	var btnR: Control = icon.ui("_btnRanking")
	var c: Vector2 = btnR.get_global_rect().get_center()
	_check("icon: button centred in its rect", icon.get_global_rect().grow(1).has_point(c)
		and absf(c.x - icon.get_global_rect().get_center().x) < 2)
	await _shot("ranking_common_icon")

	# ── popup (icon tap) ──
	icon.onBtnRankingClicked()
	var popup := m.getPopup() as RankingCommonPopup
	_check("icon tap: the hub popup, red dot off", popup != null and not icon.ui("_imgReddot").visible)
	await get_tree().create_timer(0.6).timeout
	var tabs := popup.getTabButtons()
	_check("tabs: royal first, free mode, no NocIndex (locked), one endless boss at most",
		tabs.size() >= 2 and tabs[0].getType() == T.Royal and popup.getTabs().has(T.FreeMode)
		and not popup.getTabs().has(T.NocIndex) and not popup.getTabs().has(T.EndlessBossMemberShip))
	var bar: Control = popup.ui("_layoutBtn")
	var allIn := true
	for t in tabs:
		var img: Control = t.ui("_imgButton")
		allIn = allIn and _onScreen(img, vp) and bar.get_global_rect().grow(40).encloses(img.get_global_rect())
	_check("tabs inside the bar, left to right", allIn and tabs[0].position.x < tabs[tabs.size() - 1].position.x)
	var choose: Control = popup.ui("_imgChoose")
	_check("choose frame under the royal tab", choose.visible
		and absf(choose.get_global_rect().get_center().x - tabs[0].ui("_imgButton").get_global_rect().get_center().x) < 2)
	_check("royal tab: green name, red dot", Utility._settings(tabs[0].ui("_txtName")).font_color.is_equal_approx(
		RankingCommonButtonTab.COLOR_NAME_ON) and tabs[0].ui("_imgReddot").visible)
	var royal := popup.getCurrentView() as RankingCommonRoyalPopup
	_check("royal view mounted", popup.getCurrentType() == T.Royal and royal != null)
	var imgPopup: Control = royal.ui("_imgPopup")
	_check("royal frame on screen above the bar", _onScreen(imgPopup, vp)
		and imgPopup.get_global_rect().end.y <= bar.get_global_rect().position.y + 40)
	_check("podium + 17 rows + my row 5", royal.getTopMilestone(1).visible and royal.getTopMilestone(3).visible
		and royal.getListRows().size() == 17 and royal.hasMyRank()
		and (royal.getMyRankMilestone().ui("_txtRank") as Label).text == "5"
		and not royal.getMyRankMilestone().isNoneVisible())
	var top1 := royal.getTopMilestone(1)
	_check("top 1: name, title, 2 rewards", (top1.ui("_txtUserName") as Label).text == "Royal 1"
		and (top1.ui("_txtUserTitle") as Label).text.begins_with("-") and top1.getRewardNodes().size() == 2)
	_check("row 4: 1 reward, row 11: none", royal.getListRows()[0].get_child(0).getRewardNodes().size() == 1
		and royal.getListRows()[7].get_child(0).getRewardNodes().is_empty())
	_check("notes: update time; no join note when listed", royal.ui("_txtNote").getString().contains("21:00")
		and not royal.ui("_txtNote1").visible)
	var embClose: Control = royal.ui("_btnClose")
	_check("royal close button used, the hub's hidden", embClose.visible and not popup._btnClose.visible)
	await _shot("ranking_common_royal")

	# reward hint over the hub
	var cell: ItemCell = top1.getRewardNodes()[0]
	popup.showItemHintAtNode(cell.getID(), cell.getImgItem(), 30)
	await get_tree().process_frame
	_check("reward hint shown", popup._hintDelegate.getHint() != null and popup._hintDelegate.getHint().visible)
	popup.hideItemHint()

	# not listed: poorer than the last (join note) / richer ("?")
	m.onDetailInfoResponse(_detail(-1))
	await get_tree().process_frame
	royal = popup.getCurrentView() as RankingCommonRoyalPopup
	var mine := royal.getMyRankMilestone()
	_check("not listed, poorer: 1000+, join note", not royal.hasMyRank() and royal.getMissingGold() > 0
		and (mine.ui("_txtRank") as Label).text == "1000+" and royal.ui("_txtNote1").visible
		and royal.ui("_txtNote1").getString().contains("20") and not mine.isNoneVisible())
	await _shot("ranking_common_royal_join")
	me["gold"] = 8000000.0
	m.onDetailInfoResponse(_detail(-1))
	await get_tree().process_frame
	royal = popup.getCurrentView() as RankingCommonRoyalPopup
	mine = royal.getMyRankMilestone()
	_check("not listed, richer: ?, none state, no join note", mine.isNoneVisible()
		and (mine.ui("_txtRank") as Label).text == "?" and not royal.ui("_txtNote1").visible)
	mine._onInfoClicked()
	_check("none info call-out", mine.isInfoCallOutShown())
	await _shot("ranking_common_royal_none")
	me["gold"] = 1000000.0
	m.onDetailInfoResponse(_detail(4))

	# ── free mode tab ──
	var fm: RankingCommonButtonTab = null
	for t in tabs:
		if is_instance_valid(t) and t.getType() == T.FreeMode:
			fm = t
	popup.selectType(T.FreeMode)
	await get_tree().create_timer(0.3).timeout
	var fv := popup.getCurrentView()
	_check("free mode view embedded (table or welcome)", fv is PopupBehavior and popup.getCurrentType() == T.FreeMode)
	if fv is PopupBehavior:
		_check("free mode: black layer off, no own close", (fv._bgr == null or not fv._bgr.visible)
			and not fv._closeEnabled)
	popup.syncData()
	_check("free mode tab selected, choose frame follows", popup.getTabButtons().any(
		func(t): return t.getType() == T.FreeMode and t.isSelected()))
	await _shot("ranking_common_freemode")

	# ── NocIndex tab (forced: not listed offline) ──
	popup.selectType(T.NocIndex)
	await get_tree().create_timer(0.3).timeout
	var nv := popup.getCurrentView()
	_check("NocIndex tab embedded", nv is NocIndexRankingTab)
	if nv is NocIndexRankingTab:
		var entry: Control = nv._btnRankingCommonEntry
		_check("NocIndex empty: entry button under the text", entry != null and entry.visible
			and entry.get_global_rect().position.y >= (nv.ui("_txtEmpty") as Control).get_global_rect().end.y - 1)
		var panelTop: Control = nv.ui("_panelContainer")
		_check("NocIndex panel from the top", panelTop.get_global_rect().position.y < vp.y * 0.1)
	await _shot("ranking_common_nocindex")

	# ── endless boss view (no data: built without its layer) ──
	var eb := m.createRankingView(T.EndlessBossPower)
	_check("endless boss view embeddable", eb is EndlessBossRankingPopup and eb._rankingCommonEmbedded)
	if eb:
		eb.free()

	# ── back to royal, outside tap closes ──
	popup.selectType(T.Royal)
	await get_tree().process_frame
	royal = popup.getCurrentView() as RankingCommonRoyalPopup
	var inside: Vector2 = royal.ui("_imgPopup").get_global_rect().get_center()
	_check("content hit test", popup.isTouchOnContent(inside) and popup.isTouchOnContent(
		bar.get_global_rect().get_center()) and not popup.isTouchOnContent(Vector2(4, 4)))
	_tap(popup._layoutPopup, inside)
	await get_tree().process_frame
	_check("tap on content keeps it", is_instance_valid(popup) and not popup._isHiding)
	_tap(popup._layoutPopup, Vector2(4, 4))
	await get_tree().create_timer(0.6).timeout
	_check("tap outside closes", not is_instance_valid(popup) or not popup.is_inside_tree())
	_check("module popup cleared", m.getPopup() == null)

	# ── embedded close button / HIDE_RANKING_COMMON_POPUP ──
	popup = m.showPopup() as RankingCommonPopup
	await get_tree().create_timer(0.6).timeout
	(popup.getCurrentView().ui("_btnClose") as BaseButton).pressed.emit()
	await get_tree().create_timer(0.6).timeout
	_check("royal close button closes the hub", not is_instance_valid(popup))
	popup = m.showPopup() as RankingCommonPopup
	await get_tree().create_timer(0.6).timeout
	EventBus.dispatchCustomEvent(CustomEvent.HIDE_RANKING_COMMON_POPUP)
	await get_tree().create_timer(0.6).timeout
	_check("HIDE_RANKING_COMMON_POPUP hides it", not is_instance_valid(popup))

	# ── event T1 pending flag, icon refresh ──
	m._markEventT1InfoPending()
	_check("event T1 pending: no event red dot", m.isEventT1InfoPending() and not m.hasReddotByType(T.EventT1))
	m.onEventT1InfoResponse()
	_check("event T1 info: pending off", not m.isEventT1InfoPending())

	# ── cheat ──
	RankingCommonModule.cheatAddFullData(true, T.Royal)
	_check("cheat: info + 20 bots", m.hasInfo() and m.getRoyalCommonInfo().users.size() == 20)
	RankingCommonModule.cheatAddFullData(false)
	_check("cheat off: cleared", not m.hasInfo() and m.getRoyalCommonInfo() == null)
	await get_tree().process_frame
	_check("icon hidden without info", not icon.visible)
	scene.queue_free()
	await get_tree().process_frame
	return _fail
