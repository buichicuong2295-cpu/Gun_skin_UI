## GuiBCResultEffect — ported from src/game/mini-game/menu/baucua/ui/GuiBCResultEffect.js
## Result of a Bầu Cua round: 3 gacha balls pop, the 3 animals come out frame by frame (keyframe tables in
## BCResultFrames, 1/60 s per frame), pairs / triples fuse (x2 / x3 with glow, stars, fireworks), then each result
## flies to its bet card (BCModule.onActionResultMoveToCardDone). Node2D: children use Cocos coordinates (y up) of
## this node, flipped (x, -y).
class_name GuiBCResultEffect
extends Node2D

const X1 := 1
const X2 := 2
const X3 := 3
const FRAME := 1.0 / 60.0
const CARD_FILES := ["GachaIcon_1.png", "GachaIcon_2.png", "GachaIcon_3.png", "GachaIcon_4.png", "GachaIcon_5.png",
	"GachaIcon_6.png"]

var nodeGlow00: Node2D
var nodeGlow01: Node2D
var nodeGlow02: Node2D
var nodeGlowFusion: Node2D = null
var spriteResult00: Sprite2D
var spriteResult01: Sprite2D
var spriteResult02: Sprite2D
var spriteResultFusion: Sprite2D = null
var _spineBalls: Array = []
var resultType := X1
## card positions in this node (Godot local)
var listCardsPositions: Array = []
var listResults: Array = []


func _init() -> void:
	name = "GuiBCResultEffect"
	nodeGlow00 = _node(BCResultFrames.ZORDER_NODE_GLOW)
	nodeGlow01 = _node(BCResultFrames.ZORDER_NODE_GLOW)
	nodeGlow02 = _node(BCResultFrames.ZORDER_NODE_GLOW)
	spriteResult00 = _sprite(BCResultFrames.ZORDER_NODE_HOT_BAU_CUA)
	spriteResult01 = _sprite(BCResultFrames.ZORDER_NODE_HOT_BAU_CUA)
	spriteResult02 = _sprite(BCResultFrames.ZORDER_NODE_HOT_BAU_CUA)
	for i in 3:
		var sp := SpineUtils.createFromAtlas(Res.spine_minigames_gachanimal_ball)
		if sp:
			sp.visible = false
			sp.scale = Vector2.ONE * 0.7
			sp.get_animation_state().set_time_scale(1.5)
			add_child(sp)
		_spineBalls.append(sp)


func _node(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	add_child(n)
	return n


func _sprite(z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.z_index = z
	add_child(s)
	return s


static func _p(v: Vector2) -> Vector2:
	return Vector2(v.x, -v.y)


## Cocos rotationSkewX / Y -> Node2D: the x axis turns by rotY, the y axis by rotX
static func _rot(s: Node2D, rx: float, ry: float) -> void:
	s.rotation = deg_to_rad(ry)
	s.skew = deg_to_rad(rx - ry)


## setSpriteFrame + anchor (0.5, 0.2)
static func _setFrame(s: Sprite2D, frame: String) -> void:
	s.texture = ResMgr.getFrame(frame)
	s.centered = false
	var sz := s.texture.get_size() if s.texture else Vector2.ZERO
	s.offset = Vector2(-0.5 * sz.x, -(1.0 - 0.2) * sz.y)


static func getSpriteResultFileName(result: int) -> String:
	return CARD_FILES[result] if result >= 0 and result < CARD_FILES.size() else "Xingau_Nai.png"


## setListCardsPositions(world positions, Cocos)
func setListCardsPositions(worldPositions: Array) -> void:
	for w in worldPositions:
		var g := Vector2(w.x, GameUtils.getWinSize(self).y - w.y)
		listCardsPositions.append(get_global_transform().affine_inverse() * g)


func setResultType(t: int) -> void:
	resultType = t


func getBallSkin() -> String:
	var skins := ["gacha_green", "gacha_red", "gacha_yellow"]
	skins.shuffle()
	return skins[0]


func doActionShowResult(results: Array, type: int) -> void:
	if results.size() != 3:
		return
	var xs := [-210, 10, 230]
	for i in 3:
		var sp: SpineSprite = _spineBalls[i]
		if sp:
			sp.visible = true
			sp.get_skeleton().set_skin_by_name(getBallSkin())
			sp.get_skeleton().set_slots_to_setup_pose()
			sp.get_animation_state().set_animation("idle", false, 0)
			sp.position = _p(Vector2(xs[i], -20))
	var t := create_tween()
	t.tween_interval(0.7)
	t.tween_callback(func():
		showAnimals(results, type)
		for sp in _spineBalls:
			if sp:
				sp.visible = false)


## run cb(frame) every 1/60 s for n frames, then done
func _frames(node: Node, n: int, cb: Callable, done: Callable = Callable()) -> void:
	var t := node.create_tween()
	for i in n:
		t.tween_callback(cb.bind(i))
		t.tween_interval(FRAME)
	if done.is_valid():
		t.tween_callback(done)


static func _at(l: Array, i: int) -> Variant:
	return l[i] if i >= 0 and i < l.size() else null


func _apply(s: Node2D, pos: Variant, scale_v: Variant, alpha: Variant, scaleMul: float = 1.0, rot: Variant = null) -> void:
	if pos != null:
		s.position = _p(pos)
	if scale_v != null:
		s.scale = scale_v * scaleMul
	if rot != null:
		_rot(s, rot.x, rot.y)
	if alpha != null:
		s.modulate.a = alpha / 255.0


func showAnimals(results: Array, type: int) -> void:
	listResults = results
	setResultType(type)
	visible = true
	if spriteResultFusion:
		spriteResultFusion.modulate.a = 0
		_clear(spriteResultFusion)
		_clear(nodeGlowFusion)
	var sprites := [spriteResult00, spriteResult01, spriteResult02]
	var starts := [Vector2(-50, 10), Vector2(-5, 3), Vector2(71, 12)]
	var glows := [nodeGlow00, nodeGlow01, nodeGlow02]
	var glowPos := [Vector2(-201, 27), Vector2(-4, 25), Vector2(185, 25)]
	for i in 3:
		var s: Sprite2D = sprites[i]
		_setFrame(s, getSpriteResultFileName(results[i]))
		s.modulate.a = 0
		s.scale = Vector2.ONE * 0.2
		_rot(s, 0, 0)
		s.position = _p(starts[i])
		glows[i].position = _p(glowPos[i])
		_clear(glows[i])
	_frames(spriteResult00, BCResultFrames.TOTAL_FRAME_EFFECT_SPR, func(f):
		_apply(spriteResult00, _at(BCResultFrames.LIST_POS_XINGAU_1, f), _at(BCResultFrames.LIST_SCALE_XINGAU_1, f), _at(BCResultFrames.LIST_ANPHA_XINGAU_1, f), 1.3),
		func(): _fadeTo(nodeGlow00, 1.0 / 6.0, 255))
	_frames(spriteResult01, BCResultFrames.TOTAL_FRAME_EFFECT_SPR, func(f):
		_apply(spriteResult01, _at(BCResultFrames.LIST_POS_XINGAU_2, f), _at(BCResultFrames.LIST_SCALE_XINGAU_2, f), _at(BCResultFrames.LIST_ANPHA_XINGAU_2, f), 1.3),
		func(): _fadeTo(nodeGlow01, 1.0 / 6.0, 255))
	var finish: Callable
	match resultType:
		X2:
			finish = showDoubleCardResult
		X3:
			finish = showTrippleCardResult
		_:
			finish = moveToCard
	_frames(spriteResult02, BCResultFrames.TOTAL_FRAME_EFFECT_SPR, func(f):
		_apply(spriteResult02, _at(BCResultFrames.LIST_POS_XINGAU_3, f), _at(BCResultFrames.LIST_SCALE_XINGAU_3, f), _at(BCResultFrames.LIST_ANPHA_XINGAU_3, f), 1.3),
		func():
			_fadeTo(nodeGlow02, 1.0 / 6.0, 255)
			var t := spriteResult02.create_tween()
			t.tween_interval(0.6)
			t.tween_callback(finish))
	var snd := spriteResult00.create_tween()
	snd.tween_interval(0.15)
	snd.tween_callback(func(): Sound.playSoundEffect(SoundEffects.bc_khui))
	doAnimGlow(nodeGlow00)
	doAnimGlow(nodeGlow01)
	doAnimGlow(nodeGlow02)


func _fadeTo(n: CanvasItem, d: float, a: float) -> void:
	n.create_tween().tween_property(n, "modulate:a", a / 255.0, d)


static func _clear(n: Node) -> void:
	if n:
		for c in n.get_children():
			c.queue_free()


func _ensureFusion() -> void:
	if nodeGlowFusion == null:
		nodeGlowFusion = Node2D.new()
		add_child(nodeGlowFusion)
	if spriteResultFusion == null:
		spriteResultFusion = Sprite2D.new()
		spriteResultFusion.modulate.a = 0
		add_child(spriteResultFusion)


func showDoubleCardResult() -> void:
	_ensureFusion()
	_clear(nodeGlow00)
	_clear(nodeGlow01)
	_clear(nodeGlow02)
	var h1 := spriteResult01.texture.get_size().y if spriteResult01.texture else 0.0
	# Cocos position: (spriteResult00.x + 100, spriteResult01.y + height * 0.3)
	spriteResultFusion.position = Vector2(spriteResult00.position.x + 100, spriteResult01.position.y - h1 * 0.3)
	spriteResultFusion.texture = spriteResult01.texture
	_frames(spriteResult00, BCResultFrames.TOTAL_FRAME_FUSION_x2, func(f):
		_apply(spriteResult00, _at(BCResultFrames.LIST_POS_XINGAU_FUSION01, f), null, _at(BCResultFrames.LIST_ANPHA_XINGAU_FUSION01, f), 1.0,
			_at(BCResultFrames.LIST_ROTATE_XINGAU_FUSION01, f)))
	_frames(spriteResult01, BCResultFrames.TOTAL_FRAME_FUSION_x2, func(f):
		_apply(spriteResult01, _at(BCResultFrames.LIST_POS_XINGAU_FUSION02, f), null, _at(BCResultFrames.LIST_ANPHA_XINGAU_FUSION02, f), 1.0,
			_at(BCResultFrames.LIST_ROTATE_XINGAU_FUSION02, f)))
	var fusion := spriteResultFusion
	_frames(fusion, BCResultFrames.TOTAL_FRAME_FUSION_x2, func(f):
		if f == BCResultFrames.FRAME_SHOW_ANIM_GLOW_FUSIONX2_1:
			animFusionWheeGlow()
			Sound.playSoundEffect(SoundEffects.bc_x2)
		elif f == BCResultFrames.FRAME_SHOW_ANIM_GLOW_FUSIONX2_2:
			doAnimGlow(nodeGlowFusion)
		_apply(fusion, null, _at(BCResultFrames.LIST_SCALE_XINGAU_FUSION, f), _at(BCResultFrames.LIST_ANPHA_XINGAU_FUSION, f)),
		func():
			var sz := fusion.texture.get_size() if fusion.texture else Vector2.ZERO
			var t := fusion.create_tween()
			t.tween_callback(func(): createAnimStarFireWorks(Vector2(sz.x * 0.34, sz.y * 0.55), fusion).scale = Vector2.ONE * 0.8)
			t.tween_interval(1.0 / 6.0)
			t.tween_callback(func(): createAnimStarFireWorks(Vector2(sz.x * 0.73, sz.y * 0.66), fusion).scale = Vector2.ONE * 0.6)
			t.tween_interval(0.5)
			t.tween_callback(moveToCard))


func showTrippleCardResult() -> void:
	_ensureFusion()
	_clear(nodeGlow00)
	_clear(nodeGlow01)
	_clear(nodeGlow02)
	var h1 := spriteResult01.texture.get_size().y if spriteResult01.texture else 0.0
	spriteResultFusion.position = Vector2(spriteResult01.position.x, spriteResult01.position.y - h1 * 0.3)
	spriteResultFusion.texture = spriteResult01.texture
	_frames(spriteResult00, BCResultFrames.TOTAL_FRAME_FUSION_x3, func(f):
		_apply(spriteResult00, _at(BCResultFrames.LIST_POS_XINGAU_FUSIONX3_01, f), _at(BCResultFrames.LIST_SCALE_XINGAU_FUSIONX3_01, f),
			_at(BCResultFrames.LIST_ANPHA_XINGAU_FUSIONX3_01, f), 1.0, _at(BCResultFrames.LIST_ROTATE_XINGAU_FUSIONX3_01, f)))
	var fusion := spriteResultFusion
	_frames(spriteResult01, BCResultFrames.TOTAL_FRAME_FUSION_x3, func(f):
		var a = _at(BCResultFrames.LIST_ANPHA_XINGAU_FUSIONX3_02, f)
		if a != null:
			spriteResult01.modulate.a = a / 255.0
		var sz := fusion.texture.get_size() if fusion.texture else Vector2.ZERO
		if f == BCResultFrames.FRAME_SHOW_FIREWORK_FUSION_x3_1:
			_firework(fusion, Vector2(sz.x * 0.8, sz.y * 0.1), Vector2(1.35, 1.35), Color.WHITE)
		elif f == BCResultFrames.FRAME_SHOW_FIREWORK_FUSION_x3_2:
			_firework(fusion, Vector2(sz.x * 0.1, sz.y * 0.85), Vector2(-1.25, 1.25), Color8(255, 156, 0))
		elif f == BCResultFrames.FRAME_SHOW_FIREWORK_FUSION_x3_3:
			_firework(fusion, Vector2(sz.x * 0.7, sz.y * 0.91), Vector2(-1.2, 1.2), Color8(255, 156, 0)))
	_frames(spriteResult02, BCResultFrames.TOTAL_FRAME_FUSION_x3, func(f):
		_apply(spriteResult02, _at(BCResultFrames.LIST_POS_XINGAU_FUSIONX3_03, f), _at(BCResultFrames.LIST_SCALE_XINGAU_FUSIONX3_03, f),
			_at(BCResultFrames.LIST_ANPHA_XINGAU_FUSIONX3_03, f), 1.0, _at(BCResultFrames.LIST_ROTATE_XINGAU_FUSIONX3_03, f)))
	_frames(fusion, BCResultFrames.TOTAL_FRAME_FUSION_x3, func(f):
		if f == BCResultFrames.FRAME_SHOW_ANIM_GLOW_FUSION_X3_1:
			animFusionWheeGlow()
			Sound.playSoundEffect(SoundEffects.bc_x3)
		elif f == BCResultFrames.FRAME_SHOW_ANIM_GLOW_FUSION_X3_2:
			doAnimGlow(nodeGlowFusion)
		_apply(fusion, null, _at(BCResultFrames.LIST_SCALE_XINGAU_FUSIONX3, f), _at(BCResultFrames.LIST_ANPHA_XINGAU_FUSIONX3, f), 1.0,
			_at(BCResultFrames.LIST_ROTATE_XINGAU_FUSIONX3, f)),
		moveToCard)
	_clear(nodeGlow00)
	_clear(nodeGlow01)


## firework on the fused sprite: the JS animation only collects frames that are MISSING (if (!sprf)), so it has no
## frame and lasts 0 s: the first image shows for one frame and is removed
func _firework(parent: Sprite2D, cocosPosInSprite: Vector2, s: Vector2, c: Color) -> void:
	var fw := Sprite2D.new()
	fw.texture = ResMgr.getFrame("Firework_00001.png")
	fw.scale = s
	fw.modulate = c
	var sz := parent.texture.get_size() if parent.texture else Vector2.ZERO
	fw.position = Vector2(cocosPosInSprite.x - sz.x * 0.5, sz.y * 0.5 - cocosPosInSprite.y)
	parent.add_child(fw)
	get_tree().process_frame.connect(fw.queue_free, CONNECT_ONE_SHOT)


## two glow rays turning opposite ways, alpha 125 <-> 255, forever
func doAnimGlow(parent: Node2D) -> void:
	for dir in [1, -1]:
		var g := Sprite2D.new()
		g.texture = ResMgr.getFrame("wheel_eff_congrate2.png")
		g.modulate.a = 0
		g.scale = Vector2.ONE * 2
		parent.add_child(g)
		var t := g.create_tween().set_loops()
		var a1 := 125.0 if dir == 1 else 255.0
		var a2 := 255.0 if dir == 1 else 125.0
		t.tween_property(g, "modulate:a", a1 / 255.0, 1.5)
		t.parallel().tween_property(g, "rotation_degrees", 90.0 * dir, 1.5).as_relative()
		t.tween_property(g, "modulate:a", a2 / 255.0, 1.5)
		t.parallel().tween_property(g, "rotation_degrees", 90.0 * dir, 1.5).as_relative()


## 16 frames star_firework_00..15 at 1/30 s, then removed; pos in the parent sprite (Cocos, bottom-left origin)
func createAnimStarFireWorks(pos: Vector2, parent: Sprite2D) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = ResMgr.getFrame("star_firework_00.png")
	var sz := parent.texture.get_size() if parent.texture else Vector2.ZERO
	spr.position = Vector2(pos.x - sz.x * 0.5, sz.y * 0.5 - pos.y)
	parent.add_child(spr)
	FrameAnim.play(spr, FrameAnim.names("star_firework_", 16, 1, 2), 1.0 / 30, 1, spr.queue_free)
	return spr


func animFusionWheeGlow() -> void:
	if spriteResultFusion == null:
		return
	nodeGlowFusion.position = spriteResultFusion.position
	nodeGlowFusion.z_index = spriteResultFusion.z_index - 1
	var wheel := Sprite2D.new()
	wheel.texture = ResMgr.getFrame("glow_wheel.png")
	wheel.modulate.a = 0
	wheel.scale = Vector2.ONE * 1.5
	nodeGlowFusion.add_child(wheel)
	var ring := Sprite2D.new()
	ring.texture = ResMgr.getFrame("wheel_eff_congrate.png")
	ring.scale = Vector2.ONE * 0.5
	ring.modulate.a = 0
	nodeGlowFusion.add_child(ring)
	var t := wheel.create_tween()
	t.tween_property(wheel, "modulate:a", 1.0, 3.0 / 30)
	t.tween_property(wheel, "modulate:a", 0.0, 4.0 / 30)
	wheel.create_tween().tween_property(wheel, "scale", Vector2.ONE * 1.54, 17.0 / 30)
	var r := ring.create_tween()
	r.tween_interval(5.0 / 30)
	r.tween_property(ring, "modulate:a", 1.0, 5.0 / 30)
	r.tween_property(ring, "modulate:a", 0.0, 5.0 / 30)
	var rs := ring.create_tween()
	rs.tween_interval(5.0 / 30)
	rs.tween_property(ring, "scale", Vector2.ONE * 1.2, 12.0 / 30)


## scale 0.5, fade 0.7 s, EaseBackInOut move to the card, then the card takes the result
func _fly(s: Node2D, delay: float, before: Callable, card: int, type: int, isLast: bool) -> void:
	var t := s.create_tween()
	t.tween_interval(delay)
	t.tween_callback(before)
	var target: Vector2 = listCardsPositions[card] if card < listCardsPositions.size() else s.position
	t.tween_property(s, "scale", Vector2.ONE * 0.5, 0.5)
	t.parallel().tween_property(s, "modulate:a", 0.0, 0.7)
	t.parallel().tween_property(s, "position", target, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func(): BCModule.getInstance().onActionResultMoveToCardDone(card, type, isLast))


func moveToCard() -> void:
	match resultType:
		X1:
			_fly(spriteResult00, 0, func(): _clear(nodeGlow00), listResults[0], X1, false)
			_fly(spriteResult01, 0.15, func(): _clear(nodeGlow01), listResults[1], X1, false)
			_fly(spriteResult02, 0.3, func(): _clear(nodeGlow02), listResults[2], X1, true)
		X2:
			if spriteResultFusion:
				_fly(spriteResultFusion, 0.15, func():
					_clear(nodeGlowFusion)
					_clear(nodeGlow01), listResults[0], X2, false)
			_fly(spriteResult02, 0.3, func(): _clear(nodeGlow02), listResults[2], X1, true)
		X3:
			if spriteResultFusion:
				_fly(spriteResultFusion, 0.3, func():
					_clear(nodeGlowFusion)
					_clear(nodeGlow01), listResults[0], X3, true)
