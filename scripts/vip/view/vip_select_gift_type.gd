## VipSelectGiftType — ported from src/game/vip/view/VipSelectGiftType.js
## A carousel of the daily gift types (gold / gems / items) over the layout's panel: one gift node per type (a
## TextWithIcon for a single gift, a grid of VipDailyGiftIcon otherwise), prev / next buttons slide it (looping) and
## send VIP_SELECT_GIFT_TYPE; the prev / next images show the neighbouring types.
## setElement(panelGifts, nodeGifts, btnPrev, btnNext, imgGiftPrev, imgGiftNext) then setData(VipData.Gifts[]).
class_name VipSelectGiftType
extends RefCounted

const TIME_ACTION := 0.3
const DX := 220.0

var _panelGifts: Control = null
var _nodeGifts: Control = null
var _btnPrev: Control = null
var _btnNext: Control = null
var _imgGiftPrev: Control = null
var _imgGiftNext: Control = null
var _tip = null
var _gifts: Array = []  # VipData.Gifts
var _giftNodes: Array = []  # Control with meta "type", "items"
var _isIdle := true
var _index := 0
var _itemDX := DX
var _nColGiftItem := 0
var _bonusPercent := 0.0
var _ignoreCallbackSwitchGift := false
var _slide: Tween = null


static func create() -> VipSelectGiftType:
	return VipSelectGiftType.new()


func setElement(panelGifts: Control, nodeGifts: Control, btnPrev: Control, btnNext: Control,
		imgGiftPrev: Control, imgGiftNext: Control) -> void:
	_panelGifts = panelGifts
	_nodeGifts = nodeGifts
	_btnPrev = btnPrev
	_btnNext = btnNext
	_imgGiftPrev = imgGiftPrev
	_imgGiftNext = imgGiftNext
	# position.x is set from the panel's left (its middle - the gift's x): the layout's x anchor 0.5 moved the gifts
	# when a box built out of the tree (the streak popup's _init) entered it, the selected gift off the middle
	_nodeGifts.anchor_left = 0.0
	_nodeGifts.anchor_right = 0.0
	_itemDX = panelGifts.size.x
	_initEvents()


## the "select a gift" tip shows after 1 s while nothing was touched
func setTip(tip) -> void:
	_tip = tip
	_nodeGifts.get_tree().create_timer(1.0).timeout.connect(func():
		if _isIdle and _tip != null and is_instance_valid(_tip) and _tip.has_method(&"show_callout"):
			_tip.show_callout(3.5))


func _initEvents() -> void:
	for pair in [[_btnPrev, _onBtnPrevClicked], [_btnNext, _onBtnNextClicked]]:
		var btn: Control = pair[0]
		if btn == null:
			continue
		if btn is BaseButton:
			(btn as BaseButton).pressed.connect(pair[1])
		else:
			GameUtils.initPressableWidget(btn, pair[1])


func _rotate(arr: Array, frontToBack: bool) -> Array:
	var out := arr.duplicate()
	if out.is_empty():
		return out
	if frontToBack:
		out.append(out.pop_front())  # ArrayUtil.popFrontInsertLast
	else:
		out.push_front(out.pop_back())  # ArrayUtil.popBackInsertFront
	return out


func _onBtnPrevClicked() -> void:
	if _gifts.size() <= 1:
		return
	hideTip()
	if _index == 0:
		_index = _gifts.size() - 1
		_giftNodes = _rotate(_giftNodes, true)
		_gifts = _rotate(_gifts, true)
		_relayout()
	_index -= 1
	_doActionFade(_index + 1, _index)
	_slideBy(_itemDX)
	_updateGift()


func _onBtnNextClicked() -> void:
	if _gifts.size() <= 1:
		return
	hideTip()
	if _index == _gifts.size() - 1:
		_index = 0
		_giftNodes = _rotate(_giftNodes, false)
		_gifts = _rotate(_gifts, false)
		_relayout()
	_index += 1
	_doActionFade(_index - 1, _index)
	_slideBy(-_itemDX)
	_updateGift()


## moveBy(dx) ends with the gift at _index in the middle; a tap during the slide kills the running one, so the new
## slide goes to that end (from the position + dx read mid-way, quick taps stopped between two gifts)
func _slideBy(dx: float) -> void:
	if _slide:
		_slide.kill()
	var target := _nodeGifts.position.x + dx
	if _index >= 0 and _index < _giftNodes.size():
		target = _panelGifts.size.x * 0.5 - (_giftNodes[_index] as Control).position.x
	_slide = _nodeGifts.create_tween()
	_slide.tween_property(_nodeGifts, "position:x", target, TIME_ACTION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_slide.tween_callback(_onCallbackSwitchGift)


func _onCallbackSwitchGift() -> void:
	if _ignoreCallbackSwitchGift:
		return
	var data := VipData.getInstance()
	data.setSelectedGiftType(getCurrentGift().getType())
	VipNetworkHandler.getInstance().sendVipSelectGiftTypeRequest(data.getSelectedGiftType())


func setData(vipGifts: Array) -> void:
	_setGifts(vipGifts)


func _setGifts(vipGifts: Array) -> void:
	_clearGifts()
	_gifts = vipGifts.duplicate()
	_index = 0
	if vipGifts.is_empty():
		return
	for vipGift in vipGifts:
		vipGift.setBonus(_bonusPercent)
		var gifts: Array = vipGift.getGifts()
		var ui: Control
		if gifts.size() <= 1:
			if gifts.is_empty():
				continue
			var gift: ItemGiftData = gifts[0]
			var t := TextWithIcon.create(MeowUtils.formatNumber(gift.getAmount(), 7, true), Utility.getNumberFont(),
				35, "")
			t.setIcon(_itemImageSmall(gift.getID()))
			t.enableOutline(Color.BLACK, 2)
			t.enableShadow(Color.BLACK, Vector2(1, 1))
			t.set_meta(&"items", [gift.getID()])
			t.set_meta(&"itemNodes", [t])
			ui = t
		else:
			ui = Control.new()
			ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var miniGifts := []
			var nCol := gifts.size() if _nColGiftItem == 0 else _nColGiftItem
			var nRow := ceili(float(gifts.size()) / nCol)
			var dx := (_panelGifts.size.x - 10) / nCol
			var dy := (_panelGifts.size.y - 10) / nRow
			dx = minf(dx, dy)
			dy = dx
			for gift in gifts:
				if gift == null:
					continue
				var icon := VipDailyGiftIcon.create()
				icon.setInfo(gift.getID(), gift.getAmount())
				icon.setTargetSize(Vector2.ONE * dx * 0.95)
				if _bonusPercent > 0:
					icon.setTextAmountColor(Color("#75ff8c"), Color("#004f06"))
				else:
					icon.setTextAmountColor(Color.WHITE, Color.BLACK)
				miniGifts.append(icon)
				ui.add_child(icon)
			PersonalRecordUtils.layoutGrid(miniGifts, Vector2.ZERO, dx + 3, dy, nCol)
			ui.set_meta(&"items", miniGifts.map(func(i): return i.getID()))
			ui.set_meta(&"itemNodes", miniGifts)
		ui.set_meta(&"type", vipGift.getType())
		_giftNodes.append(ui)
		_nodeGifts.add_child(ui)
	_layout()
	_updateGift()


## ItemUtils.getItemImageSmall (gold / gems / medals small icons, else the item image)
static func _itemImageSmall(id: int) -> String:
	match id:
		ItemConstants.ITEM_ID.GOLD:
			return "common_small_gold.png"
		ItemConstants.ITEM_ID.GEM:
			return "common_small_diamond.png"
	return ItemUtils.getItemImage(id)


## the nodes along x, DX apart, centred on the node's origin (y: the panel's middle)
func _layoutNodes() -> void:
	var n := _giftNodes.size()
	for i in n:
		_giftNodes[i].position = Vector2((i - (n - 1) * 0.5) * _itemDX, 0)


func _layout() -> void:
	_layoutNodes()
	_adjust()


## the selected type in the middle
func _adjust() -> void:
	if _gifts.is_empty():
		return
	var giftType := VipData.getInstance().getSelectedGiftType()
	var ui := getGiftNode(giftType)
	if ui:
		_nodeGifts.position.x = _panelGifts.size.x * 0.5 - ui.position.x
	_index = getGiftIndex(giftType)


func _relayout() -> void:
	_layoutNodes()
	if _slide:
		_slide.kill()
	_nodeGifts.position.x = _panelGifts.size.x * 0.5 - _giftNodes[_index].position.x


func _clearGifts() -> void:
	_gifts = []
	for n in _giftNodes:
		if is_instance_valid(n):
			n.queue_free()
	_giftNodes = []
	_nodeGifts.position.x = _panelGifts.size.x * 0.5


func _updateGift() -> void:
	if _gifts.is_empty():
		return
	var prevGift = _gifts[_gifts.size() - 1 if _index <= 0 else _index - 1]
	var nextGift = _gifts[0 if _index >= _gifts.size() - 1 else _index + 1]
	for pair in [[_imgGiftPrev, prevGift], [_imgGiftNext, nextGift]]:
		var img: Control = pair[0]
		if img and pair[1]:
			Utility.reloadImageTexture(img, VipUtils.getIconByGiftType(pair[1].getType()))
			img.pivot_offset = img.size * 0.5
			img.scale = Vector2.ONE
			EventUiUtils.fitMin(img, 40, 40)


func _doActionFade(oldIndex: int, newIndex: int) -> void:
	if oldIndex >= 0 and oldIndex < _giftNodes.size():
		var g: Control = _giftNodes[oldIndex]
		g.modulate.a = 1.0
		var t := g.create_tween()
		t.tween_interval(TIME_ACTION * 0.25)
		t.tween_property(g, "modulate:a", 0.0, TIME_ACTION * 0.75)
	if newIndex >= 0 and newIndex < _giftNodes.size():
		var ng: Control = _giftNodes[newIndex]
		ng.modulate.a = 0.0
		var t2 := ng.create_tween()
		t2.tween_interval(TIME_ACTION * 0.25)
		t2.tween_property(ng, "modulate:a", 1.0, TIME_ACTION * 0.75)


func hideTip() -> void:
	if _tip != null and is_instance_valid(_tip):
		if _tip.has_method(&"hide_callout"):
			_tip.hide_callout()
		_isIdle = false


func getCurrentGift():
	return _gifts[_index] if _index < _gifts.size() else null


func hideAllBtn() -> void:
	if _btnNext:
		_btnNext.visible = false
	if _btnPrev:
		_btnPrev.visible = false


func ignoreCallbackSwitchGift() -> void:
	_ignoreCallbackSwitchGift = true


func getGift(type: int):
	for g in _gifts:
		if g and g.getType() == type:
			return g
	return _gifts[0] if _gifts.size() > 0 else null


func getGiftNode(type: int) -> Control:
	for n in _giftNodes:
		if n and (n.get_meta(&"type") if n.has_meta(&"type") else null) == type:
			return n
	return _giftNodes[0] if _giftNodes.size() > 0 else null


func getGiftIndex(type: int) -> int:
	for i in _gifts.size():
		if _gifts[i] and _gifts[i].getType() == type:
			return i
	return 0


func getGiftNodes() -> Array:
	return _giftNodes


## the Cocos world position of the selected type's item id (else the panel's)
func getItemPosition(id: int) -> Vector2:
	var ui := getGiftNode(VipData.getInstance().getSelectedGiftType())
	if ui:
		var ids: Array = ui.get_meta(&"items", [])
		var nodes: Array = ui.get_meta(&"itemNodes", [])
		for i in ids.size():
			if ids[i] == id and i < nodes.size():
				return GameUtils.getWorldPosition(nodes[i])
	return GameUtils.getWorldPosition(_panelGifts)


func setNColGiftItem(n: int) -> void:
	_nColGiftItem = n


func setBonusPercent(percent: float) -> void:
	_bonusPercent = percent
	_setGifts(_gifts)
