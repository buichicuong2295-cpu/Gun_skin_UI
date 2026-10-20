## Fish — ported subset of Fish.js for the room POC: path (FishMover), collision body (PhysBody), scale rules, sprite.
## Logic runs in Cocos space (y up); the node is drawn in Godot space by the room (see RoomPoc.toView).
## Per-type visuals (spine skins, frame animations, effects) are ported in GĐ2; the POC shows the default-skin first frame.
class_name Fish
extends Node2D

# ──────────────────────── Constants ────────────────────────
const META_PATH := "res://assets/common/config/fish_meta.json"
const BODY_PATH := "res://assets/common/config/common/fish_circle_body.json"
## default-skin visuals captured from the JS fish classes (tools/pipeline/gen_fish_visual.js)
const VISUAL_PATH := "res://assets/common/config/fish_visual.json"
const FRAME_DIR := "res://%s/%s/frames/%s/%s.tres"
const ADJUST_BIG_FISH_MAX_SCALE := 0.9  # Fish.ADJUST_BIG_FISH_MAX_SCALE (AdjustedScaleFish not needed in POC)

# ──────────────────────── Static config ────────────────────────
static var _meta: Dictionary = {}
static var _bodies: Dictionary = {}
static var _textures: Dictionary = {}
static var _visuals: Dictionary = {}

# ──────────────────────── State ────────────────────────
var type: int = 0
var hordeId: int = -1
var mover := FishMover.new()
var body := PhysBody.new()
var meta: Dictionary = {}

var spriteScale: float = 1.0
var defaultScale: float = 0.9
var minScale: float = 0.9
var maxScale: float = 1.25
var scaleFactor: float = 0.9
var roomScale: float = 1.0
var _scale: float = 0.0
var sizeCollision := Vector2.ZERO

var spriteFish: Sprite2D = null
var spineSkin: Node2D = null  # FishWithSpineSkin.spineSkin / SpineFish.spine
var _animFrames: Array = []  # loadAnimation: frame textures (frame fish)
var _animDelay := 0.0
var _animTime := 0.0
var visual: Dictionary = {}
var skinId := 0  # Fish._skinId: the fish skin item of the room theme (0 = default)
var spriteBubble: Sprite2D = null
var isDead := false
var isMovingDone := false


static func loadConfig() -> void:
	if not _meta.is_empty():
		return
	_meta = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	if FileAccess.file_exists(VISUAL_PATH):
		_visuals = JSON.parse_string(FileAccess.get_file_as_string(VISUAL_PATH))
	for b in JSON.parse_string(FileAccess.get_file_as_string(BODY_PATH)):
		var circles: Array = []
		for c in b["circleBody"]:
			# FishPhysicCircleBodyConfig.readConfig: radius * 0.25 (cocostudio body scale)
			circles.append({"pos": Vector2(c["pos"]["x"], c["pos"]["y"]), "radius": float(c["radius"]) * 0.25})
		_bodies[int(b["id"])] = circles


static func getMeta(fish_type: int) -> Dictionary:
	loadConfig()
	return _meta["fish"].get(str(fish_type), {})


static func getBulletMeta(gun_id: int) -> Dictionary:
	loadConfig()
	return _meta["bullet"].get(str(gun_id), _meta["bullet"]["0"])


## sheet = client_master plist path ("res_vn/texture/sheet/small-fish-2.plist"); frames come from
## tools/pipeline/build_assets.py: res_<mk>/<dir>/<stem>.plist -> assets/markets/<mk>/<dir>/frames/<stem>/<frame>.tres
static func loadFrame(sheet: String, frame: String) -> Texture2D:
	var key := sheet + "/" + frame
	if not _textures.has(key):
		var root := sheet.get_slice("/", 0)
		var assets := "assets/common" if root == "res" else "assets/markets/" + root.trim_prefix("res_")
		var p := FRAME_DIR % [assets, sheet.trim_prefix(root + "/").get_base_dir(), sheet.get_file().get_basename(), frame]
		_textures[key] = load(p) if ResourceLoader.exists(p) else null
	return _textures[key]


# ──────────────────────── Public API ────────────────────────

## FishManager.addFishByType: reset -> setRoomScale -> setTransform -> setScaleFactor -> setPath
func setup(fish_data: Dictionary, room_scale: float, current_time: float) -> void:
	type = fish_data["fishId"]
	hordeId = fish_data["hordeId"]
	meta = getMeta(type)
	spriteScale = meta.get("spriteScale", 1.0)
	defaultScale = meta.get("defaultScale", 0.9)
	minScale = meta.get("minScale", 0.9)
	maxScale = meta.get("maxScale", 1.25)
	# Fish.loadSprite: sizeCollision = sprite size * spriteScale * 0.5, broadphase radius = max side * spriteScale * 0.5
	var w: float = meta.get("w", 100)
	var h: float = meta.get("h", 100)
	sizeCollision = Vector2(w * spriteScale * 0.5, h * spriteScale * 0.5)
	body.setRadius(maxf(w, h) * spriteScale * 0.5)
	body.setCircleBody(_bodies.get(type, [{"pos": Vector2(w * 0.5, h * 0.5), "radius": minf(w, h) * 0.5}]))
	# reset()
	scaleFactor = minScale
	roomScale = 1.0
	setScale(scaleFactor * roomScale)
	setRoomScale(room_scale)
	mover.setTransform(fish_data["transform"])
	if fish_data.has("seeder") and fish_data["seeder"]["bonusType"] > 0:
		setScaleFactor(fish_data["seeder"]["prize"], fish_data["seeder"]["hitRate"])
	mover.setPath(OrbitConfig.getOrbitById(fish_data["orbitId"]), current_time - fish_data["appearSecond"], current_time)
	_syncBody()
	_initSprite()


func setRoomScale(value: float) -> void:
	roomScale = value
	setScale(scaleFactor * value)


func setScaleFactor(prize: float, hit_rate: float) -> void:
	if prize <= 0 or hit_rate <= 0:
		return
	var temp_scale := (hit_rate / prize) * defaultScale
	if scaleFactor >= temp_scale:
		return
	scaleFactor = clampf(temp_scale, minScale, maxScale)
	setScale(scaleFactor * roomScale)


## Fish.setScale (node scale + body scale/offset)
func setScale(s: float) -> void:
	if _scale == s:
		return
	_scale = s
	body.setScale(s)
	body.setOfset(sizeCollision * s)


## Fish.updateClock — returns false when the path just finished
func updateClock(current_time: float) -> bool:
	var alive := mover.updateClock(current_time)
	_syncBody()
	return alive


func isAlive() -> bool:
	return not mover.isDead and not mover.isMovingDone and mover.movingTime > 0


func getPos() -> Vector2:
	return mover.pos


# ──────────────────────── Hit ────────────────────────

var _hitTween: Tween = null


## takeHit: tint toward dark red (TintBy(0.4, 0x7F - 255, -255, -255)) and alpha 220, then back
func takeHit(_userId: int = -1) -> void:
	var node := _visualNode()
	if node == null or isDead:
		return
	if _hitTween and _hitTween.is_valid():
		_hitTween.kill()
	node.self_modulate = Color.WHITE
	_hitTween = node.create_tween()
	_hitTween.tween_property(node, "self_modulate:r", 0x7F / 255.0, 0.4)
	_hitTween.parallel().tween_property(node, "self_modulate:g", 0.0, 0.4)
	_hitTween.parallel().tween_property(node, "self_modulate:b", 0.0, 0.4)
	_hitTween.parallel().tween_property(node, "self_modulate:a", 220 / 255.0, 0.2)
	_hitTween.tween_property(node, "self_modulate", Color.WHITE, 0.4)


# ──────────────────────── Catch effect ────────────────────────

## Fish.DEFAULT_BUBBLES (FishBubbleFiles.js); VIP bullet bubbles come with the bullet skins
const DEFAULT_BUBBLES := {"small": "room_Bubble.png", "big": "room_Bubble2.png", "type": 3}


## loadCatchBubble: big bubble when the reward is over 100 x the smallest gun of the zone
func loadCatchBubble(reward: float) -> void:
	removeCatchBubble()
	var file: String = DEFAULT_BUBBLES["big"] if reward > RoomModule.getInstance().getGunMinCurChannel() * 100 else DEFAULT_BUBBLES["small"]
	spriteBubble = Sprite2D.new()
	spriteBubble.name = "bubble"
	spriteBubble.texture = ResMgr.getTexture(file)
	spriteBubble.position = spriteFish.position if spriteFish else Vector2.ZERO
	add_child(spriteBubble)
	move_child(spriteBubble, 0)


func removeCatchBubble() -> void:
	if spriteBubble:
		spriteBubble.queue_free()
		spriteBubble = null


## performEffectCatch(canon, destination, count, reward, callback, timeSpeed): the fish is wrapped in a bubble that
## pops (0.5 s), then it flies to the cannon (destination, Cocos point) shrinking to 0.1 in 1.5 s
func performEffectCatch(destination: Vector2, reward: float, to_view: Callable, callback: Callable = Callable(), timeSpeed: float = 1.0) -> void:
	if isDead:
		return
	isDead = true
	mover.isDead = true
	loadCatchBubble(reward)
	if spriteBubble and spriteBubble.texture and spriteFish and spriteFish.texture:
		var fsize := spriteFish.texture.get_size() * spriteFish.scale.abs()
		var bubbleScale := maxf(floorf(fsize.x), floorf(fsize.y)) / spriteBubble.texture.get_size().x
		if bubbleScale <= 0:
			bubbleScale = 1.0
		spriteBubble.scale = Vector2.ONE * bubbleScale
		var b := spriteBubble.create_tween()
		b.tween_property(spriteBubble, "scale", Vector2.ONE * (bubbleScale + 0.3), 0.2 / timeSpeed)
		b.tween_property(spriteBubble, "scale", Vector2.ONE * (bubbleScale - 0.2), 0.2 / timeSpeed)
		b.tween_property(spriteBubble, "scale", Vector2.ONE * bubbleScale, 0.1 / timeSpeed)
	var t := create_tween()
	t.tween_interval(0.5 / timeSpeed)
	t.tween_property(self, "position", to_view.call(destination), 1.5 / timeSpeed)
	t.parallel().tween_property(self, "scale", Vector2(0.1, 0.1), 1.5 / timeSpeed)
	t.tween_callback(func():
		isMovingDone = true
		removeCatchBubble()
		if callback.is_valid():
			callback.call())


# ──────────────────────── Private ────────────────────────

## Fish.setRotation / setPos order from updateClock; FISH_NOT_ROTATE keeps gc.myRotation (0 in Cocos space)
func _syncBody() -> void:
	body.setRotation(0.0 if meta.get("notRotate", false) else mover.rotation)
	body.setPosition(mover.pos)


## the captured visual of the fish: the skin of the room theme (RoomModule.getFishSkin) or the default one
func getVisual(fishType: int, skinId: int = 0) -> Dictionary:
	var v: Dictionary = _visuals.get(str(fishType), {})
	var skins: Dictionary = v.get("skins", {})
	if skinId > 0 and skins.has(str(skinId)):
		var s: Dictionary = skins[str(skinId)].duplicate()
		s["name"] = v.get("name", "")
		s["skinId"] = skinId
		return s
	return v


## loadSprite + loadAnimation / _addFishSpine with the captured visual of the skin
## TODO(GĐ2): collision size from the skin sprite (uses the default skin size)
func _initSprite() -> void:
	skinId = RoomModule.getInstance().getFishSkin(type)
	visual = getVisual(type, skinId)
	var isSkin: bool = visual.has("skinId")
	if spriteFish == null:
		spriteFish = Sprite2D.new()
		add_child(spriteFish)
	spriteFish.texture = loadFrame(meta.get("sheet", ""), meta.get("frame", ""))
	spriteFish.scale = Vector2.ONE * (float(visual.get("spriteScale", spriteScale)) if isSkin else spriteScale)
	spriteFish.visible = true
	_animFrames = []
	var frames: Array = visual.get("frames", [])
	if isSkin and not frames.is_empty():
		var t0 := _skinFrame(visual.get("sheet", ""), frames[0])
		if t0:
			spriteFish.texture = t0
	if frames.size() > 1 and visual.get("sheet"):
		for f in frames:
			var tex := _skinFrame(visual["sheet"], f)
			if tex:
				_animFrames.append(tex)
		var fps: float = visual.get("fps", 14)
		var factor: float = visual.get("factorSpeedAnim", 1)
		_animDelay = (1.0 / factor) / fps if fps > 0 else 0.0
		_animTime = 0.0
	var sp: Dictionary = visual.get("spine", {})
	if spineSkin and (sp.is_empty() or spineSkin.get_meta(&"atlas", "") != sp["atlas"]):
		spineSkin.queue_free()  # another skin: the JS replaces the spine when the atlas differs
		spineSkin = null
	if not sp.is_empty() and spineSkin == null:
		var path := SpineUtils.resolveAtlas(sp["atlas"])
		var s := SpineUtils.createFromAtlas(path) if path != "" else null
		if s:
			spineSkin = s
			s.set_meta(&"atlas", sp["atlas"])
			add_child(s)
			s.position = Vector2(sp["x"], -sp["y"])  # Cocos y up
			s.rotation_degrees = sp["rotation"]
			s.scale = Vector2(sp["scaleX"], sp["scaleY"])
			var anim = sp.get("anim")
			s.get_animation_state().set_animation(anim["name"] if anim else "idle", anim["loop"] if anim else true, 0)
			if sp.get("timeScale") != null:
				s.get_animation_state().set_time_scale(sp["timeScale"])
	if spineSkin:
		spriteFish.visible = false  # the spine replaces the frame sprite (kept for its size)
	if type == RoomConstants.FishType.FISH_FOX:
		_addFoxAura()


# ──────────────────────── Fox (Fox in Fish.js) ────────────────────────

var aura: CCParticleSystem = null
var _foxFires: Array[Sprite2D] = []


## addAura + addFire + runActionFire: the fox_aura particle (additive, grouped) behind, three fires spinning above
func _addFoxAura() -> void:
	var tex := spriteFish.texture
	var sz := tex.get_size() if tex else Vector2.ZERO
	var auraPos := Vector2(spriteFish.position.x - 0.113 * sz.x * spriteFish.scale.x,
		spriteFish.position.y - 0.113 * sz.y * spriteFish.scale.y)  # y + ... in Cocos (y up)
	aura = CCParticleSystem.create(Res.fox_aura_plist)
	aura.name = "fox_aura"
	aura.setTotalParticles(50)
	aura.blendSrc = 1
	aura.blendDst = 1
	aura._updateBlend()
	aura.position = auraPos
	aura.scale = Vector2.ONE * 1.2
	aura.setPositionType(CCParticleSystem.TYPE_GROUPED)
	add_child(aura)
	move_child(aura, 0)
	var fireTex := ResMgr.getFrame("fox_fire.png")
	var specs := [[Vector2(0.85, -0.85), 0.0, 360.0], [Vector2(0.86, 0.86), -120.0, -360.0], [Vector2(0.86, 0.86), 120.0, -360.0]]
	for i in 3:
		var f := Sprite2D.new()
		f.name = "fire%d" % (i + 1)
		f.texture = fireTex
		f.centered = false
		if fireTex:
			var fs := fireTex.get_size()
			f.offset = -Vector2(1.07 * fs.x, 0.6 * fs.y)  # anchor (1.07, 0.4), y up
		f.position = auraPos
		f.scale = specs[i][0]
		f.rotation_degrees = specs[i][1]
		f.z_index = 1
		add_child(f)
		_foxFires.append(f)
		f.modulate.a = 127 / 255.0
		var spin := f.create_tween().set_loops()
		spin.tween_property(f, "rotation_degrees", specs[i][2], 4.0).as_relative()
		var fade := f.create_tween().set_loops()
		fade.tween_property(f, "modulate:a", 1.0, 2.0)
		fade.tween_property(f, "modulate:a", 127 / 255.0, 2.0)


# ──────────────────────── Death without the catch flight ────────────────────────

## Fish.disappear(action): the fish fades out in 1 s, then it is done (removed by the caller's callback)
func disappear(action: bool, onDone: Callable = Callable()) -> void:
	isDead = true
	mover.isDead = true
	hordeId = -1
	if not action:
		return
	var node := _visualNode()
	var t := node.create_tween()
	t.tween_property(node, "modulate:a", 0.0, 1.0)
	t.tween_callback(func():
		isMovingDone = true
		if onDone.is_valid():
			onDone.call())


## Fox.dead / Dragon.dead: aura and fires hide, the fish fades (5/30 s wait, 15/30 s fade, 15/30 s), light + soul
## (fox) or the explosion particle (dragon) where it died
func dead(onDone: Callable = Callable()) -> void:
	isDead = true
	mover.isDead = true
	if aura:
		aura.visible = false
	for f in _foxFires:
		f.visible = false
	var node := _visualNode()
	var t := node.create_tween()
	t.tween_interval(5 / 30.0)
	t.tween_property(node, "modulate:a", 0.0, 15 / 30.0)
	t.tween_interval(15 / 30.0)
	t.tween_callback(func():
		isMovingDone = true
		if onDone.is_valid():
			onDone.call())
	if type == RoomConstants.FishType.FISH_FOX:
		_addDeadLight()
		_addSoul(Res.fox_soul_plist, 1.0, true)
	elif type == RoomConstants.FishType.DRAGON:
		_addSoul(Res.dragon_explosion_plist, 1.2, false)


## two fox_light flashes around the aura
func _addDeadLight() -> void:
	if get_node_or_null("fox_light"):
		return
	var base := aura.position if aura else Vector2.ZERO
	var l0 := _light("fox_light", base + Vector2(2.76, -0.52), 0.64)
	var t0 := l0.create_tween()
	t0.tween_interval(1 / 30.0)
	t0.tween_property(l0, "modulate:a", 1.0, 4 / 30.0)
	t0.tween_property(l0, "modulate:a", 0.0, 35 / 30.0)
	t0.tween_callback(l0.queue_free)
	l0.create_tween().tween_property(l0, "scale", Vector2.ONE * 1.6, 3 / 30.0)
	var l1 := _light("light01", base + Vector2(56.69, -18.13), 0.56)
	var t1 := l1.create_tween()
	t1.tween_interval(6 / 30.0)
	t1.tween_property(l1, "modulate:a", 0.5, 4 / 30.0)
	t1.tween_property(l1, "modulate:a", 0.0, 3 / 30.0)
	t1.tween_callback(l1.queue_free)
	var s1 := l1.create_tween()
	s1.tween_interval(4 / 30.0)
	s1.tween_property(l1, "scale", Vector2.ONE * 2.4, 6 / 30.0)


func _light(n: String, p: Vector2, s: float) -> Sprite2D:
	var l := Sprite2D.new()
	l.name = n
	l.texture = ResMgr.getFrame("fox_light.png")
	l.position = p
	l.scale = Vector2.ONE * s
	l.modulate.a = 0
	add_child(l)
	move_child(l, 0)
	return l


## the soul particle goes to the fish's parent at its position (auto removed), above the fish
func _addSoul(file: String, s: float, turnWithBoard: bool) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var soul := CCParticleSystem.create(file)
	soul.name = "soul"
	soul.setAutoRemoveOnFinish(true)
	soul.scale = Vector2.ONE * s
	soul.position = position
	if turnWithBoard and RoomScene.instance:
		soul.rotation_degrees = RoomScene.instance.myRotation  # setRotation(gc.myRotation)
	soul.z_index = z_index + 1
	parent.add_child(soul)


func _process(dt: float) -> void:
	if _animFrames.size() > 1 and _animDelay > 0 and spriteFish.visible:
		_animTime += dt
		spriteFish.texture = _animFrames[int(_animTime / _animDelay) % _animFrames.size()]


## the node that shows the fish (spine skin or frame sprite)
func _visualNode() -> Node2D:
	return spineSkin if spineSkin else spriteFish


## Render pose: interpolated between orbit points so motion is smooth at any refresh rate.
func updateView(current_time: float, to_view: Callable) -> void:
	var pose := mover.getSmoothPose(current_time)
	position = to_view.call(pose[0])
	scale = Vector2.ONE * _scale
	# setRotation / setFlipX: only spriteFish is flipped, scaleX = +-1 like the JS (spine skins are not)
	if meta.get("notRotate", false):
		rotation_degrees = 0.0
		spriteFish.scale.x = -1.0 if mover.flipDirection < 0 else 1.0
	else:
		rotation_degrees = pose[1]
		if meta.get("flipX", false):
			spriteFish.scale.x = -1.0 if pose[1] >= 0 and pose[1] <= 180 else 1.0


# ──────────────────────── Target lock (hồng tâm / auto aim) ────────────────────────

var canTargeting := true  # ThunderCat turns it off
var idPosTarget := -1  # the circle of the body the bullets aim at
var _targetCircleBodyId := -1
var spriteHongTam: Sprite2D = null


## Utility.rectCollisionCircle (rect.width / height are the right / top edges in the JS calls: (30, 30, w - 30, h - 30))
static func rectCollisionCircle(rect: Rect2, c: Vector2, r: float) -> bool:
	var dx := c.x - maxf(rect.position.x, minf(c.x, rect.position.x + rect.size.x))
	var dy := c.y - maxf(rect.position.y, minf(c.y, rect.position.y + rect.size.y))
	return dx * dx + dy * dy < r * r


## isValid(rect): alive and one of its circles is on the table
func isValid(rect: Rect2) -> bool:
	if isMovingDone or mover.isMovingDone or isDead:
		return false
	for c in body.getCircleBodyPhysic():
		if rectCollisionCircle(rect, c["pos"], c["radius"] * _scale):
			return true
	return false


## canTarget: not leaving the table within 1.5 s (0.1 s while frozen)
func canTarget(inFreeze: bool = false) -> bool:
	var dtime := 0.1 if inFreeze else 1.5
	return mover.movingTime <= mover.movingTimeEst - dtime and canTargeting and not isDead


## getPosAutoFire2(rect): where to shoot — the chosen circle (or the first one on the table) 0.5 s ahead on the path
func getPosAutoFire2(rect: Rect2, inFreeze: bool = false) -> Variant:
	var dtime := 0.0 if inFreeze else 0.5
	var posBK := body.position
	var n := mover.listPoints.size()
	var time := mover.movingTime + dtime
	var idx := FishMover._round((time * n) / mover.movingTimeEst) if mover.movingTimeEst > 0 else 0
	if idx > 0 and idx < n:
		body.setPosition(mover.transformPoint(mover.listPoints[idx]))
	var circles := body.getCircleBodyPhysic()
	var result: Variant = null
	if _targetCircleBodyId >= 0 and _targetCircleBodyId < circles.size():
		idPosTarget = _targetCircleBodyId
		result = circles[_targetCircleBodyId]["pos"]
	else:
		for i in circles.size():
			if rectCollisionCircle(rect, circles[i]["pos"], circles[i]["radius"] * _scale):
				idPosTarget = i
				result = circles[i]["pos"]
				break
	body.setPosition(posBK)
	return result


## getPosNet: the aimed circle (where the net opens for a target bullet)
func getPosNet() -> Vector2:
	var circles := body.getCircleBodyPhysic()
	return circles[clampi(idPosTarget, 0, circles.size() - 1)]["pos"] if not circles.is_empty() else getPos()


## getPosLineAutoFire(rect): the marked circle while the marker is on screen, else the first circle on the table
func getPosLineAutoFire(rect: Rect2) -> Variant:
	var circles := body.getCircleBodyPhysic()
	if circles.is_empty():
		return null
	var cur: Vector2 = circles[clampi(_targetCircleBodyId, 0, circles.size() - 1)]["pos"]
	if spriteHongTam:
		var w: Vector2 = RoomScene.instance._toLogic(spriteHongTam.get_global_transform_with_canvas().origin) if RoomScene.instance else cur
		if w.x >= 0 and w.x <= RoomUtil.WIN_SIZE.x and w.y >= 0 and w.y <= RoomUtil.WIN_SIZE.y:
			return cur
	for i in circles.size():
		if rectCollisionCircle(rect, circles[i]["pos"], circles[i]["radius"] * _scale):
			updatePosHongTamSprite(i)
			idPosTarget = i
			return circles[i]["pos"]
	return null


## the body circle in this node (Cocos: circle pos - half the scaled sprite, y up)
func _circleLocal(i: int) -> Vector2:
	var cfg: Array = _bodies.get(type, [])
	if cfg.is_empty():
		return Vector2.ZERO
	var c: Vector2 = cfg[clampi(i, 0, cfg.size() - 1)]["pos"]
	var half := Vector2(meta.get("w", 100), meta.get("h", 100)) * spriteScale * 0.5
	var p := c - half
	return Vector2(p.x, -p.y)


## showSpriteHongTam(value, touchPoint): the spinning target marker on the touched circle (else the first one)
func showSpriteHongTam(value: bool, touchPoint = null, s: float = 1.0) -> void:
	_targetCircleBodyId = 0
	if spriteHongTam:
		spriteHongTam.visible = value
	elif value:
		spriteHongTam = Sprite2D.new()
		spriteHongTam.name = "spriteHongTam"
		spriteHongTam.texture = ResMgr.getFrame("common_icon_HongTam.png")
		s = s * (0.8 / _scale) if _scale > 0 else s
		spriteHongTam.scale = Vector2.ONE * s
		spriteHongTam.z_index = 1
		add_child(spriteHongTam)
		var spin := spriteHongTam.create_tween().set_loops()
		spin.tween_property(spriteHongTam, "rotation_degrees", 180.0, 2.0).as_relative()
		var pulse := spriteHongTam.create_tween().set_loops()
		pulse.tween_property(spriteHongTam, "scale", Vector2.ONE * s, 1.0)
		pulse.tween_property(spriteHongTam, "scale", Vector2.ONE * (s - 0.25), 1.0)
	var p := _circleLocal(0)
	if touchPoint != null:
		# touchPoint: a point of the board (Cocos); find the circle under it
		var local: Vector2 = to_local(RoomScene.instance.imageInGame.get_global_transform() * RoomScene.instance.toView(touchPoint)) if RoomScene.instance else Vector2.ZERO
		var cfg: Array = _bodies.get(type, [])
		for i in cfg.size():
			var cp := _circleLocal(i)
			if local.distance_to(cp) <= cfg[i]["radius"]:
				p = cp
				_targetCircleBodyId = i
				break
	if spriteHongTam:
		spriteHongTam.position = p


func updatePosHongTamSprite(id: int) -> void:
	if spriteHongTam == null:
		return
	spriteHongTam.position = _circleLocal(id)
	_targetCircleBodyId = id


## a frame of a skin animation: the skin frames can sit in several sheets, then any loaded sheet has it
func _skinFrame(sheet: String, frame: String) -> Texture2D:
	var t := loadFrame(sheet, frame)
	return t if t else ResMgr.getFrame(frame)
