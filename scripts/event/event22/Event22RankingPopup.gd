## Event22RankingPopup — ported from src/game/event/event22/view/ranking/Event22RankingPopup.js
## (+ Event22RankingMilestone.js): lives in Event22Popup._layoutRankingPopup (slides in), top 3, ranks 4+ in a list
## (cc.TableView -> ScrollList), my row, claim button. Rewards come from Event22Data.getRewardRanking()[rank - 1].
class_name Event22RankingPopup
extends PopupBehavior

## _ccs/event/event22/ranking.js is loaded after _ccs/event/event22.js, so its classes win (Ccs keeps the first path)
const LAYOUT_POPUP := "res://scenes/ccs/game/event/event22/ranking/Event22RankingPopup.tscn"
const LAYOUT_OTHER := "res://scenes/ccs/game/event/event22/ranking/Event22RankingMilestone.tscn"
const OTHER_SIZE := Vector2(620, 110)  # Event22RankingMilestoneOther.SIZE
const SLOT_FRAME := "event22_frame_gift_2.png"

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


static func _style() -> Dictionary:
	return {
		"rewards": func(_info, rank: int):
			var all := Event22Data.getInstance().getRewardRanking()
			return all[rank - 1] if rank - 1 < all.size() else [],
		"fontSize": 34, "color": Color("#FCCE00"), "outline": [Color("#6d3912"), 3], "dx": 76, "fit3": true,
		"hideGuildMedal": true, "hintOffset": 50,
	}


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(LAYOUT_POPUP)
	_pnl = ui("_pnl")
	_btnBack = ui("_btnBack")
	_btnClaimGift = ui("_btnClaimGift")
	_txtNote = ui("_txtNote")
	var st := _style()
	_userTop1 = EventRankingMilestone.adoptFrom(ui("_userTop1"), Avatar.AVATAR_TYPE_CIRCLE, "", st)
	_userTop2 = EventRankingMilestone.adoptFrom(ui("_userTop2"), Avatar.AVATAR_TYPE_CIRCLE, "", st)
	_userTop3 = EventRankingMilestone.adoptFrom(ui("_userTop3"), Avatar.AVATAR_TYPE_CIRCLE, "", st)
	for top in [_userTop1, _userTop2, _userTop3]:
		top.hintHost = self
	_hintDelegate = ItemHintDelegate.new(self)
	_localize()


func _localize() -> void:
	var title: Label = ui("_txtTitle")
	title.text = Localization.text("txt_event22_ranking")
	_txtNote.text = Localization.text("txt_event22_ranking_note")
	(ui("_txtClaimGift") as Label).text = Localization.text("txt_take_gift")
	TextUtils.fitTextWidth(title, 450)
	var img: Control = ui("_imgPopup")
	if img is TextureRect:
		(img as TextureRect).texture = ResMgr.getTexture(Res.image_event22_ranking_popup)
	elif img is NinePatchRect:
		(img as NinePatchRect).texture = ResMgr.getTexture(Res.image_event22_ranking_popup)


func _ready() -> void:
	super()
	_initMyInfo()
	_initTableView()
	_syncData()
	Event22Module.getInstance().setRankingPopup(self)
	Event22NetworkHandler.getInstance().sendEvent22RankingInfoRequest()


func _exit_tree() -> void:
	if Event22Module.getInstance().getRankingPopup() == self:
		Event22Module.getInstance().setRankingPopup(null)


func _initMyInfo() -> void:
	_myRank = EventRankingMilestone.create(Ccs.Event22RankingMilestoneMine, Avatar.AVATAR_TYPE_SQUARE, SLOT_FRAME, _style())
	_myRank.hintHost = self
	_pnl.add_child(_myRank)
	EventUiUtils.setPos(_myRank, Vector2(_pnl.size.x * 0.5 - 10, 55))
	EventUiUtils.setLocalZOrder(_myRank, 2)


func _initTableView() -> void:
	var holder := Control.new()
	holder.name = "_tableView"
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(_pnl.size.x, _pnl.size.y - 100)
	_pnl.add_child(holder)
	EventUiUtils.setLocalZOrder(holder, 1)
	_list = ScrollList.new()
	_list.separation = 0
	_list.size = holder.size
	holder.add_child(_list)


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnBack:
		_onHideFeature()
	elif sender == _btnClaimGift:
		Event22NetworkHandler.getInstance().sendEvent22RankingClaimRequest()


func _onHideFeature() -> void:
	var popup = Event22Module.getInstance().getPopup()
	if popup and not Event22Data.getInstance().isRanking():
		popup.showFeature()
	else:
		hide_popup()


func syncData() -> void:
	_syncData()


func _syncData() -> void:
	if _list == null:
		return
	_myRank.visible = false
	_users = Event22Data.getInstance().getUsersRanking()
	var me := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	for i in _users.size():
		if _users[i] and _users[i].getUserID() == me:
			_myRank.visible = true
			_myRank.setInfo(_users[i], i + 1)
	var tops := [_userTop1, _userTop2, _userTop3]
	for i in 3:
		var user = _users[i] if i < _users.size() else null
		tops[i].visible = user != null
		if user:
			tops[i].setInfo(user, i + 1)
	_users = _users.slice(3)
	_list.clear_items()
	for idx in _users.size():
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(_pnl.size.x, OTHER_SIZE.y)
		cell.size = cell.custom_minimum_size
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var slot := EventRankingMilestone.create(LAYOUT_OTHER, Avatar.AVATAR_TYPE_SQUARE, SLOT_FRAME, _style())
		slot.hintHost = self
		cell.add_child(slot)
		slot.position = Vector2(_pnl.size.x * 0.5, OTHER_SIZE.y * 0.5)
		slot.reset()
		slot.setInfo(_users[idx], idx + 1 + 3)
		_list.add_item(cell)
	hideHint()
	updateStateBtnClaimGift()


func updateStateBtnClaimGift() -> void:
	var data := Event22Data.getInstance()
	var hasReward := data.hasReward() and _myRank.hasReward()
	_btnClaimGift.visible = hasReward
	if _idleTween:
		_idleTween.kill()
		_idleTween = null
	if hasReward:
		_idleTween = Event30RankingPopup._idleBtn(_btnClaimGift, 1.0, 45)
	else:
		_btnClaimGift.scale = Vector2.ONE
	if data.isRanking():
		_btnBack.visible = false
	_txtNote.text = Localization.text("txt_event_ranking_note").replace("{1}", str(data.getMinUserRanking()))
	TextUtils.fitTextWidth(_txtNote, 500)


func showHintAtNode(itemId: int, node: CanvasItem, offsetY: float) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 5, node, offsetY)


func hideHint() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()
