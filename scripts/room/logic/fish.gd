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
const ADJUST_BIG_FISH_MAX_SCALE := 0.9  # Fish.ADJUST_BIG_FISH_MAX_SCALE
## Fish.AdjustedScaleFish: their max scale is cut by ADJUST_BIG_FISH_MAX_SCALE
const ADJUSTED_SCALE_FISH := [RoomConstants.FishType.FISH_CADENPIN, RoomConstants.FishType.FISH_TIENCAVANG,
	RoomConstants.FishType.FISH_TIENCAHONG, RoomConstants.FishType.FISH_CATHANTAI, RoomConstants.FishType.FISH_COC,
	RoomConstants.FishType.DRAGON, RoomConstants.FishType.THUNDER_CAT]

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
var blockMove := false  # the fish holds its place (shock, Megalot intro); its clock still runs
## fishTypePool (PoolIngame): the lives of this node; a delayed call that captured it skips a fish pooled since
var poolLife := 0
var _tweens: Array[Tween] = []  # the running actions of the fish (killed when it goes back to its pool)


static func loadConfig() -> void:
	if not _meta.is_empty():
		return
	_meta = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	# the fish frames only the cache holds are freed on a screen change (11 fish sheets stayed loaded in the lobby)
	ResourceManager.addReleasableCache(_textures)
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
	reset()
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
	_setHalfRate(halfRateSmallSpines and get_script() == Fish and spineSkin != null and type in HALF_RATE_TYPES)
	_initCulling()
	_refreshProcess()


## Fish.reset (a fish from fishTypePool starts a new life): the per-life state of a new fish
func reset() -> void:
	isDead = false
	isMovingDone = false
	blockMove = false
	_shocked = false
	canTargeting = true
	idPosTarget = -1
	_targetCircleBodyId = -1
	hordeId = -1
	_prize = 0.0
	_hitRate = 0.0
	_scale = 0.0
	mover = FishMover.new()
	body = PhysBody.new()
	visible = true
	modulate = Color.WHITE
	self_modulate = Color.WHITE
	scale = Vector2.ONE
	rotation = 0.0
	z_index = 0
	_animTime = 0.0
	_effectTime = 0.0
	_fruitTimer = 0.0
	_buffListenId = 0


## Fish.onRetain (fishTypePool.put): the spine tracks cleared; in Godot also every running action killed (a Tween of
## a node out of the tree only pauses), the catch bubble back to bubblePool and the per-life children (target mark,
## shield, emo, electrocuted flash, fox aura / fires / lights, toad aura, dragon effect, Pegasus particle, festival
## bubble) dropped: a pooled fish keeps its node, frame sprite, spine and shadow. It stays dead while pooled, so a
## stale reference (a gun's target, a bullet's) lets it go.
func onRetain() -> void:
	poolLife += 1
	isDead = true
	isMovingDone = true
	mover.isDead = true
	_killTweens()
	removeCatchBubble()
	setIsBuffedEnabled(false)
	_setCulled(false)
	_setHalfRate(false)
	var keep := [spriteFish, spineSkin, spriteShadow]
	for c in get_children():
		if not c in keep:
			_dropChild(c)
	if spriteFish:
		for c in spriteFish.get_children():
			_dropChild(c)
	aura = null
	_foxFires.clear()
	spriteHongTam = null
	_imgWantedMark = null
	effectElectrocuted = null
	pegasusParticle = null
	spriteAura = null
	_spriteEffectBuff = null
	_effectFrames = []
	_imgBubble = null
	_imgFruit = null
	_fruitPool = []
	_currentFruitId = -1
	_currentFruitIndex = 0
	_fruitTween = null
	_isReview = false
	for n in keep:
		if n:
			(n as CanvasItem).modulate = Color.WHITE
			(n as CanvasItem).self_modulate = Color.WHITE
	if spriteShadow:
		spriteShadow.modulate = Color8(20, 20, 20, 150)
	var sp := spineSkin as SpineSprite
	if sp:
		sp.get_animation_state().clear_tracks()
		sp.get_animation_state().set_time_scale(1.0)
		sp.get_skeleton().set_to_setup_pose()


## removeFromParent(true) at once: a fish reused in the same frame must not find it by name
func _dropChild(c: Node) -> void:
	c.get_parent().remove_child(c)
	c.queue_free()


## runAction on the fish / its pictures: tracked so the pool can stop it (stopAllActions)
func _track(t: Tween) -> Tween:
	_tweens = _tweens.filter(func(x): return x.is_valid())
	_tweens.append(t)
	return t


func _killTweens() -> void:
	for t in _tweens:
		if t.is_valid():
			t.kill()
	_tweens.clear()
	for t in [_hitTween, _electrocutedTween]:
		if t and t.is_valid():
			t.kill()
	_hitTween = null
	_electrocutedTween = null


## the pooled fish made when the room is entered (RoomModule.createPool): its type and pictures, no path / body yet
func prebuild(fishType: int) -> void:
	type = fishType
	meta = getMeta(type)
	spriteScale = meta.get("spriteScale", 1.0)
	_initCoreSprite()


func setRoomScale(value: float) -> void:
	roomScale = value
	setScale(scaleFactor * value)


var _prize := 0.0
var _hitRate := 0.0


func getPrize() -> float:
	return _prize


func getHitRate() -> float:
	return _hitRate


func setScaleFactor(prize: float, hit_rate: float) -> void:
	if prize <= 0 or hit_rate <= 0:
		return
	_prize = prize
	_hitRate = hit_rate
	var temp_scale := (hit_rate / prize) * defaultScale
	if scaleFactor >= temp_scale:
		return
	var max_scale := maxScale
	if type in ADJUSTED_SCALE_FISH:
		max_scale *= ADJUST_BIG_FISH_MAX_SCALE
	scaleFactor = temp_scale
	if scaleFactor < minScale:
		scaleFactor = minScale
	elif scaleFactor > max_scale:
		scaleFactor = max_scale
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


# ──────────────────────── Wanted mark / chat ────────────────────────

var _imgWantedMark: Sprite2D = null


## initWantedMark (guild league): a bubble over the fish with the VIP coupon (tutorialData.fishHasCoupon) or, for a
## fish of my guild league, the league score token; none for the other fish
func initWantedMark() -> void:
	if _imgWantedMark and is_instance_valid(_imgWantedMark):
		_dropChild(_imgWantedMark)
	_imgWantedMark = null
	var iconWanted := ""
	var s := 1.0
	var td: Object = TutorialData.getInstance()
	if td.has_method(&"fishHasCoupon") and td.call(&"fishHasCoupon", type):
		iconWanted = "icon_vip_coupon_gold.png"
		s = 2.0
	elif GuildManager.getInstance().hasFishInLeague(type):
		iconWanted = "icon_guild_league_score.png"
		s = 2.5
	if iconWanted == "":
		return
	_imgWantedMark = Sprite2D.new()
	_imgWantedMark.name = "_imgWantedMark"
	_imgWantedMark.texture = ResMgr.getFrame("bubble_item.png")
	_imgWantedMark.scale = Vector2.ONE * 0.4
	_imgWantedMark.position = Vector2(0, -(float(meta.get("h", 100)) * 0.5 + 20))  # Cocos (0, height / 2 + 20)
	var token := Sprite2D.new()
	token.name = "_imgWantedToken"
	token.texture = ResMgr.getFrame(iconWanted)
	token.scale = Vector2.ONE * s
	_imgWantedMark.add_child(token)  # the bubble's centre (Sprite2D origin)
	add_child(_imgWantedMark)
	_adjustWantedMark()


## the piranha (upside down) wears it under its belly; the others keep the default place
func _adjustWantedMark() -> void:
	if _imgWantedMark and type == RoomConstants.FishType.PIRANHA:
		_imgWantedMark.scale = Vector2.ONE * 0.5
		_imgWantedMark.rotation_degrees = 180
		_imgWantedMark.position = Vector2(0, float(meta.get("h", 100)) * 0.5 + 40)


func getWantedMark() -> Sprite2D:
	return _imgWantedMark


## chat(message, time, theme): the room's call-out at this fish ("catch me" of the tutorial)
func chat(message: String, time: float = 5, _theme: int = GuiCallOut.THEME.NORMAL) -> void:
	if RoomScene.instance:
		RoomScene.instance.showHint(self, message, time)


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

## loadCatchBubble(reward, canon, isFromBomb): the bubble of the catcher's VIP bullet (FishBubbleFiles), big when the
## reward is over 100 x the smallest gun of the zone, its super mode one when powered up; a lion (not by a bomb) gets
## the big default bubble
func loadCatchBubble(reward: float, canon: GuiUserInRoom = null, isFromBomb: bool = false) -> void:
	removeCatchBubble()
	var type_ := 3
	var file := "room_Bubble2.png"
	if not (self is Lion and not isFromBomb):
		var vip: int = canon.bulletVIPType if canon else -1
		var config: Dictionary = FishBubbleFiles.BUBBLE_FILES.get(vip, FishBubbleFiles.DEFAULT_BUBBLES)
		type_ = int(config.get("type", 3))
		file = config["big"] if reward > RoomModule.getInstance().getGunMinCurChannel() * 100 else config["small"]
		if canon and canon._superModeId > 0 and config.has("super"):
			file = config["super2"] if canon._superModeId == 2 and config.has("super2") else config["super"]
	spriteBubble = PoolIngame.getBubble(file)  # bubblePool.get(file)
	spriteBubble.position = spriteFish.position if spriteFish else Vector2.ZERO
	if type_ == 1:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		spriteBubble.material = mat
	elif type_ == 4:
		spriteBubble.modulate = Color8(0xFE, 0xF9, 0x1B)
	CCZOrder.addChild(self, spriteBubble, 0)  # addChild(bubble, 0): over the fish, under the z 1 marks


func removeCatchBubble() -> void:
	if spriteBubble:
		PoolIngame.putBubble(spriteBubble)  # bubblePool.put
		spriteBubble = null


## performEffectCatch(canon, destination, count, reward, callback, timeSpeed): the fish is wrapped in a bubble that
## pops (0.5 s), then it flies to the cannon (destination, Cocos point) shrinking to 0.1 in 1.5 s
func performEffectCatch(destination: Vector2, reward: float, to_view: Callable, callback: Callable = Callable(), timeSpeed: float = 1.0,
		canon: GuiUserInRoom = null, fromBomb: bool = false) -> void:
	if spriteShadow:
		spriteShadow.visible = false
	if isDead:
		return
	isDead = true
	mover.isDead = true
	_setCulled(false)
	loadCatchBubble(reward, canon, fromBomb)
	if spriteBubble and spriteBubble.texture and spriteFish and spriteFish.texture:
		var fsize := spriteFish.texture.get_size() * spriteFish.scale.abs()
		var bubbleScale := maxf(floorf(fsize.x), floorf(fsize.y)) / spriteBubble.texture.get_size().x
		if bubbleScale <= 0:
			bubbleScale = 1.0
		spriteBubble.scale = Vector2.ONE * bubbleScale
		var b := PoolIngame.trackTween(spriteBubble, spriteBubble.create_tween())
		b.tween_property(spriteBubble, "scale", Vector2.ONE * (bubbleScale + 0.3), 0.2 / timeSpeed)
		b.tween_property(spriteBubble, "scale", Vector2.ONE * (bubbleScale - 0.2), 0.2 / timeSpeed)
		b.tween_property(spriteBubble, "scale", Vector2.ONE * bubbleScale, 0.1 / timeSpeed)
	var t := _track(create_tween())
	t.tween_interval(0.5 / timeSpeed)
	t.tween_property(self, "position", to_view.call(destination), 1.5 / timeSpeed)
	t.parallel().tween_property(self, "scale", Vector2(0.1, 0.1), 1.5 / timeSpeed)
	t.tween_callback(func():
		isMovingDone = true
		removeCatchBubble()
		if callback.is_valid():
			callback.call())


# ──────────────────────── Private ────────────────────────

## Fish.setRotation / setPos order from updateClock; FISH_NOT_ROTATE keeps gc.myRotation (upright on the turned board)
func _syncBody() -> void:
	if blockMove:
		return
	body.setRotation(_myRotation() if meta.get("notRotate", false) else mover.rotation)
	body.setPosition(mover.pos)


## gc.myRotation (0, or 180 for the top seats)
func _myRotation() -> float:
	return RoomScene.instance.myRotation if RoomScene.instance else 0.0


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


## setUpForReview(fishType): the fish's picture only (spine / animated frames), no path, no body — the fish-lib
## info popup and other previews
func setUpForReview(fishType: int) -> void:
	type = fishType
	meta = getMeta(type)
	spriteScale = meta.get("spriteScale", 1.0)
	_initSprite()
	if _imgWantedMark:
		_imgWantedMark.visible = false
	if type == RoomConstants.FishType.FESTIVAL_FISH:  # FestivalFish.setUpForReview: no bubble
		_isReview = true
		if _imgBubble:
			_imgBubble.visible = false
	if _isPegasus():  # Pegasus.setUpForReview: upright
		if spineSkin:
			spineSkin.rotation_degrees = 0
		if pegasusParticle:
			pegasusParticle.rotation_degrees = 0


## loadSprite + loadAnimation / _addFishSpine with the captured visual of the skin, then the per-type extras
## (the body circles come from the fish type, FishPhysicCircleBodyConfig, whatever the skin — as in the JS)
func _initSprite() -> void:
	_initCoreSprite()
	if type == RoomConstants.FishType.FISH_FOX:
		_addFoxAura()
	_addPegasusParticle()
	_initShadow()
	if type == RoomConstants.FishType.FISH_COC:
		_loadAuraAnimation()
	elif type == RoomConstants.FishType.DRAGON:
		_addDragonEffect()
	elif type == RoomConstants.FishType.FESTIVAL_FISH:
		_initFestivalRewards()
	_refreshProcess()
	initWantedMark()  # ctor / reset: "check guild league"


## the frame sprite (+ its animation frames) and the spine of the skin; a pooled fish keeps them and gets the
## spine's place, animation, time scale and skin again
func _initCoreSprite() -> void:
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
		_dropChild(spineSkin)  # another skin: the JS replaces the spine when the atlas differs
		spineSkin = null
	if type == RoomConstants.FishType.FESTIVAL_FISH and not sp.is_empty():
		sp = _festivalSpine(sp)
	if not sp.is_empty() and spineSkin == null:
		var path: String = sp["atlas"] if str(sp["atlas"]).begins_with("res://") else SpineUtils.resolveAtlas(sp["atlas"])
		var s := SpineUtils.createFromAtlas(path) if path != "" else null
		if s:
			spineSkin = s
			s.set_meta(&"atlas", sp["atlas"])
			add_child(s)
	if spineSkin and not sp.is_empty():
		var s := spineSkin as SpineSprite
		s.position = Vector2(sp["x"], -sp["y"])  # Cocos y up
		s.rotation_degrees = sp["rotation"]
		s.scale = Vector2(sp["scaleX"], sp["scaleY"])
		var anim = sp.get("anim")
		s.get_animation_state().set_animation(anim["name"] if anim else "idle", anim["loop"] if anim else true, 0)
		s.get_animation_state().set_time_scale(sp["timeScale"] if sp.get("timeScale") != null else 1.0)
		if sp.get("skin"):  # spine.setSkin (the Pegasus kinds share one atlas)
			s.get_skeleton().set_skin_by_name(str(sp["skin"]))
	if spineSkin:
		spriteFish.visible = false  # the spine replaces the frame sprite (kept for its size)
	refresh_event_skin_art()


func refresh_event_skin_art() -> void:
	if not is_instance_valid(spriteFish):
		return
	var layer := spriteFish.get_node_or_null("EventDragonSkinArt") as Sprite2D
	var art: Texture2D
	if type == RoomConstants.FishType.DRAGON and OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX and is_instance_valid(RoomScene.instance):
		art = load("res://scenes/event/skin_puzzle_demo/variant_art.gd").equipped_dragon_art()
	if art == null or spriteFish.texture == null or not spriteFish.visible:
		if layer:
			layer.hide()
			spriteFish.self_modulate.a = 1.0
		return
	if not layer:
		layer = Sprite2D.new()
		layer.name = "EventDragonSkinArt"
		spriteFish.add_child(layer)
	layer.texture = art
	var target := spriteFish.texture.get_size()
	var source := art.get_size()
	layer.scale = Vector2.ONE * minf(target.x / source.x, target.y / source.y)
	layer.show()
	spriteFish.self_modulate.a = 0.0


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
	CCZOrder.addChild(self, aura, -1)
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
		CCZOrder.addChild(self, f, 2)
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
	_setCulled(false)
	hordeId = -1
	if _isPegasus() and spineSkin:
		spineSkin.get_animation_state().set_animation("move_out", false, 0)
	if not action:
		return
	var node := _visualNode()
	var t := _track(node.create_tween())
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
	_setCulled(false)
	if aura:
		aura.visible = false
	for f in _foxFires:
		f.visible = false
	var node := _visualNode()
	var t := _track(node.create_tween())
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
	CCZOrder.addChild(self, l, -1)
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
	var t := Time.get_ticks_usec()
	if _halfRate:
		_updateSpineHalfRate(dt)
	_updateDragonEffect(dt)
	_updateFestival(dt)
	if _animFrames.size() > 1 and _animDelay > 0 and spriteFish.visible:
		_animTime += dt
		spriteFish.texture = _animFrames[int(_animTime / _animDelay) % _animFrames.size()]
		if spriteShadow:
			spriteShadow.texture = spriteFish.texture
	DebugOverlay.addPart(&"fishProc", t)


## _process only for a fish that has per-frame work (half-rate spine, frame animation, dragon / festival effect): a
## call per fish a frame costs ~30 us on a weak phone (Galaxy A10). The subclasses keep it (their own _process)
func _refreshProcess() -> void:
	set_process(get_script() != Fish or _halfRate or _animFrames.size() > 1 or _spriteEffectBuff != null
		or _imgFruit != null)


## the node that shows the fish (spine skin or frame sprite)
func _visualNode() -> Node2D:
	return spineSkin if spineSkin else spriteFish


## Render pose: interpolated between orbit points so motion is smooth at any refresh rate.
func updateView(current_time: float, to_view: Callable) -> void:
	if blockMove:
		return
	var pose := mover.getSmoothPose(current_time)
	var notRotate: bool = meta.get("notRotate", false)
	position = to_view.call(pose[0])
	if spriteShadow:  # updateShadow: away from the light, in the fish's own space (it turns with the fish)
		var t := Transform2D(deg_to_rad(pose[1] if not notRotate else _myRotation()), Vector2.ONE * _scale, 0, position)
		spriteShadow.position = t.affine_inverse() * (to_view.call(pose[0] * SHADOW_K) as Vector2)
	scale = Vector2.ONE * _scale
	# setRotation / setFlipX: only spriteFish is flipped, scaleX = +-1 like the JS (spine skins are not)
	if notRotate:  # rotate = gc.myRotation; setFlipX: valueRot = -1 on the turned board
		var rot := _myRotation()
		rotation_degrees = rot
		var valueRot := -1.0 if rot == 180 else 1.0
		spriteFish.scale.x = absf(spriteFish.scale.x) * (-valueRot if mover.flipDirection < 0 else valueRot)
	else:
		rotation_degrees = pose[1]
		if has_node(^"nodeEmo"):
			updateEmoTroll()
		if meta.get("flipX", false) and _myRotation() == 0:  # FISH_FLIP_X: only when gc.myRotation === 0
			spriteFish.scale.x = absf(spriteFish.scale.x) * (-1.0 if pose[1] >= 0 and pose[1] <= 180 else 1.0)


# ──────────────────────── Offscreen culling (Godot only) ────────────────────────

## how far a spine reaches from the fish's origin (fish space, unscaled), per atlas / skin / place of the spine on the
## fish: [reach, samples]. Sampled on the fish on the table (their posed skeleton's bounds, every CULL_SAMPLE_EVERY
## frames, CULL_MAX_SAMPLES per kind), so it costs nothing up front; a kind is culled once CULL_MIN_SAMPLES are in
static var _spineReach: Dictionary = {}
static var cullOffscreen := true  # off: every spine always updates (tests/scene/test_room_perf.gd compares)
const CULL_SAMPLE_EVERY := 3
const CULL_MIN_SAMPLES := 40
const CULL_MAX_SAMPLES := 200
const CULL_MARGIN := 1.2  # on the sampled reach (+ CULL_PAD px)
const CULL_PAD := 24.0
static var _cullCounter := 0
var _cullKey := ""  # "": never culled
var _cullPhase := 0  # the frame of the CULL_SAMPLE_EVERY this fish samples on
var _culled := false


## the spine of a fish far off the table is hidden: a hidden SpineSprite still runs its animation clock
## (AnimationState.update) but skips the pose, the world transforms and the mesh rebuild, so it shows the same pose
## as without culling when it comes back. The path, the body and every hit test run on data (FishMover / PhysBody),
## never on the spine. Only the plain Fish is culled (Megalot / Lion / ThunderCat listen to their spine's events,
## which a hidden spine does not send); a dead fish (caught, fading) always shows. `viewRect`: the visible rect in
## the fish layer's space (RoomScene, once a frame, before the spines pose).
func updateCulling(viewRect: Rect2) -> void:
	if _cullKey == "" or not cullOffscreen:
		return
	if not is_instance_valid(spineSkin):  # the spine dropped (a frame fish now)
		_cullKey = ""
		_culled = false
		return
	var e: Array = _spineReach[_cullKey]
	if not _culled and e[1] < CULL_MAX_SAMPLES and (Engine.get_process_frames() + _cullPhase) % CULL_SAMPLE_EVERY == 0:
		var sp := spineSkin as SpineSprite
		e[0] = maxf(e[0], _rectReach(sp.transform, sp.get_skeleton().get_bounds()))  # the pose it shows now
		e[1] += 1
	if e[1] < CULL_MIN_SAMPLES:
		return
	var r: float = (e[0] * CULL_MARGIN + CULL_PAD) * absf(_scale)
	var off := not isDead and (position.x + r < viewRect.position.x or position.x - r > viewRect.end.x
		or position.y + r < viewRect.position.y or position.y - r > viewRect.end.y)
	if off != _culled:
		_setCulled(off)


## setup: the kind of spine of this life ("" = not culled)
func _initCulling() -> void:
	_setCulled(false)
	_cullKey = ""
	var sp := spineSkin as SpineSprite
	if sp == null or get_script() != Fish:
		return
	var sk = visual.get("spine", {}).get("skin")
	_cullKey = "%s|%s|%s" % [sp.get_meta(&"atlas", ""), str(sk) if sk else "", sp.transform]
	_cullCounter += 1
	_cullPhase = _cullCounter % CULL_SAMPLE_EVERY
	if not _spineReach.has(_cullKey):
		_spineReach[_cullKey] = [0.0, 0]


## only a change touches the spine (the other code never hides it, a subclass may)
func _setCulled(value: bool) -> void:
	if value == _culled:
		return
	_culled = value
	if spineSkin:
		spineSkin.visible = not value


func isCulled() -> bool:
	return _culled


static func _rectReach(xf: Transform2D, b: Rect2) -> float:
	var m := 0.0
	for c in [b.position, b.end, Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.position.y)]:
		m = maxf(m, (xf * c).length())
	return m


# ──────────────────────── Small fish spines at half rate (Godot only) ────────────────────────

## the many small fish of a wave: their spine poses every other frame with the time of both frames (the animation
## clock is the same, the pose shows at 30 Hz); half of them on even frames, half on odd ones
const HALF_RATE_TYPES := [RoomConstants.FishType.FISH_NEMO, RoomConstants.FishType.FISH_CAXANH,
	RoomConstants.FishType.FISH_CABACHTUOC, RoomConstants.FishType.FISH_CACHIM, RoomConstants.FishType.FISH_CADENLONG,
	RoomConstants.FishType.FISH_CAXANHDAI, RoomConstants.FishType.FISH_RUA, RoomConstants.FishType.FISH_STARFISH,
	RoomConstants.FishType.FISH_CAXANHTENLUA]
static var halfRateSmallSpines := true  # off: every spine poses each frame (tests/scene/test_room_perf.gd compares)
static var _halfRatePhase := 0
var _halfRate := false
var _phase := 0
var _spineDt := 0.0
var _spineFresh := false  # a new life poses on its first frame whatever its phase


func _setHalfRate(on: bool) -> void:
	var sp := spineSkin as SpineSprite
	_halfRate = on and sp != null
	_spineDt = 0.0
	_spineFresh = _halfRate
	if _halfRate:
		_halfRatePhase += 1
		_phase = _halfRatePhase % 2
	if sp:
		sp.update_mode = SpineConstant.UpdateMode_Manual if _halfRate else SpineConstant.UpdateMode_Process


func _updateSpineHalfRate(dt: float) -> void:
	if not is_instance_valid(spineSkin):  # the spine dropped (another skin / a frame fish)
		_halfRate = false
		return
	_spineDt += dt
	if _spineFresh or (Engine.get_process_frames() + _phase) % 2 == 0:
		_spineFresh = false
		(spineSkin as SpineSprite).update_skeleton(_spineDt)
		_spineDt = 0.0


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


## the fish layer z when not on target (RoomUtil.getLocalZOrderByFishType; 0 = a plain fish)
func getBaseZIndex() -> int:
	return 0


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
		CCZOrder.addChild(self, spriteHongTam, 1)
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


# ──────────────────────── Shock (thunder cat) ────────────────────────

var _shocked := false


# ──────────────────────── Anti-bomb / anti-shock (FishAntiBombBehavior) ────────────────────────

const EMO_TROLL := {20: "emo_Dragon.png", 23: "emo_ThunderCat.png", 65: "emo_KimLong.png", 66: "emo_MocLong.png",
	67: "emo_ThuyLong.png", 68: "emo_HoaLong.png", 69: "emo_ThoLong.png"}


## the fish types the server protects from bombs and the thunder cat (CONSTANTS ANTI_BOMB_FISH_IDS)
func isAntiBomb() -> bool:
	var ids: Array = LobbyModule.getInstance()._data.get("ANTI_BOMB_FISH_IDS", [])
	return ids.has(type)


func isAntiShock() -> bool:
	return isAntiBomb()


## where the shield / emo go: the frame sprite (hidden for spine fish, like the JS), the cat itself
func _getParentForShield() -> Node2D:
	return self if type == RoomConstants.FishType.THUNDER_CAT else spriteFish


## shieldUp: three additive glows grow and fade on the fish (about 3 s)
func shieldUp() -> void:
	AntiBombFx.shieldUp(_getParentForShield())


func hasShield() -> bool:
	var p := _getParentForShield()
	return p != null and p.get_node_or_null("nodeShield") != null


## emoTroll: a speech bubble with the mocking emoticon of the boss (left of the fish on the right half), 4 s
func emoTroll() -> void:
	var parent := _getParentForShield()
	if parent == null or not parent.is_visible_in_tree():
		return
	AntiBombFx.emoTroll(self, EMO_TROLL.get(type, ""), Vector2.ZERO, _emoRotation(), position.x >= RoomUtil.WIN_SIZE.x * 0.5)


## getNodeEmoRotation: upright for my view
func _emoRotation() -> float:
	return -rotation_degrees + (RoomScene.instance.myRotation if RoomScene.instance else 0)


func updateEmoTroll() -> void:
	var node := get_node_or_null("nodeEmo") as Node2D
	if node:
		AntiBombFx.layout(node, _emoRotation(), position.x >= RoomUtil.WIN_SIZE.x * 0.5)


func isLiving() -> bool:
	return isAlive() and not isDead


## affectShock: the fish stops, its animation runs 4x faster
func affectShock() -> void:
	if isAntiShock() or isDead or _shocked:
		return
	_shocked = true
	blockMove = true
	_setAnimSpeed(4.0)


func deActiveShock() -> void:
	if isAntiShock() or isDead or not _shocked:
		return
	_shocked = false
	blockMove = false
	_setAnimSpeed(1.0)


func isShocked() -> bool:
	return _shocked


func _setAnimSpeed(f: float) -> void:
	var sp := spineSkin as SpineSprite
	if sp:
		sp.get_animation_state().set_time_scale(f)
	elif _animFrames.size() > 1:
		var fps: float = visual.get("fps", 14)
		var factor: float = visual.get("factorSpeedAnim", 1) * f
		_animDelay = (1.0 / factor) / fps if fps > 0 else 0.0


# ──────────────────────── Electrocuted (electric eel lines) ────────────────────────

var effectElectrocuted: Sprite2D = null
var _electrocutedTween: Tween = null


## electrocuted(color): the ElecHit flash on the fish (0.5 s, then fades) and the fish wriggles x4 for 0.5 s
func electrocuted(color: Color) -> void:
	if effectElectrocuted == null:
		effectElectrocuted = Sprite2D.new()
		effectElectrocuted.name = "effectElectrocuted"
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		effectElectrocuted.material = m
		CCZOrder.addChild(self, effectElectrocuted, 100)  # local z 100: over the fish's own children
	if _electrocutedTween and _electrocutedTween.is_valid():
		_electrocutedTween.kill()
	effectElectrocuted.visible = true
	effectElectrocuted.modulate = Color(color, 150 / 255.0)
	var frames := FrameAnim.names("ElecHit_", 56, 2, 5, 2)
	FrameAnim.play(effectElectrocuted, frames, 0.5 / maxi(frames.size(), 1), 0)
	var fx := effectElectrocuted.texture
	if fx:
		effectElectrocuted.scale = Vector2.ONE * minf(_electrocutedFishHeight() * 1.3 / fx.get_size().y, 1.1)
	var t := create_tween()
	_electrocutedTween = t
	t.tween_interval(0.5)
	t.tween_property(effectElectrocuted, "modulate:a", 0.0, 0.2)
	t.tween_callback(func(): effectElectrocuted.visible = false)
	# play / stopEffectElectrocuted (factorSpeedAnim 4 then 1), not while the thunder cat shock holds it
	if not isDead and not _shocked:
		_setAnimSpeed(4)
		var life := poolLife
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(self) and poolLife == life and not isDead and not _shocked:
				_setAnimSpeed(1))


func _electrocutedFishHeight() -> float:
	if spriteFish and spriteFish.texture:
		return spriteFish.texture.get_size().y * absf(spriteFish.scale.y)
	return body.radius * 2 if body else 100.0


# ──────────────────────── Appear, buffed outline, Pegasus (Fish.appear / Pegasus.js) ────────────────────────

const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")
static var _outlineMat: ShaderMaterial = null
var _buffListenId := 0
var pegasusParticle: CCParticleSystem = null


## appear (RoomScene.onFishAppear): the outline when a buff that boosts this fish is on, and its toggle from now on;
## the Pegasus plays its "init" entry before idling
func appear() -> void:
	visible = true
	if type == RoomConstants.FishType.FESTIVAL_FISH:
		_festivalAppear()
	checkBuffedIcon()
	var buffId := ItemsManager.getInstance().getAffectedBuffForFishId(type)
	if buffId and _buffListenId != buffId:
		_buffListenId = buffId
		EventBus.addListenerToNode(self, CustomEvent.ITEM_BUFF_TOGGLE_STATE + str(buffId), func(on): setIsBuffedEnabled(bool(on)))
	if _isPegasus() and spineSkin:
		var st = spineSkin.get_animation_state()
		st.set_animation("init", false, 0)
		st.add_animation("idle", 0, true, 0)


func checkBuffedIcon() -> void:
	var buffId := ItemsManager.getInstance().getAffectedBuffForFishId(type)
	if buffId:
		setIsBuffedEnabled(FreemodeData.getInstance().isUsingBuffs([buffId]))


## ShaderUtils.yellowOutline / clearOutlineShader on the spine (all its attachments) or the frame sprite; one material
## shared by every outlined fish (its uniforms are never changed per fish)
func setIsBuffedEnabled(isActive: bool) -> void:
	var mat: ShaderMaterial = null
	if isActive:
		if _outlineMat == null:
			_outlineMat = ShaderMaterial.new()
			_outlineMat.shader = OUTLINE_SHADER
		mat = _outlineMat
	if spineSkin:
		spineSkin.set("normal_material", mat)
	elif spriteFish:
		spriteFish.material = mat


func isBuffedOutlined() -> bool:
	if spineSkin:
		return spineSkin.get("normal_material") != null
	return spriteFish != null and spriteFish.material != null


func _isPegasus() -> bool:
	var T := RoomConstants.FishType
	return type in [T.PEGASUS_WHITE, T.PEGASUS_SKY, T.PEGASUS_DIVINE]


## Sky / Divine Pegasus: the yellow / blue particle trail (addParticleEffect at the fish, turned 180)
func _addPegasusParticle() -> void:
	var T := RoomConstants.FishType
	if pegasusParticle or not type in [T.PEGASUS_SKY, T.PEGASUS_DIVINE]:
		return
	# addParticleEffect sets the position to cc.p(0, 0): create() alone leaves the plist sourcePosition (361, 521)
	pegasusParticle = UIUtils.addParticleEffect(self, Res.particle_pegasus_yellow if type == T.PEGASUS_SKY else Res.particle_pegasus_blue,
		Vector2.ZERO, false)
	if pegasusParticle == null:
		return
	pegasusParticle.name = "pegasusParticle"
	pegasusParticle.rotation_degrees = 180


# ──────────────────────── Shadow (loadSprite / haveShadow / updateShadow, native only in the JS) ────────────────────────

## light at the board origin, LIGHT_POS_Z 150 above, the fish FISH_DEPTH 5 under: the shadow point = pos x 150 / 145
const SHADOW_K := 150.0 / (150.0 - 5.0)
var spriteShadow: Sprite2D = null


func haveShadow() -> bool:
	var T := RoomConstants.FishType
	return type in [T.FISH_NEMO, T.FISH_CAXANH, T.FISH_CABACHTUOC, T.FISH_CACHIM, T.FISH_CADENLONG, T.FISH_CAXANHDAI,
		T.FISH_RUA, T.FISH_STARFISH, T.FISH_CAXANHTENLUA, T.FISH_CADUOI, T.FISH_TIENCADO, T.FISH_TIENCAHONG,
		T.FISH_TIENCAHOCSINH, T.FISH_CADENPIN]


## the same frame, dark (20, 20, 20), 150 alpha, 0.9 x the fish, behind it
func _initShadow() -> void:
	if not haveShadow() or spriteFish == null or spineSkin:
		return
	if spriteShadow == null:
		spriteShadow = Sprite2D.new()
		spriteShadow.name = "spriteShadow"
		CCZOrder.addChild(self, spriteShadow, -1)
	spriteShadow.visible = true  # performEffectCatch hid it in the last life
	spriteShadow.texture = spriteFish.texture
	spriteShadow.scale = Vector2.ONE * absf(spriteFish.scale.y) * 0.9
	spriteShadow.modulate = Color8(20, 20, 20, 150)


# ──────────────────────── Gold toad aura (Coc) / VIP room dragon effect (Dragon._addEffect) ────────────────────────

var spriteAura: Sprite2D = null
var _spriteEffectBuff: Sprite2D = null
var _effectFrames: Array = []
var _effectTime := 0.0


## Coc.loadAuraAnimation: the aura behind the toad (turns -15 degrees in 1.3 s, waits 0.5 s, again), the toad at 1.4
func _loadAuraAnimation() -> void:
	if spriteAura or spriteFish == null:
		return
	spriteFish.scale = Vector2.ONE * 1.4
	spriteAura = Sprite2D.new()
	spriteAura.name = "spriteAura"
	spriteAura.texture = ResMgr.getFrame("aura_00000.png")
	spriteAura.show_behind_parent = true
	spriteFish.add_child(spriteAura)
	var t := spriteAura.create_tween().set_loops()
	t.tween_property(spriteAura, "rotation_degrees", -15.0, 1.3).as_relative()
	t.tween_interval(0.5)


## Dragon._addEffect: in the VIP gold / VIP royal rooms the dragon carries the DragonAnim_ frames (14 frames in 1 s)
func _addDragonEffect() -> void:
	var sid: int = RoomScene.instance.screenId if RoomScene.instance else ScreenMgr.getCurScreenId()
	if not sid in [ScreenMgr.SCREEN_ID.ROOM_VIP, ScreenMgr.SCREEN_ID.ROOM_VIP_ROYAL]:
		if _spriteEffectBuff:
			_spriteEffectBuff.queue_free()
			_spriteEffectBuff = null
		return
	if _spriteEffectBuff or spriteFish == null:
		return
	_effectFrames = []
	for i in range(0, 28, 2):
		var tex := ResMgr.getFrame("DragonAnim_%05d.png" % i)
		if tex:
			_effectFrames.append(tex)
	if _effectFrames.is_empty():
		return
	_spriteEffectBuff = Sprite2D.new()
	_spriteEffectBuff.name = "_spriteEffectBuff"
	_spriteEffectBuff.texture = _effectFrames[0]
	_spriteEffectBuff.scale = Vector2.ONE * 0.9
	var fs := spriteFish.texture.get_size() if spriteFish.texture else Vector2.ZERO
	_spriteEffectBuff.position = Vector2(0, fs.y * 0.1)  # (w / 2, h * 0.4) of the sprite, Cocos y up -> 0.1 h below centre
	CCZOrder.addChild(spriteFish, _spriteEffectBuff, 1)


func _updateDragonEffect(dt: float) -> void:
	if _spriteEffectBuff == null or _effectFrames.is_empty():
		return
	_effectTime += dt
	_spriteEffectBuff.texture = _effectFrames[int(_effectTime * _effectFrames.size()) % _effectFrames.size()]


# ──────────────────────── Festival fish (FestivalFish.js, Event16) ────────────────────────

var _imgBubble: Sprite2D = null
var _imgFruit: Sprite2D = null
var _fruitPool: Array = []
var _currentFruitId := -1
var _currentFruitIndex := 0
var _fruitTimer := 0.0
var _isReview := false
var _fruitTween: Tween = null  # the running fruit spin (stopped by _showBasket)


## the theme's spine (captured with the default theme; Lac Viet / Black Friday sit 15 lower: +45 instead of +60)
func _festivalSpine(sp: Dictionary) -> Dictionary:
	var mgr := Event16Manager.getInstance()
	var s := sp.duplicate()
	s["atlas"] = mgr.getFishSpineAtlas()
	if mgr.getTheme() in [Event16Constants.THEME.LAC_VIET, Event16Constants.THEME.BLACK_FRIDAY]:
		s["y"] = float(s.get("y", 0)) - 15
	return s


## _initRewards: the bubble above the fish holding the fruit my gun can win
func _initFestivalRewards() -> void:
	if _imgBubble:
		return
	var mgr := Event16Manager.getInstance()
	_imgBubble = Sprite2D.new()
	_imgBubble.name = "_imgBubble"
	_imgBubble.texture = mgr.getFrame("festival_fish_bubble.png")
	_imgBubble.scale = Vector2.ONE * 0.4
	_imgBubble.position = Vector2(0, -205 if mgr.getTheme() == Event16Constants.THEME.HALLOWEEN else -190)
	add_child(_imgBubble)
	_imgFruit = Sprite2D.new()
	_imgFruit.name = "_imgFruit"
	_imgFruit.show_behind_parent = true
	_imgBubble.add_child(_imgFruit)
	_fruitPool = []
	_currentFruitId = -1
	_currentFruitIndex = 0


func _festivalAppear() -> void:
	setFruitByGunPower(RoomModule.getInstance().getCurrentGunPower())
	for e in [CustomEvent.ON_GUN_CHANGED, CustomEvent.ON_SUPER_MODE_CHANGED, CustomEvent.EVENT16_BASKET_CHANGED]:
		EventBus.addListenerToNode(self, e, func(_d = null): setFruitByGunPower(RoomModule.getInstance().getCurrentGunPower()))


## the fruits of my gun power (Event16 ingame drops, getInGameDropPool); one after the other every second.
## Basket mode: only the basket, shown still. Nothing to show (e.g. today's baskets all received): no bubble
## (set before the pool compare, as reset() shows the bubble again while the old pool is empty too)
func setFruitByGunPower(gunPower: int) -> void:
	if _imgFruit == null:
		return
	var pool: Array = Event16Data.getInstance().getInGameDropPool(gunPower)
	_imgBubble.visible = not _isReview and not pool.is_empty()
	if pool == _fruitPool:
		return
	_fruitPool = pool
	if _fruitPool.is_empty():
		_imgFruit.visible = false
	elif _isBasketPool():
		_showBasket()
	else:
		_imgFruit.visible = true
		_currentFruitIndex = 0
		_changeFruit()


## _isBasketPool: the basket mode pool (the basket only) — it stands still, no spinning / hiding as the fruits
func _isBasketPool() -> bool:
	return _fruitPool.size() == 1 and int(_fruitPool[0]) == ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET


func _showBasket() -> void:
	if _fruitTween and _fruitTween.is_valid():  # stopAllActions
		_fruitTween.kill()
	_currentFruitId = int(_fruitPool[0])
	_imgFruit.texture = Event16Manager.getInstance().getFrame(Event16Constants.getFruitImageFromId(_currentFruitId))
	_imgFruit.rotation_degrees = 0
	_imgFruit.scale = Vector2.ONE
	_imgFruit.visible = true


func _changeFruit() -> void:
	if _isBasketPool():
		return
	if _currentFruitIndex >= _fruitPool.size():
		_currentFruitIndex = 0
		if _fruitPool.size() == 1:
			var t := _imgFruit.create_tween().set_parallel()  # _hideFruit
			_fruitTween = t
			t.tween_property(_imgFruit, "rotation_degrees", _imgFruit.rotation_degrees + 720, 0.1).set_ease(Tween.EASE_IN)
			t.tween_property(_imgFruit, "scale", Vector2.ZERO, 0.1)
			return
	if not _fruitPool.is_empty():
		setFruit(int(_fruitPool[_currentFruitIndex]))
	_currentFruitIndex += 1


## the fruit spins out (0.1 s), changes, spins back in
func setFruit(fruitId: int) -> void:
	if fruitId <= 0 or _imgFruit == null or isDead or _currentFruitId == fruitId:
		return
	_currentFruitId = fruitId
	var tex := Event16Manager.getInstance().getFrame(Event16Constants.getFruitImageFromId(fruitId))
	var t := _imgFruit.create_tween()
	_fruitTween = t
	t.set_parallel()
	t.tween_property(_imgFruit, "rotation_degrees", _imgFruit.rotation_degrees + 720, 0.1).set_ease(Tween.EASE_IN)
	t.tween_property(_imgFruit, "scale", Vector2.ONE * 0.3, 0.1)
	t.chain().tween_callback(func():
		_imgFruit.texture = tex
		_imgFruit.rotation_degrees = -720)
	t.chain().tween_property(_imgFruit, "rotation_degrees", 0.0, 0.1).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_imgFruit, "scale", Vector2.ONE, 0.1)


func _updateFestival(dt: float) -> void:
	if _imgFruit == null or _fruitPool.is_empty() or isDead:
		return
	_fruitTimer += dt
	if _fruitTimer >= 1.0:  # schedule(_changeFruit, 1)
		_fruitTimer = 0
		_changeFruit()
