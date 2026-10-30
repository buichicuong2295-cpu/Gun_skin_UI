## Event31RankingPopup — ported from src/game/event/event31/view/ranking/Event31RankingPopup.js (+ Event31RankingMilestone.js)
## (layout Ccs.Event31RankingPopup): top 3, list from rank 4 (cc.TableView -> ScrollList), my row, claim bar.
## Reward cells: 80 x 60; mine / other rows: right-aligned rows of 4 (layoutHorizontal anchorX 1).
class_name Event31RankingPopup
extends PopupBehavior

const OTHER_SIZE := Vector2(620, 105)  # Event31RankingMilestoneOther.SIZE

var _users: Array = []
var _myRank: EventRankingMilestone = null
var _tops: Array = []
var _list: ScrollList = null
var _hintDelegate: ItemHintDelegate = null
var _pnl: Control
var _btnBack: BaseButton
var _btnClaimBar: Control
var _txtNote: Label
var _idleTween: Tween = null
var _rankingDataPending := false


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event31RankingPopup)
	_pnl = ui("_pnl")
	_btnBack = ui("_btnBack")
	_btnClaimBar = _nodes.get("_btnClaimBar")
	_txtNote = ui("_txtNote")
	_initBgr()
	for i in 3:
		var top := EventRankingMilestone.adoptFrom(ui("_userTop%d" % (i + 1)), Avatar.AVATAR_TYPE_CIRCLE, "", _style(0.85, false))
		top.hintHost = self
		_tops.append(top)
	_hintDelegate = ItemHintDelegate.new(self)
	_txtNote.text = Localization.text("txt_event22_ranking_note")
	var claim: Label = _nodes.get("_txtClaimGift")
	if claim:
		claim.text = Localization.text("txt_take_gift")
	(ui("_txtTitle") as Label).text = Localization.text("TXT_RANKING")
	if _btnClaimBar:
		GameUtils.initPressableWidget(_btnClaimBar, func(): Event31NetworkHandler.getInstance().sendEvent31RankingClaimRequest())


static func _style(scaleDx: float, rightAligned: bool, bgScale: float = 1.0) -> Dictionary:
	var st := {"fontSize": 34, "color": Color("#FCCE00"), "outline": [Color("#6d3912"), 2], "dx": 90 * scaleDx,
		"hintOffset": 20, "itemSize": Vector2(80, 60), "bgScale": bgScale, "shortName": true}
	if rightAligned:
		st["maxCol"] = 4
		st["anchorX"] = 1.0
	return st


func _ready() -> void:
	super()
	_myRank = EventRankingMilestone.create(Ccs.Event31RankingMilestoneMine, Avatar.AVATAR_TYPE_SQUARE, "user_info_gift_bar.png", _style(1, true, 1.2))
	_myRank.hintHost = self
	_pnl.add_child(_myRank)
	EventUiUtils.setPos(_myRank, Vector2(_pnl.size.x * 0.5, 40))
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
	Event31Module.getInstance().setRankingPopup(self)
	_checkIsRanking.call_deferred()


func _exit_tree() -> void:
	if Event31Module.getInstance().getRankingPopup() == self:
		Event31Module.getInstance().setRankingPopup(null)


## ranking phase: the popup cannot be closed by tap / back key, back closes the event too
func _checkIsRanking() -> void:
	var data := Event31Data.getInstance()
	if data.isRanking() and data.hasRanking():
		removeEventListeners()


## the ranking is being asked again: nothing shown (no stale rows / claim bar) until markRankingDataReady
func markRankingDataPending() -> void:
	_rankingDataPending = true
	_users = []
	if _myRank:
		_myRank.visible = false
	for top in _tops:
		top.visible = false
	if _list:
		_list.clear_items()
	if _btnClaimBar:
		_btnClaimBar.visible = false
		_btnClaimBar.scale = Vector2.ONE
	if _idleTween:
		_idleTween.kill()
		_idleTween = null


func markRankingDataReady() -> void:
	_rankingDataPending = false


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnBack:
		if Event31Data.getInstance().isRanking():
			var popup = Event31Module.getInstance().getPopup()
			if popup:
				popup.hide_popup()
		hide_popup()
	elif sender == _nodes.get("_btnClaimGift"):
		Event31NetworkHandler.getInstance().sendEvent31RankingClaimRequest()


func syncData() -> void:
	_syncData()


func _syncData() -> void:
	if _list == null:
		return
	_myRank.visible = false
	_users = [] if _rankingDataPending else Event31Data.getInstance().getUsersRanking()
	var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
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
		var slot := EventRankingMilestone.create(Ccs.Event31RankingMilestone, Avatar.AVATAR_TYPE_SQUARE, "user_info_gift_bar.png", _style(1, true, 1.1))
		slot.hintHost = self
		cell.add_child(slot)
		slot.position = Vector2(_pnl.size.x * 0.5, OTHER_SIZE.y * 0.5)
		slot.reset()
		slot.setInfo(_users[idx], idx + 1 + 3)
		_list.add_item(cell)
	hideHint()
	updateStateBtnClaimGift()


func updateStateBtnClaimGift() -> void:
	var data := Event31Data.getInstance()
	var hasReward := not _rankingDataPending and data.hasReward() and _myRank != null and _myRank.hasReward()
	var btn: Control = _btnClaimBar if _btnClaimBar else _nodes.get("_btnClaimGift")
	if btn:
		btn.visible = hasReward
		if _idleTween:
			_idleTween.kill()
			_idleTween = null
		if hasReward:
			_idleTween = Event30RankingPopup._idleBtn(btn, 1.0, 45)
		else:
			btn.scale = Vector2.ONE
	_txtNote.text = Localization.text("txt_event_ranking_note").replace("{1}", str(data.getMinUserRanking()))
	TextUtils.fitTextWidth(_txtNote, minf(520, _txtNote.size.x))  # the label clips at its box (JS 520, unclipped)


func showHintAtNode(itemId: int, node: CanvasItem, offsetY: float) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 5, node, offsetY)


func hideHint() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()
