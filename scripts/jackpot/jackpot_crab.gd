## JackpotCrab — src/game/jackpot/view/Jackpot.js + JackpotCrab.js (layout Res.jp_crab_ccs): the golden crab jackpot of
## the normal room. A tornado brings it in (squash / spin / drop), it walks left-right with its reward board, bounces
## and drops coins when hit, is caught into a bubble flying to the winner, or leaves in a tornado.
## Lives in imageInGame (logic space, the board turn included); the crab and its board stay upright.
## As a tracker (hồng tâm) target it answers the fish calls the room makes (Jackpot.js: getHordeId, isValid,
## getPosAutoFire2, getPosLineAutoFire, canTarget, showSpriteHongTam, isTouchOn).
## TODO(GĐ2): Ship skin, earn-gold label (InteractAni).
class_name JackpotCrab
extends BaseNode

const SWIM_FRAMES := 20
const ANIM_EARN_GOLD_DURATION := 30  # frames

var _imgTorado: Control
var _imgBoard: Control
var _nodeJackpot: Control
var _sprite: Sprite2D
var _shadow: Sprite2D
var _bubble: Sprite2D = null
var _txtCoin: CustomRichText
var _spriteScale := 1.0 / 0.7
var _velocity := 2.0
var _minX := 0.0
var _maxX := 640.0
var _isAlive := false
var _isTakingHit := false
var _moving := false
var _myRotation := 0
var _gold := 0.0
var _desGold := 0.0
var _unit := 1.0
var _boardCnt := 1
var _boardTimer := 0.0
var _updateTimer := 0.0
var _counting := false
var _blinkBoard := true  # the crab board alternates jp_reward_board_1 / 2 (not the spine jackpots)


func _init(myRotation: int = 0) -> void:
	super()
	name = "_jackpot"
	_myRotation = myRotation
	syncAllChild(Res.jp_crab_ccs)
	_imgTorado = ui("_imgTorado")
	_imgBoard = ui("_imgBoard")
	_nodeJackpot = ui("_nodeJackpot")
	_imgTorado.visible = false
	_addSprite()
	_addTxtCoin()
	visible = false


func _addSprite() -> void:
	var frame0 := ResMgr.getFrame("CuaGold_JP_00000.png")
	_shadow = Sprite2D.new()
	_shadow.name = "_shadow"
	_shadow.texture = frame0
	_shadow.scale = Vector2.ONE * _spriteScale * 0.9
	_shadow.modulate = Color(0, 0, 0, 150 / 255.0)
	_shadow.position = Vector2(0, 35 if _myRotation != 0 else -35)  # (0, -35) / (0, 35) Cocos
	_shadow.rotation_degrees = _myRotation
	_shadow.visible = false
	CCZOrder.addChild(_nodeJackpot, _shadow, -1)
	_sprite = Sprite2D.new()
	_sprite.name = "_sprite"
	_sprite.texture = frame0
	_sprite.rotation_degrees = _myRotation
	_sprite.scale = Vector2.ONE * _spriteScale
	CCZOrder.addChild(_nodeJackpot, _sprite, 0)
	var h := frame0.get_size().y if frame0 else 200.0
	CCZOrder.setLocalZOrder(_imgBoard, 1)  # _initCCS: _imgBoard.setLocalZOrder(1)
	UIUtils.setCocosPosition(_imgBoard, Vector2(0, h * 0.4 * _spriteScale))
	_minX = h * 0.5 * _spriteScale
	_maxX = RoomUtil.WIN_SIZE.x - _minX


func _addTxtCoin() -> void:
	# one line (number + gold icon) centred on the board: a big reward is wider than the board, a wrap would drop the
	# icon to a second line; the wider box keeps the centred line from overflowing to the right
	_txtCoin = CustomRichText.create("", Vector2(_imgBoard.size.x * 2, _imgBoard.size.y), Utility.getNumberFont(), 45)
	_txtCoin.autowrap_mode = TextServer.AUTOWRAP_OFF
	_imgBoard.add_child(_txtCoin)
	_txtCoin.pivot_offset = _txtCoin.size * 0.5
	_txtCoin.position = Vector2(_imgBoard.size.x * 0.54, _imgBoard.size.y * (1 - 0.53)) - _txtCoin.pivot_offset
	_imgBoard.rotation_degrees = _myRotation
	if _myRotation != 0:
		UIUtils.setCocosY(_imgBoard, -140)


## the crab position on the board (Cocos, imageInGame)
func getPos() -> Vector2:
	return Vector2(_nodeJackpot.position.x, size.y - _nodeJackpot.position.y)


func getTrackerPos() -> Vector2:
	return getPos() + Vector2(_sprite.position.x, -_sprite.position.y)


func getRadius() -> float:
	return 150.0


func isAlive() -> bool:
	return _isAlive


func isAvailableHit() -> bool:
	return visible and _sprite.visible


# ──────────────────────── Tracker target (Jackpot.js, the fish API of the room) ────────────────────────

var spriteHongTam: Sprite2D = null
var idPosTarget := 0
## Jackpot.getHordeId: the jackpot horde of the wave
var hordeId: int:
	get:
		return JackpotInfo.getInstance().getId()


func isValid(_rect: Rect2 = Rect2()) -> bool:
	return isAlive()


func canTarget(_inFreeze: bool = false) -> bool:
	return true


func getPosAutoFire2(_rect: Rect2 = Rect2(), _inFreeze: bool = false) -> Variant:
	return getTrackerPos()


func getPosLineAutoFire(_rect: Rect2 = Rect2()) -> Variant:
	return getTrackerPos()


## the marker spins and pulses on the crab (child of the crab node: it follows the walk)
func showSpriteHongTam(value: bool, _touchPoint = null, _s: float = 1.0) -> void:
	if spriteHongTam:
		spriteHongTam.visible = value
	elif value:
		spriteHongTam = Sprite2D.new()
		spriteHongTam.name = "spriteHongTam"
		spriteHongTam.texture = ResMgr.getFrame("common_icon_HongTam.png")
		spriteHongTam.scale = Vector2.ONE * 0.8
		spriteHongTam.position = _sprite.position
		# Jackpot.addChild(spriteHongTam, 1): over the whole _nodeJackpot -> here after its board (z 1), under the flash
		CCZOrder.addChild(_nodeJackpot, spriteHongTam, 1)
		var spin := spriteHongTam.create_tween().set_loops()
		spin.tween_property(spriteHongTam, "rotation_degrees", 180.0, 2.0).as_relative()
		var pulse := spriteHongTam.create_tween().set_loops()
		pulse.tween_property(spriteHongTam, "scale", Vector2.ONE * 1.2, 1.0)
		pulse.tween_property(spriteHongTam, "scale", Vector2.ONE * 0.8, 1.0)


## isTouchOn(location): the touch (logic space) in the box around the crab picture (wider than tall, more above)
func isTouchOn(location) -> bool:
	if location == null or not isAvailableHit():
		return false
	var sz := _sprite.texture.get_size() * _sprite.scale if _sprite.texture else Vector2.ONE * getRadius()
	var p := getTrackerPos()
	var minY := p.y - sz.y * 0.3
	var maxY := minY + sz.y * 1.3
	if _myRotation != 0:  # the board turned: the box mirrored in logic space
		maxY = p.y + sz.y * 0.6
		minY = maxY - sz.y * 1.4
	return location.x >= p.x - sz.x * 0.65 and location.x <= p.x + sz.x * 0.65 and location.y >= minY and location.y <= maxY


# ──────────────────────── Show / hide ────────────────────────

func show_() -> void:
	visible = true
	removeBubble()
	_isTakingHit = false
	_velocity = absf(_velocity)
	_imgBoard.visible = false
	_nodeJackpot.scale = Vector2.ONE
	_killAll(_nodeJackpot)
	_nodeJackpot.position = size * 0.5
	_nodeJackpot.visible = true
	_imgTorado.position = _nodeJackpot.position - _imgTorado.pivot_offset
	_killAll(_sprite)
	_sprite.position = Vector2.ZERO
	_sprite.modulate = Color.WHITE
	_showTorado(40 / 30.0, 30 / 30.0)
	_showCrab()
	Sound.playSoundEffect(SoundEffects.wind_and_wave)


func _showTorado(stay: float, spin: float) -> void:
	_imgTorado.visible = true
	_imgTorado.modulate.a = 0
	_imgTorado.rotation_degrees = 0
	_killAll(_imgTorado)
	var t := _imgTorado.create_tween()
	t.tween_property(_imgTorado, "modulate:a", 1.0, 10 / 30.0)
	t.tween_interval(stay)
	t.tween_property(_imgTorado, "modulate:a", 0.0, 10 / 30.0)
	t.tween_callback(func(): _imgTorado.visible = false)
	var r := _imgTorado.create_tween()
	r.tween_property(_imgTorado, "rotation_degrees", 720.0, spin * 2).as_relative()
	_imgTorado.set_meta(&"tweens", [t, r])


## the crab drops in: spins 3 turns, squashes back to its size, the swim frames loop
func _showCrab() -> void:
	var delay := 0.5
	_sprite.visible = false
	_shadow.visible = false
	var s := _sprite.create_tween()
	s.tween_interval(delay)
	s.tween_callback(func():
		_sprite.visible = true
		_sprite.rotation_degrees = _myRotation
		_sprite.scale = Vector2.ONE * 0.2)
	var steps := [[10, Vector2(0.4, 1.6)], [7, Vector2(1.4, 0.8)], [5, Vector2(0.8, 1.4)], [5, Vector2(1.2, 0.9)],
		[5, Vector2(0.95, 1.05)], [3, Vector2.ONE * _spriteScale]]
	for st in steps:
		s.tween_property(_sprite, "scale", st[1], st[0] / 30.0)
	s.tween_callback(_alive)
	var rot := _sprite.create_tween()
	rot.tween_interval(delay)
	rot.tween_property(_sprite, "rotation_degrees", _myRotation + 1080.0, 0.5).from(float(_myRotation))
	var sign_ := -1.0 if _myRotation != 0 else 1.0  # Cocos y up; reversed on the turned board
	var mv := _sprite.create_tween()
	mv.tween_interval(delay)
	mv.tween_callback(func(): _sprite.position = Vector2(0, 70 * sign_))
	mv.tween_property(_sprite, "position", Vector2(0, -710 * sign_), 10 / 30.0)
	mv.tween_property(_sprite, "position", Vector2.ZERO, 7 / 30.0)
	_sprite.set_meta(&"tweens", [s, rot, mv])
	var frames := FrameAnim.names("CuaGold_JP_", SWIM_FRAMES, 1, 5)
	FrameAnim.play(_sprite, frames, 2 / 30.0, 0)
	FrameAnim.play(_shadow, frames, 2 / 30.0, 0)


func _alive() -> void:
	_isAlive = true
	_imgBoard.visible = true
	_killAll(_imgBoard)
	_imgBoard.scale = Vector2.ZERO
	var t := _imgBoard.create_tween()
	t.tween_property(_imgBoard, "scale", Vector2.ONE * 0.8, 0.3)
	t.tween_property(_imgBoard, "scale", Vector2.ONE * 0.6, 0.2)
	_imgBoard.set_meta(&"tweens", [t])
	_shadow.visible = true
	_moving = true


func hide_() -> void:
	_isAlive = false
	_moving = false
	_killAll(_nodeJackpot)
	_imgTorado.position = _nodeJackpot.position - _imgTorado.pivot_offset
	_showTorado(5 / 30.0, 40 / 30.0)
	var s := _sprite.create_tween()
	s.tween_interval(5 / 30.0)
	s.tween_property(_sprite, "scale", Vector2(1.2, 0.8), 10 / 30.0)
	s.tween_property(_sprite, "scale", Vector2(0.4, 1.4), 5 / 30.0)
	s.tween_property(_sprite, "scale", Vector2.ZERO, 5 / 30.0)
	s.tween_callback(reset)
	var sign_ := -1.0 if _myRotation != 0 else 1.0
	var mv := _sprite.create_tween()
	mv.tween_interval(5 / 30.0)
	mv.tween_property(_sprite, "position", Vector2(0, 10 * sign_), 10 / 30.0)
	mv.tween_property(_sprite, "position", Vector2(0, -290 * sign_), 5 / 30.0)
	mv.tween_property(_sprite, "position", Vector2(0, 10 * sign_), 5 / 30.0)
	_shadow.visible = false
	var b := _imgBoard.create_tween()
	b.tween_property(_imgBoard, "scale", _imgBoard.scale + Vector2(0.2, 0.2), 0.2)
	b.tween_property(_imgBoard, "scale", Vector2.ZERO, 0.3)
	_counting = false
	Sound.playSoundEffect(SoundEffects.torado)


func reset() -> void:
	visible = false
	_killAll(_sprite)
	_moving = false


# ──────────────────────── Hit / caught ────────────────────────

## beHit(bulletValue): squash, jump up 30 px, red tint (0.3 s), boing, a coin pops out
func beHit(bulletValue: float) -> void:
	if _isTakingHit:
		return
	_isTakingHit = true
	_sprite.modulate = Color.WHITE
	_sprite.scale = Vector2.ONE * _spriteScale
	var sign_ := -1.0 if _myRotation != 0 else 1.0
	var t := _sprite.create_tween().set_parallel()
	t.tween_property(_sprite, "scale", Vector2(_spriteScale - 0.1, _spriteScale + 0.1), 0.15)
	t.tween_property(_sprite, "position:y", -30 * sign_, 0.15)
	t.tween_property(_sprite, "modulate", Color(0.5, 0, 0), 0.15)
	t.chain().tween_property(_sprite, "scale", Vector2.ONE * _spriteScale, 0.15)
	t.tween_property(_sprite, "position:y", 0.0, 0.15)
	t.tween_property(_sprite, "modulate", Color.WHITE, 0.15)
	t.chain().tween_callback(func(): _isTakingHit = false)
	Sound.playSoundEffect(SoundEffects.boing)
	dropCoin(bulletValue)


## dropCoin: a spinning coin jumps out of the crab and fades (Jackpot.showItemDrop without a target)
func dropCoin(amount: float) -> void:
	if amount <= 0:
		return
	var coin := Sprite2D.new()
	coin.name = "coin"
	coin.scale = Vector2.ONE * 2.6
	coin.z_index = 2
	add_child(coin)
	var from := _nodeJackpot.position + _sprite.position
	coin.position = from
	FrameAnim.play(coin, FrameAnim.names("xu_", 30, 1, 5), 1 / 30.0, 0)
	var dx := (randi() % 100 + 50.0) * (-1 if randi() % 2 == 0 else 1)
	var dy := (randi() % 50 + 25.0) * (-1 if randi() % 2 == 0 else 1)
	var to := from + Vector2(dx, dy) * 1.5
	to.x = clampf(to.x, 20, size.x - 20)
	to.y = clampf(to.y, 20, size.y - 20)
	var h := float(randi() % 20 + 30)
	var t := coin.create_tween()
	t.tween_method(func(k: float): coin.position = from.lerp(to, k) + Vector2(0, -h * 4 * k * (1 - k)), 0.0, 1.0, 20 / 30.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(0.5)
	t.tween_method(func(k: float): coin.position = to + Vector2(0, -(h / 2) * 4 * k * (1 - k)), 0.0, 1.0, 6 / 30.0)
	t.tween_property(coin, "modulate:a", 0.0, 0.5)
	t.tween_callback(coin.queue_free)


## beCaught(globalPos): into a bubble, then it shrinks flying to the winner (0.5 s wait, 1 s)
func beCaught(globalPos: Vector2) -> void:
	_isAlive = false
	_moving = false
	_counting = false
	_killAll(_nodeJackpot)
	_killAll(_sprite)
	createBubble()
	_runCaughtAction(get_global_transform_with_canvas().affine_inverse() * globalPos)
	Sound.playSoundEffect(SoundEffects.coin_eat)
	Sound.playSoundEffect(SoundEffects.coin_collect_jackpot)


func beCaughtByOtherRoom() -> void:
	_isAlive = false
	_moving = false
	_counting = false
	_killAll(_sprite)
	createBubble()
	_runCaughtAction(Vector2(size.x * 0.5, size.y * (1 - 1.2)))
	Sound.playSoundEffect(SoundEffects.coin_collect_jackpot)


func createBubble() -> void:
	removeBubble()
	_bubble = Sprite2D.new()
	_bubble.name = "bubble_jackpot"
	_bubble.texture = ResMgr.getFrame("room_Bubble2.png")
	CCZOrder.addChild(_nodeJackpot, _bubble, 0)  # getNodeJackpot().addChild(bubble): under the board (z 1)
	var target := maxf(_sprite.texture.get_size().y * _sprite.scale.y, _sprite.texture.get_size().x * _sprite.scale.x) if _sprite.texture else 200.0
	var s := target / _bubble.texture.get_size().x if _bubble.texture else 1.0
	_bubble.scale = Vector2.ONE * s
	var t := _bubble.create_tween()
	t.tween_property(_bubble, "scale", Vector2.ONE * (s + 0.3), 0.2)
	t.tween_property(_bubble, "scale", Vector2.ONE * (s - 0.2), 0.2)
	t.tween_property(_bubble, "scale", Vector2.ONE * s, 0.1)


func removeBubble() -> void:
	if _bubble:
		_bubble.queue_free()
		_bubble = null


func _runCaughtAction(local: Vector2) -> void:
	var t := _nodeJackpot.create_tween()
	t.tween_interval(0.5)
	t.tween_property(_nodeJackpot, "position", local, 1.0)
	t.parallel().tween_property(_nodeJackpot, "scale", Vector2(0.1, 0.1), 1.0)
	t.tween_callback(func():
		removeBubble()
		_nodeJackpot.visible = false
		reset()
		_nodeJackpot.scale = Vector2.ONE
		_nodeJackpot.position = size * 0.5)
	_nodeJackpot.set_meta(&"tweens", [t])


# ──────────────────────── Reward ────────────────────────

## setReward(reward): counts up over 30 frames when it grows while alive
func setReward(reward: float, ignoreAnim: bool = false) -> void:
	var dt := reward - _desGold
	if ignoreAnim or not isAlive() or dt <= 0:
		_gold = reward
		_desGold = reward
		_setRewardString(reward)
		return
	_desGold = reward
	_unit = roundf((_desGold - _gold) / ANIM_EARN_GOLD_DURATION)
	_counting = true


## TEXT_CONSTANT.RICH_TEXT.ITEM_FORMAT: yellow number + gold icon
func _setRewardString(reward: float) -> void:
	_txtCoin.setString("<stroke = 2;#000000><color = #FFFF00>%s</color></stroke> <scale = 0.75><image = common_gold.png></image></scale>" % MeowUtils.formatNumber(reward, 15, true))


func _highlightGold() -> void:
	var t := _txtCoin.create_tween()
	t.tween_property(_txtCoin, "scale", Vector2.ONE * 1.15, 0.15)
	t.tween_property(_txtCoin, "scale", Vector2.ONE * 1.2, 0.15)
	t.tween_interval(0.5)
	t.tween_property(_txtCoin, "scale", Vector2.ONE, 0.3)


func _process(dt: float) -> void:
	if not visible:
		return
	if _moving and not _isTakingHit:
		_nodeJackpot.position.x += _velocity * dt * 60.0
		if _nodeJackpot.position.x >= _maxX:
			_nodeJackpot.position.x = _maxX
			_velocity *= -1
		elif _nodeJackpot.position.x <= _minX:
			_nodeJackpot.position.x = _minX
			_velocity *= -1
	if _isAlive:
		# the reward board blinks (jp_reward_board_1 / 2 every 0.1 s)
		_boardTimer += dt
		if _blinkBoard and _boardTimer >= 0.1:
			_boardTimer = 0
			Utility.reloadImageTexture(_imgBoard, "jp_reward_board_%d.png" % _boardCnt)
			_boardCnt = 2 if _boardCnt == 1 else 1
		# Jackpot._updateReward: ask the server for the reward every interval
		if JackpotInfo.getInstance().canUpdateReward():
			JackpotInfo.getInstance().setReward(JackpotInfo.getInstance().getReward())  # resets the interval clock
			JackpotInfo.getInstance().sendJackpotInfo()
	if _counting:
		_gold += _unit
		if _gold >= _desGold:
			_gold = _desGold
			_counting = false
			_setRewardString(_gold)
			_highlightGold()
		else:
			_setRewardString(_gold)


static func _killAll(n: Node) -> void:
	for t in n.get_meta(&"tweens", []):
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
	n.set_meta(&"tweens", [])


# ──────────────────────── Anti-bomb (FishAntiBombBehavior on Jackpot) ────────────────────────

## the jackpot is protected when its type (21) is in CONSTANTS ANTI_BOMB_FISH_IDS
func isAntiBomb() -> bool:
	var ids: Array = LobbyModule.getInstance()._data.get("ANTI_BOMB_FISH_IDS", [])
	return ids.has(RoomConstants.FishType.JACKPOT)


func isAntiShock() -> bool:
	return isAntiBomb()


## _getParentForShield: _nodeJackpot (the crab at its origin)
func shieldUp() -> void:
	AntiBombFx.shieldUp(_nodeJackpot, _sprite.position)


func hasShield() -> bool:
	return _nodeJackpot.get_node_or_null("nodeShield") != null


func emoTroll() -> void:
	AntiBombFx.emoTroll(_nodeJackpot, "emo_CuaJackpot.png", _sprite.position, 0.0, getPos().x >= RoomUtil.WIN_SIZE.x * 0.5)


# ──────────────────────── Electrocuted (electric eel lines) ────────────────────────

var effectElectrocuted: Sprite2D = null
var _electrocutedTween: Tween = null


## Jackpot.electrocuted(color): the ElecHit flash on the crab for 0.5 s, then it fades
func electrocuted(color: Color) -> void:
	if effectElectrocuted == null:
		effectElectrocuted = Sprite2D.new()
		effectElectrocuted.name = "effectElectrocuted"
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		effectElectrocuted.material = m
		CCZOrder.addChild(_nodeJackpot, effectElectrocuted, 100)  # Jackpot.addChild(effectElectrocuted, 100)
	effectElectrocuted.position = _sprite.position
	if _electrocutedTween and _electrocutedTween.is_valid():
		_electrocutedTween.kill()
	effectElectrocuted.visible = true
	effectElectrocuted.modulate = Color(color, 1.0)
	var frames := FrameAnim.names("ElecHit_", 56, 2, 5, 2)
	FrameAnim.play(effectElectrocuted, frames, 0.5 / maxi(frames.size(), 1), 0)
	var t := create_tween()
	_electrocutedTween = t
	t.tween_interval(0.5)
	t.tween_property(effectElectrocuted, "modulate:a", 0.0, 0.2)
	t.tween_callback(func(): effectElectrocuted.visible = false)
