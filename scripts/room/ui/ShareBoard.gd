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
var _boardSpine: SpineSprite = null  # SpineBoard (Lion, ThunderCat, Megalot): the spine of the _board node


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
	for n in ["_imgPopup", "_title", "_textName", "_panelRewards", "_textReward", "_iconGold", "_nodeShare", "_imgGlow"]:
		var c := root.find_child(n, true, false) as Control
		if c:
			b._roles[n] = c
	b._board = b._roles.get("_imgPopup")
	if b._board:
		b._board.pivot_offset = b._board.size * 0.5
	# _layoutForAvatar.setLocalZOrder(-1): the glow + avatar under the frame
	var forAvatar := root.find_child("_layoutForAvatar", true, false) as CanvasItem
	if forAvatar:
		forAvatar.show_behind_parent = true
	if b._roles.has("_nodeShare"):
		b._roles["_nodeShare"].visible = false
	b._lifeTime = 7.0
	b._layout = {"rewardMaxChar": 18, "rewardMaxWidth": 500}  # setReward formatNumber(reward, 18), getTextRewardMaxWidth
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
	if boardClass == "FestivalFishBoard":
		_adjustFestival()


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
	if n.get("role", "") != "":
		_roles[n["role"]] = c
		c.name = n["role"]
	elif n.get("name", "") == "_imgRewardBoard":  # JackpotBoard / CrabJackpotBoard (_addEffect): the reward rich text's board
		_roles["_imgRewardBoard"] = c
	# the json children are in the Cocos arrival order with their local z (glow -3, avatar -1, title 2...); a child of
	# negative z draws before its parent's own image in Cocos (the glow / avatar under the board frame)
	CCZOrder.addChild(parent, c, int(n.get("z", 0)))
	c.show_behind_parent = int(n.get("z", 0)) < 0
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
	if kind == "spine":
		_addSpine(n, c)
	for ch in n.get("children", []):
		_buildNode(ch, c, h)
	return c


## a captured spine node (SpineBoard._addBoard: createSpine(getAtlasFile()) + setAnimation(idle, loop)): the
## SpineSprite at the node's origin, under the node's children of z >= 0 (added first)
func _addSpine(n: Dictionary, holder: Control) -> void:
	var atlas := SpineUtils.resolveAtlas(str(n.get("atlas", "")))
	if atlas == "":
		return
	var sp := SpineUtils.createFromAtlas(atlas)
	if sp == null:
		return
	sp.name = "spine"
	CCZOrder.addChild(holder, sp, 0)
	var anim = n.get("anim")
	if anim is Dictionary and str(anim.get("name", "")) != "":
		sp.get_animation_state().set_animation(str(anim["name"]), bool(anim.get("loop", true)), 0)
	if n.get("role", "") == "_board":
		_boardSpine = sp


func getBoardSpine() -> SpineSprite:
	return _boardSpine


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

func setIsMe(v: bool) -> void:
	_isMe = v
	if v and boardClass == "FestivalFishBoard":
		_checkFestivalFruit()
func setUserId(id: int) -> void: _userId = id
func setHordeId(id: int) -> void: _hordeId = id
func getLifeTime() -> float: return _lifeTime


func setUserName(user_name: String) -> void:
	var t: Label = _roles.get("_textName")
	if t and t.clip_text:
		t.text = user_name  # a layout label keeps its box
	elif t:
		_setLabelText(t, user_name)
		if boardClass == "FestivalFishBoard":
			_fitTextBackground(t, 20)


## FestivalFishBoard: the name / reward "background" (frame_time.png, z -1) = text width + pad (at least 50), centred
## on the text (UIUtils.alignCenter)
static func _fitTextBackground(t: Control, pad: float, w: float = -1.0) -> void:
	for ch in t.get_children():
		if ch is TextureRect and CCZOrder.getLocalZOrder(ch) < 0:
			var bg := ch as TextureRect
			bg.size.x = maxf((t.size.x if w < 0 else w) + pad, 50)
			bg.position = (t.size - bg.size) * 0.5
			bg.pivot_offset = bg.size * 0.5
			return


## setMemberShipLevel(level): the Than Long / Con Bang name style (MemberShipNameEffect, as the broadcast bar and the
## profile popup, efce4249a0): a bigger name with the rank's colour / outline / shader. Call it AFTER setUserName.
## Returns the name label, null when the rank has no effect (or the board hides its name). The festival board's name
## background (a child of the name) is widened to the new text.
func setMemberShipLevel(level) -> Label:
	var t: Label = _roles.get("_textName")
	if not is_instance_valid(t) or not t.visible:
		return null
	if not MemberShipNameEffect.hasEffect(level):
		return null
	var ls := Utility._settings(t)
	ls.font_size = MemberShipNameEffect.getFontSize(ls.font_size, level)
	if not t.clip_text:
		_setLabelText(t, t.text)
	var label := MemberShipNameEffect.applyToText(t, level)
	if boardClass == "FestivalFishBoard":
		_fitTextBackground(t, 20)
	return label


## the reward Label inside the TextWithIcon _textReward (null for a layout board / none)
func rewardLabel() -> Label:
	var node: Control = _roles.get("_textReward")
	if node == null or node is Label:
		return null
	for ch in node.get_children():
		if ch is Label:
			return ch
	return null


## setReward: formatNumber(reward, maxChar, true), font shrinks so the text + icon fits rewardMaxWidth
func setReward(reward: float) -> void:
	_reward = reward
	if _roles.has("_imgRewardBoard"):
		_setJackpotReward(reward)
	var node: Control = _roles.get("_textReward")
	if node is Label:  # Dragon5Board: the ccs label, centred with its gold icon on _panelRewards
		_setDragon5Reward(node as Label, MeowUtils.formatNumber(reward, int(_layout.get("rewardMaxChar", 17)), true))
		return
	var text := rewardLabel()
	if text == null:
		return
	# TextWithIcon: _text (z 0), _icon (z 1); a festival "background" (z -1) is sorted before them
	var icon: Control = null
	for ch in node.get_children():
		if ch != text and ch is Control and CCZOrder.getLocalZOrder(ch) >= 0:
			icon = ch
			break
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
	if boardClass == "FestivalFishBoard":  # the background = text + icon width + 10, on the node (size 0: its centre)
		_fitTextBackground(node, 10, text.size.x + dwidth)


## JackpotBoard.setReward (CrabJackpotBoard too): _textReward is hidden, the reward is the CustomRichText _txtReward
## (number font 45, the size of jp_reward_board_1, centred on it) that the layout capture left out
func _setJackpotReward(reward: float) -> void:
	var img: Control = _roles["_imgRewardBoard"]
	var txt: CustomRichText = _roles.get("_txtReward")
	if txt == null:
		# one line, twice the board width (centred): a big reward would wrap the gold icon to a second line
		txt = CustomRichText.create("", Vector2(img.size.x * 2, img.size.y), Utility.getNumberFont(), 45)
		txt.autowrap_mode = TextServer.AUTOWRAP_OFF
		txt.name = "_txtReward"
		img.add_child(txt)
		txt.position = (img.size - txt.size) * 0.5
		_roles["_txtReward"] = txt
	# TEXT_CONSTANT.RICH_TEXT.ITEM_FORMAT
	txt.setString("<stroke = 2;#000000><color = #FFFF00>%s</color></stroke> <scale = 0.75><image = common_gold.png></image></scale>"
		% MeowUtils.formatNumber(reward, 13, true))


## Dragon5Board.setReward: the ccs _textReward has a custom size (193 px) that Godot clipped ("1,320,000,000" read
## ",320,000,00"); a Cocos Text draws its whole string, so the label takes its text width, then
## UIUtils.layoutCenterXLabelWithIcon(_panelRewards, _textReward, _iconGold, 2)
func _setDragon5Reward(t: Label, rewardStr: String) -> void:
	t.clip_text = false
	t.text = rewardStr
	var panel: Control = _roles.get("_panelRewards")
	var icon: Control = _roles.get("_iconGold")
	if panel == null or icon == null or t.get_parent() != panel or icon.get_parent() != panel:
		return
	# the board is laid out before it is added to the room: the ccs anchors are not resolved yet (position reads the
	# bare offsets), so place both in the panel's own coordinates through anchor 0 + offsets
	var tr := _panelRect(t, panel.size)
	var ir := _panelRect(icon, panel.size)
	var space := 2.0
	var tSize := t.get_minimum_size()
	var lbW := tSize.x * t.scale.x
	var iconW := ir.size.x * icon.scale.x
	var labelX := panel.size.x * 0.5 - 0.5 * (lbW + iconW + space) + lbW * 0.5
	_setPanelRect(t, Rect2(Vector2(labelX, tr.get_center().y) - tSize * 0.5, tSize))
	_setPanelRect(icon, Rect2(Vector2(labelX + lbW * 0.5 + space + iconW * 0.5 - ir.size.x * 0.5, ir.position.y), ir.size))


## the rect of an anchored ccs child in its parent (anchors * parent size + offsets), valid out of the tree too
static func _panelRect(c: Control, ps: Vector2) -> Rect2:
	var r := Rect2(Vector2(c.anchor_left * ps.x + c.offset_left, c.anchor_top * ps.y + c.offset_top), Vector2.ZERO)
	r.end = Vector2(c.anchor_right * ps.x + c.offset_right, c.anchor_bottom * ps.y + c.offset_bottom)
	return r


static func _setPanelRect(c: Control, r: Rect2) -> void:
	c.anchor_left = 0
	c.anchor_top = 0
	c.anchor_right = 0
	c.anchor_bottom = 0
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.end.x
	c.offset_bottom = r.end.y
	c.pivot_offset = r.size * 0.5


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
	var isMegalot := boardClass == "MegalotBoard"
	if isMegalot:
		_prepareInfoFadeIn()
	var t := _board.create_tween()
	t.tween_property(_board, "scale", Vector2(1.15, 1.15), 0.3)
	t.tween_property(_board, "scale", Vector2.ONE, 0.12)
	if isMegalot:
		t.parallel().tween_callback(_setBoardSpineTimeScale.bind(1.0))  # spawn(scaleOut, onDoneScaleOut)
		t.tween_callback(_playInfoFadeIn)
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


# ──────────────────────── MegalotBoard (SpineBoard, 025723b11d) ────────────────────────

## _playAnimShow: the jelly spine waits (time scale 0) on its "animation" while the board scales in, plays from the
## scale out; the title / name / reward / avatar fade in (0.4 s) after it
func _prepareInfoFadeIn() -> void:
	if _boardSpine:
		_boardSpine.get_animation_state().set_animation("animation", false, 0)
		_setBoardSpineTimeScale(0.0)
	for c in _getFadeInNodes():
		c.modulate.a = 0.0


func _playInfoFadeIn() -> void:
	for c in _getFadeInNodes():
		c.create_tween().tween_property(c, "modulate:a", 1.0, 0.4)


## _getFadeInNodes: _title, _textName (the name effect is on the label itself), _textReward, _avatar
func _getFadeInNodes() -> Array:
	var out := []
	for r in ["_title", "_textName", "_textReward", "_avatar"]:
		var c: Control = _roles.get(r)
		if is_instance_valid(c):
			out.append(c)
	return out


func _setBoardSpineTimeScale(v: float) -> void:
	if _boardSpine:
		_boardSpine.get_animation_state().set_time_scale(v)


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
const BONUS_Z3_BOARDS := ["FrogBoard", "WhealthFishBoard", "DragonBossBoard", "OctopusMermaidBoard"]
var _nodeHighlightGold: BoardBonusWidget.HighlightGold = null


## setBonusPercent(percent, fishType): the "+N%" badge (buff of the fish) and the reward counting up to the bonus
func setBonusPercent(percent: float, fishType: int = 0) -> void:
	if percent == 0 or _board == null:
		return
	var buffId := ItemsManager.getInstance().getAffectedBuffForFishId(fishType)
	if buffId == ItemConstants.ITEM_ID.BUFF_DRAGON_PRIZE:
		buffId = ItemConstants.ITEM_ID.BUFF_DRAGON_PRIZE2
	_bonusWidget = BoardBonusWidget.new()
	# _addBonusWidget: _board.addChild(widget, 1); these boards setLocalZOrder(3) in their ctor
	CCZOrder.addChild(_board, _bonusWidget, 3 if boardClass in BONUS_Z3_BOARDS else 1)
	var init := _board.find_child("_bonusPosInit", true, false) as Control
	var final := _board.find_child("_bonusPosFinal", true, false) as Control
	_bonusWidget.position = init.position if init else Vector2(_board.size.x * 0.5, _board.size.y * 0.85)
	if final:
		_bonusWidget.setPositionFinal(final.position)
	_bonusWidget.setData(int(percent), buffId)
	# the reward text is replaced by the counting one at the same place (getTextRewardElement: Dragon5Board hides
	# the whole _panelRewards, its gold icon too)
	var text: Control = _roles.get("_panelRewards", _roles.get("_textReward"))
	if text == null:
		return
	_nodeHighlightGold = BoardBonusWidget.HighlightGold.new()
	_nodeHighlightGold.setMaxChar(int(_layout.get("rewardMaxChar", 17)))
	CCZOrder.addChild(text.get_parent(), _nodeHighlightGold, 1)
	_nodeHighlightGold.position = text.position + (text.size * 0.5 if text is Label else text.pivot_offset)
	text.visible = false
	_nodeHighlightGold.setData(_reward, percent)


func getBonusWidget() -> BoardBonusWidget:
	return _bonusWidget


func getHighlightGold() -> BoardBonusWidget.HighlightGold:
	return _nodeHighlightGold


# ──────────────────────── FestivalFishBoard (board/FestivalFishBoard.js, Event16 themes) ────────────────────────

var _attachedItemData: RewardItemData = null
var _hasFruit := false


## the item shown on the board that flies to its event icon afterwards (RoomScene._checkCollectTokenFromBoss)
func getAttachedItemData() -> RewardItemData:
	return _attachedItemData


func setAttachedItemData(v: RewardItemData) -> void:
	_attachedItemData = v


## the theme's title, the avatar / name / reward places of the theme (captured with no theme: title empty, avatar at 0)
func _adjustFestival() -> void:
	if _board == null:
		return
	var mgr := Event16Manager.getInstance()
	var cfg := mgr.getConfig()
	var T := Event16Constants.THEME
	var theme := mgr.getTheme()
	# _boardFileName: room_catch_tiencalehoi.png of the theme sheet (its own size, centred where the captured one was)
	var tex := mgr.getFrame("room_catch_tiencalehoi.png")
	if tex and _board is TextureRect:
		var center := _board.position + _board.pivot_offset
		(_board as TextureRect).texture = tex
		var old := _board.size
		_board.size = tex.get_size()
		_board.pivot_offset = _board.size * 0.5
		_board.position = center - _board.pivot_offset
		var glow: Control = _roles.get("glow")
		if glow:
			glow.position += (_board.size - old) * 0.5
	var b := _board.size
	var title: TextureRect = _roles.get("_title")
	if title:
		title.texture = mgr.getFrame(cfg.getCatchE16FishTitle())
		if title.texture:
			title.size = title.texture.get_size()
			title.pivot_offset = title.size * 0.5
		_placeByPercent(title, Vector2(0.5, 0.1) if theme == T.FALL else Vector2(0.5, 0.25) if theme == T.LOVE else Vector2(0.5, 0.22))
	var av: Control = _roles.get("_avatar")
	if av:
		var pp := cfg.getAvatarPosPercent()
		av.position = Vector2(b.x * pp.x, b.y * (1.0 - pp.y))
		if theme == T.QIXI_FESTIVAL and _avatarNode:
			_avatarNode.adaptWithSize(110, 110)
		elif theme in [T.LAC_VIET, T.BLACK_FRIDAY] and _avatarNode:
			_avatarNode.adaptWithSize(130, 130)
	var namePct := Vector2(0.53, 0.6)
	match theme:
		T.LABOUR: namePct = Vector2(0.53, 0.5)
		T.SUMMER: namePct = Vector2(0.5, 0.63)
		T.MID_AUTUMN: namePct = Vector2(0.5, 0.52)
		T.HALLOWEEN: namePct = Vector2(0.45, 0.575)
		T.FALL: namePct = Vector2(0.5, 0.47)
		T.LOVE: namePct = Vector2(0.5, 0.56)
		T.QIXI_FESTIVAL: namePct = Vector2(0.5, 0.45)
		T.LAC_VIET, T.BLACK_FRIDAY: namePct = Vector2(0.5, 0.55)
	var tn: Control = _roles.get("_textName")
	var tr: Control = _roles.get("_textReward")
	if tn:
		_placeByPercent(tn, namePct)
		if tr:
			tr.position = tn.position + tn.pivot_offset - tr.pivot_offset + Vector2(0, 50)  # name.y - 50 (Cocos)
	if theme in [T.FALL, T.LAC_VIET, T.BLACK_FRIDAY]:
		_board.position.y = size.y * (1.0 - 0.65) - _board.pivot_offset.y
	elif theme == T.QIXI_FESTIVAL:
		_board.position.y = size.y * (1.0 - 0.57) - _board.pivot_offset.y


## UIUtils.setPositionByPercent inside the board (Cocos percent, y up)
func _placeByPercent(c: Control, pct: Vector2) -> void:
	var b := _board.size
	c.position = Vector2(b.x * pct.x, b.y * (1.0 - pct.y)) - c.pivot_offset


## my board: the fruit dropped with this catch (now, or when EVENT16_FRUIT_DROP arrives)
func _checkFestivalFruit() -> void:
	var drop := Event16Data.getInstance().getDropFruitInfo()
	if drop:
		_addFruitSprite(drop)
	else:
		EventBus.addListenerToNode(self, Event16NetworkHandler.EVENT16_FRUIT_DROP, func(d):
			Event16Data.getInstance().getDropFruitInfo()
			if d is RewardItemData:
				_addFruitSprite(d))


## the fruit (RewardItem: icon, amount, light) under the reward text; it shrinks away when the board leaves
func _addFruitSprite(drop: RewardItemData) -> void:
	if _hasFruit or _board == null:
		return
	_hasFruit = true
	setAttachedItemData(drop)
	var mgr := Event16Manager.getInstance()
	var node := Control.new()
	node.name = "_imgFruit"
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var light := TextureRect.new()
	light.texture = ResMgr.getFrame("wheel_eff_congrate2.png")
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if light.texture:
		light.size = light.texture.get_size() * 1.2 * 0.6
		light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		light.position = -light.size * 0.5
		light.pivot_offset = light.size * 0.5
		light.create_tween().set_loops().tween_property(light, "rotation_degrees", 360.0, 6.0).as_relative()
	node.add_child(light)
	var icon := TextureRect.new()
	icon.texture = mgr.getFrame(ItemUtils.getItemImage(drop.getID()))
	if icon.texture == null:
		icon.texture = mgr.getFrame(Event16Constants.getFruitImageFromId(drop.getID()))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = Vector2(120, 120)  # RewardItem.DESIGN_SIZE
	icon.position = -icon.size * 0.5
	node.add_child(icon)
	var amount := Utility.createText("x" + MeowUtils.formatNumber(drop.getAmount(), 9, true), 40)
	amount.position = Vector2(-amount.get_minimum_size().x * 0.5, 50 - amount.get_minimum_size().y * 0.5)  # setDy(50)
	node.add_child(amount)
	CCZOrder.addChild(_board, node, 0)  # _board.addChild(_imgFruit): z 0, under the title / name / reward (z 1, 2)
	var tr: Control = _roles.get("_textReward")
	var y := -50.0
	match Event16Manager.getInstance().getTheme():
		Event16Constants.THEME.LAC_VIET, Event16Constants.THEME.BLACK_FRIDAY: y = -70
		Event16Constants.THEME.FALL: y = -100
	node.position = Vector2((tr.position.x + tr.pivot_offset.x) if tr else _board.size.x * 0.5, _board.size.y - y)
	var t := node.create_tween()
	t.tween_interval(_lifeTime)
	t.tween_property(node, "scale", Vector2.ZERO, 0.1)
