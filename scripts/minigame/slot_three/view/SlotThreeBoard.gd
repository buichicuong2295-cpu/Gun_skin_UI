## SlotThreeBoard — ported from src/game/mini-game/menu/slot-three/view/SlotThreeBoardGoldBoss.js
## Big win board of the Oracle Sphere for icons 9..12 (SlotThreeMermaidBoard / GoldWhealBoard / GoldDragonBoard /
## JackpotBoard): dark layer, board pops, title, my avatar, prize, spinning glows, blinking sparkles, exploding coins;
## hides after 5 s (jackpot: spine board, 6 s). Node = cc.Node (zero size, origin = centre of the screen).
## The JS root is a plain cc.Node (no cascade opacity): its fadeOut on hide is invisible, so hide just waits 0.3 s.
class_name SlotThreeBoard
extends Control

## id -> [background, board, title, blink, glow, avatar y %, sound]
const CONFIG := {
	9: ["glow_light_yellow.png", "slot3_board_fish.png", "text_slot3_tiencavang.png", "sparke_light_yellow.png",
		"glow_light_yellow_2.png", 0.735, SoundEffects.slot3_big_win],
	10: ["glow_light_yellow.png", "slot3_board_fish.png", "text_slot3_cathantai.png", "sparke_light_yellow.png",
		"glow_light_yellow_2.png", 0.735, SoundEffects.slot3_big_win],
	11: ["glow_strong_yellow.png", "slot3_board_dragon.png", "text_slot3_dragon.png", "sparke_light_yellow.png",
		"glow_strong_yellow_2.png", 0.705, SoundEffects.slot3_epic_win],
	12: ["", "", "", "", "", 0.0, SoundEffects.slot3_epic_win],
}

var _id := 0
var _bgr: ColorRect = null
var _imgBackground: TextureRect = null
var _imgBoard: CanvasItem = null  # TextureRect, or the jackpot SpineSprite
var _imgTitle: TextureRect = null
var _txtPrize: Label = null
var _imgCoin: TextureRect = null
var _avatar: Avatar = null
var _imgGlow1: TextureRect = null
var _imgGlow2: TextureRect = null
var _blinks: Array = []
var _callback: Callable = Callable()


## SlotThreeBoard.createById(id)
static func createById(id: int) -> SlotThreeBoard:
	if not CONFIG.has(id):
		return null
	var b := SlotThreeBoard.new()
	b._id = id
	b.name = "SlotThreeBoard"
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sound.playSoundEffect(CONFIG[id][6])
	if id == 12:
		b._initJackpot()
	else:
		b._init_board()
	return b


func _cfg(i: int) -> Variant:
	return CONFIG[_id][i]


func _init_board() -> void:
	_initBgr()
	_initBoard()
	_initAvatar()
	_initGlow()
	_initBlink()
	if _id == 11:  # SlotThreeGoldDragonBoard._adjust
		var h := (_imgBoard as Control).size.y
		_placeIn(_imgTitle, _imgBoard, Vector2(_imgTitle.position.x + _imgTitle.size.x * 0.5, h * 0.49))
		_setCocosYIn(_txtPrize, h * 0.32)
		_setCocosYIn(_imgCoin, h * 0.32)


## UIUtils.addBlackLayer(this, 140) centred on the node
func _initBgr() -> void:
	_bgr = ColorRect.new()
	_bgr.color = Color(0, 0, 0, 140.0 / 255)
	_bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bgr.z_index = -1
	add_child(_bgr)


func _ready() -> void:
	if _bgr:
		var win := GameUtils.getWinSize(self)
		_bgr.size = win
		_bgr.position = -win * 0.5


func _initBoard() -> void:
	_imgBackground = _image(_cfg(0))
	_center(_imgBackground, Vector2.ZERO)
	add_child(_imgBackground)
	var board := _image(_cfg(1))
	board.z_index = 2
	_center(board, Vector2(0, 50))
	add_child(board)
	_imgBoard = board
	_imgTitle = _image(_cfg(2))
	_imgTitle.z_index = 2
	board.add_child(_imgTitle)
	_placeIn(_imgTitle, board, Vector2(board.size.x * 0.5, board.size.y * 0.52))
	_initTextPrize(Vector2(board.size.x * 0.47, board.size.y * 0.35), Vector2(board.size.x * 0.5, board.size.y * 0.34), 45)


## prize text (#F6D366, black outline 1, shadow (0, -2)) + small gold icon, positions in Cocos board space
func _initTextPrize(textPos: Vector2, coinPos: Vector2, fontSize: int) -> void:
	_txtPrize = Utility.createText("", fontSize)
	var s := Utility._settings(_txtPrize)
	s.font_color = Color("#F6D366")
	s.outline_color = Color.BLACK
	s.outline_size = 1 * Utility.OUTLINE_FACTOR
	s.shadow_color = Color.BLACK
	s.shadow_offset = Vector2(0, 2)
	s.shadow_size = 0
	_txtPrize.z_index = 2
	_imgBoard.add_child(_txtPrize)
	_txtPrize.set_meta(&"cc_pos", textPos)
	_imgCoin = _image("common_small_gold.png")
	_imgCoin.scale = Vector2.ONE * 0.9
	_imgBoard.add_child(_imgCoin)
	_placeIn(_imgCoin, _imgBoard, coinPos)
	_placeIn(_txtPrize, _imgBoard, textPos)


func _initAvatar() -> void:
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	_avatar.z_index = -1
	_imgBoard.add_child(_avatar)
	var h := (_imgBoard as Control).size
	_avatar.position = Vector2(h.x * 0.5, h.y - h.y * _cfg(5))
	_avatar.adaptWithSize(84, 84)
	_avatar.updateAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))


func _initBlink() -> void:
	for i in 4:
		var b := _image(_cfg(3))
		b.z_index = 3
		add_child(b)
		_blinks.append(b)
	_center(_blinks[0], Vector2.ZERO)
	_blinks[1].rotation_degrees = 90
	_center(_blinks[1], Vector2(-10, 101))  # the JS sets blink 2 twice (blink 3 stays at 0, 0)
	_center(_blinks[2], Vector2.ZERO)
	_center(_blinks[3], Vector2(123, 89))
	_blinks[3].rotation_degrees = 180


func _initGlow() -> void:
	_imgGlow1 = _image(_cfg(4))
	_imgGlow1.z_index = 1
	_center(_imgGlow1, Vector2.ZERO)
	add_child(_imgGlow1)
	_imgGlow2 = _image(_cfg(4))
	_imgGlow2.z_index = 1
	_imgGlow2.rotation_degrees = 60
	_center(_imgGlow2, Vector2.ZERO)
	add_child(_imgGlow2)


## SlotThreeJackpotBoard._init: spine board, prize at (-20, -90), coin at (0, -90)
func _initJackpot() -> void:
	_initBgr()
	var sp := SpineUtils.createFromAtlas(Res.spine_slot3_jackpot_atlas)
	_imgBoard = sp if sp else Node2D.new()
	add_child(_imgBoard)
	_txtPrize = Utility.createText("", 45)
	var s := Utility._settings(_txtPrize)
	s.font_color = Color("#F6D366")
	s.outline_color = Color.BLACK
	s.outline_size = 1 * Utility.OUTLINE_FACTOR
	s.shadow_color = Color.BLACK
	s.shadow_offset = Vector2(0, 2)
	_txtPrize.z_index = 2
	_imgBoard.add_child(_txtPrize)
	_txtPrize.set_meta(&"cc_pos", Vector2(-20, -90))
	_imgCoin = _image("common_small_gold.png")
	_imgCoin.scale = Vector2.ONE * 0.9
	_imgBoard.add_child(_imgCoin)
	_center(_imgCoin, Vector2(0, -90))
	_center(_txtPrize, Vector2(-20, -90))


func setPrize(prize: float) -> void:
	if not _txtPrize:
		return
	if _id == 12:
		Utility._settings(_txtPrize).font_size = 35
	_txtPrize.text = MeowUtils.formatNumber(prize, 13, true)
	_txtPrize.size = _txtPrize.get_minimum_size()
	TextUtils.fitTextWidth(_txtPrize, 220)
	var p: Vector2 = _txtPrize.get_meta(&"cc_pos")
	if _imgBoard is Control:
		_placeIn(_txtPrize, _imgBoard, p)
	else:
		_center(_txtPrize, p)
	# coin x = text.x + text.width / 2 + 25 (Cocos x of the coin's centre)
	var coinX: float = p.x + _txtPrize.size.x * _txtPrize.scale.x * 0.5 + 25
	_imgCoin.position.x = coinX - _imgCoin.size.x * 0.5


func setCallback(cb: Callable) -> void:
	if cb.is_valid():
		_callback = cb


## show(): board / title pop, then glows + blinks, hide after 5 s (jackpot: spine pop out -> glow, 6 s)
func show_board() -> void:
	if _id == 12:
		_showJackpot()
		return
	_imgGlow1.visible = false
	_imgGlow2.visible = false
	for b in _blinks:
		b.visible = false
	_imgBackground.modulate.a = 0.0
	_imgTitle.scale = Vector2.ZERO
	(_imgBoard as Control).scale = Vector2.ZERO
	_imgBackground.create_tween().tween_property(_imgBackground, "modulate:a", 1.0, 0.3)
	_pop(_imgBoard, 1.0)
	_showEffectCoinExplode(50)
	var t := create_tween()
	t.tween_interval(0.2)
	t.tween_callback(func(): _pop(_imgTitle, 1.0))
	t.tween_interval(0.25)
	t.tween_callback(func():
		_showWheel()
		_showBlink())
	t.tween_interval(5)
	t.tween_callback(hide_board)


## scale 1.4 (0.3) -> 0.8 (0.1) -> end (0.1)
func _pop(n: CanvasItem, endScale: float) -> void:
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector2.ONE * 1.4, 0.3)
	t.tween_property(n, "scale", Vector2.ONE * 0.8, 0.1)
	t.tween_property(n, "scale", Vector2.ONE * endScale, 0.1)


func _showWheel() -> void:
	_imgGlow1.visible = true
	_imgGlow2.visible = true
	_imgGlow1.create_tween().set_loops().tween_property(_imgGlow1, "rotation_degrees", -360.0, 4.5).as_relative()
	_imgGlow2.create_tween().set_loops().tween_property(_imgGlow2, "rotation_degrees", 360.0, 4.5).as_relative()


func _showBlink() -> void:
	var durations := [0.3, 0.4, 0.5, 0.4]
	for i in _blinks.size():
		_blinks[i].visible = true
		ActionUtils.fadeIdle(_blinks[i], durations[i])


func _showEffectCoinExplode(nCoin: int) -> void:
	var win := GameUtils.getWinSize(self) if is_inside_tree() else BaseNode.DESIGN_SIZE
	var dx := win.x * 2 / 3
	ActionUtils.showEffectExploreGold(self, Vector2(0, -200), [-dx, dx], [-win.y * 0.5, 200], nCoin, 10)


func _showJackpot() -> void:
	var sp := _imgBoard as SpineSprite
	if sp:
		sp.get_animation_state().set_animation("pop out", false, 0)
		sp.animation_completed.connect(func(_s, _st, _e):
			sp.get_animation_state().set_animation("glow", true, 0)
			_addFx(Res.spine_slot_3_fx_glow_atlas, "fx-glow", true), CONNECT_ONE_SHOT)
	# _showTextPrize
	_txtPrize.pivot_offset = _txtPrize.size * 0.5
	_txtPrize.scale = Vector2.ZERO
	_pop(_txtPrize, 1.0)
	_imgCoin.scale = Vector2.ZERO
	_pop(_imgCoin, 0.85)
	_addFx(Res.spine_slot_3_fx_pop_atlas, "fx-pop up", false)
	_showEffectCoinExplode(40)
	var t := create_tween()
	t.tween_interval(6)
	t.tween_callback(hide_board)


func _addFx(atlas: String, anim: String, loop: bool) -> void:
	var fx := SpineUtils.createFromAtlas(atlas)
	if fx == null:
		return
	fx.get_animation_state().set_animation(anim, loop, 0)
	fx.show_behind_parent = true
	_imgBoard.add_child(fx)


## hide(): (invisible fadeOut 0.3 on a cc.Node) -> callback -> removed
func hide_board() -> void:
	var t := create_tween()
	t.tween_interval(0.3)
	t.tween_callback(func():
		if _callback.is_valid():
			_callback.call()
		queue_free())


# ──────────────────────── Helpers ────────────────────────

static func _image(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if frame != "":
		img.texture = ResMgr.getTexture(frame)
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	return img


## centre of a child at Cocos point p relative to this node's origin (zero-size node / Node2D parent)
static func _center(n: Control, p: Vector2) -> void:
	n.pivot_offset = n.size * 0.5
	n.position = Vector2(p.x, -p.y) - n.size * 0.5


## centre of a child at Cocos point p of a sized parent (origin bottom-left)
static func _placeIn(n: Control, parent: CanvasItem, p: Vector2) -> void:
	var h := (parent as Control).size.y if parent is Control else 0.0
	n.pivot_offset = n.size * 0.5
	n.position = Vector2(p.x, h - p.y) - n.size * 0.5


func _setCocosYIn(n: Control, y: float) -> void:
	var h := (_imgBoard as Control).size.y
	n.position.y = h - y - n.size.y * 0.5
	if n.has_meta(&"cc_pos"):
		n.set_meta(&"cc_pos", Vector2(n.get_meta(&"cc_pos").x, y))
