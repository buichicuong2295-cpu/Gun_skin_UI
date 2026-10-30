## GuiLatCaWidgets — the Lật Cá versions of the Bầu Cua widgets (same behaviour, other layout / module):
## GuiLatCaTimer.js (wall-clock countdown, shows round + 1), GuiLatCaChat.js ("LatCa_default_chat_", MINIGAME3_CHAT),
## GuiLatCaInteract.js (gold only, name / id outline, VIP frame starts with no url).
class_name GuiLatCaWidgets
extends RefCounted


class BetTimer extends GuiBCTimer:
	var _lastMs := 0

	func _layout() -> String:
		return Res.GLatCaTimer

	func _onTimeData(t: float) -> void:
		LatCaModule.getInstance().updateRemainingBetTimeData(t)

	func _displayTime(t: float) -> int:
		return roundi(t) + 1

	func updateRemainingBetTime(time: float) -> void:
		_lastMs = Time.get_ticks_msec()
		super(time)

	## updateTime uses the wall clock (Date.now) instead of the frame delta
	func _process(_delta: float) -> void:
		if not _running:
			return
		var now := Time.get_ticks_msec()
		var dt := (now - _lastMs) / 1000.0
		_lastMs = now
		super(dt)


class Chat extends GuiBCChat:
	func _layout() -> String:
		return Res.GLatCaChat

	func _sendChat(content: String, isEmo: bool) -> void:
		LatCaModule.getInstance().sendMG3ChatRequest(content, isEmo)

	func _resetIdle() -> void:
		LatCaModule.getInstance().getData().resetIdelTime()

	func _giftName() -> String:
		return DataLatCa.getGiftNameByMode(DataLatCa.getInstance().getMode())

	func _defaultChatPrefix() -> String:
		return "LatCa_default_chat_"

	func _sendShowTitle(id: int, level: int) -> void:
		LatCaModule.getInstance().sendMG3ShowTitleRequest(id, level, true)


class Interact extends GuiBCInteract:
	func _layout(mode: int) -> String:
		return Res.GLatCaInteract if mode == DataLatCa.MODE.GEM else Res.GLatCaInteractGold

	func _module():
		return LatCaModule.getInstance()

	func _sendGift(toId: int) -> void:
		LatCaModule.getInstance().sendMG3GiftRequest(toId, 1)

	func _mode() -> int:
		return DataLatCa.getInstance().getMode()

	func _vipUrl() -> String:
		return ""

	func _localizeExtra() -> void:
		Utility.setOutline(ui("labelName"), Color8(26, 56, 122), 2)
		Utility.setOutline(ui("labelId"), Color8(26, 56, 122), 2)
		var s := Utility._settings(ui("labelAddFriend"))
		s.shadow_color = Color8(164, 148, 148)
		s.shadow_offset = Vector2(0, 1)
		s.shadow_size = 0

	## refresh(): Lật Cá always shows the gold mode
	func refresh() -> void:
		super()
		setMode(DataLatCa.MODE.GOLD)

	## setUserName: Lật Cá does not reset the font size first
	func setUserName(n: String) -> void:
		var l: Label = ui("labelName")
		l.text = n
		MeowUtils.formatName(l, 200)
