## InteractPopup — src/game/room/ui/interact/InteractPopup.js (layout _ccs.InteractPopup, + InteractUserAvatar,
## InteractItemRow / InteractItem): the popup of a tapped player in the room. The row of the players of the room
## (me first, left / right arrows), the selected one's avatar / name / level / gold / flag / membership frame / add
## friend, the interact items to send (price in gold or the amount owned, a 2 s cooldown after a lucky money; locked
## on my own profile) and the profile tab (InteractProfileTab).
## Also: free roses, the big avatar popup, streak fires, profile hints.
class_name InteractPopup
extends BaseNode

const CCS := "res://scenes/ccs/game/freemode/interact/InteractPopup.tscn"
const MAX_USERS := 4
## the player name size of the plain ranks (MemberShipNameEffect makes it bigger for the ranks with a name effect)
const NAME_FONT_SIZE := 26
## the ranks with a spine icon (Icon_TL_CB) on the frame; offsetTop: from the frame top to the centre of the static
## icon on frame_member_ship_N.png
const MEMBER_SHIP_SPINE := {MemberShipConstants.MEMBER_ID.THAN_LONG: {"anim": "ThanLong", "offsetTop": 84},
	MemberShipConstants.MEMBER_ID.CON_BANG: {"anim": "ConBang", "offsetTop": 80}}

var _layoutRoot: Control
var _imgAvatar: Control
var _txtUserName: Label
var _txtUserLevel: Label
var _txtGold: Label
var _imgFlag: TextureRect
var _imgFrameMemberShip: TextureRect
var _btnAddFriend: BaseButton
var _btnClose: BaseButton
var _nodeAvatars: Control
var _pnlTab: Control
var _pnlInteractItems: Control
var _pnlLockItems: Control
var _layoutBtnLeft: Control
var _layoutBtnRight: Control
var _avatar: Avatar = null
var _userAvatars: Array = []  # InteractUserAvatar
var _currentSelected: InteractUserAvatar = null
var _currentSelectedIndex := -1
var _currentUserInfo = null  # the room user dict
var _itemRow: InteractItemRow
var _profileTab: InteractProfileTab
var _bgr: ColorRect
var _layoutName: Control
var _memberShipSpine: SpineSprite = null  # made lazily (most users have no such rank), hidden for other ranks
var _memberShipSpineAnim := ""


func _init() -> void:
	super()
	name = "InteractPopup"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr = ColorRect.new()
	_bgr.name = "_bgr"
	_bgr.color = Color(0, 0, 0, 140 / 255.0)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bgr)
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hide_())
	syncAllChild(CCS)
	_layoutRoot = ui("_layoutRoot")
	_layoutRoot.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, swallow)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # the frame overhangs _layoutRoot
	_imgAvatar = ui("_imgAvatar")
	_txtUserName = ui("_txtUserName")
	_layoutName = ui("_layoutName")
	_txtUserLevel = ui("_txtUserLevel")
	_txtGold = ui("_txtGold")
	_imgFlag = ui("_imgFlag")
	_imgFrameMemberShip = ui("_imgFrameMemberShip")
	_btnAddFriend = ui("_btnAddFriend")
	_btnClose = ui("_btnClose")
	_nodeAvatars = ui("_nodeAvatars")
	_pnlTab = ui("_pnlTab")
	_pnlInteractItems = ui("_pnlInteractItems")
	_pnlLockItems = ui("_pnlLockItems")
	_layoutBtnLeft = ui("_layoutBtnLeft")
	_layoutBtnRight = ui("_layoutBtnRight")
	# enableBigAvatarPopup: a tap on the big avatar (the ccs zoom icon shows it) opens PopupBigAvatar
	_imgAvatar.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgAvatar.gui_input.connect(func(e): if _isClick(e): _openBigAvatar())
	for b in [_layoutBtnLeft, _layoutBtnRight]:
		b.mouse_filter = Control.MOUSE_FILTER_STOP
	_layoutBtnLeft.gui_input.connect(func(e): if _isClick(e): _switchUser(-1))
	_layoutBtnRight.gui_input.connect(func(e): if _isClick(e): _switchUser(1))
	_profileTab = InteractProfileTab.new()
	_pnlTab.add_child(_profileTab)
	_profileTab.setHintDelegate(self)
	_profileTab.position = Vector2(_pnlTab.size.x * 0.5, 0)  # (50 %, top) Cocos
	_itemRow = InteractItemRow.new()
	CCZOrder.addChild(_pnlInteractItems, _itemRow, 0)  # Z_ORDER.ITEM_ROW
	CCZOrder.setLocalZOrder(_pnlLockItems, 1)  # Z_ORDER.LOCK_ITEMS: over the row (draw + picks follow the tree order)
	_pnlLockItems.mouse_filter = Control.MOUSE_FILTER_STOP
	_pnlLockItems.visible = false
	for i in MAX_USERS:
		var ua := InteractUserAvatar.new()
		ua.visible = false
		ua.clicked.connect(onClickedUserAvatar)
		_nodeAvatars.add_child(ua)
		_userAvatars.append(ua)


static func _isClick(e: InputEvent) -> bool:
	return e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnClose:
		hide_()
	elif sender == _btnAddFriend:
		_onBtnAddFriendClicked()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		hide_()


# ──────────────────────── Users ────────────────────────

func _switchUser(diff: int) -> void:
	var vis := _visibleAvatars()
	if vis.is_empty():
		return
	var next := posmod(_currentSelectedIndex + diff, vis.size())
	onClickedUserAvatar(vis[next])


func _visibleAvatars() -> Array:
	return _userAvatars.filter(func(u): return u.visible)


func _layoutUserAvatars() -> void:
	var vis := _visibleAvatars()
	for i in vis.size():
		vis[i].position = Vector2((i - (vis.size() - 1) / 2.0) * 110, 0)
	var one := vis.size() <= 1
	_layoutBtnLeft.visible = not one
	_layoutBtnRight.visible = not one


## refreshPanelUsers: the users of the room, me first
func refreshPanelUsers() -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var users := []
	for p in room.listPlayers:
		if p.userInfo:
			users.append(p.userInfo)
	var me := RoomModule.getInstance().myUserId
	users.sort_custom(func(a, b): return a["userId"] == me and b["userId"] != me)
	for ua in _userAvatars:
		ua.visible = false
	for i in mini(users.size(), _userAvatars.size()):
		var ua: InteractUserAvatar = _userAvatars[i]
		ua.visible = true
		ua.setUserInfo(users[i])
		var sel: bool = _currentUserInfo != null and users[i]["userId"] == _currentUserInfo["userId"]
		ua.setSelected(sel)
		if sel:
			_setCurrentSelected(ua)
	_layoutUserAvatars()


func _openBigAvatar() -> PopupBigAvatar:
	if _currentUserInfo == null:
		return null
	return PopupBigAvatar.showPopup({"initialUserInfo": _currentUserInfo, "onUserChange": _syncSelectedUserById.bind()})


## the big avatar popup moved to another player: select them here too
func _syncSelectedUserById(info) -> void:
	for ua in _visibleAvatars():
		if ua.getUserId() == int(info.get("userId", -1)):
			onClickedUserAvatar(ua)
			return


func onClickedUserAvatar(ua: InteractUserAvatar) -> void:
	if ua == null or ua.isSelected() or ua.getUserInfo() == null:
		return
	_setCurrentSelected(ua)
	setInfo(ua.getUserInfo())


func _setCurrentSelected(ua: InteractUserAvatar) -> void:
	if _currentSelected and _currentSelected != ua:
		_currentSelected.setSelected(false)
	ua.setSelected(true)
	_currentSelected = ua
	_currentSelectedIndex = _visibleAvatars().find(ua)


func onUserLeaveRoom(userId: int) -> void:
	for ua in _userAvatars:
		if ua.visible and ua.getUserId() == userId:
			ua.visible = false
			_layoutUserAvatars()
			if ua == _currentSelected:
				var next := _visibleAvatars()
				if next.is_empty():
					hide_()
				else:
					_currentSelected = null
					onClickedUserAvatar(next[0])
			return


func onUserGoldUpdate(userId: int, gold: float) -> void:
	if getCurrentUserId() == userId:
		_txtGold.text = MeowUtils.formatNumber(gold, 18, true)


# ──────────────────────── Info ────────────────────────

func setInfo(info: Dictionary) -> void:
	_currentUserInfo = info
	var me := RoomModule.getInstance().myUserId
	var uid: int = info["userId"]
	_btnAddFriend.modulate.a = 1
	_btnAddFriend.visible = uid != me and not FriendModule.getInstance().getData().hasFriend(uid)
	_updateAvatar(info)
	var flag := GameUtils.getFlag(int(info.get("country", 0)))
	_imgFlag.visible = flag != ""
	if flag != "":
		Utility.reloadImageTexture(_imgFlag, flag)
	showMemberShip(int(info.get("memberShipLevel", 0)))
	_profileTab.setInfo(info)
	_pnlLockItems.visible = uid == me  # my own profile: no item to send to myself
	_txtGold.text = MeowUtils.numberToStringWithComma(float(info.get("gold", 0)))


func _updateAvatar(info: Dictionary) -> void:
	if _avatar:
		_avatar.queue_free()
	_avatar = Avatar.create(str(info.get("avatar", "")), Avatar.AVATAR_TYPE_SQUARE)
	_avatar.name = "_avatar"
	_avatar.position = _imgAvatar.size * 0.5
	_avatar.adaptWithSize(_imgAvatar.size.x, _imgAvatar.size.y)
	CCZOrder.addChild(_imgAvatar, _avatar, 1)
	_txtUserName.text = LobbyLayer.getDisplayName(info)
	# the ranks with a name effect get a step bigger name (8f25c3401b); the size fitTextWidth starts from too
	# (formatName shrinks it from there to 200 px, a long name doesn't run into the add friend button)
	MemberShipNameEffect.clearFromText(_txtUserName)
	var fontSize := MemberShipNameEffect.getFontSize(NAME_FONT_SIZE, info.get("memberShipLevel", 0))
	_txtUserName.set_meta(&"_defaultFontSize", fontSize)
	Utility._settings(_txtUserName).font_size = fontSize
	MeowUtils.formatName(_txtUserName, 200)
	_txtUserLevel.text = "Lv. " + str(info.get("level", 0))


## the membership frame over the popup, higher for the higher cards; Con Bang (7) at y 328 and the name block 6
## lower (413244d059); the spine icon of Than Long / Con Bang over the frame's static icon (741a0a936d)
func showMemberShip(level: int) -> void:
	_imgFrameMemberShip.visible = level > 0
	var layoutRootHeight := _layoutRoot.size.y
	var layoutNameY := layoutRootHeight
	if level > 0:
		Utility.reloadImageTexture(_imgFrameMemberShip, "frame_member_ship_%d.png" % level)
		match level:
			1: UIUtils.setCocosY(_imgFrameMemberShip, layoutRootHeight * 0.54)
			2: UIUtils.setCocosY(_imgFrameMemberShip, layoutRootHeight * 0.55)
			3, 8: UIUtils.setCocosY(_imgFrameMemberShip, layoutRootHeight * 0.56)
			4, 5, 6: UIUtils.setCocosY(_imgFrameMemberShip, layoutRootHeight * 0.57)
			7:
				UIUtils.setCocosY(_imgFrameMemberShip, 328)
				layoutNameY = layoutRootHeight - 6
	UIUtils.setCocosY(_layoutName, layoutNameY)
	_updateMemberShipSpine(level)
	# the name effect of the rank (as the broadcast bar's), AFTER _updateAvatar: on the name's final text + size
	MemberShipNameEffect.applyToText(_txtUserName, level)


## _updateMemberShipSpine(level): the Than Long / Con Bang spine icon over the static one at the frame top, a
## child of the frame (it follows the frame's y), made lazily; other ranks only hide it (no new one back and forth)
func _updateMemberShipSpine(level: int) -> void:
	var config: Dictionary = MEMBER_SHIP_SPINE.get(level, {})
	if config.is_empty():
		if is_instance_valid(_memberShipSpine):
			_memberShipSpine.visible = false
		return
	if not is_instance_valid(_memberShipSpine):
		var spine := SpineUtils.createFromAtlas(Res.spine_member_ship_icon_atlas)
		if spine == null:
			return
		spine.name = "_memberShipSpine"
		spine.scale = Vector2.ONE * 0.72
		MemberShipUtils.setIconSpineBg(spine, true)
		CCZOrder.addChild(_imgFrameMemberShip, spine, 1)
		_memberShipSpine = spine
		_memberShipSpineAnim = ""
	# the texture load above resized the frame to the rank's picture
	_memberShipSpine.visible = true
	_memberShipSpine.position = Vector2(_imgFrameMemberShip.size.x * 0.5, float(config["offsetTop"]))
	if _memberShipSpineAnim != config["anim"]:
		_memberShipSpine.get_animation_state().set_animation(config["anim"], true, 0)
		_memberShipSpine.update_skeleton(0)
		var sk := _memberShipSpine.get_skeleton()
		MemberShipUtils.applyIconSpineEffect(_memberShipSpine, config["anim"], sk.get_bounds() if sk else Rect2())
		_memberShipSpineAnim = config["anim"]


func getMemberShipSpine() -> SpineSprite:
	return _memberShipSpine if is_instance_valid(_memberShipSpine) and _memberShipSpine.visible else null


func _onBtnAddFriendClicked() -> void:
	var t := _btnAddFriend.create_tween()
	t.tween_property(_btnAddFriend, "modulate:a", 0.0, 0.2)
	if getCurrentUserId() < 0:
		return
	FriendModule.getInstance().sendAddFriendRequest(getCurrentUserId())


func getCurrentUserId() -> int:
	return int(_currentUserInfo["userId"]) if _currentUserInfo else -1


func refresh() -> void:
	refreshPanelUsers()
	_itemRow.refresh()


func updateQuantityFromInventory() -> void:
	_itemRow.updateQuantityFromInventory()


## updateRoseAmount(amount, bonusAt server s): the free roses (one more every 60 s up to 9)
func updateRoseAmount(roseAmount: int, roseBonusAt: float) -> void:
	_itemRow.updateRoseAmount(roseAmount, roseBonusAt)


## show(userInfo): over the room (z 200)
func show_(info: Dictionary) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	if get_parent():
		get_parent().remove_child(self)
	room.add_child(self)
	z_index = RoomScene.layerZ(200)  # getCurrScreen().addChild(this, 200): a RoomLayer child
	# the item row is laid out once the panel anchors are resolved (in the tree)
	_itemRow.position = _pnlInteractItems.size * 0.5
	_itemRow.layoutInWidth(_pnlInteractItems.size.x)
	setInfo(info)
	refresh()
	ActionGame.showPopup(_layoutRoot)


func hide_() -> void:
	if get_parent() == null:
		return
	ActionGame.hidePopup(_layoutRoot, func():
		if get_parent():
			get_parent().remove_child(self)
		_layoutRoot.modulate.a = 1
		_layoutRoot.scale = Vector2.ONE
		_currentUserInfo = null
		MemberShipNameEffect.clearFromText(_txtUserName))  # the popup is kept: the next setInfo applies it again


func isShowing() -> bool:
	return get_parent() != null


func getItemRow() -> InteractItemRow:
	return _itemRow


func getProfileTab() -> InteractProfileTab:
	return _profileTab


## InteractUserAvatar: a small avatar in the users row, selected frame
class InteractUserAvatar extends BaseNode:
	signal clicked(ua)
	var _userInfo = null
	var _avatar: Avatar = null

	func _init() -> void:
		super()
		name = "InteractUserAvatar"
		syncAllChild("res://scenes/ccs/game/freemode/interact/InteractUserAvatar.tscn")
		# the nested StreakFireIcon.tscn also has a "_root" (the deeper one wins in ui()): take ours by path
		var root: Control = getRootNode().get_node("_root")
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		root.gui_input.connect(func(e): if InteractPopup._isClick(e): clicked.emit(self))
		var holder: Control = ui("_avatar")
		holder.self_modulate.a = 0
		_avatar = Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
		_avatar.setBoxSizing(Avatar.BoxSizing.ContentBox)
		_avatar.position = holder.size * 0.5
		_avatar.adaptWithSize(holder.size.x, holder.size.y)
		holder.add_child(_avatar)
		_initStreakIcon(root)
		setSelected(false)

	var _streakIcon: StreakFireIcon = null

	## the ccs placeholder (a bare StreakFireIcon.tscn) -> a real StreakFireIcon at its place
	func _initStreakIcon(root: Control) -> void:
		var holder := root.get_node_or_null("_streakIcon") as Control
		if holder == null:
			return
		holder.visible = false
		_streakIcon = StreakFireIcon.create()
		_streakIcon.name = "streakFireIcon"
		_streakIcon.visible = false
		root.add_child(_streakIcon)
		for k in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom"]:
			_streakIcon.set(k, holder.get(k))  # same anchor point, offsets 0: placed once in the tree

	func getStreakIcon() -> StreakFireIcon:
		return _streakIcon

	## my streak (StreakManager, when ported) or the player's profile streakLevel
	func _updateStreak() -> void:
		if _streakIcon == null or _userInfo == null:
			return
		var streak := 0
		var uid := getUserId()
		if uid == RoomModule.getInstance().myUserId:
			var sm = _streakManager()
			if sm:
				streak = int(sm.getInstance().getData().getCurrentStreak())
		else:
			streak = int(RoomModule.getInstance().getPlayerProfile(uid).get("streakLevel", 0))
		_streakIcon.visible = streak > 0
		if streak > 0:
			_streakIcon.setNumber(streak)

	static func _streakManager():
		for c in ProjectSettings.get_global_class_list():
			if c["class"] == "StreakManager":
				return load(c["path"])
		return null

	func getUserInfo(): return _userInfo
	func getUserId() -> int: return int(_userInfo["userId"]) if _userInfo else 0

	func setUserInfo(info: Dictionary) -> void:
		_userInfo = info
		_avatar.updateAvatar(str(info.get("avatar", "")))
		_updateStreak()

	func isSelected() -> bool: return (ui("_imgSelected") as CanvasItem).visible
	func setSelected(v: bool) -> void: (ui("_imgSelected") as CanvasItem).visible = v


## InteractItemRow: the interact items of ITEM_CONSTANT_INFO (but the brick) in one row, shrunk to fit
class InteractItemRow extends Control:
	const SPACING := 10.0
	const MARGIN_X := 20.0
	const HIDDEN := [ItemConstants.ITEM_ID.BRICK]
	var _items: Array = []
	var _layoutWidth := 0.0

	func _init() -> void:
		name = "_itemRow"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for it in LobbyModule.getInstance()._listGameItems:
			var id := int(it.get("itemId", 0))
			if id in HIDDEN:
				continue
			var item := InteractItem.new()
			item.initItem(id, float(it.get("prizeByChannel", 0)))
			item.setOnAvailabilityChanged(_relayout)
			add_child(item)
			_items.append(item)

	## layoutInWidth(width): the available items (an event item without amount is hidden, 2c42d1ea82) in one row
	func layoutInWidth(width: float) -> void:
		_layoutWidth = width
		var items := _items.filter(func(item):
			item.visible = item.isAvailable()
			return item.visible)
		var n := items.size()
		if n <= 0:
			return
		width -= MARGIN_X * 2
		var total := n * InteractItem.SIZE.x + (n - 1) * SPACING
		var s := minf(1.0, width / total)
		var step := (InteractItem.SIZE.x + SPACING) * s
		var bx := -step * (n - 1) * 0.5
		for i in n:
			items[i].setBaseScale(s)
			items[i].position = Vector2(bx + step * i, 0)

	func _relayout() -> void:
		if _layoutWidth > 0:
			layoutInWidth(_layoutWidth)

	func getItems() -> Array: return _items

	func refresh() -> void:
		for slot in _items:
			var it := LobbyModule.getInstance().getGameItem(slot.itemId)
			if not it.is_empty():
				slot.initItem(slot.itemId, float(it.get("prizeByChannel", 0)))
		updateQuantityFromInventory()

	## the free rose keeps the server count unless the inventory holds roses
	func updateQuantityFromInventory() -> void:
		for slot in _items:
			var im := ItemsManager.getInstance()
			if im.getItemInventory(slot.itemId) != null or slot.itemId != ItemConstants.ITEM_ID.ROSE:
				slot.updateQuantity(int(im.getItemAmount(slot.itemId)))

	func updateRoseAmount(roseAmount: int, roseBonusAt: float) -> void:
		for slot in _items:
			if slot.itemId == ItemConstants.ITEM_ID.ROSE:
				slot.updateQuantity(roseAmount)
				slot.startCountdownAddRoseAmount(roseBonusAt if roseBonusAt != 0 else Time.get_unix_time_from_system())
				break


## InteractItem: one item to send (picture, "x amount" or the gold price, the radial cooldown of the lucky money)
class InteractItem extends BaseNode:
	const SIZE := Vector2(107, 110)
	const TOUCH_SCALE := 0.93
	const COUNT_DOWN_USING := 2.0
	const MAX_ROSE_AMOUNT := 9
	var itemId := 0
	var _quantity := 0
	var _goldSend := 0.0
	var _baseScale := 1.0
	var _txtPrice: TextWithIcon
	var _busy := false

	func _init() -> void:
		super()
		name = "item"
		syncAllChild("res://scenes/ccs/game/freemode/interact/InteractItem.tscn")
		var bg: Control = ui("_imgBg")
		bg.mouse_filter = Control.MOUSE_FILTER_STOP
		bg.gui_input.connect(_onSlotTouched)
		_txtPrice = TextWithIcon.createIconFirst("", "common_small_gold.png", 24, Utility.getDefaultFont())
		_txtPrice.setIconScale(0.65)
		_txtPrice.enableOutline(Color("#1A1A1A"), 1)
		CCZOrder.addChild(bg, _txtPrice, 1)
		_txtPrice.position = Vector2(bg.size.x * 0.5, bg.size.y - 17)
		showItemQuantity(false)


	func setBaseScale(s: float) -> void:
		_baseScale = s if s > 0 else 1.0
		scale = Vector2.ONE * _baseScale

	func initItem(id: int, price: float) -> void:
		itemId = id
		_goldSend = price
		(ui("_imgToFreeItem") as CanvasItem).visible = _goldSend < 0
		var frames := {ItemConstants.ITEM_ID.ROSE: "room_item_rose.png", ItemConstants.ITEM_ID.HEART: "room_item_heart.png",
			ItemConstants.ITEM_ID.RING: "room_item_ring.png", ItemConstants.ITEM_ID.SHIT: "room_item_mantom.png",
			ItemConstants.ITEM_ID.BRICK: "room_item_gach.png", ItemConstants.ITEM_ID.CASH: "room_item_cash.png",
			ItemConstants.ITEM_ID.LIXI: "lucky_money_icon_freemode.png"}
		Utility.reloadImageTexture(ui("_imgItem"), frames.get(id, ItemUtils.getItemImage(id)))
		updateQuantity(_quantity)
		# _refresh: the free rose restarts its countdown each time the popup opens
		if itemId == ItemConstants.ITEM_ID.ROSE and _roseBonusAtServer > 0:
			stopCountdownUpdateRoseAmount()
			startCountdownAddRoseAmount(_roseBonusAtServer)
			showItemQuantity(true)
			updateQuantity(_quantity)

	var _onAvailabilityChanged: Callable

	func updateQuantity(q: int) -> void:
		var wasAvailable := isAvailable()
		_quantity = maxi(q, 0)
		var lb: Label = ui("_txtQuantity")
		if itemId == ItemConstants.ITEM_ID.ROSE:
			lb.text = "%d/%d" % [_quantity, MAX_ROSE_AMOUNT]
			showItemQuantity(true)
		else:
			lb.text = "x%d" % _quantity
			showItemQuantity(_quantity > 0)
		if wasAvailable != isAvailable() and _onAvailabilityChanged.is_valid():
			_onAvailabilityChanged.call()

	## isAvailable: an event item (lucky money...) is sent only from the bag — none: its slot is hidden instead of
	## showing "not yet available"
	func isAvailable() -> bool:
		return not (_isEventItem() and _quantity <= 0)

	func setOnAvailabilityChanged(callback: Callable) -> void:
		_onAvailabilityChanged = callback

	func getQuantity() -> int: return _quantity

	# ── the free rose: +1 every TIME_TO_ADD_ROSE s (server time) up to MAX_ROSE_AMOUNT, the bar fills meanwhile
	const TIME_TO_ADD_ROSE := 60.0
	var _roseBonusAt := 0.0  # ms, server time of the next rose
	var _roseBonusAtServer := 0.0  # s, the last rose given (restarts the countdown in initItem)
	var _roseCounting := false  # only the free rose counts (startCountdownAddRoseAmount)

	func startCountdownAddRoseAmount(roseBonusAt: float) -> void:
		_roseBonusAtServer = roseBonusAt
		_roseBonusAt = roseBonusAt * 1000 + TIME_TO_ADD_ROSE * 1000
		_roseCounting = _quantity < MAX_ROSE_AMOUNT

	func stopCountdownUpdateRoseAmount() -> void:
		_roseCounting = false

	func getRoseProgress() -> float:
		return (ui("_imgToFreeItem") as Range).value

	func _process(_dt: float) -> void:
		if not _roseCounting:
			return
		var remain := _roseBonusAt - SystemModule.getInstance().getTimeServer()
		if remain <= 0:
			remain = TIME_TO_ADD_ROSE * 1000
			_roseBonusAt += TIME_TO_ADD_ROSE * 1000
			_roseBonusAtServer = (_roseBonusAt - TIME_TO_ADD_ROSE * 1000) / 1000
			updateQuantity(_quantity + 1)
			if _quantity >= MAX_ROSE_AMOUNT:
				stopCountdownUpdateRoseAmount()
		var percent := maxf(0.0, (TIME_TO_ADD_ROSE - remain / 1000.0) * 100 / TIME_TO_ADD_ROSE)
		(ui("_imgToFreeItem") as Range).value = percent
	func getPriceText() -> String: return _txtPrice.getString()

	func _isEventItem() -> bool:
		return itemId == ItemConstants.ITEM_ID.LIXI  # ItemsManager.checkItemInteractEvent

	func showItemQuantity(show: bool) -> void:
		if _isEventItem() and _quantity <= 0:
			_txtPrice.setString(Localization.text("not_yet_available"))
			_txtPrice.setIconVisible(false)
			(ui("_imgShadow") as CanvasItem).visible = true
			return
		(ui("_txtQuantity") as CanvasItem).visible = show
		(ui("_imgShadow") as CanvasItem).visible = false
		if show or _goldSend <= 0:
			_txtPrice.setString(Localization.text("txt_free"))
			_txtPrice.setIconVisible(false)
		else:
			_txtPrice.setString(MeowUtils.formatNumber(_goldSend, 5, true))
			_txtPrice.setIconVisible(true)

	func _onSlotTouched(e: InputEvent) -> void:
		if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT or _busy:
			return
		if _isEventItem() and _quantity <= 0:
			return
		if e.pressed:
			scale = Vector2.ONE * _baseScale * TOUCH_SCALE
		else:
			scale = Vector2.ONE * _baseScale
			var bg: Control = ui("_imgBg")
			if Rect2(Vector2.ZERO, bg.size).has_point(bg.get_local_mouse_position()):  # TOUCH_CANCELED: no send
				sendItem()

	## sendItem: owned ones first; else pay in gold (a toast when my gold is short); the rose is only owned
	func sendItem() -> void:
		var rm := RoomModule.getInstance()
		var target := rm.getCurrUserReactId()
		if RoomScene.instance == null or RoomScene.instance.getUserById(target) == null:
			rm.hideGuiUseItem()
			return
		if _quantity > 0:
			updateQuantity(_quantity - 1)
			rm.cmdSendIngameUseItem(target, itemId)
			if _isEventItem():
				_onCountdownUsing()
		elif itemId == ItemConstants.ITEM_ID.ROSE:
			NotificationLayer.getInstance().notifyBot(Localization.text("notice_not_enought_item").replace("@item@", Localization.text("txt_item_rose")))
		else:
			var my := RoomScene.instance.myGun
			if my and my.userInfo and my.userInfo["gold"] < _goldSend:
				if ScreenMgr.isInFreemodeScreen():
					NotificationLayer.getInstance().notifyBot(Localization.text("notice_not_enought_gold"))
			else:
				rm.cmdSendIngameUseItem(target, itemId)

	func _onCountdownUsing() -> void:
		_busy = true
		var t := create_tween()
		t.tween_interval(COUNT_DOWN_USING)
		t.tween_callback(func(): _busy = false)



# ──────────────────────── Hint bubble (ItemHint over the popup) ────────────────────────

const HINT_AUTO_HIDE := 4.0
var _hint: ItemHint = null


func _getHint() -> ItemHint:
	if _hint == null or not is_instance_valid(_hint):
		_hint = ItemHint.create()
		_hint.visible = false
		CCZOrder.addChild(self, _hint, 20)  # Z_ORDER.HINT
	return _hint


## showTextHintAtNode(node, name, desc): a bubble for a profile entry (the text is built by the caller)
func showTextHintAtNode(node: Node, n: String, desc: String) -> void:
	var h := _prepareHint(node, _nodeHeight(node) * 0.5)
	h.show_hint(ItemConstants.ITEM_ID.UNKNOWN, HINT_AUTO_HIDE)
	h.setItemName(n)
	h.setItemDescription(desc)


## showItemHintAtNode(node, itemId): the item's name / description from its config (skins)
func showItemHintAtNode(node: Node, itemId: int) -> void:
	var sy: float = node.scale.y if "scale" in node else 1.0
	var h := _prepareHint(node, _nodeHeight(node) * sy * 0.5)
	h.show_hint(itemId, HINT_AUTO_HIDE)


func getHint() -> ItemHint:
	return _hint


static func _nodeHeight(node: Node) -> float:
	return (node as Control).size.y if node is Control else 0.0


## the bubble anchored over the node (popup local space), flipped / shifted at the screen edges
func _prepareHint(node: Node, offsetY: float) -> ItemHint:
	var h := _getHint()
	h.resetItemID()
	var g: Vector2 = (node as CanvasItem).get_global_transform_with_canvas() * ((node as Control).size * 0.5 if node is Control else Vector2.ZERO)
	h.position = get_global_transform_with_canvas().affine_inverse() * g
	h.autoLayout(offsetY)
	return h
