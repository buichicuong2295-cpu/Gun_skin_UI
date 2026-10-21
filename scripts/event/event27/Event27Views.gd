## Event27Views — the Event27 views (src/game/event/event27/view/): Bubble, Character, Chest, GrandPrize, ButtonTurn,
## QuickAnimLayer, TutorialPopup, MilestonePopup (+ widgets), RewardLayer, Icon.
## The JS themes replace prototype methods (view/galaxy|samurai/*.js); here Bubble / Character / QuickAnimLayer
## switch on Event27Manager.theme(): Happy Shark keeps the frame animations, Galaxy (UFO) and Samurai use spines.
## Positions handed around are Cocos world points (GameUtils.getWorldPosition), like meow.cc.worldPosition.
class_name Event27Views
extends RefCounted


static func _theme() -> int:
	return Event27Manager.getInstance().theme()


static func _build(node: BaseNode, name: String) -> void:
	node.syncAllChild(Event27Manager.getInstance().layout(name))
	node.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(node._rootNode)


## meow.utils.arrStrWithNumber(format, from, to, length, step)
static func frames(format: String, from: int, to: float, length: int = 1, step: int = 1) -> Array:
	var out := []
	var i := from
	while i <= to:
		out.append(format % str(i * step).pad_zeros(length))
		i += 1
	return out


## cc.bezierTo in Cocos points: p0 (start), c1, c2, p3
static func bezier(p0: Vector2, c1: Vector2, c2: Vector2, p3: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * u * p0 + 3 * u * u * t * c1 + 3 * u * t * t * c2 + t * t * t * p3


## AnimationUtils.createBoomerangCurve(start, to, {duration, curveStrength, speedRatio}) -> Cocos point at k (0..1)
static func boomerang(start: Vector2, to: Vector2, k: float, curveStrength: float = 1.2, speedRatio: float = 0.5,
		dropHeight: float = 150) -> Vector2:
	var d := to - start
	var dist := d.length()
	var side := -1.0 if d.x > 0 else 1.0
	var baseOffset := dist * 0.3 * curveStrength
	var bottomY := minf(start.y, to.y) - dropHeight
	var bottomX := start.x + d.x * 0.5 + baseOffset * side
	var bottom := Vector2(bottomX, bottomY)
	var curve := baseOffset * 0.8
	if k < speedRatio:
		var t := pow(k / speedRatio, 1.8)  # easeIn(1.8)
		return bezier(start, Vector2(start.x + baseOffset * 0.4 * side, start.y - dropHeight * 0.2),
			Vector2(bottomX + curve * 0.5 * side, start.y - dropHeight * 0.7), bottom, t)
	var t2 := 1.0 - pow(1.0 - (k - speedRatio) / (1.0 - speedRatio), 1.5)  # easeOut(1.5)
	return bezier(bottom, Vector2(bottomX - curve * 0.3 * side, bottomY + dropHeight * 0.3),
		Vector2(to.x - d.x * 0.1 - baseOffset * 0.2 * side, minf(to.y - 10, bottomY + dropHeight * 0.8)), to, t2)


## AnimationUtils.createAutoCurveMovement(start, to, {curveType 'arc', curveIntensity}) control points
static func arcControls(start: Vector2, to: Vector2, intensity: float) -> Array:
	var d := to - start
	var off := maxf(d.length() * 0.3, 50) * intensity
	var dy := -off if d.y > 0 else off
	return [Vector2(start.x + d.x * 0.3, start.y + dy), Vector2(start.x + d.x * 0.7, start.y + dy)]


## meow.action.idle(node, dy): bob up / down and squash forever
static func idleAction(node: CanvasItem, dy: float) -> void:
	var mv := node.create_tween().set_loops()
	mv.tween_property(node, "position:y", dy, 25.0 / 30).as_relative()  # moveBy(0, -dy) Cocos
	mv.tween_property(node, "position:y", -dy, 25.0 / 30).as_relative()
	var s: Vector2 = node.scale
	var sc := node.create_tween().set_loops()
	sc.tween_interval(20.0 / 30)
	sc.tween_property(node, "scale", Vector2(s.x + 0.03, s.y - 0.03), 5.0 / 30)
	sc.tween_property(node, "scale", Vector2(s.x - 0.015, s.y + 0.015), 7.0 / 30)
	sc.tween_property(node, "scale", s, 18.0 / 30)


# ──────────────────────── Event27Bubble ────────────────────────

class Bubble extends BaseNode:
	enum Status {Idle, Pop, Hide}

	var _info: Event27Data.BubbleData = null
	var _status := Status.Idle
	var _imgBubble: Sprite2D
	var _imgBox: Control
	var _imgItem: Control
	var _bubbleSpine: EventSpine = null
	var _particle: CCParticleSystem = null
	var _tweens: Array = []

	static func create() -> Bubble:
		var b := Bubble.new()
		Event27Views._build(b, "Event27Bubble")
		b._imgBubble = b.ui("_imgBubble")
		b._imgBox = b.ui("_imgBox")
		b._imgItem = b.ui("_imgItem")
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return b

	func _ready() -> void:
		idle()

	func _themed() -> bool:
		return Event27Views._theme() != Event27Data.THEME.HappyShark

	func _addParticle() -> void:
		if is_instance_valid(_particle):
			return
		_particle = CCParticleSystem.create(Res.blink_plist)
		_particle.setAutoRemoveOnFinish(true)
		add_child(_particle)
		_particle.position = Vector2.ZERO

	func _removeParticle() -> void:
		if is_instance_valid(_particle):
			_particle.queue_free()
		_particle = null

	func setInfo(info: Event27Data.BubbleData) -> void:
		resetState()
		if not info:
			return
		_info = info
		setType(info.getType())
		setItemId(info.getItemId())

	func _createBubbleSpine(atlas: String) -> void:
		if is_instance_valid(_bubbleSpine):
			_bubbleSpine.queue_free()
		_bubbleSpine = EventSpine.create(atlas)
		add_child(_bubbleSpine)
		move_child(_bubbleSpine, 0)  # z -1
		if Event27Views._theme() == Event27Data.THEME.Samurai:
			_bubbleSpine.scale = Vector2(0.9, 0.9)
			_bubbleSpine.position = Vector2(0, 50)
			_bubbleSpine.setAnimation(0, "idle", true)
			_bubbleSpine.setCompleteListener(func(n):
				if n == "" or n == "hit":
					_bubbleSpine.setAnimation(0, "hit_idle", true))
		else:
			_bubbleSpine.scale = Vector2(1.2, 1.2)
			_bubbleSpine.setAnimation(0, "animation", true)
		_imgBubble.visible = false

	func setType(type: int) -> void:
		match Event27Views._theme():
			Event27Data.THEME.Galaxy:
				_createBubbleSpine(Res.spine_event27_hole_golden if type == Event27Data.BUBBLE_TYPE.Golden else Res.spine_event27_hole_blue)
			Event27Data.THEME.Samurai:
				_createBubbleSpine(Res.spine_event27_dummy)
				_bubbleSpine.setSkin("vip" if type == Event27Data.BUBBLE_TYPE.Golden else "normal")
			_:
				_imgBubble.texture = Event27Manager.getInstance().frame(
					"event27_bubble_golden.png" if type == Event27Data.BUBBLE_TYPE.Golden else "event27_bubble_normal.png")
		if type == Event27Data.BUBBLE_TYPE.Golden:
			_addParticle()
		else:
			_removeParticle()

	func setItemId(itemId: int) -> void:
		var hasItem := itemId > 0
		_imgBox.visible = not hasItem
		_imgItem.visible = hasItem
		if hasItem:
			Utility.reloadImageTexture(_imgItem, ItemUtils.getItemImage(itemId))
			_imgItem.pivot_offset = _imgItem.size * 0.5
			_imgItem.position = -_imgItem.pivot_offset + _giftOffset()
			adjustItemScale()

	func _giftOffset() -> Vector2:  # samurai _resetGiftPositions: (5, 5) Cocos
		return Vector2(5, -5) if Event27Views._theme() == Event27Data.THEME.Samurai else Vector2.ZERO

	func adjustItemScale() -> void:
		var bb := _imgBubble.texture.get_size() if _imgBubble.texture else Vector2(120, 120)
		var k := 0.9 if Event27Views._theme() == Event27Data.THEME.Samurai else 0.7
		if _imgItem.size.x > 0 and _imgItem.size.y > 0:
			var s: float = minf(bb.x * k / _imgItem.size.x, bb.y * k / _imgItem.size.y)
			_imgItem.scale = Vector2(s, s)

	func _kill() -> void:
		for t in _tweens:
			if t:
				t.kill()
		_tweens = []

	func pop() -> void:
		match Event27Views._theme():
			Event27Data.THEME.HappyShark:
				var t := create_tween()
				t.tween_property(self, "modulate:a", 0.0, 0.1)
				_tweens.append(t)
				FrameAnim.play(_imgBubble, Event27Views.frames("pop_bubble_0%s.png", 0, 4), 1.0 / 45, 1, _afterPop)
			_:
				if Event27Views._theme() == Event27Data.THEME.Samurai:
					_bubbleSpine.setAnimation(0, "hit", false)
				_kill()
				get_tree().create_timer(0.1).timeout.connect(func():
					if is_instance_valid(self):
						_afterPop())

	func _afterPop() -> void:
		if _status == Status.Pop or _status == Status.Hide:
			_status = Status.Hide
			reset()
		else:
			_status = Status.Hide

	func hide_bubble() -> void:
		_status = Status.Hide
		visible = Event27Views._theme() == Event27Data.THEME.Samurai  # (samurai keeps the dummy visible)

	func show_bubble() -> void:
		_status = Status.Idle
		visible = true
		modulate.a = 1

	func reset() -> void:
		if _status == Status.Hide:
			_status = Status.Idle
			_kill()
			visible = true
			setType(_info.getType())
			modulate.a = 0
			var t := create_tween()
			t.tween_property(self, "modulate:a", 1.0, 0.1)
			_tweens.append(t)
		else:
			_status = Status.Pop
		_resetGifts()
		adjustItemScale()

	func _resetGifts() -> void:
		for g in [_imgBox, _imgItem]:
			g.modulate.a = 1
			g.position = -g.pivot_offset + _giftOffset()
		_imgBox.scale = Vector2.ONE * (0.85 if Event27Views._theme() == Event27Data.THEME.Samurai else 1.0)

	func resetState() -> void:
		_status = Status.Idle
		_kill()
		visible = true
		modulate.a = 1
		_imgBox.visible = true
		_imgItem.visible = true
		_resetGifts()

	func getBubbleSize() -> Vector2:
		return _imgBubble.texture.get_size() if _imgBubble.texture else Vector2.ZERO

	func idle() -> void:
		if _themed():
			if _bubbleSpine:
				_bubbleSpine.setAnimation(0, "animation" if Event27Views._theme() == Event27Data.THEME.Galaxy else "idle", true)
		else:
			Event27Views.idleAction(self, -10)

	## the point (Cocos world) the character stands on
	func getPos4Character(isFlipped: bool) -> Vector2:
		var p := GameUtils.getWorldPosition(self)
		if not _themed():
			p.x += getBubbleSize().x * 0.7 * (1 if isFlipped else -1)
		return p

	func getRewards() -> Array:
		var rewards := []
		if _info:
			rewards.append(ItemGiftData.create(_info.getItemId(), _info.getItemAmount()))
			if _info.getType() == Event27Data.BUBBLE_TYPE.Golden:
				rewards.append(ItemGiftData.create(ItemConstants.ITEM_ID.EVENT_27_SUB_TOKEN, 1))
		return rewards

	func isGolden() -> bool:
		return _info != null and _info.getType() == Event27Data.BUBBLE_TYPE.Golden

	func getVisibleGift() -> Control:
		return _imgBox if _imgBox.visible else _imgItem

	## galaxy / samurai: the gift flies to posTo (Cocos world) on a boomerang curve, or pops up and shrinks
	func sucked(posTo = null) -> void:
		var gift := getVisibleGift()
		var samurai := Event27Views._theme() == Event27Data.THEME.Samurai
		if posTo != null:
			var start := EventUiUtils.getPos(gift)
			var to := GameUtils.toNodeSpace(gift.get_parent(), posTo)
			var delay := 0.5 if samurai else randf_range(0.05, 0.3)
			var moveTime := 1.3
			var t := gift.create_tween()
			t.tween_interval(delay)
			t.tween_property(gift, "scale", Vector2(1.4, 1.4), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.parallel().tween_method(func(k: float):
				if is_instance_valid(gift):
					EventUiUtils.setPos(gift, Event27Views.boomerang(start, to, k)), 0.0, 1.0, moveTime)
			t.tween_property(gift, "scale", Vector2(0.5, 0.7), moveTime - 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_property(gift, "modulate:a", 0.0, 0.1)
			if samurai:
				_bubbleSpine.setAnimation(0, "hit", false)
			elif _bubbleSpine:
				var s := _bubbleSpine.create_tween()
				s.tween_interval(delay + 0.2)
				s.tween_property(_bubbleSpine, "scale", Vector2(0.1, 0.1), 0.25)
				s.parallel().tween_property(_bubbleSpine, "modulate:a", 0.0, 0.25)
		else:
			var t := gift.create_tween()
			t.tween_interval(0.1)
			t.tween_property(gift, "scale", Vector2(0, 0.1), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			t.parallel().tween_property(gift, "position:y", gift.position.y - 50, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			if not samurai and _bubbleSpine:
				var s := _bubbleSpine.create_tween()
				s.tween_interval(0.25)
				s.tween_property(_bubbleSpine, "scale", Vector2.ZERO, 0.1)
				s.parallel().tween_property(_bubbleSpine, "modulate:a", 0.0, 0.1)


# ──────────────────────── Event27Character ────────────────────────

class Character extends BaseNode:
	var _isFast := false
	var _index := 0
	var _flipped := false
	var _queue: Array = []
	var _cb: Callable
	var _spriteMain: Sprite2D
	var _spine: EventSpine = null
	var _anim: FrameAnim = null

	static func adoptFrom(placeholder: Control) -> Character:
		var c := Character.new()
		EventUiUtils.adopt(c, placeholder)
		c._spriteMain = c.ui("_spriteMain")
		c._initTheme()
		return c

	func _initTheme() -> void:
		match Event27Views._theme():
			Event27Data.THEME.Galaxy:
				_spriteMain.visible = false
				_spine = EventSpine.create(Res.spine_event27_ufo)
				_spine.position = Vector2(0, -10)
				_spine.scale = Vector2(-1, 1)
				add_child(_spine)
			Event27Data.THEME.Samurai:
				_spriteMain.visible = false
				_spine = EventSpine.create(Res.spine_event27_samurai)
				_spine.position = Vector2(-60, 50)
				_spine.scale = Vector2(0.35, 0.35)
				add_child(_spine)

	func _ready() -> void:
		idle()

	func setFastAnim(v: bool) -> void:
		_isFast = v

	func _play(names: Array, delay: float, loops: int, onDone: Callable = Callable()) -> void:
		if is_instance_valid(_anim):
			_anim.queue_free()
		_anim = FrameAnim.play(_spriteMain, names, delay, loops, onDone)

	func idle() -> void:
		if _spine:
			_spine.getSprite().get_animation_state().set_time_scale(1)
			_spine.setAnimation(0, "idle", true)
		else:
			_play(Event27Views.frames("shark_idle_000%s.png", 0, 14, 2, 2), 1.0 / 30, 0)

	func animGetReward(index: int) -> void:
		var onDone := func():
			var scene = Event27Manager.getInstance().getScene()
			if scene:
				scene.onClaimBubbleReward(index)
			checkQueue()
		var theme := Event27Views._theme()
		if theme == Event27Data.THEME.HappyShark:
			if _isFast:
				_play(Event27Views.frames("shark_eat_000%s.png", 0, 58.0 / 6, 2, 6), 1.0 / 90, 1, onDone)
			else:
				_play(Event27Views.frames("shark_eat_000%s.png", 0, 58.0 / 2, 2, 2), 1.0 / 60, 1, onDone)
			Sound.playSoundEffect(SoundEffects.pop_1)
			return
		var attacks := ["atk", "atk2", "atk3"]
		var anim: String = "suck" if theme == Event27Data.THEME.Galaxy else attacks[randi_range(0, 2)]
		Sound.playSoundEffect(SoundEffects.event27_ufo if theme == Event27Data.THEME.Galaxy else SoundEffects.event27_samurai_hit)
		_spine.getSprite().get_animation_state().set_time_scale(2 if _isFast else 1)
		_spine.setAnimation(0, anim, false)
		_spine.setCompleteListener(func(n):
			if n == "" or n == "suck" or attacks.has(n):
				_spine.setCompleteListener(Callable())
				onDone.call())
		var scene = Event27Manager.getInstance().getScene()
		var bubbles: Array = scene.getBubbles() if scene else []
		if index < bubbles.size() and bubbles[index]:
			bubbles[index].sucked()
		if theme == Event27Data.THEME.Galaxy:
			Sound.playSoundEffect(SoundEffects.pop_1)

	func turnOnce(index: int) -> void:
		var scene = Event27Manager.getInstance().getScene()
		var bubbles: Array = scene.getBubbles() if scene else []
		if index >= bubbles.size() or not bubbles[index]:
			return
		var pos = calRot(index)
		if pos == null:
			return
		var from := position
		var to := GameUtils.toLocal(get_parent(), pos) - pivot_offset
		var t := create_tween()
		t.tween_property(self, "position", to, 0.06 if _isFast else 0.2)
		t.tween_callback(func():
			if _index < bubbles.size() and bubbles[_index]:
				bubbles[_index].reset()
			_index = index
			animGetReward(index))

	## results: ResultInfo[] {id, rewards}
	func turn(results: Array, callback: Callable = Callable()) -> void:
		_queue = results.duplicate()
		_cb = callback
		checkQueue()

	func checkQueue() -> void:
		if _queue.is_empty():
			finishTurn()
			return
		var data = _queue.pop_front()
		var index := int(data.get("id", -1)) if data else -1
		if index >= 0:
			turnOnce(index)
		else:
			finishTurn()

	func finishTurn() -> void:
		idle()
		if _cb.is_valid():
			var cb := _cb
			_cb = Callable()
			cb.call()

	## faces the next column, returns the Cocos world point to move to
	func calRot(index: int):
		var scene = Event27Manager.getInstance().getScene()
		var bubbles: Array = scene.getBubbles() if scene else []
		if index >= bubbles.size() or not bubbles[index]:
			return null
		var mapData := Event27Manager.getInstance().getData().getMap()
		var nCol := mapData.getColumn() if mapData else 1
		var currCol := _index % nCol
		var nextCol := index % nCol
		if nextCol < currCol:
			_flipped = true
		elif nextCol > currCol:
			_flipped = false
		_spriteMain.flip_h = _flipped
		return bubbles[index].getPos4Character(_flipped)

	func setIndex(index: int) -> void:
		var scene = Event27Manager.getInstance().getScene()
		var bubbles: Array = scene.getBubbles() if scene else []
		if index >= bubbles.size() or not bubbles[index]:
			return
		_index = index
		var bubble: Bubble = bubbles[index]
		var p := bubble.getPos4Character(_flipped)
		if index == 0 and Event27Views._theme() == Event27Data.THEME.HappyShark:
			p.x += bubble.getBubbleSize().x * 0.5
		position = GameUtils.toLocal(get_parent(), p) - pivot_offset


# ──────────────────────── Event27Chest ────────────────────────

class Chest extends BaseNode:
	enum State {Non, Updating}
	enum RewardState {Non, Collect, End}

	var _info: Event27Data.ChestData = null
	var _currentAccumulate: float = 0
	var _stepAccumulate: float = 0
	var _newAccumulate: float = 0
	var _chestPlus := 0
	var _rewards: Array = []  # Control[] (each with meta "itemAttach")
	var _item: ItemGiftData = null
	var _state := State.Non
	var _rewardState := RewardState.Non
	var _container: Control
	var _imgChest: Control
	var _imgIconGift: Control
	var _labelAmount: Label
	var _labelChestPlus: Label
	var _glowEffect: EffectGlowRect = null
	var _chestTween: Tween = null
	var _oldPos = null
	var _oldScale = null
	var _width := 0.0

	static func create() -> Chest:
		var c := Chest.new()
		Event27Views._build(c, "Event27Chest")
		c._container = c.ui("_container")
		c._imgChest = c.ui("_imgChest")
		c._imgIconGift = c.ui("_imgIconGift")
		c._labelAmount = c.ui("_labelAmount")
		c._labelChestPlus = c.ui("_labelChestPlus")
		c._labelChestPlus.visible = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := c._container.size
		c._glowEffect = EffectGlowRect.create(s.x, s.y)
		c._container.add_child(c._glowEffect)
		c._container.move_child(c._glowEffect, 0)
		c._glowEffect.position = s * 0.5
		c._glowEffect.stopHighlight()
		GameUtils.initPressableWidget(c._imgIconGift, c._onGiftTouched)
		return c

	func _ready() -> void:
		EventBus.addListenerToNode(self, CustomEvent.BLIND_BOX_INFO_UPDATE, func(_d = null): _onBlindBoxInfoUpdate())

	func getCellSize() -> Vector2:
		return Vector2(_width, _container.size.y)

	func _onGiftTouched() -> void:
		var scene = Event27Manager.getInstance().getScene()
		if scene and _item:
			scene.showItemHintAtNode(_item.getID(), 0, _imgIconGift, 20)

	func setInfo(info: Event27Data.ChestData) -> void:
		if not info:
			return
		_info = info
		_item = info.getGifts()[0] if not info.getGifts().is_empty() else null
		Utility.reloadImageTexture(_imgChest, ItemUtils.getItemImage(info.getChestId()))
		setItem(_item)
		updateMilestone(info.getCurrentAccumulate())

	func setItem(item: ItemGiftData) -> void:
		if not item:
			return
		Utility.reloadImageTexture(_imgIconGift, ItemUtils.getItemImage(item.getID()))
		EventUiUtils.fitMin(_imgIconGift, 89 * 0.53, 96 * 0.53)
		_labelAmount.text = GameUtils.formatTextAmountItem(item.getID(), item.getAmount(), 4, true)
		var isBlindBox := ItemsManager.getInstance().checkItemGroup(item.getID(), ItemConstants.GROUP.BLIND_BOX)
		var glow: Control = ui("_imgGlow")
		glow.visible = isBlindBox
		if isBlindBox:
			glow.pivot_offset = glow.size * 0.5
			glow.create_tween().set_loops().tween_property(glow, "rotation_degrees", 360.0, 5).as_relative()

	func getRequireAccumulate() -> float:
		return _info.getRequiredAccumulate() if _info else 1.0

	func updatePercent() -> void:
		var req := getRequireAccumulate()
		(ui("_labelProgress") as Label).text = "%d/%d" % [int(floorf(_currentAccumulate)), int(req)]
		(ui("_progress") as Range).value = _currentAccumulate / req * 100 if req != 0 else 0.0

	func _process(_dt: float) -> void:
		if _state != State.Updating:
			return
		_currentAccumulate += _stepAccumulate
		if _currentAccumulate >= _newAccumulate:
			_currentAccumulate = _newAccumulate
			_state = State.Non
			if _rewardState == RewardState.Collect:
				collectReward()
			elif _rewardState == RewardState.End:
				endCollectReward()
		updatePercent()
		_checkHighlight()

	func _checkHighlight() -> void:
		var req := getRequireAccumulate()
		if _currentAccumulate == req - 1:
			_resetChestAction()
			_oldPos = _imgChest.position
			_oldScale = _imgChest.scale
			# spawn(jumpBy(1, 0, 10, 2), scaleBy 2.5 and back in 0.5 s), delay 1, forever
			_chestTween = _imgChest.create_tween().set_loops()
			var base: Vector2 = _oldPos
			var sc: Vector2 = _oldScale
			_chestTween.tween_method(func(k: float):
				_imgChest.position = base + Vector2(0, -10 * absf(sin(k * PI * 2))), 0.0, 1.0, 1.0)
			_chestTween.parallel().tween_property(_imgChest, "scale", sc * 2.5, 0.25)
			_chestTween.parallel().tween_property(_imgChest, "scale", sc, 0.25).set_delay(0.25)
			_chestTween.tween_interval(1)
			_glowEffect.stopHighlight()
			if _glowEffect.has_method("highlight"):  # TODO: EffectGlowRect.highlight (only highlight3 is ported)
				_glowEffect.call("highlight")
			else:
				_glowEffect.highlight3()
		elif _currentAccumulate < req - 1:
			_resetChestAction()
			_glowEffect.stopHighlight()

	func _resetChestAction() -> void:
		if _chestTween:
			_chestTween.kill()
			_chestTween = null
		if _oldPos != null:
			_imgChest.position = _oldPos
		if _oldScale != null:
			_imgChest.scale = _oldScale

	func updateMilestone(amount: float) -> void:
		_currentAccumulate = amount
		updatePercent()
		_checkHighlight()

	func toPlusChest(dChest: int = 1, delayTime: float = 1.0) -> void:
		get_tree().create_timer(delayTime).timeout.connect(func():
			if is_instance_valid(self):
				plusChest(dChest))

	func plusChest(dChest: int) -> void:
		if dChest <= 0:
			return
		var req := getRequireAccumulate()
		if _chestPlus > 0:
			_chestPlus += dChest
			_labelChestPlus.text = "+%d" % _chestPlus
			_labelChestPlus.visible = true
			return
		var newChest := _currentAccumulate + dChest
		if _state == State.Updating:
			newChest = _newAccumulate + dChest
		var surplus := 0
		var d := float(dChest)
		if newChest > req:
			surplus = int(newChest - req)
			d = req - _currentAccumulate
			if d > 0:
				_stepAccumulate = d / 15
			_newAccumulate = req
			_state = State.Updating
			d = 0
		else:
			_labelChestPlus.visible = false
			createLabelPlus(dChest)
		if d > 0:
			if _state == State.Non:
				_state = State.Updating
				_newAccumulate = _currentAccumulate + d
				_stepAccumulate = d / 15
			else:
				_newAccumulate += d
				_stepAccumulate *= 2
		if surplus > 0:
			_chestPlus = surplus
			_labelChestPlus.visible = true
			_labelChestPlus.text = "+%d" % _chestPlus

	func createLabelPlus(dChest: int) -> void:
		var label := Utility.createText("+%d" % dChest, 33)
		label.label_settings.font = Utility.getNumberFont()
		LabelStyle.setTextColor(label, Color8(255, 255, 255))
		LabelStyle.enableOutline(label, Color8(67, 15, 15), 2)
		_imgChest.get_parent().add_child(label)
		label.pivot_offset = label.get_minimum_size() * 0.5
		label.position = _imgChest.position + _imgChest.pivot_offset - label.pivot_offset + Vector2(0, 10)
		var t := label.create_tween()
		t.tween_property(label, "position:y", label.position.y - 20, 0.4)
		t.parallel().tween_property(label, "scale", Vector2(1.2, 1.2), 0.4)
		t.tween_interval(0.65)
		t.tween_callback(label.queue_free)

	func spentChest() -> void:
		var req := getRequireAccumulate()
		_state = State.Updating
		if _chestPlus >= req:
			_chestPlus -= int(req)
			_currentAccumulate = 0
			_newAccumulate = req
			_stepAccumulate = _newAccumulate / 50
			_rewardState = RewardState.Collect
		else:
			_newAccumulate = _chestPlus
			_chestPlus = 0
			_currentAccumulate = 0
			_stepAccumulate = _newAccumulate / 30
			_rewardState = RewardState.End
		_labelChestPlus.text = "+%d" % _chestPlus
		if _chestPlus <= 0:
			_labelChestPlus.visible = false
			updatePercent()

	func beginCollectReward() -> void:
		_rewards = []
		_rewardState = RewardState.Collect
		collectReward()

	## the chest's gift (light + icon + amount) jumps out to the reward row under the chest
	func collectReward() -> void:
		var scene = Event27Manager.getInstance().getScene()
		if not scene or not _item:
			return
		Sound.playSoundEffect(SoundEffects.penalty_collect_gift)
		var widget := Control.new()
		widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
		widget.size = Vector2(130, 130)
		widget.pivot_offset = widget.size * 0.5
		widget.set_meta(&"itemAttach", {"itemId": _item.getID(), "amount": _item.getAmount()})
		scene.add_child(widget)
		EventUiUtils.setLocalZOrder(widget, 1)
		var from := GameUtils.toLocal(scene, GameUtils.getWorldPosition(_imgIconGift)) - widget.pivot_offset
		widget.position = from
		var light := TextureRect.new()
		light.texture = ResMgr.getTexture("wheel_eff_congrate2.png")
		light.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if light.texture:
			light.size = light.texture.get_size()
		light.pivot_offset = light.size * 0.5
		light.position = widget.size * 0.5 - light.pivot_offset
		light.scale = Vector2(0.45, 0.45)
		widget.add_child(light)
		light.create_tween().set_loops().tween_property(light, "rotation_degrees", 360.0, 12).as_relative()
		var img := _imgIconGift.duplicate() as Control
		_imgIconGift.visible = false
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.set_anchors_preset(Control.PRESET_TOP_LEFT)
		img.position = widget.size * 0.5 - img.pivot_offset
		widget.add_child(img)
		var txt := _labelAmount.duplicate() as Label
		_labelAmount.visible = false
		txt.label_settings = txt.label_settings.duplicate() if txt.label_settings else LabelSettings.new()
		LabelStyle.enableOutline(txt, Color8(93, 8, 8), 2)
		txt.set_anchors_preset(Control.PRESET_TOP_LEFT)
		txt.position = Vector2(widget.size.x * 0.5 - txt.size.x * 0.5, widget.size.y * 0.5 + 30 - txt.size.y * 0.5)
		widget.add_child(txt)
		var posReward: Control = ui("_posReward")
		var toWorld := GameUtils.getWorldPosition(posReward) + Vector2(_rewards.size() * 35, 0)
		var to := GameUtils.toLocal(scene, toWorld) - widget.pivot_offset
		var t := widget.create_tween()
		t.tween_method(func(k: float):  # cc.jumpTo(0.35, posto, 50, 1)
			widget.position = from.lerp(to, k) + Vector2(0, -50 * 4 * k * (1 - k)), 0.0, 1.0, 0.35)
		_rewards.append(widget)
		get_tree().create_timer(0.35).timeout.connect(func():
			if is_instance_valid(self):
				effectChangeMilestone())

	func endCollectReward() -> void:
		_rewardState = RewardState.Non
		var scene = Event27Manager.getInstance().getScene()
		if scene:
			scene.checkCollectRewards()

	func effectChangeMilestone() -> void:
		_imgIconGift.visible = true
		var s: Vector2 = _imgIconGift.scale
		_imgIconGift.scale = Vector2.ZERO
		_imgIconGift.create_tween().tween_property(_imgIconGift, "scale", s, 0.3)
		_labelAmount.visible = true
		var ls: Vector2 = _labelAmount.scale
		_labelAmount.scale = Vector2(0.1, 0.1)
		_labelAmount.create_tween().tween_property(_labelAmount, "scale", ls, 0.3)
		_labelAmount.text = MeowUtils.formatNumber(_item.getAmount(), 4, true)
		_currentAccumulate = 0
		_state = State.Non
		if _chestPlus > 0:
			spentChest()
		else:
			updatePercent()
			_checkHighlight()
			endCollectReward()

	func getListItems() -> Array: return _rewards

	func removeItems() -> void:
		for r in _rewards:
			if is_instance_valid(r):
				r.queue_free()
		_rewards = []

	func clearItemsData() -> void: _rewards = []
	func getPosChest() -> Vector2: return GameUtils.getWorldPosition(_imgChest)

	## setWidth: the list row takes the list width, the container stays centred at its bottom
	func setWidth(w: float) -> void:
		_width = w

	func getChestId() -> int: return _info.getChestId() if _info else -1
	func getItemId() -> int: return _item.getID() if _item else 0
	func getItemAmount() -> float: return _item.getAmount() if _item else 0.0
	func inCollect() -> bool: return _rewardState != RewardState.Non

	func haveReward() -> bool:
		if _rewardState != RewardState.Non:
			return false
		return _currentAccumulate >= getRequireAccumulate()

	func setChest(accumulate: float) -> void:
		_currentAccumulate = fmod(_currentAccumulate + accumulate, getRequireAccumulate())
		updatePercent()
		_checkHighlight()

	func _onBlindBoxInfoUpdate() -> void:
		if ItemsManager.getInstance().checkItemGroup(getItemId(), ItemConstants.GROUP.BLIND_BOX):
			Utility.reloadImageTexture(_imgIconGift, ItemUtils.getItemImage(getItemId()))


# ──────────────────────── Event27GrandPrize ────────────────────────

class GrandPrize extends EventGrandPrizeWidget:
	static func adoptFrom(placeholder: Control) -> GrandPrize:
		var g := GrandPrize.new()
		EventUiUtils.adopt(g, placeholder)
		g._bindChildren()
		g._tokenID = ItemConstants.ITEM_ID.EVENT_27_SUB_TOKEN
		return g

	## (JS returns Event22Module's popup here)
	func getPopup() -> Node:
		return Event22Module.getInstance().getPopup()

	func formatItem(item: ItemCell, size = null, index: int = 0) -> void:
		if index == 3:
			size = Vector2(110, 110)
		EventRewardUtils.formatItemCell(item, size)
		item.setAmountY(25)
		LabelStyle.setFontSize(item._txtAmount, 22)
		LabelStyle.setTextColor(item._txtAmount, Color("#FFFF00"))
		LabelStyle.enableOutline(item._txtAmount, Color("#5D0808"), 2)
		LabelStyle.enableShadow(item._txtAmount, Color("#5D0808"), Vector2.ZERO)

	func animEarnScore(score: float) -> void:
		var scene = Event27Manager.getInstance().getScene()
		if scene:
			GameUtils.animEarnItem(ItemConstants.ITEM_ID.EVENT_27_SUB_TOKEN, score, scene,
				GameUtils.toNodeSpace(scene, GameUtils.getWorldPosition(_imgToken)), 0, 1000, 0, false)

	func getMaxColumn() -> int:
		return 100

	func formatDropItem(item: ItemCell) -> void:
		GrandPrize.formatDropItemCell(item, Vector2(60, 60))

	static func formatDropItemCell(item: ItemCell, size: Vector2 = Vector2(50, 50)) -> void:
		if not item:
			return
		item.setAlignVerticalCenter()
		item._imgItem.scale = Vector2.ONE
		var cs := item.getImgItemSize()
		var s: float = minf(size.x / cs.x, size.y / cs.y)
		item._imgItem.scale = Vector2(s, s)
		LabelStyle.enableOutline(item._txtAmount, Color("#5A0667"), 2)
		LabelStyle.enableShadow(item._txtAmount, Color("#5A0667"), Vector2(1, -1))

	func _onItemTouched(sender: Control, _type: int) -> void:
		var scene = Event27Manager.getInstance().getScene()
		if scene and sender is ItemCell:
			scene.showItemHintAtNode((sender as ItemCell).getID(), 0, (sender as ItemCell).getImgItem(), 20)

	func _onShowInfo() -> void:
		var scene = Event27Manager.getInstance().getScene()
		if scene:
			scene.showMilestonesPopup()

	func setVisibleBtnMilestoneInfo(v: bool) -> void:
		if _panelInfo:
			_panelInfo.visible = v


# ──────────────────────── Event27ButtonTurn ────────────────────────

class ButtonTurn extends BaseNode:
	var _value := 0
	var _layoutTurn: Control

	static func create() -> ButtonTurn:
		var b := ButtonTurn.new()
		Event27Views._build(b, "Event27BtnTurn")
		b._layoutTurn = b.ui("_layoutTurn")
		GameUtils.initPressableWidget(b._layoutTurn, b._onLayoutTurnPressed)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return b

	func getContainer() -> Control: return _layoutTurn

	func setValue(v: int) -> void:
		_value = v
		(ui("_txtTurn") as Label).text = str(v)
		Event27Views.layoutCenter([ui("_txtTurn"), ui("_imgToken")], 5, _layoutTurn.size.x * 0.5)

	func _onLayoutTurnPressed() -> void:
		Event27Manager.getInstance().getNetwork().sendTurnRequest(_value)

	func enable(b: bool) -> void:
		_layoutTurn.mouse_filter = Control.MOUSE_FILTER_STOP if b else Control.MOUSE_FILTER_IGNORE
		GameUtils.setGrayScaleEnabled(ui("_imgTurn"), not b)


## meow.utils.layoutCenter(uis, dx, x): side by side, centred on x (anchor 0.5)
static func layoutCenter(uis: Array, dx: float, x: float) -> void:
	var width := (uis.size() - 1) * dx
	for u in uis:
		width += Event28Widgets.cocosWidth(u)
	var bx := x - width * 0.5
	for u in uis:
		var w := Event28Widgets.cocosWidth(u)
		EventUiUtils.setX(u, bx + w * 0.5)
		bx += w + dx


# ──────────────────────── Event27QuickAnimLayer (galaxy / samurai) ────────────────────────

class QuickAnimLayer extends PopupBehavior:
	var _spine: EventSpine = null

	## the callback runs when the layer hides
	static func showPopup(callback: Callable) -> QuickAnimLayer:
		var parent := PopupManager.getParentForPopup()
		if parent == null or parent.get_node_or_null("Event27QuickAnimLayer"):
			return null
		var popup := QuickAnimLayer.new()
		popup.name = "Event27QuickAnimLayer"
		popup.setHideCallback(callback)
		parent.add_child(popup)
		popup.show_popup()
		return popup

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var samurai := Event27Views._theme() == Event27Data.THEME.Samurai
		_spine = EventSpine.create(Res.spine_event27_samurai if samurai else Res.spine_event27_ufo, "idle", true)
		_spine.visible = false
		if samurai:
			_spine.scale = Vector2(0.65, 0.65)
		else:
			_spine.setCompleteListener(func(n):
				if n == "" or n == "suck":
					_spine.setAnimation(0, "idle", true))
		add_child(_spine)

	func show_popup() -> void:
		visible = true
		modulate.a = 0
		var t := create_tween()
		t.tween_property(self, "modulate:a", 1.0, 0.3)
		t.tween_callback(play)

	func play() -> void:
		var samurai := Event27Views._theme() == Event27Data.THEME.Samurai
		var moveTime := 0.4
		var scene = Event27Manager.getInstance().getScene()
		var character: Node = scene.getCharacter() if scene else null
		var win := GameUtils.getWinSize(self)
		var pos := Vector2(win.x * 0.5, win.y * (0.4 if samurai else 0.5))  # Cocos world
		if character and scene:
			scene.highLight([scene._pnlBubbles, character])
			var pnl: Control = scene._pnlBubbles
			pos = GameUtils.getWorldPosition(pnl) + Vector2(pnl.size.x * 0.5, -pnl.size.y * 0.2)
			var parent: Control = character.get_parent()
			var start := EventUiUtils.getPos(character)
			var to := GameUtils.toNodeSpace(parent, pos)
			var c := Event27Views.arcControls(start, to, 1.5)
			var t: Tween = character.create_tween()
			t.tween_method(func(k: float):  # bezierTo + easeInOut(2)
				var e := 2 * k * k if k < 0.5 else 1 - pow(-2 * k + 2, 2) / 2
				EventUiUtils.setPos(character, Event27Views.bezier(start, c[0], c[1], to, e)), 0.0, 1.0, moveTime)
			var endScale := Vector2(0.65, 0.65) if samurai else Vector2(2, 2)
			t.parallel().tween_property(character, "scale", endScale, moveTime)
			if samurai and character._spine:
				character._spine.create_tween().tween_property(character._spine, "scale", Vector2.ONE, moveTime)
		_spine.position = GameUtils.toLocal(self, pos)
		var s := create_tween()
		s.tween_interval(moveTime + 0.2)
		s.tween_callback(func():
			_spine.visible = true
			var st := _spine.getSprite().get_animation_state()
			if samurai:
				_spine.scale = Vector2(0.65, 0.65)
				st.set_time_scale(7)
				_spine.setAnimation(0, "atk", false)
				for i in 12:
					_spine.addAnimation(0, ["atk", "atk2", "atk3"][randi_range(0, 2)], false, 0)
				_spine.addAnimation(0, "idle", true, 0)
				Sound.playSoundEffect(SoundEffects.event27_samurai_hit_multiple)
			else:
				_spine.scale = Vector2(-2, 2)
				st.set_time_scale(0.7)
				_spine.setAnimation(0, "suck", false)
				Sound.playSoundEffect(SoundEffects.event27_ufo)
			if character:
				character.visible = false
			if scene:
				scene.shake())
		s.tween_interval(2.3 if samurai else 0.15)
		s.tween_callback(func():
			if samurai:
				_spine.getSprite().get_animation_state().set_time_scale(1)
			if scene:
				for b in scene.getBubbles():
					b.sucked(pos + Vector2(-40, 0)))
		s.tween_interval(3)
		s.tween_callback(func():
			hide_popup()
			if samurai and character and character._spine:
				character._spine.scale = Vector2(0.35, 0.35))
		if scene:
			var bubble = scene.getCurrentBubble()
			if bubble:
				bubble.show_bubble()

	func hide_popup() -> void:
		super()
		var scene = Event27Manager.getInstance().getScene()
		if scene:
			scene.unHighLight()
			scene._syncDataWhenQuickTurn()


# ──────────────────────── Event27TutorialPopup ────────────────────────

class TutorialPopup extends PopupBehavior:
	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Event27Manager.getInstance().layout("Event27Tutorial"))
		_initBgr()
		var m := Event27Manager.getInstance()
		var tokenName := Localization.text(m.getTokenNameKey())
		var step1 := Localization.text("TXT_SHOOT_PAY_COLLECT_ITEM").replace("{ITEM_NAME}", tokenName)
		var step2 := Localization.text("TXT_USE_ITEM_TO_PLAY").replace("{ITEM_NAME}", tokenName)
		var step3 := Localization.text("TXT_EVENT_ACC_TUT").replace("{BUBBLE_NAME}", m.getSubTokenName()).replace("{CHEST_NAME}", m.getChestName())
		(ui("_txtHint") as Label).text = Localization.text("TXT_TAP_TO_CLOSE")
		var steps := [step1, step2, step3]
		var callout: Control = ui("_imgCallout01")
		for i in 3:
			var lbl: Label = ui("_txtCallout0%d" % (i + 1))
			lbl.text = "%d. %s" % [i + 1, steps[i]]  # TEXT_CONSTANT.getStepText
			TextUtils.fitTextWidth(lbl, callout.size.x * 0.96)  # smallerText(width, height)
		Utility.reloadImageTexture(ui("_imgTitle"), "text_guide.png")

	func _ready() -> void:
		super()
		ActionUtils.fadeIdle(ui("_txtHint"))


# ──────────────────────── Event27MilestonePopup (+ widgets) ────────────────────────

class MilestonePopup extends EventMilestonePopup:
	func _getCCSFile() -> String:
		return Event27Manager.getInstance().layout("Event27MilestonePopup")

	func _initEventMilestoneData() -> void:
		_data = Event27Manager.getInstance().getData().getGrandPrize()

	func _initMilestoneSize() -> void:
		_milestoneSize = Vector2(400, 180)  # Event27MilestoneWidget.SIZE

	func _createMilestoneWidget() -> EventMilestoneWidget:
		var w := MilestoneWidget.new()
		w.syncAllChild(Event27Manager.getInstance().layout("Event27MilestoneWidget"))
		w.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(w._rootNode)
		w._bindWidget()
		return w

	func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
		var w := MilestoneWidget.new()
		EventUiUtils.adopt(w, placeholder)
		w._bindFinal()
		return w

	## samurai: the current token badge on top, the list 155 px shorter
	func _fitScrollHeight() -> void:
		super()
		if Event27Views._theme() == Event27Data.THEME.Samurai:
			EventUiUtils.setLocalZOrder(_imgCurrentToken, 1)
			UIUtils.setCocosHeight(_scrollView, _scrollView.size.y - 155)


class MilestoneWidget extends EventMilestoneWidget:
	func _onItemTouched() -> void:
		var scene = Event27Manager.getInstance().getScene()
		if not scene:
			return
		var pm = scene.getMilestonesPopup()
		if is_instance_valid(pm) and _info and _info.getGifts().size() > 0:
			pm.showItemHintAtNode(_info.getGifts()[0].getID(), ui("_imgItem"), 50)


# ──────────────────────── Event27RewardLayer ────────────────────────

class RewardLayer extends InboxRewardLayer:
	const LAYER_NAME := "Event27RewardLayer"

	func getDelegate() -> Object:
		return Event27Manager.getInstance().getScene()

	static func showLayer(items: Array, layerDelegate: Object = null, callback: Callable = Callable()) -> InboxRewardLayer:
		if items.is_empty():
			if callback.is_valid():
				callback.call()
			return null
		var parent := PopupManager.getParentForPopup()
		if parent == null or parent.get_node_or_null(LAYER_NAME):
			return null
		var popup := RewardLayer.new()
		popup.setItems(items)
		popup.setCallback(callback)
		popup.setDelegate(layerDelegate)
		popup.name = LAYER_NAME
		parent.add_child(popup)
		EventUiUtils.setLocalZOrder(popup, 10)
		popup.show_layer()
		return popup


# ──────────────────────── Event27Icon (lobby) ────────────────────────

class Icon extends EventItem:
	func _init() -> void:
		super()
		_id = EID.EVENT_27

	func getBtnFileName() -> String:
		return Event27Manager.getInstance().getIconFile()

	func onBtnClicked(_sender = null) -> void:
		Event27Manager.getInstance().getNetwork().sendEnterRequest()

	func adjust() -> void:
		var x := size.x * 0.55 + _btn.size.x * _btn.scale.x * 0.35
		var y := size.y * 0.5 + _btn.size.y * _btn.scale.y * 0.34
		if Event27Manager.getInstance().theme() == Event27Data.THEME.Galaxy:
			_place(_btn, size.x * 0.5, size.y * 0.5)
			x = size.x * 0.5 + _btn.size.x * _btn.scale.x * 0.3
			y = size.y * 0.5 + _btn.size.y * _btn.scale.y * 0.3
		else:
			_place(_btn, size.x * 0.6, size.y * 0.5)
		_place(_reddot, x, y)

	func getDefaultSize() -> Vector2:
		return Vector2(99, 99)

	func _onEarnToken() -> void:
		setRedDotVisible(Event27Manager.getInstance().getData().hasReddot())
