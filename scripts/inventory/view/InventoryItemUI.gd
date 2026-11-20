## InventoryItemUI — ported from src/game/inventory/view/InventoryItemUI.js (layout Ccs.InventoryItemUI, 136×195)
## One inventory cell: frame by item type (normal / bonus gold / time / buff / eternal / secret), name, icon fitted to
## the item's target size, amount ("x12") or time left, "not available" + find-more (+) button, equipped tick,
## selection, trial frame, new red dot. The node's origin is the cell centre (the layout root has no size).
## TODO(GĐ3): equipable trial / fitting room (INVENTORY_TRIAL_SKIN), endless boss stats,
##            find-more targets other than the quest.
class_name InventoryItemUI
extends BaseNode

const SIZE := Vector2(136, 195)

var _id := 0
var _amount := 0.0
var _exp := 0.0
var _category := ""
var _group := ""
var _isAvailable := true
var _buttonConfig: Dictionary = {}
var _tip := ""
var _delegateTabUI = null  # InventoryTabUI


func _init() -> void:
	super()
	syncAllChild(Ccs.InventoryItemUI)
	custom_minimum_size = SIZE
	var tagNew: CanvasItem = ui("_imgTagNew")
	tagNew.get_parent().move_child(tagNew, 0)  # setLocalZOrder(-1)
	reset()


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UN_TRIAL_SKIN, checkUnTrying)


func checkUnTrying(itemId) -> void:
	if _id == itemId:
		ui("_frameTrial").visible = false
		ui("_imgSelected").visible = false


func reset() -> void:
	ui("_frameTrial").visible = false
	ui("_imgSelected").visible = false
	ui("_imageIcon").visible = true


func onTouchBeganEvent(sender: Control) -> void:
	super(sender)
	if sender == ui("_btnAdd"):
		findMore()


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnItem"):
		onClicked()
	elif sender == ui("_btnAdd"):
		hideTip()


func getId() -> int:
	return _id


func setId(id: int) -> void:
	_id = id
	setStateNew()


## the red dot of an item received this session (InventoryManager.isNewItem)
func setStateNew() -> void:
	ui("_imgReddot").visible = InventoryManager.getInstance().isNewItem(_id) > 0


## setItemName: one line (the Cocos text sizes itself), shrunk to 130 px, centred where the layout put it
func setItemName(n: String) -> void:
	var t: Control = ui("_textName")
	if t is RichTextLabel and (t as RichTextLabel).autowrap_mode != TextServer.AUTOWRAP_OFF:
		var center := t.position.x + t.size.x * 0.5
		(t as RichTextLabel).autowrap_mode = TextServer.AUTOWRAP_OFF
		t.size.x = 130
		t.position.x = center - 65
	_setText(t, n)
	_fitWidth(ui("_textName"), 130)


func enableTxtEternal() -> void:
	if _buttonConfig == InventoryUtils.BUTTON_TYPE.Eternal:
		_exp = 0
		ui("_frameExp").visible = true
		_setTextExp(Localization.text("txt_eternal"))


## setIcon(icon): frame size (loadTexture resizes), scaled to fit the item's target size
func setIcon(icon: String) -> void:
	if icon == "":
		return
	var img: Control = ui("_imageIcon")
	Utility.reloadImageTexture(img, icon)
	var target := InventoryUtils.getItemTargetSize(_id)
	if img.size.x > 0 and img.size.y > 0:
		img.scale = Vector2.ONE * minf(target.x / img.size.x, target.y / img.size.y)


func setAmount(amount: float) -> void:
	_amount = amount
	if amount > 0:
		var t: Control = ui("_textAmount")
		# the Cocos text sizes itself on one line, anchor (1, 0.5) at the badge's right edge: the CustomRichText
		# (63 px) wrapped "x2,684,664" under the card (PIS-2593)
		if t is RichTextLabel:
			(t as RichTextLabel).autowrap_mode = TextServer.AUTOWRAP_OFF
		_setText(t, "x" + MeowUtils.formatNumber(amount, 9, true))
		var w := _textWidth(t)
		t.offset_left = t.offset_right - w
		t.pivot_offset.x = w
		# _frameAmount.width = text width + 10, anchor (1, 0.5) at x 130 of the cell (its right edge kept). Narrower
		# than its caps (33 + 35) the Cocos scale9 shrinks them; the NinePatchRect can't (min size, it grew to the
		# right and pushed "x3" past the cell): a 68 px badge scaled down from its right edge, the text scaled back
		var frame := ui("_frameAmount") as NinePatchRect
		var caps := float(frame.patch_margin_left + frame.patch_margin_right)
		var fw := w + 10
		frame.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		frame.offset_left = frame.offset_right - maxf(fw, caps)
		frame.pivot_offset.x = maxf(fw, caps)
		frame.scale.x = minf(fw / caps, 1.0)
		t.scale.x = 1.0 / frame.scale.x
	_checkAvailable()


func setExp(seconds: float) -> void:
	_exp = seconds
	if seconds > 0:
		_setTextExp(InventoryUtils.second2Exp(seconds))
	_checkAvailable()


## _textExp is a ck.Text autoFitSingleLine (77 × 30): one line, shrunk to its width (BaseNode made it a CustomRichText,
## which wrapped "Vĩnh viễn" under the card)
func _setTextExp(t: String) -> void:
	var n: Control = ui("_textExp")
	if n is RichTextLabel:
		(n as RichTextLabel).autowrap_mode = TextServer.AUTOWRAP_OFF
	_setText(n, t)
	_fitWidth(n, 77)


func setButtonType(config: ItemConfigData) -> void:
	var c := InventoryUtils.getButtonType(config)
	_buttonConfig = c
	var name: Control = ui("_textName")
	_setOutline(name, Color.TRANSPARENT, 0)  # disableEffect
	_setColor(name, c["txtColor"])
	UIUtils.loadButtonTextures(ui("_btnItem"), c["button"], c["button"], c["button"])
	if c in [InventoryUtils.BUTTON_TYPE.Normal, InventoryUtils.BUTTON_TYPE.Eternal, InventoryUtils.BUTTON_TYPE.Secret]:
		ui("_frameExp").visible = false
	if c.has("txtOutlineColor"):
		_setOutline(name, c["txtOutlineColor"], 2)


func setEquipped() -> void:
	ui("_imgCheck").visible = true


func setUnEquipped() -> void:
	ui("_imgCheck").visible = false


func setCategory(c: String) -> void:
	_category = c


func setGroup(g: String) -> void:
	_group = g


func setAttDescription(att: String) -> void:
	var t: Label = ui("_txtATT")
	t.visible = att != ""
	t.text = Localization.text(att)


func setDelegateTabUI(tab) -> void:
	_delegateTabUI = tab


func _checkAvailable() -> void:
	_isAvailable = true
	if _exp > 0:
		ui("_frameAmount").visible = false
		ui("_frameExp").visible = true
		ui("_frameNotAvailable").visible = false
	elif _amount > 0:
		ui("_frameAmount").visible = true
		ui("_frameExp").visible = false
		ui("_frameNotAvailable").visible = false
	else:
		ui("_frameAmount").visible = false
		ui("_frameExp").visible = false
		ui("_frameNotAvailable").visible = true
		ui("_imgCheck").visible = false
		_isAvailable = false


## onClicked: consumable / interact -> item info; equipable trial handled by the equipable tab (TODO)
func onClicked() -> void:
	if _group == ItemConstants.GROUP.EQUIPABLE:
		if ItemsManager.getInstance().hasItem(_id):
			InventoryNetworkHandler.getInstance().equipFromFittingRoom(_id)
		else:
			var isTrying: bool = ui("_frameTrial").visible
			EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_TRIAL_SKIN, {"id": _id, "category": _category, "isTrying": isTrying})
			ui("_frameTrial").visible = not isTrying
	elif _group == ItemConstants.GROUP.CONSUMABLE or _category == ItemConstants.CATEGORY.INTERACT:
		var inv = InventoryLayer.getCurrent()
		if inv:
			inv.showItemInfo(_id)
	if _delegateTabUI and _delegateTabUI.has_method(&"selectItem"):
		_delegateTabUI.selectItem(_id)


func findMore() -> void:
	if _id == ItemConstants.ITEM_ID.SHIELD:
		setTip(Localization.text("txt_buy_in_shop"))
		showTip()
		return
	var f := InventoryLayer.getFindMoreFunc(_id)
	if f.is_valid():
		var inv = InventoryLayer.getCurrent()
		if inv:
			inv.hide_layer(f)
	else:
		setTip(Localization.text("txt_item_from_event_hint"))
		showTip()


func showTip() -> void:
	var inv = InventoryLayer.getCurrent()
	if inv:
		inv.showTip(GameUtils.getWorldPosition(ui("_btnItem")), _tip)


func hideTip() -> void:
	var inv = InventoryLayer.getCurrent()
	if inv:
		inv.hideTip()


func setTip(tip: String) -> void:
	_tip = tip


## show(delay): fade in 0.2 s after delay
func show_item(delay: float) -> void:
	modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(self, "modulate:a", 1.0, 0.2)


func select(b: bool) -> void:
	ui("_imgSelected").visible = b


## setInfo(info, idx, delegate)
func setInfo(info: ItemData, _idx: int = 0, delegate = null) -> void:
	if info == null:
		return
	var id := info.getId()
	var config := ItemsManager.getInstance().getItemConfig(id)
	if config == null:
		return
	setId(id)
	name = "item_%d" % id
	setCategory(config.getCategory())
	setItemName(config.getName())
	setIcon(config.getIcon())
	setAmount(info.getAmount())
	setExp(info.getExp())
	setButtonType(config)
	setGroup(config.getGroup())
	setAttDescription(InventoryUtils.getAttributesDescription(config))
	setDelegateTabUI(delegate)


func setTrial(b: bool) -> void:
	ui("_frameTrial").visible = b


func fakeSecret() -> void:
	ui("_imageIcon").visible = false
	ui("_textName").visible = false
	ui("_txtATT").visible = false
	ui("_txtSecret").visible = true


func setIsNew(b: bool) -> void:
	ui("_imgTagNew").visible = b


# ──────────────────────── Text helpers (text nodes may be CustomRichText, see BaseNode) ────────────────────────

static func _setText(n: Control, t: String) -> void:
	if n is CustomRichText:
		(n as CustomRichText).setString(t)
	elif n is Label:
		(n as Label).text = t


static func _setColor(n: Control, c: Color) -> void:
	if n is CustomRichText:
		(n as CustomRichText).setDefaultColor(c)
		(n as CustomRichText).reformat()
	elif n is Label:
		Utility.setTextColor(n, c)


static func _setOutline(n: Control, c: Color, sz: int) -> void:
	if n is RichTextLabel:
		n.add_theme_color_override("font_outline_color", c)
		n.add_theme_constant_override("outline_size", sz * Utility.OUTLINE_FACTOR)
	elif n is Label:
		Utility.setOutline(n, c, sz)


## centre of a node in its parent from anchors / offsets (valid before the first layout pass)
static func _anchorCenter(n: Control) -> Vector2:
	var p := n.get_parent() as Control
	var ps := p.size if p else Vector2.ZERO
	var tl := Vector2(n.anchor_left * ps.x + n.offset_left, n.anchor_top * ps.y + n.offset_top)
	var br := Vector2(n.anchor_right * ps.x + n.offset_right, n.anchor_bottom * ps.y + n.offset_bottom)
	return (tl + br) * 0.5


## a converted text node as one line of the given width, anchored on its centre (or right edge) where the layout put it
static func _singleLine(n: Control, width: float, alignRight: bool = false) -> void:
	var anchorX := n.position.x + (n.size.x if alignRight else n.size.x * 0.5)
	if n is RichTextLabel:
		(n as RichTextLabel).autowrap_mode = TextServer.AUTOWRAP_OFF
		(n as RichTextLabel).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if alignRight else HORIZONTAL_ALIGNMENT_CENTER
	elif n is Label:
		(n as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
		(n as Label).clip_text = false
		(n as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if alignRight else HORIZONTAL_ALIGNMENT_CENTER
	n.size.x = width
	n.position.x = anchorX - (width if alignRight else width * 0.5)


static func _textWidth(n: Control) -> float:
	if n is RichTextLabel:
		return (n as RichTextLabel).get_content_width()
	return n.get_minimum_size().x


## meow.cc.fixTextWidth: shrink the font to fit (from the default size: a text set again grows back)
static func _fitWidth(n: Control, w: float) -> void:
	if n is Label:
		TextUtils.fitTextWidth(n, w)
	elif n is CustomRichText:
		var rt := n as CustomRichText
		if not rt.has_meta(&"_defaultFontSize"):
			rt.set_meta(&"_defaultFontSize", rt.getFontSize())
		if rt.getFontSize() != rt.get_meta(&"_defaultFontSize"):
			rt.setDefaultSize(rt.get_meta(&"_defaultFontSize"))
			rt.reformat()
		var cur := _textWidth(rt)
		if cur > w and cur > 0:
			rt.setDefaultSize(floori(rt.getFontSize() * w / cur))
			rt.reformat()
