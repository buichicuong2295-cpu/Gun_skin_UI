## VipUnlockPopup — ported from src/game/vip/view/VipUnlockPopup.js (layout Ccs.VipUnlockPopup)
## After buying a VIP pack: congratulations, the VIP icon, the pack's gifts (grid of 4, VipDailyGiftIcon); close or
## "buy more" fly the gifts to the lobby currency icons, then (buy more) the VIP popup opens again.
## EffectConfetti (z 3) runs on show. TODO(GĐ3): the event popups as delegates for the gifts' destination.
class_name VipUnlockPopup
extends PopupBehavior

var _gifts: Array = []  # VipDailyGiftIcon
var _giftsData: Array = []  # ItemGiftData
var _txtNote = null
var _collecting := false
var _effectConfetti: EffectConfetti = null


static func create() -> VipUnlockPopup:
	return VipUnlockPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.VipUnlockPopup)
	_initPopup()
	_btnClose.pressed.disconnect(_onBtnCloseClicked)
	_btnClose.pressed.connect(_onPopupClosed)
	_localize()
	_initRichText()
	_initConfetti()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnOK") as BaseButton).pressed.connect(_onBtnBuyMoreClicked)
	VipUtils.idleBtn(ui("_btnOK"), 0.9, 60)


func _localize() -> void:
	(ui("_txtOK") as Label).text = Localization.text("TXT_BUY_MORE")
	(ui("_txtPaySuccess") as Label).text = Localization.text("TXT_PAYMENT_SUCCESSFUL")
	(ui("_txtTitle") as Label).text = Localization.text("txt_congrat").to_upper()


func _initRichText() -> void:
	var lbl = ui("_txtNote")
	if lbl is Label:
		# CustomRichText.create("", (popup width x 0.9, 40), default font, 24) at the label's place
		var w := (ui("_imgPopup") as Control).size.x * 0.9
		var l := lbl as Label
		var grow := (w - l.size.x) * 0.5  # once: l.size follows offset_left
		l.offset_left -= grow
		l.offset_right += grow
		_txtNote = CustomRichText.createFromText(l)
	else:
		_txtNote = lbl


## new EffectConfetti(), addChild(z 3): above the layout
func _initConfetti() -> void:
	_effectConfetti = EffectConfetti.create()
	add_child(_effectConfetti)


func show_popup() -> void:
	super()
	_effectConfetti.run()


## outside taps / back key do nothing: the gifts must be collected
func _onBtnCloseClicked() -> void:
	pass


func _onBtnBuyMoreClicked() -> void:
	setHideCallback(func(): VipManager.getInstance().showPopup())
	collectItems()


func _onPopupClosed() -> void:
	collectItems()


func setVipType(type: int) -> void:
	var text := Localization.text("txt_pay_vip_success").replace("@vip@", VipUtils.getVipName(type))
	if _txtNote and _txtNote.has_method(&"setString"):
		_txtNote.setString(text)
	Utility.reloadImageTexture(ui("_imgIconVip"), VipUtils.getVipIcon(type))


func setGifts(gifts: Array) -> void:
	_gifts = []
	_giftsData = gifts
	var box: Control = ui("_imgBoxGift")
	for c in box.get_children():
		c.queue_free()
	if gifts.is_empty():
		hideGifts()
		return
	var nCol := 4
	var dx := box.size.x / nCol - 5
	var dy := 78.0
	for g in gifts:
		var item := VipDailyGiftIcon.create()
		item.setInfo(g.getID(), g.getAmount())
		if gifts.size() == 1:
			item.setTargetSize(Vector2(100, 100))
		_gifts.append(item)
		box.add_child(item)
	# TODO(GĐ3): more than 2 rows grow the popup (as the JS)
	PersonalRecordUtils.layoutGrid(_gifts, box.size * 0.5, dx, dy, nCol)


func getGiftIcons() -> Array:
	return _gifts


## the gifts fly to the lobby's currency icons, then the popup hides
func collectItems() -> void:
	if _collecting:
		return
	_collecting = true
	var lobby := StreakRewardPopup._lobbyLayer()
	if _gifts.is_empty() or lobby == null:
		hide_popup()
		_refreshUser()
		return
	var btn: Control = ui("_btnOK")
	btn.create_tween().tween_property(btn, "modulate:a", 0.0, 0.2)
	var dt := 0.2
	for i in _gifts.size():
		var gift: VipDailyGiftIcon = _gifts[i]
		var desNode := StreakRewardPopup._lobbyItemDesNode(lobby, gift.getID())
		var t := gift.create_tween()
		t.tween_interval(dt * i)
		t.tween_property(gift, "modulate:a", 0.0, 0.2)
		if desNode:
			GameUtils.collectItem(gift.getID(), gift.getAmount(), gift.getWorldPosition(), desNode, null, dt * i + 0.2)
	get_tree().create_timer(dt * _gifts.size() + 0.3).timeout.connect(func():
		if is_instance_valid(self):
			hide_popup())
	_refreshUser()


static func _refreshUser() -> void:
	LobbyModule.getInstance().sendUpdateInventory()
	LobbyModule.getInstance().sendUpdateProfileUserInfo()


func hideGifts() -> void:
	var popup: Control = ui("_imgPopup")
	if _txtNote:
		_txtNote.visible = false
	ui("_imgBoxGift").visible = false
	var h := popup.size.y
	for nm in ["_imgFx", "_imgIconVip"]:
		_setCocosY(ui(nm), h * 0.57, h)
	_setCocosY(ui("_txtPaySuccess"), h * 0.3, h)
	var ls := Utility._settings(ui("_txtPaySuccess") as Label)
	ls.font_size = 45


## node.y = y (Cocos, centre anchor) in a parent of height h
static func _setCocosY(node: Control, y: float, h: float) -> void:
	var c := node.position.y + node.size.y * 0.5
	node.position.y += (h - y) - c


func hide_popup() -> void:
	if not _isHiding:
		EventManager.getInstance().earnToken2(_giftsData)
		EventBus.dispatchCustomEvent(CustomEvent.EARN_TOKEN_EVENT_LAYER, null)
	super()
