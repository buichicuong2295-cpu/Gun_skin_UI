## EndlessBossRankingPopup — ported from src/game/endless-boss/view/ranking/EndlessBossRankingPopup.js
## (+ timerBehavior) The ranking tab: power / membership ranking tabs, title (group or membership card icon), time
## left, the top 3, ranks 4+ in a list, my row (tap = scroll to me + pop), the note; empty view when no ranking;
## "finished" + continue once the table ended; a pending reward is claimed then shown (rewards popup). Embedded in the
## ranking-common hub (_rankingCommonEmbedded): no show effect, the active ranking tab auto selected on the table
## responses until the user picks one.
## btnTool (non-live only) opens EndlessBossRankingCheat over the layout.
class_name EndlessBossRankingPopup
extends EndlessBossTab

var _data: RankingDataBehavior = null
var _users: Array = []
## endless_boss.ResponseRankingClaim
var _lastFinishedResponse = null
var _btnTabs: Array = []
var _userTop1: EndlessBossRankingMilestone = null
var _userTop2: EndlessBossRankingMilestone = null
var _userTop3: EndlessBossRankingMilestone = null
var _myRank: EndlessBossRankingMilestone = null
var _rankingEmpty: EndlessBossRankingEmpty = null
var _grid: EndlessBossUi.Grid = null
var _hint: ItemHintDelegate = null
var _iconOriginalSize := Vector2.ZERO
var _layoutPopupOriginalX := 0.0
var _exp := 0.0
var _timer: Timer = null
var _laidOut := false
## set by RankingCommonPopup when it embeds this tab (no show effect, no endless boss layer)
var _rankingCommonEmbedded := false
var _rankingTabManualSelected := false
var _rankingTabAutoSelecting := false


static func create() -> EndlessBossRankingPopup:
	var p := EndlessBossRankingPopup.new()
	p.syncAllChild(Ccs.EndlessBossRankingPopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initPopup()
	return p


func _initPopup() -> void:
	_iconOriginalSize = (ui("_iconRanking") as Control).size
	_hint = ItemHintDelegate.new(self)
	_userTop1 = EndlessBossRankingMilestone.adoptFrom(ui("_userTop1"), 1)
	_userTop2 = EndlessBossRankingMilestone.adoptFrom(ui("_userTop2"), 2)
	_userTop3 = EndlessBossRankingMilestone.adoptFrom(ui("_userTop3"), 3)
	_myRank = EndlessBossRankingMilestone.adoptFrom(ui("_myRank"), 0)
	_rankingEmpty = EndlessBossRankingEmpty.adoptFrom(ui("_rankingEmpty"))
	(ui("_imgBgEmpty") as Control).visible = false
	(ui("_txtFinished") as Label).text = Localization.text("txt_endless_boss_finished")
	(ui("btnTool") as Control).visible = not GC.isLive()
	GameUtils.initPressableWidget(ui("btnTool"), _onTools)
	(ui("_layoutFinished") as Control).visible = false
	GameUtils.initPressableWidget(ui("_imgContinue"), _onBtnContinue)
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_RANKING_INFO, func(_d): _onInfoResponse())
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_RANKING_CLAIM, _onClaimSuccess)
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_RANKING_TABLE, func(_d): _onResponseTable())
	_initTabs()
	visible = false


func _onTools() -> void:
	var popup := EndlessBossRankingCheat.create()
	ui("_layoutPopup").add_child(popup)
	popup.show_popup()


func _initTabs() -> void:
	_btnTabs = [EndlessBossRankingTabButton.adoptFrom(ui("_btnRanking1")), EndlessBossRankingTabButton.adoptFrom(ui("_btnRanking2"))]
	var rankingData := EndlessBossManager.getInstance().getData().getAllRankingData()
	_syncTabsVisible(rankingData)
	for i in mini(_btnTabs.size(), rankingData.size()):
		_btnTabs[i].setRankingData(rankingData[i])
		_btnTabs[i].setPressCallback(_onBtnTabPressed)


## the tabs show with 2 rankings of which one at least has something (a table, a reward, players)
func _syncTabsVisible(rankingData = null) -> void:
	if not hasUi("_panelTabs"):
		return
	if rankingData == null:
		rankingData = EndlessBossManager.getInstance().getData().getAllRankingData()
	(ui("_panelTabs") as Control).visible = rankingData.size() >= 2 and _hasAnyAvailableRankingData(rankingData)


static func _hasAnyAvailableRankingData(rankingData: Array) -> bool:
	for d in rankingData:
		if d and (d.hasCurrentTable() or d.hasReward() or d.getNumUser() > 0):
			return true
	return false


func _onBtnTabPressed(tab) -> void:
	if tab.getRankingType() == EndlessBossManager.getInstance().getCurrentRankingType():
		return
	if not _rankingTabAutoSelecting:
		_rankingTabManualSelected = true
	for btn in _btnTabs:
		btn.setSelected(btn == tab)
	# (the tab button sets the type only when this popup is the manager's ranking popup)
	if EndlessBossManager.getInstance().getCurrentRankingType() != tab.getRankingType():
		setRankingType(tab.getRankingType())


## onEnter: the list needs the laid out popup
func _ready() -> void:
	EndlessBossManager.getInstance().setRankingPopup(self)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_layoutPopupOriginalX = (ui("_panelContainers") as Control).position.x
	_initTableView()
	_laidOut = true
	if not _rankingCommonEmbedded:
		selectDefaultTab()
	elif _data:
		_syncData()


func _exit_tree() -> void:
	if EndlessBossManager.getInstance().getRankingPopup() == self:
		EndlessBossManager.getInstance().setRankingPopup(null)


## _pnl from 20 px under the note down to my row
func _initTableView() -> void:
	var pnl: Control = ui("_pnl")
	var top := EventUiUtils.getPos(ui("_txtNote")).y - 20
	var bottom := EventUiUtils.getPos(ui("_nodeMe")).y + EndlessBossRankingMilestone.SIZE.y * 0.45
	var ph := (pnl.get_parent() as Control).size.y
	pnl.size.y = maxf(0, top - bottom)
	pnl.position.y = ph - top
	var cell := Vector2(pnl.size.x, EndlessBossRankingMilestone.SIZE.y)
	var createCell := func():
		var holder := Control.new()
		holder.size = cell
		holder.custom_minimum_size = cell
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		var slot := EndlessBossRankingMilestone.create()
		# Cocos (width / 2, SIZE.height / 2): the row's anchor point there
		slot.position = cell * 0.5 - slot.pivot_offset
		holder.add_child(slot)
		holder.set_meta(&"slot", slot)
		return holder
	var updateCell := func(holder, idx):
		var slot: EndlessBossRankingMilestone = holder.get_meta(&"slot")
		slot.reset()
		if idx < _users.size():
			slot.setInfo(_users[idx], idx + 1 + 3)
	var tv: Control = ui("_tableView")
	tv.size = pnl.size if tv.get_parent() == pnl else tv.size
	_grid = EndlessBossUi.Grid.new(tv, cell, createCell, updateCell)
	_grid.setMaxColumn(1, 0)


func setStatusFinished() -> void:
	(ui("_imgTimer") as Control).visible = true
	var txt: Label = ui("_txtRemainTime")
	txt.text = Localization.text("TXT_ENDED")
	txt.visible = true
	txt.modulate.a = 1


func playEffectShow() -> void:
	var pc: Control = ui("_panelContainers")
	EndlessBossUi._killTween(pc, &"_ebShow")
	pc.position.x = _layoutPopupOriginalX + pc.size.x
	var t := pc.create_tween()
	pc.set_meta(&"_ebShow", t)
	t.tween_property(pc, "position:x", _layoutPopupOriginalX, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func onTut() -> void:
	var type := EndlessBossManager.getInstance().getCurrentRankingType()
	EndlessBossRankingTut.showPopup(type != ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership)


func claimSuccess() -> void:
	if not _lastFinishedResponse or not _data:
		return
	var myRank := _data.getMyRank()
	var popup := EndlessBossRankingRewardsPopup.showPopup()
	if myRank:
		popup.setUserInfo(myRank)
	Sound.playSoundEffect(SoundEffects.endless_boss_ranking_top)


## (embedded in the ranking hub there is no boss layer: enter the boss mode, then its home)
func _onBtnContinue() -> void:
	var manager := EndlessBossManager.getInstance()
	var layer = manager.getLayer()
	if layer:
		layer.gotoHomeTab()
		return
	manager.getNetwork().sendEnterRequest(func():
		var l = manager.getLayer()
		if l:
			l.gotoHomeTab())
	EventBus.dispatchCustomEvent(CustomEvent.ENDLESS_BOSS_HAND_TAP, null)


func setRankingType(type: int) -> void:
	var mgr := EndlessBossManager.getInstance()
	mgr.setCurrentRankingType(type)
	var endlessBossData := mgr.getData()
	_data = endlessBossData.getRankingData(type)
	if not _data:
		_data = endlessBossData.addRankingData(type)
	if not _data:
		return
	_data.updateLastScore()
	if _data.hasReward():
		mgr.getNetwork().sendRankingClaimRequest(type)
	syncData()
	if not _rankingCommonEmbedded:
		playEffectShow()
	EventBus.dispatchCustomEvent(CustomEvent.ENDLESS_BOSS_RANKING_CHANGE_TAB, false)


## ENDLESS_BOSS_RANKING_INFO: the data of the current type again (a reward -> claimed)
func _onInfoResponse() -> void:
	if not is_instance_valid(self):
		return
	var currentType := EndlessBossManager.getInstance().getCurrentRankingType()
	_data = EndlessBossManager.getInstance().getData().getRankingData(currentType)
	if not _data:
		return
	if _data.hasReward():
		EndlessBossManager.getInstance().getNetwork().sendRankingClaimRequest(currentType)
	_syncData()


func syncData() -> void:
	_syncData()


func showRankingEmpty() -> void:
	(ui("_imgPopup") as Control).visible = false
	(ui("_imgBgEmpty") as Control).visible = true
	_rankingEmpty.visible = true
	_rankingEmpty.show_popup()
	(ui("_imgTimer") as Control).visible = false
	(ui("_layoutTitle") as Control).visible = false


func setSelected(isSelected: bool) -> void:
	super(isSelected)
	if isSelected:
		updateStatus()
		if _endlessBossLayer:
			_endlessBossLayer.enableInfoIconCallback(onTut)
	visible = isSelected


## ENDLESS_BOSS_RANKING_CLAIM (endless_boss.ResponseRankingClaim)
func _onClaimSuccess(response) -> void:
	_lastFinishedResponse = null
	if not is_instance_valid(self) or not response:
		return
	_syncData()
	var rewards: Array = response.get("rewards", []) if response is Dictionary else []
	(ui("_layoutFinished") as Control).visible = false
	if rewards.size() > 0:
		_lastFinishedResponse = response
	else:
		(ui("_layoutFinished") as Control).visible = true
		var s := ""
		if _data and _data.getNumUser() < _data.getMinUserRanking():
			s = Localization.text("txt_event_ranking_note").replace("{1}", str(_data.getMinUserRanking()))
		(ui("_txtNote") as Label).text = s
	claimSuccess()


func _onResponseTable() -> void:
	if is_instance_valid(self):
		_autoSelectDefaultTabIfNeeded()
		_syncData()


func _syncData() -> void:
	_syncTabsVisible()
	if not _data:
		return
	if not _data.hasCurrentTable() and not _data.hasReward() and _data.getNumUser() <= 0:
		showRankingEmpty()
		return
	(ui("_imgBgEmpty") as Control).visible = false
	_rankingEmpty.visible = false
	(ui("_imgPopup") as Control).visible = true
	(ui("_layoutTitle") as Control).visible = true
	(ui("_imgTimer") as Control).visible = true
	if _data.hasCurrentTable():
		setEXP(_data.getEXP())
	else:
		(ui("_imgTimer") as Control).visible = false
	_syncMilestones()
	_syncTopUsers()
	if _grid:
		_grid.reloadData(_users.size())
	hideHint()
	updateStatus()
	_updateTitle()


func _updateTitle() -> void:
	var txt: Label = ui("_txtTitle")
	var icon: TextureRect = ui("_iconRanking")
	txt.text = EndlessBossUtils.getFullTitleRanking(_data.getType(), _data.getGroupId())
	txt.size.x = txt.get_combined_minimum_size().x
	if _data.getType() == ProtoEnum.common.RankingType.RankingTypeEndlessBossMembership:
		Utility.reloadImageTexture(icon, MemberShipModule.getInstance().getCurrentCardIcon()["normalIcon"])
		MemberShipUtils.applyIconSpine(icon, MemberShipData.getInstance().getCurrentMemberId(), true)
		EventUiUtils.setX(txt, (ui("_imgTitle") as Control).size.x * 0.02)
		EventUiUtils.setX(icon, EventUiUtils.getPos(txt).x + txt.size.x + 5)
		var ts := icon.texture.get_size() if icon.texture else _iconOriginalSize
		icon.scale = Vector2.ONE * minf(_iconOriginalSize.x / ts.x, _iconOriginalSize.y / ts.y)
	else:
		Utility.reloadImageTexture(icon, EndlessBossUtils.getImgIconTitleRanking(_data.getGroupId()))
		icon.scale = Vector2.ONE
		EventUiUtils.setX(icon, 0)
		EventUiUtils.setX(txt, icon.size.x * 1.025)


func _syncMilestones() -> void:
	_myRank.visible = false
	if not _data:
		return
	_users = _data.getRankingUsers()
	var myRank := _data.getMyRank()
	if myRank:
		_myRank.visible = true
		_myRank.setInfo(myRank, myRank.getRank())
		_myRank.setIsMe(true)
		_myRank.setSwallowTouchesBG(true)
		_myRank.setTouchCallback(_onMyRankTouched)


func _onMyRankTouched() -> void:
	var me := _myRank.getInfo()
	if not me:
		return
	if me.getRank() >= 4 and _grid:
		var duration := 0.5
		_grid.list.scroll_to((me.getRank() - 4) * EndlessBossRankingMilestone.SIZE.y, duration)
		get_tree().create_timer(duration).timeout.connect(func():
			if is_instance_valid(self):
				popupMe())
	else:
		popupMe()


func popupMe() -> void:
	if not _myRank or not _myRank.getInfo():
		return
	var top = getUserWidget(_myRank.getInfo().getRank())
	if top and top.visible:
		top.zoom_pop()


func getUserWidget(rank: int):
	match rank:
		1: return _userTop1
		2: return _userTop2
		3: return _userTop3
	if _grid and rank - 4 >= 0 and rank - 4 < _grid.getCells().size():
		return _grid.getCells()[rank - 4].get_meta(&"slot")
	return null


func _syncTopUsers() -> void:
	var tops := [_userTop1, _userTop2, _userTop3]
	for i in 3:
		var user = _users[i] if i < _users.size() else null
		tops[i].visible = user != null
		if user:
			tops[i].setInfo(user, i + 1)
	_users = _users.slice(3)


func updateStatus() -> void:
	if not _data:
		if _laidOut:
			selectDefaultTab()
		return
	var finished: Control = ui("_layoutFinished")
	if _data.hasReward():
		finished.visible = not _myRank.hasReward()
	else:
		finished.visible = not _data.hasCurrentTable() and _data.getNumUser() > 0
	var s := EndlessBossUtils.getTipsRanking(_data.getType())
	if _data.getNumUser() < _data.getMinUserRanking():
		s = Localization.text("txt_event_ranking_note").replace("{1}", str(_data.getMinUserRanking()))
	var note: Label = ui("_txtNote")
	note.text = s
	TextUtils.fitTextWidth(note, 520)


## embedded: the table responses pick the active tab until the user chose one
func _autoSelectDefaultTabIfNeeded() -> void:
	if not _rankingCommonEmbedded or _rankingTabManualSelected:
		return
	selectDefaultTab()


## a reward to claim first, else the active ranking ending first (an ended one only as a fallback), else the first
func selectDefaultTab() -> void:
	var mgr := EndlessBossManager.getInstance()
	mgr.setCurrentRankingType(ProtoEnum.common.RankingType.RankingTypeNone)
	var rankingData := mgr.getData().getAllRankingData()
	var tab = null
	if rankingData.size() >= 2:
		var minExp: RankingDataBehavior = null
		var fallback: RankingDataBehavior = null
		for r in rankingData:
			if r and r.hasReward():
				minExp = r
				break
			elif r and r.hasCurrentTable():
				if fallback == null:
					fallback = r
				if _isRankingDataActive(r) and (minExp == null or r.getEXP() < minExp.getEXP()):
					minExp = r
		if minExp == null:
			minExp = fallback
		if minExp:
			for t in _btnTabs:
				if t.getRankingType() == minExp.getType():
					tab = t
		else:
			tab = _btnTabs[0]
	elif rankingData.size() == 1:
		# one ranking: the tabs are hidden (the JS presses the first, not bound, tab)
		setRankingType(rankingData[0].getType())
		return
	else:
		tab = _btnTabs[0]
	if tab:
		_rankingTabAutoSelecting = true
		_onBtnTabPressed(tab)
		_rankingTabAutoSelecting = false


static func _isRankingDataActive(rankingData: RankingDataBehavior) -> bool:
	if not rankingData or not rankingData.hasCurrentTable():
		return false
	return rankingData.getEXP() > Time.get_unix_time_from_system()


# ──────────────────────── hints ────────────────────────

func showHintAtNode(itemId: int, node: CanvasItem, offsetY: float) -> void:
	_hint.showItemHintAtNode(itemId, 5, node, offsetY)


func hideHint() -> void:
	_hint.hideItemHint()


func isShowingHint() -> bool:
	var h := _hint.getHint()
	return h != null and h.visible


# ──────────────────────── timerBehavior ────────────────────────

func setEXP(expSecond: float) -> void:
	_exp = expSecond
	var t := _exp - Time.get_unix_time_from_system()
	if t <= 0:
		onTimeExpired()
		return
	var lbl: Label = ui("_txtRemainTime")
	lbl.visible = true
	lbl.text = TimeUtil.formatCountdownTime(t)
	if not is_instance_valid(_timer):
		_timer = Timer.new()
		_timer.wait_time = 0.5
		_timer.timeout.connect(_updateRemainTime)
		add_child(_timer)
	if _timer.is_inside_tree():
		_timer.start()
	else:
		_timer.autostart = true  # starts when it enters the tree


func _updateRemainTime() -> void:
	var t := _exp - Time.get_unix_time_from_system()
	if t <= 0:
		onTimeExpired()
	else:
		(ui("_txtRemainTime") as Label).text = TimeUtil.formatCountdownTime(t)


func onTimeExpired() -> void:
	if is_instance_valid(_timer):
		_timer.stop()
	setStatusFinished()
