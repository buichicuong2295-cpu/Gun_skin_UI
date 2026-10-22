## BlindBoxOpenPopup — ported from src/game/blind-box/view/BlindBoxOpenPopup.js (layout Ccs.BlindBoxOpenPopup, nested
## BlindBoxOpenAnim + InventoryItemUI): the box opens (timeline "open"), then a gacha strip of the box's possible
## gifts (+ a fake secret skin) scrolls 7.5 s (ease out) and stops on the gift won (skip button); the gift shows as
## normal / eternal (ribbon, name, particles, IdleEternal) / secret (card, gun skin preview, IdleSecret); next gift,
## or claim: the gifts fly to the inventory button. On close the opening flow ends (the queue's done).
class_name BlindBoxOpenPopup
extends PopupBehavior

const CYCLE_TIME := 7.5

var _boxId := 0
var _rewards: Array = []  # ItemGiftData still to show
var _gifts: Array = []  # RewardItemData won
var _items: Array = []  # InventoryItemUI on the strip
var _itemWidth := 0.0
var _accumX := 0.0
var _elapsedTime := 0.0
var _totalDistance := 0.0
var _startX := 0.0
var _isGachaRolling := false
var _isSkipLocked := false
var _showResultInstant := false
var _currentReward: ItemGiftData = null
var _particleNodes: Array = []
var _onCloseDoneCallback := Callable()
var _flowFinished := false
var _itemNormal: InventoryItemUI = null
var _itemEternal: InventoryItemUI = null
var _boxOpenAnimBehavior: BlindBoxOpenAnimBehavior = null


func _init() -> void:
	super()
	syncAllChild(Ccs.BlindBoxOpenPopup)
	_initPopup(220)
	_itemNormal = InventoryItemUI.new()
	EventUiUtils.adopt(_itemNormal, ui("_itemNormal"))
	_itemEternal = InventoryItemUI.new()
	EventUiUtils.adopt(_itemEternal, ui("_itemEternal"))
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnClaim") as BaseButton).pressed.connect(collectItems)
	GameUtils.initPressableWidget(ui("_layoutSkip"), _onSkipGachaPressed)
	for n in ["_nodeSecret", "_nodeNormal", "_nodeEternal", "_btnClaim", "_btnInventory", "_blackLayer"]:
		ui(n).visible = false
	(ui("_pnlContainer") as Control).clip_contents = false
	_boxOpenAnimBehavior = BlindBoxOpenAnimBehavior.new(ui("_boxOpenAnim"))
	_setSkipVisible(false)
	set_process(false)


## no outside / back close
func _onBtnCloseClicked() -> void:
	pass


func setOnCloseDoneCallback(cb: Callable) -> void:
	_onCloseDoneCallback = cb


func setInfo(boxId: int, rewards: Array) -> void:
	_boxId = boxId
	_rewards = rewards.duplicate()
	_applyBoxOpenAnimTextures()
	syncRewards()


func _applyBoxOpenAnimTextures() -> void:
	if _boxOpenAnimBehavior == null:
		return
	_boxOpenAnimBehavior.applyBoxId(_boxId)


func _boxRewards() -> Array:
	var box := BlindBoxManager.getInstance().getBlindBoxData().getBoxInfo(_boxId)
	return box.getRewards().duplicate() if box else []


## the strip: the box's gifts + the won ones, shuffled, a fake secret skin when none is secret
func syncRewards() -> void:
	var pnl: Control = ui("_pnlContainer")
	for c in pnl.get_children():
		c.queue_free()
	_items = []
	var boxRewards := _boxRewards()
	for r in _rewards:
		if not boxRewards.any(func(b): return b.getID() == r.getID()):
			boxRewards.append(ItemGiftData.create(r.getID(), r.getAmount()))
	boxRewards.shuffle()
	var hasSecret := false
	for r in boxRewards:
		var config := ItemsManager.getInstance().getItemConfig(r.getID())
		var isSecret := BlindBoxManager.hasAttribute(config, ItemConstants.ATTRIBUTE_TYPE.SECRET_SKIN)
		var item := InventoryItemUI.new()
		pnl.add_child(item)
		item.setInfo(ItemData.create(r.getID(), r.getAmount(), r.getAmount() * 0.5 * 86400))
		if isSecret:
			hasSecret = true
			item.fakeSecret()
		_items.append(item)
	if not hasSecret:
		var fake := InventoryItemUI.new()
		pnl.add_child(fake)
		fake.setInfo(ItemData.create(ItemConstants.ITEM_ID.TANJIRO_SECRET_GUN, 60, 60))
		fake.fakeSecret()
		_items.append(fake)
	layoutRewards()


func layoutRewards() -> void:
	var pnl: Control = ui("_pnlContainer")
	_itemWidth = GameUtils.getWinSize(self).x / 3.0
	var x := _itemWidth * 0.5
	var y := pnl.size.y * 0.5 if pnl.size.y > 0 else 176.4
	for it in _items:
		it.scale = Vector2.ONE * 1.35
		it.position = Vector2(x, y)
		x += _itemWidth
	pnl.position.x = _startX


func findTargetItem(itemId: int) -> InventoryItemUI:
	for it in _items:
		if it.getId() == itemId:
			return it
	return null


func _setSkipVisible(v: bool) -> void:
	var s: Control = ui("_layoutSkip")
	s.visible = v
	s.mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE


func _onSkipGachaPressed() -> void:
	if _isSkipLocked or not _isGachaRolling or _rewards.is_empty():
		return
	_isSkipLocked = true
	_setSkipVisible(false)
	_showResultInstant = true
	_elapsedTime = CYCLE_TIME
	_process(0)


## the strip moves left with an ease-out (power 5); items leaving on the left go to the right end
func _process(dt: float) -> void:
	_elapsedTime += dt
	var t := minf(_elapsedTime / CYCLE_TIME, 1.0)
	var ease := 1.0 - pow(1.0 - t, 5)
	var pnl: Control = ui("_pnlContainer")
	var newX := _startX - _totalDistance * ease
	_accumX += absf(newX - pnl.position.x)
	pnl.position.x = newX
	while _accumX >= _itemWidth and _items.size() > 0:
		_accumX -= _itemWidth
		var first: Control = _items[0]
		first.position.x = _items[-1].position.x + _itemWidth
		_items.append(_items.pop_front())
	if _elapsedTime >= CYCLE_TIME:
		_finishGachaRoll(_showResultInstant)


func _finishGachaRoll(isInstant: bool) -> void:
	if not _isGachaRolling and not isInstant:
		return
	_isGachaRolling = false
	_isSkipLocked = true
	_setSkipVisible(false)
	_showResultInstant = false
	_accumX = 0
	_elapsedTime = 0
	set_process(false)
	showResult(isInstant)


func startGacha() -> void:
	if _rewards.is_empty():
		_setSkipVisible(false)
		return
	var reward := findTargetItem(_rewards[0].getID())
	var nodeStart: Control = _items[1] if _items.size() > 1 else null
	if reward == null or nodeStart == null:
		showResult(true)
		return
	Sound.playSoundEffect(SoundEffects.blindbox_gacha)
	var cycleWidth := _itemWidth * _items.size()
	_totalDistance = cycleWidth
	if reward.position.x < nodeStart.position.x:
		_totalDistance += cycleWidth + reward.position.x - nodeStart.position.x
	elif reward.position.x > nodeStart.position.x:
		_totalDistance += reward.position.x - nodeStart.position.x
	_accumX = 0
	_elapsedTime = 0
	_startX = (ui("_pnlContainer") as Control).position.x
	_showResultInstant = false
	_isSkipLocked = false
	_isGachaRolling = true
	_setSkipVisible(true)
	set_process(true)


func showResult(isInstant: bool) -> void:
	if _rewards.is_empty():
		return
	_isGachaRolling = false
	_isSkipLocked = true
	_setSkipVisible(false)
	_currentReward = _rewards.pop_front()
	_gifts.append(RewardItemData.createWithData(_currentReward.getID(), _currentReward.getAmount()))
	var itemId := _currentReward.getID()
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	var item := findTargetItem(itemId)
	var show := func():
		var popup: Control = ui("_imgPopup")
		popup.create_tween().tween_property(popup, "modulate:a", 0.0, 0.2)
		if config:
			if BlindBoxManager.hasAttribute(config, ItemConstants.ATTRIBUTE_TYPE.SECRET_SKIN):
				showSecretSkin(itemId)
			elif BlindBoxManager.hasAttribute(config, ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM):
				showEternalSkin(itemId)
			else:
				showNormalSkin(itemId)
		else:
			showNormalSkin(itemId)
	if item:
		item.pivot_offset = Vector2.ZERO
		var t := item.create_tween()
		t.tween_property(item, "scale", Vector2.ONE * 1.5 * 1.35, 0.25)
		t.tween_property(item, "scale", Vector2.ONE * 1.35, 0.25)
	if isInstant:
		show.call()
	else:
		get_tree().create_timer(0.7).timeout.connect(func():
			if is_instance_valid(self):
				show.call())


func _rewardAmount(itemId: int) -> float:
	for r in _boxRewards():
		if r.getID() == itemId:
			return r.getAmount()
	return 60


static func _popIn(n: CanvasItem, dur: float = 0.3, delay: float = 0.0) -> void:
	n.modulate.a = 0.0
	n.scale = Vector2.ONE * 0.5
	var t := n.create_tween()
	t.tween_interval(delay)
	t.tween_property(n, "modulate:a", 1.0, dur * 0.5)
	t.parallel().tween_property(n, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func showNormalSkin(itemId: int) -> void:
	var amount := _rewardAmount(itemId)
	_itemNormal.setInfo(ItemData.create(itemId, amount, amount * 0.5 * 86400))
	ui("_blackLayer").visible = true
	var node: Control = ui("_nodeNormal")
	node.visible = true
	_popIn(node)
	endShowRewardAndGacha(node)


func _setName(n: String, s: String) -> void:
	var t = ui(n)
	if t is Label:
		Utility._settings(t).font_size = 45
		t.text = s


func _addParticle(holder: Control, file: String, scale_: float = 1.0) -> void:
	var p := CCParticleSystem.create(file)
	if p == null:
		return
	p.scale = Vector2.ONE * scale_
	holder.add_child(p)
	_particleNodes.append(p)


func _slideName(frame: Control, toX: float) -> void:
	var x0 := frame.position.x
	frame.position.x = -frame.size.x - 200
	frame.create_tween().tween_property(frame, "position:x", x0 if toX == INF else toX, 0.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func showEternalSkin(itemId: int) -> void:
	Sound.playSoundEffect(SoundEffects.blindbox_reward)
	var amount := _rewardAmount(itemId)
	_itemEternal.setInfo(ItemData.create(itemId, amount, amount * 0.5 * 86400))
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	_setName("_txtEternalName", config.getName() if config else "")
	ui("_blackLayer").visible = true
	var node: Control = ui("_nodeEternal")
	node.visible = true
	for n in ["_glowEternal", "_txtEternalNote1"]:
		var c: Control = ui(n)
		c.modulate.a = 0
		c.create_tween().tween_property(c, "modulate:a", 1.0, 0.3)
	_popIn(ui("_imgRibbonEternal"), 0.3, 0.15)
	_slideName(ui("_frameEternalName"), INF)
	endShowRewardAndGacha(node)
	_addParticle(ui("_particleCardEternal"), Res.particle_star)
	_addParticle(ui("_particleNameEternal"), Res.particle_btn, 0.7)
	playAction("IdleEternal", true)


func showSecretSkin(itemId: int) -> void:
	Sound.playSoundEffect(SoundEffects.blindbox_reward)
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	_setName("_txtSecretName", config.getName() if config else "")
	var icon: Control = ui("_imgSecretIcon")
	if config:
		Utility.reloadImageTexture(icon, config.getIcon())
	icon.visible = true
	if config and config.getCategory() == ItemConstants.CATEGORY.GUN_SKIN and GunSkin.has(itemId):
		var skin := GunSkin.create(itemId, 0, 2)
		if skin:
			skin.name = "BlindBoxGunSkin"
			var card: Control = ui("_imgCardSecret")
			card.add_child(skin)
			icon.visible = false
			skin.rotation_degrees = 90
			skin.position = Vector2(card.size.x * 0.5, card.size.y - 300)
			skin.playAnimIdle()
	ui("_blackLayer").visible = true
	ui("_nodeSecret").visible = true
	for n in ["_imgGlow1", "_txtSecretNote1", "_txtSecretNote2"]:
		var c: Control = ui(n)
		c.modulate.a = 0
		c.create_tween().tween_property(c, "modulate:a", 1.0, 0.3)
	_popIn(ui("_imgRibbonSecret"), 0.3, 0.15)
	_slideName(ui("_frameSecretName"), INF)
	endShowRewardAndGacha(ui("_nodeSecret"), 2)
	_addParticle(ui("_particleCardSecret"), Res.particle_star)
	_addParticle(ui("_particleNameSecret"), Res.particle_btn, 0.7)
	playAction("IdleSecret", true)


## more gifts: next roll after delay; else the claim button
func endShowRewardAndGacha(node: Control, delayTime: float = 2) -> void:
	if _rewards.size() > 0:
		var t := node.create_tween()
		t.tween_interval(delayTime)
		t.tween_property(node, "modulate:a", 0.0, 0.2)
		t.tween_callback(func():
			node.visible = false
			node.modulate.a = 1
			ui("_blackLayer").visible = false
			layoutRewards()
			var popup: Control = ui("_imgPopup")
			popup.create_tween().tween_property(popup, "modulate:a", 1.0, 0.1)
			startGacha())
	else:
		get_tree().create_timer(1.0).timeout.connect(func():
			if is_instance_valid(self):
				showBtnClaim())


func showBtnClaim() -> void:
	_setSkipVisible(false)
	var b: Control = ui("_btnClaim")
	b.visible = true
	_popIn(b)


## the gifts fly to the inventory button (the lobby one when in the lobby)
func collectItems() -> void:
	_setSkipVisible(false)
	var desNode: CanvasItem = ui("_btnInventory")
	var lobby := StreakRewardPopup._lobbyLayer()
	if lobby and lobby.hasUi("_btnInventory"):
		desNode = lobby.ui("_btnInventory")
	else:
		ui("_btnInventory").visible = true
	var from := GameUtils.getWorldPosition(ui("_nodeSecret"))
	var delay := 0.0
	for i in _gifts.size():
		delay = i * 0.2
		GameUtils.collectItem(_gifts[i].getID(), _gifts[i].getAmount(), from, desNode, self, delay)
	(ui("_btnClaim") as BaseButton).disabled = true
	for n in ["_nodeNormal", "_nodeSecret", "_nodeEternal", "_btnClaim"]:
		var c: Control = ui(n)
		c.create_tween().tween_property(c, "modulate:a", 0.0, 0.2)
	for p in _particleNodes:
		if is_instance_valid(p):
			p.visible = false
	get_tree().create_timer(delay + 1.5).timeout.connect(func():
		if is_instance_valid(self):
			hide_popup())


func _finishOpeningFlow() -> void:
	if _flowFinished:
		return
	_flowFinished = true
	BlindBoxManager.getInstance().cleanupBlindBoxOpeningFlow()
	EventBus.dispatchCustomEvent(CustomEvent.BLIND_BOX_OPENED, {"boxId": _boxId})
	var cb := _onCloseDoneCallback
	_onCloseDoneCallback = Callable()
	if cb.is_valid():
		cb.call()


func _onHideDone() -> void:
	super()
	_finishOpeningFlow()


func _exit_tree() -> void:
	_finishOpeningFlow()


## the box opens (BlindBoxOpenAnim "open"), then the gacha
func play() -> void:
	_applyBoxOpenAnimTextures()
	ui("_imgPopup").visible = false
	var anim: Control = ui("_boxOpenAnim")
	anim.visible = true
	var amount := anim.find_child("_txtAmount", true, false)
	if amount:
		amount.visible = false
	var ap := anim.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var after := func():
		if not is_instance_valid(self):
			return
		ui("_imgPopup").visible = true
		anim.visible = false
		startGacha()
	if ap and ap.has_animation("open"):
		get_tree().create_timer(0.1).timeout.connect(func():
			ap.play("open")
			ap.animation_finished.connect(func(_a): after.call(), CONNECT_ONE_SHOT))
	else:
		after.call()
	get_tree().create_timer(0.8).timeout.connect(func(): Sound.playSoundEffect(SoundEffects.blindbox_open))


func getGifts() -> Array:
	return _gifts


func isGachaRolling() -> bool:
	return _isGachaRolling
