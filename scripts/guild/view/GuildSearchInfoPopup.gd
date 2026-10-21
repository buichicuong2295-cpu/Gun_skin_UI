## GuildSearchInfoPopup — ported from src/game/guild/view/GuildSearchPopup.js (GuildSearchInfoPopup, layout
## Ccs.GuildSearchInfoPopup): the guild list (GuildInfoMilestone rows, ScrollList), searched by name (edit box) and
## province (GuildLocationSelectWidget, "-all-" first), page by page ("load more"). GuildSearchPopup extends it
## (no-guild screen: invitations, create, quick join). The guild detail's "other guilds" opens this one.
## Registered as the manager's search popup while open (the network answers call loadMilestones /
## getGuildMilestone / hide_popup).
class_name GuildSearchInfoPopup
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
const LIST_HEIGHT := 727.0
const LIST_HEIGHT_INVITATION := 757.0

var _locationSelectWidget: GuildLocationSelectWidget = null
var _page := 0
var _canLoadMore := false
var _strBeforeSearching := ""
var _milestones: Array = []  # GuildInfoMilestone | GuildInvitationToJoinMilestone
var _editBox: GuildEditBox = null
var _scrollList: ScrollList = null

var _imgPopup: Control
var _imgHeader: Control
var _imgEditBox: Control
var _txtSearch: Label
var _txtSearchGuild: Label
var _txtNote: Label
var _listView: Control
var _btnLoadMore: BaseButton
var _pnlEmptyGuild: Control
var _nodeLocationWidget: Control


static func create() -> GuildSearchInfoPopup:
	return GuildSearchInfoPopup.new()


## GuildSearchInfoPopup.showPopup
static func showPopup() -> GuildSearchInfoPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("GuildSearchInfoPopup"):
		return null
	var popup := GuildSearchInfoPopup.create()
	popup.name = "GuildSearchInfoPopup"
	parent.add_child(popup)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	_init_()
	_localize()


func _getCCSFile() -> String:
	return Ccs.GuildSearchInfoPopup


func _init_() -> void:
	_initCCS()
	_initPopup()
	_initComponents()
	_initData()
	_initEvents()
	_initStates()
	_initLocationWidgets()


func _initCCS() -> void:
	syncAllChild(_getCCSFile())
	_imgPopup = ui("_imgPopup")
	_btnClose = ui("_btnClose")
	_imgHeader = ui("_imgHeader")
	_imgEditBox = ui("_imgEditBox")
	_txtSearch = ui("_txtSearch")
	_txtSearchGuild = ui("_txtSearchGuild")
	_txtNote = ui("_txtNote")
	_listView = ui("_listView")
	_btnLoadMore = ui("_btnLoadMore")
	_pnlEmptyGuild = ui("_pnlEmptyGuild")
	_nodeLocationWidget = ui("_nodeLocationWidget")
	_imgHeader.position.x += 7


func _localize() -> void:
	_txtNote.text = Localization.text("txt_list")
	_txtSearch.text = Localization.text("txt_search_guild")
	(ui("_txtLoadMore") as Label).text = Localization.text("txt_load_more")
	(ui("_txtEmptyGuild") as Label).text = Localization.text("txt_empty_guild")
	TextUtils.fitTextWidth(_txtSearch, _imgEditBox.size.x * 0.85)
	TextUtils.fitTextWidth(ui("_txtLoadMore"), _btnLoadMore.size.x * 0.9)
	Utility.reloadImageTexture(_imgHeader, "guild_header.png")


func ovr_rootNode() -> Control:
	return _imgPopup


func _initData() -> void:
	_page = 0
	_canLoadMore = false
	_strBeforeSearching = ""
	_milestones = []


func _initEvents() -> void:
	_btnLoadMore.pressed.connect(_onBtnLoadMoreClicked)


func _initStates() -> void:
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgHeader.mouse_filter = Control.MOUSE_FILTER_STOP
	var icon: Control = ui("_imgIconSearch")
	if not icon is BaseButton:
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrollList = ScrollList.new()
	_scrollList.name = "_scrollList"
	_scrollList.size = _listView.size
	_scrollList.custom_minimum_size = _listView.size
	_scrollList.item_align = ScrollList.ItemAlign.CENTER
	_scrollList.separation = 0
	_scrollList.clip_contents = true
	_listView.add_child(_scrollList)
	_scrollList.item_clicked.connect(_onListItemClicked)


## the province picker: "-all-" then the provinces; my default province (or the first) selected; a change searches
func _initLocationWidgets() -> void:
	_locationSelectWidget = GuildLocationSelectWidget.create()
	_locationSelectWidget.setOnChangeCallback(func(_id): requestSearch(true))
	_nodeLocationWidget.add_child(_locationSelectWidget)
	var manager := GuildManager.getInstance()
	var list := [{"code": C.LOCATION_CODE_ALL, "name": "-" + Localization.text("txt_all") + "-"}]
	list.append_array(manager.getLocationList())
	_locationSelectWidget.setOptions(list)
	var selectedId := manager.getDefaultLocationCode()
	if selectedId != "":
		_locationSelectWidget.selectOptionId(selectedId)
	else:
		_locationSelectWidget.selectFirstOption()


func _initComponents() -> void:
	_initSearchBox()


## the edit box over _imgEditBoxTouch (font 24, #92D2FF), its text shown by _txtSearchGuild
func _initSearchBox() -> void:
	var touch: Control = ui("_imgEditBoxTouch")
	_editBox = GuildEditBox.new()
	_editBox.name = "_editBox"
	_editBox.setup(24, Color("#92D2FF"))
	_editBox.size = touch.size if touch.size.x > 0 else _imgEditBox.size
	_editBox.position = touch.position if touch.size.x > 0 else Vector2.ZERO
	_imgEditBox.add_child(_editBox)
	_editBox.setDelegate(self)
	_editBox.setString("")


func _onListItemClicked(item: Control) -> void:
	var m = item.get_child(0) if item.get_child_count() > 0 else null
	if m and m.has_method(&"onMilestonePressed"):
		m.onMilestonePressed()


func _onBtnLoadMoreClicked() -> void:
	if _canLoadMore:
		GuildNetworkHandler.getInstance().sendGetListGuildInfoRequest(_page + 1, _editBox.getString(),
			_locationSelectWidget.getSelectedId())


func adjustSearchBox() -> void:
	var strSearch := _editBox.getString() if _editBox else ""
	var hasSearch := strSearch != ""
	_txtSearch.visible = not hasSearch
	_txtSearchGuild.visible = hasSearch


func editBoxReturn(_editBox_: GuildEditBox) -> void:
	_txtSearchGuild.text = _editBox.getString()
	adjustSearchBox()
	TextUtils.fitTextWidth(_txtSearchGuild, _imgEditBox.size.x - 20)


## the box empties when editing starts (GuildManager.showDisableLayer: not needed, the LineEdit keeps the focus)
func editBoxEditingDidBegin(editBox: GuildEditBox) -> void:
	if editBox:
		editBox.setString("")
	_txtSearch.visible = false
	_txtSearchGuild.visible = false
	_strBeforeSearching = _editBox.getString()


func editBoxEditingDidEnd(_editBox_: GuildEditBox) -> void:
	adjustSearchBox()
	requestSearch()


## a new search (page 0) when the text changed (or forced: the province changed)
func requestSearch(force: bool = false) -> void:
	var strSearch := _editBox.getString()
	if strSearch != _strBeforeSearching or force:
		_page = 0
		GuildNetworkHandler.getInstance().sendGetListGuildInfoRequest(_page, strSearch, _locationSelectWidget.getSelectedId())


## "load more" (and quick join) laid out side by side at the bottom, 30 % of the popup apart
func setCanLoadMore(b: bool) -> void:
	_canLoadMore = b
	_btnLoadMore.visible = b
	var buttons := []
	if b:
		buttons.append(_btnLoadMore)
	var quickJoin = _getBtnQuickJoin()
	if quickJoin:
		buttons.append(quickJoin)
	var popupWidth := _imgPopup.size.x
	var dx := 0.3 * popupWidth
	var xFirst := popupWidth / 2 - 0.5 * (buttons.size() - 1) * dx
	for i in buttons.size():
		UIUtils.setCocosX(buttons[i], xFirst + dx * i)


## GuildSearchPopup's quick join button (none here)
func _getBtnQuickJoin() -> Control:
	return null


func _syncData() -> void:
	GuildNetworkHandler.getInstance().sendGetListGuildInfoRequest(_page, "", _locationSelectWidget.getSelectedId())


## the list of a page: invitations first (GuildSearchPopup), then the guilds (not mine); canLoadMore: hasMore
func loadMilestones(guilds: Array, canLoadMore: bool, page: int) -> void:
	_page = page
	_milestones = []
	_scrollList.clear_items()
	var myGuildInfo := GuildManager.getInstance().getMyGuildInfo()
	var myGuildId := myGuildInfo.getGuildID() if myGuildInfo else -1
	_addInvitationGuild(page)
	var hasInvitation := _milestones.size() > 0
	_txtNote.visible = not hasInvitation
	_setListHeight(LIST_HEIGHT_INVITATION if hasInvitation else LIST_HEIGHT)
	if hasInvitation:
		var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
		var invitationGuilds: Array = commonInfo.getGuildsInvitation() if commonInfo else []
		var invitationGuildIds := invitationGuilds.map(func(g): return g.getGuildID())
		# the guilds already shown as invitations above are left out
		guilds = guilds.filter(func(g): return not invitationGuildIds.has(g.getGuildID()))
		if guilds.size() > 0:
			_scrollList.add_item(createTitleSlot(_txtNote.text, 50))
	for info in guilds:
		if info and info.getGuildID() == myGuildId:
			continue
		var milestone := GuildInfoMilestone.create()
		milestone.reset()
		milestone.setInfo(info)
		_scrollList.add_item(GuildInfoUi.createMileStoneSlot(GuildInfoMilestone.SIZE, milestone))
		_milestones.append(milestone)
	setMilestoneState()
	setCanLoadMore(canLoadMore)
	playAnimLoadMilestones()
	_pnlEmptyGuild.visible = _milestones.size() <= 0


## the list keeps its bottom (Cocos anchor y 0): a taller list covers the note
func _setListHeight(h: float) -> void:
	_listView.offset_top = _listView.offset_bottom - h
	_scrollList.size = Vector2(_scrollList.size.x, h)
	_scrollList.custom_minimum_size = _scrollList.size


func _addInvitationGuild(_page_: int) -> void:
	pass


func createTitleSlot(content: String, height: float) -> Control:
	return GuildInfoUi.createTitleSlot(content, _scrollList.size.x, height)


func setMilestoneState() -> void:
	for m in _milestones:
		if m and m.has_method(&"setViewState"):
			m.setViewState()


func playAnimLoadMilestones() -> void:
	var dt := 0.04
	for i in _milestones.size():
		var m: Control = _milestones[i]
		if m:
			m.modulate.a = 0
			var t := m.create_tween()
			t.tween_interval(i * dt)
			t.tween_property(m, "modulate:a", 1.0, 0.1)


func getGuildMilestone(guildId: int):
	for m in _milestones:
		if m and m.has_method(&"getGuildId") and m.getGuildId() == guildId:
			return m
	return null


func getMilestones() -> Array:
	return _milestones


func getLocationSelectWidget() -> GuildLocationSelectWidget:
	return _locationSelectWidget


func getScrollList() -> ScrollList:
	return _scrollList


## onEnter / onEnterTransitionDidFinish
func _ready() -> void:
	super()
	GuildManager.getInstance().setGuildSearchPopup(self)
	GuildManager.getInstance().checkAndInitFuncQueue()
	GuildNetworkHandler.getInstance().sendGetInviteGuildsRequest()
	_onEnterTransitionDidFinish.call_deferred()


func _onEnterTransitionDidFinish() -> void:
	if is_instance_valid(self) and is_inside_tree():
		_syncData()


func _exit_tree() -> void:
	if GuildManager.getInstance().getGuildSearchPopup() == self:
		GuildManager.getInstance().setGuildSearchPopup(null)
