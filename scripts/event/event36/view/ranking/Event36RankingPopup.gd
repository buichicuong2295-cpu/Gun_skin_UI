## Event36RankingPopup — ported from src/game/event/event36/view/ranking/Event36RankingPopup.js
## (+ Event36RankingMilestone.js: Event36RankingMilestoneMine / Other / Top1..3 = EventRankingMilestone rows with
## the Event36 layouts, rewards at scale 0.6, 85 apart; layout Ccs.Event36RankingPopup): top 3, ranks 4+ in a list
## (cc.TableView -> ScrollList), my row at the bottom, the claim button while the reward is pending.
## Ranking-common embeds it (RankingCommonModule looks up Event36RankingPopup and sets _rankingCommonEmbedded).
class_name Event36RankingPopup
extends PopupBehavior

const OTHER_SIZE := Vector2(620, 115)  # Event36RankingMilestoneOther.SIZE
const ROW_STYLE := {"fontSize": 34, "shrinkAt": 0, "shrinkScale": 0.6, "shrinkDx": 85, "dx": 85}

var _users: Array = []
var _rankingRewards: Array = []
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


static func create() -> Event36RankingPopup:
	return Event36RankingPopup.new()


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.Event36RankingPopup)
	_pnl = ui("_pnl")
	_btnBack = ui("_btnBack")
	_btnClaimGift = ui("_btnClaimGift")
	_txtNote = ui("_txtNote")
	_initBgr()
	_initData()
	_userTop1 = EventRankingMilestone.adoptFrom(ui("_userTop1"), Avatar.AVATAR_TYPE_CIRCLE, "", ROW_STYLE)
	_userTop2 = EventRankingMilestone.adoptFrom(ui("_userTop2"), Avatar.AVATAR_TYPE_CIRCLE, "", ROW_STYLE)
	_userTop3 = EventRankingMilestone.adoptFrom(ui("_userTop3"), Avatar.AVATAR_TYPE_CIRCLE, "", ROW_STYLE)
	for top in [_userTop1, _userTop2, _userTop3]:
		top.hintHost = self
	_hintDelegate = ItemHintDelegate.new(self)
	_initEvents()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup)


func _initData() -> void:
	_users = []
	_rankingDataPending = false


func _initEvents() -> void:
	_btnBack.pressed.connect(_onHideFeature)
	_btnClaimGift.pressed.connect(_onBtnClaimGiftClicked)


func _onBtnClaimGiftClicked() -> void:
	Event36Manager.getInstance().requestRankingClaim()


func _onHideFeature() -> void:
	_onBtnCloseClicked()


func _initMyInfo() -> void:
	_myRank = EventRankingMilestone.create(Ccs.Event36RankingMilestoneMine, Avatar.AVATAR_TYPE_SQUARE, "", ROW_STYLE)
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


## the ranking is being asked again: nothing shown until markRankingDataReady
func markRankingDataPending() -> void:
	_rankingDataPending = true
	_users = []
	if _myRank:
		_myRank.visible = false
	for top in [_userTop1, _userTop2, _userTop3]:
		top.visible = false
	if _list:
		_reloadData()
	updateStateBtnClaimGift()


func markRankingDataReady() -> void:
	_rankingDataPending = false


func setData(users: Array = [], rewards: Array = []) -> void:
	_users = users
	_rankingRewards = rewards
	refresh()


func refresh() -> void:
	_syncData()


func syncData() -> void:
	_syncData()


func _syncData() -> void:
	if not _myRank:
		return
	_syncMilestones()
	_syncTopUsers()
	_reloadData()
	updateStateBtnClaimGift()


func _syncMilestones() -> void:
	_myRank.visible = false
	if _rankingDataPending:
		_users = []
		return
	_users = Event36Manager.getInstance().getData().getUsersRanking().duplicate()
	var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	for i in _users.size():
		var user: EventUserRankingData = _users[i]
		if user and user.getUserID() == me:
			_myRank.visible = true
			_myRank.setInfo(user, i + 1)
			break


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
		var slot := EventRankingMilestone.create(Ccs.Event36RankingMilestone, Avatar.AVATAR_TYPE_SQUARE, "", ROW_STYLE)
		slot.hintHost = self
		cell.add_child(slot)
		slot.position = Vector2(_pnl.size.x * 0.5, OTHER_SIZE.y * 0.5)
		slot.reset()
		slot.setInfo(_users[idx], idx + 4)
		_list.add_item(cell)
	hideHint()


func updateStateBtnClaimGift() -> void:
	var data := Event36Manager.getInstance().getData()
	var hasReward := data.hasRankingReward()
	_btnBack.visible = not _rankingCommonEmbedded
	_btnClaimGift.visible = hasReward
	if _idleTween:
		_idleTween.kill()
		_idleTween = null
	if hasReward:
		_idleTween = Event30RankingPopup._idleBtn(_btnClaimGift, 1.0, 45)
	else:
		_btnClaimGift.scale = Vector2.ONE
	_txtNote.text = Localization.text("txt_event_ranking_note").replace("{1}", str(data.getMinUserRanking()))
	TextUtils.fitTextWidth(_txtNote, 500)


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
	Event36Manager.getInstance().setRankingPopup(self)
	if not _rankingCommonEmbedded:
		Event36Manager.getInstance().requestRankingInfo()
	_syncData()


## onExit
func _exit_tree() -> void:
	if Event36Manager.getInstance().getRankingPopup() == self:
		Event36Manager.getInstance().setRankingPopup(null)
	EventBus.removeListenerForNode(self)
