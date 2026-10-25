## MiniGameItemSkill — ported from src/game/mini-game/view/MiniGameItemSkill.js (layout Res.mini_game_item_skill)
## Item button used inside mini-games (x2 exp): tap = use one (MINIGAME_USE_ITEM), hold 0.5 s = auto use, radial
## countdown while active, quantity badge. The delegate (mini-game manager) gets deactivateX2ExpItem(userId).
## Node = the Cocos widget (zero size, origin = Cocos position).
## TODO(GĐ3): MedalShopModule (buy the item when out of it).
class_name MiniGameItemSkill
extends BaseNode

var _delegate = null
var autoUse := false
var itemId := -1
var quantity := 0.0
var isUsing := false
var isOnlyIcon := false
var totalTime := 0.0  # second
var endTime := 0.0  # second
var _imgCountDown: TextureProgressBar = null
var _holdTimer: SceneTreeTimer = null
var _counting := false


static func create(id: int, amount: float = 0) -> MiniGameItemSkill:
	var s := MiniGameItemSkill.new()
	s.initItem(id, amount)
	return s


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(Res.mini_game_item_skill)
	offTouchSound()
	_initState()


func getDelegate():
	return _delegate


func setDelegate(value) -> void:
	_delegate = value


func _initState() -> void:
	var btn: BaseButton = ui("_btnItem")
	btn.button_down.connect(_onBtnItemTouchBegan)
	btn.button_up.connect(_onBtnItemTouchEnded)
	(ui("_imgCountDownBgr") as Control).visible = false
	enableAutoUse(false)
	var check: Control = ui("_imgCheck")
	check.mouse_filter = Control.MOUSE_FILTER_STOP
	check.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			enableAutoUse(false))


## onEnterTransitionDidFinish / onExit: INVENTORY_UPDATED listener
func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_d = null): _onInventoryUpdated())


func _process(_dt: float) -> void:
	if _counting:
		countdown()


func initItem(id: int, q: float = 0) -> void:
	itemId = id
	var tex := ResMgr.getTexture(RoomUtil.ITEM_SKILL_NAME + str(itemId) + ".png")
	var btn: Control = ui("_btnItem")
	if tex:
		if btn is TextureButton:
			(btn as TextureButton).texture_normal = tex
		else:
			for st in ["normal", "hover", "pressed", "disabled"]:
				var sb := StyleBoxTexture.new()
				sb.texture = tex
				btn.add_theme_stylebox_override(st, sb)
	setQuantity(q)


## onTouchEndEvent: the BaseNode button wiring calls this on click
func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnItem"):
		_onBtnItemClicked()


func _onBtnItemClicked() -> void:
	if isUsing:
		return
	if quantity <= 0:
		enableAutoUse(false)
		MedalShopModule.getInstance().sendMedalShopInfoRequest(MedalShopData.FROM_MINIGAME)
		MedalShopModule.getInstance().showMedalShop(itemId)  # showMedalShop(100, itemId): the item's tab
		return
	MiniGameManager.getInstance().sendMinigameUseItem(itemId, 1)
	setEnableItem(false)


func enableAutoUse(enable: bool) -> void:
	autoUse = enable
	(ui("_imgCheck") as Control).visible = enable


## setQuantity: badge width 33..64 around the text (font shrinks past 64)
func setQuantity(q: float) -> void:
	if q <= 0:
		q = 0
	quantity = q
	var txt: Label = ui("_txtQuantity")
	var s := Utility._settings(txt)
	s.font_size = 20
	txt.text = MeowUtils.formatNumber(quantity, 4, true)
	var width := txt.get_minimum_size().x + 15
	if width < 33:
		width = 33
	elif width > 64:
		s.font_size = int(20 * (60.0 / width))
		width = 64
	var bgr: Control = ui("_imgQuantityBgr")
	UIUtils.setCocosWidth(bgr, width)
	# JS: x at 50 % of the badge (a wider text stays centred). Offsets around the label's 0.5 anchors, not position:
	# setQuantity also runs before the tree, where a position would ignore the anchors (16.5 px off once laid out)
	txt.offset_left = -bgr.size.x * 0.5
	txt.offset_right = bgr.size.x * 0.5


## createLabelUse(amount): "-1" falling out of the badge
func createLabelUse(amount: int) -> void:
	var label := Utility.createText("-" + str(amount), 30)
	Utility._settings(label).font = Utility.getNumberFont()
	Utility.setTextColor(label, Color.WHITE)
	Utility.setOutline(label, Color8(67, 15, 15), 2)
	var bgr: Control = ui("_imgQuantityBgr")
	var txt: Control = ui("_txtQuantity")
	bgr.add_child(label)
	label.size = label.get_combined_minimum_size()
	label.position = txt.position + txt.size * 0.5 - label.size * 0.5
	var t := label.create_tween()
	t.tween_property(label, "position:y", label.position.y + 20, 0.65)
	t.parallel().tween_property(label, "modulate:a", 0.0, 0.65)
	t.tween_callback(label.queue_free)


func setEnableItem(enable: bool) -> void:
	(ui("_btnItem") as Control).modulate = Color.WHITE if enable else Color8(128, 128, 128)


## use(result, endTime): server answer of MINIGAME_USE_ITEM for me
func use(result: int, end: float) -> void:
	if result == 1:
		endTime = end
		var now := SystemModule.getInstance().getTimeServer() / 1000.0
		totalTime = endTime - now
		setQuantity(quantity - 1)
		LobbyModule.getInstance().removeItemFromInventory(itemId, 1)
		createLabelUse(1)
		if totalTime > 0:
			startCountdown()
	else:
		setEnableItem(true)


func setIsUsing(using: bool) -> void:
	if isOnlyIcon:
		return
	isUsing = using
	setEnableItem(not using)


func startCountdown() -> void:
	createCountdownProgressTimer()
	setIsUsing(true)
	_counting = true


func createCountdownProgressTimer() -> void:
	var bgr: Control = ui("_imgCountDownBgr")
	if _imgCountDown:
		_imgCountDown.queue_free()
	var c := TextureProgressBar.new()
	c.texture_progress = ResMgr.getTexture("room_button_skill_countdown_yellow.png")
	c.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	c.max_value = 100
	c.value = 100
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if c.texture_progress:
		c.size = c.texture_progress.get_size()
	# JS addChild(_imgCountDown, 10): a local z order inside _imgCountDownBgr, so the ring stays under the
	# _imgQuantityBgr sibling. A Godot z_index would lift it over the badge; the child order is enough
	bgr.add_child(c)
	c.position = bgr.size * 0.5 - c.size * 0.5
	_imgCountDown = c
	bgr.visible = true


func countdown() -> void:
	var cur := SystemModule.getInstance().getTimeServer() / 1000.0
	var remain := endTime - cur
	var percent := 0.0
	if totalTime > 0:
		percent = maxf(remain * 100.0 / totalTime, 0.0)
	if _imgCountDown:
		_imgCountDown.value = percent
	if remain <= 0:
		stopCountdown()


func stopCountdown() -> void:
	_counting = false
	(ui("_imgCountDownBgr") as Control).visible = false
	setIsUsing(false)
	if itemId == ItemConstants.ITEM_ID.X2EXP and _delegate:
		_delegate.deactivateX2ExpItem(UserData.currentUserId)
	if quantity <= 0:
		enableAutoUse(false)
	if autoUse:
		_onBtnItemClicked()
	if isOnlyIcon:
		queue_free()


func onlyIcon() -> void:
	isOnlyIcon = true
	(ui("_imgQuantityBgr") as Control).visible = false
	(ui("_btnItem") as BaseButton).disabled = true


func _onInventoryUpdated() -> void:
	setQuantity(ItemsManager.getInstance().getItemAmount(itemId))


func _scheduleEnableAutoUse() -> void:
	enableAutoUse(true)
	_onBtnItemClicked()


## hold 0.5 s -> auto use
func _onBtnItemTouchBegan() -> void:
	var timer := get_tree().create_timer(0.5)
	_holdTimer = timer
	timer.timeout.connect(func():
		if _holdTimer == timer and is_instance_valid(self):
			_holdTimer = null
			_scheduleEnableAutoUse())


func _onBtnItemTouchEnded() -> void:
	_holdTimer = null
