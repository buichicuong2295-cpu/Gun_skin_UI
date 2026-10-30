## NocIndexRankingTab — ported from src/game/mini-game/menu/nocindex/view/ranking/NocIndexRankingTab.js
## (+ NocIndexRankSlot.js: NocIndexRankSlotBehavior and its 5 widgets as the inner class RankSlot)
## Daily asset ranking: podium top 1/2/3, list rank 4+ (ScrollList), my sticky row (tap = scroll to me + pop),
## rewards per rank (hint on tap), "fewer than N players: no reward" note, "waiting for the final result" after the
## reset time, the closed table + "Nhận" button while a daily reward waits, top / bottom jump buttons.
## btnTool (dev builds only): the ranking cheat popup (NocIndexRankingCheat) over the whole screen.
class_name NocIndexRankingTab
extends BaseNode

const SLOT_GAP := 8.0
const REMAIN_TICK := 0.25
const SCROLL_TO_ME_DUR := 0.3
const SCROLL_TO_EDGE_DUR := 0.35
const SCROLL_EDGE_EPS := 2.0
const POP_DUR := 0.5
const MIN_PLAYERS_FOR_REWARD := 5
const CANDLE_ICON_TAG := "<img src=#icons/icon_tokennen.png width=40 height=40>"
## the "go to NocIndex" button under the empty text when embedded in RankingCommonPopup
const ENTRY_BUTTON_TEXTURE := "btn_direct_yellow.png"
const ENTRY_BUTTON_GAP := 14.0

var _users: Array = []
var _list: ScrollList = null
var _nodeTop1: RankSlot = null
var _nodeTop2: RankSlot = null
var _nodeTop3: RankSlot = null
var _nodeMine: RankSlot = null
var _podiumInitY := 0.0
var _myRank := 0
var _hasRenderedBoard := false
var _renderedPending := false
var _endRankingHandled := false
var _watchResetTs := 0.0
var _hintDelegate: ItemHintDelegate = null
var _remainTimer: Timer = null
var _claimTween: Tween = null
var _claimScale := Vector2.ONE
## embedded in RankingCommonPopup: the entry button under the empty text, the claim goes through the scene
var _rankingCommonEntryEnabled := false
var _btnRankingCommonEntry: TextureButton = null


static func adoptFrom(placeholder: Control) -> NocIndexRankingTab:
	var t := NocIndexRankingTab.new()
	EventUiUtils.adopt(t, placeholder)
	NocIndexUi.preferOwnNodes(t)
	t._nodeTop1 = RankSlot.adoptFrom(t.ui("_nodeTop1"), "top")
	t._nodeTop2 = RankSlot.adoptFrom(t.ui("_nodeTop2"), "top")
	t._nodeTop3 = RankSlot.adoptFrom(t.ui("_nodeTop3"), "top")
	t._nodeMine = RankSlot.adoptFrom(t.ui("_nodeMine"), "row")
	t._hintDelegate = ItemHintDelegate.new(t, 50)
	(t.ui("_btnClaimGift") as Control).visible = false
	return t


## the ranking cheat button (btnTool): non-live builds only
func _initCheatTool() -> void:
	var btn: Control = ui("btnTool")
	var dev := not GC.isLive()
	btn.visible = dev
	if not dev:
		return
	if hasUi("lbTool"):
		(ui("lbTool") as Label).text = "Cheat"
	NocIndexUi.pressable(btn, _onTools)


## added over the whole screen (JS: the running scene, z 10001)
func _onTools() -> void:
	PopupManager.showLayer(NocIndexRankingCheat.create(), "NocIndexRankingCheat")


func showItemHintAtNode(itemId: int, autoHide, node: CanvasItem, offsetY: float = 0) -> void:
	_hintDelegate.showItemHintAtNode(itemId, autoHide if autoHide != null else 0, node, offsetY)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnClaimGift"):
		_onClaimGiftClicked()


## the panel is 100 px taller than the body; the users area fills under the podium down to the bottom
func fit(sz: Vector2) -> void:
	var panel: Control = ui("_panelContainer")
	NocIndexUi.setPanelSize(panel, Vector2(panel.size.x, sz.y + 100))
	var imgTop: Control = ui("_imgTop")
	UIUtils.setCocosWidth(imgTop, sz.x)
	var users: Control = ui("_layoutUsers")
	var list: Control = ui("_layoutList")
	var top: Control = ui("_panelTop")
	var listTopGap := list.position.y  # list top under the users area top (Cocos: height - list.y)
	# _layoutUsers (anchor 0.5, 1): from under _panelTop to the panel bottom
	users.anchor_top = 0
	users.anchor_bottom = 0
	users.offset_top = top.position.y + top.size.y
	users.offset_bottom = panel.size.y
	var btnTop: Control = ui("btnTop")
	btnTop.position.y = 50 - btnTop.pivot_offset.y
	var mine: Control = _nodeMine
	var mineCocosY := users.size.y - mine.position.y
	var mineH := (_nodeMine.ui("_panelContainer") as Control).size.y
	var minY := mineCocosY + mineH * 0.45
	list.anchor_top = 0
	list.anchor_bottom = 0
	list.offset_top = listTopGap
	list.offset_bottom = users.size.y - minY
	var empty: Control = ui("_txtEmpty")
	empty.position.y = list.position.y + list.size.y * 0.5 - empty.size.y * 0.5
	empty.setString(Localization.text("txt_noc_index_ranking_empty").replace("{icon}", CANDLE_ICON_TAG))
	(ui("_txtWaitingFinal") as Control).visible = false
	# the design y (anchor 0.87 of _panelTop) is read before the anchors move: anchor_top / anchor_bottom keep the
	# offsets, so the podium jumped above _panelTop (y -39) whenever the note line showed
	var podium: Control = ui("_panelUserTop")
	var podiumRect := Rect2(podium.position, podium.size)
	podium.anchor_top = 0
	podium.anchor_bottom = 0
	podium.position = podiumRect.position
	podium.size = podiumRect.size
	_podiumInitY = podium.position.y
	_watchResetTs = NocIndexData.getInstance().getRankingResetTs()
	_refreshPodiumAndList()
	_buildList()
	EventBus.addListenerToNode(self, NocIndexConstants.Event.RankingUpdated, func(_d):
		_onRankingSnapshot()
		_refreshList()
		_wireDailyClaim())
	EventBus.addListenerToNode(self, NocIndexConstants.Event.InfoLoaded, func(_d):
		_onRankingSnapshot()
		_refreshList()
		_wireDailyClaim())
	_initCheatTool()
	_nodeMine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	NocIndexUi.pressable(_nodeMine.ui("_panelContainer"), _onTapMine)
	NocIndexUi.pressable(ui("btnTop"), func(): _scrollToEdge(true))
	NocIndexUi.pressable(ui("btnBottom"), func(): _scrollToEdge(false))
	_wireDailyClaim()
	_startRemainTime()


func _startRemainTime() -> void:
	_refreshRemainTime()
	if _remainTimer:
		return
	_remainTimer = Timer.new()
	_remainTimer.wait_time = REMAIN_TICK
	add_child(_remainTimer)
	_remainTimer.timeout.connect(_refreshRemainTime)
	_remainTimer.start()


func _refreshRemainTime() -> void:
	var resetTs := NocIndexData.getInstance().getRankingResetTs()
	var ms := maxf(0, resetTs - NocIndexUtils.nowMs())
	(ui("_txtWaitingFinal") as Control).visible = _isWaitingFinal(resetTs, ms, _isInRanking())
	_refreshPodiumY()
	if ms > 0:
		_endRankingHandled = false


func _isWaitingFinal(resetTs: float, remainMs: float, inRanking: bool) -> bool:
	return resetTs > 0 and remainMs <= 0 and not _endRankingHandled and (_hasRenderedBoard or inRanking)


## proof from the server that the period closed (new reset time, or a pending reward)
func _onRankingSnapshot() -> void:
	var data := NocIndexData.getInstance()
	var newTs := data.getRankingResetTs()
	var prevTs := _watchResetTs
	_watchResetTs = newTs
	var rolled := prevTs > 0 and newTs > prevTs
	var pending = data.getPendingDailyRankingReward()
	if not rolled and not pending:
		return
	if _endRankingHandled or (not _hasRenderedBoard and not pending):
		return
	_endRankingHandled = true
	if pending:
		return
	_showEndRankingNotice()


func _showEndRankingNotice() -> void:
	var popup := NocIndexConfirmPopup.create()
	popup.setMessage(Localization.text("txt_noc_index_end_ranking"))
	popup.setSingleYes()
	popup.showPopup()


func _isInRanking() -> bool:
	var data := NocIndexData.getInstance()
	var s = data.getRankingSelf()
	if s and (s.rank > 0 or s.score > 0):
		return true
	for u in data.getUsersRanking():
		if u.getUserID() == UserData.currentUserId:
			return true
	return false


## "Nhận" only while a daily reward waits (touch-me pulse)
func _wireDailyClaim() -> void:
	var btn: Control = ui("_btnClaimGift")
	var pending = NocIndexData.getInstance().getPendingDailyRankingReward()
	btn.visible = pending != null
	if _claimTween:
		_claimTween.kill()
		btn.scale = _claimScale
	else:
		_claimScale = btn.scale
	if pending:
		btn.pivot_offset = btn.size * 0.5
		_claimTween = btn.create_tween().set_loops()
		for st in [[0.1, 0.1], [0.05, 0.1], [0.15, 0.1], [0.0, 0.3]]:
			_claimTween.tween_property(btn, "scale", _claimScale + Vector2.ONE * st[0], st[1])
		_claimTween.tween_interval(1)


func _onClaimGiftClicked() -> void:
	var scene = NocIndexManager.getInstance().getScene()
	if scene:
		scene.claimDailyRankingByUser()
		return
	_claimDailyRankingFromEmbeddedTab()


## embedded (no scene): the server takes the claim in the scene's flow only: close the hub, open the scene on the
## ranking tab, it claims once the session info is in (NocIndexManager.openAndClaimDailyRanking)
func _claimDailyRankingFromEmbeddedTab() -> void:
	if not NocIndexData.getInstance().getPendingDailyRankingReward():
		return
	_hideRankingCommonPopup()
	NocIndexManager.getInstance().openAndClaimDailyRanking()


func _hideRankingCommonPopup() -> void:
	var popup = RankingCommonModule.getInstance().getPopup()
	if popup and popup.has_method(&"hide_popup"):
		popup.hide_popup()


## RankingCommonPopup: the entry button (to the NocIndex scene) shows under the empty text
func setRankingCommonEntryEnabled(enabled: bool) -> void:
	_rankingCommonEntryEnabled = enabled
	if enabled and _btnRankingCommonEntry == null and hasUi("_layoutUsers"):
		var btn := TextureButton.new()
		btn.name = "_btnRankingCommonEntry"
		UIUtils.loadButtonTextures(btn, ENTRY_BUTTON_TEXTURE, ENTRY_BUTTON_TEXTURE, ENTRY_BUTTON_TEXTURE)
		btn.size = btn.texture_normal.get_size() if btn.texture_normal else Vector2(90, 64)
		btn.z_index = 5
		btn.visible = false
		btn.pressed.connect(_onRankingCommonEntryClicked)
		ui("_layoutUsers").add_child(btn)
		_btnRankingCommonEntry = btn
	_syncRankingCommonEntryButton()


func _syncRankingCommonEntryButton() -> void:
	if not _btnRankingCommonEntry:
		return
	var empty: Control = ui("_txtEmpty")
	var v := _rankingCommonEntryEnabled and empty.visible
	_btnRankingCommonEntry.visible = v
	if not v:
		return
	# under the text; above it when the claim button is there
	var b := _btnRankingCommonEntry
	var x := empty.position.x + empty.size.x * 0.5 - b.size.x * 0.5
	var y := empty.position.y + empty.size.y + ENTRY_BUTTON_GAP
	var claim: Control = ui("_btnClaimGift")
	if claim.visible and claim.get_parent() == b.get_parent() and y + b.size.y > claim.position.y - ENTRY_BUTTON_GAP:
		y = empty.position.y - ENTRY_BUTTON_GAP - b.size.y
	b.position = Vector2(x, y)


func _onRankingCommonEntryClicked() -> void:
	_hideRankingCommonPopup()
	NocIndexManager.getInstance().goToMinigame()


## the closed table of a pending reward, else the live one
func _displayUsers() -> Dictionary:
	var data := NocIndexData.getInstance()
	var p = data.getPendingDailyRankingReward()
	if p and p.ranking and not p.ranking.users.is_empty():
		return {users = p.ranking.users, pending = true}
	return {users = data.getUsersRanking(), pending = false}


func _refreshPodiumAndList() -> void:
	var src := _displayUsers()
	var users: Array = src.users
	var hasRanking := not users.is_empty()
	# an empty snapshot right after the period ends keeps the shown table (waiting for the result)
	if not hasRanking and _hasRenderedBoard and not _renderedPending:
		return
	_renderedPending = src.pending
	_refreshNote(0 if src.pending else users.size())
	_applyEmptyState(not hasRanking)
	if not hasRanking:
		_users = []
		_myRank = 0
		return
	_hasRenderedBoard = true
	_bindPodium(_nodeTop1, users[0] if users.size() > 0 else null, 1)
	_bindPodium(_nodeTop2, users[1] if users.size() > 1 else null, 2)
	_bindPodium(_nodeTop3, users[2] if users.size() > 2 else null, 3)
	_users = users.slice(3)
	var myRank := 0
	for i in users.size():
		if users[i].getUserID() == UserData.currentUserId:
			myRank = i + 1
			break
	_myRank = myRank
	_nodeMine.visible = myRank > 0
	if myRank > 0:
		_nodeMine.setHintProvider(self)
		_nodeMine.setInfo(users[myRank - 1], myRank)


func _refreshNote(count: int) -> void:
	var required := _minPlayersForReward()
	var note: Label = ui("_txtNote")
	note.text = StrUtils.formatStr(Localization.text("txt_noc_index_ranking_note"), [required])
	note.visible = count > 0 and count < required
	_refreshPodiumY()


## the podium drops to the bottom of _panelTop when no note / waiting line shows
func _refreshPodiumY() -> void:
	var podium: Control = ui("_panelUserTop")
	var hasLine := (ui("_txtNote") as Control).visible or (ui("_txtWaitingFinal") as Control).visible
	var top: Control = ui("_panelTop")
	podium.position.y = _podiumInitY if hasLine else top.size.y - podium.size.y


func _minPlayersForReward() -> int:
	var mn := NocIndexData.getInstance().getRankingRewardMinUsers()
	return mn if mn > 0 else MIN_PLAYERS_FOR_REWARD


func _applyEmptyState(empty: bool) -> void:
	(ui("_panelTop") as Control).visible = not empty
	(ui("_txtEmpty") as Control).visible = empty
	_syncRankingCommonEntryButton()
	_nodeTop1.visible = not empty
	_nodeTop2.visible = not empty
	_nodeTop3.visible = not empty
	(ui("_layoutList") as Control).visible = not empty
	if empty:
		_nodeMine.visible = false


func _bindPodium(node: RankSlot, user, rank: int) -> void:
	node.visible = user != null
	if user:
		node.setHintProvider(self)
		node.setInfo(user, rank)


func _onTapMine() -> void:
	var rank := _myRank
	if rank <= 0:
		return
	if rank >= 4 and _list:
		_scrollToCell(rank - 4)
		get_tree().create_timer(SCROLL_TO_ME_DUR).timeout.connect(func():
			if is_instance_valid(self):
				_popUserWidget(rank))
	else:
		_popUserWidget(rank)


func _rows() -> Array:
	return _list.get_items().filter(func(c): return c is RankSlot) if _list else []


func _scrollToCell(index: int) -> void:
	var rows := _rows()
	if index < 0 or index >= rows.size():
		return
	var maxOff: float = maxf(0, _list.get_content().size.y - _list.size.y)
	_list.scroll_to(clampf((rows[index] as Control).position.y, 0, maxOff), SCROLL_TO_ME_DUR)


func _popUserWidget(rank: int) -> void:
	var node: Control = null
	if rank == 1:
		node = _nodeTop1
	elif rank == 2:
		node = _nodeTop2
	elif rank == 3:
		node = _nodeTop3
	else:
		var rows := _rows()
		if rank - 4 < rows.size():
			node = rows[rank - 4]
	if not is_instance_valid(node):
		return
	var target: Control = node.ui("_panelContainer") if node is RankSlot else node
	target.pivot_offset = target.size * 0.5
	target.scale = Vector2.ONE
	var t := target.create_tween()
	t.tween_property(target, "scale", Vector2.ONE * 1.2, POP_DUR * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(target, "scale", Vector2.ONE * 0.9, POP_DUR * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(target, "scale", Vector2.ONE, POP_DUR * 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _buildList() -> void:
	var area: Control = ui("_layoutList")
	_list = ScrollList.new()
	_list.separation = SLOT_GAP
	_list.item_align = ScrollList.ItemAlign.CENTER
	_list.clip_contents = true
	area.add_child(_list)
	_list.size = area.size
	_fillList()


func _fillList() -> void:
	if not _list:
		return
	_list.clear_items()
	for i in _users.size():
		var slot := RankSlot.create()
		_list.add_item(slot)
		slot.setHintProvider(self)
		slot.setInfo(_users[i], i + 1 + 3)
	_refreshScrollButtons.call_deferred()


func _refreshList() -> void:
	_refreshPodiumAndList()
	_refreshRemainTime()
	_fillList()


func onTabSelected() -> void:
	_refreshList()
	_wireDailyClaim()


func _scrollToEdge(toTop: bool) -> void:
	if not _list:
		return
	if toTop:
		_list.scroll_to(0, SCROLL_TO_EDGE_DUR)
	else:
		_list.scroll_to(maxf(0, _list.get_content().size.y - _list.size.y), SCROLL_TO_EDGE_DUR)
	get_tree().create_timer(SCROLL_TO_EDGE_DUR).timeout.connect(func():
		if is_instance_valid(self):
			_refreshScrollButtons())


## hide the jump button of the edge reached (both when the list does not scroll)
func _refreshScrollButtons() -> void:
	var atTop := true
	var atBottom := true
	if _list and (ui("_layoutList") as Control).visible:
		var maxOff := _list.get_content().size.y - _list.size.y
		var off := -_list.get_content().position.y
		var scrollable := maxOff > SCROLL_EDGE_EPS
		atTop = not scrollable or off <= SCROLL_EDGE_EPS
		atBottom = not scrollable or off >= maxOff - SCROLL_EDGE_EPS
	(ui("btnTop") as Control).visible = not atTop
	(ui("btnBottom") as Control).visible = not atBottom


func _process(_dt: float) -> void:
	if _list and visible:
		_refreshScrollButtons()


## NocIndexRankSlotBehavior: podium (top), list row / my row (row)
class RankSlot extends BaseNode:
	const REWARD_CELL_SIZE := Vector2(65, 60)
	const REWARD_CELL_GAP := 65.0
	const DEFAULT_BG := "board_frame/frame_ranking_slot.png"
	const ME_BG := "board_frame/tab_NhiemVu_user.png"

	var variant := "row"
	var hasMeBg := false
	var _info = null
	var _rewardCells: Array = []
	var _hintProvider = null
	var _avatar: Avatar = null

	static func adoptFrom(placeholder: Control, v: String) -> RankSlot:
		var s := RankSlot.new()
		s.variant = v
		EventUiUtils.adopt(s, placeholder)
		return s

	## a list row (NocIndexRankSlot): sized like its panel for the ScrollList, highlights my row
	static func create() -> RankSlot:
		var s := RankSlot.new()
		s.variant = "row"
		s.hasMeBg = true
		s.syncAllChild(Ccs.NocIndexRankSlot)
		var panel: Control = s.ui("_panelContainer")
		s.size = panel.size
		s.custom_minimum_size = panel.size
		s._rootNode.position = panel.size * 0.5
		return s

	func setHintProvider(p) -> void: _hintProvider = p

	func setInfo(info, rank: int) -> void:
		if not info:
			return
		_info = info
		if hasUi("_txtRank"):
			(ui("_txtRank") as Label).text = _formatRank(rank)
		var n: String = info.getUserName()
		(ui("_txtUserName") as Label).text = n.substr(0, 14) + "..." if n.length() > 14 else n  # Utility.shortName
		(ui("_txtScore") as Label).text = MeowUtils.formatNumber(int(info.getUserScore()), 7, true)
		_renderReward(NocIndexData.getInstance().getRewardsByRank(rank))
		_renderAvatar(info.getUserID())
		_updateMeHighlight(info)

	func _updateMeHighlight(info) -> void:
		if not hasMeBg:
			return
		UIUtils.loadTexture(ui("_imgBg"), ME_BG if info.getUserID() == UserData.currentUserId else DEFAULT_BG)

	func _formatRank(rank: int) -> String:
		if variant == "row":
			return "0" + str(rank) if rank < 10 else str(rank)
		return str(rank)

	## podium: reward i in _nodeGift(i+1); rows: right-aligned line in _nodeGift
	func _renderReward(rewards: Array) -> void:
		for c in _rewardCells:
			if is_instance_valid(c):
				c.queue_free()
		_rewardCells = []
		if rewards.is_empty():
			return
		if hasUi("_nodeGift1"):
			for i in 3:
				if i >= rewards.size():
					continue
				var cell := _makeRewardCell(rewards[i])
				(ui("_nodeGift%d" % (i + 1)) as Control).add_child(cell)
				_rewardCells.append(cell)
			_syncRewardAmountFontSize()
			return
		var mount: Control = ui("_nodeGift")
		for r in rewards:
			var cell := _makeRewardCell(r)
			mount.add_child(cell)
			_rewardCells.append(cell)
		_syncRewardAmountFontSize()
		EventUiUtils.layoutHorizontal(_rewardCells, Vector2.ZERO, REWARD_CELL_GAP, 0, _rewardCells.size() - 1, 0, 1)

	## the smallest fitting font size for every amount
	func _syncRewardAmountFontSize() -> void:
		var labels := []
		var smallest := 0
		for c in _rewardCells:
			var l: Label = c.getTxtAmount()
			if not l:
				continue
			TextUtils.fitTextWidth(l, REWARD_CELL_SIZE.x * 0.87)
			var fs := Utility._settings(l).font_size
			smallest = fs if smallest == 0 else mini(smallest, fs)
			labels.append(l)
		for l in labels:
			Utility._settings(l).font_size = smallest

	func _makeRewardCell(r: ItemGiftData) -> ItemCell:
		var cell := ItemCell.create()
		cell.setID(r.getID())
		cell.setAmount(r.getAmount())
		cell.setItemSize(REWARD_CELL_SIZE)
		cell.setItemTouched(false)
		var id := r.getID()
		cell.setItemClickedCallback(func(c):
			if _hintProvider:
				_hintProvider.showItemHintAtNode(id, null, c, 50))
		return cell

	func _renderAvatar(userID: int) -> void:
		var img: Control = ui("_imgAvatar")
		if not _avatar:
			var fit: Vector2 = (ui("_imgAvatarBg") as Control).size if hasUi("_imgAvatarBg") else img.size
			_avatar = Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
			_avatar.position = img.size * 0.5
			_avatar.adaptWithSize(fit.x, fit.y)
			if _avatar.has_method(&"setBorderVisible"):
				_avatar.setBorderVisible(false)
			img.add_child(_avatar)
		_avatar.setUserID(userID)
		_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userID))

	func reset() -> void:
		pass
