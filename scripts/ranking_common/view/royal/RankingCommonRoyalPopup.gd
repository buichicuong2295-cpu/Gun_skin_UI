## RankingCommonRoyalPopup — ported from src/game/ranking-common/view/royal/RankingCommonRoyalPopup.js
## (layout Ccs.RankingRoyalPopup) The royal (gold) ranking embedded in RankingCommonPopup: the top 3 podium, ranks
## 4+ in a list, my row at the bottom (my rank, else "1000+"; "not eligible yet" when I am richer than the last
## place but not listed), the update time note, and the "N gold more to enter the top M" note when I am poorer.
## Zero-size node, origin = the _imgPopup centre (the JS content size = _imgPopup, anchor (0.5, 0.5)).
class_name RankingCommonRoyalPopup
extends BaseNode

const UPDATE_TIME := "21:00"
const LIST_BOTTOM_SPACE := 85.0
const MINE_Y := 48.0

## ranking.CommonRankingInfo
var _commonInfo = null
## common.RankingUser of ranks 4+ (after _syncTopUsers)
var _users: Array = []
var _rankingUsers: Array = []
var _rankingRewards: Array = []
var _hasMyRank := false
var _myRank: RankingCommonRoyalMilestone = null
var _userTop1: RankingCommonRoyalMilestone = null
var _userTop2: RankingCommonRoyalMilestone = null
var _userTop3: RankingCommonRoyalMilestone = null
var _list: ScrollList = null


static func create() -> RankingCommonRoyalPopup:
	return RankingCommonRoyalPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.RankingRoyalPopup)
	_initPopup()
	_initTopUsers()
	_initMyInfo()
	_initTableView()


## the full-screen layout shifted so the _imgPopup centre is this node's origin
func _initPopup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	size = Vector2.ZERO
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_rootNode.size = DESIGN_SIZE
	var img: Control = ui("_imgPopup")
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# out of the tree the anchored children are not laid out yet: the centre from the anchors
	var centre := Vector2(img.anchor_left * DESIGN_SIZE.x + (img.offset_left + img.offset_right) * 0.5,
		img.anchor_top * DESIGN_SIZE.y + (img.offset_top + img.offset_bottom) * 0.5)
	_rootNode.position = -centre
	if hasUi("_btnBack"):
		ui("_btnBack").visible = false


## the _userTop1..3 placeholders (nested layouts) become milestones in their _nodeTop holders
func _initTopUsers() -> void:
	var tops := []
	for i in [1, 2, 3]:
		var ph: Control = ui("_userTop%d" % i)
		var holder := ph.get_parent()
		var m := RankingCommonRoyalMilestone.create(i)
		m.name = ph.name
		m.position = Vector2.ZERO
		m.scale = ph.scale
		m.z_index = ph.z_index
		holder.remove_child(ph)
		ph.queue_free()
		holder.add_child(m)
		_nodes[String(m.name)] = m
		tops.append(m)
	_userTop1 = tops[0]
	_userTop2 = tops[1]
	_userTop3 = tops[2]


func _initMyInfo() -> void:
	var pnl: Control = ui("_pnl")
	_myRank = RankingCommonRoyalMilestone.create(RankingCommonRoyalMilestone.VARIANT_MINE)
	_myRank.name = "_myRank"
	_myRank.z_index = 2
	pnl.add_child(_myRank)


## cc.TableView (top-down) of the ranks 4+, over the panel above my row
func _initTableView() -> void:
	var pnl: Control = ui("_pnl")
	_list = ScrollList.new()
	_list.name = "_tableView"
	_list.separation = 0
	_list.clip_contents = true
	pnl.add_child(_list)
	pnl.move_child(_list, 0)


## in the tree: the panel is laid out (my row, the list size), the rows can be built
func _ready() -> void:
	var pnl: Control = ui("_pnl")
	_myRank.position = Vector2(pnl.size.x * 0.5, pnl.size.y - MINE_Y)
	_list.position = Vector2.ZERO
	_list.size = Vector2(pnl.size.x, pnl.size.y - LIST_BOTTOM_SPACE)
	_reloadData()


## ranking.CommonRankingInfo or null
func setData(info) -> void:
	_commonInfo = info if info is Dictionary else null
	_rankingUsers = (_commonInfo.get("users", []) as Array).duplicate() if _commonInfo else []
	_users = _rankingUsers.duplicate()
	_rankingRewards = _commonInfo.get("rewards", []) if _commonInfo else []
	_syncData()


func getCommonInfo():
	return _commonInfo


func _syncData() -> void:
	_syncMilestones()
	_syncTopUsers()
	_reloadData()
	_syncNote()


func _syncMilestones() -> void:
	_hasMyRank = false
	_myRank.visible = true
	for i in _rankingUsers.size():
		var u = _rankingUsers[i]
		if u is Dictionary and int(u.get("userID", 0)) == UserData.currentUserId:
			_hasMyRank = true
			_myRank.setInfo(u, i + 1, _rankingRewards)
			break
	if not _hasMyRank:
		_myRank.setInfo(createMineInfo(), "1000+", _rankingRewards)
	_myRank.setNoneVisible(not _hasMyRank and _rankingUsers.size() > 0 and _getMissingGold() <= 0)


func _syncTopUsers() -> void:
	var tops := [_userTop1, _userTop2, _userTop3]
	for i in 3:
		var u = _users[i] if i < _users.size() else null
		tops[i].visible = u != null
		if u != null:
			tops[i].setInfo(u, i + 1, _rankingRewards)
	_users = _users.slice(3)


## tableView.reloadData(): a row per rank 4+
func _reloadData() -> void:
	if not _list.is_inside_tree():
		return
	_list.clear_items()
	var w := _list.size.x
	for idx in _users.size():
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size = Vector2(w, RankingCommonRoyalMilestone.SIZE.y)
		cell.size = cell.custom_minimum_size
		var slot := RankingCommonRoyalMilestone.create(RankingCommonRoyalMilestone.VARIANT_OTHER)
		slot.position = Vector2(w * 0.5, RankingCommonRoyalMilestone.SIZE.y * 0.5)
		cell.add_child(slot)
		slot.reset()
		slot.setInfo(_users[idx], idx + 4, _rankingRewards)
		_list.add_item(cell)


func getListRows() -> Array:
	return _list.get_items()


func getMyRankMilestone() -> RankingCommonRoyalMilestone: return _myRank
func getTopMilestone(rank: int) -> RankingCommonRoyalMilestone: return [_userTop1, _userTop2, _userTop3][rank - 1]
func hasMyRank() -> bool: return _hasMyRank


## the gold I lack to pass the last listed player (0: none / already richer)
func _getMissingGold() -> float:
	var lowest = _rankingUsers[_rankingUsers.size() - 1] if not _rankingUsers.is_empty() else {}
	var gold := float(LobbyModule.getInstance().getMyUserInfo().get("gold", 0))
	return maxf(0.0, float(lowest.get("score", 0)) - gold)


func getMissingGold() -> float:
	return _getMissingGold()


func _syncNote() -> void:
	var timeText := font(UPDATE_TIME, {color = "#90F3DD", outline = "#000000,1"})
	var note := Localization.text("txt_ranking_royal_note_1").replace("{time}", timeText)
	_setHtml(ui("_txtNote"), font(note, {color = "#FFFFFF", outline = "#000000,1"}))
	if not hasUi("_txtNote1"):
		return
	var note1Node: Control = ui("_txtNote1")
	var missingGold := _getMissingGold()
	var showJoinNote := _rankingUsers.size() > 0 and not _hasMyRank and missingGold > 0
	note1Node.visible = showJoinNote
	if not showJoinNote:
		return
	var hl := {color = "#FCCE00", outline = "#000000,1"}
	var note1 := Localization.text("txt_ranking_royal_note_2") \
		.replace("{num1}", font(MeowUtils.formatNumber(missingGold, 13, true), hl)) \
		.replace("{icon}", font("<img src=#common_small_gold.png scale=0.55>", {})) \
		.replace("{num2}", font(str(_rankingUsers.size()), hl))
	_setHtml(note1Node, font(note1, {color = "#FFF9C5"}))


static func _setHtml(n: Node, s: String) -> void:
	if n and n.has_method(&"setString"):
		n.setString(s)
	elif n is Label:
		(n as Label).text = s


## HtmlTextBuilder.create(text).<attrs>.build(): "<font k=v ...> text </font>"
static func font(text: String, attrs: Dictionary) -> String:
	var parts := []
	for k in attrs:
		parts.append("%s=%s" % [k, attrs[k]])
	return "<font" + ((" " + " ".join(parts)) if not parts.is_empty() else "") + "> " + text + " </font>"


## RankingCommonRoyalPopup.createMineInfo(): my row when I am not listed (score = my gold)
static func createMineInfo() -> Dictionary:
	var me := LobbyModule.getInstance().getMyUserInfo()
	var userName := str(me.get("userName", ""))
	if userName == "":
		userName = str(me.get("snsName", ""))
	return {userID = UserData.currentUserId, userName = userName, score = float(me.get("gold", 0)),
		lastUpdated = TimeUtil.now()}
