## Event35Milestones — the milestone rows of the Event35 tower:
## - MilestoneWidget: view/Event35MilestoneWidget.js (layout Ccs.Event35MilestoneWidget): 1..3 pedestals, the lock /
##   claimed / ready glow states, the NPC glow, the buff background fx, the chest open fx + gifts bursting out of the
##   chest, the buff count-up of the gift amounts
## - FinalWidget: view/Event35MilestoneFinalWidget.js (layout Ccs.Event35MilestoneFinalWidget): the jackpot
## Zero-size nodes, origin = the centre of _layout (UIUtils.setContainer).
class_name Event35Milestones
extends RefCounted

## AnimationUtils count-up + label pop shared by both widgets
const BUFF_AMOUNT_STAGGER := 0.04
const BUFF_AMOUNT_POP_DURATION := 0.12
const BUFF_AMOUNT_SETTLE_DURATION := 0.16
const BUFF_AMOUNT_POP_SCALE := 1.35
const BUFF_AMOUNT_COUNT_DURATION := 0.45
const BUFF_AMOUNT_COUNT_TAIL := BUFF_AMOUNT_COUNT_DURATION - BUFF_AMOUNT_POP_DURATION - BUFF_AMOUNT_SETTLE_DURATION


static func _pressable(node: Control, cb: Callable) -> void:
	# initPressableWidgetWithoutScale
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	node.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed \
				and Rect2(Vector2.ZERO, node.size).has_point(e.position):
			Sound.playSoundEffect(SoundEffects.button_click)
			cb.call())


## the boost pulse of one amount label (pop then settle), then onSettle
static func _pulse(label: Control, index: int, generation: int, owner: Object, onStart: Callable, onSettle: Callable) -> Tween:
	var s := label.scale
	label.set_meta(&"_boostScale", s)
	label.pivot_offset = label.size * 0.5 if label.pivot_offset == Vector2.ZERO else label.pivot_offset
	var t := label.create_tween()
	t.tween_interval(index * BUFF_AMOUNT_STAGGER)
	t.tween_callback(func():
		if generation == owner._rewardBoostPulseGeneration:
			onStart.call())
	t.tween_property(label, "scale", s * BUFF_AMOUNT_POP_SCALE, BUFF_AMOUNT_POP_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "scale", s, BUFF_AMOUNT_SETTLE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_interval(BUFF_AMOUNT_COUNT_TAIL)
	t.tween_callback(func():
		if generation == owner._rewardBoostPulseGeneration:
			onSettle.call())
	label.set_meta(&"_pulseTween", t)
	return t


static func _killPulse(label: Node) -> void:
	var t = (label.get_meta(&"_pulseTween") if label.has_meta(&"_pulseTween") else null)
	if t and t.is_valid():
		t.kill()


# ──────────────────────── Event35MilestoneWidget ────────────────────────

class MilestoneWidget extends BaseNode:
	const GIFT_DROP_DURATION := 0.36
	const GIFT_DROP_FADE_DURATION := 0.08
	const GIFT_DROP_STAGGER := 0.04
	const GIFT_DROP_HEIGHT := 58.0
	const GIFT_DROP_START_SCALE := 0.975
	const GIFT_DROP_POP_SCALE := 1.8
	const GIFT_DROP_LANDED_SCALE := 1.35
	const GIFT_DROP_SIDE_X := 72.0
	const GIFT_DROP_SIDE_Y := -125.0
	const GIFT_DROP_ITEM_GAP_Y := 48.0
	const GIFT_DROP_HOLD_DURATION := 0.18
	const GIFT_DROP_FADE_OUT_DURATION := 0.12
	const GIFT_DROP_Z_ORDER := 20
	const GLOW_FADE_DURATION := 1.2
	const GLOW_OPACITY_MIN := 90
	const GLOW_OPACITY_MAX := 255
	const CHEST_FX_ANIM := "open_chest"
	const CHEST_FX_Z_ORDER := 15
	const CHEST_FX_SCALE := 0.5
	## the lid pops at ~0.3 s of the 1.5 s fx: the chest opens and the gifts burst there
	const CHEST_FX_OPEN_AT := 0.3
	const CHEST_FX_TIMEOUT := 1.7
	const BUFF_FX_ANIM_INIT := "init"
	const BUFF_FX_ANIM_IDLE := "idle"
	const BUFF_FX_SCALE := 1.25
	const SIZE := Vector2(771, 324)

	var _info: Event35Data.MilestoneInfo = null
	var _index := 0
	var _pedestalSpacingRatio := 0.0
	var _chestFxFinish: Callable = Callable()
	var _buffFx: EventSpine = null
	var _readyGlowOn := false
	var _readyGlowTween: Tween = null
	var _npcGlowIdx := -1
	var _giftScatterNodes: Array = []
	var _giftScatterGeneration := 0
	var _rewardBoostPulseNodes: Array = []
	var _rewardBoostCountNodes: Array = []
	var _rewardBoostPulseGeneration := 0
	var _pendingRewardBoostPct = null
	var _onClickCallback: Callable = Callable()
	var _pedestals: Array = []  # Event35Widgets.PedestalWidget[3]
	var _layout: Control
	var _imgMilestone: Control
	var _imgGlow: Control
	var _nodeGlow: Control
	var _imgBlack: Control
	var _imgLock: Control
	var _imgCheck: Control
	var _txtClaimed: Control
	var _imgFlag: Control
	var _nodeSpineBuff: Control
	var _imgBuff: Control
	var _txtBuff: Label
	var _txtIndex: Label
	var _txtAccumulateToken: Label

	static func create() -> MilestoneWidget:
		var w := MilestoneWidget.new()
		Event35Widgets._zeroSize(w, Ccs.Event35MilestoneWidget)
		w._bind()
		return w

	func _bind() -> void:
		_layout = ui("_layout")
		_imgMilestone = ui("_imgMilestone")
		_imgGlow = ui("_imgGlow")
		_nodeGlow = ui("_nodeGlow")
		_imgBlack = ui("_imgBlack")
		_imgLock = ui("_imgLock")
		_imgCheck = ui("_imgCheck")
		_txtClaimed = ui("_txtClaimed")
		_imgFlag = ui("_imgFlag")
		_nodeSpineBuff = ui("_nodeSpineBuff")
		_imgBuff = ui("_imgBuff")
		_txtBuff = ui("_txtBuff")
		_txtIndex = ui("_txtIndex")
		_txtAccumulateToken = ui("_txtAccumulateToken")
		for i in 3:
			_pedestals.append(Event35Widgets.PedestalWidget.adoptFrom(_imgMilestone.get_node("_pedestal%d" % i)))
		_readyGlowOn = false
		_imgGlow.visible = false
		_npcGlowIdx = -1
		_nodeGlow.visible = false
		Event35Milestones._pressable(_layout, _onLayoutClicked)

	func getContentSize() -> Vector2: return SIZE
	func setOnClickCallback(callback: Callable) -> void: _onClickCallback = callback

	func _onLayoutClicked() -> void:
		if _onClickCallback.is_valid():
			_onClickCallback.call(self)

	func setInfo(info: Event35Data.MilestoneInfo) -> void:
		_info = info
		_refresh()

	func getInfo() -> Event35Data.MilestoneInfo: return _info

	func setIndex(idx: int) -> void:
		_index = idx
		_refreshIndex()

	func getIndex() -> int: return _index
	func getMilestoneId() -> int: return _info.getID() if _info else -1
	func getMilestoneToken() -> float: return _info.getAccumulateToken() if _info else 0.0

	func getPedestal(idx: int) -> Event35Widgets.PedestalWidget:
		return _pedestals[idx] if idx >= 0 and idx < _pedestals.size() else null

	## the next milestone buff multiplies the preview amounts of every pedestal
	func setRewardBoostPercent(pct: float) -> void:
		if _isRewardBoostPlaying():
			_pendingRewardBoostPct = pct
			return
		for p in _pedestals:
			p.setRewardBoostPercent(pct)

	func _isRewardBoostPlaying() -> bool:
		return not _rewardBoostPulseNodes.is_empty()

	func _applyPendingRewardBoost() -> void:
		if _pendingRewardBoostPct == null:
			return
		var pct: float = _pendingRewardBoostPct
		_pendingRewardBoostPct = null
		setRewardBoostPercent(pct)

	## the gift amounts count up to the boosted ones with a pop; the buff is applied to the pedestals at the end
	func playRewardBoostUpdate(pct: float, onDone: Callable = Callable()) -> void:
		finishRewardBoostUpdate(true)
		_pendingRewardBoostPct = pct
		var targets := []
		for p in _pedestals:
			for item in p.getItemWidgets():
				if not is_instance_valid(item):
					continue
				var label: Control = item.getTxtAmount()
				if not is_instance_valid(label) or not label.visible:
					continue
				var from: float = item.getAmount()
				targets.append({"item": item, "label": label, "from": from, "to": item.getBoostedAmount(pct)})
		if targets.is_empty():
			_applyPendingRewardBoost()
			if onDone.is_valid():
				onDone.call()
			return
		_rewardBoostPulseGeneration += 1
		var generation := _rewardBoostPulseGeneration
		var completed := [0]
		_rewardBoostPulseNodes = []
		_rewardBoostCountNodes = []
		for index in targets.size():
			var target: Dictionary = targets[index]
			_rewardBoostPulseNodes.append(target.label)
			Event35Milestones._pulse(target.label, index, generation, self,
				func(): _startAmountCountUp(target, generation),
				func():
					_settleAmountCountUp(target)
					completed[0] += 1
					if completed[0] != targets.size():
						return
					_rewardBoostPulseNodes = []
					_rewardBoostCountNodes = []
					_applyPendingRewardBoost()
					if onDone.is_valid():
						onDone.call())

	func _startAmountCountUp(target: Dictionary, generation: int) -> void:
		if target.to <= target.from or not is_instance_valid(target.item):
			return
		_rewardBoostCountNodes.append(target.item)
		var item = target.item
		item.countTween = Event35Widgets.updateValue(item, target.from, target.to, Event35Milestones.BUFF_AMOUNT_COUNT_DURATION,
			func(v: float):
				if generation == _rewardBoostPulseGeneration and is_instance_valid(item):
					item.setAmount(floorf(v)))

	func _settleAmountCountUp(target: Dictionary) -> void:
		if not is_instance_valid(target.item):
			return
		if target.item.countTween and target.item.countTween.is_valid():
			target.item.countTween.kill()
		if target.to > target.from:
			target.item.setAmount(target.to)

	## cancels / settles the amount effect (the old callback does not run)
	func finishRewardBoostUpdate(instant: bool) -> void:
		_rewardBoostPulseGeneration += 1
		for node in _rewardBoostPulseNodes:
			if not is_instance_valid(node):
				continue
			Event35Milestones._killPulse(node)
			if instant and node.has_meta(&"_boostScale"):
				node.scale = node.get_meta(&"_boostScale")
		for item in _rewardBoostCountNodes:
			if is_instance_valid(item) and item.countTween and item.countTween.is_valid():
				item.countTween.kill()
		_rewardBoostPulseNodes = []
		_rewardBoostCountNodes = []
		_applyPendingRewardBoost()

	func _refresh() -> void:
		if not _info:
			return
		_refreshPedestals()
		_refreshThreshold()
		_refreshState()
		_refreshIndex()

	func _refreshIndex() -> void:
		_txtIndex.text = Localization.text("txt_event35_milestone_index").replace("%s", str(_index + 1))

	func _refreshPedestals() -> void:
		var pedestals := _info.getPedestals()
		var landedIdx := _info.getLandedPedestalIdx()
		for i in 3:
			var widget := getPedestal(i)
			var chest: Event35Data.ChestInfo = pedestals[i] if i < pedestals.size() else null
			if not chest:
				widget.visible = false
				continue
			widget.setChest(chest)
			widget.setMilestoneClaimed(_info.isClaimed())
			# only the pedestal the NPC landed on opens; the others stay closed and dimmed
			widget.setOpened(landedIdx >= 0 and i == landedIdx)
			widget.setDimmed(landedIdx >= 0 and i != landedIdx)
		_recenterPedestals(pedestals.size())

	## the pedestals centred by count (1..3), the y kept
	func _recenterPedestals(visibleCount: int) -> void:
		var width := _imgMilestone.size.x
		var c := width * 0.5
		var s := width * _getPedestalSpacingRatio()
		if visibleCount <= 1:
			EventUiUtils.setX(_pedestals[0], c)
		elif visibleCount == 2:
			EventUiUtils.setX(_pedestals[0], c - s * 0.5)
			EventUiUtils.setX(_pedestals[1], c + s * 0.5)
		else:
			EventUiUtils.setX(_pedestals[0], c - s)
			EventUiUtils.setX(_pedestals[1], c)
			EventUiUtils.setX(_pedestals[2], c + s)
		_applyNPCGlow()

	## _nodeGlow marks the pedestal the NPC stands on (-1: not in this milestone)
	func setNPCGlowAt(pedestalIdx: int) -> void:
		_npcGlowIdx = pedestalIdx if pedestalIdx >= 0 else -1
		_applyNPCGlow()

	func _applyNPCGlow() -> void:
		var pedestal := getPedestal(_npcGlowIdx) if _npcGlowIdx >= 0 else null
		var show := pedestal != null and pedestal.visible
		_nodeGlow.visible = show
		if show:
			EventUiUtils.setX(_nodeGlow, EventUiUtils.getPos(pedestal).x)

	## the spacing authored in the layout, as a ratio of the milestone width
	func _getPedestalSpacingRatio() -> float:
		if _pedestalSpacingRatio > 0:
			return _pedestalSpacingRatio
		var width := _imgMilestone.size.x
		if width <= 0:
			return 0
		var ratios := []
		for p in _pedestals:
			ratios.append(EventUiUtils.getPos(p).x / width)
		var total := 0.0
		for j in range(1, ratios.size()):
			total += absf(ratios[j] - ratios[j - 1])
		if ratios.size() > 1:
			_pedestalSpacingRatio = total / (ratios.size() - 1)
		return _pedestalSpacingRatio

	func _refreshThreshold() -> void:
		_txtAccumulateToken.text = str(int(_info.getAccumulateToken()))

	## locked for the player = not enough torches (the state only blocks the jump: a far milestone with enough
	## torches is still BLOCKED)
	func _isLockedByToken() -> bool:
		if not _info or _info.isJumped():
			return false
		return _info.getAccumulateToken() > Event35Manager.getInstance().getData().getToken()

	func _refreshState() -> void:
		var isBlock := _isLockedByToken()
		var isJumped := _info.isJumped()
		_imgLock.visible = isBlock
		_imgCheck.visible = isJumped
		_txtClaimed.visible = isJumped
		_imgBlack.visible = isBlock
		_syncReadyGlow(not isBlock and not isJumped)

	## _imgGlow fading loop while the milestone can be jumped (only when the state changes)
	func _syncReadyGlow(on: bool) -> void:
		if on == _readyGlowOn:
			return
		_readyGlowOn = on
		if _readyGlowTween and _readyGlowTween.is_valid():
			_readyGlowTween.kill()
		_imgGlow.visible = on
		if not on:
			return
		_imgGlow.modulate.a = GLOW_OPACITY_MAX / 255.0
		_readyGlowTween = _imgGlow.create_tween().set_loops()
		_readyGlowTween.tween_property(_imgGlow, "modulate:a", GLOW_OPACITY_MIN / 255.0, GLOW_FADE_DURATION) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_readyGlowTween.tween_property(_imgGlow, "modulate:a", GLOW_OPACITY_MAX / 255.0, GLOW_FADE_DURATION) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	## the "standing here" flag
	func setFlagVisible(v: bool) -> void:
		_imgFlag.visible = v

	## the chest fx bursts, at the lid pop the chest opens and the gifts burst (opts: {instant, onScatterReady})
	func playReveal(pedestalIdx: int, opts: Dictionary = {}) -> void:
		var onRevealed: Callable = opts.get("onScatterReady", Callable())
		var ready := func():
			if onRevealed.is_valid():
				onRevealed.call()
		if not _info:
			ready.call()
			return
		var widget := getPedestal(pedestalIdx)
		if not widget:
			_refresh()
			ready.call()
			return
		if opts.get("instant", false):
			cancelGiftScatter()
			widget.setOpened(true)
			_refresh()
			ready.call()
			return
		_playChestOpenFx(widget, func(): _applyReveal(widget, ready))

	## skip: the chest fx ends now
	func finishChestFx() -> void:
		if _chestFxFinish.is_valid():
			_chestFxFinish.call()

	## the background glow of the buffed milestone; playInit: "init" then "idle" (else straight "idle")
	func setBuffFxActive(active: bool, playInit: bool = false) -> void:
		if not active:
			if is_instance_valid(_buffFx):
				_buffFx.queue_free()
			_buffFx = null
			return
		if not is_instance_valid(_buffFx):
			_buffFx = EventSpine.attach(_nodeSpineBuff, Res.spine_event35_buff_bg_atlas)
			_buffFx.scale = Vector2(BUFF_FX_SCALE, BUFF_FX_SCALE)
		elif not playInit:
			return
		if playInit:
			_buffFx.setAnimation(0, BUFF_FX_ANIM_INIT, false)
			_buffFx.addAnimation(0, BUFF_FX_ANIM_IDLE, true, 0)
		else:
			_buffFx.setAnimation(0, BUFF_FX_ANIM_IDLE, true)

	## the opened chest texture, the gifts burst, a flash
	func _applyReveal(widget: Event35Widgets.PedestalWidget, onScatterReady: Callable) -> void:
		widget.setOpened(true)
		_playGiftBurst(widget, onScatterReady)
		var t := create_tween()
		t.tween_property(self, "modulate", Color8(255, 255, 200), 0.15)
		t.tween_property(self, "modulate", Color.WHITE, 0.15)
		t.tween_interval(0.2)
		t.tween_callback(_refresh)

	## the open chest spine at the chest; at CHEST_FX_OPEN_AT the chest opens (no wait for the whole fx)
	func _playChestOpenFx(widget: Event35Widgets.PedestalWidget, onDone: Callable) -> void:
		var chest := widget.getChestNode()
		var spine := EventSpine.create(Res.spine_event35_open_chest_atlas) if chest else null
		if not spine or not spine.getSprite():
			onDone.call()
			return
		add_child(spine)
		spine.position = GameUtils.toLocal(self, GameUtils.getWorldPosition(chest))
		spine.scale = Vector2(CHEST_FX_SCALE, CHEST_FX_SCALE)
		EventUiUtils.setLocalZOrder(spine, CHEST_FX_Z_ORDER)
		var spineRef: WeakRef = weakref(spine)
		var removeSpine := func():
			var sp = spineRef.get_ref()
			if sp:
				sp.visible = false
				sp.queue_free()
		spine.setCompleteListener(func(_n): removeSpine.call())
		spine.setAnimation(0, CHEST_FX_ANIM, false)
		get_tree().create_timer(CHEST_FX_TIMEOUT).timeout.connect(removeSpine)
		var isDone := [false]
		var openChest := func():
			if isDone[0]:
				return
			isDone[0] = true
			_chestFxFinish = Callable()
			onDone.call()
		_chestFxFinish = func():
			removeSpine.call()
			openChest.call()
		get_tree().create_timer(CHEST_FX_OPEN_AT).timeout.connect(func():
			if is_instance_valid(self):
				openChest.call())

	## copies of the pedestal's gifts jump out of the chest into a column beside it
	func _playGiftBurst(widget: Event35Widgets.PedestalWidget, onDone: Callable) -> void:
		cancelGiftScatter()
		if not widget:
			onDone.call()
			return
		var items: Array = widget.getItemWidgets().duplicate()
		var buffWidget := widget.getBuffWidget()
		if buffWidget:
			items.append(buffWidget)
		var chest := widget.getChestNode()
		var origin: Vector2 = GameUtils.toLocal(self, GameUtils.getWorldPosition(chest)) if chest else Vector2.ZERO
		# the burst shows the boosted amounts (as on the chest)
		var boostPct := widget.getRewardBoostPercent()
		_giftScatterGeneration += 1
		var generation := _giftScatterGeneration
		var effectItems := []
		for i in items.size():
			var effectItem := _createGiftBurstItem(items[i], items[i] == buffWidget, boostPct)
			if not effectItem:
				continue
			effectItems.append(effectItem)
			var delay: float = min(i, 3) * GIFT_DROP_STAGGER
			var yLevel := i - (items.size() - 1) * 0.5
			# Cocos offset (x, y up) -> Godot
			var target := origin + Vector2(GIFT_DROP_SIDE_X, -(GIFT_DROP_SIDE_Y + yLevel * GIFT_DROP_ITEM_GAP_Y))
			effectItem.modulate.a = 0
			effectItem.scale = Vector2.ONE * GIFT_DROP_START_SCALE
			effectItem.position = origin
			add_child(effectItem)
			EventUiUtils.setLocalZOrder(effectItem, GIFT_DROP_Z_ORDER)
			var t := effectItem.create_tween()
			t.tween_interval(delay)
			t.tween_property(effectItem, "modulate:a", 1.0, GIFT_DROP_FADE_DURATION)
			# cc.jumpTo(target, height) eased sine out
			t.parallel().tween_method(func(k: float):
				effectItem.position = origin.lerp(target, k) + Vector2(0, -GIFT_DROP_HEIGHT * 4 * k * (1 - k)),
				0.0, 1.0, GIFT_DROP_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.parallel().tween_property(effectItem, "scale", Vector2.ONE * GIFT_DROP_POP_SCALE, GIFT_DROP_DURATION * 0.45) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.chain().tween_interval(0)
			var landedNode := effectItem
			t.tween_callback(func():
				landedNode.set_meta(&"_landed", true)
				if generation != _giftScatterGeneration:
					return
				for e in effectItems:
					if not e.has_meta(&"_landed"):
						return
				onDone.call())
			var s := effectItem.create_tween()
			s.tween_interval(delay + GIFT_DROP_DURATION * 0.45)
			s.tween_property(effectItem, "scale", Vector2.ONE * GIFT_DROP_LANDED_SCALE, GIFT_DROP_DURATION * 0.55) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_giftScatterNodes = effectItems
		if effectItems.is_empty():
			onDone.call()

	## fades / removes the held gifts; onDone after the last one
	func finishGiftScatter(instant: bool, onDone: Callable = Callable()) -> void:
		var nodes := _giftScatterNodes.filter(func(n): return is_instance_valid(n))
		_giftScatterNodes = []
		_giftScatterGeneration += 1
		if nodes.is_empty():
			if onDone.is_valid():
				onDone.call()
			return
		if instant:
			for n in nodes:
				n.queue_free()
			if onDone.is_valid():
				onDone.call()
			return
		var completed := [0]
		for n in nodes:
			var t: Tween = n.create_tween()
			t.tween_interval(GIFT_DROP_HOLD_DURATION)
			t.tween_property(n, "modulate:a", 0.0, GIFT_DROP_FADE_OUT_DURATION)
			t.tween_callback(func():
				completed[0] += 1
				if completed[0] == nodes.size() and onDone.is_valid():
					onDone.call())
			t.tween_callback(n.queue_free)

	func cancelGiftScatter() -> void:
		finishGiftScatter(true)

	## an effect-only copy (the real gifts of the pedestal are not touched)
	func _createGiftBurstItem(source, isBuffWidget: bool, boostPct: float) -> Control:
		if not is_instance_valid(source) or not source.has_method("getGift"):
			return null
		var gift: ItemGiftData = source.getGift()
		if not gift:
			return null
		var effectItem
		if isBuffWidget:
			effectItem = Event35Widgets.BuffBadgeWidget.create()
			effectItem.setGift(gift)
		else:
			effectItem = Event35Widgets.ItemWidget.create35()
			effectItem.setGift(gift, boostPct)
		effectItem.setTipEnabled(false)
		effectItem.setTouchEnabled(false)
		return effectItem


# ──────────────────────── Event35MilestoneFinalWidget ────────────────────────

class FinalWidget extends BaseNode:
	const EXTRA_ITEM_SCALE := 0.8

	var _info: Event35Data.MilestoneInfo = null
	var _extraItemWidget: ItemCell = null
	var _mainGift: ItemGiftData = null
	var _extraGift: ItemGiftData = null
	var _rewardBoostPercent := 0.0
	var _rewardBoostPulseNodes: Array = []
	var _rewardBoostPulseGeneration := 0
	var _pendingRewardBoostPct = null
	var _onClickCallback: Callable = Callable()
	var _countTweens: Array = []
	var _imgItem: Control
	var _txtItemAmount: Label
	var _nodeBlinkBox: Control
	var _imgPlus: Control
	var _imgCheck: Control
	var _txtClaimed: Control
	var _txtToken: Label
	var _imgToken: Control
	var _layout: Control

	static func adoptFrom(placeholder: Control) -> FinalWidget:
		var w := FinalWidget.new()
		EventUiUtils.adopt(w, placeholder)
		w._imgItem = w.ui("_imgItem")
		w._txtItemAmount = w.ui("_txtItemAmount")
		w._nodeBlinkBox = w.ui("_nodeBlinkBox")
		w._imgPlus = w.ui("_imgPlus")
		w._imgCheck = w.ui("_imgCheck")
		w._txtClaimed = w.ui("_txtClaimed")
		w._txtToken = w.ui("_txtToken")
		w._imgToken = w.ui("_imgToken")
		w._layout = w.ui("_layout")
		# the item icon: a raw touch (no scale: the icon keeps its fitted scale)
		w._imgItem.mouse_filter = Control.MOUSE_FILTER_STOP
		w._imgItem.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
				w._onItemTouched())
		Event35Milestones._pressable(w._layout, w._onLayoutClicked)
		w._nodeBlinkBox.visible = false
		return w

	func setOnClickCallback(callback: Callable) -> void: _onClickCallback = callback

	func _onLayoutClicked() -> void:
		if _onClickCallback.is_valid():
			_onClickCallback.call(self)

	func setInfo(info: Event35Data.MilestoneInfo) -> void:
		_info = info
		_refresh()

	func getInfo() -> Event35Data.MilestoneInfo: return _info
	func getMilestoneId() -> int: return _info.getID() if _info else -1

	func _refresh() -> void:
		if not _info:
			return
		_refreshGifts()
		_refreshThreshold()
		_refreshState()

	## _imgItem is the big artwork of the layout: only the amount changes; the blind box extra is an ItemCell
	func _refreshGifts() -> void:
		var pedestals := _info.getPedestals()
		var pedestal: Event35Data.ChestInfo = pedestals[0] if not pedestals.is_empty() else null
		var gifts: Array = pedestal.getGifts() if pedestal else []
		var main := pedestal.getMainGift() if pedestal else null
		var extra: ItemGiftData = gifts[1] if gifts.size() > 1 else null
		_mainGift = main
		_extraGift = extra
		_imgItem.visible = main != null
		_txtItemAmount.visible = main != null
		if main:
			_txtItemAmount.text = GameUtils.formatTextAmountItem(main.getID(), _boostedAmount(main), 13)
		if is_instance_valid(_extraItemWidget):
			_extraItemWidget.queue_free()
		_extraItemWidget = null
		if extra:
			_extraItemWidget = ItemCell.create()
			_extraItemWidget.scale = Vector2(EXTRA_ITEM_SCALE, EXTRA_ITEM_SCALE)
			_extraItemWidget.setID(extra.getID())
			_extraItemWidget.setAmount(_boostedAmount(extra))
			_extraItemWidget.setDays(extra.getDays())
			_extraItemWidget.getTxtAmount().visible = _boostedAmount(extra) > 1
			_extraItemWidget.setItemTouchCallback(true, func(sender: Control, _type: int):
				var popup := Event35Widgets._popupWith("showItemHintAtNode")
				if popup:
					popup.showItemHintAtNode(extra.getID(), 5, sender, 30))
			_nodeBlinkBox.add_child(_extraItemWidget)
			if _imgPlus:
				EventUiUtils.setLocalZOrder(_imgPlus, 1)
			_nodeBlinkBox.visible = true
		else:
			_nodeBlinkBox.visible = false

	func _boostedAmount(gift: ItemGiftData, pct: float = -1) -> float:
		var amount := gift.getAmount() if gift else 0.0
		var boost := _rewardBoostPercent if pct < 0 else pct
		return floorf(amount * (100 + boost) / 100) if boost > 0 else amount

	func setRewardBoostPercent(pct: float) -> void:
		if not _rewardBoostPulseNodes.is_empty():
			_pendingRewardBoostPct = pct
			return
		if _rewardBoostPercent == pct:
			return
		_rewardBoostPercent = pct
		if _info:
			_refreshGifts()

	func _applyPendingRewardBoost() -> void:
		if _pendingRewardBoostPct == null:
			return
		var pct: float = _pendingRewardBoostPct
		_pendingRewardBoostPct = null
		setRewardBoostPercent(pct)

	func playRewardBoostUpdate(pct: float, onDone: Callable = Callable()) -> void:
		finishRewardBoostUpdate(true)
		_pendingRewardBoostPct = pct
		var targets := []
		var mainGift := _mainGift
		if mainGift and _txtItemAmount.visible:
			var label := _txtItemAmount
			targets.append({"label": label, "from": _boostedAmount(mainGift), "to": _boostedAmount(mainGift, pct),
				"apply": func(v: float): label.text = GameUtils.formatTextAmountItem(mainGift.getID(), v, 13)})
		var extraWidget := _extraItemWidget
		if is_instance_valid(extraWidget) and extraWidget.getTxtAmount().visible:
			var extraGift := _extraGift
			targets.append({"label": extraWidget.getTxtAmount(), "from": extraWidget.getAmount(),
				"to": _boostedAmount(extraGift, pct) if extraGift else extraWidget.getAmount(),
				"apply": func(v: float): extraWidget.setAmount(v)})
		if targets.is_empty():
			_applyPendingRewardBoost()
			if onDone.is_valid():
				onDone.call()
			return
		_rewardBoostPulseGeneration += 1
		var generation := _rewardBoostPulseGeneration
		var completed := [0]
		_rewardBoostPulseNodes = []
		for index in targets.size():
			var target: Dictionary = targets[index]
			_rewardBoostPulseNodes.append(target.label)
			Event35Milestones._pulse(target.label, index, generation, self,
				func():
					if target.to > target.from:
						_countTweens.append(Event35Widgets.updateValue(target.label, target.from, target.to,
							Event35Milestones.BUFF_AMOUNT_COUNT_DURATION, func(v: float):
								if generation == _rewardBoostPulseGeneration:
									target.apply.call(floorf(v)))),
				func():
					if target.to > target.from:
						target.apply.call(target.to)
					completed[0] += 1
					if completed[0] != targets.size():
						return
					_rewardBoostPulseNodes = []
					_applyPendingRewardBoost()
					if onDone.is_valid():
						onDone.call())

	func finishRewardBoostUpdate(instant: bool) -> void:
		_rewardBoostPulseGeneration += 1
		for t in _countTweens:
			if t and t.is_valid():
				t.kill()
		_countTweens = []
		for node in _rewardBoostPulseNodes:
			if is_instance_valid(node):
				Event35Milestones._killPulse(node)
			if is_instance_valid(node) and instant and node.has_meta(&"_boostScale"):
				node.scale = node.get_meta(&"_boostScale")
		_rewardBoostPulseNodes = []
		_applyPendingRewardBoost()

	func _refreshThreshold() -> void:
		_txtToken.text = MeowUtils.formatNumber(_info.getAccumulateToken(), 13, true)
		Utility.reloadImageTexture(_imgToken, Event35Data.getTokenIcon())

	## lit once there are enough torches, like the other milestones
	func _refreshState() -> void:
		var isJumped := _info.isJumped()
		_imgCheck.visible = isJumped
		_txtClaimed.visible = isJumped

	func _onItemTouched() -> void:
		if not _mainGift:
			return
		var popup := Event35Widgets._popupWith("showItemHintAtNode")
		if popup:
			popup.showItemHintAtNode(_mainGift.getID(), 5, _imgItem, 50)

	## no chest on the jackpot: the gifts bounce, then the refresh
	func playReveal(_pedestalIdx: int, opts: Dictionary = {}) -> void:
		var onReady: Callable = opts.get("onScatterReady", Callable())
		var ready := func():
			if onReady.is_valid():
				onReady.call()
		if not _info:
			ready.call()
			return
		if opts.get("instant", false):
			_refresh()
			ready.call()
			return
		_playGiftBurst(_imgItem, -22)
		_playGiftBurst(_extraItemWidget, 22)
		var t := create_tween()
		t.tween_interval(0.6)
		t.tween_callback(func():
			_refresh()
			ready.call())

	func finishGiftScatter(_instant: bool, onDone: Callable = Callable()) -> void:
		if onDone.is_valid():
			onDone.call()

	func cancelGiftScatter() -> void:
		pass

	func _playGiftBurst(node: Control, dx: float) -> void:
		if not is_instance_valid(node) or not node.visible:
			return
		var s := node.scale
		var p := node.position
		var t := node.create_tween()
		t.tween_property(node, "position", p + Vector2(dx, -45), 0.22)
		t.parallel().tween_property(node, "scale", s * 1.25, 0.22)
		t.tween_property(node, "position", p, 0.3)
		t.parallel().tween_property(node, "scale", s, 0.3)
