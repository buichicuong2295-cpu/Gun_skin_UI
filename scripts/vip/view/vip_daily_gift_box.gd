## VipDailyGiftBox — ported from src/game/vip/view/VipDailyGiftBox.js (layout Ccs.VipDailyGiftBox)
## The VIP daily gift box of the streak popup: the 3 VIP icons (VipIconDaily), the gift type carousel
## (VipSelectGiftType, 4 per row), claim (VIP_CLAIM_DAILY_GIFT; without VIP it opens the VIP popup) or the countdown
## to the next day, the shell bonus note; without VIP data only "buy VIP" shows. Refreshes on ON_CLAIM_VIP_GIFTS.
## A controller over the layout's root (the streak popup's nested instance): VipDailyGiftBox.new(root).
class_name VipDailyGiftBox
extends RefCounted

var root: Control = null
var _icons: Array = []
var _giftBox: VipSelectGiftType = null
var _endTime := 0.0
var _timer: Timer = null
var _btnIdle: Tween = null
var _claimEnabled := false


func _init(r: Control) -> void:
	root = r
	_initFrames()
	_localize()
	_initIconFeature()
	_initSelectGiftBox()
	_initStates()
	_initEvents()
	_syncData()
	EventBus.addListenerToNode(root, CustomEvent.ON_CLAIM_VIP_GIFTS, func(_v = null): _syncData())


func n(nodeName: String) -> Node:
	return root.find_child(nodeName, true, false)


## the converter misses the "streak/*" frames of the streak sheet: set here (cap insets of the csd)
func _initFrames() -> void:
	StreakDailyRewardPopup.setFrame(n("_imgGiftBox"), "streak/frame_Vip1.png", Rect2(24, 97, 549, 27))
	StreakDailyRewardPopup.setFrame(n("_imgGiftBox2"), "streak/frame_Vip2.png", Rect2(24, 24, 23, 25))
	StreakDailyRewardPopup.setFrame(n("Image_2"), "streak/frame_item.png")
	StreakDailyRewardPopup.setFrame(n("Image_2_0"), "streak/frame_item.png")
	StreakDailyRewardPopup.setFrame(n("_imgVIP"), "streak/txt_VIP.png", Rect2(32, 17, 33, 19))


func _localize() -> void:
	(n("_txtClaim") as Label).text = Localization.text("txt_take_gift")
	(n("_txtNoteBuyVip") as Label).text = Localization.text("txt_vip_note")


func _initIconFeature() -> void:
	var packs := VipData.getInstance().getPacks()
	if packs.is_empty():
		packs = VipData.getInstance().getDefaultPacks()
	var node: Control = n("_nodeVipIcons")
	for p in packs:
		var icon := VipIconDaily.create()
		icon.setPack(p)
		node.add_child(icon)
		_icons.append(icon)
	var count := _icons.size()
	for i in count:
		_icons[i].position = Vector2((i - (count - 1) * 0.5) * 125, 0)


func _initSelectGiftBox() -> void:
	_giftBox = VipSelectGiftType.create()
	_giftBox.setNColGiftItem(4)
	_giftBox.setElement(n("_panelGifts"), n("_nodeGifts"), n("_btnPrev"), n("_btnNext"), n("_imgGiftPrev"),
		n("_imgGiftNext"))


func _initStates() -> void:
	(n("_layoutRoot") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	n("_txtNoteBuyVip").visible = false
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_update)
	root.add_child(_timer)


func _initEvents() -> void:
	var btn := n("_btnClaim") as BaseButton
	btn.pressed.connect(_onBtnClaimClicked)


func getIcons() -> Array:
	return _icons


func getGiftBox() -> VipSelectGiftType:
	return _giftBox


func _syncData() -> void:
	if not is_instance_valid(root):
		return
	var data := VipData.getInstance()
	_giftBox.setData(data.getDailyGiftsAvailable())
	_syncState(data)


func _syncState(data: VipData) -> void:
	if not data.isAvailable():
		_syncStateNone()
		return
	var active := data.hasVip()
	var canClaim := data.canClaimDailyGifts()
	if not canClaim and active:
		onCoolDown()
	_claimEnabled = canClaim and active
	var btn := n("_btnClaim") as Control
	btn.modulate = Color.WHITE if _claimEnabled else Color(0.6, 0.6, 0.6)  # setBright
	var timeBoxVisible := not canClaim and active
	btn.visible = not timeBoxVisible
	n("_imgTimeBox").visible = timeBoxVisible
	var txtClaim := n("_txtClaim") as Label
	Utility._settings(txtClaim).font_color = Color("#1B6700") if _claimEnabled else Color("#474747")
	if _btnIdle:
		_btnIdle.kill()
		_btnIdle = null
	btn.scale = Vector2.ONE
	if _claimEnabled:
		_btnIdle = VipUtils.idleBtn(btn, 0.9, 60)
	var bonus := VipUtils._num(data.getVipBenefitBonus(VipConstants.BENEFIT_SHELL_BONUS))
	(n("_txtNote1") as Label).text = Localization.text("txt_vip_benefit_info_3").replace("@num@", bonus + "%")
	(n("_txtNote2") as Label).text = "+ " + Localization.text("txt_daily_gift")


func _syncStateNone() -> void:
	_timer.stop()
	n("_btnClaim").visible = false
	n("_imgTimeBox").visible = false
	n("_txtNote2").visible = false
	n("_layoutSelectGift").visible = false
	n("_txtNoteBuyVip").visible = true


func _onBtnClaimClicked() -> void:
	if _claimEnabled:
		VipNetworkHandler.getInstance().sendVipClaimDailyGifts()
	else:
		StreakManager.getInstance().hideView()
		VipManager.getInstance().showPopup()


## the Cocos world position of a gift (collect animation)
func getItemPosition(id: int) -> Vector2:
	return _giftBox.getItemPosition(id)


## the countdown to the server's next day (+10 s)
func onCoolDown() -> void:
	var serverTime := SystemModule.getInstance().getTimeServer() / 1000.0
	var tzOffset: float = -float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0
	var remain: float = 86400.0 - fmod(serverTime, 86400.0) + tzOffset
	if remain < 0:
		remain += 86400
	_endTime = Time.get_unix_time_from_system() + remain + 10
	_update()
	_timer.start()


func _update() -> void:
	var remain := _endTime - Time.get_unix_time_from_system()
	if remain > 0:
		(n("_txtTimeLeft") as Label).text = TimeUtil.formatCountdownTime(remain)
	else:
		_timer.stop()
		VipNetworkHandler.getInstance().sendVipInfoRequest()
