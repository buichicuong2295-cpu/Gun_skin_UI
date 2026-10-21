## InteractFx — the room part of src/game/room/logic/interact/InteractAni.js (+ ItemInteractPool): what flies between
## two seats when a player sends an interact item: rose / heart / ring (fly, pulse, "+gold"), the shrimp-paste face
## mask, the brick (broken glass), the cash throw (mascot + cards + cash particles, the "hit" emoticon) and the
## lucky money (both sides earn). Positions are Cocos points of `parent` (imageBgr, the board turn already applied).
## InteractAni.createEffectReceivedGold (mini-game session) shows the gold labels.
class_name InteractFx
extends RefCounted

const ID := ItemConstants.ITEM_ID
const FRAMES := {1: "room_item_rose.png", 2: "room_item_heart.png", 3: "room_item_ring.png", 100: "room_item_mantom.png",
	101: "room_brick_icon.png", 104: "lucky_money_icon.png"}


static func _sprite(parent: Node, frame: String, cocos: Vector2, z: int = 111) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "sprite"
	s.texture = ResMgr.getFrame(frame)
	s.position = UIUtils.cocosToLocal(parent, cocos)
	s.z_index = 5 if z >= 111 else 4
	parent.add_child(s)
	return s


static func _goldSend(itemId: int) -> float:
	return float(LobbyModule.getInstance().getGameItem(itemId).get("goldReceivedByChannel", 0))


## Rose / Heart / Ring Move: the item flies (0.4 s, 0.35 for the ring spinning) growing 2 -> 1.2, then its Idle
static func createEffectMove(itemId: int, parent: Node, posFrom: Vector2, posTo: Vector2, fn: Callable = Callable()) -> void:
	var s := _sprite(parent, FRAMES.get(itemId, ""), posFrom, 200)
	var dur := 0.35 if itemId == ID.RING else 0.4
	var t := s.create_tween()
	t.tween_property(s, "position", UIUtils.cocosToLocal(parent, posTo), dur)
	t.tween_callback(func(): _createEffectIdle(itemId, parent, posTo, fn))
	t.tween_callback(s.queue_free)
	if itemId == ID.RING:
		s.create_tween().tween_property(s, "rotation_degrees", 360.0 * dur / 0.3, dur).as_relative()
	else:
		var sc := s.create_tween()
		sc.tween_property(s, "scale", Vector2.ONE * 2, 0.2)
		sc.tween_property(s, "scale", Vector2.ONE * 1.2, 0.2)


## Idle: rose / heart pulse 4 times (2.5 <-> 1.8), the ring shakes left-right; then "+goldSend" and the callback
static func _createEffectIdle(itemId: int, parent: Node, posTo: Vector2, fn: Callable) -> void:
	var s := _sprite(parent, FRAMES.get(itemId, ""), posTo)
	var gold := _goldSend(itemId)
	var t := s.create_tween()
	if itemId == ID.RING:
		var base := s.position
		for i in 9:
			t.tween_property(s, "position", base + Vector2(-15 if i % 2 == 0 else 15, 0), 0.35)
	else:
		for i in 4:
			t.tween_property(s, "scale", Vector2.ONE * 2.5, 0.4)
			t.tween_property(s, "scale", Vector2.ONE * 1.8, 0.4)
	t.tween_callback(func(): InteractAni.createEffectReceivedGold(parent, gold, posTo, 0.0, fn))
	t.tween_callback(s.queue_free)


## Face mask (shrimp paste): the jar flies spinning, "+gold", the mask emoticon idles 3 s on the receiver
static func createEffectFaceMaskMove(parent: Node, posFrom: Vector2, posTo: Vector2, fn: Callable = Callable()) -> void:
	var s := _sprite(parent, FRAMES[ID.SHIT], posFrom)
	s.scale = Vector2.ONE * 1.25
	var t := s.create_tween()
	t.tween_property(s, "position", UIUtils.cocosToLocal(parent, posTo), 0.35)
	t.tween_callback(func():
		InteractAni.createEffectReceivedGold(parent, _goldSend(ID.SHIT), posTo, 0.0, fn)
		var m := _sprite(parent, "emo_17.png", posTo)
		m.scale = Vector2.ONE * 0.2
		m.modulate.a = 0
		var a := m.create_tween()
		a.tween_property(m, "modulate:a", 1.0, 0.1)
		a.parallel().tween_property(m, "scale", Vector2.ONE * 0.5, 0.2)
		a.tween_property(m, "scale", Vector2.ONE * 0.4, 0.2)
		a.tween_interval(3)
		a.tween_property(m, "modulate:a", 0.0, 0.2)
		a.parallel().tween_property(m, "scale", Vector2.ONE * 0.5, 0.2)
		a.tween_callback(m.queue_free))
	t.tween_callback(s.queue_free)
	s.create_tween().tween_property(s, "rotation_degrees", 360.0 * 0.4 / 0.3, 0.4).as_relative()


## Brick: flies (0.45 s, grows 1.5, turns 60), the glass breaks (crash + splash), then fn
static func createEffectBrick(parent: Node, posFrom: Vector2, posTo: Vector2, fn: Callable = Callable()) -> void:
	var s := _sprite(parent, FRAMES[ID.BRICK], posFrom)
	var t := s.create_tween()
	t.tween_property(s, "position", UIUtils.cocosToLocal(parent, posTo), 0.45)
	t.parallel().tween_property(s, "rotation_degrees", 60.0, 0.35)
	var sc := s.create_tween()
	sc.tween_property(s, "scale", Vector2.ONE * 1.5, 0.225)
	sc.tween_property(s, "scale", Vector2.ONE, 0.225)
	t.tween_callback(func(): _createEffectBrokenGlass(parent, posTo, fn))
	t.tween_property(s, "modulate:a", 0.0, 0.2)
	t.tween_callback(s.queue_free)


static func _createEffectBrokenGlass(parent: Node, pos: Vector2, fn: Callable) -> void:
	var b := _sprite(parent, "bottle_crash.png", pos)
	var bt := b.create_tween()
	bt.tween_property(b, "scale", Vector2.ONE * 1.1, 0.2)
	bt.tween_interval(0.3)
	bt.tween_property(b, "modulate:a", 0.0, 0.4)
	bt.tween_callback(b.queue_free)
	var sp := _sprite(parent, "bottle_splash.png", pos)
	sp.scale = Vector2.ONE * 0.5
	sp.modulate.a = 0
	sp.create_tween().tween_property(sp, "scale", Vector2.ONE * 0.9, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var st := sp.create_tween()
	st.tween_property(sp, "modulate:a", 1.0, 0.2)
	st.tween_interval(0.3)
	st.tween_property(sp, "modulate:a", 0.0, 0.4)
	st.tween_callback(func():
		if fn.is_valid():
			fn.call())
	st.tween_callback(sp.queue_free)


## Cash: the mascot comes out of the sender (Choitien frames), 3 cards fly to the receiver, small cash burst
static func createEffThrowCard(parent: Node, posFrom: Vector2, posTemp: Vector2, posTo: Vector2, flipX: bool, flipY: bool) -> void:
	var m := _sprite(parent, "Choitien_01.png", posFrom, 99)
	m.scale = Vector2.ZERO
	m.modulate.a = 11 / 255.0
	m.flip_h = flipX
	m.flip_v = flipY
	var t := m.create_tween()
	t.tween_property(m, "position", UIUtils.cocosToLocal(parent, posTemp), 0.3)
	t.parallel().tween_property(m, "scale", Vector2.ONE * 1.2, 0.3)
	t.parallel().tween_property(m, "modulate:a", 1.0, 0.3)
	t.tween_callback(func(): FrameAnim.play(m, FrameAnim.names("Choitien_", 3, 1, 2, 1), 0.5, 1))
	t.tween_interval(0.3)
	t.tween_callback(func():
		for i in 3:
			var last := i == 2
			parent.get_tree().create_timer(0.15 * i).timeout.connect(func():
				if is_instance_valid(parent):
					createEffFlyCard(parent, posTemp, posTo, 0.1, 0.2, (func(): _cashBurst(parent, posTo, Res.Small_Cash_03_plist)) if last else Callable())))
	t.tween_interval(0.6)
	t.tween_property(m, "modulate:a", 0.0, 0.2)
	t.tween_callback(m.queue_free)


## Cash when I am the receiver: the big mascot in the middle, one big card, big cash burst
static func createEffReceiveCard(parent: Node, posFrom: Vector2, posTemp: Vector2, posTo: Vector2) -> void:
	var m := _sprite(parent, "Choitien_01.png", posFrom, 99)
	m.scale = Vector2.ZERO
	m.modulate.a = 11 / 255.0
	var t := m.create_tween()
	t.tween_property(m, "position", UIUtils.cocosToLocal(parent, posTemp), 0.3)
	t.parallel().tween_property(m, "scale", Vector2.ONE * 2.2, 0.3)
	t.parallel().tween_property(m, "modulate:a", 1.0, 0.3)
	t.tween_callback(func(): FrameAnim.play(m, FrameAnim.names("Choitien_", 3, 1, 2, 1), 0.2, 1))
	t.tween_interval(0.3)
	t.tween_callback(func():
		createEffFlyCard(parent, posTemp + Vector2(0, 125), posTo, 0.25, 0.5, func(): _cashBurst(parent, posTo, Res.Big_Cash_plist)))
	t.tween_interval(0.6)
	t.tween_property(m, "modulate:a", 0.0, 0.2)
	t.tween_callback(m.queue_free)


static func createEffFlyCard(parent: Node, posTemp: Vector2, posTo: Vector2, scaleFrom: float, scaleTo: float, fn: Callable = Callable()) -> void:
	var c := _sprite(parent, "room_card_icon.png", posTemp)
	c.scale = Vector2.ONE * scaleFrom
	c.modulate.a = 11 / 255.0
	var t := c.create_tween()
	t.tween_property(c, "position", UIUtils.cocosToLocal(parent, posTo), 0.45)
	t.parallel().tween_property(c, "rotation_degrees", 60.0, 0.35)
	t.parallel().tween_property(c, "modulate:a", 1.0, 0.2)
	var sc := c.create_tween()
	sc.tween_property(c, "scale", Vector2.ONE * scaleTo * 1.5, 0.225)
	sc.tween_property(c, "scale", Vector2.ONE * scaleTo, 0.225)
	t.tween_interval(0.05)
	t.tween_callback(func():
		if fn.is_valid():
			fn.call())
	t.tween_callback(c.queue_free)


static func _cashBurst(parent: Node, pos: Vector2, plist: String) -> void:
	if not is_instance_valid(parent):
		return
	var p := UIUtils.addParticleEffect(parent, plist, pos)
	if p == null:
		return
	p.name = "cashExplosion"
	p.setTotalParticles(50)
	p.z_index = 4
	parent.get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free())


## the "being thrown at" emoticon (Bichoi frames) pops out of the receiver, stays ~2 s and goes back
static func createEmoReceive(parent: Node, posFrom: Vector2, posTo: Vector2, flipX: bool, flipY: bool) -> void:
	var e := _sprite(parent, "Bichoi_01.png", posFrom, 99)
	FrameAnim.play(e, FrameAnim.names("Bichoi_", 3, 1, 2, 1), 0.5, 0)
	e.scale = Vector2.ONE * 0.1
	e.modulate.a = 10 / 255.0
	e.flip_h = flipX
	e.flip_v = flipY
	var show := 10 / 30.0
	var t := e.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.25)
	t.tween_property(e, "position", UIUtils.cocosToLocal(parent, posTo), show)
	t.parallel().tween_property(e, "scale", Vector2.ONE * 1.1, show)
	t.parallel().tween_property(e, "modulate:a", 1.0, show)
	t.tween_interval(65.0 / 30)
	t.tween_property(e, "position", UIUtils.cocosToLocal(parent, posFrom), show)
	t.parallel().tween_property(e, "scale", Vector2.ZERO, show)
	t.parallel().tween_property(e, "modulate:a", 0.0, show)
	t.tween_callback(e.queue_free)


## Lucky money: the envelope flies spinning, both sides earn their gifts, opened envelopes pop on both seats
static func createEffectLuckyMoneyMove(parent: Node, posFrom: Vector2, posTo: Vector2, giftsSender: Array, giftsReceiver: Array, fn: Callable = Callable()) -> void:
	var s := _sprite(parent, FRAMES[ID.LIXI], posFrom)
	s.scale = Vector2.ONE * 0.9
	var t := s.create_tween()
	t.tween_property(s, "position", UIUtils.cocosToLocal(parent, posTo), 0.35)
	t.parallel().tween_property(s, "rotation_degrees", 360.0, 0.35).as_relative()
	t.tween_callback(func():
		for g in giftsSender:
			_earn(parent, g, posFrom)
		for g in giftsReceiver:
			_earn(parent, g, posTo)
		if fn.is_valid():
			fn.call()
		for p in [posFrom, posTo]:
			var o := _sprite(parent, "lucky_money_icon_open.png", p)
			o.modulate.a = 0
			var a := o.create_tween()
			a.tween_property(o, "modulate:a", 1.0, 0.1)
			a.parallel().tween_property(o, "scale", Vector2.ONE, 0.2)
			a.tween_property(o, "scale", Vector2.ONE * 0.9, 0.2)
			a.tween_interval(1)
			a.tween_property(o, "modulate:a", 0.0, 0.2)
			a.tween_callback(o.queue_free))
	t.tween_callback(s.queue_free)


static func _earn(parent: Node, gift: Dictionary, pos: Vector2) -> void:
	var txt := GameUtils.animEarnItem(int(gift.get("id", 0)), float(gift.get("amount", 0)), parent, pos, 0, 112)
	if txt:
		txt.setColor(Color("#FFEA03"))
		txt.enableOutline(Color("#6E2F08"), 2)
