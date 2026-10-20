## ClamOpenEffect — ported from DailyHUD.openClam / _createNodeGift / _createNodeLight / collectItem
## (src/game/daily/ui/DailyHUD.js; the medal shop inherits it): a dimmed screen, the clam drops in from the top, bounces
## and squashes, opens (closed -> half -> open image) with two turning glows, the gifts pop out above it (amount +
## lucky bonus), then fly to their counters (a tap skips once they are shown).
## ClamOpenEffect.play(parent, clamType, gifts [{itemId, amount}], delay, callback, getItemToPos(itemId) -> Vector2)
## Positions for the fly-to-counter are Cocos world points (ActionUtils.collectItems); parent should fill the screen.
class_name ClamOpenEffect
extends Control

const FPS := 30.0
const SCALE_CLAM := 2.0

var _gifts: Array = []
var _nodeGifts: Array = []
var _imgClam: TextureRect = null
var _imgShadow: TextureRect = null
var _callback: Callable
var _getItemToPos: Callable
var _canQuickFinish := false
var _finished := false


static func play(parent: Node, clamType: int, gifts: Array, delay: float = 2.0, callback: Callable = Callable(),
		getItemToPos: Callable = Callable()) -> ClamOpenEffect:
	var e := ClamOpenEffect.new()
	e._gifts = gifts
	e._callback = callback
	e._getItemToPos = getItemToPos
	e.z_index = 102
	parent.add_child(e)
	e._run(clamType, delay)
	return e


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 180 / 255.0)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_finishShowReward()


static func _image(file: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture = ResMgr.getTexture(file)
	if img.texture:
		img.size = img.texture.get_size()
	return img


func _run(clamType: int, delay: float) -> void:
	var win := GameUtils.getWinSize(self)
	var images: Array = DailyModuleData.CLAM_CONFIG.get(clamType, DailyModuleData.CLAM_CONFIG.values()[0])["images"]
	var clamPos := Vector2(win.x * 0.5, win.y * (1 - 0.4))  # the clam's bottom centre
	_imgShadow = _image("clam_shadow.png")
	_imgShadow.pivot_offset = _imgShadow.size * 0.5
	_imgShadow.position = clamPos - Vector2(0, 20) - _imgShadow.size * 0.5
	_imgShadow.modulate.a = 0
	_imgShadow.scale = Vector2.ONE * 1.5
	add_child(_imgShadow)
	_imgClam = _image(images[0])
	var cs := _imgClam.size
	_imgClam.pivot_offset = Vector2(cs.x * 0.5, cs.y)  # anchor (0.5, 0)
	add_child(_imgClam)
	var light := _createNodeLight()
	light.position = cs * 0.5
	light.scale = Vector2.ONE * 0.7
	light.modulate.a = 0
	_imgClam.add_child(light)
	_imgClam.move_child(light, 0)
	_nodeGifts = _createNodeGift(Vector2(clamPos.x, clamPos.y - cs.y))
	var off := -_imgClam.pivot_offset
	_imgClam.position = Vector2(win.x * 0.5, win.y * (1 - 1.43)) + off
	_imgClam.scale = Vector2.ONE * SCALE_CLAM
	var k := 1.0 / FPS
	var s := SCALE_CLAM
	var t := _imgClam.create_tween()
	t.tween_property(_imgClam, "position", clamPos + off, 7 * k)
	t.parallel().tween_property(_imgClam, "scale", Vector2(1.1 * s, 0.9 * s), 2 * k)
	t.tween_property(_imgClam, "position", clamPos + off + Vector2(0, -80), 3 * k)
	t.parallel().tween_property(_imgClam, "scale", Vector2(0.9 * s, 1.1 * s), k)
	t.parallel().tween_property(_imgClam, "rotation_degrees", 10.0, 3 * k)
	t.tween_property(_imgClam, "position", clamPos + off + Vector2(0, -32), 3 * k)
	t.parallel().tween_property(_imgClam, "scale", Vector2(1.05 * s, 0.95 * s), 3 * k)
	t.parallel().tween_property(_imgClam, "rotation_degrees", -10.0, 3 * k)
	t.tween_property(_imgClam, "position", clamPos + off, 2 * k)
	t.parallel().tween_property(_imgClam, "scale", Vector2(s, s), 2 * k)
	t.parallel().tween_property(_imgClam, "rotation_degrees", 5.0, 2 * k)
	t.tween_property(_imgClam, "rotation_degrees", -5.0, 2 * k)
	t.tween_property(_imgClam, "rotation_degrees", 0.0, 2 * k)
	t.tween_interval(k)
	t.tween_property(_imgClam, "scale", Vector2(1.1 * s, 0.9 * s), 7 * k)
	t.tween_property(_imgClam, "scale", Vector2(s, s), 3 * k)
	t.tween_interval(k)
	t.tween_callback(func(): _setClamTexture(images[1]))
	t.tween_interval(2 * k)
	t.tween_callback(func(): _setClamTexture(images[2]))
	t.tween_interval(delay + 5 * k)
	t.tween_callback(_finishShowReward)
	var ts := _imgShadow.create_tween()
	ts.tween_interval(4 * k)
	ts.tween_property(_imgShadow, "modulate:a", 0.6, 3 * k)
	ts.tween_property(_imgShadow, "modulate:a", 0.4, 3 * k)
	ts.tween_property(_imgShadow, "modulate:a", 0.6, 5 * k)
	var tl := light.create_tween()
	tl.tween_interval(30 * k)
	tl.tween_property(light, "modulate:a", 1.0, 3 * k)
	for g in _nodeGifts:
		g.scale = Vector2.ZERO
		g.modulate.a = 0
		var tg: Tween = g.create_tween()
		tg.tween_interval(30 * k)
		tg.tween_property(g, "modulate:a", 1.0, 5 * k)
		tg.parallel().tween_property(g, "scale", Vector2.ONE, 5 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tg.tween_callback(func(): _canQuickFinish = true)
		tg.tween_interval(delay)
		tg.tween_property(g, "scale", Vector2.ZERO, 2 * k)
		tg.parallel().tween_property(g, "modulate:a", 0.0, 2 * k)


## same frame size, other image (UIUtils.loadTexture)
func _setClamTexture(file: String) -> void:
	if is_instance_valid(_imgClam):
		_imgClam.texture = ResMgr.getTexture(file)


## two glows turning opposite ways
static func _createNodeLight() -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for dir in [1.0, -1.0]:
		var g := _image("wheel_eff_congrate2.png")
		g.pivot_offset = g.size * 0.5
		g.position = -g.size * 0.5
		node.add_child(g)
		var t := g.create_tween().set_loops()
		t.tween_property(g, "rotation_degrees", 360.0 * dir, 12.0).as_relative()
	return node


## gifts 150 apart centred above the clam; with a lucky bonus the amount reads "base + bonus (LUCKY)"
func _createNodeGift(centre: Vector2) -> Array:
	var bonus := DailyModuleData.getInstance().getClamBonus()
	var nodes := []
	var n := _gifts.size()
	for i in n:
		var gift: Dictionary = _gifts[i]
		var cell := ItemCell.createWithData(RewardItemData.createWithData(gift["itemId"], gift["amount"]))
		cell.setItemSize(Vector2(90, 90))
		if bonus > 0:
			var original := roundi(gift["amount"] / (1 + bonus * 0.01))
			var extra: int = gift["amount"] - original
			var l := cell.getTxtAmount()
			l.text = MeowUtils.formatNumber(original, 7, true) + " + " + MeowUtils.formatNumber(extra, 7, true) \
				+ " (" + Localization.text("TXT_LUCKY_STAR_REWARD").to_upper() + ")"
			l.clip_text = false
		cell.position = centre + Vector2((i - (n - 1) * 0.5) * 150, 0)
		add_child(cell)
		nodes.append(cell)
	return nodes


## once the gifts are shown (or at the end): the clam goes, the gifts fly to their counters
func _finishShowReward() -> void:
	if not _canQuickFinish or _finished:
		return
	_finished = true
	if _callback.is_valid():
		_callback.call()
	var parent := get_parent()
	for i in _gifts.size():
		var g: Dictionary = _gifts[i]
		var from := GameUtils.getWorldPosition(_nodeGifts[i])  # Cocos point, like the targets
		collectItem(parent, g["itemId"], g["amount"], from, _getItemToPos)
	queue_free()


## DailyHUD.collectItem: icons fly to the counter, then the profile is asked again and "+amount" shows there
static func collectItem(parent: Node, itemId: int, amount: float, fromPos: Vector2, getItemToPos: Callable) -> void:
	var toPos: Vector2 = getItemToPos.call(itemId) if getItemToPos.is_valid() else Vector2.ZERO
	var n := int(amount) if amount < 10 else 10 + floori(sqrt(sqrt(minf(amount, 100000))))
	ActionUtils.collectItems(parent, "", GameUtils.getAnimFrames(itemId), n, fromPos, toPos, Callable(), 1.0,
		Vector2(60, 60), Vector2(50, 50), func():
			LobbyModule.getInstance().sendUpdateProfileUserInfo()
			GameUtils.animEarnItem(itemId, amount, parent, toPos), Callable(), 0.0, 102)
