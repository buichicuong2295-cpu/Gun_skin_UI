## Bullet — ported subset of Bullet.js + RoomScene.moveBullet (straight bullets, wall bounce, max 3 bounces).
## Logic in Cocos space (y up); drawn by the room via to_view.
class_name Bullet
extends Node2D

const Element := preload("res://scripts/room/logic/toothless_element.gd")
var costume_element := ""

const BULLET_VELOCITY := 1350.0  # PhysicConstant.BULLET_VELOCITY
const BULLET_MAX_BOUNCING := 3  # PhysicConstant.BULLET_MAX_BOUNCING
## PhysicConstant.BULLET_PIRANHA_MAX_BOUNCING (CONSTANTS NUM_BOUNCING_PIRANHA, 0..3) / BULLET_ELECTRIC_EEL_MAX_BOUNCING
static var BULLET_PIRANHA_MAX_BOUNCING := 1
const BULLET_ELECTRIC_EEL_MAX_BOUNCING := 1
## Bullet.scaleBulletPiranha: skill bullet picture scale by gun
const SCALE_BULLET_PIRANHA := [0.65, 0.65, 0.65, 0.75, 0.75, 0.75, 0.85, 0.85, 0.85, 0.95, 0.95, 0.95, 1.1, 1.1, 1.1]

var id: int = -1
var userId: int = 0
var gunId: int = 0
var catchable := false
var botId := 0  # a client bot's bullet (negative id): it catches on the client (BotFreemodeManager)
var power := 0
var radius: float = 30.0
var posX: float = 0.0
var posY: float = 0.0
var angle: float = 0.0
var dirX: float = 1.0
var dirY: float = 1.0
var countBounce: int = 0
var isOut := false
var isValid := true

var imageBullet: Sprite2D = null
# boss skills (BulletManager.getBullet)
var fromPiranha := false
var fromElectricEel := false
var fromPegasus := false
var electricSkillInfo: SkillInfo = null
var hitIDs: Array = []
## sendHit(bullet): the piranha bullet reports the fish it went through (RoomScene sends INGAME_SKILL_PIRANHA)
var onSendHit: Callable = Callable()


## BulletManager.getBullet + Bullet.init + RoomScene.genBullet (position / angle part)
func setup(gun_id: int, user_id: int, from: Vector2, target: Vector2, room_scale: float) -> void:
	gunId = gun_id
	userId = user_id
	var m := Fish.getBulletMeta(gun_id)
	radius = m["radius"]
	# a bullet from bulletPool: nobody's, not catchable, no bot, no piranha report until genBullet says so
	id = -1
	catchable = false
	botId = 0
	power = 0
	isValid = true
	onSendHit = Callable()
	countBounce = 0
	fromPiranha = false
	fromElectricEel = false
	fromPegasus = false
	electricSkillInfo = null
	fishTarget = null
	hitIDs = []
	dirX = 1.0
	dirY = 1.0
	isOut = false
	setPos(from)
	angle = atan2(target.y - posY, target.x - posX)
	_ensureImage()
	imageBullet.texture = Fish.loadFrame(m["sheet"], m["frame"])
	imageBullet.scale = Vector2.ONE  # the piranha / eel / pegasus picture scale of the last life
	_applyAnchor(imageBullet)
	scale = Vector2.ONE * room_scale


func _ensureImage() -> void:
	if imageBullet == null:
		imageBullet = Sprite2D.new()
		imageBullet.name = "imageBullet"
		CCZOrder.addChild(self, imageBullet, 1)


## the pooled bullet made when the room is entered (RoomModule.createPool: bulletPool.get(2))
func prebuild(gun_id: int) -> void:
	gunId = gun_id
	var m := Fish.getBulletMeta(gun_id)
	_ensureImage()
	imageBullet.texture = Fish.loadFrame(m["sheet"], m["frame"])
	_applyAnchor(imageBullet)


## bulletPool.put: resetPiranha / resetElectricEel / resetPegasus; in Godot also the speed up clone, the fox tails
## (and their looping actions), the power up glow, the trail, the owner, the target and the piranha report
func onRetain() -> void:
	set_costume_element("")
	removeTrail()
	typeTrail = -1
	superModeId = 0
	trailParent = null
	toView = Callable()
	var clone := get_node_or_null("bulletClone")
	if clone:
		remove_child(clone)
		clone.queue_free()
	if imageBullet:
		for n in [&"foxTrail_1", &"foxTrail_2"]:
			var t := imageBullet.get_node_or_null(NodePath(n))
			if t:
				imageBullet.remove_child(t)
				t.queue_free()
		var glow := imageBullet.get_node_or_null("imagePowerup") as Sprite2D
		if glow:
			glow.visible = false
		imageBullet.scale = Vector2.ONE
	fromPiranha = false
	fromElectricEel = false
	fromPegasus = false
	electricSkillInfo = null
	fishTarget = null
	hitIDs = []
	onSendHit = Callable()
	catchable = false
	botId = 0
	power = 0
	id = -1
	isOut = true
	isValid = false
	modulate = Color.WHITE
	rotation = 0


func set_costume_element(skin: String) -> void:
	costume_element = skin if Element.PALETTES.has(skin) else ""
	if imageBullet:
		Element.apply_visual(imageBullet, costume_element)
	var clone := get_node_or_null("bulletClone")
	if clone:
		Element.apply_visual(clone, costume_element)
	for trail in trailList:
		if is_instance_valid(trail):
			Element.apply_visual(trail, costume_element)


func apply_costume_to_effect(effect: CanvasItem) -> void:
	if not costume_element.is_empty():
		Element.apply_visual(effect, costume_element)


## Bullet.getAnchorPointByBulletType: Cocos anchor (y from the bottom) -> offset of the centred sprite
static func getAnchorPointByBulletType(type: int) -> Vector2:
	match type:
		3: return Vector2(0.72, 0.52)
		5: return Vector2(0.78, 0.5)
		10: return Vector2(0.72, 0.47)
		7: return Vector2(0.55, 0.52)
		8, 9: return Vector2(0.55, 0.54)
	return Vector2(0.55, 0.5)


func _applyAnchor(sp: Sprite2D) -> void:
	if sp == null or sp.texture == null:
		return
	var a := getAnchorPointByBulletType(gunId)
	var sz := sp.texture.get_size()
	sp.offset = Vector2((0.5 - a.x) * sz.x, (a.y - 0.5) * sz.y)


func setPos(p: Vector2) -> void:
	posX = p.x
	posY = p.y


func isMaxBouncing() -> bool:
	if fromPiranha:
		return countBounce >= BULLET_PIRANHA_MAX_BOUNCING
	if fromElectricEel:
		return countBounce >= BULLET_ELECTRIC_EEL_MAX_BOUNCING
	return countBounce >= BULLET_MAX_BOUNCING


## activeSkillPiranha / activeSkillElectricEel / activeSkillPegasus: special bullet picture
func activeSkillPiranha() -> void:
	fromPiranha = true
	_setImage("piranha_bullet.png")


func activeSkillElectricEel(info: SkillInfo) -> void:
	fromElectricEel = true
	electricSkillInfo = info
	_setImage(SkillInfo.getElectricSprite(info.level if info else 1)["bullet"])


func activeSkillPegasus(_info: SkillInfo) -> void:
	fromPegasus = true
	_setImage(SkillInfo.getPegasusSprite(userId)["bullet"])


func _setImage(frame: String) -> void:
	var tex := ResMgr.getTexture(frame)
	if tex and imageBullet:
		imageBullet.texture = tex
		imageBullet.scale = Vector2.ONE * getScalePiranhaType(gunId)
		_applyAnchor(imageBullet)


## Bullet.FoxTrailPos: per gun, the two fox tails swing between [0] <-> [1] and [2] <-> [3] (Cocos, imageBullet)
const FOX_TRAIL_POS := [
	[Vector2(-41.27, 125.45), Vector2(-32.40, -5.65), Vector2(-38.26, -63.90), Vector2(-32.05, 62.98)],
	[Vector2(-43.88, 139.40), Vector2(-35.01, 1.30), Vector2(-40.87, -68.95), Vector2(-34.66, 69.93)],
	[Vector2(-27.37, 161.13), Vector2(-18.50, 23.03), Vector2(-24.36, -47.22), Vector2(-18.15, 91.66)],
	[Vector2(-35.19, 146.36), Vector2(-26.32, 8.26), Vector2(-32.18, -61.99), Vector2(-25.97, 76.89)],
	[Vector2(-35.19, 146.36), Vector2(-26.32, 8.26), Vector2(-32.18, -61.99), Vector2(-25.97, 76.89)],
	[Vector2(17.82, 159.40), Vector2(26.69, 21.30), Vector2(19.96, -48.95), Vector2(27.04, 89.93)],
	[Vector2(-2.17, 164.61), Vector2(6.70, 26.51), Vector2(-0.03, -43.74), Vector2(7.05, 95.14)],
	[Vector2(-2.17, 164.61), Vector2(6.70, 26.51), Vector2(-0.03, -43.74), Vector2(7.05, 95.14)],
	[Vector2(3.87, 170.25), Vector2(12.73, 8.15), Vector2(6.01, -47.78), Vector2(13.08, 110.78)],
	[Vector2(3.87, 173.25), Vector2(12.73, 10.15), Vector2(6.01, -51.10), Vector2(13.08, 111.78)],
	[Vector2(83.87, 180.25), Vector2(92.73, 20.15), Vector2(86.01, -52.78), Vector2(93.08, 112.78)],
	[Vector2(99.04, -44.65), Vector2(98.03, 165.39), Vector2(100.80, 175.03), Vector2(98.29, -34.10)],
	[Vector2(99.04, -41.65), Vector2(104.03, 163.39), Vector2(100.80, 169.03), Vector2(98.29, -35.16)]]


## createFoxTrail: two fox_bullet sprites on the bullet swinging between their points every 0.5 s
func createFoxTrail(on: Sprite2D = null) -> void:
	if on == null:
		on = imageBullet
	if gunId < 0 or gunId >= FOX_TRAIL_POS.size() or on == null:
		return
	var pts: Array = FOX_TRAIL_POS[gunId]
	var specs := [["foxTrail_1", 93.70, true, pts[0], pts[1]], ["foxTrail_2", 84.45, false, pts[2], pts[3]]]
	for sp in specs:
		var t := on.get_node_or_null(sp[0]) as Sprite2D
		if t == null:
			t = Sprite2D.new()
			t.name = sp[0]
			t.texture = ResMgr.getFrame("fox_bullet.png")
			CCZOrder.addChild(on, t, 1)
		for old in t.get_meta(&"tweens", []):
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
		t.rotation_degrees = sp[1]
		t.flip_h = sp[2]
		var a := _bulletLocal(sp[3], on)
		var b := _bulletLocal(sp[4], on)
		t.position = a
		var tw := t.create_tween().set_loops()
		tw.tween_property(t, "position", b, 0.5)
		tw.tween_property(t, "position", a, 0.5)
		t.set_meta(&"tweens", [tw])


func haveFoxTrail() -> bool:
	return imageBullet != null and imageBullet.get_node_or_null("foxTrail_1") != null


## a Cocos point of imageBullet (from its bottom-left) in the Sprite2D (centred + the anchor offset)
func _bulletLocal(p: Vector2, on: Sprite2D) -> Vector2:
	var sz := on.texture.get_size() if on.texture else Vector2.ZERO
	return Vector2(p.x - sz.x * 0.5, sz.y * 0.5 - p.y) + on.offset


## xBullet (speed up item): a second bullet picture half a bullet behind, with the same skill look and tails;
## with a frame-by-frame VIP trail the clone sits 0.4 bullet behind and the trail takes its clone anchor
func xBullet() -> void:
	if imageBullet == null or get_node_or_null("bulletClone"):
		return
	var c := Sprite2D.new()
	c.name = "bulletClone"
	c.texture = imageBullet.texture
	c.scale = imageBullet.scale
	c.offset = imageBullet.offset  # new Bullet(this.type): the same anchor
	var w := imageBullet.texture.get_size().x if imageBullet.texture else 0.0
	c.position = Vector2(-w * 0.5, 0)
	CCZOrder.addChild(self, c, 1)  # addChild(bulletClone, 1): over imageBullet (z 1, earlier)
	if haveFoxTrail():
		createFoxTrail(c)
	if isFrameTrail(typeTrail):
		c.position.x = -w * 0.4
		_setTrailAsClone()


## BulletTrail.setAsCloneTrail: the trail sprite moves to its clone anchor (trail_config cloneAnchorX / Y)
func _setTrailAsClone() -> void:
	if trailList.is_empty() or not is_instance_valid(trailList[0]):
		return
	var cfg: Dictionary = _trailConfig.get(str(typeTrail), {}).get(str(clampi(superModeId, 0, 2)), {})
	var bb: Array = cfg.get("byBullet", [])
	var b: Dictionary = bb[clampi(gunId, 0, bb.size() - 1)] if not bb.is_empty() else {}
	if not b.has("cloneAnchorX"):
		return
	var sp := (trailList[0] as Node).get_node_or_null("sprite") as Sprite2D
	if sp == null or sp.texture == null:
		return
	var sz := sp.texture.get_size()
	sp.offset = Vector2(-float(b["cloneAnchorX"]) * sz.x, -(1.0 - float(b["cloneAnchorY"])) * sz.y)


var fishTarget = null  # hồng tâm: the bullet only hits this fish (or the jackpot)


func haveTarget() -> bool:
	return fishTarget != null


func setFishTarget(f) -> void:
	fishTarget = f


func getFishTarget():
	return fishTarget


## updateTarget: the target is dropped once it is gone / caught
func updateTarget() -> void:
	if not is_instance_valid(fishTarget):
		fishTarget = null
	elif fishTarget is JackpotCrab:
		if not fishTarget.isAlive():
			fishTarget = null
	elif fishTarget.isMovingDone or fishTarget.mover.isMovingDone or fishTarget.isDead or not fishTarget.visible:
		fishTarget = null


## Bullet.getScalePiranhaType
func getScalePiranhaType(type: int) -> float:
	return SCALE_BULLET_PIRANHA[type] if type >= 0 and type < SCALE_BULLET_PIRANHA.size() else 1.0


## canHit(hordeId): a piranha bullet hits each fish once
func canHit(hordeId: int) -> bool:
	if hitIDs.has(hordeId):
		return false
	hitIDs.append(hordeId)
	return true


## sendHit: report the fish a piranha bullet went through since the last report
func sendHit() -> void:
	if catchable and fromPiranha:
		if hitIDs.size() > 0 and onSendHit.is_valid():
			onSendHit.call(self)
		hitIDs = []


## countNumBouncing: a wall bounce
func countNumBouncing() -> void:
	countBounce += 1
	sendHit()


## RoomScene.moveBullet — returns false when the bullet must be removed
func moveBullet(dt: float, win: Vector2) -> bool:
	if isOut:
		return false
	setPos(Vector2(posX + dirX * cos(angle) * dt * BULLET_VELOCITY, posY + dirY * sin(angle) * dt * BULLET_VELOCITY))
	if isMaxBouncing():
		if posX >= win.x + radius or posX <= -radius or posY >= win.y + radius or posY <= -radius:
			sendHit()
			isOut = true
			return false
		return true
	if posX >= win.x:
		createTrail()
		posX = win.x
		dirX *= -1
		countNumBouncing()
	elif posX <= 0:
		createTrail()
		posX = 0
		dirX *= -1
		countNumBouncing()
	if posY >= win.y:
		createTrail()
		posY = win.y
		dirY *= -1
		countNumBouncing()
	elif posY <= 0:
		createTrail()
		posY = 0
		dirY *= -1
		countNumBouncing()
	return true


func updateView(to_view: Callable) -> void:
	position = to_view.call(Vector2(posX, posY))
	# heading in Godot space (y down) from the current velocity
	rotation = atan2(-dirY * sin(angle), dirX * cos(angle))


# ──────────────────────── VIP trails (Bullet.createTrail / BulletTrail / cc.MotionStreak) ────────────────────────

const TRAIL_CONFIG := "res://assets/common/config/trail_config.json"
## Bullet.tradeByBullets / widthRateByBullets / minSegByBullets (rainbow streak per gun)
const TRADE_BY_BULLETS := [0.38, 0.42, 0.42, 0.42, 0.45, 0.50, 0.60, 0.65, 0.65, 0.65, 0.65, 0.65, 0.65, 0.65, 0.65]
const WIDTH_RATE_BY_BULLETS := [1.00, 0.80, 0.70, 0.70, 0.65, 0.40, 0.90, 0.86, 0.81, 0.81, 0.76, 0.76, 0.81, 0.76, 0.76]
const MIN_SEG_BY_BULLETS := 5.0

static var _trailConfig: Dictionary = {}

var typeTrail := -1
var superModeId := 0
var trailList: Array = []  # CCMotionStreak (rainbow, one per straight run) or one Node2D frame trail
var trailParent: Node = null  # the board layer the trails live in (imageInGame)
var toView: Callable = Callable()  # board point -> trailParent local


static func _loadTrails() -> void:
	if _trailConfig.is_empty() and FileAccess.file_exists(TRAIL_CONFIG):
		_trailConfig = JSON.parse_string(FileAccess.get_file_as_string(TRAIL_CONFIG))


static func isFrameTrail(type: int) -> bool:
	_loadTrails()
	return _trailConfig.has(str(type))


## updateTypeTrail(type): a new trail type drops the old pieces
func updateTypeTrail(type: int) -> void:
	if typeTrail != type:
		for t in trailList:
			_dropTrail(t)
		trailList = []
	typeTrail = type


## createTrail: rainbow = a new streak per straight run (the last one is pushed 67.5 px on to the wall);
## frame trails = one sprite following the bullet; EVENT_SUN = a ParticleSun at the bullet (xBullet: _setTrailAsClone)
func createTrail() -> void:
	if typeTrail == -1 or trailParent == null or not toView.is_valid():
		return
	var scale_ := scale.x
	if typeTrail == ItemConstants.ITEM_ID.EVENT_RAINBOW:
		var last: CCMotionStreak = trailList.back() if not trailList.is_empty() else null
		if is_instance_valid(last):
			var pTo := Vector2(posX + dirX * cos(angle) * 67.5, posY + dirY * sin(angle) * 67.5)
			last.setStreakPosition(toView.call(pTo) / scale_)
		var w := (imageBullet.texture.get_size().x if imageBullet and imageBullet.texture else 50.0) * _byGun(WIDTH_RATE_BY_BULLETS, 0.0)
		var st := CCMotionStreak.create(_byGun(TRADE_BY_BULLETS, 0.0), MIN_SEG_BY_BULLETS, w, Color.WHITE, load(Res.bullet_trail_rainbow_png))
		st.scale = Vector2.ONE * scale_
		trailParent.add_child(st)
		st.setStreakPosition(toView.call(Vector2(posX, posY)) / scale_)
		trailList.append(st)
	elif typeTrail == ItemConstants.ITEM_ID.EVENT_SUN:
		if not trailList.is_empty():
			return
		var sun := _createSunTrail(SIZE_TRAIL_BY_BULLETS[gunId] if gunId >= 0 and gunId < SIZE_TRAIL_BY_BULLETS.size() else 100.0, scale_)
		trailParent.add_child(sun)
		sun.position = toView.call(Vector2(posX - 10, posY))
		trailList.append(sun)
	elif isFrameTrail(typeTrail):
		if not trailList.is_empty():
			return
		var cfg: Dictionary = _trailConfig[str(typeTrail)].get(str(clampi(superModeId, 0, 2)), {})
		var frames: Array = cfg.get("frames", [])
		if frames.is_empty():
			return
		var node := PoolIngame.getBulletTrail()  # BulletTrailPool.get(typeTrail, superModeId)
		var sp := node.get_node("sprite") as Sprite2D
		var tex := ResMgr.getFrame(frames[0])
		sp.texture = tex
		var bb: Array = cfg.get("byBullet", [])
		var b: Dictionary = bb[clampi(gunId, 0, bb.size() - 1)] if not bb.is_empty() else {}
		var sz := tex.get_size() if tex else Vector2.ZERO
		sp.offset = Vector2(-b.get("anchorX", 0.7) * sz.x, -(1.0 - b.get("anchorY", 0.5)) * sz.y)
		sp.scale = Vector2(b.get("scaleX", 1.0), b.get("scaleY", 1.0))
		if frames.size() > 1:
			FrameAnim.play(sp, frames, 1.0 / 30.0, 0)
		node.scale = Vector2.ONE * scale_
		trailParent.add_child(node)
		node.position = toView.call(Vector2(posX, posY))
		node.rotation = atan2(-dirY * sin(angle), dirX * cos(angle))
		trailList.append(node)
	if not costume_element.is_empty():
		for trail in trailList:
			Element.apply_visual(trail, costume_element)


func _byGun(table: Array, d: float) -> float:
	return table[gunId] if gunId >= 0 and gunId < table.size() else d


## the EVENT_SUN trail: Bullet.js's cc.ParticleSun (createSun: 350 particles a second, speed 20 +- 5 all around, size
## +- 10) with life 0.2 +- 0.15, (255, 180, 0, 100) -> (180, 180, 180, 15), additive, left behind in the world
## (positionType FREE). On CPUParticles2D: its C++ step, not CCParticleSystem's GDScript one (~11 us a particle a
## frame on a Galaxy A10: 10..12 sun bullets were 500..600 particles, 5..9 ms a frame).
## `s`: the map element scale (the Cocos node scale; world particles do not take the node's, so size and speed carry it)
static func _createSunTrail(size: float, s: float) -> CPUParticles2D:
	const LIFE_MAX := 0.35  # 0.2 + 0.15; lifetime_randomness takes it down to 0.05
	var p := CPUParticles2D.new()
	p.name = "particle"
	p.texture = load(Res.bullet_trail_fire_png)
	p.local_coords = false
	p.lifetime = LIFE_MAX
	p.lifetime_randomness = 0.3 / LIFE_MAX
	p.amount = int(350 * LIFE_MAX)  # the rate: amount / lifetime
	p.direction = Vector2.RIGHT
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 15.0 * s
	p.initial_velocity_max = 25.0 * s
	var w := p.texture.get_width() if p.texture else 32
	p.scale_amount_min = maxf(size - 10.0, 0.0) / w * s
	p.scale_amount_max = (size + 10.0) / w * s
	var ramp := Gradient.new()
	ramp.set_color(0, Color8(255, 180, 0, 100))
	ramp.set_color(1, Color8(180, 180, 180, 15))
	p.color_ramp = ramp
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	return p


## Bullet.setPos part: the trail head follows the bullet (frame trails turn with the movement)
func updateTrails() -> void:
	if trailList.is_empty() or not toView.is_valid():
		return
	var p: Vector2 = toView.call(Vector2(posX, posY))
	if typeTrail == ItemConstants.ITEM_ID.EVENT_RAINBOW:
		var st: CCMotionStreak = trailList.back()
		if is_instance_valid(st):
			st.setStreakPosition(p / scale.x)
	elif typeTrail == ItemConstants.ITEM_ID.EVENT_SUN:
		var sun: Node2D = trailList[0]
		if is_instance_valid(sun):
			sun.position = p
	else:
		var t: Node2D = trailList[0]
		if is_instance_valid(t) and t.position != p:
			t.rotation = (p - t.position).angle()
			t.position = p


## removeTrail: rainbow streaks stay 0.1 s more, the sun goes now, frame trails go back to BulletTrailPool
func removeTrail() -> void:
	for t in trailList:
		if not is_instance_valid(t):
			continue
		if typeTrail == ItemConstants.ITEM_ID.EVENT_RAINBOW:
			var tw: Tween = t.create_tween()
			tw.tween_interval(0.1)
			tw.tween_callback(t.queue_free)
		else:
			_dropTrail(t)
	trailList = []


func _dropTrail(t) -> void:
	if not is_instance_valid(t):
		return
	if (t as Node).get_meta(&"_bulletTrail", false):
		PoolIngame.putBulletTrail(t)
	else:
		t.queue_free()


## Bullet.SuperModePos: where the power-up glow sits on the bullet (x / y of its size) per gun 200 .. 10000, x5 / x25
const SUPER_MODE_POS := [[Vector2(0.1240, 0.5512), Vector2(-0.1373, 0.5662)], [Vector2(0.1134, 0.5325), Vector2(-0.0577, 0.5696)],
	[Vector2(0.2691, 0.5887), Vector2(0.0682, 0.5867)], [Vector2(0.3542, 0.5293), Vector2(0.2083, 0.5282)],
	[Vector2(0.4461, 0.50), Vector2(0.2598, 0.519)], [Vector2(0.4498, 0.50), Vector2(0.3356, 0.50)]]


## powerUp(superModeId): the Power_up glow behind the bullet picture in super mode
func powerUp(p_superModeId: int) -> void:
	superModeId = maxi(p_superModeId, 0)
	var glow := imageBullet.get_node_or_null("imagePowerup") as Sprite2D if imageBullet else null
	if superModeId <= 0:
		if glow:
			glow.visible = false
		return
	if glow == null:
		glow = Sprite2D.new()
		glow.name = "imagePowerup"
		glow.show_behind_parent = true
		# z -1 (bulletLayer z 3 -> 2, still over the fish on target): every glow is drawn before every bullet, one
		# draw call for all of them; behind its own bullet only, a glow then a bullet per bullet was 2 draw calls each
		glow.z_index = -1
		imageBullet.add_child(glow)
	glow.visible = true
	var pos: Vector2 = SUPER_MODE_POS[clampi(gunId - 7, 0, SUPER_MODE_POS.size() - 1)][1 if superModeId == 2 else 0]
	glow.texture = ResMgr.getFrame("Power_up_1.png" if superModeId == 2 else "Power_up_0.png")
	glow.scale = Vector2.ONE * 0.8
	var sz := imageBullet.texture.get_size() if imageBullet.texture else Vector2.ZERO
	glow.position = Vector2(sz.x * pos.x - sz.x * 0.5, sz.y * 0.5 - sz.y * pos.y) + imageBullet.offset


## Bullet.sizeTrailByBullets: the ParticleSun size per gun (1 .. 50000)
const SIZE_TRAIL_BY_BULLETS := [90, 100, 110, 110, 100, 100, 120, 150, 150, 150, 150, 150, 150, 150, 150]
