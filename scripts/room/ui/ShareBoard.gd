## ShareBoard — ported from src/game/board/ShareBoard.js (game.ShareBoard) + every board subclass's layout.
## The subclasses only build different node trees in code; tools/pipeline/gen_board_layout.js runs them and stores the
## trees in board_layout.json, so one class rebuilds any board: create("FrogBoard").
## Done: board / title / glow (12 s turn) / name / reward text (font fitted like setReward), show (scale in, wait,
## fly to the cannon shrinking) / hide (fade), gold sound, hide callback.
## TODO(GĐ2): Avatar, share button + share reward (ShareImageModule), bonus widget,
##            free chest reward, per-board effects / spine (_addEffect overrides) and custom show animations.
class_name ShareBoard
extends Control

const LAYOUT_PATH := "res://assets/common/config/board_layout.json"
const COLOR_TEXT_REWARD := Color8(255, 255, 0)
const COLOR_TEXT_OUTLINE := Color8(85, 18, 3)
const DEFAULT_LIFE_TIME := 3.0

static var _layouts: Dictionary = {}

var boardClass := ""
var _layout: Dictionary = {}
var _roles: Dictionary = {}  # field name -> Control (_board, _title, glow, _avatar, _textName, _textReward ...)
var _board: Control
var _lifeTime := DEFAULT_LIFE_TIME
var _hideCallback: Callable = Callable()
var _isMe := false
var _userId := -1
var _hordeId := -1
var _reward := 0.0
var _avatarNode: Avatar = null


static func loadLayouts() -> void:
	if _layouts.is_empty() and FileAccess.file_exists(LAYOUT_PATH):
		_layouts = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))


static func hasBoard(board_class: String) -> bool:
	loadLayouts()
	return _layouts.has(board_class)


## shareBoardUtils.createBoard(fishType, boardType) -> the JS class name -> a built board
static func create(board_class: String) -> ShareBoard:
	loadLayouts()
	if not _layouts.has(board_class):
		return null
	var b := ShareBoard.new()
	b.boardClass = board_class
	b._layout = _layouts[board_class]
	b._build()
	return b


## Dragon5Board (board/DragonBoard.js): the element dragon boards are ccs layouts (BoardConst board_12..26)
const DRAGON5_LAYOUTS := {12: "MetalSmall", 13: "MetalMedium", 14: "MetalBig", 15: "WaterSmall", 16: "WaterMedium",
	17: "WaterBig", 18: "WoodSmall", 19: "WoodMedium", 20: "WoodBig", 21: "FireSmall", 22: "FireMedium", 23: "FireBig",
	24: "EarthSmall", 25: "EarthMedium", 26: "EarthBig"}


static func createDragon5(boardType: int) -> ShareBoard:
	var path := "res://scenes/content/freemode/dragonBoard/%sBoard.tscn" % DRAGON5_LAYOUTS.get(boardType, "EarthSmall")
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var b := ShareBoard.new()
	b.boardClass = "Dragon5Board"
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size = Vector2(RoomUtil.WIN_SIZE)
	var root := ps.instantiate() as Control
	b.add_child(root)
	root.position = (b.size - root.size) * 0.5  # the ccs (design size, anchor 0.5) at the screen centre
	for n in ["_imgPopup", "_title", "_textName", "_textReward", "_nodeShare", "_imgGlow"]:
		var c := root.find_child(n, true, false) as Control
		if c:
			b._roles[n] = c
	b._board = b._roles.get("_imgPopup")
	if b._board:
		b._board.pivot_offset = b._board.size * 0.5
	if b._roles.has("_nodeShare"):
		b._roles["_nodeShare"].visible = false
	b._lifeTime = 7.0
	return b


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tree: Dictionary = _layout["tree"]
	size = Vector2(tree.get("w", 640), tree.get("h", 1136))
	for c in tree.get("children", []):
		_buildNode(c, self, size.y)
	_board = _roles.get("_board")
	if _roles.has("_nodeShare"):
		_roles["_nodeShare"].visible = false  # setShareFunctionEnabled(false): sharing comes with ShareImageModule
	var glow: Control = _roles.get("glow")
	if glow:
		var t := glow.create_tween().set_loops()
		t.tween_property(glow, "rotation_degrees", 360.0, 12.0).as_relative()


## one captured Cocos node -> Control; Cocos position is the anchor point, y up, in the parent's content
func _buildNode(n: Dictionary, parent: Control, parent_h: float) -> Control:
	var c: Control
	var kind: String = n.get("kind", "node")
	match kind:
		"image", "button":
			var img := TextureRect.new()
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			img.texture = ResMgr.getTexture(n.get("frame", "")) if n.get("frame", "") != "" else null
			c = img
		"text":
			c = _makeText(n)
		_:
			c = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w: float = n.get("w", 0)
	var h: float = n.get("h", 0)
	if kind == "text":
		w = c.get_minimum_size().x
		h = c.get_minimum_size().y
	elif kind == "node" or kind == "avatar":
		pass  # cc.Node: no content size; avatar size is used by Avatar (TODO)
	c.size = Vector2(w, h)
	var ax: float = n.get("anchorX", 0.5) if kind != "node" else 0.0
	var ay: float = n.get("anchorY", 0.5) if kind != "node" else 0.0
	c.pivot_offset = Vector2(ax * w, (1.0 - ay) * h)
	c.position = Vector2(n.get("x", 0), parent_h - n.get("y", 0)) - c.pivot_offset
	c.scale = Vector2(n.get("scaleX", 1), n.get("scaleY", 1))
	c.rotation_degrees = n.get("rotation", 0)
	c.visible = n.get("visible", true)
	c.modulate.a = n.get("opacity", 255) / 255.0
	c.z_index = clampi(int(n.get("z", 0)), -10, 10)
	if n.get("role", "") != "":
		_roles[n["role"]] = c
		c.name = n["role"]
	parent.add_child(c)
	if kind == "avatar":
		# new Avatar("", getAvatarType()) + setBorderVisible + adaptWithSize(w, h), centred on the node
		c.size = Vector2.ZERO
		c.pivot_offset = Vector2.ZERO
		c.position = Vector2(n.get("x", 0), parent_h - n.get("y", 0))
		var av := Avatar.create("", int(n.get("avatarType", Avatar.AVATAR_TYPE_CIRCLE)))
		av.setBorderVisible(n.get("borderVisible", true))
		if w > 0 and h > 0:
			av.adaptWithSize(w, h)
		c.add_child(av)
		_avatarNode = av
	for ch in n.get("children", []):
		_buildNode(ch, c, h)
	return c


func _makeText(n: Dictionary) -> Label:
	var l := Utility.createText(str(n.get("text", "")), int(n.get("fontSize", 20)))
	if str(n.get("font", "")).contains("font_vn"):
		Utility._settings(l).font = Utility.getNumberFont()
	var col = n.get("color")
	if col is Dictionary:
		Utility.setTextColor(l, Color(col["hex"]) if col.has("hex") else Color8(int(col.get("r", 255)), int(col.get("g", 255)), int(col.get("b", 255))))
	var ol = n.get("outline")
	if ol is Dictionary and ol.get("color") is Dictionary:
		var oc: Dictionary = ol["color"]
		Utility.setOutline(l, Color(oc["hex"]) if oc.has("hex") else Color8(int(oc.get("r", 0)), int(oc.get("g", 0)), int(oc.get("b", 0))), int(ol.get("size", 1)))
	l.size = l.get_minimum_size()
	return l


# ──────────────────────── Data ────────────────────────

func setIsMe(v: bool) -> void: _isMe = v
func setUserId(id: int) -> void: _userId = id
func setHordeId(id: int) -> void: _hordeId = id
func getLifeTime() -> float: return _lifeTime


func setUserName(user_name: String) -> void:
	var t: Label = _roles.get("_textName")
	if t and t.clip_text:
		t.text = user_name  # a layout label keeps its box
	elif t:
		_setLabelText(t, user_name)


## setReward: formatNumber(reward, maxChar, true), font shrinks so the text + icon fits rewardMaxWidth
func setReward(reward: float) -> void:
	_reward = reward
	var node: Control = _roles.get("_textReward")
	if node is Label:  # a layout board: the reward label keeps its box (centred, next to its gold icon)
		(node as Label).text = MeowUtils.formatNumber(reward, int(_layout.get("rewardMaxChar", 17)), true)
		return
	if node == null or node.get_child_count() < 1:
		return
	var text := node.get_child(0) as Label
	var icon := node.get_child(1) as Control if node.get_child_count() > 1 else null
	var maxFont: int = _layout.get("rewardFontSize", 25)
	Utility._settings(text).font_size = maxFont
	text.text = MeowUtils.formatNumber(reward, int(_layout.get("rewardMaxChar", 17)), true)
	text.size = text.get_minimum_size()
	var iconW := icon.size.x * icon.scale.x if icon else 0.0
	var w := text.size.x + iconW + TextWithIcon.DEFAULT_DX
	var s := maxf(w / float(_layout.get("rewardMaxWidth", 150)), 1.0)
	Utility._settings(text).font_size = int(maxFont / s)
	text.size = text.get_minimum_size()
	# TextWithIcon._alignCenterText: text then icon, centred on the node
	var dwidth := TextWithIcon.DEFAULT_DX + iconW if icon else 0.0
	var textX := -dwidth * 0.5
	text.position = Vector2(textX, 0) - text.size * 0.5
	if icon:
		icon.position = Vector2(textX + text.size.x * 0.5 + TextWithIcon.DEFAULT_DX + iconW * 0.5, 0) - icon.pivot_offset


func setAvatar(url: String) -> void:
	if _avatarNode:
		_avatarNode.updateAvatar(url)


func setHideCallback(cb: Callable) -> void:
	_hideCallback = cb


static func _setLabelText(l: Label, t: String) -> void:
	var center := l.position + l.pivot_offset
	l.text = t
	l.size = l.get_minimum_size()
	l.pivot_offset = l.size * 0.5
	l.position = center - l.pivot_offset


# ──────────────────────── Show / hide ────────────────────────

## show(lifeTime, posTo, callback): posTo = where the board flies at the end (global, e.g. the winner's cannon)
func show_board(lifeTime: float = DEFAULT_LIFE_TIME, posTo = null, callback: Callable = Callable()) -> void:
	_lifeTime = lifeTime if lifeTime > 0 else DEFAULT_LIFE_TIME
	if _board == null:
		return
	_board.scale = Vector2.ZERO
	var t := _board.create_tween()
	t.tween_property(_board, "scale", Vector2(1.15, 1.15), 0.3)
	t.tween_property(_board, "scale", Vector2.ONE, 0.12)
	t.tween_callback(_playSound)
	t.tween_interval(_lifeTime)
	effectCoin()  # now, at the show (not a tween step)
	if posTo != null:
		var target: Vector2 = posTo
		t.tween_property(_board, "global_position", target - _board.pivot_offset, 0.3)
		t.parallel().tween_property(_board, "scale", Vector2(0.051, 0.051), 0.3)
		t.tween_callback(func():
			if callback.is_valid():
				callback.call())
		t.tween_callback(hide_board)
	else:
		t.tween_callback(hide_board)
		t.tween_callback(func():
			if callback.is_valid():
				callback.call())


## effectCoin: getNumCoins() coins burst from the screen centre and fall to the bottom, 2/3 of the width each side
func effectCoin() -> void:
	var win := size if size.x > 0 else RoomUtil.WIN_SIZE
	var center := win * 0.5
	var dx := win.x * 2.0 / 3.0
	ActionUtils.showEffectExploreGold(self, center, [center.x - dx, center.x + dx], [0, 0], int(_layout.get("numCoins", 20)))


func _playSound() -> void:
	Sound.playSoundEffect(SoundEffects.gold)


func hide_board() -> void:
	if _hideCallback.is_valid():
		var cb := _hideCallback
		_hideCallback = Callable()
		cb.call()
	var t := _board.create_tween()
	t.tween_property(_board, "modulate:a", 0.0, 0.5)
	t.tween_callback(queue_free)


# ──────────────────────── Bonus percent (buff items) ────────────────────────

var _bonusWidget: BoardBonusWidget = null
var _nodeHighlightGold: BoardBonusWidget.HighlightGold = null


## setBonusPercent(percent, fishType): the "+N%" badge (buff of the fish) and the reward counting up to the bonus
func setBonusPercent(percent: float, fishType: int = 0) -> void:
	if percent == 0 or _board == null:
		return
	var buffId := ItemsManager.getInstance().getAffectedBuffForFishId(fishType)
	if buffId == ItemConstants.ITEM_ID.BUFF_DRAGON_PRIZE:
		buffId = ItemConstants.ITEM_ID.BUFF_DRAGON_PRIZE2
	_bonusWidget = BoardBonusWidget.new()
	_board.add_child(_bonusWidget)
	_bonusWidget.z_index = 1
	var init := _board.find_child("_bonusPosInit", true, false) as Control
	var final := _board.find_child("_bonusPosFinal", true, false) as Control
	_bonusWidget.position = init.position if init else Vector2(_board.size.x * 0.5, _board.size.y * 0.85)
	if final:
		_bonusWidget.setPositionFinal(final.position)
	_bonusWidget.setData(int(percent), buffId)
	# the reward text is replaced by the counting one at the same place
	var text: Control = _roles.get("_textReward")
	if text == null:
		return
	_nodeHighlightGold = BoardBonusWidget.HighlightGold.new()
	_nodeHighlightGold.setMaxChar(int(_layout.get("rewardMaxChar", 17)))
	text.get_parent().add_child(_nodeHighlightGold)
	_nodeHighlightGold.z_index = 1
	_nodeHighlightGold.position = text.position + (text.size * 0.5 if text is Label else text.pivot_offset)
	text.visible = false
	_nodeHighlightGold.setData(_reward, percent)


func getBonusWidget() -> BoardBonusWidget:
	return _bonusWidget


func getHighlightGold() -> BoardBonusWidget.HighlightGold:
	return _nodeHighlightGold
