## Event30MapCell — ported from src/game/event/event30/view/Event30Map.js (Event30MapCell, layout Ccs.Event30MapCell)
## One plate with a cloche: open() lifts the cloche on a dish (item icon); highlight() lights matching dishes, whose
## icon then flies to the exchange milestone. Zero-size node, origin = the Cocos position.
class_name Event30MapCell
extends BaseNode

var _isOpened := false
var _index := -1
var _isHighLight := false
var _markGiftId: Dictionary = {}
var _itemId: int = 0

var _imgFx: Control
var _imgDish: Control
var _imgIcon: Control
var _spinePlate: EventSpine
var _spineCloche: EventSpine
var _fxBack: EventSpine
var _fxFront: EventSpine
var _holderCloche: Control
var _holderFxBack: Control
var _holderFxFront: Control
var _seq: Tween = null


static func create() -> Event30MapCell:
	var c := Event30MapCell.new()
	c._ctor()
	return c


func _ctor() -> void:
	syncAllChild(Ccs.Event30MapCell)
	size = Vector2.ZERO
	LayoutUtils.freezeAnchors(_rootNode)
	_imgFx = ui("_imgFx")
	_imgDish = ui("_imgDish")
	_imgIcon = _nodes.get("_imgIcon")
	_holderCloche = ui("_spineCloche")
	_holderFxBack = ui("_fxBack")
	_holderFxFront = ui("_fxFront")
	_spinePlate = EventSpine.attach(ui("_spinePlate"), Res.spine_event30_cloche, "idle", true)
	_fxBack = EventSpine.attach(_holderFxBack, Res.spine_event30_dish_fx, "back", true)
	_spineCloche = EventSpine.attach(_holderCloche, Res.spine_event30_cloche, "idle", true)
	_fxFront = EventSpine.attach(_holderFxFront, Res.spine_event30_dish_fx, "front", true)
	_imgFx.visible = false
	_spinePlate.setSkin("back")
	_spineCloche.setSkin("front")


func open(itemId: int, delayTime: float, callback: Callable) -> void:
	_isOpened = true
	_itemId = itemId
	_spinePlate.setAnimation(0, "open", false)
	_spineCloche.setAnimation(0, "open", false)
	_spineCloche.setCompleteListener(func(animName: String):
		if animName == "" or animName == "open":
			_holderCloche.visible = false
			_spineCloche.setAnimation(0, "idle", true)
			_spinePlate.setAnimation(0, "idle", true)
			_runSeq(0.15, _collectItem))
	_imgDish.visible = true
	Utility.reloadImageTexture(_imgDish, ItemUtils.getItemImage(itemId))
	_runSeq(delayTime, func():
		if callback.is_valid():
			callback.call())


## this.runAction(sequence(delayTime(d), callFunc(cb))); reset() stops them (stopAllActions)
func _runSeq(delay: float, cb: Callable) -> void:
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_callback(cb)
	set_meta(&"_tweens", get_meta(&"_tweens", []) + [t])


func _stopAllActions() -> void:
	for t in get_meta(&"_tweens", []):
		if t and t.is_valid():
			t.kill()
	set_meta(&"_tweens", [])


func adjust() -> void:
	if _imgIcon:
		EventUiUtils.fitMin(_imgIcon, 90, 90)


func setIndex(index: int) -> void:
	_index = index


func reset() -> void:
	if not _isOpened:
		return
	_stopAllActions()
	_isHighLight = false
	_imgDish.modulate.a = 1
	_imgDish.visible = false
	_holderFxFront.visible = false
	_holderFxBack.visible = false
	_imgFx.visible = false
	_holderCloche.visible = true
	playAction("reset")
	_isOpened = false


func highlight(markGiftId: Dictionary) -> void:
	_isHighLight = true
	_markGiftId = markGiftId
	_holderFxFront.visible = true
	_holderFxBack.visible = true
	_fxBack.setAnimation(0, "back", true)
	_fxFront.setAnimation(0, "front", true)
	var res: Dictionary = Event30Utils.TokenResouces.get(_itemId, {})
	var fxColor: Color = res.get("color", Color.RED)
	_imgFx.visible = true
	_imgFx.modulate = Color(fxColor, _imgFx.modulate.a)
	# playCCSAnimFx(0, null, 1, 0.5)
	if _action and _action.has_animation("fx"):
		_action.play("fx", -1, 0.5)


func getItemId() -> int:
	return _itemId


func _collectItem() -> void:
	if not _isHighLight:
		return
	var giftId = _markGiftId.get(_itemId)
	if not giftId:
		return
	var popup = Event30Manager.getInstance().getPopup()
	if not popup:
		return
	var milestone = popup.getMilestoneByGiftId(giftId)
	var desNode: Control = milestone.getNodeToken() if milestone else null
	if not desNode:
		return
	var fromPos := GameUtils.toNodeSpace(popup, GameUtils.getWorldPosition(self))
	var toPos := GameUtils.toNodeSpace(popup, GameUtils.getWorldPosition(desNode))
	var frames := [ItemUtils.getItemImage(_itemId)]
	ActionUtils.collectItems(popup, RewardActions.COLLECTING_ANIM_PREFIX + str(_itemId), frames, 1, fromPos, toPos,
		Callable(), 1, Vector2(80, 80), Vector2(50, 50), Callable(), Callable(), 0)
