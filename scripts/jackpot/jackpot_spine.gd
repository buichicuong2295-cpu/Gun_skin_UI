## JackpotSpine — src/game/jackpot/view/JackpotDragon.js (+ JackpotLion, JackpotTurtle): the spine jackpots of the
## dragon palace (DRAGON), the VIP gold room (LION) and the VIP platinum room (TURTLE). Same layout and logic as the
## crab (reward, hit coins, bubble, shield) but the spine stays in the middle: "appear" -> idle + the board pops,
## "disappear" when it leaves, a red flash when hit.
class_name JackpotSpine
extends JackpotCrab

const CONFIG := {
	JackpotInfo.SKIN.DRAGON: {"spine": Res.spine_dragon_palace_dragon_jackpot, "board": "dragon_jp_board_gold.png",
		"scale": 1.0, "spineY": 0.0, "boardY": null, "txt": Vector2(0.54, 0.53), "emo": "emo_RongJackpot.png", "size": 300.0},
	JackpotInfo.SKIN.LION: {"spine": Res.spine_kylin_cave_lion_jackpot, "board": "lion_jp_board_gold.png",
		"scale": 1.15, "spineY": -150.0, "boardY": 200.0, "txt": Vector2(0.53, 0.57), "emo": "emo_LanJackpot.png", "size": 260.0},
	JackpotInfo.SKIN.TURTLE: {"spine": Res.spine_turtle_island_turtle_jackpot, "board": "turtle_jp_board_gold.png",
		"scale": 1.4, "spineY": 0.0, "boardY": 250.0, "txt": Vector2(0.53, 0.55), "emo": "emo_RuaJackpot.png", "size": 200.0},
}

var skin := JackpotInfo.SKIN.DRAGON
var _cfg: Dictionary = {}
var _spine: SpineSprite = null


func _init(myRotation: int = 0, p_skin: int = JackpotInfo.SKIN.DRAGON) -> void:
	skin = p_skin
	_cfg = CONFIG.get(p_skin, CONFIG[JackpotInfo.SKIN.DRAGON])
	_blinkBoard = false
	super(myRotation)
	_adjust()


## _initSpine: the spine on _nodeJackpot (the crab sprite stays as an empty, hidden marker)
func _addSprite() -> void:
	_cfg = CONFIG.get(skin, CONFIG[JackpotInfo.SKIN.DRAGON])
	_shadow = Sprite2D.new()
	_shadow.visible = false
	CCZOrder.addChild(_nodeJackpot, _shadow, -1)
	_sprite = Sprite2D.new()
	_sprite.name = "_sprite"
	CCZOrder.addChild(_nodeJackpot, _sprite, 0)
	_spine = SpineUtils.createFromAtlas(_cfg["spine"])
	if _spine:
		_spine.name = "_spine"
		CCZOrder.addChild(_nodeJackpot, _spine, 0)
		_spine.get_animation_state().set_animation("idle", true, 0)
		_spine.animation_completed.connect(_onSpineCompleted)
	CCZOrder.setLocalZOrder(_imgBoard, 1)  # _initSpine: _imgBoard.setLocalZOrder(1)


## _adjust (Dragon / Lion / Turtle): board picture and places, the spine size
func _adjust() -> void:
	Utility.reloadImageTexture(_imgBoard, _cfg["board"])
	var turned := _myRotation != 0
	if _spine:
		_spine.scale = Vector2.ONE * float(_cfg["scale"])
		var sy: float = _cfg["spineY"]
		_spine.position = Vector2(0, -sy if not turned else sy)  # Cocos y up
	var by = _cfg["boardY"]
	if by == null:
		if turned:
			UIUtils.setCocosY(_imgBoard, 180)
	else:
		UIUtils.setCocosY(_imgBoard, -by if turned else by)
	var t: Vector2 = _cfg["txt"]
	_txtCoin.position = Vector2(_imgBoard.size.x * t.x, _imgBoard.size.y * (1 - t.y)) - _txtCoin.pivot_offset


func getRadius() -> float:
	return 150.0


func isAvailableHit() -> bool:
	return visible


func getSpine() -> SpineSprite:
	return _spine


func show_() -> void:
	visible = true
	removeBubble()
	_isTakingHit = false
	_imgBoard.visible = false
	_nodeJackpot.scale = Vector2.ONE
	_killAll(_nodeJackpot)
	_nodeJackpot.position = size * 0.5
	_nodeJackpot.visible = true
	if _spine:
		_spine.modulate = Color.WHITE
		_spine.rotation_degrees = _myRotation
		_spine.get_animation_state().set_animation("appear", false, 0)
	else:
		_alive()
	Sound.playSoundEffect(SoundEffects.wind_and_wave)


func _onSpineCompleted(_s, _st, entry) -> void:
	var a = entry.get_animation() if entry else null
	if a == null:
		return
	if a.get_name() == "appear":
		_alive()


## _alive: idle + the board pops (0 -> 1.2 -> 1); the spine jackpots do not walk
func _alive() -> void:
	_isAlive = true
	if _spine:
		_spine.get_animation_state().set_animation("idle", true, 0)
	_imgBoard.visible = true
	_killAll(_imgBoard)
	_imgBoard.scale = Vector2.ZERO
	var t := _imgBoard.create_tween()
	t.tween_property(_imgBoard, "scale", Vector2.ONE * 1.2, 0.3)
	t.tween_property(_imgBoard, "scale", Vector2.ONE, 0.2)
	_imgBoard.set_meta(&"tweens", [t])


func hide_() -> void:
	_isAlive = false
	_killAll(_nodeJackpot)
	if _spine:
		_spine.get_animation_state().set_animation("disappear", false, 0)
	var r := create_tween()
	r.tween_interval(1.2)
	r.tween_callback(reset)
	var b := _imgBoard.create_tween()
	b.tween_property(_imgBoard, "scale", _imgBoard.scale + Vector2(0.2, 0.2), 0.2)
	b.tween_property(_imgBoard, "scale", Vector2.ZERO, 0.3)
	_counting = false
	Sound.playSoundEffect(SoundEffects.torado)


## beHit: a red flash (ActionUtils.beHitAction, 0.3 s), boing, a coin
func beHit(bulletValue: float) -> void:
	if _isTakingHit or _spine == null:
		return
	_isTakingHit = true
	_spine.modulate = Color.WHITE
	var t := _spine.create_tween()
	t.tween_property(_spine, "modulate", Color(1, 0.3, 0.3), 0.15)
	t.tween_property(_spine, "modulate", Color.WHITE, 0.15)
	t.tween_interval(0.2)
	t.tween_callback(func(): _isTakingHit = false)
	Sound.playSoundEffect(SoundEffects.boing)
	dropCoin(bulletValue)


func createBubble() -> void:
	removeBubble()
	_bubble = Sprite2D.new()
	_bubble.name = "bubble_jackpot"
	_bubble.texture = ResMgr.getFrame("room_Bubble2.png")
	CCZOrder.addChild(_nodeJackpot, _bubble, 0)  # under the board (z 1)
	var target: float = _cfg["size"] * float(_cfg["scale"])
	var s := target / _bubble.texture.get_size().x if _bubble.texture else 1.0
	_bubble.scale = Vector2.ONE * s
	var t := _bubble.create_tween()
	t.tween_property(_bubble, "scale", Vector2.ONE * (s + 0.3), 0.2)
	t.tween_property(_bubble, "scale", Vector2.ONE * (s - 0.2), 0.2)
	t.tween_property(_bubble, "scale", Vector2.ONE * s, 0.1)


func shieldUp() -> void:
	AntiBombFx.shieldUp(_nodeJackpot, Vector2.ZERO)


func emoTroll() -> void:
	AntiBombFx.emoTroll(_nodeJackpot, _cfg["emo"], Vector2.ZERO, 0.0, getPos().x >= RoomUtil.WIN_SIZE.x * 0.5)
