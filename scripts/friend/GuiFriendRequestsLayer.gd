## GuiFriendRequestsLayer — ported from src/game/friend/ui/GuiFriendRequestsLayer.js (layout Res.GFriendRequestsLayer)
## Add friends: search by id (FRIEND_SEARCH; the found user with "add friend" above the line), and the friend requests
## to me (accept / decline) in a list (ScrollList over image_ListRequests, shorter while a search result shows).
class_name GuiFriendRequestsLayer
extends PopupBehavior

const MIN_HEIGHT_GUI_LIST_REQUESTS := 0.41
const MAX_HEIGHT_GUI_LIST_REQUESTS := 0.56
const ITEM_SIZE_HEIGHT := 106.0

var textField: LineEdit = null
var guiFindResultLayout: GuiFriendFoundLayout = null
var guiListRequests: ScrollList = null
var _listRequests: Array = []
var _listTopY := 0.0


func _init() -> void:
	super()
	syncAllChild(Res.GFriendRequestsLayer)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup(150)
	var win: Control = ui("imagePannelWindow")
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	Utility.reloadImageTexture(ui("imageTitle"), "title_them_ban.png")
	var hint: Label = ui("labelHint")
	hint.visible = false
	if GC.DEFAULT_LANGUAGE == LangsConfig.RU:
		Utility._settings(hint).font_size = 25
	textField = GuiSendMessage.createEditBox(ui("imageTextField"), Localization.text("txt_hint_find_friend"),
		Utility._settings(hint).font_size, Utility._settings(hint).font_color)
	textField.name = "_editFriendSearch"
	textField.text_submitted.connect(func(_t): onBtnFindClicked())
	var res: Control = ui("imagePannelFriendFindResult")
	guiFindResultLayout = GuiFriendFoundLayout.new()
	res.add_child(guiFindResultLayout)
	guiFindResultLayout.position = Vector2(0, 106)  # row origin = its bottom-left
	var list: Control = ui("imageListRequests")
	_listTopY = list.offset_top
	guiListRequests = ScrollList.new()
	guiListRequests.separation = 0
	list.add_child(guiListRequests)
	(ui("labelId") as Label).text = Localization.text("txt_id") + ":"
	(ui("labelBtnFind") as Label).text = Localization.text("txt_find")
	TextUtils.fitTextWidth(ui("labelBtnFind"), 75)
	setFindResultVisible(false)


func _ready() -> void:
	super()
	FriendModule.getInstance().setGuiFriendRequestsLayer(self)


func _exit_tree() -> void:
	if FriendModule.getInstance().guiFriendRequestsLayer == self:
		FriendModule.getInstance().setGuiFriendRequestsLayer(null)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnFind"):
		onBtnFindClicked()


func _onClose() -> void:
	FriendModule.getInstance().getData().clearListSearchedFriends()
	super()


func refresh() -> void:
	var searched: Array = FriendModule.getInstance().getData().getListSearchedFriends()
	if searched.size() > 0:
		guiFindResultLayout.setData(searched[0])
		setFindResultVisible(true)
	else:
		setFindResultVisible(false)
	_listRequests = FriendModule.getInstance().getData().getListRequests()
	_reloadList()


func _reloadList() -> void:
	if not guiListRequests.is_inside_tree():
		_reloadList.call_deferred()
		return
	for item in guiListRequests.get_items():
		item.queue_free()
	guiListRequests.clear_items()
	var w: float = (ui("imageListRequests") as Control).size.x
	for i in _listRequests.size():
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(w, ITEM_SIZE_HEIGHT)
		cell.size = cell.custom_minimum_size
		var row := GuiFriendRequestLayout.new()
		row.setBackgroundVisible(i % 2 == 0)
		row.setData(_listRequests[i])
		cell.add_child(row)
		row.position = Vector2(0, ITEM_SIZE_HEIGHT)
		guiListRequests.add_item(cell)


func onBtnFindClicked() -> void:
	var keyword := textField.text.strip_edges()
	if keyword != "":
		FriendModule.getInstance().sendFriendSearchRequest(keyword)
	else:
		FriendModule._messageBox("txt_please_enter_id")


## the request list is shorter (from its bottom) while the search result shows
func setFindResultVisible(v: bool) -> void:
	guiFindResultLayout.visible = v
	ui("imageLine").visible = v
	var win: Control = ui("imagePannelWindow")
	var winH := win.offset_bottom - win.offset_top
	var h := (MIN_HEIGHT_GUI_LIST_REQUESTS if v else MAX_HEIGHT_GUI_LIST_REQUESTS) * winH
	var list: Control = ui("imageListRequests")
	list.offset_top = list.offset_bottom - h
	guiListRequests.size = Vector2(list.offset_right - list.offset_left, h)


func runActionDisappear() -> void:
	_onBtnCloseClicked()
