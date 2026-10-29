## GuiChat — src/game/room/ui/gui/GuiChat.js (layout Res.GuiChat): the chat board of the room (btnChat toggles it).
## Tabs: 15 emoticons (INGAME_CHAT_EMO), 8 ready-made sentences and a text field (INGAME_CHAT, bad words filtered),
## personal-record titles (INGAME_SHOW_TITLE); the last 11 messages above. Test builds (not live) also have the
## fish cheat tab ("fish;<id>;<percent>" chat, percent from the text field) like the JS.
## The board slides up from below (ActionGame.screenMoveTo).
## TODO(GĐ2): debug fish percent layout
class_name GuiChat
extends BaseNode

const TYPE := {"EMO": 1, "TEXT": 2, "TITLE": 3, "CHEAT_FISH": 4}
const NUM_EMO := 15
const NUM_TEXT := 8
const DARK := Color8(156, 156, 156)

var _imgBg: Control
var _imgFullBgr: Control
var _imgBgChatText: Control
var _imgChatHistory: Control
var _labelHistory: Label
var _btnEmo: BaseButton
var _btnTextC: BaseButton
var _btnPersonalRecord: BaseButton
var _btnChatText: BaseButton
var _scrollViewTitle: Control
var _labelNoTitle: Label
var _fieldChatText: LineEdit
var _listEmo: Control
var _listText: Control
var _listFish: Control = null
var _btnCheatFish: BaseButton = null
var _tabs: Array = []
var _buttons: Array = []
var type: int = TYPE.EMO
var chatHistoryData: Array = []
var _appearY := 0.0


func _init() -> void:
	super()
	name = "GuiChat"
	syncAllChild(Res.GuiChat)
	_imgFullBgr = ui("_imgFullBgr")
	_imgBg = ui("_imgBg")
	_imgBgChatText = ui("_imgBgChatText")
	_imgChatHistory = ui("_imgChatHistory")
	_labelHistory = ui("_labelHistory")
	_btnEmo = ui("_btnEmo")
	_btnTextC = ui("_btnTextC")
	_btnPersonalRecord = ui("_btnPersonalRecord")
	_btnChatText = ui("_btnChatText")
	_scrollViewTitle = ui("_scrollViewTitle")
	_labelNoTitle = ui("_labelNoTitle")
	_imgBg.mouse_filter = Control.MOUSE_FILTER_STOP  # setTouchEnabled + swallow: taps on the board stay here
	(ui("_btnShowChatHistory") as Control).visible = false  # the text field shows the history when focused
	_labelHistory.text = ""
	_buttons = [_btnEmo, _btnTextC, _btnPersonalRecord]
	_initMapText()
	_initMapEmotion()
	_initFieldChatText()
	if not GC.isLive():
		_initCheatFish()
	_localize()
	for chat in RoomModule.getInstance().getChatHistory():
		updateChatHistoryData(chat["userName"], chat["text"])
	_appearY = getRootNode().position.y - 45  # appearPos = ccs.y + 45 (Cocos up)


func _localize() -> void:
	(ui("_labelEmo") as Label).text = Localization.text("text_emo")
	(ui("_labelTextC") as Label).text = Localization.text("text_chat")
	(ui("_labelPersonalRecord") as Label).text = Localization.text("txt_personal_record")
	_labelNoTitle.text = Localization.text("txt_no_any_title")
	_fieldChatText.placeholder_text = Localization.text("touch_to_input")


## Cocos point in _imgBg (y up) -> Godot local
func _bg(p: Vector2) -> Vector2:
	return Vector2(p.x, _imgBg.size.y - p.y)


func _initFieldChatText() -> void:
	_fieldChatText = LineEdit.new()
	_fieldChatText.name = "_fieldChatText"
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "focus", "read_only"]:
		_fieldChatText.add_theme_stylebox_override(s, empty)
	_fieldChatText.add_theme_font_override("font", Utility.getDefaultFont())
	_fieldChatText.add_theme_font_size_override("font_size", 32)
	_fieldChatText.add_theme_color_override("font_color", Color.WHITE)
	# setPosition(_imgBgChatText.x + 10, y): a 320 x 60 field centred 10 px right of the box centre (anchored to the
	# box: the layout anchors are resolved only in the tree)
	_imgBgChatText.add_child(_fieldChatText)
	_fieldChatText.set_anchors_preset(Control.PRESET_CENTER)
	_fieldChatText.offset_left = -160 + 10
	_fieldChatText.offset_right = 160 + 10
	_fieldChatText.offset_top = -30
	_fieldChatText.offset_bottom = 30
	_fieldChatText.focus_entered.connect(func(): showChatHistory(true))
	_fieldChatText.focus_exited.connect(func():
		showChatHistory(false)
		_fieldChatText.text = BadWordConfig.filterBadWord(_fieldChatText.text))
	_fieldChatText.text_submitted.connect(func(_t): _onBtnChatTextClicked())


## 15 emoticons in 5 columns from the bottom row up (emo_15 first), 75 px wide
func _initMapEmotion() -> void:
	var NUM_COL := 5
	var EMO_W := 85.0
	var EMO_H := 80.0
	_listEmo = Control.new()
	_listEmo.name = "_listEmo"
	_listEmo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgBg.add_child(_listEmo)
	_tabs.append(_listEmo)
	var origin := Vector2(_imgBg.size.x - EMO_W * NUM_COL + 29, (_imgBg.size.y - EMO_H * floorf(NUM_EMO / float(NUM_COL))) / 2 - 30)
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
		emo.size = tex.get_size()
		emo.pivot_offset = emo.size * 0.5
		var s := 75 / emo.size.x
		emo.scale = Vector2.ONE * s
		emo.position = _bg(origin + Vector2(EMO_W * (i % NUM_COL), EMO_H * (i / NUM_COL))) - emo.pivot_offset
		emo.button_down.connect(func(): emo.scale = Vector2.ONE * (85 / emo.size.x))
		emo.button_up.connect(func(): emo.scale = Vector2.ONE * s)
		emo.pressed.connect(func(): _onEmoClicked(tag))
		_listEmo.add_child(emo)


func _onEmoClicked(tag: int) -> void:
	RoomModule.getInstance().cmdSendChatEmo(str(tag))
	RoomModule.getInstance().hideGuiChat()


## 8 sentences (text_chat_8 .. 1) in 2 columns, 200 x 45 slots
func _initMapText() -> void:
	var TW := 210.0
	var TH := 60.0
	var NUM_COL := 2
	_listText = Control.new()
	_listText.name = "_listText"
	_listText.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imgBg.add_child(_listText)
	_tabs.append(_listText)
	var origin := Vector2(_imgBg.size.x - TW * NUM_COL + 92, (_imgBg.size.y - TH * floorf(NUM_TEXT / float(NUM_COL))) / 2 - 45)
	for i in NUM_TEXT:
		var txt := Localization.text(RoomUtil.CHAT_TEXT_NAME + str(NUM_TEXT - i))
		var slot := _createTextSlot(txt, Vector2(200, 45))
		slot.position = _bg(origin + Vector2(TW * (i % NUM_COL), TH * (i / NUM_COL))) - slot.pivot_offset
		slot.pressed.connect(func(): _onTextClicked(txt))
		_listText.add_child(slot)


## common_toast_bg 9-slice with the text fitted to 97 % of the width (a Button for the touch)
func _createTextSlot(text: String, sz: Vector2) -> Button:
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
		# Scale9Sprite default insets (a third), scaled down by Cocos when the slot is smaller: here not sliced on that
		# axis (the margins' minimum size grew the fish slots past the board)
		if ts.x / 3 * 2 <= sz.x:
			bg.patch_margin_left = int(ts.x / 3)
			bg.patch_margin_right = int(ts.x / 3)
		if ts.y / 3 * 2 <= sz.y:
			bg.patch_margin_top = int(ts.y / 3)
			bg.patch_margin_bottom = int(ts.y / 3)
	bg.size = sz
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	var lb := Label.new()
	lb.name = "text"
	lb.text = text
	var ls := LabelSettings.new()
	ls.font = Utility.getDefaultFont()
	ls.font_size = 20
	lb.label_settings = ls
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lb)
	lb.reset_size()
	if lb.size.x > sz.x * 0.97:  # meow.utils.getFontSizeToFit
		ls.font_size = maxi(8, floori(20 * sz.x * 0.97 / lb.size.x))
		lb.reset_size()
	lb.position = (sz - lb.size) * 0.5
	b.button_down.connect(func(): b.scale = Vector2.ONE * 1.1)
	b.button_up.connect(func(): b.scale = Vector2.ONE)
	return b


func _onTextClicked(text: String) -> void:
	var percent := "1"
	var input := _fieldChatText.text
	if input != "" and input.is_valid_float():
		percent = input
	RoomModule.getInstance().cmdSendChatText(text.replace("{percent}", percent))
	RoomModule.getInstance().hideGuiChat()


## the fish cheat tab of test builds: 2 extra tab buttons under the board, a 6-column grid of boss icons
func _initCheatFish() -> void:
	_btnCheatFish = _cloneCheatBtn("CHÍT CÁ", Vector2(0.33, -0.1))
	_btnCheatFish.pressed.connect(func(): showChatType(TYPE.CHEAT_FISH))
	_listFish = Control.new()
	_listFish.name = "_listFish"
	_listFish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_listFish.size = Vector2(450, 250)
	_listFish.position = Vector2((_imgBg.size.x - _listFish.size.x) * 0.5, _imgBg.size.y - _listFish.size.y)  # anchor (0.5, 0) at (50 %, 0)
	_imgBg.add_child(_listFish)
	_tabs.append(_listFish)
	var ids := getListFishCheat()
	if ids.is_empty():
		return
	var maxCol := 6
	var nRow := ceili(ids.size() / float(maxCol))
	var margin := 10.0
	var slot := Vector2(_listFish.size.x / maxCol - margin, _listFish.size.y / nRow - margin)
	var center := _listFish.size * 0.5
	for i in ids.size():
		var id: int = ids[i]
		var b := _createTextSlot("", slot)
		b.name = "fish;%d;{percent}" % id
		var tex := ResMgr.getFrame(ItemUtils.getIconLuckyStar(id))
		if tex:
			var img := TextureRect.new()
			img.texture = tex
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.size = slot
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(img)
		var lb := Label.new()
		lb.text = str(id)
		var ls := LabelSettings.new()
		ls.font = Utility.getDefaultFont()
		ls.font_size = 25
		ls.outline_size = 4
		ls.outline_color = Color.BLACK
		lb.label_settings = ls
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(lb)
		lb.reset_size()
		lb.position = Vector2(slot.x * 0.5, slot.y * 0.8) - lb.size * 0.5
		var cmd := str(b.name)
		b.pressed.connect(func(): _onTextClicked(cmd))
		var r := i / maxCol
		var c := i % maxCol
		var rowN := mini(maxCol, ids.size() - r * maxCol)
		b.position = Vector2(center.x + (c - (rowN - 1) / 2.0) * (slot.x + margin),
			center.y + (r - (nRow - 1) / 2.0) * (slot.y + margin)) - b.pivot_offset
		_listFish.add_child(b)


func _cloneCheatBtn(title: String, percent: Vector2) -> BaseButton:
	var btn := _btnEmo.duplicate() as BaseButton
	btn.name = "btn"
	for c in btn.get_children():
		if c is Label:
			c.text = title
	_imgBg.add_child(btn)
	var p := _bg(Vector2(_imgBg.size.x * percent.x, _imgBg.size.y * percent.y))
	btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	btn.size = _btnEmo.size
	btn.position = p - btn.size * 0.5
	_buttons.append(btn)
	return btn


static func getListFishCheat() -> Array:
	var T := RoomConstants.FishType
	if ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.ROOM_DRAGON_PALACE:
		return [T.FISH_GA, T.FISH_TIENCAVANG, T.FISH_CATHANTAI, T.FISH_COC, T.FISH_FOX, T.THUNDER_CAT, T.FESTIVAL_FISH,
			T.PIRANHA, T.PEGASUS_WHITE, T.PEGASUS_SKY, T.PEGASUS_DIVINE, T.METAL_DRAGON, T.WOOD_DRAGON, T.WATER_DRAGON,
			T.FIRE_DRAGON, T.EARTH_DRAGON, T.KING_DRAGON, T.JACKPOT]
	return [T.PEGASUS_WHITE, T.PEGASUS_SKY, T.PEGASUS_DIVINE, T.FISH_GA, T.FISH_TIENCAVANG, T.FISH_CATHANTAI, T.FISH_COC,
		T.FISH_FOX, T.DRAGON, T.JACKPOT, T.THUNDER_CAT, T.FESTIVAL_FISH, T.LION, T.PIRANHA, T.WHEEL_BOSS,
		T.OCTOPUS_MERMAID, T.GOLDEN_CARP, T.ELECTRIC_EEL]


func onTouchEndEvent(sender: Control) -> void:
	match sender:
		_btnEmo:
			showChatType(TYPE.EMO)
		_btnTextC:
			showChatType(TYPE.TEXT)
		_btnPersonalRecord:
			showChatType(TYPE.TITLE)
		_btnChatText:
			_onBtnChatTextClicked()


func _onBtnChatTextClicked() -> void:
	var text := BadWordConfig.filterBadWord(_fieldChatText.text)
	if text == "":
		return
	RoomModule.getInstance().cmdSendChatText(text)
	RoomModule.getInstance().hideGuiChat()


func showChatType(t: int) -> void:
	type = t
	_hideAllTabs()
	for b in _buttons:
		b.modulate = DARK
	match t:
		TYPE.EMO:
			_listEmo.visible = true
			_btnEmo.modulate = Color.WHITE
		TYPE.TEXT:
			_listText.visible = true
			_btnTextC.modulate = Color.WHITE
		TYPE.TITLE:
			showTitle(true)
			_btnPersonalRecord.modulate = Color.WHITE
		TYPE.CHEAT_FISH:
			if _listFish:
				_listFish.visible = true
				_btnCheatFish.modulate = Color.WHITE


## the title tab: my personal record medals (4 a row), "no title" without any; a tap shows it on my seat
func showTitle(v: bool) -> void:
	if not v:
		_labelNoTitle.visible = false
		_scrollViewTitle.visible = false
		return
	var data := PersonalRecordData.getInstance()
	var milestones := data.getListUserMilestones()
	_labelNoTitle.visible = milestones.is_empty()
	_scrollViewTitle.visible = not milestones.is_empty()
	if data.isUpdated() or _gridView == null:
		_initMapPersonalRecord()
		data.setUpdated(false)


var _gridView: Control = null
var _listTitle: ScrollList = null


## the layout's ScrollContainer keeps its node (native scroll off: it drags only on a touch screen and the medals
## swallowed the press); the grid is the one item of a ScrollList inside it
func _initListTitle() -> void:
	var sv := _scrollViewTitle as ScrollContainer
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_listTitle = ScrollList.new()
	_listTitle.name = "_listTitle"
	_listTitle.size = sv.size
	_listTitle.custom_minimum_size = sv.size  # (the ScrollContainer sizes its children)
	sv.add_child(_listTitle)


func _initMapPersonalRecord() -> void:
	var milestones := PersonalRecordData.getInstance().getListUserMilestones()
	if _listTitle == null:
		_initListTitle()
	_listTitle.clear_items()
	_gridView = null
	if milestones.is_empty():
		return
	var dx := 115.0
	var dy := 140.0
	var nCol := 4
	var nRow := ceili(milestones.size() / float(nCol))
	_gridView = Control.new()
	_gridView.name = "_gridView"
	_gridView.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gridView.size = Vector2(_scrollViewTitle.size.x, maxf(nRow * dy, _scrollViewTitle.size.y))
	var cx := _scrollViewTitle.size.x * 0.5
	var top := dy * 0.5 if nRow > 1 else _scrollViewTitle.size.y - 190.0  # one row: gridY = dy * 1.5 - 20 from the bottom
	for i in milestones.size():
		var m = milestones[i]
		var id: int = m.getID()
		var level: int = m.getLevel()
		var icon := PersonalRecordIcon.create()
		icon.name = "icon"
		icon.setInfo(id, level, -1, m.getCurrentAccumulate())
		icon.setScaleFactor(0.62 if PersonalRecordUtils.getMedalLevel(level) == PersonalRecordUtils.MEDAL_BRONZE else 0.67)
		icon.setTouchedFunction(func():
			RoomModule.getInstance().cmdSendShowTitle(id, level, true)
			RoomModule.getInstance().hideGuiChat())
		var r := i / nCol
		var c := i % nCol
		var rowN := mini(nCol, milestones.size() - r * nCol)
		icon.position = Vector2(cx + (c - (rowN - 1) / 2.0) * dx, top + r * dy)
		_gridView.add_child(icon)
	_listTitle.add_item(_gridView)
	_listTitle.scroll_enabled = nRow > 2  # setTouchEnabled(nRow > 2)


func _hideAllTabs() -> void:
	for t in _tabs:
		t.visible = false
	showTitle(false)


func showChatHistory(isShow: bool) -> void:
	_imgChatHistory.visible = isShow and not chatHistoryData.is_empty()


func clearChatHistory() -> void:
	chatHistoryData = []
	_labelHistory.text = ""


func updateChatHistoryData(userName: String, text: String) -> void:
	chatHistoryData.append(MeowUtils.sortenString(userName, 15) + ": " + text)
	if chatHistoryData.size() >= 12:
		chatHistoryData.pop_front()
	var s := ""
	for line in chatHistoryData:
		s += "\n" + line
	_labelHistory.text = s


func isShowing() -> bool:
	return get_parent() != null


func showGui(parent: Node) -> void:
	if parent == null or get_parent():
		return
	parent.add_child(self)
	z_index = RoomScene.Z_CHAT  # getCurrScreen().addChild(this, 102): a RoomLayer child
	_fieldChatText.text = ""
	showChatType(type)
	showChatHistory(true)
	# ActionGame.screenMoveTo(ccs, 0, appearPos): from 3 heights below to 45 px up, easeExponentialOut
	var r := getRootNode()
	r.position.y = 3 * r.size.y
	var t := r.create_tween()
	t.tween_property(r, "position:y", _appearY, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func hideGui() -> void:
	if get_parent():
		get_parent().remove_child(self)
	if RoomScene.instance:
		RoomScene.instance.isShowGuiChat = false
