## GuildWeeklyMemberContributePopup — ported from src/game/guild/view/guild-lobby/GuildWeeklyMemberContributePopup.js
## (layout Ccs.GuildWeeklyMemberContributePopup) My guild's members by their points this week (most first); a tap on
## a row opens the member detail (the leader's version with promote / demote when I lead).
class_name GuildWeeklyMemberContributePopup
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
const ITEM_MARGIN := 7.0

var _info: GuildData = null
## [{userId, point}]
var _dataList: Array = []
var _scrollList: ScrollList = null
var _memberDetailPopup = null  # GuildMemberDetail


static func showPopup() -> GuildWeeklyMemberContributePopup:
	return PopupManager.showLayerClass(GuildWeeklyMemberContributePopup) as GuildWeeklyMemberContributePopup


static func create() -> GuildWeeklyMemberContributePopup:
	return GuildWeeklyMemberContributePopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildWeeklyMemberContributePopup)
	GuildLobbyUtils.applyTextures(self, "GuildWeeklyMemberContributePopup")
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_initTableView()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


func _initTableView() -> void:
	var listView := ui("_listView") as Control
	_scrollList = ScrollList.new()
	_scrollList.position = Vector2.ZERO
	_scrollList.size = listView.size
	_scrollList.custom_minimum_size = listView.size
	_scrollList.separation = ITEM_MARGIN
	_scrollList.item_align = ScrollList.ItemAlign.CENTER
	listView.add_child(_scrollList)
	_scrollList.item_clicked.connect(_onItemClicked)


func _ready() -> void:
	super()
	syncData()


func syncData() -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	_info = myGuild
	var guildMembers := myGuild.getGuildMembers()
	if guildMembers.size() > 0:
		setMembers(guildMembers)
	else:
		GuildNetworkHandler.getInstance().sendGuildMembersInfoRequest(myGuild.getGuildID())


func setMembers(members: Array) -> void:
	if members == null or members.is_empty():
		return
	var contributeConfigData := GuildManager.getInstance().getContributeConfigData()
	if contributeConfigData == null:
		return
	var topWeeklyContribute := contributeConfigData.getTopWeeklyContributeMap()
	_dataList = members.map(func(member): return {"userId": member.getUserID(),
		"point": float(topWeeklyContribute.get(member.getUserID(), 0))})
	_dataList.sort_custom(func(a, b): return a["point"] > b["point"])
	reloadData()


func reloadData() -> void:
	_scrollList.clear_items()
	for i in _dataList.size():
		var item := GuildWeeklyMemberContributeMilestone.create()
		item.setPressCallback(func(milestone):
			if milestone:
				onShowUserDetail(milestone.getInfo(), GuildLobbyUtils.centerIn(milestone, self)))
		_scrollList.add_item(item)
		updateItemWhenViewable(item, i)
	_scrollList.scroll_to_top()


func updateItemWhenViewable(item: GuildWeeklyMemberContributeMilestone, idx: int) -> void:
	var info: Dictionary = _dataList[idx]
	item.setData(int(info["userId"]), float(info["point"]), idx + 1)


func _onItemClicked(item: Control) -> void:
	if item is GuildWeeklyMemberContributeMilestone:
		(item as GuildWeeklyMemberContributeMilestone)._onMilestoneTouched()


func getItems() -> Array:
	return _scrollList.get_items()


## position: in this popup's coordinates
func onShowUserDetail(info: GuildMemberData, position: Vector2) -> void:
	if _info == null or info == null:
		return
	var meInGuild := _info.getMe()
	if not GuildLobbyUtils.isValid(_memberDetailPopup):
		_memberDetailPopup = GuildMemberDetailLeader.create() if meInGuild and meInGuild.checkPosition(C.MEMBER_POSITION.LEADER) \
			else GuildMemberDetail.create()
		_memberDetailPopup.setInfo(info)
		add_child(_memberDetailPopup)
		_memberDetailPopup.showAt(position)


func getMemberDetailPopup():
	return _memberDetailPopup
