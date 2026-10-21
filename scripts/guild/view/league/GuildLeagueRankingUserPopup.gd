## GuildLeagueRankingUserPopup — ported from src/game/guild/view/guild-league/GuildLeagueRankingUserPopup.js
## (+ ck.CountdownTimer; GuildLeagueTabFish is GuildLeagueTabFish.gd) Full-screen ranking of my guild's members by
## league score: header (my guild, my league tier, time left, rank status of my guild), the member rows
## (GuildLeagueUserMilestone), my row under the list (tap = scroll to me), the note.
class_name GuildLeagueRankingUserPopup
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
const POPUP_NAME := "GuildLeagueRankingUserPopup"
const TAG := 123

var _members: Array = []  # GuildMemberData
var _milestones: Array = []
var _myRank: GuildLeagueUserMilestone = null
var _tableView: ScrollList = null
var _countdown: EndlessBossUi.Countdown = null
var _pnl: Control = null


static func create() -> GuildLeagueRankingUserPopup:
	return GuildLeagueRankingUserPopup.new()


static func showPopup(parent: Node = null) -> GuildLeagueRankingUserPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := parent.get_node_or_null(POPUP_NAME) as GuildLeagueRankingUserPopup
	if popup == null:
		popup = create()
		popup.name = POPUP_NAME
		parent.add_child(popup)
		popup.show_popup()
	return popup


func _init() -> void:
	super()
	_initRanking()
	_localize()


func _localize() -> void:
	(ui("_txtNote") as Label).text = Localization.text("txt_league_end_note")


## the background to the screen; the list from under the header to 150 px over the bottom
func _layout() -> void:
	var img: Control = ui("_imgPopup")
	UIUtils.loadTexture(img, Res.background_guild_sub_1)
	Utility.scaleBgrToFull(img)
	var winH := GameUtils.getWinSize(self).y
	var top := winH - (ui("_imgHeader") as Control).size.y
	_pnl.offset_top = -top
	_pnl.offset_bottom = -150
	_myRank.position = Vector2(_pnl.size.x * 0.5, _pnl.size.y)
	_initTableView()


func _initRanking() -> void:
	_initData()
	_initCCS()
	_initMyInfo()
	_initEvents()


func _initData() -> void:
	_members = []
	_milestones = []


func _initCCS() -> void:
	syncAllChild(Ccs.GuildLeagueUserRanking)
	_pnl = ui("_pnl")
	_pnl.mouse_filter = Control.MOUSE_FILTER_PASS
	_countdown = EndlessBossUi.Countdown.new(self, ui("_txtTimeLeft"))


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _initMyInfo() -> void:
	_myRank = GuildLeagueUserMilestoneMine.create()
	_myRank.name = "_myRank"
	_myRank.setTouchCallback(scrollToUser)
	_pnl.add_child(_myRank)


func _initTableView() -> void:
	var size_ := _pnl.size
	_tableView = ScrollList.new()
	_tableView.name = "_tableView"
	_tableView.separation = 0
	_tableView.size = Vector2(size_.x, maxf(0, size_.y - 100))
	_tableView.custom_minimum_size = _tableView.size
	_pnl.add_child(_tableView)
	_pnl.move_child(_tableView, 0)


## RootPopup without a black layer: its listeners only; _initPopup wires _btnBack to _onBtnCloseClicked
func _initEvents() -> void:
	_initPopup(0)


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
	var mainPopup = GuildManager.getInstance().getGuildMainPopup()
	var status = mainPopup.get("_myGuildRankStatus") if mainPopup else null
	var myGuildRankStatus: int = int(status) if status != null else C.LEAGUE_RANK.STAND_STILL
	GuildLeagueRankingGuildMilestoneOther.setRankStatusIcon(ui("_imgRankStatus"), myGuildRankStatus)


func _syncMilestones() -> void:
	var myRank := 0
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	_members = myGuild.getGuildMembers().duplicate()
	_members.sort_custom(func(a, b): return a.getLeagueScore() > b.getLeagueScore())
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
	return Vector2(_pnl.size.x, GuildLeagueUserMilestone.SIZE.y)


func tableCellAtIndex(idx: int) -> Control:
	var cellSize := tableCellSizeForIndex(idx)
	var cell := Control.new()
	cell.name = "cell%d" % idx
	cell.size = cellSize
	cell.custom_minimum_size = cellSize
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var slot := GuildLeagueUserMilestone.create()
	slot.reset()
	slot.position = cellSize * 0.5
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


## onEnter
func _ready() -> void:
	super()
	_layout()
	_syncData()
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, _syncData)
