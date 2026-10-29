## ItemSkill — src/game/room/ui/item/ItemSkill.js (layout Res.ItmSkill): quantity badge, "using" / cooldown radial
## countdown and the activating circle of one item button in the room.
class_name ItemSkill
extends BaseNode

const TypeCountDown := {"Using": 1, "Cooldown": 2}

var imageBg: Control
var imageBgItem: Control
var imageCountdownBg: Control
var imageCountdown: TextureProgressBar = null
var labelQuantity: Label
var imageQuantity: Control

var quantity := 0.0
var itemId := 0
var typeCountDown := 0
var remainTime := 0.0
var totalTime := 0.0
var blockTime := 0.0
var coolDownTime := 0.0
var _counting := false
var _imgActivatingCircle: TextureRect
var _imgHighLight: TextureRect
var _spin: Tween = null
var _delegate = null  # ButtonItemSkill
var _labelQuantityX := 0.0  # labelQuantity's layout x (anchor 0.5): the text is centred there


func _init(p_itemId: int = 0, p_quantity: float = 0) -> void:
	super()
	name = "item"
	syncAllChild(Res.ItmSkill)
	imageBg = ui("imageBg")
	imageBgItem = ui("imageBgItem")
	imageCountdownBg = ui("imageCountdownBg")
	labelQuantity = ui("labelQuantity")
	labelQuantity.clip_text = false  # ignoreContentAdaptWithSize(true): the label is as wide as its text
	_labelQuantityX = UIUtils.getCocosX(labelQuantity)
	imageQuantity = ui("imageQuantity")
	if imageCountdownBg:
		imageCountdownBg.visible = false
	initItem(p_itemId, p_quantity)
	var item := LobbyModule.getInstance().getInventoryItem(itemId)
	blockTime = item.get("time", 0)
	coolDownTime = item.get("cooldown", 0)
	typeCountDown = 0
	var font := Utility.getNumberFont()
	if font:
		Utility._settings(labelQuantity).font = font
	initActivatingCircle()


func setDelegate(d) -> void: _delegate = d
func getDelegate(): return _delegate


func initItem(p_itemId: int, p_quantity: float) -> void:
	itemId = p_itemId
	imageBgItem.visible = false
	quantity = p_quantity
	if quantity <= 0:
		quantity = 0
		imageQuantity.visible = false
		labelQuantity.visible = false
		return
	Utility.reloadImageTexture(imageQuantity, "room_button_buff_1_number.png")
	updateQuantity()
	if itemId == ItemConstants.ITEM_ID.AUTO_SHOOT:
		imageQuantity.visible = false
		labelQuantity.visible = false


func setQuantity(q: float) -> void:
	var wasEmpty := quantity <= 0
	quantity = q
	if quantity <= 0:
		quantity = 0
		imageQuantity.visible = false
		labelQuantity.visible = false
		return
	if wasEmpty:
		Utility.reloadImageTexture(imageQuantity, "room_button_buff_1_number.png")
	var show := itemId != ItemConstants.ITEM_ID.AUTO_SHOOT
	imageQuantity.visible = show
	labelQuantity.visible = show
	updateQuantity()


## "amount" or "amount/per" (super mode); animFactor: per counts from the old factor to the new one in 0.3 s
## (AnimationUtils.updateValue)
var _per := 1
var _perTween: Tween = null


func updateQuantity(animFactor: bool = false) -> void:
	Utility._settings(labelQuantity).font_size = 20
	var per := RoomModule.getInstance().getMyNumItemPerUse(itemId)
	var amountStr := MeowUtils.formatNumber(quantity, 4, true)
	if _perTween and _perTween.is_valid():
		_perTween.kill()
	if not animFactor or per <= 1:
		_per = per
		_setTextQuantity(amountStr + ("/" + str(per) if per > 1 else ""))
		return
	_perTween = create_tween()
	_perTween.tween_method(func(v: float):
		_per = floori(v)
		_setTextQuantity(amountStr + "/" + str(_per)), float(_per), float(per), 0.3)


## the badge grows with the text (33..64 px), the font shrinks past 64.
## Measured at 20 every time: the JS measures at the font left by the previous call, so the factor tween run again
## after an amount change (an item bought in the quick shop: onQuickBuyItemArrived -> mySuperModeChange) grew the font
## back over the 64 px badge ("5.4K/740" at 19 spilled out of it). Godot sizes are whole: the font goes down until
## the text fits. The label is centred on its layout x (setCocosWidth keeps the pivot ratio, which a Label growing
## on its own between two calls breaks).
func _setTextQuantity(s: String) -> void:
	var ls := Utility._settings(labelQuantity)
	ls.font_size = 20
	labelQuantity.text = s
	var w := labelQuantity.get_minimum_size().x + 5
	if w < 33:
		w = 33
	elif w > 64:
		ls.font_size = int(20 * (64 / w))
		while ls.font_size > 8 and labelQuantity.get_minimum_size().x + 5 > 64:
			ls.font_size -= 1
		w = 64
	var tw := labelQuantity.get_minimum_size().x
	labelQuantity.size.x = tw
	labelQuantity.pivot_offset.x = tw * 0.5
	labelQuantity.position.x = _labelQuantityX - tw * 0.5
	UIUtils.setCocosWidth(imageQuantity, w)


## use(): takes the per-use amount, "-n" floats down from the badge
func use() -> void:
	var per := RoomModule.getInstance().getMyNumItemPerUse(itemId)
	quantity -= per
	updateQuantity()
	createLabelUse(per)


func createLabelUse(amount: int) -> void:
	var l := Label.new()
	l.name = "label"
	l.text = "-" + str(amount)
	var ls := LabelSettings.new()
	var font := Utility.getNumberFont()
	if font:
		ls.font = font
	ls.font_size = 30
	ls.font_color = Color.WHITE
	ls.outline_color = Color8(67, 15, 15)
	ls.outline_size = 4
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imageBg.add_child(l)
	l.size = l.get_minimum_size()
	l.position = labelQuantity.position + labelQuantity.size * 0.5 - l.size * 0.5
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "position:y", l.position.y + 20, 0.65)  # moveBy(0, -20), y up
	t.tween_property(l, "modulate:a", 0.0, 0.65)
	t.chain().tween_callback(l.queue_free)


func enoughAmount() -> bool:
	var per := RoomModule.getInstance().getMyNumItemPerUse(itemId)
	return quantity > 0 and quantity >= per


func updateItemFactor() -> void:
	updateQuantity(true)


func isCooldown() -> bool:
	return typeCountDown == TypeCountDown.Cooldown and remainTime > 0


func isUsing() -> bool:
	return typeCountDown == TypeCountDown.Using and remainTime > 0


## an item the super mode config counts (hasSuperModeConfig) blocks the mode change while it is in use
func canChangSuperMode() -> bool:
	if not RoomModule.getInstance().hasSuperModeConfig(itemId):
		return true
	return not isUsing()


## createCountdownProgressTimer: green / yellow ring while using, the grey item picture while cooling down
func createCountdownProgressTimer(hasBuffTime: bool) -> void:
	if imageCountdown:
		imageCountdown.queue_free()
	imageCountdown = TextureProgressBar.new()
	imageCountdown.name = "imageCountdown"
	if typeCountDown == TypeCountDown.Using:
		imageCountdown.texture_progress = ResMgr.getFrame("room_button_skill_countdown_green.png" if hasBuffTime else "room_button_skill_countdown_yellow.png")
	else:
		imageCountdown.texture_progress = ResMgr.getFrame(RoomUtil.ITEM_SKILL_NAME + str(itemId) + ".png")
		imageCountdown.tint_progress = Color8(128, 128, 128)
	imageCountdown.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	imageCountdown.max_value = 100
	imageCountdown.value = 100
	imageCountdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if imageCountdown.texture_progress:
		imageCountdown.size = imageCountdown.texture_progress.get_size()
	imageCountdown.position = imageCountdownBg.size * 0.5 - imageCountdown.size * 0.5
	CCZOrder.addChild(imageCountdownBg, imageCountdown, 10)  # imageCountdownBg.addChild(imageCountdown, 10)
	imageCountdownBg.visible = true


## a BUFF_TIME_ACTIVE buff in use lengthens the time by its effect1 % (green ring instead of yellow)
func startCountdown(type: int, p_remainTime: float = -1) -> void:
	if typeCountDown == type:
		return
	typeCountDown = type
	if type == TypeCountDown.Using:
		totalTime = blockTime
	elif type == TypeCountDown.Cooldown:
		totalTime = coolDownTime
	var itemBuff := FreemodeData.getInstance().getBuffInfo(ItemConstants.ITEM_ID.BUFF_TIME_ACTIVE)
	var hasBuffTime := itemBuff != null
	if itemBuff:
		totalTime *= 1 + itemBuff.getEffect1() / 100.0
	remainTime = totalTime if p_remainTime < 0 else p_remainTime
	createCountdownProgressTimer(hasBuffTime)
	_counting = true


func _process(dt: float) -> void:
	if not _counting:
		return
	remainTime -= dt
	var percent := 0.0
	if totalTime > 0:
		percent = maxf(remainTime * 100 / totalTime, 0)
	if imageCountdown:
		imageCountdown.value = percent
	if remainTime <= 0:
		stopCountdown()


func stopCountdown() -> void:
	_counting = false
	remainTime = 0
	if imageCountdownBg:
		imageCountdownBg.visible = false
	var room := RoomScene.instance
	if typeCountDown == TypeCountDown.Using:
		RoomModule.getInstance().updateBuffItemAfterUsed(itemId)
		var haveAnyBuff := false
		var isSummonBoss := itemId == ItemConstants.ITEM_ID.SUMMON_BOSS
		var im := ItemsManager.getInstance()
		if room and room.myGun:
			var g := room.myGun
			var B := RoomConstants.BuffId
			haveAnyBuff = g.havePhoenixBuff() or g.haveFoxBuff() or g.hasSkill(B.PIRANHA) or g.hasSkill(B.ELECTRIC_EEL) \
				or ((not im.checkFreemodeBuffGoldItem(itemId)) and g.haveBuffGold) \
				or (itemId != ItemConstants.ITEM_ID.SPEED_UP and g.isUsingItem(ItemConstants.ITEM_ID.SPEED_UP))
		if is_instance_valid(_delegate):
			if not (im.checkFreemodeBuffItem(itemId) and haveAnyBuff) and not isSummonBoss:
				_delegate.setEnableItem(true)
	elif coolDownTime > 0:
		ItemFreemode.whenFinishCountdown(itemId)
	typeCountDown = 0


func initActivatingCircle() -> void:
	_imgActivatingCircle = _centeredImage("room_button_skill_countdown_yellow.png", "_imgActivatingCircle")
	CCZOrder.addChild(imageBg, _imgActivatingCircle, 1)
	_imgHighLight = _centeredImage("glow_highlight.png", "_imgHighLight")
	CCZOrder.addChild(imageBg, _imgHighLight, -10)
	_imgHighLight.show_behind_parent = true  # z -10


func _centeredImage(frame: String, n: String) -> TextureRect:
	var r := TextureRect.new()
	r.name = n
	r.texture = ResMgr.getFrame(frame)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if r.texture:
		r.size = r.texture.get_size()
	r.pivot_offset = r.size * 0.5
	r.position = imageBg.size * 0.5 - r.size * 0.5
	r.visible = false
	return r


func active() -> void:
	_imgHighLight.visible = true
	_imgActivatingCircle.visible = true
	if _spin and _spin.is_valid():
		_spin.kill()
	_spin = _imgActivatingCircle.create_tween().set_loops()
	_spin.tween_property(_imgActivatingCircle, "rotation_degrees", 360.0, 3).as_relative()


func deactive() -> void:
	_imgHighLight.visible = false
	_imgActivatingCircle.visible = false
	if _spin and _spin.is_valid():
		_spin.kill()
