## ItemCollecter — src/game/room/ui/item/ItemCollecter.js (layout res.fm_item_collecter): the line at the top of the
## room. Each milestone item slides from the right end towards the fish at the left as the accumulated score grows;
## the fish waits (open mouth) when an item is 75 % there and eats it at 100 % (delegate.onItemCollected).
## The wheel button at the right asks to leave the zone.
## After leaving from it the wheel is asked for (WheelNetworkHandler.sendWheelEnterRequest -> SCREEN_ID.WHEEL).
## Not ported: StepTracking.setIsNewUser (tracking).
class_name ItemCollecter
extends BaseNode

const TIME_TO_MOVE_ITEM := 1.5
const PERCENT_TO_WAIT := 0.75
const PERCENT_TO_SHOW := 0.05
const STATE_NONE := 0
const STATE_IDLE := 1
const STATE_WAIT := 2
const STATE_EAT := 3
const ITEM_WIDTH := 45.0
const ITEM_HEIGHT := 45.0

var _imgLine: Control
var _btnFeature: BaseButton
var _spriteCharacter: Sprite2D
var _milestones: Array = []  # FreemodeData.MilestoneData
var _score := 0.0
var _items: Dictionary = {}  # key -> Sprite2D
var _state := STATE_NONE
var _delegate = null  # onItemCollected(itemID, amount)


func _init() -> void:
	super()
	name = "_itemCollecter"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(Res.fm_item_collecter)
	_imgLine = ui("_imgLine")
	_btnFeature = ui("_btnFeature")
	CCZOrder.setLocalZOrder(_btnFeature, 1)  # over the character / gems (0), under the later other items (1)
	_initCharacter()


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnFeature:
		showPopupQuit()


func showPopupQuit() -> void:
	if RoomScene.instance:
		RoomScene.instance.onBtnQuitClicked(true, func(): WheelNetworkHandler.getInstance().sendWheelEnterRequest())


func _initCharacter() -> void:
	_spriteCharacter = Sprite2D.new()
	_spriteCharacter.name = "_spriteCharacter"
	_spriteCharacter.texture = ResMgr.getFrame("idle_2_00003.png")
	CCZOrder.addChild(_imgLine, _spriteCharacter, 0)  # under the z 1 feature button
	_spriteCharacter.position = _cc(-25, 7)
	_idle()


## Cocos position in _imgLine -> Godot
func _cc(x: float, y: float) -> Vector2:
	return Vector2(x, _imgLine.size.y - y)


func _playAnim(prefix: String, delay: float = 0.1) -> void:
	FrameAnim.play(_spriteCharacter, FrameAnim.names(prefix, 15, 1, 5, 1), delay, 0)


func _isEating() -> bool: return _state == STATE_EAT
func _isIdling() -> bool: return _state == STATE_IDLE
func _isWaiting() -> bool: return _state == STATE_WAIT
func getState() -> int: return _state


func _idle() -> void:
	if _isIdling() or _isEating():
		return
	_state = STATE_IDLE
	_playAnim("idle_1_")  # FM_CANOC_IDLE


func _wait() -> void:
	if _isWaiting() or _isEating():
		return
	_state = STATE_WAIT
	_playAnim("idle_2_")  # FM_CANOC_WAIT


func _eat(itemID: int) -> void:
	if _delegate and _delegate.has_method("onItemCollected"):
		_delegate.onItemCollected(itemID, 1)
	if _isEating():
		return
	_state = STATE_EAT
	FrameAnim.play(_spriteCharacter, FrameAnim.names("eat_", 15, 1, 5, 1), 0.05, 1, func():
		_state = STATE_NONE
		_idle())


func _updateScore(score: float, hasAnim: bool) -> void:
	_score = score
	for m in _milestones:
		_updateMilestone(m, hasAnim)


func _getMilestone(itemID: int) -> Variant:
	for m in _milestones:
		if m.getItemID() == itemID:
			return m
	return null


func _getItemVelocity() -> float:
	return _imgLine.size.x / TIME_TO_MOVE_ITEM


func _updateMilestone(milestone, hasAnim: bool) -> void:
	if milestone == null:
		return
	var itemID: int = milestone.getItemID()
	var percents: Array = milestone.getPercents(_score)
	var isWaiting := false
	for i in percents.size():
		var percent: float = percents[i]
		if percent <= PERCENT_TO_SHOW:
			continue
		if percent >= PERCENT_TO_WAIT and percent < 1:
			isWaiting = true
		var item = _getItem(itemID, i)
		if item == null:
			item = _createItem(itemID, i)
		_updateItemPercent(itemID, item, percent, hasAnim)
	if isWaiting:
		_wait()


func _updateItemPercent(itemID: int, item: Sprite2D, percent: float, hasAnim: bool) -> void:
	var x := _getXByPercent(percent)
	var dx := absf(x - item.position.x)
	var duration := dx / _getItemVelocity()
	if hasAnim and item.visible and dx > 0:
		if item.has_meta(&"tween"):
			(item.get_meta(&"tween") as Tween).kill()
		var t := item.create_tween()
		item.set_meta(&"tween", t)
		var to := _cc(x, 0)
		if percent >= 1:
			t.tween_property(item, "position", to, duration)
			t.parallel().tween_property(item, "scale", Vector2.ZERO, duration)
			t.tween_callback(func():
				_eat(itemID)
				item.visible = false)
		else:
			t.tween_property(item, "position", to, duration)
	else:
		item.position = _cc(x, 0)
		item.visible = percent < 1


func _getItemKey(itemID: int, index: int) -> String:
	return str(itemID) + str(index)


func _getItem(itemID: int, index: int) -> Variant:
	return _items.get(_getItemKey(itemID, index))


func _createItem(itemID: int, i: int) -> Sprite2D:
	var item := Sprite2D.new()
	item.name = "item"
	item.texture = ResMgr.getFrame(ItemUtils.getItemImage(itemID))
	CCZOrder.addChild(_imgLine, item, 0 if itemID == ItemConstants.ITEM_ID.GEM else 1)
	item.position = _cc(_imgLine.size.x, 0)
	if itemID == ItemConstants.ITEM_ID.EVT03_TOKEN:
		item.rotation_degrees = 100
	_adjustItem(item)
	_items[_getItemKey(itemID, i)] = item
	return item


## the JS scales by the width ratio whenever either side is too big
func _adjustItem(item: Sprite2D) -> void:
	if item.texture == null:
		return
	var sz := item.texture.get_size()
	var scaleW := ITEM_WIDTH / sz.x
	var scaleH := ITEM_HEIGHT / sz.y
	if minf(scaleW, scaleH) < 1:
		item.scale = Vector2.ONE * scaleW


func _getXByPercent(percent: float) -> float:
	return _imgLine.size.x * (1 - percent) if percent < 1 else 0.0


func addMilestone(itemID: int, scores: Array) -> void:
	var m = _getMilestone(itemID)
	if m:
		m.setScores(scores)
	else:
		m = FreemodeData.MilestoneData.new(itemID, scores)
		_milestones.append(m)
	_updateMilestone(m, false)


func removeMilestone(itemID: int) -> void:
	var m = _getMilestone(itemID)
	_milestones = _milestones.filter(func(x): return x.getItemID() != itemID)
	if m == null:
		return
	for i in m.getScores().size():
		var key := _getItemKey(itemID, i)
		var item = _items.get(key)
		if item:
			item.queue_free()
			_items.erase(key)


func initMilestones(milestones: Array) -> void:
	_milestones = milestones


func initScore(score: float) -> void:
	_updateScore(score, false)


func setScore(score: float) -> void:
	_updateScore(score, true)


func reset() -> void:
	_updateScore(0, false)


func setDelegate(d) -> void:
	_delegate = d
