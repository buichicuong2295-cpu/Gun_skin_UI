## EndlessBossGearChest — ported from src/game/endless-boss/view/payment/EndlessBossGearChest.js
## The rarity chest of a random gear pool (a forge pack gift): body / lid pictures of the pool's rarity, the "chestN"
## pose, the lid bobbing with its glow pulsing; drop down / jump out / open animations (not used by the forge tab).
## (playItemIdle: the JS repeats an instant callFunc(playCCSAnimIdle(2)) forever, which restarts the idle timeline
## every frame before its 2 s delay ends: the chest only stays at the idle start pose, as here.)
class_name EndlessBossGearChest
extends BaseNode

var _itemID := 0
var _rarity := 0


static func create() -> EndlessBossGearChest:
	var c := EndlessBossGearChest.new()
	c.syncAllChild(Ccs.EndlessBossGearChest)
	c.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(c._rootNode)
	return c


func getItemID() -> int: return _itemID
func getRarity() -> int: return _rarity


## a random pool / chest id: its first gear decides the rarity
func setItemID(itemID: int) -> void:
	var data := EndlessBossManager.getInstance().getPaymentData()
	if data.isRandomItemID(itemID):
		itemID = getItemIDFromRandomItemID(itemID)
	if data.isChestItemID(itemID):
		var randomRatePacks := data.getChestRandomRatePacks(itemID)
		itemID = getItemIDFromRandomItemID(int(randomRatePacks[0].randomItemID)) if not randomRatePacks.is_empty() else 0
	if not EndlessBossUtils.isGearID(itemID):
		return
	_itemID = itemID
	var config = EndlessBossUtils.getGearAndRarityConfig(itemID)
	if config == null:
		return
	setRarity(config.rarityConfig.type)


func getItemIDFromRandomItemID(randomItemID: int) -> int:
	var mapItems := EndlessBossManager.getInstance().getPaymentData().getRandomItemIds(randomItemID)
	return int(mapItems[0]) if not mapItems.is_empty() else 0


func setRarity(rarity: int) -> void:
	if rarity < 1 or rarity > 8:
		return
	_rarity = rarity
	# (the VN endless-boss2 sheet has no chest/bodyN / lidN frame: the JS shows nothing there either)
	for pair in [["_imgBody", "endless-boss-payment/chest/body%d.png" % rarity], ["_imgLid", "endless-boss-payment/chest/lid%d.png" % rarity]]:
		if ResMgr.hasFrame(pair[1]):
			Utility.reloadImageTexture(ui(pair[0]), pair[1])
	_playChestPose()


## playCCSAnimChestN: the glow / lid pose of the rarity
func _playChestPose() -> void:
	if _rarity >= 1 and _rarity <= 8:
		var lid: Control = ui("_imgLid")
		EndlessBossUi._killTween(lid, &"_ebLidTween")
		EventUiUtils.playTimeline(self, "chest%d" % _rarity)
		if _action:
			_action.advance(0)


## resetCCSAnimIdle: the chest node at rest
func _resetIdle() -> void:
	var nodeChest: Control = ui("_nodeChest")
	EndlessBossUi._killTween(nodeChest, &"_ebChestTween")
	EventUiUtils.setPos(nodeChest, Vector2.ZERO)
	nodeChest.scale = Vector2.ONE


func playItemIdle() -> void:
	playIdleLid()
	_resetIdle()


## the lid bobs 10 px, its glow pulses
func playIdleLid() -> void:
	_playChestPose()
	var lid: Control = ui("_imgLid")
	var t := lid.create_tween().set_loops()
	lid.set_meta(&"_ebLidTween", t)
	t.tween_property(lid, "position:y", -10.0, 0.5).as_relative()
	t.tween_property(lid, "position:y", 10.0, 0.5).as_relative()
	var glow: CanvasItem = ui("_spriteLidGlow")
	EndlessBossUi._killTween(glow, &"_ebGlowTween")
	var g := glow.create_tween().set_loops()
	glow.set_meta(&"_ebGlowTween", g)
	g.tween_property(glow, "modulate:a", 0.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	g.tween_property(glow, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## the chest falls from above the screen, bounces, shakes, then its glow turns yellow
func playAnimDropDown(duration: float, delay: float, callback: Callable = Callable()) -> void:
	var glow: CanvasItem = ui("_imgGlow")
	var root: Control = ui("_root")
	var nodeChest: Control = ui("_nodeChest")
	glow.modulate = Color("#434343", glow.modulate.a)
	var top := GameUtils.toNodeSpace(root, Vector2(0, GameUtils.getWinSize(self).y + 150)).y
	EventUiUtils.setPos(nodeChest, Vector2(0, top))
	nodeChest.rotation = 0
	EndlessBossUi._killTween(nodeChest, &"_ebChestTween")
	root.modulate.a = 0
	var t := nodeChest.create_tween()
	nodeChest.set_meta(&"_ebChestTween", t)
	t.tween_interval(delay)
	t.tween_callback(func():
		root.modulate.a = 1
		root.scale = Vector2.ONE)
	_tweenJumpTo(t, nodeChest, Vector2(0, top), Vector2.ZERO, 50, duration * 0.8, Tween.TRANS_QUAD, Tween.EASE_IN)
	_tweenLand(t, nodeChest, duration)
	t.tween_callback(func():
		var tg := glow.create_tween()
		tg.tween_property(glow, "modulate", Color(1, 229 / 255.0, 33 / 255.0, glow.modulate.a), 0.5)
		if callback.is_valid():
			callback.call())


## the chest jumps out (scale 0 -> 1), bounces, shakes, its glow shows
func playAnimJumpOut(duration: float, delay: float, callback: Callable = Callable()) -> void:
	var glow: CanvasItem = ui("_imgGlow")
	var root: Control = ui("_root")
	var nodeChest: Control = ui("_nodeChest")
	glow.modulate = Color("#FFE521", 0)
	nodeChest.scale = Vector2.ZERO
	nodeChest.rotation = 0
	EndlessBossUi._killTween(nodeChest, &"_ebChestTween")
	root.modulate.a = 0
	var from := EventUiUtils.getPos(nodeChest)
	var t := nodeChest.create_tween()
	nodeChest.set_meta(&"_ebChestTween", t)
	t.tween_interval(delay)
	t.tween_callback(func():
		root.modulate.a = 1
		root.scale = Vector2.ONE
		Sound.playSoundEffect(SoundEffects.endless_boss_gear_evolve))
	_tweenJumpTo(t, nodeChest, from, Vector2.ZERO, 100, duration * 0.8, Tween.TRANS_QUAD, Tween.EASE_IN_OUT)
	t.parallel().tween_property(nodeChest, "scale", Vector2.ONE, duration * 0.8)
	_tweenLand(t, nodeChest, duration)
	t.tween_callback(func():
		glow.modulate.a = 1
		if callback.is_valid():
			callback.call())


## jump out, 2 pops, the idle timeline twice, then zoom + fade out
func playAnimOpen(durationDropdown: float, delay: float, callback: Callable = Callable()) -> void:
	playAnimJumpOut(durationDropdown, delay, func():
		var root: Control = ui("_root")
		var t := root.create_tween()
		t.tween_interval(0.5)
		t.tween_callback(func(): Sound.playSoundEffect(SoundEffects.pop_1))
		t.tween_interval(0.5)
		t.tween_callback(func(): Sound.playSoundEffect(SoundEffects.pop_1))
		EventUiUtils.playTimeline(self, "idle", 2, 1.0, func():
			EndlessBossUi.zoomAndFadeOut(root, 0.5, callback)))


func stopAnim() -> void:
	EndlessBossUi._killTween(ui("_nodeChest"), &"_ebChestTween")
	if _action:
		_action.stop()


## cc.jumpTo(duration, to, height, 1) on a Cocos point, with an easing
func _tweenJumpTo(t: Tween, node: Control, from: Vector2, to: Vector2, height: float, duration: float,
		trans: Tween.TransitionType, ease: Tween.EaseType) -> void:
	t.tween_method(func(k: float):
		if is_instance_valid(node):
			EventUiUtils.setPos(node, from.lerp(to, k) + Vector2(0, height * 4 * k * (1 - k))), 0.0, 1.0, duration) \
		.set_trans(trans).set_ease(ease)


## the landing (cc.spawn): up 50 and back while shaking -10 / 8 / -5 / 0 degrees (its own tween, same 0.2 duration)
func _tweenLand(t: Tween, node: Control, duration: float) -> void:
	t.tween_callback(func():
		if not is_instance_valid(node):
			return
		node.pivot_offset = node.size * 0.5
		var s := node.create_tween()
		s.tween_property(node, "rotation_degrees", -10.0, duration * 0.05)
		s.tween_property(node, "rotation_degrees", 8.0, duration * 0.05)
		s.tween_property(node, "rotation_degrees", -5.0, duration * 0.05)
		s.tween_property(node, "rotation_degrees", 0.0, duration * 0.05))
	t.tween_method(func(y: float): EventUiUtils.setPos(node, Vector2(0, y)), 0.0, 50.0, duration * 0.1)
	t.tween_method(func(y: float): EventUiUtils.setPos(node, Vector2(0, y)), 50.0, 0.0, duration * 0.1)
