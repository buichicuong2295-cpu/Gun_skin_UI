## GiftVoucherToolTip — ported from src/game/gift-voucher/view/GiftVoucherToolTip.js (layout Ccs.GiftVoucherToolTip)
## The voucher's tooltip: "for a pack of <price>" and its gifts (the bonus % as a piggy bonus cell, or its value on a
## gift, then the voucher's rewards; 2 per row); timelines show / hide. A controller over the layout root (the
## inventory voucher tab's nested instance): GiftVoucherToolTip.new(root).
class_name GiftVoucherToolTip
extends RefCounted

const TYPE_PERCENTAGE := 0
const TYPE_VALUE := 1

var root: Control = null
var _info: GiftVoucherManager.Info = null
var _rewardWidgets: Array = []
var _isAnim := false
var _isHiding := true
var _delegate = null


func _init(r: Control) -> void:
	root = r


func n(nodeName: String) -> Node:
	return root.find_child(nodeName, true, false)


func setDescription(price: float) -> void:
	var txtPrice := "<font outline=#008AF4,2 size=24 color=#ffffff>%s</font>" % MeowUtils.formatNumber(price, 15, false)
	var desc := "<font size=20 color=#ffffff>%s</font>" % Localization.text("txt_gift_voucher_description_1")
	var t = n("_txtDescription")
	if t is Label:
		t = HtmlText.createFromText(t, true)
	if t != null and t.has_method(&"setString"):
		t.setString(desc.replace("{1}", " " + txtPrice))


func setInfo(info: GiftVoucherManager.Info, type: int, gift: ItemGiftData = null) -> void:
	_info = info
	for w in _rewardWidgets:
		if is_instance_valid(w):
			w.queue_free()
	_rewardWidgets = []
	setDescription(info.getPrice())
	match type:
		TYPE_PERCENTAGE:
			var cell := createItemCell(ItemConstants.ITEM_ID.PIGGY_BONUS, 1)
			cell.getTxtAmount().text = "+%d%%" % info.getBonusPercentage()
		TYPE_VALUE:
			if gift:
				createItemCell(gift.getID(), ceili(gift.getAmount() * info.getBonusPercentage() * 0.01))
	for r in info.getRewards():
		createItemCell(r.getID(), r.getAmount())
	var pnl: Control = n("_pnlReward")
	PersonalRecordUtils.layoutGrid(_rewardWidgets, pnl.size * 0.5, 130, 85, 2)


func createItemCell(itemID: int, amount: float) -> ItemCell:
	var cell := ItemCell.create()
	n("_pnlReward").add_child(cell)
	cell.setID(itemID)
	cell.setAmount(amount)
	Event22Utils.formatItemCell(cell, Vector2(70, 70))
	var txt := cell.getTxtAmount()
	var ls := Utility._settings(txt)
	ls.font_size = 34
	ls.font_color = Color("#ffff00")
	_rewardWidgets.append(cell)
	return cell


func getRewardWidgets() -> Array:
	return _rewardWidgets


func _play(anim: String, delay: float, cb: Callable) -> void:
	var ap := root.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var run := func():
		if ap and ap.has_animation(anim):
			ap.play(anim)
			ap.animation_finished.connect(func(_a): cb.call(), CONNECT_ONE_SHOT)
		else:
			cb.call()
	if delay > 0:
		root.get_tree().create_timer(delay).timeout.connect(run)
	else:
		run.call()


func show_(delay: float = 0, callback := Callable()) -> void:
	if _isAnim or not _isHiding:
		return
	_isAnim = true
	_play("show", delay, func():
		_isAnim = false
		_isHiding = false
		if callback.is_valid():
			callback.call())


func hide_(delay: float = 0, callback := Callable()) -> void:
	if _isAnim or _isHiding:
		return
	_isAnim = true
	_play("hide", delay, func():
		_isAnim = false
		_isHiding = true
		if callback.is_valid():
			callback.call())


func getCurrentVoucherId() -> int:
	return _info.getID() if _info else -1


func setDelegate(d) -> void:
	_delegate = d
