## NewTutorialLayer — ported from src/game/tutorial/NewTutorialLayer.js
## The version 1 room tutorial (steps from TUTORIAL_INFO: hint shoot / gold / fish, change gun, catch a fish, gift
## items) and the base of TutorialLayerVersion2 (mascot + callout, shoot hand, touch bubbles, fish talk hints).
## A Control the size of the game frame (RoomScene.imageInGame, turned upright by TutorialRoom); JS positions are
## Cocos points of the layer (y up), _cc() turns them into local ones.
## TODO(v1): showPanPan needs _addNewbieAssistant (not ported in the room).
class_name NewTutorialLayer
extends Control

const V1A := TutorialData.V1_ACTION
const CFG := TutorialData.V1_CONFIG
const FIXED_POSITION := true

var _fishType := 0
var _isWaitingForFish := false
var _isWaitingForCatchingFish := false
var _fishAppearCallback := Callable()
var _fishCaughtCallback := Callable()
var _onFinish := Callable()
var _playerPos := 0
var _steps: Array = []
var _timeCatchFish := 0.0

var nodeMascot: Control = null
var mascotCaNoc: Node = null
var nocCallout: GuiCallOut = null
var currHint := ""
var timeFishHint := 0.0
var _mascotHideTimer: SceneTreeTimer = null
var _bobTween: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steps = []


func _ready() -> void:
	if size == Vector2.ZERO:
		size = BaseNode.DESIGN_SIZE
	_createMascotCaNoc()


func _exit_tree() -> void:
	TutorialData.getInstance().setRunningV1(false)


## a Cocos point of the layer (y up) -> local
func _cc(x: float, y: float) -> Vector2:
	return Vector2(x, size.y - y)


## scheduleOnce(f, delay): f on this layer after delay seconds (dropped once the layer is gone)
func _scheduleOnce(f: Callable, delay: float) -> void:
	if not is_inside_tree():
		return
	get_tree().create_timer(delay).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			f.call())


func run(step: int = 0) -> void:
	var td := TutorialData.getInstance()
	if step >= _steps.size():
		_finish()
		return
	var data: Dictionary = _steps[step]
	if data.is_empty():
		return
	td.setStepV1(step)
	match int(data.get("action", 0)):
		V1A.HINT_SHOOT:
			_runActionHintShoot(float(data.get("time", 0)))
		V1A.HINT_GOLD:
			_runActionHintGold(float(data.get("time", 0)))
		V1A.HINT_FISH:
			_runActionHintFish(float(data.get("time", 0)))
		V1A.CHANGE_GUN:
			_runActionChangeGun(int(data.get("value", 0)), float(data.get("time", 0)))
		V1A.CATCH_FISH:
			_runActionCatchFish(int(data.get("value", 0)))
		V1A.GIFT_ITEM:
			_runActionGiftItem()
			_stopFishTalkHint()


func next() -> void:
	var td := TutorialData.getInstance()
	if td.getStepV1() >= _steps.size():
		_finish()
	else:
		td.setStepV1(td.getStepV1() + 1)
		run(td.getStepV1())


func reportAndNext(time: float = 0) -> void:
	TutorialData.getInstance().sendTutorialReport(TutorialData.getInstance().getStepV1(), int(time))
	next()


func _runActionHintShoot(stepTime: float) -> void:
	_showTutorialShoot(CFG.HINT_TIME_SHOOT)
	_scheduleOnce(func(): reportAndNext(stepTime), stepTime)


func _showTutorialShoot(time: float) -> void:
	_createTutorialShootHand(time)
	_createTutorialShootTouch(time)
	var hint := Localization.text("TUTORIAL_SHOOT")
	currHint = hint
	timeFishHint = CFG.DELAY_FISH_TALK
	_showMascotCaNoc(time, size.x * 0.5, size.y * 0.7, hint, true)
	_scheduleOnce(_fishTalkHint, time)


## the hand pressing at (0.5, 0.3): hand_1 -> hand_2, shrinks to 0.85, fades at the end
func _createTutorialShootHand(time: float) -> void:
	var hand := _image("hand_1.png", "hand")
	hand.z_index = 2
	add_child(hand)
	hand.pivot_offset = Vector2(hand.size.x * 0.25, hand.size.y * 0.15)  # anchor (0.25, 0.85)
	hand.position = _cc(size.x * 0.5, size.y * 0.3) - hand.pivot_offset
	hand.rotation_degrees = -20
	var t := hand.create_tween()
	t.tween_interval(0.25)
	t.tween_callback(func(): hand.texture = ResMgr.getFrame("hand_2.png"))
	hand.create_tween().tween_property(hand, "scale", Vector2.ONE * 0.85, 0.3)
	var f := hand.create_tween()
	f.tween_interval(maxf(0, time - 0.1))
	f.tween_property(hand, "modulate:a", 0.0, 0.1)
	f.tween_callback(hand.queue_free)


func _createTutorialShootTouch(time: float) -> void:
	var n := roundi(time / 0.75)
	var t := create_tween()
	t.tween_interval(0.3)
	for i in n:
		t.tween_callback(func(): _createTouchBubble(size.x * 0.5, size.y * 0.3, 1, 1.25))
		t.tween_interval(0.75)


func _runActionHintGold(stepTime: float) -> void:
	var time: float = CFG.HINT_TIME_GOLD
	var hint := Localization.text("TUTORIAL_GIVE_AND_TAKE")
	currHint = hint
	timeFishHint = CFG.DELAY_FISH_TALK
	_showMascotCaNoc(time, size.x * 0.2, size.y * 0.3, hint, true)
	_scheduleOnce(_fishTalkHint, time)
	_createStep02Arrow(time)
	_scheduleOnce(func(): reportAndNext(stepTime), stepTime)


## the arrow toward my gold (RoomScene.getTutorialStep02Config), bobbing and pulsing for time
func _createStep02Arrow(time: float) -> void:
	var room := RoomScene.instance
	if not is_instance_valid(room) or not room.has_method(&"getTutorialStep02Config"):
		return
	var config: Dictionary = room.getTutorialStep02Config()
	var arrow := _image("penalty_arrow.png", "arrow")
	arrow.z_index = 2
	add_child(arrow)
	arrow.pivot_offset = Vector2(arrow.size.x, arrow.size.y * 0.4)  # anchor (1, 0.6)
	arrow.position = _cc(config["x"], config["y"]) - arrow.pivot_offset
	arrow.rotation_degrees = config["rotation"]
	var dy: float = config["dy"]
	var s := arrow.create_tween().set_loops()
	s.tween_property(arrow, "scale", Vector2.ONE, 0.5)
	s.tween_property(arrow, "scale", Vector2.ONE * 1.2, 0.5)
	var m := arrow.create_tween().set_loops()
	m.tween_property(arrow, "position:y", arrow.position.y - dy, 0.5)
	m.tween_property(arrow, "position:y", arrow.position.y, 0.5)
	arrow.modulate.a = 0
	var f := arrow.create_tween()
	f.tween_property(arrow, "modulate:a", 1.0, 0.2)
	f.tween_interval(time)
	f.tween_property(arrow, "modulate:a", 0.0, 0.2)
	f.tween_callback(arrow.queue_free)


func _runActionHintFish(stepTime: float) -> void:
	var time: float = CFG.HINT_TIME_FISH
	var hint := Localization.text("HINT_1")
	currHint = hint
	timeFishHint = CFG.DELAY_FISH_TALK
	_showMascotCaNoc(time, size.x * 0.7, size.y * 0.2, hint, true)
	_scheduleOnce(_fishTalkHint, time)
	_scheduleOnce(func(): reportAndNext(stepTime), stepTime)


func _runActionCatchFish(fishType: int) -> void:
	_timeCatchFish = Time.get_unix_time_from_system()
	_initCatchFishEventListener(fishType, func():
		var time := Time.get_unix_time_from_system() - _timeCatchFish
		reportAndNext(time)
		_timeCatchFish = 0)


func _initCatchFishEventListener(fishType: int, caughtFunc: Callable) -> void:
	var fishName := Localization.text("fish_name_%d" % fishType)
	var hint := Localization.text("TXT_CATCH_FISH") % fishName
	currHint = hint
	var hintTime: float = CFG.HINT_TIME_CATCH_FISH
	var delay: float = CFG.DELAY_AFTER_CATCH_FISH
	_fishType = fishType
	_sendNewbieBuff(fishType)
	_waitForFish(fishType, func(): _showMascotCaNoc(hintTime, size.x * 0.5, size.y * 0.5, hint, false))
	_waitForCatchingFish(fishType, func(): _scheduleOnce(caughtFunc, delay))
	var rm := RoomModule.getInstance()
	if rm.has_method(&"checkFishAlive"):
		rm.checkFishAlive(fishType)


## RoomModule.sendNewbieBuffRequest(fishType): the newbie buff of that fish (INGAME_BUFF_NEWBIE)
func _sendNewbieBuff(fishType: int) -> void:
	var rm := RoomModule.getInstance()
	if rm.has_method(&"sendNewbieBuffRequest"):
		rm.sendNewbieBuffRequest(fishType)


func _waitForFish(fishType: int, callback: Callable) -> void:
	_isWaitingForFish = true
	_fishAppearCallback = callback
	_fishType = fishType


func onFishAppear(fishType: int) -> void:
	if _isWaitingForFish and fishType == _fishType:
		_isWaitingForFish = false
		if _fishAppearCallback.is_valid():
			var cb := _fishAppearCallback
			_fishAppearCallback = Callable()
			cb.call()


## RoomScene.onFishAppear: the fish the version 1 tutorial waits for gets the crosshair and says "catch me"
func fishAppear(fish: Fish) -> void:
	if isWaitingForCatchingFish(fish.type):
		fish.showSpriteHongTam(true)
		fish.updatePosHongTamSprite(0)
		if fish.has_method(&"chat"):
			fish.chat(Localization.text("TXT_CATCH_ME"), 10)


func _waitForCatchingFish(fishType: int, callback: Callable) -> void:
	_isWaitingForCatchingFish = true
	_fishCaughtCallback = callback
	_fishType = fishType


func onFishCaught(fishType: int) -> void:
	if _isWaitingForCatchingFish and _fishType == fishType:
		_isWaitingForCatchingFish = false
		if _fishCaughtCallback.is_valid():
			var cb := _fishCaughtCallback
			_fishCaughtCallback = Callable()
			cb.call()
		_isWaitingForFish = false
		_fishAppearCallback = Callable()


func onPlayerFire() -> void:
	pass


func _runActionChangeGun(gunId: int, stepTime: float) -> void:
	var rm := RoomModule.getInstance()
	rm.doChangeGun(rm.getGunClientID(gunId))
	var hint := Localization.text("TXT_GUN_HAS_BEEN_CHANGED_TO") % str(gunId)
	currHint = hint
	_showMascotCaNoc(CFG.HINT_TIME_GUN, size.x * 0.3, size.y * 0.4, hint)
	_scheduleOnce(_hintGun, CFG.HINT_TIME_GUN)
	_scheduleOnce(func(): reportAndNext(stepTime), stepTime)


func _hintGun() -> void:
	var hint := Localization.text("TUTORIAL_BIG_GUN_MORE_GOLD")
	currHint = hint
	_showMascotCaNoc(CFG.HINT_TIME_GUN, size.x * 0.3, size.y * 0.4, hint)


## step 9: "here are some items": my FREEMODE items (SpriteListFistItem) where the emoticon was; OK / close -> next
## (the items are already in the room's item bar, nothing flies)
func _runActionGiftItem() -> void:
	var listItem: Array = ItemsManager.getInstance().getItemsInventoryByCategory(ItemConstants.CATEGORY.FREEMODE, true)
	if listItem.size() < 1:
		return
	var popup := PopupManager.inform(Localization.text("text_tutorial_give_item"), "", func(): reportAndNext(0))
	if popup == null:
		return
	popup.imageEmo.visible = false
	var spriteListItem := SpriteListFistItem.new()
	spriteListItem.setListItem(listItem)
	spriteListItem.position = popup.imageEmo.position + UIUtils.pivotOf(popup.imageEmo)
	popup.imagePannel.add_child(spriteListItem)
	if popup.has_method(&"onClosed"):
		popup.onClosed(func(): reportAndNext(0))


func _runActionShowPanPan() -> void:
	var room := RoomScene.instance
	if is_instance_valid(room) and room.has_method(&"showPanPan"):
		room.showPanPan()


func _finish(_gifts: Array = [], _isSendQuickFinish := false) -> void:
	if _onFinish.is_valid():
		_onFinish.call()
		_runActionShowPanPan()


# ──────────────────────── utils ────────────────────────

func _image(frame: String, n: String) -> TextureRect:
	var img := TextureRect.new()
	img.name = n
	img.texture = ResMgr.getFrame(frame)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if img.texture:
		img.size = img.texture.get_size()
	return img


## the touch circle: grows to firstScale (opacity 80 -> 200) then to secondScale fading
func _createTouchBubble(x: float, y: float, firstScale: float, secondScale: float) -> TextureRect:
	var c := _image("room_touch_circle.png", "touchBubble")
	add_child(c)
	move_child(c, 0)
	c.pivot_offset = c.size * 0.5
	c.position = _cc(x, y) - c.pivot_offset
	c.rotation_degrees = randf() * 360
	c.scale = Vector2.ZERO
	c.modulate.a = 80 / 255.0
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2.ONE * firstScale, 0.35)
	t.parallel().tween_property(c, "modulate:a", 200 / 255.0, 0.35)
	t.tween_property(c, "scale", Vector2.ONE * secondScale, 0.2)
	t.parallel().tween_property(c, "modulate:a", 0.0, 0.2)
	t.tween_callback(c.queue_free)
	return c


## the mascot (zOrder 200) bobbing 10 px, with its callout 40 above
func _createMascotCaNoc() -> void:
	nodeMascot = Control.new()
	nodeMascot.name = "nodeMascot"
	nodeMascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodeMascot.z_index = 3
	add_child(nodeMascot)
	nodeMascot.visible = false
	_createMascot()
	nocCallout = GuiCallOut.create("", GuiCallOut.TYPE_TOP_LEFT)
	nocCallout.position.y -= 40
	nodeMascot.add_child(nocCallout)


func _createMascot() -> void:
	var m := _image("co_giao_tien_ca.png", "mascotCaNoc")
	m.pivot_offset = m.size * 0.5
	m.position = -m.pivot_offset
	m.scale = Vector2.ONE * 0.5
	nodeMascot.add_child(m)
	mascotCaNoc = m
	_bob(nodeMascot)


## the idle moveBy bob; a looped relative tween replays from the y it first started at (Cocos moveBy follows a
## setPosition), so _showMascotCaNoc restarts it from the new place (else the mascot stays at the layer's top left)
func _bob(n: Control) -> void:
	if _bobTween:
		_bobTween.kill()
	var t := n.create_tween().set_loops()
	_bobTween = t
	t.tween_property(n, "position:y", -10.0, 0.6).as_relative()
	t.tween_property(n, "position:y", 10.0, 0.6).as_relative()


func _showMascotCaNoc(time: float, x: float, y: float, hint: String, _highlight := false) -> void:
	var pos := Vector2(x, y)
	if FIXED_POSITION:
		pos = Vector2(size.x * 0.5, size.y * 0.5)
	nodeMascot.position = _cc(pos.x, pos.y)
	if _bobTween:  # version 1 only (the version 2 spine does not bob)
		_bob(nodeMascot)
	nocCallout.setString(hint)
	nocCallout.setType(GuiCallOut.TYPE_TOP_LEFT if pos.x > size.x / 2 else GuiCallOut.TYPE_TOP_RIGHT)
	nodeMascot.visible = true
	var timer := get_tree().create_timer(time)
	_mascotHideTimer = timer
	timer.timeout.connect(func():
		if is_instance_valid(self) and _mascotHideTimer == timer:
			_hideMascotCaNoc())


func _hideMascotCaNoc() -> void:
	nodeMascot.visible = false


func _fishTalkHint() -> void:
	var room := RoomScene.instance
	if is_instance_valid(room):
		room.setHintCooldown(timeFishHint)
		room.setForceHint(currHint)


func _stopFishTalkHint() -> void:
	var room := RoomScene.instance
	if is_instance_valid(room):
		room.stopUpdateHint()


func setOnFinishCallback(callback: Callable) -> void:
	_onFinish = callback


func isWaitingForCatchingFish(fishType: int) -> bool:
	return _isWaitingForCatchingFish and _fishType == fishType


func setPlayerPosition(pos: int) -> void:
	_playerPos = pos


func setSteps(steps: Array) -> void:
	_steps = steps
