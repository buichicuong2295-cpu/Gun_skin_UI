## ItemBuffWidget — ported from src/game/room/ui/itembuff/ItemBuffWidget.js (layout Ccs.ItemBuffWidget):
## one buff item of the buff list: picture (icon_buff_<id>), amount badge, "-n" when spent, green radial while in use,
## grey radial while cooling down. Tap = use; hold 0.5 s = auto use (tap the auto-use ring to stop it).
## The node's origin is the item centre.
class_name ItemBuffWidget
extends BaseNode

enum CountdownType { NONE, COOLDOWN, USING }

var _itemId := 0
var _amount := 0.0
var _itemEnabled := true
var _isAutoUse := false
var _countdownType := CountdownType.NONE
var _totalTime := 0.0
var _expireTime := 0.0
var _usingTime := 0.0
var _cooldownTime := 0.0
var _root: Control
var _imgItem: TextureRect
var _layoutAutoUse: Control
var _layoutAmount: Control
var _imgAmountBg: Control
var _txtAmount: Label
var _txtSpend: Label
var _progressUsing: TextureProgressBar
var _progressCooldown: TextureProgressBar = null
var _activeProgress: TextureProgressBar = null
var _holdTimer: SceneTreeTimer = null
var _pressedWhileAuto := false
var _onOutOfItemCallback := Callable()


static func create() -> ItemBuffWidget:
	return ItemBuffWidget.new()


func _init() -> void:
	super()
	name = "ItemBuffWidget"
	syncAllChild(Ccs.ItemBuffWidget)
	_root = ui("_root")
	_root.add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # no background colour in the JS layout
	_imgItem = ui("_imgItem")
	_imgItem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_layoutAutoUse = ui("_layoutAutoUse")
	_layoutAutoUse.mouse_filter = Control.MOUSE_FILTER_IGNORE  # _root takes the tap and runs _onClickAutoUse (_pressedWhileAuto)
	_layoutAmount = ui("_layoutAmount")
	_imgAmountBg = ui("_imgAmountBg")
	_txtAmount = ui("_txtAmount")
	_txtSpend = ui("_txtSpend")
	_replaceProgressUsing()
	(ui("_imgCountdownBg") as CanvasItem).visible = false
	_txtSpend.visible = false
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_onRootInput)
	setIsAutoUse(false)
	_applyState("StateNormal")
	set_process(false)


## the ccs _progressUsing is a picture; the JS turns it into a radial cc.ProgressTimer
func _replaceProgressUsing() -> void:
	var src: TextureRect = ui("_progressUsing")
	_progressUsing = TextureProgressBar.new()
	_progressUsing.name = "_progressUsingTimer"
	_progressUsing.texture_progress = src.texture
	_progressUsing.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	_progressUsing.nine_patch_stretch = true
	_progressUsing.max_value = 100
	_progressUsing.value = 100
	_progressUsing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	src.add_child(_progressUsing)
	_progressUsing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	src.self_modulate.a = 0.0  # the timer draws instead (visibility still follows the state animations)


func setData(itemId: int, itemAmount: float) -> void:
	setItemId(itemId)
	setAmount(itemAmount)


func setItemId(itemId: int) -> void:
	_itemId = itemId
	var file := RoomUtil.ITEM_BUFF_NAME + str(itemId) + ".png"
	_imgItem.texture = ResMgr.getFrame(file)
	_createProgressCooldown(file)
	_initTimeConfig(itemId)


func getItemId() -> int:
	return _itemId


func _createProgressCooldown(file: String) -> void:
	if _progressCooldown and is_instance_valid(_progressCooldown):
		_progressCooldown.queue_free()
	_progressCooldown = TextureProgressBar.new()
	_progressCooldown.name = "_progressCooldown"
	_progressCooldown.texture_progress = ResMgr.getFrame(file)
	_progressCooldown.tint_progress = Color8(128, 128, 128)
	_progressCooldown.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	_progressCooldown.max_value = 100
	_progressCooldown.value = 100
	_progressCooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progressCooldown.nine_patch_stretch = true
	(ui("_nodeProgressCooldown") as Control).add_child(_progressCooldown)
	_layoutCooldown()


func _ready() -> void:
	_layoutCooldown()  # the anchored layout has its sizes now


## the grey timer covers the item picture's fitted box (the holder sits at the centre of _layoutItem)
func _layoutCooldown() -> void:
	if _progressCooldown == null:
		return
	var box := _imgItem.size
	var tex := _progressCooldown.texture_progress
	if tex and tex.get_size().x > 0:
		var k := minf(box.x / tex.get_size().x, box.y / tex.get_size().y)
		box = tex.get_size() * k
	_progressCooldown.size = box
	_progressCooldown.position = -box * 0.5


func _initTimeConfig(itemId: int) -> void:
	var inv := LobbyModule.getInstance().getInventoryItem(itemId)
	_usingTime = float(inv.get("time", 0))
	_cooldownTime = float(inv.get("cooldown", 0))


func setAmount(amount: float = 0) -> void:
	_amount = amount
	_layoutAmount.visible = amount > 0
	if amount > 0:
		updateTextAmount()


func getItemAmount() -> float:
	return _amount


## the badge grows with the text (at least 33 px), centred on the bottom of the item
func updateTextAmount() -> void:
	var text := MeowUtils.formatNumber(_amount, 4, true)
	var factor := getItemFactor()
	if factor > 1:
		text += "/" + str(factor)
	_txtAmount.text = text
	var w := maxf(33, _txtAmount.get_minimum_size().x + 20)
	_layoutAmount.offset_left = -w * 0.5  # anchored at the bottom centre of _root
	_layoutAmount.offset_right = w * 0.5
	# the text spans the badge, centred
	_txtAmount.anchor_left = 0
	_txtAmount.anchor_right = 1
	_txtAmount.offset_left = 0
	_txtAmount.offset_right = 0
	_txtAmount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## spendAmount: the badge counts down and "-n" floats down 20 px, fading (0.65 s)
func spendAmount(spent: float) -> void:
	_amount -= spent
	updateTextAmount()
	playAnimSpend(spent)


func playAnimSpend(amount: float) -> void:
	_txtSpend.text = "-" + str(int(amount))
	_txtSpend.size = _txtSpend.get_minimum_size()
	var p := _root.size * 0.5 - _txtSpend.size * 0.5
	_txtSpend.position = p
	_txtSpend.visible = true
	_txtSpend.modulate.a = 1.0
	var t := _txtSpend.create_tween().set_parallel()
	t.tween_property(_txtSpend, "position", p + Vector2(0, 20), 0.65)
	t.tween_property(_txtSpend, "modulate:a", 0.0, 0.65)


## getItemFactor: always 1 for buffs (the JS keeps getMyNumItemPerUse commented out)
func getItemFactor() -> int:
	return 1


func setIsAutoUse(v: bool) -> void:
	FreemodeData.getInstance().setBuffAutoUseState(_itemId, v)
	_isAutoUse = v
	_layoutAutoUse.visible = v


func isAutoUse() -> bool:
	return _isAutoUse


## setItemEnabled: grey (128) when disabled; not while cooling down, nor touching the colour while in use
func setItemEnabled(enabled: bool) -> void:
	if isCooldown():
		return
	_itemEnabled = enabled
	if isUsing():
		return
	_imgItem.self_modulate = Color.WHITE if enabled else Color8(128, 128, 128)


func isItemEnabled() -> bool:
	return _itemEnabled


func canUse() -> bool:
	return _itemEnabled and enoughAmount()


func enoughAmount() -> bool:
	return _amount > 0 and _amount >= getItemFactor()


func isBuffGold() -> bool:
	return ItemConstants.isBuffGold(_itemId)


# ──────────────────────── Touch ────────────────────────

func _onRootInput(event: InputEvent) -> void:
	var pressed: bool
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pressed = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	else:
		return
	accept_event()
	if pressed:
		onTouchBegan()
	else:
		onTouchEnded()


func onTouchBegan() -> void:
	_root.scale = Vector2.ONE * 0.95
	_pressedWhileAuto = _isAutoUse  # the auto-use ring takes this touch (_onClickAutoUse)
	if _pressedWhileAuto:
		return
	var t := get_tree().create_timer(0.5)
	_holdTimer = t
	t.timeout.connect(func():
		if _holdTimer == t:
			_holdTimer = null
			enableAutoUse())


func onTouchEnded() -> void:
	_root.scale = Vector2.ONE
	if _pressedWhileAuto:
		_pressedWhileAuto = false
		setIsAutoUse(false)
		return
	_holdTimer = null
	if not _isAutoUse and canUse():
		useItem()


func enableAutoUse() -> void:
	if not canEnableAutoUse():
		return
	setIsAutoUse(true)
	if canUse():
		useItem()


func canEnableAutoUse() -> bool:
	return not FreemodeData.getInstance().hasConflictBuffsAutoUse(_itemId)


func checkAutoUse() -> void:
	if not _isAutoUse or isUsing():
		return
	if canUse():
		useItem(true)


func useItemFail() -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var str_ := Localization.text("txt_item_buff_pegasus_fail" if _itemId == ItemConstants.ITEM_ID.BUFF_PEGASUS else "txt_not_use_item_ingame")
	var p := room.get_global_transform_with_canvas().affine_inverse() * get_global_transform_with_canvas().origin
	room.toastNotifyMess(str_, Vector2(room.size.x * 0.5, room.size.y - p.y), 1.0)  # toastNotifyMess takes y up


## useItem(isAutoUse): PROPHECY_USE_BUFF (not enough -> notice and no more auto use); a buff that needs a guild while I
## have none asks to quick join first (the buff is used when the join answers within 3 s)
func useItem(isAuto: bool = false) -> void:
	if isUsing():
		return
	var room := RoomScene.instance
	if not enoughAmount():
		if room:
			room.toastNotifyMess(Localization.text("TXT_MESS_NOT_ENOUGHT_ITEM"), Vector2(room.size.x * 0.5, room.size.y * 0.87), 1.0)  # y up
		setIsAutoUse(false)
		return
	if not canUse():
		return
	var guildManager := GuildManager.getInstance()
	if ItemConstants.isGuildRequired(_itemId) and guildManager.isAvailable() and not guildManager.hasGuild():
		var itemId := _itemId
		var onConfirm := func():
			var callbackData := GuildData.CallbackObj.new().setCallback(func():
				RoomModule.getInstance().sendUseBuffRequest(itemId, isAuto)).setTimeout(3)
			guildManager.requestQuickJoin(callbackData)
		var popup := PopupManager.showPopupInform("txt_guild_quick_join_to_use_buff", "emo_13.png", true, "", onConfirm)
		if popup:
			popup.setButtonText(Localization.text("txt_guild_quick_join"))
			popup.setBtnCloseVisible(true)
		return
	RoomModule.getInstance().sendUseBuffRequest(_itemId, isAuto)


# ──────────────────────── Countdown (ck.CountdownTimer) ────────────────────────

func isCooldown() -> bool:
	return _countdownType == CountdownType.COOLDOWN and not isExpired()


func isUsing() -> bool:
	return _countdownType == CountdownType.USING and not isExpired()


func isExpired() -> bool:
	return _expireTime <= Time.get_unix_time_from_system()


func getRemainTime() -> float:
	return maxf(0, _expireTime - Time.get_unix_time_from_system())


## startCountdown(type, expiredTime unix s, totalTime s)
func startCountdown(type: int, expiredTime: float, totalTime: float) -> void:
	if _countdownType == type:
		return
	if type == CountdownType.USING:
		_activeProgress = _progressUsing
		_applyState("StateUsing")
	else:
		_activeProgress = _progressCooldown
		_applyState("StateCooldown")
	_countdownType = type
	_totalTime = totalTime
	_expireTime = expiredTime
	if _activeProgress:
		_activeProgress.visible = true
	_updateTime()
	set_process(true)


func _process(_dt: float) -> void:
	_updateTime()


func _updateTime() -> void:
	var left := getRemainTime()
	if _activeProgress:
		_activeProgress.value = left / _totalTime * 100 if _totalTime > 0 else 0
	if left <= 0:
		onTimeExpired()


func onTimeExpired() -> void:
	set_process(false)
	_applyState("StateNormal")
	if _activeProgress:
		_activeProgress.visible = false
	var wasUsing := _countdownType == CountdownType.USING
	_countdownType = CountdownType.NONE
	RoomModule.getInstance().onBuffTimeExpired(_itemId)
	if not is_instance_valid(self) or not enoughAmount():
		return
	if wasUsing:
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(self):
				checkAutoUse())


func setOutOfItemCallback(cb: Callable) -> void:
	_onOutOfItemCallback = cb



## the ccs states are 0-length timelines: set each track's key directly (playing a 0-length continuous track in
## Godot leaves modulate at 0)
func _applyState(anim: String) -> void:
	var ap := getRootNode().get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap == null or not ap.has_animation(anim):
		return
	var a := ap.get_animation(anim)
	var root := ap.get_node(ap.root_node)
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_VALUE or a.track_get_key_count(i) == 0:
			continue
		var path := a.track_get_path(i)
		var node := root.get_node_or_null(NodePath(path.get_concatenated_names()))
		if node:
			node.set_indexed(NodePath(path.get_concatenated_subnames()), a.track_get_key_value(i, 0))
