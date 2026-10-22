## GuiFriendListLayer — ported from src/game/friend/ui/GuiFriendListLayer.js (layout Res.GFriendListLayer)
## Friends list: rows (GuiFriendListLayout in a ScrollList over image_PannelFriends, sorted: gifts, online, streak,
## gold — or for a quest), add friend (badge with the request count) -> GuiFriendRequestsLayer, the heart / ring popup
## (GuiFriendGift), the friend card (GuiFriendInfoLayer), gold fly-ups.
## Opening asks for the friend list (once) like onEnter.
## Call / join buttons per STATE_CALL_JOIN_ROOM (in a room: call, else join); opening asks for the friends' status.
## TODO(GĐ4): Facebook invite button. (The Event13 info request on exit was removed from the JS.)
class_name GuiFriendListLayer
extends PopupBehavior

const ITEM_SIZE_WIDTH := 500.0
const ITEM_SIZE_HEIGHT := 106.0
const STATE_CALL_JOIN_ROOM := {CALLABLE = 1, JOINABLE = 2, DISABLED = 3}

var _listFriends: Array = []
var _questAction := 0
var _stateCallJoinRoom: int = STATE_CALL_JOIN_ROOM.JOINABLE
var listView: ScrollList = null
var guiFriendGift: GuiFriendGift = null
var guiFriendInfo: GuiFriendInfoLayer = null
var _items: Array = []  # GuiFriendListLayout, in list order


func _init() -> void:
	super()
	syncAllChild(Res.GFriendListLayer)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup(150)
	(ui("imagePannelWindow") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	Utility.reloadImageTexture(ui("imageTitle"), "title_ban_be.png")
	# the list under the friends frame (the frame is drawn over it, setLocalZOrder(1))
	var panel: NinePatchRect = ui("imagePannelFriends")
	# csd Scale9: origin (25, 30), centre 19 x 12 (the converted layout has no patch margins)
	if panel.texture:
		var ts := panel.texture.get_size()
		panel.patch_margin_left = 25
		panel.patch_margin_top = 30
		panel.patch_margin_right = int(ts.x) - 25 - 19
		panel.patch_margin_bottom = int(ts.y) - 30 - 12
	listView = ScrollList.new()
	listView.separation = 0
	listView.item_align = ScrollList.ItemAlign.CENTER
	var win: Control = ui("imagePannelWindow")
	win.add_child(listView)
	win.move_child(listView, panel.get_index())
	var c := InventoryItemUI._anchorCenter(panel)
	listView.size = panel.size - Vector2(10, 10)
	listView.position = c - listView.size * 0.5
	listView.item_clicked.connect(_onItemClicked)
	guiFriendGift = GuiFriendGift.new()
	guiFriendGift.visible = false
	guiFriendGift.z_index = 5
	add_child(guiFriendGift)
	setReddotRequestVisible(false)
	setBtnInviteVisible(false)  # TODO(GĐ4): Facebook accounts with invites left
	var la: Label = ui("labelAddFriend")
	la.text = Localization.text("txt_add_friend")
	if GC.DEFAULT_LANGUAGE == LangsConfig.MM:
		Utility._settings(la).font_size = 16
	TextUtils.fitTextWidth(la, (ui("btnAddFriend") as Control).size.x - 10)
	(ui("labelInviteFriend") as Label).text = Localization.text("txt_invite_friend")


func _ready() -> void:
	super()
	FriendModule.getInstance().setGuiFriendListLayer(self)
	FriendModule.getInstance().sendGetFriendListRequest()
	InviteFriendToBoardModule.getInstance().sendIngameInviteGetFriendStatusRequest()
	if RoomScene.instance:
		setStateCallJoinRoom(STATE_CALL_JOIN_ROOM.CALLABLE)


func _exit_tree() -> void:
	if FriendModule.getInstance().guiFriendListLayer == self:
		FriendModule.getInstance().setGuiFriendListLayer(null)


func onTouchEndEvent(sender: Control) -> void:
	hideGuiFriendGift()
	if sender == ui("btnAddFriend"):
		FriendModule.getInstance().showAddFriendLayer(get_parent())


func _onItemClicked(item: Control) -> void:
	hideGuiFriendGift()
	for c in item.get_children():
		if c is GuiFriendListLayout:
			c.onBtnInfoClicked()


func setStateCallJoinRoom(state: int) -> void:
	_stateCallJoinRoom = state
	for it in _items:
		if is_instance_valid(it):
			it.setStateBtnCallJoinRoom(state)


func getStateCallJoinRoom() -> int:
	return _stateCallJoinRoom


func setQuestAction(q: int) -> void:
	_questAction = q


func refresh() -> void:
	refreshReddots()
	_listFriends = FriendModule.getInstance().getData().getListFriendsSortedByConditions(_questAction)
	_reloadData()


func _reloadData() -> void:
	if not listView.is_inside_tree():
		_reloadData.call_deferred()
		return
	for item in listView.get_items():
		item.queue_free()
	listView.clear_items()
	_items = []
	for i in _listFriends.size():
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(ITEM_SIZE_WIDTH, ITEM_SIZE_HEIGHT)
		cell.size = cell.custom_minimum_size
		var row := GuiFriendListLayout.new()
		row.setGuiFriendListLayer(self)  # before setData: the call / join state comes from the list
		row.setBackgroundVisible(i % 2 == 0)
		row.setData(_listFriends[i])
		cell.add_child(row)
		row.position = Vector2(0, ITEM_SIZE_HEIGHT)
		listView.add_item(cell)
		_items.append(row)


func refreshFriend(id: int) -> void:
	var item := getItemByFriendId(id)
	if item:
		item.refresh()


func refreshReddots() -> void:
	var n := FriendModule.getInstance().getData().getNumberOfRequests()
	(ui("labelNumRequests") as Label).text = "99+" if n > 99 else str(n)
	setReddotRequestVisible(n > 0)


func setReddotRequestVisible(v: bool) -> void:
	ui("imageRedDotFriendRequests").visible = v


func setBtnInviteVisible(v: bool) -> void:
	ui("btnInviteFriend").visible = v
	var win: Control = ui("imagePannelWindow")
	var btn: Control = ui("btnAddFriend")
	var x := (0.3 if v else 0.5) * (win.offset_right - win.offset_left)
	btn.anchor_left = 0
	btn.anchor_right = 0
	var w := btn.offset_right - btn.offset_left
	btn.offset_left = x - w * 0.5
	btn.offset_right = x + w * 0.5


func getItemByFriendId(id: int) -> GuiFriendListLayout:
	for it in _items:
		if is_instance_valid(it) and it.getId() == id:
			return it
	return null


func _toLocal(globalPos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * globalPos


## free gold sent: "+gold" floats up from the avatar
func runActionGiftSent(friendId: int, goldSent: int) -> void:
	var item := getItemByFriendId(friendId)
	if item:
		_flyReward(item.getAvatarPosition(), goldSent)


## gifts taken: "+gold" floats up from the gift button
func runActionGiftReceived(friendId: int, goldReceived: int) -> void:
	var item := getItemByFriendId(friendId)
	if item:
		_flyReward(item.getGiftPosition(), goldReceived)


func _flyReward(globalPos: Vector2, gold: int) -> void:
	var node := GuiRewardNode.new()
	node.z_index = 6
	add_child(node)
	node.position = _toLocal(globalPos)
	node.setReward(gold)
	node.runActionFly()


func showGuiFriendGift(friendId: int) -> void:
	var item := getItemByFriendId(friendId)
	if item:
		guiFriendGift.refresh()
		guiFriendGift.setFriendId(friendId)
		# centred on the gift button, kept on screen
		var p := item.getGiftPosition()
		var half: float = (guiFriendGift.ui("imagePannel") as Control).size.x * 0.5
		var win := GameUtils.getWinSize(self)
		p.x = clampf(p.x, half + 5, win.x - half - 5)
		guiFriendGift.position = _toLocal(p)
		guiFriendGift.runActionAppear()


func hideGuiFriendGift() -> void:
	guiFriendGift.runActionDisappear()


func showGuiFriendInfo(friendId: int) -> void:
	var item := getItemByFriendId(friendId)
	if item == null:
		return
	if not is_instance_valid(guiFriendInfo):
		guiFriendInfo = GuiFriendInfoLayer.new()
		guiFriendInfo.z_index = 7
		add_child(guiFriendInfo)
	guiFriendInfo.refresh(friendId)
	var win: Control = ui("imagePannelWindow")
	var winCentre := win.get_global_transform_with_canvas() * (win.size * 0.5)
	guiFriendInfo.setPanelGlobalCentre.call_deferred(Vector2(winCentre.x + 10, item.getPositionCell().y))
	guiFriendInfo.runActionAppear()


func hideGuiFriendInfo() -> void:
	if is_instance_valid(guiFriendInfo):
		guiFriendInfo.queue_free()
		guiFriendInfo = null


func runActionGiftItemSent(itemId: int) -> void:
	guiFriendGift.runActionGiftItemSent(itemId)


func runActionDisappear() -> void:
	_onBtnCloseClicked()
