## BingoChatUI — ported from src/game/mini-game/menu/bingo/view/BingoChatUI.js (layout Res.BINGO_GUI_CHAT)
## Chat panel of Bingo: 20 emoticons (23..1 without 16-18), 10 ready-made sentences (Bingo_default_chat_*), a text
## field (bad words filtered), titles tab (my personal record medals; a tap shows one at my seat). Node = Cocos node.
class_name BingoChatUI
extends BaseNode

const TYPE := GuiBCChat.TYPE
const DEFAULT_CHATS_PREFIX := "Bingo_default_chat_"
const EMO_WIDTH := 85.0
const EMO_HEIGHT := 80.0
const NUM_COL := 5
const NUM_EMO := 23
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
var _gridView: Control = null


func _init() -> void:
	super()
	syncAllChild(Res.BINGO_GUI_CHAT)
	_initFieldChatText()
	_initMapEmotion()
	_initMapText()
	clearChatHistory()
	localize()
	(ui("_imgBgr") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _bgr() -> Control:
	return ui("_imgBgr")


## Cocos point in _imgBgr -> Godot local
func _bp(p: Vector2) -> Vector2:
	return Vector2(p.x, _bgr().size.y - p.y)


## 320 x 60 edit box at (_imgBgrChatText.x + 20, y)
func _initFieldChatText() -> void:
	var box: Control = ui("_imgBgrChatText")
	fieldChatText = LineEdit.new()
	fieldChatText.name = "fieldChatText"
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "focus", "read_only"]:
		fieldChatText.add_theme_stylebox_override(st, empty)
	fieldChatText.add_theme_font_override("font", Utility.getDefaultFont())
	fieldChatText.add_theme_font_size_override("font_size", 32)
	fieldChatText.add_theme_color_override("font_color", Color.WHITE)
	fieldChatText.size = Vector2(320, 60)
	_bgr().add_child(fieldChatText)
	fieldChatText.position = box.position + box.pivot_offset + Vector2(20, 0) - fieldChatText.size * 0.5
	fieldChatText.focus_exited.connect(func(): fieldChatText.text = BadWordConfig.filterBadWord(fieldChatText.text))
	fieldChatText.text_submitted.connect(func(_t): onChat())


func _initMapEmotion() -> void:
	var bg := _bgr()
	listEmo = Control.new()
	listEmo.name = "listEmo"
	listEmo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(listEmo)
	var origin := Vector2(bg.size.x - EMO_WIDTH * NUM_COL, (bg.size.y - EMO_HEIGHT * floorf(NUM_EMO / float(NUM_COL))) / 2 - 50)
	var count := 0
	for i in NUM_EMO:
		var tag := NUM_EMO - i
		if tag == 16 or tag == 17 or tag == 18:
			continue
		var fileName := RoomUtil.EMO_NAME + str(tag) + ".png"
		var tex := ResMgr.getFrame(fileName)
		if tex == null:
			count += 1
			continue
		var emo := TextureButton.new()
		emo.name = "emo_%d" % tag
		emo.texture_normal = tex
		emo.ignore_texture_size = true
		emo.stretch_mode = TextureButton.STRETCH_SCALE
		emo.focus_mode = Control.FOCUS_NONE
		emo.size = tex.get_size()
		emo.pivot_offset = emo.size * 0.5
		var mermaid := BingoUtils.isMermaidEmo(fileName)
		var sNormal := 75 / emo.size.x - (0.05 if mermaid else 0.0)
		var sDown := 85 / emo.size.x - (0.05 if mermaid else 0.0)
		emo.scale = Vector2.ONE * sNormal
		emo.position = _bp(origin + Vector2(EMO_WIDTH * (count % NUM_COL), EMO_HEIGHT * (count / NUM_COL))) - emo.pivot_offset
		emo.button_down.connect(func(): emo.scale = Vector2.ONE * sDown)
		emo.button_up.connect(func(): emo.scale = Vector2.ONE * sNormal)
		emo.pressed.connect(func():
			BingoNetworkHandler.getInstance().sendBingoChatRequest(fileName, true)
			setChatPanelVisible(false))
		listEmo.add_child(emo)
		count += 1


func _initMapText() -> void:
	var bg := _bgr()
	listText = Control.new()
	listText.name = "listText"
	listText.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(listText)
	var origin := Vector2(bg.size.x - TEXT_WIDTH * TEXT_NUM_COL + 65,
		(bg.size.y - TEXT_HEIGHT * floorf(NUM_TEXT / float(TEXT_NUM_COL))) / 2 - 45)
	for i in NUM_TEXT:
		var n := NUM_TEXT - i
		var sentence := Localization.text(DEFAULT_CHATS_PREFIX + str(n))
		if n == 8:
			sentence = sentence.replace("@item@", BingoUtils.getTextInteract())
		var slot := GuiBCChat._createTextSlot(sentence, Vector2(200, 45))
		slot.position = _bp(origin + Vector2(TEXT_WIDTH * (i % TEXT_NUM_COL), TEXT_HEIGHT * (i / TEXT_NUM_COL))) - slot.pivot_offset
		slot.pressed.connect(func():
			BingoNetworkHandler.getInstance().sendBingoChatRequest(sentence, false)
			setChatPanelVisible(false))
		listText.add_child(slot)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnEmo"):
		showChatType(TYPE.EMO)
	elif sender == ui("_btnTextC"):
		showChatType(TYPE.TEXT)
	elif sender == ui("_btnPersonalRecord"):
		showChatType(TYPE.TITLE)
	elif sender == ui("_btnChat"):
		onChat()


func showChatType(t: int) -> void:
	type = t
	listEmo.visible = t == TYPE.EMO
	listText.visible = t == TYPE.TEXT
	showTitle(t == TYPE.TITLE)
	(ui("_btnEmo") as Control).modulate = Color.WHITE if t == TYPE.EMO else DARK
	(ui("_btnTextC") as Control).modulate = Color.WHITE if t == TYPE.TEXT else DARK
	(ui("_btnPersonalRecord") as Control).modulate = Color.WHITE if t == TYPE.TITLE else DARK


## the titles tab: my personal record medals, "no title" without any; a tap shows it at my seat
func showTitle(v: bool) -> void:
	_gridView = GuiBCChat.showTitleGrid(v, ui("_scrollViewTitle"), ui("_txtNoTitle"), _gridView, func(id: int, level: int):
		setChatPanelVisible(false)
		BingoNetworkHandler.getInstance().sendBingoShowTitleRequest(id, level, true))


func onChat() -> void:
	doChatText()
	setChatPanelVisible(false)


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
	BingoNetworkHandler.getInstance().sendBingoChatRequest(text, false)


func localize() -> void:
	fieldChatText.placeholder_text = Localization.text("touch_to_input")
	(ui("_labelTextC") as Label).text = Localization.text("text_chat")
	(ui("_labelEmo") as Label).text = Localization.text("text_emo")
	(ui("_labelPersonalRecord") as Label).text = Localization.text("txt_personal_record")
	(ui("_txtNoTitle") as Label).text = Localization.text("txt_no_any_title")


func setChatPanelVisible(v: bool) -> void:
	if v == _bgr().visible:
		return
	_bgr().visible = v
	showChatType(type)
	fieldChatText.text = ""


func isChatPanelVisible() -> bool:
	return _bgr().visible
