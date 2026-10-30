## GuiBCChat — ported from src/game/mini-game/menu/baucua/ui/GuiBCChat.js (layout Res.GBCChat)
## Chat panel of Bầu Cua (btnChat toggles it): 15 emoticons, 10 ready-made sentences (bc_default_chat_*), a text field
## (bad words filtered), titles tab (my personal record medals; a tap shows one at my seat).
## Subclasses (Lật Cá) override _sendChat / _resetIdle / _defaultChatPrefix / _giftName / _sendShowTitle.
## Node = Cocos widget (zero size).
class_name GuiBCChat
extends BaseNode

const TYPE := {EMO = 1, TEXT = 2, TITLE = 3}  # GuiChat.TYPE
const DEFAULT_CHATS_PREFIX := "bc_default_chat_"
const EMO_WIDTH := 85.0
const EMO_HEIGHT := 80.0
const NUM_COL := 5
const NUM_EMO := 15
const TEXT_WIDTH := 210.0
const TEXT_HEIGHT := 60.0
const TEXT_NUM_COL := 2
const NUM_TEXT := 10
const DARK := Color8(156, 156, 156)
const TITLE_DX := 120.0
const TITLE_DY := 170.0  # JS 140: a gold medal + ribbon is ~145 tall, the dragon / jellyfish icons rise ~25 over it
const TITLE_PAD := 10.0
const TITLE_NUM_COL := 4

var type: int = TYPE.EMO
var chatHistoryData: Array = []
var fieldChatText: LineEdit = null
var listEmo: Control = null
var listText: Control = null
var _gridView: Control = null


func _init() -> void:
	super()
	syncAllChild(_layout())
	_initFieldChatText()
	_initMapEmotion()
	_initMapText()
	clearChatHistory()
	_localize()
	var bg: Control = ui("imageBg")
	bg.mouse_filter = Control.MOUSE_FILTER_STOP  # setTouchEnabled + swallow


## @override: layout of the panel
func _layout() -> String:
	return Res.GBCChat


## @override: XxxModule.sendXxxChatRequest(content, isEmo)
func _sendChat(content: String, isEmo: bool) -> void:
	BCModule.getInstance().sendMG2ChatRequest(content, isEmo)


## @override: XxxModule.getData().resetIdelTime()
func _resetIdle() -> void:
	BCModule.getInstance().getData().resetIdelTime()


## @override: sentence 8 has "@item@" = gift name of the mode
func _giftName() -> String:
	return BCUtils.getGiftNameByMode(DataBCModule.getInstance().getMode())


## @override: XxxModule.sendXxxShowTitleRequest(id, level, true)
func _sendShowTitle(id: int, level: int) -> void:
	BCModule.getInstance().sendMG2ShowTitleRequest(id, level, true)


func _defaultChatPrefix() -> String:
	return DEFAULT_CHATS_PREFIX


## Cocos point in imageBg (y up) -> Godot local
func _bg(p: Vector2) -> Vector2:
	var bg: Control = ui("imageBg")
	return Vector2(p.x, bg.size.y - p.y)


## 320 x 60 edit box at (imageBgChatText.x + 20, y)
func _initFieldChatText() -> void:
	var box: Control = ui("imageBgChatText")
	fieldChatText = LineEdit.new()
	fieldChatText.name = "fieldChatText"
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "focus", "read_only"]:
		fieldChatText.add_theme_stylebox_override(s, empty)
	fieldChatText.add_theme_font_override("font", Utility.getDefaultFont())
	fieldChatText.add_theme_font_size_override("font_size", 25 if GC.DEFAULT_LANGUAGE == LangsConfig.RU else 32)
	fieldChatText.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(fieldChatText)
	fieldChatText.set_anchors_preset(Control.PRESET_CENTER)
	fieldChatText.offset_left = -160 + 20
	fieldChatText.offset_right = 160 + 20
	fieldChatText.offset_top = -30
	fieldChatText.offset_bottom = 30
	fieldChatText.focus_exited.connect(func(): fieldChatText.text = BadWordConfig.filterBadWord(fieldChatText.text))
	fieldChatText.text_submitted.connect(func(_t):
		doChatText()
		setChatPanelVisible(false))


## emo_15 .. emo_1 in 5 columns from the bottom row up, 75 px wide
func _initMapEmotion() -> void:
	var bg: Control = ui("imageBg")
	listEmo = Control.new()
	listEmo.name = "listEmo"
	listEmo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(listEmo)
	var origin := Vector2(bg.size.x - EMO_WIDTH * NUM_COL, (bg.size.y - EMO_HEIGHT * floorf(NUM_EMO / float(NUM_COL))) / 2 - 30)
	for i in NUM_EMO:
		var tag := NUM_EMO - i
		var tex := ResMgr.getFrame(RoomUtil.EMO_NAME + str(tag) + ".png")
		if tex == null:
			continue
		var emo := TextureButton.new()
		emo.name = "emo_%d" % tag
		emo.texture_normal = tex
		emo.ignore_texture_size = true
		emo.stretch_mode = TextureButton.STRETCH_SCALE
		emo.focus_mode = Control.FOCUS_NONE
		emo.size = tex.get_size()
		emo.pivot_offset = emo.size * 0.5
		var s := 75 / emo.size.x
		emo.scale = Vector2.ONE * s
		emo.position = _bg(origin + Vector2(EMO_WIDTH * (i % NUM_COL), EMO_HEIGHT * (i / NUM_COL))) - emo.pivot_offset
		emo.button_down.connect(func(): emo.scale = Vector2.ONE * (85 / emo.size.x))
		emo.button_up.connect(func(): emo.scale = Vector2.ONE * s)
		emo.pressed.connect(func():
			_sendChat(RoomUtil.EMO_NAME + str(tag) + ".png", true)
			setChatPanelVisible(false))
		listEmo.add_child(emo)


## 10 sentences in 2 columns (200 x 45 slots), font fitted to 97 % of the slot
func _initMapText() -> void:
	var bg: Control = ui("imageBg")
	listText = Control.new()
	listText.name = "listText"
	listText.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(listText)
	var origin := Vector2(bg.size.x - TEXT_WIDTH * TEXT_NUM_COL + 65,
		(bg.size.y - TEXT_HEIGHT * floorf(NUM_TEXT / float(TEXT_NUM_COL))) / 2 - 45)
	for i in NUM_TEXT:
		var n := NUM_TEXT - i
		var sentence := Localization.text(_defaultChatPrefix() + str(n))
		if n == 8:
			sentence = sentence.replace("@item@", _giftName())
		var slot := _createTextSlot(sentence, Vector2(200, 45))
		slot.position = _bg(origin + Vector2(TEXT_WIDTH * (i % TEXT_NUM_COL), TEXT_HEIGHT * (i / TEXT_NUM_COL))) - slot.pivot_offset
		slot.pressed.connect(func():
			_sendChat(sentence, false)
			setChatPanelVisible(false))
		listText.add_child(slot)


static func _createTextSlot(text: String, sz: Vector2) -> Button:
	var b := Button.new()
	b.name = "slot"
	b.flat = true
	b.size = sz
	b.pivot_offset = sz * 0.5
	b.focus_mode = Control.FOCUS_NONE
	var bg := NinePatchRect.new()
	bg.texture = ResMgr.getFrame("common_toast_bg.png")
	if bg.texture:
		var ts := bg.texture.get_size()
		bg.patch_margin_left = int(ts.x / 3)
		bg.patch_margin_right = int(ts.x / 3)
		bg.patch_margin_top = int(ts.y / 3)
		bg.patch_margin_bottom = int(ts.y / 3)
	bg.size = sz
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	var lb := Label.new()
	lb.text = text
	var ls := LabelSettings.new()
	ls.font = Utility.getDefaultFont()
	ls.font_size = 20
	lb.label_settings = ls
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lb)
	lb.reset_size()
	if lb.size.x > sz.x * 0.97:
		ls.font_size = maxi(8, floori(20 * sz.x * 0.97 / lb.size.x))
		lb.reset_size()
	lb.position = (sz - lb.size) * 0.5
	b.button_down.connect(func(): b.scale = Vector2.ONE * 1.1)
	b.button_up.connect(func(): b.scale = Vector2.ONE)
	return b


func showChatType(t: int) -> void:
	type = t
	var emo: Control = ui("btnEmo")
	var txt: Control = ui("btnTextC")
	var rec: Control = ui("btnPersonalRecord")
	listEmo.visible = t == TYPE.EMO
	listText.visible = t == TYPE.TEXT
	showTitle(t == TYPE.TITLE)
	emo.modulate = Color.WHITE if t == TYPE.EMO else DARK
	txt.modulate = Color.WHITE if t == TYPE.TEXT else DARK
	rec.modulate = Color.WHITE if t == TYPE.TITLE else DARK


## the titles tab: my personal record medals, "no title" without any; a tap shows it at my seat
func showTitle(v: bool) -> void:
	_gridView = showTitleGrid(v, ui("scrollViewTitle"), ui("labelNoTitle"), _gridView, func(id: int, level: int):
		setChatPanelVisible(false)
		_sendShowTitle(id, level))


## showTitle of the mini-game chats (BingoChatUI too): the grid is built on the first show and again after a new
## record (PersonalRecordData.isUpdated); returns the grid
static func showTitleGrid(v: bool, sv: ScrollContainer, labelNoTitle: Control, gridView: Control,
		onTouched: Callable) -> Control:
	if not v:
		labelNoTitle.visible = false
		sv.visible = false
		return gridView
	var data := PersonalRecordData.getInstance()
	var empty := data.getListUserMilestones().is_empty()
	labelNoTitle.visible = empty
	sv.visible = not empty
	if data.isUpdated() or gridView == null:
		gridView = _initMapPersonalRecord(sv, onTouched)
		data.setUpdated(false)
	return gridView


## initMapPersonalRecord (also the room GuiChat, dx 115): 4 medals a row in a ScrollList inside the layout's
## ScrollContainer (native scroll off: it drags only on a touch screen and the medals swallowed the press), rows from
## the top; null without any title. The JS rows (140 apart, gridHeight = nRow * dx) overlapped and cut the 2nd row
static func _initMapPersonalRecord(sv: ScrollContainer, onTouched: Callable, dx := TITLE_DX) -> Control:
	var list := sv.get_node_or_null("_listTitle") as ScrollList
	if list == null:
		sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list = ScrollList.new()
		list.name = "_listTitle"
		list.size = sv.size
		list.custom_minimum_size = sv.size  # (the ScrollContainer sizes its children)
		sv.add_child(list)
	list.clear_items()
	var milestones := PersonalRecordData.getInstance().getListUserMilestones()
	if milestones.is_empty():
		return null
	var nRow := ceili(milestones.size() / float(TITLE_NUM_COL))
	var grid := Control.new()
	grid.name = "_gridView"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var innerH := maxf(nRow * TITLE_DY + TITLE_PAD * 2, sv.size.y)
	grid.size = Vector2(sv.size.x, innerH)
	var top := TITLE_PAD + TITLE_DY * 0.5
	var cx := sv.size.x * 0.5
	for i in milestones.size():
		var m = milestones[i]
		var id: int = m.getID()
		var level: int = m.getLevel()
		var icon := PersonalRecordIcon.create()
		icon.name = "icon"
		icon.setInfo(id, level, -1, m.getCurrentAccumulate())
		icon.setScaleFactor(0.62 if PersonalRecordUtils.getMedalLevel(level) == PersonalRecordUtils.MEDAL_BRONZE else 0.67)
		icon.setTouchedFunction(func(): onTouched.call(id, level))
		var r := i / TITLE_NUM_COL
		var c := i % TITLE_NUM_COL
		var rowN := mini(TITLE_NUM_COL, milestones.size() - r * TITLE_NUM_COL)
		icon.position = Vector2(cx + (c - (rowN - 1) / 2.0) * dx, top + r * TITLE_DY)
		grid.add_child(icon)
	list.add_item(grid)
	list.scroll_enabled = innerH > sv.size.y
	return grid


func updateChatHistoryData(userName: String, text: String) -> void:
	chatHistoryData.append(userName + ": " + text)
	if chatHistoryData.size() > 12:
		chatHistoryData.pop_front()


func clearChatHistory() -> void:
	chatHistoryData = []


func doChatText() -> void:
	var text := BadWordConfig.filterBadWord(fieldChatText.text)
	if text == "":
		return
	_sendChat(text, false)


func onTouchEndEvent(sender: Control) -> void:
	_resetIdle()
	if sender == ui("btnChatText"):
		doChatText()
		setChatPanelVisible(false)
	elif sender == ui("btnTextC"):
		showChatType(TYPE.TEXT)
	elif sender == ui("btnEmo"):
		showChatType(TYPE.EMO)
	elif sender == ui("btnPersonalRecord"):
		showChatType(TYPE.TITLE)


func _localize() -> void:
	fieldChatText.placeholder_text = Localization.text("touch_to_input")
	(ui("labelTextC") as Label).text = Localization.text("text_chat")
	(ui("labelEmo") as Label).text = Localization.text("text_emo")
	(ui("labelPersonalRecord") as Label).text = Localization.text("txt_personal_record")
	(ui("labelNoTitle") as Label).text = Localization.text("txt_no_any_title")


func setChatPanelVisible(v: bool) -> void:
	var bg: Control = ui("imageBg")
	if v == bg.visible:
		return
	bg.visible = v
	showChatType(type)
	fieldChatText.text = ""


func isChatPanelVisible() -> bool:
	return (ui("imageBg") as Control).visible
