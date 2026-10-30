## Event28RankingPopup — ported from src/game/event/event28/view/ranking/Event28RankingPopup.js
## (+ Event28RankingMilestone.js rows through EventRankingMilestone styles): top 3, ranks 4+ in a list
## (cc.TableView -> ScrollList), my row, claim button. Ranking phase: closing goes back to the lobby.
class_name Event28RankingPopup
extends PopupBehavior

const OTHER_SIZE := Vector2(466, 97)  # Event28RankingMilestoneOther.SIZE

var _users: Array = []
var _myRank: EventRankingMilestone = null
var _tops: Array = []
var _list: ScrollList = null
var _hintDelegate: ItemHintDelegate = null
var _pnl: Control
var _layoutClaim: Control
var _txtNote: Label
var _idleTween: Tween = null
var _rankingDataPending := false


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event28RankingPopup)
	Event28Textures.apply(self, "Event28RankingPopup")
	_pnl = ui("_pnl")
	_btnClose = ui("_btnClose")
	_layoutClaim = ui("_layoutClaim")
	_txtNote = ui("_txtNote")
	_initBgr()
	for i in 3:
		var top := EventRankingMilestone.adoptFrom(ui("_userTop%d" % (i + 1)), Avatar.AVATAR_TYPE_CIRCLE, "", _style())
		Event28Textures.apply(top, "Event28RankingMilestoneTop%d" % (i + 1))
		top.hintHost = self
		_tops.append(top)
	_hintDelegate = ItemHintDelegate.new(self)
	GameUtils.initPressableWidget(_layoutClaim, func(): Event28Manager.getInstance().requestRankingClaim())


## Event28RankingMilestoneBehavior._addReward: 0.575 cells, 34 px #FCCE00 amounts, outline 3, no guild medal amount
static func _style(extra: Dictionary = {}) -> Dictionary:
	var st := {"fontSize": 34, "color": Color("#FCCE00"), "outline": [Color("#6d3912"), 3], "dx": 76,
		"hintOffset": 30, "hideGuildMedal": true, "avatarHolder": "_avatar"}
	st.merge(extra, true)
	return st


func _ready() -> void:
	super()
	_myRank = EventRankingMilestone.create(Ccs.Event28RankingMilestoneMine, Avatar.AVATAR_TYPE_SQUARE,
		"Event28_frame_gift_2.png", _style({"shrinkAt": 3, "shrinkScale": 0.5, "shrinkDx": 70}))
	Event28Textures.apply(_myRank, "Event28RankingMilestoneMine")
	_myRank.hintHost = self
	_pnl.add_child(_myRank)
	EventUiUtils.setPos(_myRank, Vector2(_pnl.size.x * 0.5 - 10, 55))
	EventUiUtils.setLocalZOrder(_myRank, 2)
	var holder := Control.new()
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(_pnl.size.x, _pnl.size.y - 100)
	_pnl.add_child(holder)
	EventUiUtils.setLocalZOrder(holder, 1)
	_list = ScrollList.new()
	_list.separation = 0
	_list.size = holder.size
	holder.add_child(_list)
	_syncData()
	Event28Manager.getInstance().setRankingPopup(self)
	_checkIsRanking.call_deferred()


func _exit_tree() -> void:
	if Event28Manager.getInstance().getRankingPopup() == self:
		Event28Manager.getInstance().setRankingPopup(null)


func _checkIsRanking() -> void:
	var data := Event28Manager.getInstance().getData()
	if data.isRanking() and data.hasRanking():
		removeEventListeners()


## the ranking is being asked again: nothing shown (no stale rows / claim button) until markRankingDataReady
func markRankingDataPending() -> void:
	_rankingDataPending = true
	_users = []
	if _myRank:
		_myRank.visible = false
	for top in _tops:
		top.visible = false
	if _list:
		_list.clear_items()
	_layoutClaim.visible = false
	_layoutClaim.scale = Vector2.ONE
	if _idleTween:
		_idleTween.kill()
		_idleTween = null


func markRankingDataReady() -> void:
	_rankingDataPending = false


func setBtnCloseVisible(v: bool) -> void:
	_btnClose.visible = v


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnClose:
		if Event28Manager.getInstance().getData().isRanking():
			ScreenMgr.goToLobby()
		else:
			hide_popup()


func syncData() -> void:
	_syncData()


func _syncData() -> void:
	if _list == null:
		return
	_myRank.visible = false
	_users = [] if _rankingDataPending else Event28Manager.getInstance().getData().getRankingUsers()
	var me := EventRankingData._myUserId()
	for i in _users.size():
		if _users[i] and _users[i].getUserID() == me:
			_myRank.visible = true
			_myRank.setInfo(_users[i], i + 1)
	for i in 3:
		var user = _users[i] if i < _users.size() else null
		_tops[i].visible = user != null
		if user:
			_tops[i].setInfo(user, i + 1)
	_users = _users.slice(3)
	_list.clear_items()
	for idx in _users.size():
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(_pnl.size.x, OTHER_SIZE.y)
		cell.size = cell.custom_minimum_size
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var slot := EventRankingMilestone.create(Ccs.Event28RankingMilestone, Avatar.AVATAR_TYPE_SQUARE,
			"Event28_frame_gift_1.png", _style())
		Event28Textures.apply(slot, "Event28RankingMilestone")
		slot.hintHost = self
		cell.add_child(slot)
		slot.position = Vector2(_pnl.size.x * 0.5, OTHER_SIZE.y * 0.5)
		slot.reset()
		slot.setInfo(_users[idx], idx + 1 + 3)
		_list.add_item(cell)
	hideHint()
	updateStateBtnClaimGift()


func updateStateBtnClaimGift() -> void:
	var data := Event28Manager.getInstance().getData()
	var hasReward := not _rankingDataPending and data.hasReward() and _myRank != null and _myRank.hasReward()
	_layoutClaim.visible = hasReward
	if _idleTween:
		_idleTween.kill()
		_idleTween = null
	if hasReward:
		_idleTween = Event30RankingPopup._idleBtn(_layoutClaim, 0.8, 45)
	else:
		_layoutClaim.scale = Vector2.ONE
	_txtNote.text = Localization.text("txt_event_ranking_note").replace("{1}", str(data.getMinUserRanking()))
	TextUtils.fitTextWidth(_txtNote, minf(520, _txtNote.size.x))  # the label clips at its box (JS 520, unclipped)


func showHintAtNode(itemId: int, node: CanvasItem, offsetY: float) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 5, node, offsetY)


func hideHint() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()
