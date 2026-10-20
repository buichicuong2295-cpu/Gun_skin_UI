## AvatarPopup — ported from src/game/profile/avatar/AvatarPopup.js (layout Ccs.AvatarPopup) + AvatarOptionWidget
## (avatar/AvatarOption.js, layout Ccs.AvatarOption): the avatars to choose from (rows of 3, 150 px apart, ScrollList
## over _scrollView), the current one selected; locked ones show a lock and the unlock note; Apply sends CHANGE_AVATAR.
class_name AvatarPopup
extends PopupBehavior

const DX := 150.0
const DY := 150.0
const N_COL := 3

var _avatarWidgets: Array = []  # OptionWidget
var _scroll: ScrollList = null


static func showPopup() -> AvatarPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := parent.get_node_or_null("AvatarPopup") as AvatarPopup
	if popup == null:
		popup = PopupManager.showLayer(AvatarPopup.new(), "AvatarPopup", parent) as AvatarPopup
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.AvatarPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	var tex := load(Res.background_avatar_popup) as Texture2D
	if tex:
		(ui("_imgPopup") as TextureRect).texture = tex
	InventoryItemUI._setText(ui("_txtTitle"), Localization.text("txt_avatar"))
	InventoryItemUI._setText(ui("_txtApply"), Localization.text("txt_apply"))
	var year: int = Time.get_date_dict_from_system()["year"]
	InventoryItemUI._setText(ui("_txtNote"), Localization.text("txt_avatar_unlock_1").replace("{1}", str(year)))
	var sv: ScrollContainer = ui("_scrollView")
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	for c in sv.get_children():
		if c is Control:
			(c as Control).visible = false
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_scroll)


func _ready() -> void:
	super()
	_syncAvatars.call_deferred()


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnApply"):
		_onBtnApplyClicked()


func _onBtnApplyClicked() -> void:
	var avatar := getSelectedAvatar()
	if avatar:
		if not avatar.isLocked():
			AvatarModule.getInstance().sendChangeAvatarRequest(avatar.getAvatarType(), avatar.getAvatarId())
		hide_popup()


## rows of 3 widgets, DX / DY apart, centred
func _syncAvatars() -> void:
	var avatars := AvatarModule.getInstance().getListAvatar()
	var current: String = LobbyModule.getInstance().getMyUserInfo().get("avatar", "")
	_avatarWidgets = []
	_scroll.clear_items()
	var w := _scroll.size.x
	var row: Control = null
	for i in avatars.size():
		if i % N_COL == 0:
			row = Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.custom_minimum_size = Vector2(w, DY)
			row.size = row.custom_minimum_size
			_scroll.add_item(row)
		var widget := OptionWidget.new()
		row.add_child(widget)
		var col := i % N_COL
		var n := mini(N_COL, avatars.size() - (i - col))
		widget.position = Vector2(w * 0.5 + (col - (n - 1) * 0.5) * DX, DY * 0.5)
		widget.setInfo(avatars[i])
		widget.setPressCallback(onSelectAvatar)
		_avatarWidgets.append(widget)
	onSelectAvatar(current)


func onSelectAvatar(avatarStr: String) -> void:
	for w in _avatarWidgets:
		var sel: bool = w.getAvatarStr() == avatarStr
		w.setSelected(sel)
		if sel:
			ui("_txtNote").visible = w.isLocked()


func getSelectedAvatar() -> OptionWidget:
	for w in _avatarWidgets:
		if w.isSelected():
			return w
	return null


## AvatarOptionWidget: square avatar in its frame, lock / shadow / highlight / tick; the origin is its centre
class OptionWidget extends BaseNode:
	var _info: AvatarModule.Option = null
	var _isLocked := false
	var _isSelected := false
	var _pressedCallback: Callable = Callable()
	var _avatar: Avatar = null

	func _init() -> void:
		super()
		syncAllChild(Ccs.AvatarOption)
		var bg: Control = ui("_imgBg")
		bg.mouse_filter = Control.MOUSE_FILTER_PASS
		bg.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				Sound.playSoundEffect(SoundEffects.button_click)
				if _pressedCallback.is_valid() and _info:
					_pressedCallback.call(_info.getAvatarString()))
		var img: Control = ui("_imgAvatar")
		_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
		_avatar.position = img.size * 0.5 + Vector2(0, 2)  # (x, y - 2) in Cocos
		_avatar.adaptWithSize(img.size.x, img.size.y)
		_avatar.setBorderVisible(false)
		img.add_child(_avatar)

	func setInfo(info: AvatarModule.Option) -> void:
		_info = info
		setLocked(not info.isUnlocked())
		_avatar.updateAvatar(info.getAvatarString())

	func setLocked(b: bool) -> void:
		_isLocked = b
		ui("_imgLock").visible = b
		ui("_imgShadow").visible = b

	func setSelected(b: bool) -> void:
		_isSelected = b
		ui("_imgTick").visible = b
		ui("_imgHighLight").visible = b
		if not _isLocked:
			ui("_imgShadow").visible = b

	func getAvatarId() -> int:
		return _info.getAvatarId() if _info else 0

	func getAvatarType() -> int:
		return _info.getAvatarType() if _info else 0

	func getAvatarStr() -> String:
		return _info.getAvatarString() if _info else ""

	func setPressCallback(cb: Callable) -> void:
		_pressedCallback = cb

	func isLocked() -> bool:
		return _isLocked

	func isSelected() -> bool:
		return _isSelected
