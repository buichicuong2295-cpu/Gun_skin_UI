## Event30RankingPopup — ported from src/game/event/event30/view/ranking/Event30RankingPopup.js
## (layout Ccs.Event30RankingPopup): top 3 rows, ranks 4+ in a list (cc.TableView -> ScrollList), my own row at the
## bottom, claim button while the ranking reward is pending.
class_name Event30RankingPopup
extends PopupBehavior

const OTHER_SIZE := Vector2(620, 127)  # Event30RankingMilestoneOther.SIZE
const SLOT_FRAME := "event30_ranking_item_slot.png"

var _users: Array = []
var _myRank: EventRankingMilestone = null
var _userTop1: EventRankingMilestone
var _userTop2: EventRankingMilestone
var _userTop3: EventRankingMilestone
var _list: ScrollList = null
var _hintDelegate: ItemHintDelegate = null
var _pnl: Control
var _btnBack: BaseButton
var _btnClaimGift: BaseButton
var _txtNote: Label
var _idleTween: Tween = null
var _rankingDataPending := false
## set by the ranking-common popup that embeds this one (it asks the ranking itself)
var _rankingCommonEmbedded := false


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event30RankingPopup)
	_pnl = ui("_pnl")
	_btnBack = ui("_btnBack")
	_btnClaimGift = ui("_btnClaimGift")
	_txtNote = ui("_txtNote")
	_initBgr()
	_btnClaimGift.visible = false  # _initClaimGiftButton
	_userTop1 = EventRankingMilestone.adoptFrom(ui("_userTop1"), Avatar.AVATAR_TYPE_CIRCLE)
	_userTop2 = EventRankingMilestone.adoptFrom(ui("_userTop2"), Avatar.AVATAR_TYPE_CIRCLE)
	_userTop3 = EventRankingMilestone.adoptFrom(ui("_userTop3"), Avatar.AVATAR_TYPE_CIRCLE)
	for top in [_userTop1, _userTop2, _userTop3]:
		top.hintHost = self
	_hintDelegate = ItemHintDelegate.new(self)  # _initHint
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup)


func _initMyInfo() -> void:
	_myRank = EventRankingMilestone.create(Ccs.Event30RankingMilestoneMine, Avatar.AVATAR_TYPE_SQUARE, SLOT_FRAME)
	_myRank.hintHost = self
	_pnl.add_child(_myRank)
	EventUiUtils.setPos(_myRank, Vector2(_pnl.size.x * 0.5, 55))
	EventUiUtils.setLocalZOrder(_myRank, 2)


## cc.TableView(size.width, size.height - 100) anchored at the top of _pnl
func _initTableView() -> void:
	var holder := Control.new()
	holder.name = "_tableView"
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = Vector2.ZERO
	holder.size = Vector2(_pnl.size.x, _pnl.size.y - 100)
	_pnl.add_child(holder)
	EventUiUtils.setLocalZOrder(holder, 1)
	_list = ScrollList.new()
	_list.separation = 0
	_list.size = holder.size
	holder.add_child(_list)


## the ranking is being asked again: nothing shown (no stale rows / claim button) until markRankingDataReady
func markRankingDataPending() -> void:
	_rankingDataPending = true
	_users = []
	if _myRank:
		_myRank.visible = false
	for top in [_userTop1, _userTop2, _userTop3]:
		top.visible = false
	if _list:
		_reloadData()
	_btnClaimGift.visible = false
	if _idleTween:
		_idleTween.kill()
		_idleTween = null
	_btnClaimGift.scale = Vector2.ONE


func markRankingDataReady() -> void:
	_rankingDataPending = false


func _isEventT1InfoPending() -> bool:
	return EventManager.isRankingCommonEventT1InfoPending()


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnBack:
		hide_popup()
	elif sender == _btnClaimGift:
		Event30Manager.getInstance().getNetwork().sendRankingClaimRequest()


func syncData() -> void:
	_syncData()


func _syncData() -> void:
	_syncMilestones()
	_syncTopUsers()
	_reloadData()
	updateStateBtnClaimGift()


func _syncMilestones() -> void:
	_myRank.visible = false
	if _rankingDataPending:
		_users = []
		return
	_users = Event30Manager.getInstance().getData().getUsersRanking()
	var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	for i in _users.size():
		var user: EventUserRankingData = _users[i]
		if user and user.getUserID() == me:
			_myRank.visible = true
			_myRank.setInfo(user, i + 1)


func _syncTopUsers() -> void:
	var tops := [_userTop1, _userTop2, _userTop3]
	for i in 3:
		var user = _users[i] if i < _users.size() else null
		tops[i].visible = user != null
		if user:
			tops[i].setInfo(user, i + 1)
	_users = _users.slice(3)


## tableView.reloadData(): one row per user from rank 4
func _reloadData() -> void:
	if not _list.is_inside_tree():
		_reloadData.call_deferred()
		return
	_list.clear_items()
	for idx in _users.size():
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(_pnl.size.x, OTHER_SIZE.y)
		cell.size = cell.custom_minimum_size
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var slot := EventRankingMilestone.create(Ccs.Event30RankingMilestone, Avatar.AVATAR_TYPE_SQUARE, SLOT_FRAME)
		slot.hintHost = self
		cell.add_child(slot)
		slot.position = Vector2(_pnl.size.x * 0.5, OTHER_SIZE.y * 0.5)
		slot.reset()
		slot.setInfo(_users[idx], idx + 1 + 3)
		_list.add_item(cell)
	hideHint()


func updateStateBtnClaimGift() -> void:
	var data := Event30Manager.getInstance().getData()
	var hasReward := not _rankingDataPending and not _isEventT1InfoPending() and data.hasRankingReward() 		and _myRank != null and _myRank.hasReward()
	_btnClaimGift.visible = hasReward
	if _idleTween:
		_idleTween.kill()
		_idleTween = null
	if hasReward:
		_idleTween = _idleBtn(_btnClaimGift, 1.0, 45)
	else:
		_btnClaimGift.scale = Vector2.ONE
	if data.isRanking():
		_btnBack.visible = false
	_txtNote.text = Localization.text("txt_event_ranking_note").replace("{1}", str(data.getMinUserRanking()))
	TextUtils.fitTextWidth(_txtNote, 500)


## ActionUtils.idleBtn(btn, scale, fps)
static func _idleBtn(btn: Control, s: float, fps: float) -> Tween:
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2(s, s)
	var t := btn.create_tween().set_loops()
	for step in [[30, 0.2], [18, 0.3], [4, 0.25], [3, 0.35], [20, 0.2]]:
		t.tween_property(btn, "scale", Vector2.ONE * (s + step[1] * s), step[0] / fps)
	return t


func showHintAtNode(itemId: int, node: CanvasItem, offsetY: float) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 5, node, offsetY)


func hideHint() -> void:
	_hintDelegate.hideItemHint()


## onEnter
func _ready() -> void:
	super()
	# _pnl stretches with the popup: its size is only known in the tree
	_initMyInfo()
	_initTableView()
	_syncData()
	Event30Manager.getInstance().setRankingPopup(self)
	if not _rankingCommonEmbedded:
		Event30Manager.getInstance().getNetwork().sendRankingInfoRequest()


## onExit
func _exit_tree() -> void:
	if Event30Manager.getInstance().getRankingPopup() == self:
		Event30Manager.getInstance().setRankingPopup(null)
