## GuildNewsPopup — ported from src/game/guild/view/guild-news/GuildNewsPopup.js
## The guild messages screen: one list (time order) of chats (text / emo), member notifies, daily gift requests (help,
## quick help all), league result messages and the daily news (top members, rank change, inactive members);
## request / claim my daily gift, the chat bar (edit box + emo panel) with the chat cooldown, the chat polling
## (GuildManager.TIME_TO_UPDATE_CHAT, slower while the chat is quiet). Registered as the manager's news popup while open.
## The list is a ScrollList in _listView (slots sized like the rows, rows centred in them).
class_name GuildNewsPopup
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
const POPUP_NAME := "GuildNewsPopup"
const CHAT_FONT_COLOR := Color("#D6AF95")

var _chatEditBox: LineEdit = null
var _chatBoxDelegate: GuildChatBoxDelegate = null
var _panelChatEmo: GuildChatEmoPanel = null
var _scrollList: ScrollList = null
var _pointTween: Tween = null

var _messageWidgets: Array = []  # GuildMessageMilestone
var _messageSlots: Array = []  # the ScrollList items (same order)
var _messagesInfo: Array = []  # GuildMessage
var _chats: Array = []
var _notifies: Array = []
var _leagueNotifies: Array = []
var _requests: Array = []
var _guildNotifications: Array = []  # GuildNotificationData
var _info: GuildData = null
var _pool: Dictionary = {}  # info instance id -> [widget, slot] kept from the last list for the rebuild
var _endTime := 0.0
var _endTimeCooldownChat := 0.0

# layout nodes
var _layoutPopup: Control
var _imgPopup: Control
var _txtTitle: Label
var _btnBack: BaseButton
var _listView: Control
var _btnScrollToBottom: BaseButton
var _layoutRequest: Control
var _btnQuickHelp: BaseButton
var _btnRequestGift: BaseButton
var _txtRequestGift: Label
var _imgReddot: Control
var _btnClaimGift: BaseButton
var _layoutChat: Control
var _layoutChatBar: Control
var _txtTouchToChat: Label
var _btnChatEmo: BaseButton
var _pnlChatTextSize: Control
var _btnSendChat: BaseButton
var _btnChat: BaseButton
var _txtCooldownChat: Label


## GuildNewsPopup.showPopup(parent): PopupManager.showLayerClass(GuildNewsPopup, "GuildNewsPopup", true, parent)
static func showPopup(parent: Node = null) -> GuildNewsPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var existing := parent.get_node_or_null(POPUP_NAME)
	if is_instance_valid(existing):
		return existing as GuildNewsPopup
	var popup := GuildNewsPopup.new()
	popup.name = POPUP_NAME
	popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildNewsPopup)
	_bindNodes()
	_initPopup()
	_initUI()
	_layout()
	_localize()


func _bindNodes() -> void:
	_layoutPopup = ui("_layoutPopup")
	_imgPopup = ui("_imgPopup")
	_txtTitle = ui("_txtTitle")
	_btnBack = ui("_btnBack")
	_listView = ui("_listView")
	_btnScrollToBottom = ui("_btnScrollToBottom")
	_layoutRequest = ui("_layoutRequest")
	_btnQuickHelp = ui("_btnQuickHelp")
	_btnRequestGift = ui("_btnRequestGift")
	_txtRequestGift = ui("_txtRequestGift")
	_imgReddot = ui("_imgReddot")
	_btnClaimGift = ui("_btnClaimGift")
	_layoutChat = ui("_layoutChat")
	_layoutChatBar = ui("_layoutChatBar")
	_txtTouchToChat = ui("_txtTouchToChat")
	_btnChatEmo = ui("_btnChatEmo")
	_pnlChatTextSize = ui("_pnlChatTextSize")
	_btnSendChat = ui("_btnSendChat")
	_btnChat = ui("_btnChat")
	_txtCooldownChat = ui("_txtCooldownChat")


func ovr_rootNode() -> Control:
	return _layoutPopup


func _initUI() -> void:
	# hidden in the csd, shown by the _ccs layout code the game runs
	_layoutChat.visible = true
	_initListView()
	_initChatBox()
	_initData()
	_initEvents()
	_initState()


func _initListView() -> void:
	_scrollList = ScrollList.new()
	_scrollList.separation = 0
	_scrollList.item_align = ScrollList.ItemAlign.CENTER
	_listView.add_child(_scrollList)
	_scrollList.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# listView.addEventListener (scrolling): hide the "scroll to bottom" arrow
	_scrollList.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or e is InputEventScreenDrag \
				or (e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]):
			_btnScrollToBottom.visible = false)


## the edit box over _pnlChatTextSize (the "touch to chat" hint shows while it is not edited)
func _initChatBox() -> void:
	_chatBoxDelegate = GuildChatBoxDelegate.create()
	_chatBoxDelegate.setDelegate(self)
	_chatEditBox = LineEdit.new()
	_chatEditBox.name = "_chatEditBox"
	_chatEditBox.max_length = C.MAX_CHAT_LENGTH - 1
	_chatEditBox.placeholder_text = ""
	_chatEditBox.flat = true
	_chatEditBox.context_menu_enabled = false
	_chatEditBox.caret_blink = true
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "focus", "read_only"]:
		_chatEditBox.add_theme_stylebox_override(s, empty)
	_chatEditBox.add_theme_font_override("font", Utility.getDefaultFont())
	_chatEditBox.add_theme_font_size_override("font_size", 24)
	_chatEditBox.add_theme_color_override("font_color", CHAT_FONT_COLOR)
	_chatEditBox.add_theme_color_override("font_placeholder_color", CHAT_FONT_COLOR)
	_chatEditBox.add_theme_color_override("caret_color", CHAT_FONT_COLOR)
	_pnlChatTextSize.add_child(_chatEditBox)
	_chatEditBox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chatEditBox.focus_entered.connect(func(): _chatBoxDelegate.editBoxEditingDidBegin(_chatEditBox))
	_chatEditBox.focus_exited.connect(func(): _chatBoxDelegate.editBoxEditingDidEnd(_chatEditBox))
	_chatEditBox.text_submitted.connect(func(_t: String): _submitChat())
	_txtCooldownChat.z_index = 2


## keyboard "done" (or the send button): JS editBoxReturn, the editing ends
func _submitChat() -> void:
	_chatBoxDelegate.editBoxReturn(_chatEditBox)
	if is_instance_valid(_chatEditBox):
		_chatEditBox.release_focus()


func getTxtTouchToChat() -> Label:
	return _txtTouchToChat


func getChatEditBox() -> LineEdit:
	return _chatEditBox


func _initEvents() -> void:
	# _btnBack: PopupBehavior (_layoutClose) -> _onBtnCloseClicked
	_btnChat.pressed.connect(_onBtnChatClicked)
	_btnChatEmo.pressed.connect(_onBtnChatEmoClicked)
	_btnScrollToBottom.pressed.connect(_onBtnScrollToBottomClicked)
	_btnClaimGift.pressed.connect(_onBtnClaimRequestClicked)
	_btnRequestGift.pressed.connect(_onBtnRequestGiftClicked)
	_btnQuickHelp.pressed.connect(_onBtnQuickHelpClicked)
	_btnSendChat.pressed.connect(_submitChat)


## the list from 230 px under the top to 150 px above the bottom
func _layout() -> void:
	_listView.anchor_top = 0
	_listView.anchor_bottom = 1
	_listView.offset_top = 230
	_listView.offset_bottom = -150


func _localize() -> void:
	_txtTitle.text = Localization.text("txt_guild_lobby_request_button")


func _initData() -> void:
	_messageWidgets = []
	_messageSlots = []
	_messagesInfo = []
	_chats = []
	_notifies = []
	_leagueNotifies = []
	_requests = []
	_guildNotifications = []


func _initState() -> void:
	_listView.modulate.a = 0.0
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, true, true)
	_setLayoutChatBarVisible(false)


## ActionUtils.pointVertical(_btnScrollToBottom, 0.3, 10): up 10 px and back, forever
func _startPointArrow() -> void:
	if _pointTween:
		_pointTween.kill()
	var y := _btnScrollToBottom.position.y
	_pointTween = _btnScrollToBottom.create_tween().set_loops()
	_pointTween.tween_property(_btnScrollToBottom, "position:y", y - 10, 0.3)
	_pointTween.tween_property(_btnScrollToBottom, "position:y", y, 0.3)


func _setLayoutChatBarVisible(isVisible: bool, _hasAnim: bool = false) -> void:
	_layoutChatBar.visible = isVisible
	_layoutRequest.visible = not isVisible


func _onBtnScrollToBottomClicked() -> void:
	if is_instance_valid(_scrollList):
		_scrollList.scroll_to(_scrollList._max_scroll, 0.1)
	_btnScrollToBottom.visible = false


func _onBtnChatClicked() -> void:
	_setLayoutChatBarVisible(not _layoutChatBar.visible)


func _onBtnChatEmoClicked() -> void:
	if _panelChatEmo == null or not is_instance_valid(_panelChatEmo):
		_panelChatEmo = GuildChatEmoPanel.create()
		add_child(_panelChatEmo)
		_panelChatEmo.show_popup()


func _onBtnRequestGiftClicked() -> void:
	GuildNetworkHandler.getInstance().sendRequestDailyGiftRequest()


func _onBtnClaimRequestClicked() -> void:
	GuildNetworkHandler.getInstance().sendClaimDailyRequestGift()


## help every request I can help, 0.1 s apart
func _onBtnQuickHelpClicked() -> void:
	var dt := 0.1
	var ids := getRequestCanHelpIds()
	for index in ids.size():
		var id: String = ids[index]
		if index == 0:
			GuildNetworkHandler.getInstance().sendHelpDailyGiftRequest(id)
		else:
			get_tree().create_timer(dt * index).timeout.connect(func():
				if is_instance_valid(self):
					GuildNetworkHandler.getInstance().sendHelpDailyGiftRequest(id))
	# ActionUtils.fadeOut(_btnQuickHelp, 0.3)
	_btnQuickHelp.create_tween().tween_property(_btnQuickHelp, "modulate:a", 0.0, 0.3)
	GuildManager.notifyBot(Localization.text("txt_help_successfully"))


func updateRequestGift() -> void:
	_syncRequestGift()


func _syncRequestGift() -> void:
	var module := GuildManager.getInstance()
	var commonInfo := module.getGuildCommonInfo()
	var isRequested := commonInfo.isRequestedGift() if commonInfo else false
	setBtnRequestEnabled(not isRequested)
	setBtnClaimEnable(module.checkAndRequestClaimGift())
	if isRequested:
		coolDownRequestGift()


func setBtnClaimEnable(enable: bool) -> void:
	_btnClaimGift.visible = enable
	_btnRequestGift.visible = not enable


func setBtnRequestEnabled(enable: bool) -> void:
	_imgReddot.visible = enable
	_btnRequestGift.disabled = not enable
	LabelStyle.setTextColor(_txtRequestGift, Color("#32541F") if enable else Color("#474747"))
	LabelStyle.enableShadow(_txtRequestGift, Color("#A1D45E") if enable else Color("#FFFFFF"), Vector2(1, -1))


## the next request is possible at the end of the (server) day
func coolDownRequestGift() -> void:
	var serverTime := SystemModule.getInstance().getTimeServer() / 1000.0
	var timeZoneOffset := -float(Time.get_time_zone_from_system()["bias"]) * 60  # JS getTimezoneOffset() * 60
	var remainTime := 86400 - fmod(serverTime, 86400.0) + timeZoneOffset
	if remainTime < 0:
		remainTime = 86400 + remainTime
	_endTime = TimeUtil.now() + remainTime + 10
	GuildMessageMilestone.unscheduleOn(self, "cooldownRequestGift")
	runCooldownRequestGift()
	GuildMessageMilestone.scheduleOn(self, "cooldownRequestGift", runCooldownRequestGift, 0.5)


func runCooldownRequestGift() -> void:
	var remainTime := _endTime - TimeUtil.now()
	if remainTime > 0:
		_txtRequestGift.text = TimeUtil.formatCountdownTime(remainTime)
	else:
		GuildMessageMilestone.unscheduleOn(self, "cooldownRequestGift")
		setBtnRequestEnabled(true)
		_txtRequestGift.text = Localization.text("txt_request")


func onUserHelp(messageId: String, userId: int, haveToRemoveUI: bool) -> void:
	for message in _messageWidgets:
		if is_instance_valid(message) and message.getMessageID() == messageId:
			message.addHelper(userId)
			break
	if haveToRemoveUI:
		removeMessage(messageId)


func setMessageInfo(info: GuildData) -> void:
	if info == null:
		return
	var guildId := info.getGuildID()
	_requests = info.getRequests()
	_chats = info.getChats()
	_notifies = info.getNotifies()
	_leagueNotifies = info.getGuildLeagueNotifies()
	_guildNotifications = info.getNotifications()
	var net := GuildNetworkHandler.getInstance()
	net.sendGetChatsRequest(guildId, info.getLastTimeChat())
	net.sendGetNotifiesRequest(guildId, info.getLastTimeNotify())
	net.sendGetLeagueNotifiesRequest(guildId, info.getLastTimeGuildLeagueNotify())
	net.sendGetRequestsRequest(guildId, info.getLastTimeRequest())
	updateMessages()


func updateMessages() -> void:
	updateMessageInfo()
	_setMessageMilestone(_messagesInfo)
	updateBtnQuickHelp()


func updateChats(chats: Array) -> void:
	_chats = chats
	updateMessageInfo()


func updateRequests(requests: Array) -> void:
	_requests = requests
	updateMessageInfo()
	updateBtnQuickHelp()


func updateNotifies(notifies: Array) -> void:
	_notifies = notifies
	updateMessageInfo()


func updateLeagueNotifies(notifies: Array) -> void:
	_leagueNotifies = notifies
	updateMessageInfo()


func updateMessageInfo() -> void:
	_messagesInfo = []
	_messagesInfo.append_array(_chats)
	_messagesInfo.append_array(_notifies)
	_messagesInfo.append_array(_requests)
	_messagesInfo.append_array(_leagueNotifies)
	if _guildNotifications:
		for n in _guildNotifications:
			if n:
				_messagesInfo.append_array(n.createGuildMessages())
	# stable sort by time (JS Array.sort is stable: same-time news keep their order)
	var indexed := []
	for i in _messagesInfo.size():
		indexed.append([_messagesInfo[i], i])
	indexed.sort_custom(func(a, b):
		var ta: float = a[0].getTime()
		var tb: float = b[0].getTime()
		return ta < tb if ta != tb else a[1] < b[1])
	_messagesInfo = indexed.map(func(e): return e[0])


## gifts: ItemGiftData — "+amount" items over the claim button
func onClaimRewards(gifts: Array) -> void:
	var dt := 0.2
	var parent := _btnClaimGift.get_parent()
	var pos := Vector2(UIUtils.getCocosX(_btnClaimGift), UIUtils.getCocosY(_btnClaimGift))
	for i in gifts.size():
		var item = gifts[i]
		GameUtils.animEarnItem(item.getID(), item.getAmount(), parent, pos, dt * i)
	setBtnClaimEnable(false)


func getRequestCanHelpIds() -> Array:
	var ids := []
	for request in _requests:
		if request and request.canHelp():
			ids.append(request.getMessageID())
	return ids


func updateBtnQuickHelp() -> void:
	_btnQuickHelp.visible = getRequestCanHelpIds().size() >= 1


func _setMessageMilestone(messages: Array) -> void:
	putObjectsIntoPool()
	_messageWidgets = []
	_messageSlots = []
	_scrollList.clear_items()
	showListView()
	for info in messages:
		_addMilestone(info)
	_freePool()
	GuildMessageMilestone.scheduleOn(self, "scrollToBottom", scrollToBottom, 0.1, true)


func _addMilestone(info) -> void:
	if info == null:
		return
	var key: int = info.get_instance_id()
	if _pool.has(key):
		# the same message as in the last list: its row is reused (JS pools the rows)
		var kept: Array = _pool[key]
		_pool.erase(key)
		var w: GuildMessageMilestone = kept[0]
		w.modulate.a = 1.0
		w.updateTime()
		_scrollList.add_item(kept[1])
		_messageWidgets.append(w)
		_messageSlots.append(kept[1])
		return
	var message := GuildMessageMilestone.create(info.getType(), info.getUserID())
	message.setInfo(info)
	var size := message.getMilestoneSize()
	# UIUtils.createMileStoneSlot(size): the row centred in a slot of its size
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.size = size
	slot.custom_minimum_size = size
	message.position = size * 0.5
	slot.add_child(message)
	_scrollList.add_item(slot)
	_messageWidgets.append(message)
	_messageSlots.append(slot)


func showListView() -> void:
	_listView.modulate.a = 0.0
	_listView.create_tween().tween_property(_listView, "modulate:a", 1.0, 0.3)


## jumpToBottom (after the deferred relayout of the list)
func scrollToBottom() -> void:
	if is_instance_valid(_scrollList):
		_scrollList._relayout()
		_scrollList.scroll_to_bottom()


func addMessage(message) -> void:
	if message == null:
		return
	_addMilestone(message)
	checkAndScrollToBottom()
	if _messageWidgets.size() > C.MAX_MESSAGE_DISPLAY:
		updateMessages()


## at the bottom (10 px): follow the new message; else show the "scroll to bottom" arrow
func checkAndScrollToBottom() -> void:
	var atBottom := _scrollList._max_scroll - _scrollList._scroll_offset <= 10
	if atBottom:
		get_tree().create_timer(0.1).timeout.connect(func():
			if is_instance_valid(_scrollList):
				_scrollList._relayout()
				_scrollList.scroll_to(_scrollList._max_scroll, 0.1))
	else:
		_btnScrollToBottom.visible = true


func appendMessages(messages: Array) -> void:
	for m in messages:
		addMessage(m)


func _syncData() -> void:
	_info = GuildManager.getInstance().getMyGuildInfo()
	setMessageInfo(_info)


## the next chat poll in TIME_TO_UPDATE_CHAT seconds (onUpdateChatResponse schedules the one after)
func scheduleUpdateChat() -> void:
	GuildMessageMilestone.scheduleOn(self, "requestToUpdateChat", requestToUpdateChat, GuildManager.TIME_TO_UPDATE_CHAT, true)


func updateMessageTime() -> void:
	for message in _messageWidgets:
		if is_instance_valid(message):
			message.updateTime()


func requestToUpdateChat() -> void:
	if _info == null:
		return
	var myGuild := GuildManager.getInstance().getGuildInfo(_info.getGuildID())
	if myGuild:
		GuildNetworkHandler.getInstance().sendGuildUpdateChatRequest(myGuild.getGuildID(), myGuild.getLastTimeChat())


func getGuildID() -> int:
	return _info.getGuildID() if _info else -1


func checkCoolDownChat() -> void:
	var now := TimeUtil.now()
	if now < GuildManager.ENABLE_CHAT_TIME:
		startCoolDownChat(GuildManager.ENABLE_CHAT_TIME)


func onMeChat() -> void:
	var endTime := TimeUtil.now() + C.CHAT_COOLDOWN
	GuildManager.ENABLE_CHAT_TIME = endTime
	startCoolDownChat(endTime)


func startCoolDownChat(endTime: float) -> void:
	_txtCooldownChat.visible = true
	_setLayoutChatBarVisible(false)
	_btnChat.disabled = true
	_endTimeCooldownChat = endTime
	updateCooldownChat()
	GuildMessageMilestone.scheduleOn(self, "cooldownChat", updateCooldownChat, 0.5)


func finishCooldownChat() -> void:
	_txtCooldownChat.visible = false
	_btnChat.disabled = false


func updateCooldownChat() -> void:
	var remain := _endTimeCooldownChat - TimeUtil.now()
	if remain > 0:
		_txtCooldownChat.text = str(floori(remain)) + " " + Localization.text("second_text")
	else:
		GuildMessageMilestone.unscheduleOn(self, "cooldownChat")
		finishCooldownChat()


func removeMessage(messageId: String) -> void:
	var index := getMessageIndex(messageId)
	if index < 0:
		return
	var message = _messageWidgets[index]
	var slot = _messageSlots[index]
	var t := create_tween()
	t.tween_interval(0.1)
	t.tween_callback(func():
		if is_instance_valid(message):
			message.runActionDisappear())
	t.tween_interval(0.2)
	t.tween_callback(func():
		var i := _messageWidgets.find(message)
		if i >= 0:
			_messageWidgets.remove_at(i)
			_messageSlots.remove_at(i)
		if is_instance_valid(slot):
			_scrollList.remove_item(slot))


func getMessageIndex(messageId: String) -> int:
	for i in _messageWidgets.size():
		var message = _messageWidgets[i]
		if is_instance_valid(message) and message.getMessageID() == messageId:
			return i
	return -100


## JS puts the rows into pools by type (GuildChatEmoMessagePool ...): here the rows are kept by message, out of
## the list, for the rebuild that follows (a message still listed keeps its row); the rest is freed after it
func putObjectsIntoPool() -> void:
	_freePool()
	if not is_instance_valid(_scrollList):
		return
	var items := _scrollList.get_items()
	for i in _messageWidgets.size():
		var w = _messageWidgets[i]
		var slot = _messageSlots[i]
		if not is_instance_valid(w) or not is_instance_valid(slot) or w.getInfo() == null:
			continue
		items.erase(slot)
		if slot.get_parent():
			slot.get_parent().remove_child(slot)
		_pool[w.getInfo().get_instance_id()] = [w, slot]
	_messageWidgets = []
	_messageSlots = []


func _freePool() -> void:
	for kept in _pool.values():
		if is_instance_valid(kept[1]):
			kept[1].queue_free()
	_pool = {}


## hide(): JS removes the popup at once (no hide animation)
func hide_popup() -> void:
	if not is_inside_tree():
		return
	queue_free()


## onEnter
func _ready() -> void:
	super()
	_startPointArrow.call_deferred()
	_syncData()
	_syncRequestGift()
	checkCoolDownChat()
	scheduleUpdateChat()
	GuildMessageMilestone.scheduleOn(self, "updateMessageTime", updateMessageTime, 30)
	GuildManager.getInstance().setGuildNewsPopup(self)


## onExit
func _exit_tree() -> void:
	_freePool()
	GuildMessageMilestone.unscheduleOn(self, "updateMessageTime")
	GuildMessageMilestone.unscheduleOn(self, "requestToUpdateChat")
	var gm := GuildManager.getInstance()
	if gm.getGuildNewsPopup() == self:
		gm.setGuildNewsPopup(null)
	GuildManager.TIME_TO_UPDATE_CHAT = GuildManager.TIME_TO_UPDATE_CHAT_ORIGINAL


# ──────────────────────── test helpers ────────────────────────

func getMessageWidgets() -> Array:
	return _messageWidgets


func getMessagesInfo() -> Array:
	return _messagesInfo


func getScrollList() -> ScrollList:
	return _scrollList


func getPanelChatEmo() -> GuildChatEmoPanel:
	return _panelChatEmo if is_instance_valid(_panelChatEmo) else null
