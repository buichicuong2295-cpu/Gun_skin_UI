## GuiResultEndGame — src/game/room/ui/gui/GuiResultEndGame.js (layout Res.GResultEndGame, items Res.GEndGameItem,
## Res.AchievementFinished): the summary after leaving the room. Bosses caught this session (icon + xN), the items
## received (exp, gold, gems, collected items...), achievements; a black veil, any tap / close / back goes to the
## lobby. The list view of the layout is stacked by hand (padding on top centres the content).
## TODO(GĐ2): share button (ShareImageModule), 
class_name GuiResultEndGame
extends BaseNode

const BOSS_PRIORITY := [21, 22, 20, 16, 15, 17, 18, 19]  # JACKPOT, MINI_JACKPOT, DRAGON, CATHANTAI, TIENCAVANG, COC, GA, FOX

var imageBackground: Control
var btnClose: BaseButton
var btnShare: BaseButton
var _listview: Control
var _layoutPaddingTop: Control
var _layoutBotIcon: Control
var _layoutNullBoss: Control
var _layoutTokens: Control
var _layoutAchievement: Control
var _veil: ColorRect
var _scrollY := 0.0
var _contentHeight := 0.0


func _init() -> void:
	super()
	name = "guiResultEndGame"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil = ColorRect.new()  # addBlackBackground: black 150, a tap closes
	_veil.name = "layout"
	_veil.color = Color(0, 0, 0, 150 / 255.0)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			onBtnCloseClicked())
	add_child(_veil)
	syncAllChild(Res.GResultEndGame)
	imageBackground = ui("imageBackground")
	imageBackground.mouse_filter = Control.MOUSE_FILTER_STOP  # setTouchEnabled: taps on the board do not close
	btnClose = ui("btnClose")
	btnShare = ui("btnShare")
	_listview = ui("_listview")
	_listview.clip_contents = true  # ListView ClipAble
	_listview.mouse_filter = Control.MOUSE_FILTER_PASS
	_listview.gui_input.connect(_onListViewInput)
	_layoutPaddingTop = ui("_layoutPaddingTop")
	_layoutBotIcon = ui("_layoutBotIcon")
	_layoutNullBoss = ui("_layoutNullBoss")
	_layoutTokens = ui("_layoutTokens")
	_layoutAchievement = ui("_layoutAchievement")
	btnShare.visible = false  # TODO(GĐ2): ShareImageModule
	localize()


## the veil covers the screen around the centred board (cc.winSize, anchor 0.5 at the popup origin); the parent
## moves the popup after add_child, so it follows every transform change and viewport resize
func _ready() -> void:
	set_notify_transform(true)
	get_viewport().size_changed.connect(_syncVeil)
	_syncVeil()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_syncVeil()


func _syncVeil() -> void:
	if not is_inside_tree():
		return
	var inv := get_global_transform_with_canvas().affine_inverse()
	_veil.position = inv * Vector2.ZERO
	_veil.size = inv.basis_xform(get_viewport_rect().size)


func localize() -> void:
	var t := func(n: String, key: String):
		if hasUi(n):
			ui(n).text = Localization.text(key)
	t.call("labelShare", "text_share")
	t.call("labelCaughtBoss", "txt_caught_boss")
	t.call("labelReceivedToken", "txt_received")
	t.call("labelNullBoss", "txt_have_no_boss")
	t.call("labelAchievementFinished", "txt_achieved_achievement")
	if hasUi("imageTitle"):
		Utility.reloadImageTexture(ui("imageTitle"), "title_tong_ket.png")


func onTouchEndEvent(sender: Control) -> void:
	if sender == btnClose:
		onBtnCloseClicked()


func onBackKeyPressed() -> void:
	onBtnCloseClicked()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		onBackKeyPressed()


func onBtnCloseClicked() -> void:
	ScreenMgr.goToLobby()


## showGuiWithExtraExp(gold, exp, extraExp, rankingScore, boss, token, achievementFinished, guildPointBonus)
func showGuiWithExtraExp(gold: float, exp: float, extraExp: float, rankingScore: float, boss: Array, token: Array,
		achievementFinished: Array = [], guildPointBonus: float = 0) -> void:
	var tokens := token.duplicate(true)
	_addItemAmount(tokens, ItemConstants.ITEM_ID.EXP, exp - extraExp)
	_addItemAmount(tokens, ItemConstants.ITEM_ID.GOLD, gold)
	_addItemAmount(tokens, ItemConstants.ITEM_ID.RANKING_POINT, rankingScore)
	if extraExp > 0:
		_addItemAmount(tokens, ItemConstants.ITEM_ID.EXP_BONUS, extraExp)
	if guildPointBonus > 0:
		_addItemAmount(tokens, ItemConstants.ITEM_ID.GUILD_LEAGUE_SCORE_BONUS, guildPointBonus)
	for e in tokens:
		if e["id"] == ItemConstants.ITEM_ID.GUILD_LEAGUE_SCORE:
			e["amount"] = maxf(0, e["amount"] - guildPointBonus)
	showGui(boss.duplicate(true), tokens, achievementFinished)


static func _addItemAmount(tokens: Array, itemId: int, amount: float) -> void:
	for e in tokens:
		if e["id"] == itemId:
			e["amount"] += amount
			return
	tokens.append({"id": itemId, "amount": amount})


func showGui(listBoss: Array, listToken: Array, listAchievementFinished: Array) -> void:
	listBoss.sort_custom(func(a, b): return _prio(BOSS_PRIORITY, a["id"]) < _prio(BOSS_PRIORITY, b["id"]))
	if not listBoss.is_empty():
		_layoutNullBoss.visible = false
		createListBoss(listBoss)
	else:
		_layoutNullBoss.visible = true
		_remove("labelCaughtBoss")
	createListToken(listToken)
	if listAchievementFinished.is_empty():
		_remove("lineDivider1")
		_remove("labelAchievementFinished")
		_remove("_layoutAchievement")
	else:
		createListAchievementFinished(listAchievementFinished)
	# the list view: padding on top centres the content (30 px higher), then the children stack down
	var heightTotal := 0.0
	for c in _listview.get_children():
		if c != _layoutPaddingTop:
			heightTotal += c.size.y
	_layoutPaddingTop.size.y = maxf(10, (_listview.size.y - heightTotal) / 2 - 30)
	_scrollY = 0
	_stackListView()
	ActionGame.showPopup(getRootNode())


static func _prio(list: Array, id: int) -> int:
	var i := list.find(id)
	return i if i >= 0 else 999


func _remove(n: String) -> void:
	if hasUi(n):
		var node: Node = ui(n)
		node.get_parent().remove_child(node)
		node.queue_free()
		_nodes.erase(n)


## ccui.ListView (vertical, ClipAble): children one under the other from the top, x kept, shifted by the scroll
func _stackListView() -> void:
	var y := -_scrollY
	for c in _listview.get_children():
		var ctl := c as Control
		if ctl == null:
			continue
		var x := ctl.position.x
		var sz := ctl.size
		ctl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		ctl.size = sz
		ctl.position = Vector2(x, y)
		y += sz.y
		_passTouch(ctl)
	_contentHeight = y + _scrollY


## the list content lets drags through to the list view (buttons keep theirs)
static func _passTouch(n: Node) -> void:
	if n is Control and not n is BaseButton and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for c in n.get_children():
		_passTouch(c)


## ListView scrolling: drag / wheel, clamped to the content
func _onListViewInput(e: InputEvent) -> void:
	var dy := 0.0
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dy = -40
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dy = 40
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		dy = -e.relative.y
	elif e is InputEventScreenDrag:
		dy = -e.relative.y
	if dy == 0:
		return
	var s := clampf(_scrollY + dy, 0, maxf(0, _contentHeight - _listview.size.y))
	if s != _scrollY:
		_scrollY = s
		_stackListView()
	_listview.accept_event()


func createListBoss(listBoss: Array) -> void:
	var nBoss := listBoss.size()
	var dy := 80.0 if nBoss > 10 else 100.0
	var maximumCol := 4
	var s := 0.9
	var dx := 155.0
	if nBoss > 8:
		maximumCol = 5
		s = 0.6
		dx = 100
	elif nBoss > 3:
		s = 0.8
		dx = 125
	var icons := []
	for b in listBoss:
		var item := _createBossItem(b["id"], b["amount"])
		item.scale = Vector2.ONE * s
		icons.append(item)
	addIconsToLayout(icons, _layoutBotIcon, maximumCol, dx, dy, 10)


## BossItemGuiSummary: the fish icon fitted in 130 x 130 + "xN" (number font, yellow, orange outline)
func _createBossItem(id: int, amount: float) -> Control:
	var w := Control.new()
	w.name = "boss_%d" % id
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := ResMgr.getFrame(ItemUtils.getIconLuckyStar(id))
	if tex:
		var sp := TextureRect.new()
		sp.name = "sprite"
		sp.texture = tex
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ts := tex.get_size()
		var f := minf(130 / ts.x, 130 / ts.y) if ts.x > 0 and ts.y > 0 else 1.0
		sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp.size = ts * f
		sp.position = -sp.size * 0.5
		w.add_child(sp)
	var lb := Label.new()
	lb.name = "text"
	lb.text = "x" + str(int(amount))
	var ls := LabelSettings.new()
	ls.font = Utility.getNumberFont()
	ls.font_size = 50
	ls.font_color = Color8(255, 253, 85)
	ls.outline_color = Color8(235, 113, 18)
	ls.outline_size = 6
	lb.label_settings = ls
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(lb)
	lb.reset_size()
	lb.position = Vector2(40, 30) - lb.size * 0.5  # (40, -30) Cocos, anchor 0.5
	return w


func createListToken(listToken: Array) -> void:
	var prio := [ItemConstants.ITEM_ID.RANKING_POINT, ItemConstants.ITEM_ID.EXP, ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM]
	listToken.sort_custom(func(a, b): return _prio(prio, a["id"]) < _prio(prio, b["id"]))
	var icons := []
	for it in listToken:
		if it["id"] == ItemConstants.ITEM_ID.RANKING_POINT:
			continue
		var item := GuiEndGameItem.new(it["id"], it["amount"])
		item.scale = Vector2.ONE * 0.6
		icons.append(item)
	addIconsToLayout(icons, _layoutTokens, 5, 80, 80, 10)
	addAnimShow(icons)


func getTokenItems() -> Array:
	return _layoutTokens.get_children().filter(func(c): return c is GuiEndGameItem)


func getBossItems() -> Array:
	return _layoutBotIcon.get_children().filter(func(c): return str(c.name).begins_with("boss_"))


## addIconsToLayout: layout height = rows * dy + 2 py; meow.utils.layoutGrid around the layout centre
func addIconsToLayout(icons: Array, layout: Control, maxCol: int, dx: float, dy: float, py: float = 0) -> void:
	var nRow := ceili(icons.size() / float(maxCol))
	layout.size.y = nRow * dy + py * 2
	for ic in icons:
		layout.add_child(ic)
	var center := layout.size * 0.5
	var yFirst := center.y - (nRow - 1) / 2.0 * dy  # Godot y down: the first row on top
	for r in nRow:
		var row := icons.slice(r * maxCol, mini(icons.size(), r * maxCol + maxCol))
		for i in row.size():
			row[i].position = Vector2(center.x + (i - (row.size() - 1) / 2.0) * dx, yFirst + r * dy)


func addAnimShow(icons: Array) -> void:
	for i in icons.size():
		var ic: Control = icons[i]
		var s := ic.scale
		ic.scale = Vector2.ZERO
		var t := ic.create_tween()
		t.tween_interval(i * 0.05)
		t.tween_property(ic, "scale", s, 0.3)


func hideGui() -> void:
	ActionGame.hidePopup(getRootNode(), queue_free)


## GuiEndGameItem: the item picture fitted in 70 % of the box + the amount
class GuiEndGameItem extends BaseNode:
	var itemId := 0
	var amount := 0.0

	func _init(id: int, value: float) -> void:
		super()
		name = "item_%d" % id
		syncAllChild(Res.GEndGameItem)
		itemId = id
		amount = value
		var img: TextureRect = ui("imageItem")
		var tex := ResMgr.getFrame(ItemUtils.getItemImage(id))
		if tex:
			img.texture = tex
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			var bg: Control = ui("imageBackground")
			var ts := tex.get_size()
			var f := minf(bg.size.x * 0.7 / ts.x, bg.size.y * 0.7 / ts.y)
			var c := img.position + img.size * 0.5
			img.size = ts
			img.pivot_offset = ts * 0.5
			img.position = c - ts * 0.5
			img.scale = Vector2.ONE * f
		(ui("textAmount") as Label).text = MeowUtils.formatNumber(value, 5, true)



## createListAchievementFinished: the achievement icons (only the icon), 5 a row of 80 px
func createListAchievementFinished(list: Array) -> void:
	var icons := []
	for info in list:
		var a := AchieveItem.new(info)
		a.onlyIcon()
		icons.append(a)
	addIconsToLayout(icons, _layoutAchievement, 5, 80, 80, 10)
	addAnimShow(icons)


func getAchievementItems() -> Array:
	return _layoutAchievement.get_children().filter(func(c): return c is AchieveItem) if is_instance_valid(_layoutAchievement) else []


## GREG_AchieveItem (layout Res.AchievementFinished): an achievement icon in its frame (quest icons fill it, the others
## keep a 10 px margin) and its accumulated amount
class AchieveItem extends BaseNode:
	var _bg: Control
	var _img: TextureRect

	func _init(info: Dictionary = {}) -> void:
		super()
		name = "achievement"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		syncAllChild(Res.AchievementFinished)
		_bg = ui("_imgBgAchieve")
		_img = ui("_imgAchieve")
		(ui("_labelDescription") as Label).text = MeowUtils.formatNumber(float(info.get("description", 0)), 4, true)
		var icon := str(info.get("icon", ""))
		var tex := ResMgr.getFrame(icon)
		if tex:
			var margin := 0.0 if icon.begins_with("quest_") else 10.0
			var k := minf((_bg.size.x - margin) / tex.get_size().x, (_bg.size.y - margin) / tex.get_size().y)
			_img.texture = tex
			_img.set_anchors_preset(Control.PRESET_TOP_LEFT)  # placed by hand (the bottom anchor resolves in the tree)
			_img.size = tex.get_size() * k
			_img.position = _bg.size * 0.5 - _img.size * 0.5

	## onlyIcon: no amount, the frame centred on the origin
	func onlyIcon() -> void:
		(ui("_labelDescription") as CanvasItem).visible = false
		_bg.position = -_bg.size * 0.5
