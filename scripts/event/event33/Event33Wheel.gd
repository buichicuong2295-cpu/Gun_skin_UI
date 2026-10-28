## Event33Wheel — the two wheels of Event33Popup:
## - Base: src/game/base/view/WheelBase.js (slots laid out round the wheel, the special indices on the special slots;
##   spin = wind-up, physics speed-up to MAX_VELOCITY, constant speed, slow-down landing the target at 12 o'clock,
##   back-out; frenzy spin for the quick play)
## - GiftWheel / GiftItem: view/Event33WheelGift.js, Event33WheelGiftItem.js (layouts Ccs.Event33WheelGift / Event33Gift)
## - MultipleWheel / MultipleItem: view/Event33WheelMultiple.js, Event33WheelMultipleItem.js
##   (layouts Ccs.Event33WheelMultiple / Event33Multiple)
## Rotations are Cocos degrees (clockwise), the same sign as Godot's rotation_degrees.
class_name Event33Wheel
extends RefCounted

## EVENT33_MULTI_COLOR: text / outline of a multiplier by its value (DEFAULT for the others)
const MULTI_COLOR := {
	10: ["#fdf550", "#ad3d00"],
	8: ["#ffffff", "#a900af"],
	5: ["#ffffff", "#108600"],
}
const MULTI_COLOR_DEFAULT := ["#FFFFFF", "#1352be"]


## label anchored at `anchor` (Cocos, y up) placed at the Cocos point p of its parent
static func placeLabel(lbl: Label, p: Vector2, anchor: Vector2) -> void:
	lbl.size = lbl.get_minimum_size()
	# the converter's pivot_offset_ratio adds to pivot_offset (UIUtils.pivotOf): the anchor counted twice, a wider amount
	# ("1000", "500K") ended further off its item
	lbl.pivot_offset_ratio = Vector2.ZERO
	lbl.pivot_offset = Vector2(lbl.size.x * anchor.x, lbl.size.y * (1 - anchor.y))
	EventUiUtils.setPos(lbl, p)


# ──────────────────────── WheelBase ────────────────────────

class Base extends BaseNode:
	const CLOCKWISE := 1
	const ANTICLOCKWISE := -1

	var _nodeWheel: Control
	var _imgWheel: Control
	var _isSpinning := false
	var _angularVelocity := 0.0
	var _acceleration := 0.0
	var _timeoutCount := 0
	var _initialAngularVel := 0.0  # degree / second
	var _targetID := -1
	var _giftAngle := {}
	var _centerPoint := Vector2.ZERO
	var _directionSign := CLOCKWISE
	var _spinDoneCallback: Callable = Callable()
	var _speedScale := 1.0
	var _items: Array = []
	var _updateWheelByVelFlag := false
	var _isFrenzy := false
	var _frenzyStartRotation := 0.0
	var _wheelTween: Tween = null

	## _initPassConstructor (the layout is the adopted placeholder)
	func _bindWheel() -> void:
		_nodeWheel = ui("_nodeWheel")
		_imgWheel = ui("_imgWheel")
		_initData()

	func _initData() -> void:
		_isSpinning = false
		_angularVelocity = 0
		_acceleration = 0
		_timeoutCount = 0
		_initialAngularVel = 0
		_targetID = -1
		_giftAngle = {}
		_centerPoint = _imgWheel.size * 0.5
		_directionSign = _getConst().CLOCKWISE_DIRECTION
		_spinDoneCallback = Callable()
		_speedScale = 1
		_items = []

	## the speed scale of the next spin (back to 1 once it is done)
	func setSpeedScale(s: float) -> void:
		_speedScale = s if s > 0 else 1.0

	func setSpinDoneCallback(cb: Callable) -> void:
		_spinDoneCallback = cb

	# ── config ──

	func _getNSlot() -> int: return 8

	func _getConst() -> Dictionary:
		return {"MAX_VELOCITY": 1000.0, "TOP_SLOTS": [0, 3, 5], "TOP_INDICES": [1, 2, 0], "MIN_PLAY_SOUND_INTERVAL": 70,
			"CLOCKWISE_DIRECTION": CLOCKWISE, "ANTICLOCKWISE_DIRECTION": ANTICLOCKWISE, "MAX_TIMEOUT": 1,
			"ACCELERATION": 2000.0, "SCALE_TIME": 1.0}

	func _getTimeConfig() -> Dictionary:
		return {"SPEED_MAX_LONG": 1.1}

	func _getRadius() -> float: return 180

	func getBestSlotID() -> int: return 0

	# ── actions ──

	func _rot() -> float: return _imgWheel.rotation_degrees
	func _setRot(r: float) -> void: _imgWheel.rotation_degrees = r

	## _imgWheel.stopAllActions()
	func _stopWheelActions() -> void:
		if _wheelTween and _wheelTween.is_valid():
			_wheelTween.kill()
		_wheelTween = null

	func _newWheelTween() -> Tween:
		_stopWheelActions()
		_wheelTween = _imgWheel.create_tween()
		return _wheelTween

	## the items round the wheel: special indices on the special slots first, the others on the free slots in order
	func _layoutSlots() -> void:
		var cst := _getConst()
		var radius := _getRadius()
		var nSlot := _items.size()
		if nSlot == 0:
			return
		var dAngle := 360.0 / nSlot
		var topSlots: Array = cst.TOP_SLOTS
		var topIndices: Array = cst.TOP_INDICES
		var items := []
		items.resize(nSlot)
		for i in topSlots.size():
			var slot: int = topSlots[i]
			var index: int = topIndices[i]
			if slot < nSlot:
				items[slot] = _items[index] if index < nSlot else null
		var iIndex := 0
		var iSlot := 0
		while iIndex < nSlot and iSlot < nSlot:
			while topIndices.has(iIndex):
				iIndex += 1
			while topSlots.has(iSlot):
				iSlot += 1
			if iIndex >= nSlot or iSlot >= nSlot:
				break
			items[iSlot] = _items[iIndex]
			iIndex += 1
			iSlot += 1
		for index in nSlot:
			var gift = items[index]
			if gift == null:
				continue
			var angleDegree := index * dAngle
			# cc.pRotateByAngle(firstPos, centre, angle): counter-clockwise (Cocos y up)
			var pos := _centerPoint + Vector2(0, radius).rotated(deg_to_rad(angleDegree))
			EventUiUtils.setPos(gift, pos)
			gift.rotation_degrees = -angleDegree
			_giftAngle[gift.get_meta(&"tag", 0)] = angleDegree

	func onSpin(_itemId: int, _cb: Callable) -> void:
		pass

	## wind-up (button spin), physics speed-up, constant speed, slow-down to the target, back-out
	func _startSpin() -> void:
		if _initialAngularVel != 0:
			_rotatePhysicsSpeedUp()
		else:
			var t := _newWheelTween()
			t.tween_property(_imgWheel, "rotation_degrees", _rot() - _directionSign * 12, 0.2 / _speedScale) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.tween_callback(_rotatePhysicsSpeedUp)
		_isSpinning = true

	func _rotatePhysicsSpeedUp() -> void:
		var cst := _getConst()
		_directionSign = cst.CLOCKWISE_DIRECTION if _initialAngularVel >= 0 else cst.ANTICLOCKWISE_DIRECTION
		var sgn := -1 if cst.MAX_VELOCITY * _directionSign - _initialAngularVel < 0 else 1
		_angularVelocity = _initialAngularVel
		_acceleration = cst.ACCELERATION * sgn
		_updateWheelByVelFlag = true

	func _process(dt: float) -> void:
		if not _updateWheelByVelFlag:
			return
		var cst := _getConst()
		dt = dt * cst.SCALE_TIME * _speedScale
		_setRot(_rot() + dt * _angularVelocity)
		_angularVelocity += _acceleration * dt
		if absf(_angularVelocity) >= cst.MAX_VELOCITY:
			_updateWheelByVelFlag = false
			_angularVelocity = _directionSign * cst.MAX_VELOCITY
			_rotateSpeedConst()
		elif _angularVelocity * _directionSign < 0:
			_actionBackOut()
			_updateWheelByVelFlag = false

	## the same total angle in a shorter time with the speed scale
	func _rotateSpeedConst() -> void:
		_resetWheelRotation()
		var cst := _getConst()
		var speedConstTimeBase: float = _getTimeConfig().SPEED_MAX_LONG
		var angle: float = cst.MAX_VELOCITY * speedConstTimeBase * _directionSign
		var t := _newWheelTween()
		t.tween_property(_imgWheel, "rotation_degrees", _rot() + angle, speedConstTimeBase / _speedScale)
		t.tween_callback(_rotateSlowDown)

	## cc.rotateTo(0.3, angle) (shortest way, from the rotation mod 360), sine out
	func _actionBackOut() -> void:
		var angleTo12hDeg: float = _giftAngle.get(_targetID, 0.0)
		var start := fmod(_rot(), 360.0)
		var diff := angleTo12hDeg - start
		if diff > 180:
			diff -= 360
		if diff < -180:
			diff += 360
		_setRot(start)
		var t := _newWheelTween()
		t.tween_property(_imgWheel, "rotation_degrees", start + diff, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_callback(_highlightWinSlot)

	## braking that lands the target at 12 o'clock after 3 more turns
	func _rotateSlowDown() -> void:
		_resetWheelRotation()
		if _targetID < 0:
			_onTimeout()
			return
		var cst := _getConst()
		var angleTo12hDeg: float = _giftAngle.get(_targetID, 0.0)
		var currentRotation := _rot()
		if _directionSign == cst.CLOCKWISE_DIRECTION:
			angleTo12hDeg = angleTo12hDeg - currentRotation
		else:
			angleTo12hDeg = angleTo12hDeg - currentRotation - 360
		angleTo12hDeg += 360 * 3 * _directionSign
		_acceleration = -_angularVelocity * _angularVelocity / (2 * angleTo12hDeg)
		_updateWheelByVelFlag = true

	func _onSpinDone() -> void:
		_timeoutCount = 0
		_isSpinning = false
		_initialAngularVel = 0
		_speedScale = 1
		_callSpinDone()

	func _callSpinDone() -> void:
		if _spinDoneCallback.is_valid():
			var cb := _spinDoneCallback
			_spinDoneCallback = Callable()
			cb.call()

	func _resetWheelRotation() -> void:
		var r := fmod(_rot(), 360.0)
		if r < 0:
			r += 360
		_setRot(r)

	func _onTimeout() -> void:
		_timeoutCount += 1
		if _timeoutCount > _getConst().MAX_TIMEOUT:
			PopupManager.showPopupSomethingWentWrong(0)  # PopupManager.error()
			_onSpinDone()
		else:
			_rotateSpeedConst()  # one more time

	func _highlightWinSlot() -> void:
		_onSpinDone()

	func _setTarget(value: int) -> void:
		_targetID = value

	## a non-stop spin (no target, no slow-down) for the quick play; the rotation is restored by stopFrenzySpin
	## opts: {rotationDuration (s per turn, 0.12), direction (1 / -1)}
	func startFrenzySpin(opts: Dictionary = {}) -> void:
		var rotDuration: float = opts.get("rotationDuration", 0.12)
		if rotDuration <= 0:
			rotDuration = 0.12
		var direction: int = opts.get("direction", _getConst().CLOCKWISE_DIRECTION)
		_updateWheelByVelFlag = false
		_angularVelocity = 0
		_directionSign = direction
		_isSpinning = true
		_isFrenzy = true
		_frenzyStartRotation = _rot()
		var t := _newWheelTween().set_loops()
		t.tween_property(_imgWheel, "rotation_degrees", 360.0 * direction, rotDuration).as_relative()

	## eases out (cubic) onto the rotation the frenzy started from, plus one full turn, then resets the state
	func stopFrenzySpin(decelTime: float = 1.0, onDone: Callable = Callable()) -> void:
		if decelTime <= 0:
			decelTime = 1.0
		_stopWheelActions()
		var dir: int = _directionSign if _directionSign != 0 else _getConst().CLOCKWISE_DIRECTION
		var startRot := _frenzyStartRotation
		var deltaToStart := startRot - _rot()
		if dir > 0:
			while deltaToStart < 0:
				deltaToStart += 360
		else:
			while deltaToStart > 0:
				deltaToStart -= 360
		var addingAngle: float = deltaToStart + 360 * dir
		var t := _newWheelTween()
		t.tween_property(_imgWheel, "rotation_degrees", _rot() + addingAngle, decelTime) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_callback(func():
			_setRot(startRot)
			_isFrenzy = false
			_isSpinning = false
			_angularVelocity = 0
			_initialAngularVel = 0
			_speedScale = 1
			_updateWheelByVelFlag = false
			_frenzyStartRotation = 0
			if onDone.is_valid():
				onDone.call())


# ──────────────────────── Event33WheelGift ────────────────────────

class GiftWheel extends Base:
	var _currentX := 1.0

	static func adoptFrom(placeholder: Control) -> GiftWheel:
		var w := GiftWheel.new()
		EventUiUtils.adopt(w, placeholder)
		w._bindWheel()
		return w

	func _getConst() -> Dictionary:
		var c := super()
		c.TOP_INDICES = [6, 7, 5]
		return c

	## gifts: ica.proto.event33.WheelGiftInfo[]; @return GiftItem[]
	func setItems(gifts: Array) -> Array:
		for item in _items:
			if is_instance_valid(item):
				item.queue_free()
		_items = []
		var evt33Popup = Event33Manager.getInstance().getPopup()
		for i in gifts.size():
			var giftData: Dictionary = gifts[i]
			var item: Dictionary = giftData.get("item", {})
			var gift := GiftItem.create()
			gift.setID(int(giftData.get("id", 0)))
			gift.setItemID(int(item.get("itemId", 0)))
			gift.setItemAmount(float(item.get("amount", 0)))
			gift.setRewardOptions(giftData.get("options", []))
			if evt33Popup:
				gift.setOnClickChangeGift(evt33Popup._showSelectRewardPopup)
			gift.set_meta(&"tag", i)
			_items.append(gift)
			_imgWheel.add_child(gift)
		_layoutSlots()
		return _items

	func onSpin(giftId: int, cb: Callable) -> void:
		var index := _getIndexByGiftId(giftId)
		_spinDoneCallback = cb
		_startSpin()
		get_tree().create_timer(0.2).timeout.connect(_setTarget.bind(index))

	func _getIndexByGiftId(giftId: int) -> int:
		for i in _items.size():
			if _items[i].getWheelItemID() == giftId:
				return i
		return 0

	## selectedGifts: {slotId (originId): selectedItemId}
	func doChangeGift(selectedGifts: Dictionary) -> void:
		for slotId in selectedGifts:
			var selectedItemId: int = selectedGifts[slotId]
			for gift in _items:
				if str(gift.getOriginId()) == str(slotId):
					gift.changeGift(selectedItemId, _currentX)

	## the originId of the rank 1 slot
	func getBestSlotID() -> int:
		var idx: int = _getConst().TOP_INDICES[0]
		return _items[idx].getID() if idx < _items.size() and _items[idx] else 0

	func setMultiple(x: float) -> void:
		_currentX = x
		for item in _items:
			item.setXItemAmount(x)


class GiftItem extends BaseNode:
	var _id := 0
	var _originId := 0
	var _itemID := 0
	var _itemAmount := 0.0
	var _rewardOptions: Array = []  # Event33Data.RewardOption[]
	var _onClickChangeCallback: Callable = Callable()
	var _btnTween: Tween = null
	var _imgItem: Control
	var _txtAmount: Label
	var _btnChange: BaseButton

	static func create() -> GiftItem:
		var g := GiftItem.new()
		g.syncAllChild(Ccs.Event33Gift)
		g.size = Vector2.ZERO
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		LayoutUtils.freezeAnchors(g._rootNode)
		g._imgItem = g.ui("_imgItem")
		g._txtAmount = g.ui("_txtAmount")
		g._btnChange = g.ui("_btnChange")
		g._btnChange.visible = false
		g._btnChange.pressed.connect(g._onClickBtnChange)
		g._adjustScale()
		return g

	func _adjustScale() -> void:
		EventUiUtils.fitMax(_imgItem, 75, 75)
		_adjustTextPos()

	func _adjustTextPos() -> void:
		var p := EventUiUtils.getPos(_imgItem)
		Event33Wheel.placeLabel(_txtAmount, Vector2(p.x, -_imgItem.size.y * 0.5 * _imgItem.scale.y - 10), Vector2(0.5, 0))

	func setID(id: int) -> void: _id = id
	func getID() -> int: return _id

	func setItemID(itemID: int) -> void:
		_itemID = itemID
		_originId = itemID
		var file := ItemUtils.getItemImage(itemID)
		if file != "":
			Utility.reloadImageTexture(_imgItem, file)
		_imgItem.pivot_offset = _imgItem.size * 0.5
		_adjustScale()

	func setItemAmount(itemAmount: float) -> void:
		_itemAmount = itemAmount
		_txtAmount.text = StrUtils.formatNumber(itemAmount, 4)
		_adjustTextPos()

	## gifts: ica.proto.common.DataGift[]
	func setRewardOptions(gifts: Array) -> void:
		var options := []
		for gift in gifts:
			var option := Event33Data.RewardOption.createFromProtobuf(gift)
			option.setIsSelected(int(gift.get("itemId", 0)) == _itemID)
			options.append(option)
		_rewardOptions = options
		_btnChange.visible = options.size() > 0

	func setXItemAmount(x: float) -> void:
		_txtAmount.text = StrUtils.formatNumber(_itemAmount * x, 4)
		_adjustTextPos()

	func getWheelItemID() -> int: return _id
	func getOriginId() -> int: return _originId
	func getItemID() -> int: return _itemID
	func getItemAmount() -> float: return _itemAmount
	func getItemPos() -> Vector2: return GameUtils.getWorldPosition(_imgItem)
	func getRewardOptions() -> Array: return _rewardOptions

	func setBtnChangeGiftVisible(value: bool) -> void:
		var v := _rewardOptions.size() > 0 and value
		if v == _btnChange.visible:
			return
		if _btnTween and _btnTween.is_valid():
			_btnTween.kill()
		_btnTween = _btnChange.create_tween()
		if v:
			_btnChange.visible = true
			_btnChange.scale = Vector2.ZERO
			_btnTween.tween_property(_btnChange, "scale", Vector2(0.6, 0.6), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_btnChange.scale = Vector2(0.6, 0.6)
			_btnTween.tween_property(_btnChange, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			_btnTween.tween_callback(func(): _btnChange.visible = false)

	## callback(originId, options, worldPos (Cocos), this)
	func setOnClickChangeGift(callback: Callable) -> void:
		_onClickChangeCallback = callback

	func _onClickBtnChange() -> void:
		Sound.playSoundEffect(SoundEffects.button_click)
		if _onClickChangeCallback.is_valid():
			_onClickChangeCallback.call(_id, _rewardOptions, GameUtils.getWorldPosition(_btnChange), self)

	func changeGift(itemId: int, x: float = 1) -> void:
		if itemId != _itemID and _rewardOptions.size() > 0:
			setItemID(itemId)
			var baseAmount := 0.0
			for option in _rewardOptions:
				var isSelected: bool = option.getID() == itemId
				option.setIsSelected(isSelected)
				if isSelected:
					baseAmount = option.getAmount()
			if baseAmount:
				setItemAmount(baseAmount)
				setXItemAmount(x)


# ──────────────────────── Event33WheelMultiple ────────────────────────

class MultipleWheel extends Base:
	static func adoptFrom(placeholder: Control) -> MultipleWheel:
		var w := MultipleWheel.new()
		EventUiUtils.adopt(w, placeholder)
		w._bindWheel()
		return w

	func _initData() -> void:
		super()
		_initialAngularVel = -1

	func _onSpinDone() -> void:
		_timeoutCount = 0
		_isSpinning = false
		_initialAngularVel = -1
		_speedScale = 1
		_callSpinDone()

	## multiples: ica.proto.event33.WheelMultipleInfo[]; @return MultipleItem[]
	func setItems(multiples: Array) -> Array:
		for item in _items:
			if is_instance_valid(item):
				item.queue_free()
		_items = []
		for i in multiples.size():
			var info: Dictionary = multiples[i]
			var xItem := MultipleItem.create()
			xItem.setID(int(info.get("id", 0)))
			xItem.setX(float(info.get("multiple", 0)))
			xItem.set_meta(&"tag", i)
			_items.append(xItem)
			_imgWheel.add_child(xItem)
		_layoutSlots()
		_applyMultiColors()
		return _items

	func _applyMultiColors() -> void:
		for item in _items:
			if item:
				var preset: Array = Event33Wheel.MULTI_COLOR.get(int(item.getX()), Event33Wheel.MULTI_COLOR_DEFAULT)
				item.setMultiColor(Color(preset[0]), Color(preset[1]))

	func onSpin(xID: int, cb: Callable) -> void:
		var index := _getIndexByXID(xID)
		_spinDoneCallback = cb
		_startSpin()
		get_tree().create_timer(0.2).timeout.connect(_setTarget.bind(index))

	func _getIndexByXID(xID: int) -> int:
		for i in _items.size():
			if _items[i].getID() == xID:
				return i
		return 0

	func _startSpin() -> void:
		var t := _newWheelTween()
		t.tween_interval(0.4 / _speedScale)
		t.tween_callback(_rotatePhysicsSpeedUp)
		_isSpinning = true

	func getBestSlotID() -> int:
		var idx: int = _getConst().TOP_INDICES[0]
		return _items[idx].getID() if idx < _items.size() and _items[idx] else 0

	func _getNSlot() -> int: return 6

	func _getConst() -> Dictionary:
		var c := super()
		c.TOP_SLOTS = [0, 1, 2, 3, 4, 5]
		c.TOP_INDICES = [5, 4, 3, 2, 1, 0]
		c.SCALE_TIME = 0.8
		return c

	func _getRadius() -> float: return 70


class MultipleItem extends BaseNode:
	var _id := 0
	var _value := 0.0
	var _txtX: Label

	static func create() -> MultipleItem:
		var m := MultipleItem.new()
		m.syncAllChild(Ccs.Event33Multiple)
		m.size = Vector2.ZERO
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		LayoutUtils.freezeAnchors(m._rootNode)
		m._txtX = m.ui("_txtX")
		return m

	func setID(id: int) -> void: _id = id
	func getID() -> int: return _id
	func getX() -> float: return _value

	func setX(value: float) -> void:
		_value = value
		_txtX.text = "x" + StrUtils.formatNumber(value, 5)
		Event33Wheel.placeLabel(_txtX, Vector2.ZERO, Vector2(0.5, 0.5))

	func setMultiColor(textColor: Color, outlineColor: Color) -> void:
		LabelStyle.setTextColor(_txtX, textColor)
		LabelStyle.enableOutline(_txtX, outlineColor, 3)
