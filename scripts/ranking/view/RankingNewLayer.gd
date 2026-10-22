## RankingNewLayer — ported from src/game/ranking/view/RankingNewLayer.js (layout Res.new_ranking_layer_ccs)
## The table: time left (or "waiting..." when it ended), my group (medal + name), the players (rows of RankingNewViews.Item
## in a ScrollList: rank, avatar, flag, name, score, gifts), my row at the bottom (tap = scroll to me). A rank won since
## last time: my row moves up from the old rank (up to 5 places shown) then pops. A table with gifts to claim asks them.
## Tap a player: their card (search -> id, level, HUD, add friend). The mascot in the last 3 h (top 20), once.
## TODO(GĐ3): the JS row-by-row swap animation of the rank up is a scroll + pop here.
class_name RankingNewLayer
extends PopupBehavior

const SLOT_WIDTH := 510.0
const SLOT_HEIGHT := 96.0
const VIEW_HEIGHT := 550.0
const VIEW_WIDTH := 510.0
const MARGIN := 5.0

static var _current: RankingNewLayer = null

var _scroll: ScrollList = null
var _rows: Array = []  # Control rows (meta "item")
var _myRank: RankingNewViews.Item = null
var _oldRank := 0
var _newRank := 0
var _firstLoad := false
var _remainTime := 0.0
var _dot := 1
var _userDetails: RankingNewViews.UserDetail = null


static func getCurrent() -> RankingNewLayer:
	return _current if _current != null and is_instance_valid(_current) else null


func _init() -> void:
	super()
	syncAllChild(Res.new_ranking_layer_ccs)
	_initPopup(150)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnHelp") as BaseButton).pressed.connect(RankingNewViews.TutorialLayer.showLayer)
	ui("_labelLoading").visible = false
	var lv: Control = ui("_listViewUsers")
	_scroll = ScrollList.new()
	_scroll.separation = int(MARGIN)
	# JS setContentSize(VIEW_WIDTH, VIEW_HEIGHT) keeps the anchor (0.5, top): the list widens to both sides
	_scroll.size = Vector2(VIEW_WIDTH, VIEW_HEIGHT)
	_scroll.position = Vector2((lv.size.x - VIEW_WIDTH) * 0.5, 0)
	lv.add_child(_scroll)
	_localize()
	set_process(false)


func _localize() -> void:
	RankingNewViews._setText(ui("_labelRemainTime"), Localization.text("TXT_RANKING_TITLE_REMAIN_TIME"))
	RankingNewViews._setText(ui("_labelChannel"), Localization.text("TXT_RANKING_TITLE_GROUP"))
	RankingNewViews._setText(ui("_labelRankTitle"), Localization.text("TXT_RANK"))
	RankingNewViews._setText(ui("_labelScoreTitle"), Localization.text("TXT_SCORE"))
	RankingNewViews._setText(ui("_labelGiftTitle"), Localization.text("TXT_RANKING_TITLE_GIFT"))
	Utility.reloadImageTexture(ui("_imgTitle"), "XepHang.png")


func _ready() -> void:
	super()
	_current = self
	set_process(true)
	if RankingNewModule.getInstance().hasRankList() and not _firstLoad:
		_firstLoad = true
		toUpdateData()


func _exit_tree() -> void:
	if _current == self:
		_current = null


func isFirstLoad() -> bool: return _firstLoad
func setFirstLoad(v: bool) -> void: _firstLoad = v


func _process(dt: float) -> void:
	if _remainTime > 0:
		_remainTime -= dt
		if _remainTime > 0:
			(ui("_labelTime") as Label).text = TimeUtil.formatCountdownTime(_remainTime)
		else:
			_remainTime = 0
			_runActionsWaiting()


func toUpdateData() -> void:
	var m := RankingNewModule.getInstance()
	if not m.hasRankList() or not is_inside_tree():
		return
	addListRanking()
	addMyRanking()
	updateChannel(m.getGroup())
	if m.hasReward():
		m.setMyRankOld(_newRank)
		m.getNetwork().sendRankingRewardRequest()
	else:
		_oldRank = m.getMyRankOld()
		if _oldRank != -1:
			if _newRank < _oldRank:
				_myRank.visible = false
				get_tree().create_timer(0.4).timeout.connect(func():
					if is_instance_valid(self):
						playEffectUpRank())
			else:
				_myRank.visible = true
				_scroll.scroll_to(0)
				checkAndShowMascot()
		else:
			m.setMyRankOld(_newRank)
	_remainTime = m.getRemainTime()
	if _remainTime > 0:
		(ui("_labelTime") as Label).text = TimeUtil.formatCountdownTime(_remainTime)
	else:
		_remainTime = 0
		_runActionsWaiting()


func _runActionsWaiting() -> void:
	ui("_labelTime").visible = false
	var lbl := ui("_labelRemainTime") as Label
	var t := lbl.create_tween().set_loops()
	t.tween_callback(func():
		lbl.text = Localization.text("TXT_RANKING_WAITING") + ".".repeat(_dot + 1)
		_dot = (_dot + 1) % 3)
	t.tween_interval(0.5)


## the players; a rank won: I am shown at the old rank (at most 5 below), the others moved down by one
func addListRanking() -> void:
	_scroll.clear_items()
	_rows = []
	var m := RankingNewModule.getInstance()
	var list := m.getListRank()
	var mine := m.getMyRankInfo()
	if mine == null:
		return
	_newRank = mine.rank
	var old := m.getMyRankOld()
	if _newRank < old:
		if old - _newRank > 5:
			old = mini(_newRank + 5, list.size())
			m.setMyRankOld(old)
		list.erase(mine)
		# (a copy: myRankInfo keeps its real rank)
		var animationMine = _cloneRankInfoForAnimation(mine)
		list.insert(old - 1, animationMine)
		animationMine.rank = old
		for i in range(old - 1, _newRank - 1, -1):
			if i - 1 >= 0 and i - 1 < list.size():
				list[i - 1].rank -= 1
		m.setListRank(list)
	else:
		m.sortListUser()
		list = m.getListRank()
	for p in list:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(SLOT_WIDTH, SLOT_HEIGHT)
		row.size = row.custom_minimum_size
		_scroll.add_item(row)
		var item := RankingNewViews.Item.new(false)
		row.add_child(item)
		item.position = row.size * 0.5
		item.updateRankInfo(p)
		row.set_meta(&"item", item)
		_rows.append(row)


func _cloneRankInfoForAnimation(rankInfo):
	if rankInfo == null:
		return rankInfo
	var clone := RankingNewModule.Player.new(rankInfo.userID, rankInfo.userName, rankInfo.score, rankInfo.lastUpdate,
		rankInfo.gold, rankInfo.country)
	clone.rank = rankInfo.rank
	clone.avatar = rankInfo.avatar
	clone.rewards = rankInfo.rewards
	return clone


func addMyRanking() -> void:
	var mine := RankingNewModule.getInstance().getMyRankInfo()
	if _myRank:
		_myRank.updateRankInfo(mine)
		return
	var popup: Control = ui("_imgPopup")
	_myRank = RankingNewViews.Item.new(true)
	popup.add_child(_myRank)
	_myRank.position = Vector2(popup.size.x * 0.5, popup.size.y * (1.0 - 0.195))
	_myRank.updateRankInfo(mine)


func updateChannel(channel: int) -> void:
	var m := RankingNewModule.getInstance()
	var img: Control = ui("_imgChannel")
	Utility.reloadImageTexture(img, m.getImageGroup(channel, 0))
	if img.size.x > 0 and img.size.y > 0:
		img.pivot_offset = img.size * 0.5
		img.scale = Vector2.ONE * minf(55.0 / img.size.x, 70.0 / img.size.y)
	RankingNewViews._setText(ui("_labelChannelName"), "(" + m.getGroupName(channel) + ")")
	# label + icon + "(group)" centred on the popup, anchors x 0.5, 10 px apart (labels auto size to their text)
	var lc := ui("_labelChannel") as Control
	var ln := ui("_labelChannelName") as Control
	var sc := img.scale.x
	var lcW := lc.get_minimum_size().x
	var lnW := ln.get_minimum_size().x
	var px := 10.0
	var width := lnW + img.size.x * sc + lcW
	var lcX := (ui("_imgPopup") as Control).size.x * 0.5 - width * 0.5 + lcW * 0.5
	var imgX := lcX + lcW * 0.5 + img.size.x * 0.5 * sc + px
	_placeCentreX(lc, lcX, lcW)
	_placeCentreX(img, imgX, img.size.x)
	_placeCentreX(ln, imgX + img.size.x * 0.5 * sc + lnW * 0.5 + px, lnW)


## setAnchorPoint(0.5, y) + x = cx (Cocos, parent space) with width w; percent-x anchored nodes (anchor_left == right)
static func _placeCentreX(n: Control, cx: float, w: float) -> void:
	var pw := (n.get_parent() as Control).size.x
	n.anchor_left = cx / pw
	n.anchor_right = n.anchor_left
	n.offset_left = -w * 0.5
	n.offset_right = w * 0.5
	n.pivot_offset.x = w * 0.5


func getItemsByRank(rank: int) -> RankingNewViews.Item:
	for r in _rows:
		var it: RankingNewViews.Item = r.get_meta(&"item")
		if it and it.getRank() == rank:
			return it
	return null


## scroll offset showing the rank near the top (JS getMyPercent: 3 rows above)
func _offsetOfRank(rank: int) -> float:
	if rank <= 4:
		return 0.0
	return (rank - 3) * (SLOT_HEIGHT + MARGIN)


func onClickMyRanking() -> void:
	var mine := RankingNewModule.getInstance().getMyRankInfo()
	if mine == null:
		return
	_scroll.scroll_to(_offsetOfRank(mine.rank))
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(self):
			var it := getItemsByRank(mine.rank)
			if it:
				it.popup())


## the rank won: my row goes to the new rank, the rows between move down by one, then my row pops
func playEffectUpRank() -> void:
	var m := RankingNewModule.getInstance()
	var mine := m.getMyRankInfo()
	if mine and _oldRank > _newRank:
		m.sortListUser()
		for r in _rows:
			var it: RankingNewViews.Item = r.get_meta(&"item")
			if it:
				it.updateRank()
		var list := m.getListRank()
		for i in mini(list.size(), _rows.size()):
			(_rows[i].get_meta(&"item") as RankingNewViews.Item).updateRankInfo(list[i])
	_scroll.scroll_to(_offsetOfRank(_newRank))
	finishEffectUpRank()


func finishEffectUpRank() -> void:
	if _myRank == null:
		return
	RankingNewModule.getInstance().setMyRankOld(_newRank)
	_myRank.visible = true
	var it := getItemsByRank(_newRank)
	if it:
		it.popup()
	_myRank.updateRankInfo(RankingNewModule.getInstance().getMyRankInfo())


## a player's card at the tapped row item (its centre); the id / level come from a friend search
func showUserDetails(info: RankingNewModule.Player, at: Control) -> void:
	var popup: Control = ui("_imgPopup")
	if _userDetails == null or not is_instance_valid(_userDetails):
		_userDetails = RankingNewViews.UserDetail.new()
		_userDetails.z_index = 5
		popup.add_child(_userDetails)
	_userDetails.id = info.userID
	_userDetails.show_()
	_userDetails.setInfo(info)
	_userDetails.position = popup.get_global_transform_with_canvas().affine_inverse() * at.get_global_transform_with_canvas().origin
	var u = RankingNewModule.getInstance().getUserInfo(info.userID)
	if u == null:
		FriendModule.getInstance().sendFriendSearchRequest(str(info.userID))
	else:
		_userDetails.setId(u.getId(), u.getLevel(), u.getHudId(), FriendModule.getInstance().getData().hasFriend(u.getId()))


## FriendModule.onFriendSearchResponse while the table is open
func userInfoResponse(r) -> void:
	if _userDetails == null or not is_instance_valid(_userDetails) or r.result != 1:
		return
	for f in r.listSearchedFriends:
		if f.getId() == _userDetails.getId():
			_userDetails.setId(f.getId(), f.getLevel(), f.getHudId(), f.isFriend())
			RankingNewModule.getInstance().addUserInfo(f)
			break


func checkAndShowMascot() -> void:
	var mine := RankingNewModule.getInstance().getMyRankInfo()
	if mine == null:
		return
	var remain := RankingNewModule.getInstance().getRemainTime()
	if remain < 3 * 3600 and remain > 30 and mine.getRank() <= 20 and not RankingNewModule.showedMascot:
		RankingNewModule.showedMascot = true
		PopupManager.showLayer(RankingNewViews.MascotLayer.new(), "mascot", self)


func getRows() -> Array:
	return _rows


func getMyRankItem() -> RankingNewViews.Item:
	return _myRank
