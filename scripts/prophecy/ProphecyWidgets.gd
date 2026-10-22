## ProphecyWidgets — the widgets of src/game/prophecy/view/ (the theme behaviours of view/aladdin and
## view/fortune-cookies are the `match` branches):
## - StickBox: ProphecyStickBoxWidget.js (the stick box shaking, the result stick; the lamp / the cookie jar)
## - MilestoneWidget: ProphecyMilestoneWidget.js + ProphecyMilestoneWidgetBehavior.js (the next 3 milestones)
## - MilestoneRewardWidget, RewardWidget, RewardGlow: ProphecyRewardWidget.js
## - BuffItemWidget: ProphecyBuffItemWidget.js; ItemTipsWidget: ProphecyItemTipsWidget.js
## - GachaHintWidget: ProphecyGachaHintWidget.js (the buffs a roll may give / the point name)
## - NodePay, ButtonPay: ProphecyNodePay.js (the roll packs; real money packs wait for the shop: GĐ3)
## - Icon: ProphecyIcon.js (the lobby feature icon)
class_name ProphecyWidgets
extends RefCounted

const THEME := ProtoEnum.prophecy.Theme_


## a converted layout as a zero-size widget
static func _build(node: BaseNode, layout: String) -> void:
	node.syncAllChild(layout)
	node.size = Vector2.ZERO
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	LayoutUtils.freezeAnchors(node._rootNode)


## the named node of `root`'s own layout: the nested layouts (instanced scenes) are not searched
static func findOwn(root: Node, nodeName: String) -> Node:
	for c in root.get_children():
		if String(c.name) == nodeName:
			return c
		if c.scene_file_path == "":
			var f := findOwn(c, nodeName)
			if f:
				return f
	return null


static func fadeIn(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable(), delay: float = 0.0) -> void:
	if not is_instance_valid(node):
		if callback.is_valid():
			callback.call()
		return
	var t := node.create_tween()
	if delay > 0:
		t.tween_interval(delay)
	t.tween_property(node, "modulate:a", 1.0, duration)
	if callback.is_valid():
		t.tween_callback(callback)


static func fadeOut(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable(), delay: float = 0.0) -> void:
	if not is_instance_valid(node):
		if callback.is_valid():
			callback.call()
		return
	var t := node.create_tween()
	if delay > 0:
		t.tween_interval(delay)
	t.tween_property(node, "modulate:a", 0.0, duration)
	if callback.is_valid():
		t.tween_callback(callback)


static func visibleThenFadeIn(node: CanvasItem, duration: float = 0.25) -> void:
	if is_instance_valid(node):
		node.visible = true
	fadeIn(node, duration)


static func fadeOutThenHide(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable()) -> void:
	fadeOut(node, duration, func():
		if is_instance_valid(node):
			node.visible = false
		if callback.is_valid():
			callback.call())


## AnimationUtils.rotateForever (5 s a turn) / meow.action.rotateForever (12 s)
static func rotateForever(node: Control, duration: float) -> Tween:
	if not is_instance_valid(node):
		return null
	node.pivot_offset = node.size * 0.5
	var t := node.create_tween().set_loops()
	t.tween_property(node, "rotation", TAU, duration).from(0.0)
	return t


## AnimationUtils.touchMe: a pulse every 1.6 s
static func touchMe(node: Control, s: float = 1.0) -> Tween:
	node.pivot_offset = node.size * 0.5
	var t := node.create_tween().set_loops()
	t.tween_property(node, "scale", Vector2.ONE * (s + 0.1), 0.1)
	t.tween_property(node, "scale", Vector2.ONE * (s + 0.05), 0.1)
	t.tween_property(node, "scale", Vector2.ONE * (s + 0.15), 0.1)
	t.tween_property(node, "scale", Vector2.ONE * s, 0.3)
	t.tween_interval(1)
	return t


## ActionUtils.zoomPopup(node, minScale, normalScale, delay, callback)
static func zoomPopup(node: Control, minScale: float, normalScale: float, delay: float, callback: Callable = Callable()) -> void:
	node.modulate.a = 0
	node.scale = Vector2.ONE * minScale
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, "modulate:a", 1.0, 0.25)
	t.parallel().tween_property(node, "scale", Vector2.ONE * (normalScale + 0.15), 0.25)
	t.tween_property(node, "scale", Vector2.ONE * (normalScale - 0.1), 0.15)
	t.tween_property(node, "scale", Vector2.ONE * normalScale, 0.1)
	if callback.is_valid():
		t.tween_callback(callback)


## ActionUtils.scalePopup(node, fromScale, normalScale, delay, callback)
static func scalePopup(node: Control, fromScale: float, normalScale: float, delay: float, callback: Callable = Callable()) -> void:
	node.scale = Vector2.ONE * fromScale
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_callback(func(): node.modulate.a = 1)
	t.tween_property(node, "scale", Vector2.ONE * (normalScale - 0.3), 0.25)
	t.tween_property(node, "scale", Vector2.ONE * (normalScale + 0.1), 0.2)
	t.tween_property(node, "scale", Vector2.ONE * normalScale, 0.15)
	if callback.is_valid():
		t.tween_callback(callback)


## UIUtils.alignCenterNodes(nodes, space): side by side, centred on the parent's centre
static func alignCenterNodes(nodes: Array, space: float) -> void:
	var visibles := nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	if visibles.is_empty():
		return
	var widths := visibles.map(func(n): return (n as Control).size.x * (n as Control).scale.x)
	var total: float = widths.reduce(func(a, b): return a + b, 0.0) + space * (visibles.size() - 1)
	var parent := (visibles[0] as Control).get_parent() as Control
	var x := parent.size.x * 0.5 - total * 0.5
	for i in visibles.size():
		var n: Control = visibles[i]
		EventUiUtils.setX(n, x + widths[i] * (n.pivot_offset.x / n.size.x if n.size.x else 0.5))
		x += widths[i] + space


## EventSpine.attach + the "screen" slots (lights) drawn additive: spine-godot draws them as normal (black)
static func attachSpine(holder: Node, atlas: String, anim: String = "", loop: bool = true) -> EventSpine:
	var spine := EventSpine.attach(holder, atlas, anim, loop)
	if spine.getSprite():
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		spine.getSprite().screen_material = add
	return spine


## ck.Text "fitMultipleLine": the font shrinks until the wrapped lines fit the label's height
static func fitMultipleLine(label: Label) -> void:
	if not is_instance_valid(label) or label.size.y <= 0:
		return
	var ls := Utility._settings(label)
	if not label.has_meta(&"_fitFontSize"):
		label.set_meta(&"_fitFontSize", ls.font_size)
	ls.font_size = label.get_meta(&"_fitFontSize")
	while ls.font_size > 10 and label.get_line_count() * label.get_line_height() > label.size.y:
		ls.font_size -= 1


## node.width = w (the anchor point kept); a stretched node is pinned to its parent's top-left first
static func setWidth(node: Control, w: float) -> void:
	if node.anchor_left != node.anchor_right or node.anchor_top != node.anchor_bottom:
		var p := node.get_parent() as Control
		LayoutUtils._freeze(node, p.size if p else Vector2.ZERO)
	UIUtils.setCocosWidth(node, w)


## a black Panel of the stick box covering twice the screen, kept on its centre
static func _resizeAroundCentre(node: Control, s: Vector2) -> void:
	var c := node.position + node.pivot_offset
	node.size = s
	node.pivot_offset = s * 0.5
	node.position = c - node.pivot_offset


# ──────────────────────── ProphecyStickBoxWidget ────────────────────────

class StickBox extends BaseNode:
	var _resultSlots := ["number10", "number"]
	var _numberSlots: Array = []
	var _numberAttachments: Array = []
	var _shakeTime := 0
	var _scheduledCallback := false
	var _onShakeDone: Callable
	var _onRollDone: Callable
	var _targetNumber := 1
	var _priceId := -1
	var _theme := 0
	var _blackBackground: Control
	var _spineStickBox: EventSpine = null
	var _spineResult: EventSpine = null
	var _spineLamp: EventSpine = null
	var _spineResultHolder: Control
	var _jar: Control

	## the instanced layout of the layer becomes the widget
	func bindLayout() -> void:
		_theme = ProphecyThemeUtils.getTheme()
		_blackBackground = ui("_blackBackground")
		_spineResultHolder = ui("_spineResult")
		match _theme:
			THEME.Aladdin:
				_spineLamp = ProphecyWidgets.attachSpine(ui("_spineLamp"), Res.spine_prophecy_lamp, "idle", true)
				_spineResult = ProphecyWidgets.attachSpine(_spineResultHolder, Res.spine_prophecy_lamp, "idle", true)
			THEME.FortuneCookies:
				_jar = ui("_jar")
				_spineResult = ProphecyWidgets.attachSpine(_spineResultHolder, Res.spine_prophecy_fortune_cookie, "idle", true)
			_:
				_spineStickBox = ProphecyWidgets.attachSpine(ui("_spineStickBox"), Res.spine_prophecy_stickBox, "idle", true)
				_spineResult = ProphecyWidgets.attachSpine(_spineResultHolder, Res.spine_prophecy_stickBox, "idle", true)
		initData()
		initSpines()

	func reset() -> void:
		pass

	func initData() -> void:
		match _theme:
			THEME.Aladdin:
				ProphecyWidgets._resizeAroundCentre(_blackBackground, GameUtils.getWinSize(self) * 2)
				_spineLamp.setAnimation(0, "idle", true)
				_spineLamp.setCompleteListener(func(animName: String):
					if animName == "" or animName == "gem":
						_spineLamp.setTimeScale(1)
						_spineLamp.setAnimation(0, "idle", true))
			THEME.FortuneCookies:
				EventUiUtils.playTimeline(self, "idle", 0)
				ProphecyWidgets._resizeAroundCentre(_blackBackground, GameUtils.getWinSize(self) * 2)
			_:
				_numberSlots = []
				for i in range(2, 10):
					_numberSlots.append("number" + str(i))
				_numberAttachments = []
				for i in range(1, 101):
					_numberAttachments.append("number" + str(i))

	func initSpines() -> void:
		if _theme == THEME.Basic or (_theme != THEME.Aladdin and _theme != THEME.FortuneCookies):
			for anim in ["finish", "finish_stick_only", "idle", "idle_result", "init", "reset", "shaking"]:
				_spineStickBox.setMix(anim, "finish_stick_only", 0.5)
			_spineStickBox.setCompleteListener(_onBoxAnimationCompleted)
			_spineResultHolder.visible = false
			_spineResult.setCompleteListener(_onStickAnimationCompleted)
			var pack = ProphecyManager.getInstance().getData().getRollPack(ProphecyManager.getInstance().getData().getDefaultPriceId())
			if pack:
				onSelectPack(pack)
		else:
			_spineResultHolder.visible = false
			_spineResult.setCompleteListener(_onStickAnimationCompleted)

	func playAnimRoll(targetNumber: int, onShakeDone: Callable, onRollDone: Callable) -> void:
		_scheduledCallback = false
		_onShakeDone = onShakeDone
		_onRollDone = onRollDone
		match _theme:
			THEME.Aladdin:
				_spineResultHolder.visible = true
				_spineResultHolder.modulate.a = 1
				_spineResult.setAnimation(0, "rub", false)
				Sound.playSoundEffect(SoundEffects.aladdin_scrub)
			THEME.FortuneCookies:
				_spineResultHolder.visible = true
				_spineResultHolder.modulate.a = 1
				_spineResult.setAnimation(0, "idle2", false)
				Sound.playSoundEffect(SoundEffects.fortune_cookie_reward)
			_:
				_shakeTime = 0
				_blackBackground.modulate.a = 0
				_spineResult.clearTracks()
				_spineResultHolder.visible = false
				_spineStickBox.setAnimation(0, "init", false)
				_targetNumber = targetNumber

	## the lamp / the cookie jar over the black background: a paid roll is waiting
	func playAnimCanRoll() -> void:
		if _theme == THEME.Aladdin:
			_spineLamp.get_parent().visible = false
		_blackBackground.visible = true
		ProphecyWidgets.fadeIn(_blackBackground)
		_spineResultHolder.visible = true
		_spineResultHolder.modulate.a = 1
		_spineResult.setAnimation(0, "idle", true)

	## the target number on the result slots, the other sticks shuffled
	func randomNumber(shouldSetTarget: bool = true) -> void:
		if _theme == THEME.Aladdin or _theme == THEME.FortuneCookies:
			return
		var shuffled: Array
		if shouldSetTarget:
			var resultAttachment: String = _numberAttachments[_targetNumber - 1]
			for slotName in _resultSlots:
				_spineStickBox.setAttachment(slotName, resultAttachment)
				_spineResult.setAttachment(slotName, resultAttachment)
			shuffled = _numberAttachments.filter(func(a): return a != resultAttachment)
		else:
			shuffled = _numberAttachments.duplicate()
		shuffled.shuffle()
		for i in _numberSlots.size():
			_spineStickBox.setAttachment(_numberSlots[i], shuffled[i])

	func _onStickAnimationCompleted(animName: String) -> void:
		match _theme:
			THEME.Aladdin:
				if animName == "rub":
					scheduleCallback()
			THEME.FortuneCookies:
				match animName:
					"idle_open", "open":
						scheduleCallback()
					"idle2":
						_spineResult.setAnimation(0, "open", false)
			_:
				if animName == "finish_stick_only":
					_spineResultHolder.visible = true
					_spineResult.setAnimation(0, "idle_result", true)
				elif animName == "idle_result":
					scheduleCallback()

	func scheduleCallback() -> void:
		if _scheduledCallback:
			return
		_scheduledCallback = true
		onRollDone.call_deferred()

	func onRollDone() -> void:
		if _theme != THEME.Aladdin and _theme != THEME.FortuneCookies:
			_spineResult.clearTracks()
		ProphecyWidgets.fadeOutThenHide(_spineResultHolder)
		ProphecyWidgets.fadeOut(_blackBackground)
		if _onRollDone.is_valid():
			_onRollDone.call()
		if _theme == THEME.Aladdin:
			_spineLamp.get_parent().visible = true

	## init -> shaking x 2 -> finish (the result stick flies out) -> reset -> idle
	func _onBoxAnimationCompleted(animName: String) -> void:
		match animName:
			"init":
				shakeStickBox()
			"shaking":
				_shakeTime += 1
				if _shakeTime > 1:
					_shakeTime = 0
					ProphecyWidgets.fadeIn(_blackBackground, 0.25, Callable(), 1.9)
					get_tree().create_timer(7.0 / 30).timeout.connect(func(): randomNumber(true))
					_spineStickBox.setAnimation(0, "finish", false)
					_spineResultHolder.visible = true
					_spineResultHolder.modulate.a = 1
					_spineResult.setAnimation(0, "finish_stick_only", false)
					Sound.playSoundEffect(SoundEffects.prophecy_roll)
				else:
					shakeStickBox()
			"finish":
				if _onShakeDone.is_valid():
					_onShakeDone.call()
				_spineStickBox.setAnimation(0, "reset", false)
			"reset":
				_spineStickBox.setAnimation(0, "idle", false)

	func shakeStickBox() -> void:
		get_tree().create_timer(7.0 / 30).timeout.connect(func(): randomNumber(false))
		_spineStickBox.setAnimation(0, "shaking", false)
		Sound.playSoundEffect(SoundEffects.prophecy_shake)

	func skipAnim() -> void:
		if _theme == THEME.Aladdin or _theme == THEME.FortuneCookies:
			scheduleCallback()
			return
		randomNumber(true)
		_spineStickBox.setAnimation(0, "reset", false)
		ProphecyWidgets.visibleThenFadeIn(_spineResultHolder)
		_spineResult.setAnimation(0, "finish_stick_only", false)
		_spineResult.update(2)
		Sound.stopAllEffects()

	## the skin of the pack (5 stick boxes / 7 gems / 7 jars)
	func onSelectPack(pack: Dictionary) -> void:
		if pack.is_empty():
			return
		var priceId := int(pack.get("_roll_id", 0))
		match _theme:
			THEME.Aladdin:
				if priceId >= 0 and priceId <= 7:
					if priceId == 0:
						priceId = 1
					var skin := "gem_" + str(priceId)
					_spineLamp.setSkin(skin)
					_spineResult.setSkin(skin)
					if _priceId != priceId:
						_spineLamp.setTimeScale(1.5)
						_spineLamp.setAnimation(0, "gem", false)
						Sound.playSoundEffect(SoundEffects.aladdin_gem)
					_priceId = priceId
			THEME.FortuneCookies:
				if priceId >= 0 and priceId <= 7:
					if priceId == 0:
						priceId = 1
					UIUtils.loadTexture(_jar, "FortuneCookie_Jar" + str(priceId) + ".png")
					EventUiUtils.playTimeline(self, "jar" + str(priceId))
					_spineResult.setSkin("lvl_" + str(priceId))
			_:
				var skin := "stick_" + str(clampi(priceId, 1, 5))  # 5 skins only
				_spineStickBox.setSkin(skin)
				_spineResult.setSkin(skin)


# ──────────────────────── ProphecyMilestoneWidget ────────────────────────

class MilestoneWidget extends BaseNode:
	var _hintDelegate: ItemHintDelegate = null
	var _isMax := false
	var _milestones: Array = []
	var _current := 0
	var _required := 0
	var _nodeGifts: Array = []
	var _rewardWidgets: Array = []  # MilestoneRewardWidget[]
	var _imgToken: Control
	var _layoutProgress: Control
	var _imgProgress: Control
	var _txtProgress: Label
	var _progressTween: Tween = null

	func bindLayout() -> void:
		_imgToken = ui("_imgToken")
		_layoutProgress = ui("_layoutProgress")
		_imgProgress = ui("_imgProgress")
		_txtProgress = ui("_txtProgress")
		_nodeGifts = [ui("_nodeGift1"), ui("_nodeGift2"), ui("_nodeGift3")]
		_rewardWidgets = []
		for i in 3:
			var w := MilestoneRewardWidget.new()
			EventUiUtils.adopt(w, ProphecyWidgets.findOwn(_nodeGifts[i], "_rewardWidget" + str(i + 1)))
			w.bindLayout()
			_rewardWidgets.append(w)
		_isMax = false
		_rewardWidgets[0].setIsHighlight(true)
		_milestones = []

	func getTokenNode() -> Control:
		return _imgToken

	## the reward of the nearest milestone shown (the last visible gift)
	func getNearestGift():
		for i in range(_nodeGifts.size() - 1, -1, -1):
			if _nodeGifts[i].visible:
				return _rewardWidgets[i]
		return null

	func setData(currentAccumulate: int, milestones: Array) -> void:
		_milestones = milestones
		_updateMilestones(currentAccumulate, milestones)

	func refreshMilestones() -> void:
		_updateMilestones(_current, _milestones)

	## the next 3 milestones not reached; MAX when none
	func _updateMilestones(currentAccumulate: float, milestones: Array) -> void:
		var finalMilestone = milestones[milestones.size() - 1] if milestones.size() > 0 else null
		var notClaimed := milestones.filter(func(m): return m.getAccumulateRequired() > currentAccumulate).slice(0, 3)
		var cnt := notClaimed.size()
		for i in _nodeGifts.size():
			_nodeGifts[i].visible = i < cnt
		_isMax = cnt <= 0
		if cnt > 0:
			_setProgress(currentAccumulate, notClaimed[0].getAccumulateRequired())
			setGifts(notClaimed, finalMilestone)
		else:
			_txtProgress.text = Localization.text("txt_max")
			EventUiUtils.setX(_txtProgress, _layoutProgress.size.x / 2)
			ProphecyWidgets.setWidth(_imgProgress, _layoutProgress.size.x)

	func _setProgress(current: float, required: int) -> void:
		_current = floori(current)
		_required = required
		_txtProgress.text = MeowUtils.formatNumber(_current) + "/" + MeowUtils.formatNumber(required)
		var visibleCnt := _nodeGifts.filter(func(n): return n.visible).size()
		var nextGift: Control = _nodeGifts[visibleCnt - 1] if visibleCnt > 0 else _nodeGifts[0]
		var fullWidth := EventUiUtils.getPos(nextGift).x
		ProphecyWidgets.setWidth(_imgProgress, maxf(fullWidth * current / required, 0) if required else fullWidth)
		EventUiUtils.setX(_txtProgress, fullWidth / 2)

	func getCurrent() -> int: return _current
	func isMax() -> bool: return _isMax

	## rewards: the nearest first; the first gift node shows the final milestone
	func setGifts(rewards: Array, finalReward = null) -> void:
		rewards = rewards.duplicate()
		rewards.reverse()
		for i in _nodeGifts.size():
			var node: Control = _nodeGifts[i]
			var reward = rewards[i] if i < rewards.size() else null
			if i == 0 and finalReward != null:
				reward = finalReward
			if reward == null:
				node.visible = false
				continue
			node.visible = true
			var item: MilestoneRewardWidget = _rewardWidgets[i]
			item.setData(reward.getItemId(), reward.getItemAmount())
			item.setRequiredToken(reward.getAccumulateRequired())
			node.set_meta(&"itemId", reward.getItemId())
			if not node.has_meta(&"_pressable"):
				node.set_meta(&"_pressable", true)
				GameUtils.initPressableWidget(node, func():
					if _hintDelegate:
						_hintDelegate.showItemHintAtNode(int(node.get_meta(&"itemId")), 2, node, 25))

	func playAnimAddAccumulate(current: float, callback: Callable = Callable(), duration: float = 0.5) -> void:
		if _isMax:
			if callback.is_valid():
				callback.call()
			return
		if _progressTween:
			_progressTween.kill()
		_progressTween = create_tween()
		_progressTween.tween_method(func(v: float): _setProgress(v, _required), float(_current), current, duration)
		if callback.is_valid():
			_progressTween.tween_callback(callback)

	func stopAnimAddAccumulate() -> void:
		if _progressTween:
			_progressTween.kill()

	func setHintDelegate(d: ItemHintDelegate) -> void:
		_hintDelegate = d


class MilestoneRewardWidget extends BaseNode:
	var _itemId := 0
	var _amount := 0.0
	var _requiredToken := 0
	var _nodeLight: Control
	var _imgItem: Control
	var _txtAmount: Label
	var _lightTween: Tween = null

	static func create() -> MilestoneRewardWidget:
		var w := MilestoneRewardWidget.new()
		ProphecyWidgets._build(w, Ccs.ProphecyMilestoneRewardWidget)
		w.bindLayout()
		return w

	func bindLayout() -> void:
		_nodeLight = ui("_nodeLight")
		_imgItem = ui("_imgItem")
		_txtAmount = ui("_txtAmount")
		setIsHighlight(false)

	func setIsHighlight(b: bool) -> void:
		_nodeLight.visible = b
		if _lightTween:
			_lightTween.kill()
			_lightTween = null
		if b:
			_lightTween = ProphecyWidgets.rotateForever(_nodeLight, 5)

	func setData(itemId: int, amount: float) -> void:
		_itemId = itemId
		_amount = amount
		Utility.reloadImageTexture(_imgItem, ItemUtils.getItemImage(itemId))
		EventUiUtils.fitMin(_imgItem, 55, 55)
		_txtAmount.text = GameUtils.formatTextAmountItem(itemId, amount, 6)

	func setItemSize(w: float, h: float) -> void:
		EventUiUtils.fitMin(_imgItem, w, h)

	func getRequiredToken() -> int: return _requiredToken
	func setRequiredToken(v: int) -> void: _requiredToken = v
	func getItemId() -> int: return _itemId
	func getAmount() -> float: return _amount


# ──────────────────────── ProphecyRewardWidget ────────────────────────

class RewardWidget extends BaseNode:
	var _data: RewardItemData = null
	var _itemId := 0
	var _pressedCallback: Callable
	var _imgItem: Control
	var _txtAmount: Label

	static func create() -> RewardWidget:
		var w := RewardWidget.new()
		ProphecyWidgets._build(w, Ccs.ProphecyRewardWidget)
		w._imgItem = w.ui("_imgItem")
		w._txtAmount = w.ui("_txtAmount")
		GameUtils.initPressableWidget(w.ui("_root"), func():
			if w._pressedCallback.is_valid():
				w._pressedCallback.call(w, w._itemId))
		w.ui("_imgBg").visible = false
		ProphecyWidgets.rotateForever(w.ui("_imgLight"), 12)
		return w

	func setData(itemData: RewardItemData) -> void:
		_data = itemData
		_itemId = itemData.getID()
		Utility.reloadImageTexture(_imgItem, ItemUtils.getItemImage(_itemId))
		EventUiUtils.fitMin(_imgItem, 75, 75)
		_txtAmount.text = GameUtils.formatTextAmountItem(_itemId, itemData.getAmount(), 4)

	func getData() -> RewardItemData: return _data
	func setPressedCallback(cb: Callable) -> void: _pressedCallback = cb


## the glow behind a bonus of the gifts hint (its Idle timeline forever)
class RewardGlow extends BaseNode:
	func playIdle() -> void:
		EventUiUtils.playTimeline(self, "Idle", 0)


# ──────────────────────── ProphecyBuffItemWidget ────────────────────────

class BuffItemWidget extends BaseNode:
	static func create() -> BuffItemWidget:
		var w := BuffItemWidget.new()
		ProphecyWidgets._build(w, Ccs.ProphecyBuffItemWidget)
		(w.ui("_root") as Control).add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # (UserData IgnoreFill)
		return w

	func setData(buff: FreemodeData.ItemBuff) -> void:
		var img: Control = ui("_imgBuff")
		Utility.reloadImageTexture(img, ItemUtils.getItemImage(buff.getId()))
		EventUiUtils.fitMin(img, 70, 70)
		(ui("_txtAmount") as Label).text = TimeUtil.formatDurationTime(buff.getDuration())


# ──────────────────────── ProphecyItemTipsWidget ────────────────────────

class ItemTipsWidget extends BaseNode:
	var _data: RewardItemData = null
	var _itemId := 0
	var _variant := 0
	var _pressedCallback: Callable
	var _imgItem: Control
	var _imgSelected: Control
	var _panelItem: Control
	var _txtAmount: Label

	static func create() -> ItemTipsWidget:
		var w := ItemTipsWidget.new()
		ProphecyWidgets._build(w, Ccs.ProphecyItemTipsWidget)
		w._imgItem = w.ui("_imgItem")
		w._imgSelected = w.ui("_imgSelected")
		w._panelItem = w.ui("_panelItem")
		w._txtAmount = w.ui("_txtAmount")
		w._imgSelected.visible = false
		GameUtils.initPressableWidget(w.ui("_root"), func():
			if w._pressedCallback.is_valid():
				w._pressedCallback.call(w))
		return w

	func getData() -> RewardItemData: return _data
	func getItemID() -> int: return _itemId

	## the amount range of the pack (the reward factors x the pack bonus)
	func updateMinMax(item: ProphecyData.ItemBaseData, bonus: float) -> void:
		if not item:
			return
		var mn := maxf(roundf(item.getMinAmount() * bonus), 1)
		var mx := roundf(item.getMaxAmount() * bonus)
		_txtAmount.text = GameUtils.formatTextAmountItem(item.getItemId(), mn, 4, false) + "-" \
			+ GameUtils.formatTextAmountItem(item.getItemId(), mx, 4, false)

	func setData(itemData: RewardItemData) -> void:
		_data = itemData
		_itemId = itemData.getID()
		Utility.reloadImageTexture(_imgItem, ItemUtils.getItemImage(_itemId))
		EventUiUtils.fitMin(_imgItem, 100, 100)
		_txtAmount.text = GameUtils.formatTextAmountItem(_itemId, itemData.getAmount(), 4)

	func setPressedCallback(cb: Callable) -> void: _pressedCallback = cb

	## variant 2 (choose the buff): the others dimmed
	func setSelected(isSelected: bool) -> void:
		_imgSelected.visible = isSelected
		_panelItem.modulate.a = 0.65 if _variant == 2 and not isSelected else 1.0

	func setVariant(v: int) -> void:
		_variant = v
		_txtAmount.visible = _variant != 2


# ──────────────────────── ProphecyGachaHintWidget ────────────────────────

class GachaHintWidget extends BaseNode:
	enum Type { Item, ProphecyPoint }

	var _targetNode: Node = null
	var _isShown := false
	var _priceID := -1
	var _isCloseOnTouchOutSide := true
	var _itemsBuff: Array = []  # ItemTipsWidget[]
	var _hideCallback: Callable
	var _hintDelegate: ItemHintDelegate = null
	var _showTween: Tween = null
	var _layoutRandomItems: Control
	var _layoutProphecyPoint: Control
	var _layoutItems: Control
	var _imgArrow: Control
	var _txtBuffTips: Node

	func bindLayout() -> void:
		_layoutRandomItems = ui("_layoutRandomItems")
		_layoutProphecyPoint = ui("_layoutProphecyPoint")
		_layoutItems = ui("_layoutItems")
		_imgArrow = ui("_imgArrow")
		_txtBuffTips = ui("_txtBuffTips")
		_hintDelegate = ItemHintDelegate.new(self)
		initItems()
		(ui("_txtProphecyPoint") as Label).text = ProphecyThemeUtils.getPointName()

	## the price id of the pack shown: the reward ranges with its bonus, "receive N item types"
	func updatePriceID(priceID: int) -> void:
		if _priceID == priceID:
			return
		_priceID = priceID
		var data := ProphecyManager.getInstance().getData()
		var pack = data.getRollPack(priceID)
		if not pack:
			return
		var bonus := float(pack.get("bonusFactor2", 0))
		for itemBuff in _itemsBuff:
			if itemBuff and itemBuff.getData():
				itemBuff.updateMinMax(data.getReward(itemBuff.getData().getID()), bonus)
		var strAmount := "1"
		var variant := data.getVariant()
		var s := Localization.text("txt_random_rewards_prophecy")
		if variant == 2:
			strAmount = str(int(pack.get("minBuffType", 0)))
			s = Localization.text("txt_choose_rewards_prophecy")
		elif variant == 1:
			strAmount = str(int(pack.get("minBuffType", 0))) + "-" + str(int(pack.get("maxBuffType", 0)))
		s = s.replace("%s", strAmount).replace("%d", strAmount)
		if _txtBuffTips.has_method("setString"):
			_txtBuffTips.setString(s)
		else:
			_txtBuffTips.text = s
		for itemBuff in _itemsBuff:
			itemBuff.setVariant(variant)

	## one tip per buff on a row; variant 2: a tap chooses the buff (PROPHECY_CHANGE_BUFF)
	func initItems() -> void:
		var data := ProphecyManager.getInstance().getData()
		var variant := data.getVariant()
		_itemsBuff = []
		for buff in data.getBuffs():
			var icon := ItemTipsWidget.create()
			icon.setData(RewardItemData.createWithData(buff.getId(), 1))
			_layoutItems.add_child(icon)
			icon.setVariant(variant)
			var buffId: int = buff.getId()
			icon.setPressedCallback(func(_w):
				var autoHideTime := 0.0
				if ProphecyManager.getInstance().getData().getVariant() == 2:
					ProphecyManager.getInstance().requestChangeBuff(buffId)
					autoHideTime = 5.0
				_hintDelegate.showItemHintAtNode(buffId, autoHideTime, icon, 30))
			_itemsBuff.append(icon)
		var nCol := maxi(_itemsBuff.size(), 1)
		EventUiUtils.layoutGrid(_itemsBuff, _layoutItems.size * 0.5, 120, 150, nCol)
		if variant == 2:
			selectedBuff(data.getCurrentBuffSelected())

	func selectedBuff(buffID: int) -> void:
		for itemBuff in _itemsBuff:
			if itemBuff:
				itemBuff.setSelected(itemBuff.getItemID() == buffID)

	## a touch anywhere closes the shown hint (not swallowed)
	func _input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and _isShown and _isCloseOnTouchOutSide and is_visible_in_tree():
			hide_hint()

	func setCloseOnTouchOutSide(close: bool) -> void:
		_isCloseOnTouchOutSide = close

	## pos: Cocos world point the arrow points at
	func setArrowPosition(pos: Vector2) -> void:
		EventUiUtils.setX(_imgArrow, GameUtils.toNodeSpace(_layoutRandomItems, pos).x)

	func playAnimShow(autoHideTime: float = 0) -> void:
		modulate.a = 0
		scale = Vector2(0.7, 0.7)
		visible = true
		if _showTween:
			_showTween.kill()
		_showTween = create_tween()
		_showTween.tween_property(self, "scale", Vector2(1.15, 1.15), 0.15)
		_showTween.parallel().tween_property(self, "modulate:a", 1.0, 0.22)
		_showTween.tween_property(self, "scale", Vector2.ONE, 0.15)
		_showTween.tween_callback(func(): _isShown = true)
		if autoHideTime > 0:
			_showTween.tween_interval(autoHideTime)
			_showTween.tween_callback(hide_hint)

	func hide_hint() -> float:
		_hintDelegate.hideItemHint()
		if _showTween:
			_showTween.kill()
		_showTween = create_tween()
		_showTween.tween_property(self, "modulate:a", 0.0, 0.3)
		_showTween.parallel().tween_property(self, "scale", Vector2(1.1, 1.1), 0.15)
		_showTween.parallel().tween_property(self, "scale", Vector2(0.7, 0.7), 0.15).set_delay(0.15)
		_showTween.tween_callback(func():
			_isShown = false
			_targetNode = null
			if _hideCallback.is_valid():
				_hideCallback.call()
			visible = false)
		return 0.3

	## above the target node (the item hint is hidden)
	func showAtTarget(node: Control, type: int) -> void:
		if _targetNode == node:
			return
		_targetNode = node
		_hintDelegate.hideItemHint()
		var p := GameUtils.toNodeSpace(get_parent(), GameUtils.getWorldPosition(node))
		EventUiUtils.setPos(self, Vector2(p.x, p.y + 20))
		setType(type)
		playAnimShow()

	func getTargetNode() -> Node: return _targetNode

	func setType(type: int) -> void:
		_layoutRandomItems.visible = type == Type.Item
		_layoutProphecyPoint.visible = type == Type.ProphecyPoint


# ──────────────────────── ProphecyNodePay ────────────────────────

## the roll packs of a pay channel: the real money packs (the channel's cheapest pack costing their price) and the
## gem pack while gem rolls remain (none without the channel's shop info); switching tells the layer the pack
## (ProphecyLayer.onSelectPricePack)
class NodePay extends NodePayBehavior:
	var _selectedPriceId := 0
	var _selectedPrice := 0.0
	var _channel := 0

	func bindLayout() -> void:
		_bindNodePay()
		_index = -1

	func _getButtonWidth() -> float:
		return (ui("_layout") as Control).size.x + 10

	func _getPageTurnActionTime() -> float: return 0.3

	func loadButtons(channel: int) -> void:
		var channelInfo := ProphecyManager.getInstance().getShopData().getChannelInfo(channel)
		if not channelInfo:
			return
		var data := ProphecyManager.getInstance().getData()
		var rollPacks := data.getRollPacks()
		var index := 0
		for packId in rollPacks:
			var pack: Dictionary = rollPacks[packId]
			if float(pack.get("price", 0)):
				var paymentPack := channelInfo.getMinPackForPrice(float(pack["price"]))
				if not paymentPack:
					continue
				var btn := _addBtn()
				btn.setIndex(index)
				btn.setPriceId(packId)
				btn.setPack(paymentPack)
				btn.setRollPack(pack)
				index += 1
			elif int(pack.get("gemPrice", 0)) and data.getGemRollCount() > 0:
				var btn := _addBtn()
				btn.setIndex(index)
				btn.setPriceId(packId)
				btn.setBuyWithGem(true)
				btn.setRollPack(pack)
				index += 1
		_doLayout(0)

	func _addBtn() -> ButtonPay:
		var btn := ButtonPay.create()
		_btns.append(btn)
		_node.add_child(btn)
		return btn

	func setChannel(channel: int) -> void:
		_channel = channel
		_clearBtns()
		loadButtons(channel)
		if _btns.is_empty():
			return
		if _index < 0:
			_index = ProphecyManager.getInstance().getData().getDefaultPriceId()
		selectIndex(_index)
		_onSwitchButton()

	func _onSwitchButton() -> void:
		var currBtn = _btns[_index] if _index >= 0 and _index < _btns.size() else null
		if not currBtn:
			return
		_selectedPriceId = currBtn.getPriceId()
		_selectedPrice = currBtn.getPrice()
		var layer = ProphecyManager.getInstance().getView()
		if layer:
			layer.onSelectPricePack(currBtn.getRollPack())

	func getSelectedPriceId() -> int: return _selectedPriceId
	func getPrice() -> float: return _selectedPrice
	func getChannel() -> int: return _channel


class ButtonPay extends BaseNode:
	var _index := 0
	var _priceId := 0
	var _price := 0.0
	var _isBuyWithGem := false
	var _rollPack: Dictionary = {}
	var _pack: PaymentPackageInfo = null
	var _txtPrice: Label
	var _txtGem: Label
	var _panelGem: Control

	static func create() -> ButtonPay:
		var b := ButtonPay.new()
		ProphecyWidgets._build(b, Ccs.ProphecyButtonPay)
		b._txtPrice = b.ui("_txtPrice")
		b._txtGem = b.ui("_txtGem")
		b._panelGem = b.ui("_panelGem")
		(b.ui("_btnPay") as BaseButton).pressed.connect(b._onClicked)
		b._panelGem.visible = false
		b._txtPrice.visible = true  # (hidden in the csd, not by the generated _ccs class)
		return b

	func setIndex(i: int) -> void: _index = i
	func getIndex() -> int: return _index
	func getModeId() -> int: return _priceId
	func setPriceId(v: int) -> void: _priceId = v
	func getPriceId() -> int: return _priceId

	func getPack() -> PaymentPackageInfo: return _pack

	func setPack(pack: PaymentPackageInfo) -> void:
		_pack = pack
		_price = pack.getPrice()
		_txtPrice.text = pack.getPriceText()

	func getRollPack() -> Dictionary: return _rollPack

	func setRollPack(pack: Dictionary) -> void:
		_rollPack = pack
		if int(pack.get("gemPrice", 0)):
			_txtPrice.visible = false
			_txtGem.text = str(int(pack["gemPrice"]))
			_panelGem.visible = true
			ProphecyWidgets.alignCenterNodes([_txtGem, ui("_iconGem")], 3)

	func getPrice() -> float:
		return 0.0 if _isBuyWithGem else _price

	func setBuyWithGem(v: bool) -> void: _isBuyWithGem = v

	func _onClicked() -> void:
		if _isBuyWithGem:
			var gem := float(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0))
			if gem >= int(_rollPack.get("gemPrice", 0)):
				ProphecyManager.getInstance().requestPayGem()
			else:
				PopupManager.showPopupOutOfGem()
			return
		if _pack == null:
			return
		var pack := _pack
		var pay := func(): PaymentQuickPayAPI.onPay(ProphecyManager.getInstance().getView(), pack)
		if pack.getChannel() != ShopConstant.CHANNEL.ZLP:
			pay.call()
			return
		# "do you want to pay the @shopType@ pack of @price@ with ZaloPay?"
		var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", _txtPrice.text)
		message = message.replace(" @currency@", "").replace("@shopType@", ProphecyThemeUtils.getEventName())
		ShopModule.getInstance().showPopupConfirmZLP(message, ProphecyThemeUtils.getIcon(), pay, pack.getPrice())


# ──────────────────────── ProphecyPaymentChannel ────────────────────────

## the pay channels of the SHOP_PROPHECY shop info (Event15ChannelPanel); the layer is the delegate
## (onSelectChannel, updateChannelPanelVisible)
class PaymentChannel extends Event15ChannelPanel:
	var _delegate: Object = null

	func setDelegate(d: Object) -> void:
		_delegate = d

	## clear the channel widgets, then the channels again
	func loadChannels() -> void:
		clearChannelsWidget()
		_syncData()

	func getChannels() -> Array:
		return ProphecyManager.getInstance().getShopData().getChannelsHasPrice(0)

	func getDefaultChannel() -> int:
		return ProphecyManager.getInstance().getShopData().getDefaultChannel()

	func updateState() -> void:
		super()
		if _delegate:
			_delegate.updateChannelPanelVisible()

	func onSelectChannel(channel: int) -> void:
		if _selectedChannel == channel:
			return
		_selectedChannel = channel
		updateState()
		if _delegate:
			_delegate.onSelectChannel(channel)


# ──────────────────────── ProphecyIcon ────────────────────────

## the theme's ProphecyIcon layout (lights turning, Idle timeline while rolls remain today), countdown, red dot
class Icon extends EventItem:
	var _iconView: BaseNode = null
	var _imgReddot: Control
	var _txtTime: Label

	func _init() -> void:
		super()
		_id = EventConstant.EVENT_ID.PROPHECY
		name = "ProphecyIcon"

	func getDefaultSize() -> Vector2:
		return Vector2(80, 81)

	func _addBtn() -> void:
		_iconView = BaseNode.new()
		ProphecyWidgets._build(_iconView, ProphecyThemeUtils.getCCSFile("ProphecyIcon"))
		add_child(_iconView)
		_iconView.position = size * 0.5
		_btn = _iconView.ui("_btn")
		_imgReddot = _iconView.ui("_imgReddot")
		_txtTime = _iconView.ui("_txtTime")
		_btn.pressed.connect(func(): onBtnClicked(_btn))
		_imgReddot.visible = false
		ProphecyWidgets.rotateForever(_iconView.ui("_imgLight1"), 12)

	## the layout's _txtTime is the countdown (timerBehavior), the layout's red dot
	func _layoutTimeText() -> void:
		pass

	func adjust() -> void:
		if _timeText:
			_timeText.queue_free()
		_timeText = _txtTime
		_timeText.visible = false
		if _reddot:
			_reddot.queue_free()
			_reddot = null

	func _ready() -> void:
		super()
		ProphecyManager.getInstance().setIcon(self)
		setTime(ProphecyManager.getInstance().getData().getTimeLeft())
		refreshIcon()

	func _exit_tree() -> void:
		if ProphecyManager.getInstance().getIcon() == self:
			ProphecyManager.getInstance().setIcon(null)

	func updateRemainTime(dt: float) -> void:
		_remainTime -= dt
		if _remainTime <= 0:
			if _remainTime < -2:
				setWhenTimeOut()
		else:
			_timeText.text = TimeUtil.formatCountdownTime(_remainTime)

	## the event ended: ProphecyManager.onIconExpired (the next-cycle wait, else the feature menu drops the icon)
	func setWhenTimeOut() -> void:
		_remainTime = 0
		_ticking = false
		ProphecyManager.getInstance().onIconExpired(self)

	func refreshIcon() -> void:
		# a menu refresh during the retries keeps the touch locked
		if not EventCycleHintRefreshManager.getInstance().isPending(EventConstant.EVENT_ID.PROPHECY):
			unlockNextCycleWait()
		refreshReddot()
		var isMax := not ProphecyManager.getInstance().hasRemainRollTimeToday()
		if isMax:
			if _iconView._action:
				_iconView._action.stop()
		else:
			EventUiUtils.playTimeline(_iconView, "Idle", 0)

	## the red dot while a roll is paid / the gem roll remains, and rolls remain today
	func refreshReddot() -> void:
		var isMax := not ProphecyManager.getInstance().hasRemainRollTimeToday()
		_imgReddot.visible = ProphecyManager.getInstance().hasReddot() and not isMax

	func setRedDotVisible(_v: bool) -> void:
		refreshReddot()

	func onBtnClicked(_sender = null) -> void:
		ProphecyManager.getInstance().showView()

	## no tap into the event with the expired data while the next cycle is awaited
	func lockNextCycleWait() -> void:
		if is_instance_valid(_btn):
			_btn.disabled = true
			_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE

	func unlockNextCycleWait() -> void:
		if is_instance_valid(_btn):
			_btn.disabled = false
			_btn.mouse_filter = Control.MOUSE_FILTER_STOP

	func getIconScaleY() -> float:
		return scale.y
