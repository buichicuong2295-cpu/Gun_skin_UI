## GuiBCBetCard — ported from src/game/mini-game/menu/baucua/ui/GuiBCBetCard.js (layout Res.GBCBetCard)
## (+ PlayerDiamondImageList). One of the 6 animal cards: tap to bet, gems / gold icons thrown on it (mine and other
## players'), bet total frame, win lights, result glow, jump ("nhún") at round start.
## Thrown icons are Sprite2D children of BCScene.imageBgr (Cocos z 99 / 97). Node = Cocos widget (zero size).
class_name GuiBCBetCard
extends BaseNode

const BC_MODE := BCUtils.BC_MODE
const CARD_TYPE_NONE := -1
const CARD_TYPE_NAI := 0
const CARD_TYPE_BAU := 1
const CARD_TYPE_GA := 2
const CARD_TYPE_CA := 3
const CARD_TYPE_CUA := 4
const CARD_TYPE_TOM := 5
const MAX_BET_AMOUNT_DISPLAY := 25
const MAX_TOTAL_GEM_IMAGE_DISPLAY := 150
const TIME_BETWEEN_DISAPPEAR_ACTION := 0.05
const DURATION_FADE_OUT := 0.5
const MIN_TIME_SOUND_COIN := 100  # ms

var type := CARD_TYPE_NONE
var currDiamonds := 0.0
var nextDiamonds := 0.0
var deltaDiamonds := 1.0
var userDiamondPosition := Vector2.ZERO  # Godot local of BCScene.imageBgr
var listUserDiamonds: Array = []
var listPlayersDiamonds: Array = []  # PlayerDiamondImageList
var lights: Sprite2D = null
var _btnPos := Vector2.ZERO
var _lastTimeSoundCoin := 0
var _frameTween: Tween = null


static func create(t: int) -> GuiBCBetCard:
	var c := GuiBCBetCard.new()
	c.setType(t)
	return c


func _init() -> void:
	super()
	syncAllChild(Res.GBCBetCard)
	_onSound = true
	setCanBet(false)
	(ui("imageNumberFrame") as Control).visible = false
	setMode(DataBCModule.getInstance().getMode())
	Utility._settings(ui("labelDiamond")).font = Utility.getNumberFont()
	_getBaseIconSize()  # the atlas load (gold mode) while the scene opens, not on the first bet


## JS initGUI btnx / btny: read once in the tree (the anchors need the parent's size, zero before add_child)
func _ready() -> void:
	_btnPos = (ui("btnBet") as Control).position


## the bet button zooms -0.05 when pressed (setZoomScale(-0.05))
func _pressFx(b: Control, down: bool) -> void:
	if b == ui("btnBet") and (b as BaseButton).disabled:
		return
	b.pivot_offset = b.size * 0.5
	b.scale = Vector2.ONE * (0.95 if down else 1.0)


func onTouchEndEvent(sender: Control) -> void:
	BCModule.getInstance().getData().resetIdelTime()
	if sender == ui("btnBet"):
		onBtnBetClicked()


func onBtnBetClicked() -> void:
	BCModule.getInstance().onUserBet(type)
	BCModule.getInstance().hideInteractMenu()


func getPlayer(id: int) -> PlayerDiamondImageList:
	for p in listPlayersDiamonds:
		if p and p.getPlayerId() == id:
			return p
	return null


## setEnabled + setBright(false) (gray)
func setCanBet(canBet: bool) -> void:
	var b: BaseButton = ui("btnBet")
	b.disabled = not canBet
	b.self_modulate = Color.WHITE if canBet else Color8(160, 160, 160)


static func getFileNameByType(t: int) -> String:
	return "GachaIcon_%d.png" % (t + 1) if t >= CARD_TYPE_NAI and t <= CARD_TYPE_TOM else ""


func setType(t: int) -> void:
	type = t
	var f := getFileNameByType(t)
	if f != "":
		var b: TextureButton = ui("btnBet")
		var tex := ResMgr.getTexture(f)
		b.texture_normal = tex
		b.texture_pressed = tex
		b.texture_disabled = tex


func getType() -> int:
	return type


func setTextDiamond(amount: float) -> void:
	(ui("labelDiamond") as Label).text = MeowUtils.formatNumber(amount, 5, true)


func showNumberFrame() -> void:
	(ui("imageNumberFrame") as Control).visible = true


func hideNumberFrame() -> void:
	(ui("imageNumberFrame") as Control).visible = false
	if lights:
		lights.visible = false


func _scale(n: CanvasItem, s: Vector2, d: float, t: Tween) -> void:
	t.tween_property(n, "scale", s, d)


func doActionTakeResult(resultType: int, isLastCard: bool) -> void:
	var durations: Array = []
	var glow: Control = ui("imageGlow")
	glow.pivot_offset = glow.size * 0.5
	glow.visible = true
	glow.modulate.a = 0
	glow.scale = Vector2.ONE * 3
	var t := glow.create_tween()
	t.tween_property(glow, "modulate:a", 0.75, 4.0 / 30)
	t.tween_property(glow, "modulate:a", 0.0, 4.0 / 30)
	t.parallel().tween_property(glow, "scale", Vector2.ONE * 1.54, 9.0 / 30).from(Vector2.ONE * 3)
	t.tween_callback(func(): glow.visible = false)
	durations.append(9.0 / 30)
	var circle: Control = ui("imageLightCircle")
	circle.pivot_offset = circle.size * 0.5
	circle.visible = true
	circle.modulate.a = 0
	circle.scale = Vector2.ONE * 0.5
	var c1 := circle.create_tween()
	c1.tween_interval(6.0 / 30)
	c1.tween_property(circle, "modulate:a", 1.0, 5.0 / 30)
	c1.tween_property(circle, "modulate:a", 0.0, 5.0 / 30)
	var c2 := circle.create_tween()
	c2.tween_interval(8.0 / 30)
	c2.tween_property(circle, "scale", Vector2.ONE * 1.2, 10.0 / 30)
	c2.tween_callback(func(): circle.visible = false)
	durations.append(18.0 / 30)
	var gl: Control = ui("imageGlowLight")
	if resultType > 1:
		gl.pivot_offset = Vector2(gl.size.x * 0.5, gl.size.y * 0.9)  # Cocos anchor (0.5, 0.1)
		gl.visible = true
		gl.modulate.a = 0
		gl.scale = Vector2(1.0, 0.3)
		var g1 := gl.create_tween()
		g1.tween_interval(10.0 / 30)
		g1.tween_property(gl, "modulate:a", 1.0, 3.0 / 30)
		g1.tween_property(gl, "modulate:a", 0.0, 5.0 / 30)
		var g2 := gl.create_tween()
		g2.tween_interval(10.0 / 30)
		g2.tween_property(gl, "scale", Vector2(1.2, 1.4) if resultType == 2 else Vector2(1.6, 1.68), 4.0 / 30)
		g2.tween_property(gl, "scale", Vector2(1.0, 1.2), 8.0 / 30)
		g2.tween_callback(func(): gl.visible = false)
		durations.append(22.0 / 30)
	var btn: Control = ui("btnBet")
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2.ONE
	var b := btn.create_tween()
	b.tween_interval(13.0 / 30)
	for step in [[1.6, 3], [0.6, 3], [1.3, 3], [0.9, 3], [1.1, 2], [0.95, 3], [1.0, 3]]:
		b.tween_property(btn, "scale", Vector2.ONE * step[0], step[1] / 30.0)
	durations.append(33.0 / 30)
	var snd := create_tween()
	snd.tween_interval(8.0 / 30)
	snd.tween_callback(func(): Sound.playSoundEffect(SoundEffects.bc_bet_btn_take_result))
	if isLastCard:
		var mx: float = durations.max()
		var d := create_tween()
		d.tween_interval(mx)
		d.tween_callback(func(): BCModule.getInstance().onActionLastCardTakeResultDone())


func cutOffListUserDiamonds(mx: int) -> void:
	if listUserDiamonds.size() > mx:
		var n := listUserDiamonds.size() - mx
		for i in n:
			if is_instance_valid(listUserDiamonds[i]):
				listUserDiamonds[i].queue_free()
		listUserDiamonds = listUserDiamonds.slice(n)


## icon of the mode (gem / gold) at the given Cocos scale, keeping the displayed size like BCUtils.reloadTextureByMode
static func createIcon(mode: int, baseScale: float) -> Sprite2D:
	var s := Sprite2D.new()
	var tex := ResMgr.getFrame(BCUtils.getIconNameByMode(mode))
	var base := _getBaseIconSize()
	s.texture = tex
	var k := baseScale
	if base.x > 0 and tex and tex.get_size().x > 0:
		k = maxf(base.x * baseScale / tex.get_size().x, base.y * baseScale / tex.get_size().y)
	s.scale = Vector2.ONE * k
	return s


## size of common_small_diamond.png, read once: in gold mode nothing keeps that frame loaded, so each getFrame
## reloaded its whole atlas (item-0, ~150 ms an icon: a bet of 10..25 icons froze the game for 1.5..4 s)
static var _baseIconSize := Vector2.ZERO


static func _getBaseIconSize() -> Vector2:
	if _baseIconSize == Vector2.ZERO:
		var base := ResMgr.getFrame("common_small_diamond.png")
		if base:
			_baseIconSize = base.get_size()
	return _baseIconSize


## a random point of the bet button (20 %..80 %) in imageBgr space
func _randomPointOnButton(bgr: Control) -> Vector2:
	var btn: Control = ui("btnBet")
	var w := btn.size.x * btn.scale.x
	var h := btn.size.y * btn.scale.y
	var p := Vector2(randf_range(0.2 * w, 0.8 * w), randf_range(0.2 * h, 0.8 * h))  # Cocos, button space
	var g := btn.get_global_transform() * Vector2(p.x, btn.size.y - p.y)
	return bgr.get_global_transform().affine_inverse() * g


## spawnPosition: Cocos world point of the spawn (diamond icon of the user / player)
func _throw(spawnWorld: Vector2, amount: float, z: int, onArrive: Callable) -> Array:
	var bclayer := BCScene.instance
	if not is_instance_valid(bclayer):
		return []
	var bgr: Control = bclayer.ui("imageBgr")
	var mode := DataBCModule.getInstance().getMode()
	var n := amount / 1000.0 if mode == BC_MODE.GOLD else amount
	n = minf(n, MAX_BET_AMOUNT_DISPLAY)
	var from := GameUtils.toLocal(bgr, spawnWorld)
	var out := []
	for i in int(ceilf(n)):
		var icon := createIcon(mode, BCUtils.getIconScaleByMode(mode))
		icon.z_index = z
		bgr.add_child(icon)
		icon.position = from
		var t := icon.create_tween()
		t.tween_property(icon, "position", _randomPointOnButton(bgr), 0.2)
		t.parallel().tween_property(icon, "rotation_degrees", randf_range(0, 360), 0.2)
		if onArrive.is_valid():
			t.tween_callback(onArrive)
		out.append(icon)
	return out


func doActionUserBet(spawnPosition: Vector2, amount: float, totalBetAmount: float) -> void:
	if not is_instance_valid(BCScene.instance):
		return
	setTextDiamond(totalBetAmount)
	userDiamondPosition = GameUtils.toLocal(BCScene.instance.ui("imageBgr"), spawnPosition)
	listUserDiamonds.append_array(_throw(spawnPosition, amount, 99, runActionShowNumberFrame))
	cutOffListUserDiamonds(MAX_TOTAL_GEM_IMAGE_DISPLAY)


func doActionPlayerBet(playerId: int, spawnPosition: Vector2, amount: float, _totalBetAmount: float) -> void:
	if not is_instance_valid(BCScene.instance):
		return
	var player := getPlayer(playerId)
	if not player:
		player = PlayerDiamondImageList.new(playerId)
		listPlayersDiamonds.append(player)
	player.setPosition(GameUtils.toLocal(BCScene.instance.ui("imageBgr"), spawnPosition))
	for icon in _throw(spawnPosition, amount, 97, Callable()):
		player.addDiamond(icon)
	player.cutOffListDiamonds(MAX_TOTAL_GEM_IMAGE_DISPLAY)


func clearDiamonds() -> void:
	for d in listUserDiamonds:
		if is_instance_valid(d):
			d.queue_free()
	listUserDiamonds = []
	for p in listPlayersDiamonds:
		if p:
			p.removeAllDiamondsFromParent()
	listPlayersDiamonds = []


## win lights: Box_light_01 / 02 every 5 frames, forever
func showWinLights() -> void:
	var frame: Control = ui("imageNumberFrame")
	if not lights:
		lights = Sprite2D.new()
		lights.texture = ResMgr.getFrame("Box_light_02.png")
		frame.add_child(lights)
		lights.position = frame.size * 0.5
	if lights.has_meta(&"tw"):
		(lights.get_meta(&"tw") as Tween).kill()
	lights.visible = true
	var t := lights.create_tween().set_loops()
	t.tween_interval(5.0 / 30)
	t.tween_callback(func(): lights.texture = ResMgr.getFrame("Box_light_01.png"))
	t.tween_interval(5.0 / 30)
	t.tween_callback(func(): lights.texture = ResMgr.getFrame("Box_light_02.png"))
	lights.set_meta(&"tw", t)


func doActionUpdateNumDiamonds(prevValue: float, nextValue: float, time: float) -> void:
	if time <= 0:
		return
	currDiamonds = prevValue
	nextDiamonds = nextValue
	var lbl: Control = ui("labelDiamond")
	setTextDiamond(nextValue)
	lbl.pivot_offset = Vector2(lbl.size.x, lbl.size.y * 0.5)  # Cocos anchor (1, 0.5)
	var t := lbl.create_tween()
	t.tween_property(lbl, "scale", Vector2.ONE * 1.5, 0.4)
	t.parallel().tween_property(lbl, "modulate:a", 1.0, 0.3)
	t.tween_property(lbl, "scale", Vector2.ONE, 0.2)
	t.tween_interval(1)
	t.tween_callback(runActionHideNumberFrame)
	var mode := DataBCModule.getInstance().getMode()
	doActionFlyDiamondsTo(listUserDiamonds, userDiamondPosition, BCUtils.getIconFinalScaleByMode(mode))
	listUserDiamonds = []


## icons fly up (10, 30) then to the owner (rotation back to 0, scale), coin sound at most every 100 ms
func doActionFlyDiamondsTo(diamonds: Array, desPosition: Vector2, s: float = 1.0) -> void:
	if diamonds.is_empty():
		return
	var dtMove := BCModule.FLY_ACTION_TIME / diamonds.size()
	var dl := 0.0
	for d in diamonds:
		dl += dtMove
		if not is_instance_valid(d):
			continue
		var icon: Sprite2D = d
		var t := icon.create_tween()
		t.tween_interval(dl)
		t.tween_property(icon, "position", Vector2(10, -30), 8.0 / 30).as_relative()
		t.tween_property(icon, "rotation_degrees", 0.0, 8.0 / 30)
		t.parallel().tween_property(icon, "position", desPosition, 9.0 / 30)
		t.parallel().tween_property(icon, "scale", Vector2.ONE * s, 8.0 / 30)
		t.tween_callback(func():
			var now := Time.get_ticks_msec()
			if now - _lastTimeSoundCoin > MIN_TIME_SOUND_COIN:
				_lastTimeSoundCoin = now
				Sound.playSoundEffect(SoundEffects.bc_coin_win))
		t.tween_property(icon, "modulate:a", 0.0, 0.01)
		t.tween_callback(icon.queue_free)


func resetBet() -> void:
	runActionHideNumberFrame()
	listUserDiamonds = []


func userResetBet() -> void:
	runActionHideNumberFrame(0.3)
	for d in listUserDiamonds:
		if is_instance_valid(d):
			var t: Tween = d.create_tween()
			t.tween_property(d, "modulate:a", 0.0, 0.3)
			t.tween_callback(d.queue_free)
	listUserDiamonds = []


func doActionPlayersTakeWinDiamonds(_time: float) -> void:
	for p in listPlayersDiamonds:
		if p:
			doActionFlyDiamondsTo(p.listDiamonds, p.getPosition(), 0.65)
			p.clearDiamonds()


## jump: squash / stretch + up 25, then the callback (the last card turns betting on)
func doActionNhun(delayTime: float, callfunc: Callable = Callable()) -> void:
	var btn: Control = ui("btnBet")
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2.ONE
	var snd := create_tween()
	snd.tween_interval(delayTime)
	snd.tween_callback(func(): Sound.playSoundEffect(SoundEffects.bc_bet_btn_jump))
	if btn.has_meta(&"tw"):
		(btn.get_meta(&"tw") as Tween).kill()
	resetBetButtonPosition()
	var y := btn.position.y
	var s := btn.create_tween()
	btn.set_meta(&"tw", s)
	s.tween_interval(delayTime)
	s.tween_property(btn, "scale", Vector2(1.15, 0.85), 6.0 / 30)
	s.tween_property(btn, "scale", Vector2(0.85, 1.25), 4.0 / 30)
	s.parallel().tween_property(btn, "position:y", y - 25, 4.0 / 30)
	s.tween_property(btn, "scale", Vector2(1.05, 0.95), 4.0 / 30)
	s.parallel().tween_property(btn, "position:y", y, 4.0 / 30)
	s.tween_property(btn, "scale", Vector2.ONE, 3.0 / 30)
	if callfunc.is_valid():
		s.tween_callback(callfunc)


func _disappear(d: Sprite2D, delay: float, duration: float) -> void:
	var t := d.create_tween()
	t.tween_interval(delay)
	t.tween_property(d, "position:y", d.position.y - 50, duration)
	t.parallel().tween_property(d, "modulate:a", 0.0, duration)
	t.tween_callback(d.queue_free)


func runActionDiamondsDisappear() -> void:
	var n := listUserDiamonds.size()
	for i in n:
		var d = listUserDiamonds[n - i - 1]
		if is_instance_valid(d):
			_disappear(d, floorf(i / float(MAX_BET_AMOUNT_DISPLAY)) * TIME_BETWEEN_DISAPPEAR_ACTION, DURATION_FADE_OUT)
	listUserDiamonds = []
	for p in listPlayersDiamonds:
		var l: Array = p.listDiamonds if p else []
		for j in l.size():
			var d = l[l.size() - j - 1]
			if is_instance_valid(d):
				_disappear(d, floorf(j / float(MAX_BET_AMOUNT_DISPLAY)) * TIME_BETWEEN_DISAPPEAR_ACTION, DURATION_FADE_OUT)
	listPlayersDiamonds = []


func runActionHideNumberFrame(fadetime: float = 0.0) -> void:
	var d := fadetime if fadetime > 0 else DURATION_FADE_OUT
	var frame: Control = ui("imageNumberFrame")
	var t := frame.create_tween()
	t.tween_property(frame, "modulate:a", 0.0, d)
	t.tween_callback(func():
		frame.visible = false
		frame.modulate.a = 1.0)
	if lights:
		var l := lights.create_tween()
		l.tween_property(lights, "modulate:a", 0.0, d)
		l.tween_callback(func():
			lights.visible = false
			lights.modulate.a = 1.0)


func runActionShowNumberFrame() -> void:
	var frame: Control = ui("imageNumberFrame")
	if frame.visible:
		return
	var y := frame.position.y
	frame.position.y = y - 20  # Cocos y + 20
	frame.modulate.a = 0
	frame.visible = true
	var t := frame.create_tween()
	t.tween_property(frame, "modulate:a", 1.0, 0.2)
	t.parallel().tween_property(frame, "position:y", y, 0.2)


func resetBetButtonPosition() -> void:
	(ui("btnBet") as Control).position = _btnPos


func setMode(mode: int) -> void:
	BCUtils.reloadTextureByMode(ui("imageDiamond"), mode)


## the bet button's centre in Cocos world space (GuiBCBetTable.getListBetBtnPositions uses the card position)
func getButtonWorldPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("btnBet"))


## PlayerDiamondImageList (GuiBCBetCard.js): icons another player threw on this card
class PlayerDiamondImageList extends RefCounted:
	var playerId := 0
	var position := Vector2.ZERO
	var listDiamonds: Array = []

	func _init(id: int) -> void:
		playerId = id

	func getPlayerId() -> int: return playerId
	func getPosition() -> Vector2: return position
	func setPlayerId(id: int) -> void: playerId = id
	func setPosition(p: Vector2) -> void: position = p
	func addDiamond(d) -> void: listDiamonds.append(d)
	func clearDiamonds() -> void: listDiamonds = []

	func removeAllDiamondsFromParent() -> void:
		for d in listDiamonds:
			if is_instance_valid(d):
				d.queue_free()

	func cutOffListDiamonds(mx: int) -> void:
		if listDiamonds.size() > mx:
			var n := listDiamonds.size() - mx
			for i in n:
				if is_instance_valid(listDiamonds[i]):
					listDiamonds[i].queue_free()
			listDiamonds = listDiamonds.slice(n)
