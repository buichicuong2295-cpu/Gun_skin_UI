## GuildChatBoxDelegate — ported from src/game/guild/view/guild-message/GuildChatBoxDelegate.js
## The chat edit box's delegate: begin = clear the text and hide the "touch to chat" hint, end = show the hint,
## return = cut to MAX_CHAT_LENGTH - 1, filter bad words, send the chat, start my chat cooldown.
## The edit box is a LineEdit here (text_submitted = editBoxReturn, focus entered / exited = begin / end).
## JS GuildManager.showDisableLayer / hideDisableLayer (a touch blocker while the native keyboard is up) are not
## needed: the LineEdit keeps the focus until a tap elsewhere.
class_name GuildChatBoxDelegate
extends RefCounted

var _delegate = null  # GuildNewsPopup


static func create() -> GuildChatBoxDelegate:
	return GuildChatBoxDelegate.new()


func setDelegate(popup) -> void:
	_delegate = popup


func editBoxReturn(editBox: LineEdit) -> void:
	if _delegate == null or editBox == null:
		return
	var str_ := editBox.text.substr(0, GuildConstants.MAX_CHAT_LENGTH - 1)
	var content := BadWordConfig.filterBadWord(str_)
	if content != "":
		GuildNetworkHandler.getInstance().sendGuildChatRequest(GuildConstants.MESSAGE_TYPE.CHAT_TEXT, content)
		_dispatchEvent()


func _dispatchEvent() -> void:
	var guildNewsPopup = GuildManager.getInstance().getGuildNewsPopup()
	if guildNewsPopup and is_instance_valid(guildNewsPopup):
		guildNewsPopup.onMeChat()


func editBoxEditingDidBegin(editBox: LineEdit) -> void:
	if _delegate == null or editBox == null:
		return
	editBox.text = ""
	var text: Control = _delegate.getTxtTouchToChat()
	if text:
		text.visible = false


func editBoxEditingDidEnd(editBox: LineEdit) -> void:
	if _delegate == null or editBox == null:
		return
	# the edit box was invisible in JS (opacity 0): the text goes so it does not overlap the hint
	editBox.text = ""
	var text: Control = _delegate.getTxtTouchToChat()
	if text:
		text.visible = true
