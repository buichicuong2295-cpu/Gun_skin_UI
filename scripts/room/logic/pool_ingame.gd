## PoolIngame — src/game/room/logic/poolIngame.js: the room's node pools, so the fishing room reuses its fish,
## bullets, nets, reward / exp / gold labels, reward particles, catch bubbles, touch bubbles and bullet trails
## instead of making and freeing them (Android lagged on the Node.new / queue_free churn).
##   fishTypePool        getFish(type) / putFish(fish)         per fish type, max gainMax(type)
##   bulletPool          getBullet(gunId) / putBullet(b)        60
##   netPool             getNet(bulletType) / putNet(net)       40
##   labelRewardBmPool   getLabelRewardBm(str) / put...         15
##   labelExpPool        getLabelExp(exp) / put...              15
##   labelGoldPlusPool   getLabelGoldPlus(num) / put...         25 (InteractAni, also outside the room)
##   particleRewardPool  getParticleReward(pos) / put...        10
##   bubblePool          getBubble(file) / putBubble(s)         30 (Fish catch bubble)
##   touchBubblePool     getTouchBubble(pos) / put...           8 (EffectTouch)
##   BulletTrailPool     getBulletTrail() / putBulletTrail(t)   30 (frame by frame VIP trails)
## (touchCirclePool, 5, is RoomScene._touchCirclePool / _createTouchBubble.)
## createPool(roomType) fills the fish / particle / bullet / net pools when the room is entered (RoomModule.createPool,
## after the join zone); the other pools fill lazily like the JS.
##
## Godot notes:
## - a pooled node is out of the tree (remove_child on put, the caller add_child's it on get): it costs nothing per
##   frame (no _process, no draw, no CCZOrder sort, not in the layers' children), it can go to another parent (the
##   gold label, the catch bubble), and its EventBus node listeners drop on tree_exiting. Hiding + PROCESS_MODE_DISABLED
##   would keep every pooled fish in _fishLayer's child list and sorts, and still need the same state reset.
## - a Tween bound to a node only pauses while the node is out of the tree and runs on when it is back, so every
##   tween of a pooled node is tracked (trackTween) and killed on put / get (killTweens).
## - unlike the JS (pools for the whole app life), clearAll() frees every pooled node when the room exits
##   (RoomScene._exit_tree), so nothing leaks from one room to the next; createPool runs again in the next room.
class_name PoolIngame
extends RefCounted

const BULLET_MAX := 60
const NET_MAX := 40
const LABEL_REWARD_BM_MAX := 15
const LABEL_EXP_MAX := 15
const LABEL_GOLD_PLUS_MAX := 25
const PARTICLE_REWARD_MAX := 10
const BUBBLE_MAX := 30
const TOUCH_BUBBLE_MAX := 8
const BULLET_TRAIL_MAX := 30

const META_IN_POOL := &"_inPool"
const META_TWEENS := &"_poolTweens"

static var _fishPools: Dictionary = {}  # fish type -> Array[Fish]
static var _fishMax: Dictionary = {}
static var _fishFull := false
static var _bullets: Array = []
static var _bulletFull := false
static var _nets: Array = []
static var _netFull := false
static var _labelRewardBm: Array = []
static var _labelExp: Array = []
static var _labelGoldPlus: Array = []
static var _particleReward: Array = []
static var _particleFull := false
static var _bubbles: Array = []
static var _touchBubbles: Array = []
static var _bulletTrails: Array = []


# ──────────────────────── Helpers ────────────────────────

## node.runAction(...) of a pooled node: the tween is killed when the node goes back to its pool
static func trackTween(node: Node, t: Tween) -> Tween:
	var list: Array = node.get_meta(META_TWEENS, [])
	list = list.filter(func(x): return x is Tween and (x as Tween).is_valid())
	list.append(t)
	node.set_meta(META_TWEENS, list)
	return t


## node.stopAllActions() for the tracked tweens
static func killTweens(node: Node) -> void:
	for t in node.get_meta(META_TWEENS, []):
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
	node.set_meta(META_TWEENS, [])


static func isPooled(node: Node) -> bool:
	return is_instance_valid(node) and bool(node.get_meta(META_IN_POOL, false))


## removeFromParent(false)
static func _detach(node: Node) -> void:
	var p := node.get_parent()
	if p:
		p.remove_child(node)


## removeFromParent(true)
static func _destroy(node: Node) -> void:
	_detach(node)
	node.queue_free()


## put: back in the pool (out of the tree, its tweens killed) unless the pool is full; a node already pooled is skipped
static func _keep(pool: Array, maxSize: int, node: Node) -> void:
	if not is_instance_valid(node) or isPooled(node):
		return
	killTweens(node)
	if pool.size() >= maxSize:
		_destroy(node)
		return
	_detach(node)
	node.remove_meta(&"_ccz")  # CCZOrder metas of the last parent
	node.remove_meta(&"_cca")
	node.set_meta(META_IN_POOL, true)
	pool.append(node)


static func _take(pool: Array) -> Node:
	while not pool.is_empty():
		var n = pool.pop_back()
		if is_instance_valid(n):
			n.set_meta(META_IN_POOL, false)
			return n
	return null


## RoomScene._exit_tree: every pooled node is freed (the live ones go with the room's tree)
static func clearAll() -> void:
	for pool in _fishPools.values():
		_freeAll(pool)
	_fishPools.clear()
	_fishMax.clear()
	for pool in [_bullets, _nets, _labelRewardBm, _labelExp, _labelGoldPlus, _particleReward, _bubbles,
			_touchBubbles, _bulletTrails]:
		_freeAll(pool)
	_fishFull = false
	_bulletFull = false
	_netFull = false
	_particleFull = false


static func _freeAll(pool: Array) -> void:
	for n in pool:
		if is_instance_valid(n):
			freeOrphan(n)
	pool.clear()


## a pooled node is out of the tree: freed now, not queued. When the app is killed in a room (iOS
## applicationWillTerminate -> Main::cleanup -> SceneTree.finalize) the queue is flushed only after the whole tree and
## the autoloads are deleted; the queued nodes then disconnected their signals from freed objects (their signal mutex:
## recursive_mutex::lock threw, SIGABRT on every kill in freemode)
static func freeOrphan(n: Node) -> void:
	if n.is_inside_tree():
		_destroy(n)
	else:
		n.free()


## the number of pooled nodes (tests / perf counters)
static func countPooled() -> Dictionary:
	var fish := 0
	for pool in _fishPools.values():
		fish += pool.size()
	return {"fish": fish, "bullet": _bullets.size(), "net": _nets.size(), "labelRewardBm": _labelRewardBm.size(),
		"labelExp": _labelExp.size(), "labelGoldPlus": _labelGoldPlus.size(), "particleReward": _particleReward.size(),
		"bubble": _bubbles.size(), "touchBubble": _touchBubbles.size(), "bulletTrail": _bulletTrails.size()}


static func fishPoolSize(fishType: int) -> int:
	return (_fishPools.get(fishType, []) as Array).size()


# ──────────────────────── RoomModule.createPool ────────────────────────

## createPool(roomType): when the room is entered, the fish of types 1 .. DRAGON (+ the VIP gold room's hermit crab,
## jelly fish, sea horse) up to their gainMax, 10 reward particles, 60 bullets and 40 nets are made and pooled
## (the Megalot of the JS list has its own class: not pooled, see putFish)
static func createPool(roomType: int) -> void:
	var T := RoomConstants.FishType
	if not _fishFull:
		var fishes: Array = []
		var types: Array = range(1, T.DRAGON + 1)
		if roomType == RoomConstants.ROOM_TYPE.VIP_GOLD:
			types.append_array([T.HERMIT_CRAB, T.JELLY_FISH, T.SEA_HORSE])
		for type in types:
			if not isPoolableType(type):
				continue
			for j in gainMax(type):
				var f := getFish(type)
				f.prebuild(type)
				fishes.append(f)
		for f in fishes:
			putFish(f)
		_fishFull = true
	if not _particleFull:
		var list: Array = []
		for i in PARTICLE_REWARD_MAX:
			list.append(getParticleReward(Vector2.ZERO))
		for p in list:
			putParticleReward(p)
		_particleFull = true
	if not _bulletFull:
		var list: Array = []
		for i in BULLET_MAX:
			var b := getBullet(2)
			b.prebuild(2)
			list.append(b)
		for b in list:
			putBullet(b)
		_bulletFull = true
	if not _netFull:
		var list: Array = []
		for i in NET_MAX:
			list.append(getNet(2))
		for n in list:
			putNet(n)
		_netFull = true


# ──────────────────────── fishTypePool ────────────────────────

## the boss fish with their own class and lifetime (Lion / ThunderCat free themselves, Megalot) are made and freed
## every time: one per wave at most, and their state (boards, skills, timers) is not worth a reuse reset
static func isPoolableType(fishType: int) -> bool:
	var T := RoomConstants.FishType
	return not fishType in [T.MEGALOT, T.LION, T.THUNDER_CAT]


static func getFish(fishID: int) -> Fish:
	if not _fishPools.has(fishID):
		_fishPools[fishID] = []
		_fishMax[fishID] = gainMax(fishID)
	var fish := _take(_fishPools[fishID]) as Fish
	if fish == null:
		fish = FishManager.createNewFishByType(fishID)
	return fish


static func putFish(fish: Fish) -> void:
	if not is_instance_valid(fish) or isPooled(fish):
		return
	if not isPoolableType(fish.type) or fish.get_script() != Fish:
		_destroy(fish)
		return
	var id := fish.type
	if not _fishPools.has(id):
		_fishPools[id] = []
		_fishMax[id] = gainMax(id)
	if (_fishPools[id] as Array).size() >= int(_fishMax[id]):
		_destroy(fish)
		return
	fish.onRetain()
	_keep(_fishPools[id], int(_fishMax[id]), fish)


static func gainMax(type: int) -> int:
	var T := RoomConstants.FishType
	match type:
		T.FISH_NEMO, T.FISH_CABACHTUOC, T.FISH_CAXANH, T.FISH_CACHIM, T.FISH_CADENLONG:
			return 10
		T.FISH_CAXANHDAI, T.FISH_RUA, T.FISH_CAXANHTENLUA:
			return 8
		T.FISH_STARFISH:
			return 8  # at most 9 a wave: no need for more
		T.FISH_CADUOI:
			return 3
		T.FISH_TIENCADO, T.FISH_TIENCAHONG, T.FISH_TIENCAHOCSINH:
			return 2
		T.FISH_CADENPIN, T.FISH_TIENCAVANG, T.FISH_CATHANTAI, T.FISH_COC, T.FISH_GA, T.FISH_FOX, T.SEA_DOG, \
				T.SAILOR_MERMAID, T.SHARK_MERMAID, T.BUSINESS_MERMAID, T.OCTOPUS_MERMAID, T.DRAGON, T.THUNDER_CAT, \
				T.WHEEL_BOSS, T.LION:
			return 1
		T.SEA_HORSE, T.JELLY_FISH, T.HERMIT_CRAB, T.GUPPY, T.KOI_FISH, T.GOLDFISH, T.SWORDFISH:
			return 3  # spine fish: a small pool to save memory
	return 1


# ──────────────────────── bulletPool ────────────────────────

static func getBullet(_gunID: int) -> Bullet:
	var b := _take(_bullets) as Bullet
	if b == null:
		b = Bullet.new()
	return b


## put: resetPiranha / resetElectricEel / resetPegasus (+ Bullet.onRetain: clone, fox tails, owner, target, trail)
static func putBullet(bullet: Bullet) -> void:
	if not is_instance_valid(bullet) or isPooled(bullet):
		return
	if _bullets.size() >= BULLET_MAX:
		_destroy(bullet)
		return
	bullet.onRetain()
	_keep(_bullets, BULLET_MAX, bullet)


# ──────────────────────── netPool ────────────────────────

## get(bulletType): the net picture of the bullet, opacity 255, scale 1, no action
static func getNet(bulletType: int) -> Sprite2D:
	var net := _take(_nets) as Sprite2D
	if net == null:
		net = Sprite2D.new()
	net.name = "net"
	net.texture = ResMgr.getTexture(RoomUtil.getNetImageResById(bulletType))
	net.set_meta(&"bulletType", bulletType)
	killTweens(net)
	net.modulate = Color.WHITE
	net.scale = Vector2.ONE
	net.rotation = 0
	net.z_index = 0
	return net


static func putNet(net: Node) -> void:
	_keep(_nets, NET_MAX, net)


# ──────────────────────── labelRewardBmPool ────────────────────────

## get(str): cc.LabelBMFont(str, res.font.reward_coin) (a centred holder), opacity 210, scale 0.5, white, no action
static func getLabelRewardBm(text: String) -> Control:
	var holder := _take(_labelRewardBm) as Control
	var l: Label
	if holder == null:
		holder = Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l = Label.new()
		l.name = "label"
		var ls := LabelSettings.new()
		ls.font = load(Res.font_reward_coin)
		ls.font_size = 32  # the .fnt size
		l.label_settings = ls
		holder.add_child(l)
	else:
		l = holder.get_child(0) as Label
	l.text = text
	l.size = l.get_minimum_size()
	l.position = -l.size * 0.5
	killTweens(holder)
	holder.modulate = Color(1, 1, 1, 210 / 255.0)
	holder.scale = Vector2(0.5, 0.5)
	holder.rotation = 0
	return holder


static func putLabelRewardBm(label: Node) -> void:
	_keep(_labelRewardBm, LABEL_REWARD_BM_MAX, label)


# ──────────────────────── labelExpPool ────────────────────────

## get(exp): TextWithIconFirst("+exp", common_exp.png, 40) cyan with a dark blue outline, icon x0.5, opacity 210, scale 0.5
static func getLabelExp(exp: float) -> TextWithIcon:
	var text := "+" + RoomUtil.numberToStr(exp)
	var label := _take(_labelExp) as TextWithIcon
	if label == null:
		label = TextWithIcon.createIconFirst(text, "common_exp.png", 40)
		label.setColor(Color8(0, 255, 255))
		label.enableOutline(Color8(6, 69, 97), 3)
	else:
		label.setString(text)
	killTweens(label)
	label.setIconScale(0.5)
	label.modulate = Color(1, 1, 1, 210 / 255.0)
	label.scale = Vector2(0.5, 0.5)
	label.rotation = 0
	return label


static func putLabelExp(label: Node) -> void:
	_keep(_labelExp, LABEL_EXP_MAX, label)


# ──────────────────────── labelGoldPlusPool ────────────────────────

## get(num): TextWithIcon "+num" (default font 40, common_small_gold.png); a reused one gets its text and gold icon back
## (Godot: also the label settings it was made with, as callers recolor / outline it — the JS kept their outline)
static func getLabelGoldPlus(num: float) -> TextWithIcon:
	var text := ("" if num < 0 else "+") + MeowUtils.numberToStringWithComma(num)
	var label := _take(_labelGoldPlus) as TextWithIcon
	if label == null:
		label = TextWithIcon.create(text, Utility.getDefaultFont(), 40, "common_small_gold.png")
		resetLabelGoldPlus(label)
		label.set_meta(&"_baseSettings", Utility._settings(label._text).duplicate())
	else:
		var base: LabelSettings = label.get_meta(&"_baseSettings")
		label._text.label_settings = base.duplicate()
		label._text.set_meta(&"_own_settings", true)
		label._icon.visible = true
		label.setString(text)
	label.setIcon("common_small_gold.png")
	killTweens(label)
	label.scale = Vector2.ONE
	label.rotation = 0
	label.modulate = Color.WHITE
	return label


## reset(label): opacity 255, yellow text, icon x1.2, black shadow (2, -2)
static func resetLabelGoldPlus(label: TextWithIcon) -> void:
	label.modulate.a = 1.0
	label.setColor(Color.YELLOW)
	label.setIconScale(1.2)
	label.enableShadow(Color.BLACK, Vector2(2, 2))  # Cocos (2, -2), y up


static func putLabelGoldPlus(label: Node) -> void:
	_keep(_labelGoldPlus, LABEL_GOLD_PLUS_MAX, label)


# ──────────────────────── particleRewardPool ────────────────────────

## get(pos): fire.plist, 200 particles, relative, end size 30, life 0.25, opacity 100; restarted at pos
static func getParticleReward(pos: Vector2) -> CCParticleSystem:
	var p := _take(_particleReward) as CCParticleSystem
	if p == null:
		p = CCParticleSystem.create(Res.boomb_plist)
		p.setTotalParticles(200)
		p.setPositionType(CCParticleSystem.TYPE_RELATIVE)
		p.endSize = 30
		p.life = 0.25
		p.modulate.a = 100 / 255.0
	killTweens(p)
	p.position = pos
	p.resetSystem()
	p.particleCount = 0  # the old particles are not drawn again
	p.queue_redraw()
	return p


static func putParticleReward(p: Node) -> void:
	_keep(_particleReward, PARTICLE_REWARD_MAX, p)


# ──────────────────────── bubblePool ────────────────────────

## get(file): the catch bubble sprite with that frame (the default bubble when the frame is missing), no action
static func getBubble(file: String) -> Sprite2D:
	var b := _take(_bubbles) as Sprite2D
	if b == null:
		b = Sprite2D.new()
	b.name = "bubble"
	b.texture = ResMgr.getTexture(file)
	if b.texture == null:
		b.texture = ResMgr.getTexture(FishBubbleFiles.DEFAULT_BUBBLES["small"])
	killTweens(b)
	b.material = null
	b.modulate = Color.WHITE
	b.scale = Vector2.ONE
	b.rotation = 0
	return b


static func putBubble(b: Node) -> void:
	_keep(_bubbles, BUBBLE_MAX, b)


# ──────────────────────── touchBubblePool ────────────────────────

## get(pos): an EffectTouch (6 small bubbles bursting from pos), restarted; it goes back by itself after 0.65 s
## (Godot: added to parent first, its tweens start in the tree)
static func getTouchBubble(pos: Vector2, parent: Node, z: int = 0) -> EffectTouch:
	var e := _take(_touchBubbles) as EffectTouch
	if e == null:
		e = EffectTouch.new()
	e.name = "effect"
	e.z_index = z
	parent.add_child(e, true)
	e.reset(pos)
	return e


static func putTouchBubble(e: Node) -> void:
	if is_instance_valid(e) and e.has_method("stop"):
		e.stop()
	_keep(_touchBubbles, TOUCH_BUBBLE_MAX, e)


# ──────────────────────── BulletTrailPool ────────────────────────

## get: a frame by frame trail node ("trail" + its "sprite"); Bullet.createTrail sets its frames, anchor and scale
static func getBulletTrail() -> Node2D:
	var t := _take(_bulletTrails) as Node2D
	if t == null:
		t = Node2D.new()
		var sp := Sprite2D.new()
		sp.name = "sprite"
		sp.centered = false
		t.add_child(sp)
		t.set_meta(&"_bulletTrail", true)
	t.name = "trail"
	killTweens(t)
	t.modulate = Color.WHITE
	return t


static func putBulletTrail(t: Node) -> void:
	if not is_instance_valid(t):
		return
	var sp := t.get_node_or_null("sprite")
	var anim := sp.get_node_or_null("FrameAnim") if sp else null
	if anim:  # its frames stop with the trail
		sp.remove_child(anim)
		anim.queue_free()
	_keep(_bulletTrails, BULLET_TRAIL_MAX, t)
