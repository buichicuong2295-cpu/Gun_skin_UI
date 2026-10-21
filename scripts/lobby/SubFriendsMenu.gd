## SubFriendsMenu — ported from src/game/lobby/ui/SubMenu.js (+ ItemSubMenu.js: itemSubMenu, MenuFriends,
## MenuInviteFriends as inner classes)
## The "community" submenu over the lobby friend button: friends (count of gifts + requests) and, when the invite
## feature runs, invite friend (count of friends who joined). It slides up out of the button (clipped), a tap
## outside it slides it back.
## Not ported: MenuFanpage / MenuHomePage (SUB_MENU_ID 3 / 4, never listed by the JS menu).
class_name SubFriendsMenu
extends Control

const SUB_MENU_ID := {FRIEND_LIST = 1, INVITE_FRIEND = 2, FANPAGE = 3, HOMEPAGE = 4}
const WIDGET_SIZE := Vector2(150, 350)
const BACKGROUND_SIZE := Vector2(92, 265)
const ITEM_H := 110.0
const ITEM_BY := 45.0
const TOUCH_EXTEND_LEFT := 90.0
const MOVE_TIME := 0.7

var widget: Control = null  # clipping layout, its bottom centre on this node
var _background: Control = null  # the sliding panel (image + items)
var _bgImage: NinePatchRect = null
var _items: Array = []  # ItemSubMenu
var isShowing := false
var _tween: Tween = null


func _init() -> void:
	name = "_friendMenu"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true  # addChild(menu, -1): under the button
	initMenu()


func initMenu() -> void:
	_items = []
	addBackground()
	adjust()
	loadItems()


func addBackground() -> void:
	widget = Control.new()
	widget.name = "widget"
	widget.clip_contents = true
	widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(widget)
	_setWidgetHeight(WIDGET_SIZE.y)

	_background = Control.new()
	_background.name = "_background"
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	widget.add_child(_background)
	# Sub_Event_01.png, scale 9 [top 19, bottom 62, left 32, right 32], rotated 180
	_bgImage = NinePatchRect.new()
	_bgImage.name = "image"
	_bgImage.texture = ResMgr.getTexture("Sub_Event_01.png")
	_bgImage.patch_margin_top = 19
	_bgImage.patch_margin_bottom = 62
	_bgImage.patch_margin_left = 32
	_bgImage.patch_margin_right = 32
	_bgImage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.add_child(_bgImage)
	_setBackgroundSize(BACKGROUND_SIZE)


## EndlessBossRankingSubmenu overrides it
func adjust() -> void:
	pass


func loadItems() -> void:
	for it in _items:
		if is_instance_valid(it):
			it.queue_free()
	_items = []
	var ids := [SUB_MENU_ID.FRIEND_LIST]
	if InviteFriendModule.getInstance().getDataInfo():
		ids.append(SUB_MENU_ID.INVITE_FRIEND)
	for i in ids.size():
		var item: ItemSubMenu = ItemSubMenu.create(ids[i])
		item.name = "item"
		_background.add_child(item)
		# the panel is upside down: item i at by + h * i from its top, upright
		item.position = Vector2(_background.size.x * 0.5, ITEM_BY + ITEM_H * i) - item.size * 0.5
		_items.append(item)
	_setBackgroundSize(Vector2(_background.size.x, ITEM_BY + ITEM_H * ids.size()))
	_setWidgetHeight(_background.size.y)


func getItems() -> Array:
	return _items


func updateReddot() -> void:
	for it in _items:
		it.updateReddot()


func showAndHide() -> void:
	if isShowing:
		hideMenu()
	else:
		showMenu()


## slides down into the button (out of the clipping)
func hideMenu() -> void:
	isShowing = false
	_moveBackground(_background.size.y)
	for it in _items:
		it.setEnableTouch(false)


func showMenu() -> void:
	isShowing = true
	_moveBackground(0.0)
	for it in _items:
		it.setEnableTouch(true)
	updateReddot()


## cc.moveTo(0.7).easing(cc.easeExponentialOut())
func _moveBackground(y: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if not is_inside_tree():
		_background.position.y = y
		return
	_tween = _background.create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_background, "position:y", y, MOVE_TIME)


## _onTouchBegan: a touch outside the panel (its rect grown 90 to the left) hides the menu; the friend button
## itself toggles it
func _input(event: InputEvent) -> void:
	if not isShowing or not is_visible_in_tree():
		return
	var pressed: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	var pos: Vector2 = event.position
	var rect := _background.get_global_rect()
	rect.position.x -= TOUCH_EXTEND_LEFT
	rect.size.x += TOUCH_EXTEND_LEFT
	var btn := get_parent() as Control
	if rect.has_point(pos) or (btn and btn.get_global_rect().has_point(pos)):
		return
	hideMenu()


func isMenuShowing() -> bool:
	return isShowing


# ──────────────────────── Helpers ────────────────────────

## the widget's anchor (0.5, 0): its bottom centre on this node
func _setWidgetHeight(h: float) -> void:
	widget.size = Vector2(WIDGET_SIZE.x, h)
	widget.position = Vector2(-WIDGET_SIZE.x * 0.5, -h)
	if _background:
		_background.position.x = (WIDGET_SIZE.x - _background.size.x) * 0.5
		if not isShowing and not (_tween and _tween.is_valid()):
			_background.position.y = h


func _setBackgroundSize(s: Vector2) -> void:
	_background.size = s
	_bgImage.size = s
	_bgImage.pivot_offset = s * 0.5
	_bgImage.rotation_degrees = 180
	_background.position.x = (WIDGET_SIZE.x - s.x) * 0.5


# ──────────────────────── Items ────────────────────────

## itemSubMenu: a 95 x 95 item, its button centred, a red dot with a count
class ItemSubMenu extends Control:
	const ITEM_SIZE := Vector2(95, 95)
	const PRESSED_ZOOM := 0.1

	var _btn: TextureButton = null
	var imageReddot: TextureRect = null
	var _textKey := ""

	static func create(id: int) -> ItemSubMenu:
		match id:
			SubFriendsMenu.SUB_MENU_ID.FRIEND_LIST:
				return MenuFriends.new()
			SubFriendsMenu.SUB_MENU_ID.INVITE_FRIEND:
				return MenuInviteFriends.new()
		return ItemSubMenu.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = getSize()
		custom_minimum_size = size
		addButton()
		reddot()

	func _ready() -> void:
		EventBus.addListenerToNode(self, CustomEvent.EVENT_LOCALIZE, func(_v): _localize())

	func getSize() -> Vector2:
		return ITEM_SIZE

	func setEnableTouch(b: bool) -> void:
		if _btn:
			_btn.mouse_filter = Control.MOUSE_FILTER_STOP if b else Control.MOUSE_FILTER_IGNORE

	func getButton() -> TextureButton:
		return _btn

	## @override
	func addButton() -> void:
		pass

	## @override
	func reddot() -> void:
		pass

	## @override
	func updateReddot() -> void:
		pass

	## @override
	func getNumReddot() -> int:
		return 0

	## @override
	func onButton() -> void:
		pass

	## the button (pressed action), its title at the bottom (26, white, black outline + shadow, fit the width)
	func _addButton(fileName: String, textKey: String) -> void:
		_textKey = textKey
		var tex := ResMgr.getTexture(fileName)
		_btn = TextureButton.new()
		_btn.name = "btn"
		_btn.texture_normal = tex
		_btn.size = tex.get_size() if tex else size
		_btn.pivot_offset = _btn.size * 0.5
		_btn.position = size * 0.5 - _btn.size * 0.5
		add_child(_btn)
		_btn.button_down.connect(func():
			Sound.playSoundEffect(SoundEffects.button_click)
			_btn.create_tween().tween_property(_btn, "scale", Vector2.ONE * (1.0 + PRESSED_ZOOM), 0.05))
		_btn.button_up.connect(func(): _btn.create_tween().tween_property(_btn, "scale", Vector2.ONE, 0.05))
		_btn.pressed.connect(onButton)
		var text := Utility.createText(Localization.text(textKey), 26)
		text.name = "text"
		Utility.setTextColor(text, Color.WHITE)
		Utility.setOutline(text, Color.BLACK, 1)
		var s := Utility._settings(text)
		s.shadow_color = Color.BLACK
		s.shadow_offset = Vector2(0, 2)
		_btn.add_child(text)
		TextUtils.fitTextWidth(text, _btn.size.x)
		var th := text.get_combined_minimum_size().y
		Utility.setCenter(text, Vector2(_btn.size.x * 0.5, th * 0.15), _btn.size.y)

	## common_reddot.png at (0.8, 0.8) of the button, its count (15)
	func _addReddot() -> void:
		imageReddot = TextureRect.new()
		imageReddot.name = "imageReddot"
		imageReddot.texture = ResMgr.getTexture("common_reddot.png")
		imageReddot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rs := imageReddot.texture.get_size() if imageReddot.texture else Vector2(31, 31)
		imageReddot.size = rs
		add_child(imageReddot)
		var bs := _btn.size
		imageReddot.position = Vector2(bs.x * 0.8, bs.y - bs.y * 0.8) - rs * 0.5
		var num := getNumReddot()
		var text := Utility.createText(str(num), 15)
		text.name = "num_reddot"
		Utility.setTextColor(text, Color.WHITE)
		Utility.setOutline(text, Color.BLACK, 1)
		var s := Utility._settings(text)
		s.shadow_color = Color.BLACK
		s.shadow_offset = Vector2(0, 1)
		imageReddot.add_child(text)
		Utility.setCenter(text, rs * 0.5, rs.y)
		imageReddot.visible = num > 0

	func _updateReddot() -> void:
		if imageReddot == null:
			return
		var num := getNumReddot()
		imageReddot.visible = num > 0
		if num > 0:
			(imageReddot.get_node("num_reddot") as Label).text = str(num)

	func _localize() -> void:
		if _btn and _btn.has_node("text") and _textKey != "":
			(_btn.get_node("text") as Label).text = Localization.text(_textKey)


## MenuFriends: the friends list
class MenuFriends extends ItemSubMenu:
	func addButton() -> void:
		_addButton("lobby_friend.png", "txt_friend")

	func reddot() -> void:
		_addReddot()

	func updateReddot() -> void:
		_updateReddot()

	func getNumReddot() -> int:
		var d := FriendModule.getInstance().getData()
		return d.getTotalGift() + d.getNumberOfRequests()

	func onButton() -> void:
		var lobby := InviteFriendModule._lobby()
		if lobby:
			lobby.onBtnFriendClicked()
			lobby.hideMenuSub()


## MenuInviteFriends: the invite friends window
class MenuInviteFriends extends ItemSubMenu:
	func addButton() -> void:
		_addButton("InviteFriend_Button.png", "txt_invite_friend")

	func reddot() -> void:
		_addReddot()

	func updateReddot() -> void:
		_updateReddot()

	func getNumReddot() -> int:
		return InviteFriendModule.getInstance().getNumReddot()

	func onButton() -> void:
		var lobby := InviteFriendModule._lobby()
		InviteFriendModule.getInstance().showguiInviteFriend(lobby)
		if lobby:
			lobby.hideMenuSub()
