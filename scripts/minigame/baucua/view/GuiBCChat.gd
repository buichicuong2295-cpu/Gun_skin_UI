## GuiBCChat — ported from src/game/mini-game/menu/baucua/ui/GuiBCChat.js (layout Res.GBCChat)
## Chat panel of Bầu Cua (btnChat toggles it): 15 emoticons, 10 ready-made sentences (bc_default_chat_*), a text field
## (bad words filtered), titles tab ("no title" until personal records are ported).
## Subclasses (Lật Cá / Bingo) override _sendChat / _resetIdle / _defaultChatPrefix / _giftName.
## Node = Cocos widget (zero size).
## TODO(GĐ2): titles tab (PersonalRecordData / PersonalRecordIcon), like the room GuiChat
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

var type: int = TYPE.EMO
var chatHistoryData: Array = []
var fieldChatText: LineEdit = null
var listEmo: Control = null
var listText: Control = null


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


## no personal records yet: "no title" label
func showTitle(v: bool) -> void:
	(ui("labelNoTitle") as Control).visible = v
	(ui("scrollViewTitle") as Control).visible = false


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
