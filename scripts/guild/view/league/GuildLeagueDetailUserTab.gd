## GuildLeagueDetailUserTab — ported from src/game/guild/view/guild-league/GuildLeagueDetailUserTab.js
## (+ ck.CountdownTimer) The "Thành viên" tab of the league detail popup: the top 3 members on the board (flags,
## their rewards when my guild is promoted), my guild (badge, name, members, id), my league tier (medal, name, time
## left, promotion / relegation icon), the members by league score (GuildLeagueUserMilestone rows), my row under the
## list (tap = scroll to me). Zero-size node, origin = the bottom centre.
class_name GuildLeagueDetailUserTab
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const DESIGN_HEIGHT := 1136.0
const TAG := 123

var _members: Array = []  # GuildMemberData
var _milestones: Array = []
var _myRank: GuildLeagueUserMilestone = null
var _tab: GuildLeagueDetailTab = null
var _countdown: EndlessBossUi.Countdown = null
var _tableView: ScrollList = null
var _pnl: Control = null


static func create() -> GuildLeagueDetailUserTab:
	var t := GuildLeagueDetailUserTab.new()
	t.syncAllChild(Ccs.GuildLeagueDetailUserTab)
	GuildLeagueUi.loadMissingTextures(t, {"_imgBackgroundGuildInfo": "guild-league/Slot_Guild_Info.png"})
	t._initTab()
	return t


func _initTab() -> void:
	_pnl = ui("_pnl")
	_pnl.mouse_filter = Control.MOUSE_FILTER_PASS
	_tab = GuildLeagueDetailTab.adoptFrom(ui("_tab"))
	_countdown = EndlessBossUi.Countdown.new(self, ui("_txtTimeLeft"))
	_initData()
	_initMyInfo()
	_initEvents()
	_localize()


func _initData() -> void:
	_members = []
	_milestones = []


## my row on the panel's bottom centre (zOrder 2: over the list)
func _initMyInfo() -> void:
	_myRank = GuildLeagueUserMilestoneMine.create()
	_myRank.name = "_myRank"
	_myRank.setTouchCallback(scrollToUser)
	_pnl.add_child(_myRank)


func _initEvents() -> void:
	pass


## the tab grows with the screen: the list, the board and the header go up by dy, the background grows
func _layout() -> void:
	var dy := GameUtils.getWinSize(self).y - DESIGN_HEIGHT
	if dy != 0:
		_pnl.offset_top -= dy
		(ui("_nodeMemberBoard") as Control).position.y -= dy
		(ui("_layoutHeader") as Control).position.y -= dy
		(ui("_imgBgr") as Control).offset_top -= dy
	_myRank.position = Vector2(_pnl.size.x * 0.5, _pnl.size.y)
	_initTableView()


func _localize() -> void:
	(ui("_txtNote") as Label).text = Localization.text("txt_league_end_note")


func getTabWidget() -> GuildLeagueDetailTab:
	return _tab


## (pnl width, pnl height - 100) from the panel's top
func _initTableView() -> void:
	var size_ := _pnl.size
	_tableView = ScrollList.new()
	_tableView.name = "_tableView"
	_tableView.separation = 0
	_tableView.size = Vector2(size_.x, maxf(0, size_.y - 100))
	_tableView.custom_minimum_size = _tableView.size
	_pnl.add_child(_tableView)
	_pnl.move_child(_tableView, 0)


func setMilestones(milestones) -> void:
	if milestones == null:
		return
	for m in _milestones:
		if is_instance_valid(m):
			m.queue_free()
	_milestones = []


func setExpireTime(endTime: float) -> void:
	_countdown.setExpireTime(endTime)


func syncData() -> void:
	_syncData()


func _syncData(_d = null) -> void:
	_syncTopMembers()
	_syncMilestones()
	_syncLeagueInfo()
	_reloadData()


func _syncLeagueInfo() -> void:
	var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
	if myLeague == null:
		return
	var rank := myLeague.getTier()
	(ui("_txtGuildLeague") as Label).text = Localization.text("txt_guild_tier_%d" % rank)
	Utility.reloadImageTexture(ui("_imgGuildLeagueMedal"), "guild_medal_%d.png" % rank)
	setExpireTime(myLeague.getEndTime())
	GuildLeagueRankingGuildMilestoneOther.setRankStatusIcon(ui("_imgRankStatus"), myLeague.getLeagueType())


func _sortedMembers(myGuild: GuildData) -> Array:
	var members := myGuild.getGuildMembers().duplicate()
	members.sort_custom(func(a, b): return a.getLeagueScore() > b.getLeagueScore())
	return members


func _syncMilestones() -> void:
	var myRank := 0
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	_members = _sortedMembers(myGuild)
	for i in _members.size():
		if _members[i] and GuildUtils.isMe(_members[i].getUserID()):
			myRank = i + 1
	# my rank
	var meInGuild := GuildManager.getInstance().getMeInMyGuild()
	if meInGuild:
		_myRank.setInfo(meInGuild, myRank)
	# common info
	(ui("_txtGuildID") as Label).text = "ID %d" % myGuild.getGuildID()
	(ui("_txtGuildName") as Label).text = myGuild.getGuildName()
	(ui("_txtGuildMember") as Label).text = "%d/%s" % [_members.size(), str(myGuild.getGuildNumMember().get("max", 0))]
	Utility.reloadImageTexture(ui("_imgGuildBadge"), GuildUtils.getGuildBadgeFile(myGuild.getGuildAvatar()))


func tableCellSizeForIndex(_idx: int) -> Vector2:
	return Vector2(_pnl.size.x, GuildLeagueUserMilestone.SIZE.y + 10)


## a cell: the row's anchor point at (pnl width / 2, SIZE.height / 2) of the cell
func tableCellAtIndex(idx: int) -> Control:
	var cellSize := tableCellSizeForIndex(idx)
	var cell := Control.new()
	cell.name = "cell%d" % idx
	cell.size = cellSize
	cell.custom_minimum_size = cellSize
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var slot := GuildLeagueUserMilestone.create()
	slot.reset()
	slot.position = Vector2(cellSize.x * 0.5, cellSize.y - GuildLeagueUserMilestone.SIZE.y * 0.5)
	cell.add_child(slot)
	cell.set_meta(&"slot", slot)
	slot.setInfo(_members[idx], idx + 1)
	return cell


func numberOfCellsInTableView() -> int:
	return _members.size()


func _reloadData() -> void:
	if _tableView == null:
		return
	_tableView.clear_items()
	for idx in numberOfCellsInTableView():
		_tableView.add_item(tableCellAtIndex(idx))


func getTableView() -> ScrollList:
	return _tableView


func getMyRank() -> GuildLeagueUserMilestone:
	return _myRank


func scrollToUser(userId: int) -> void:
	if _tableView == null:
		return
	var index := 0
	for i in _members.size():
		if _members[i] and _members[i].getUserID() == userId:
			index = i
	_tableView.scroll_to(index * GuildLeagueUserMilestone.SIZE.y, 0.2)


func _syncTopMembers() -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
	if myGuild == null:
		return
	_members = _sortedMembers(myGuild)
	var myLeagueType: int = myLeague.getLeagueType() if myLeague else C.LEAGUE_RANK.STAND_STILL
	var rewardVisible := myLeagueType == C.LEAGUE_RANK.PROMOTION
	# sync 3 top user
	_syncTopMember(_members[0] if _members.size() > 0 else null, 1, ui("_nodeMemberTop1"), rewardVisible)
	_syncTopMember(_members[1] if _members.size() > 1 else null, 2, ui("_nodeMemberTop2"), rewardVisible)
	_syncTopMember(_members[2] if _members.size() > 2 else null, 3, ui("_nodeMemberTop3"), rewardVisible)
	_syncTopRewards()


func _syncTopMember(user: GuildMemberData, index: int, node: Control, rewardVisible: bool) -> void:
	if user == null or node == null:
		return
	node.visible = true
	var old := node.get_node_or_null("milestone")
	if old:
		node.remove_child(old)
		old.queue_free()
	var milestone := GuildLeagueUserMilestoneTop.create()
	milestone.name = "milestone"
	milestone.setInfo(user, index)
	milestone.setRewardVisible(rewardVisible)
	node.add_child(milestone)


func _syncTopRewards() -> void:
	var info := GuildManager.getInstance().getMyGuildLeagueInfo()
	var rewardInfo: Array = info.getRankUserRewards() if info else []
	if info == null:
		return
	var nodes := [ui("_nodeMemberTop1"), ui("_nodeMemberTop2"), ui("_nodeMemberTop3")]
	for i in nodes.size():
		var rewards = rewardInfo[i] if i < rewardInfo.size() else null
		var milestone = (nodes[i] as Node).get_node_or_null("milestone")
		if rewards and milestone:
			milestone.setRewards(rewards["rewards"])


func getTopMilestone(rank: int) -> GuildLeagueUserMilestoneTop:
	var node: Node = ui("_nodeMemberTop%d" % rank)
	return node.get_node_or_null("milestone") as GuildLeagueUserMilestoneTop if node else null


## onEnter: the layout needs the screen size; the ranking info refreshes it
func _ready() -> void:
	_layout()
	_syncData()
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, _syncData)
