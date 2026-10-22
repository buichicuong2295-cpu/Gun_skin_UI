## GuildQuestUi — shared helpers of the guild quest / contribute / shop views (no JS counterpart):
## - TEXTURES / applyTextures: the frames the _ccs ctors (src/game/_ccs/guild/quest.js, contribute.js, shop.js) set
##   with UIUtils.setImageTexture / setSpriteTexture; the converted layouts carry no texture for them.
## - setContainer (UIUtils.setContainer), alignCenterNodes (UIUtils.alignCenterNodes, Cocos texts take their text
##   width), flexRow (FlexBox row layout), Countdown (ck.CountdownTimer), globalClass (a view of another group by
##   its class name, null while it is not ported), CouponRewardItem (OfferCouponRewardItem.js, not ported yet).
class_name GuildQuestUi
extends RefCounted

const TEXTURES := {
	"GuildItemReward1": [
		["_imgRewardIcon", "guild_contribute_point.png"],
	],
	"GuildItemReward2": [
		["_imgRewardBg", "guild-quest/quest_item_frame_gift.png"],
		["_imgRewardIcon", "guild_contribute_point_small.png"],
	],
	"GuildItemReward3": [
		["_imgRewardIcon", "guild-info/icon_XP.png"],
	],
	"GuildQuestCompletedPopup": [
		["_imgPopup", "guild-quest/ribbon_2.png"],
		["_imgHeader", "ChucMung_10.png"],
		["_imgContentLight", "guild-quest/frame_congrat_1_glow.png"],
		["_imgContentBg", "guild-quest/frame_congrat_1.png"],
		["_imgClaim", "common_btn_green.png"],
	],
	"GuildQuestContributePopup": [
		["_imgBgr", "dynamic-update/guild_bgr_6.png"],
		["_imgPopup", "guild-quest/popup_6.png"],
		["__imgBg", "guild-contribute/frame_XP_progress_2.png"],
		["_imgProgress", "guild-contribute/frame_XP_progress_3.png"],
		["_imgXpIcon", "guild-info/icon_XP.png"],
		["_imgLevelBgr", "ShapeRoundedRectangle_40px_15px.png"],
		["_imgInfo", "guild-quest/btn_info.png"],
		["_imgBtnContribute", "guild-contribute/btn_yellow.png"],
		["_imgContributeRedDot", "common_reddot.png"],
		["_imgTimeBg", "guild-quest/frame_time.png"],
		["_imgClock", "guild-quest/clock.png"],
		["_imgPointBg", "ui_pannel_capsule_small.png"],
		["_imgPoint", "guild_contribute_point.png"],
		["_imgCouponInfoBg", "offer-coupon/tab_Quest.png"],
	],
	"GuildQuestFailedPopup": [
		["_imgRibbon", "guild-quest/riibon_3.png"],
		["_imgHeader", "txt_choi_oi.png"],
		["_imgContentLight", "guild-quest/frame_loose_glow.png"],
		["_imgContentBg", "guild-quest/frame_loose.png"],
	],
	"GuildQuestIcon": [
		["_imgGlow", "guild-quest/glow_highlight.png"],
		["_imgCheck", "check_in_checkbox.png"],
		["_imgCross", "check_in_checkbox2.png"],
		["_imgTimerBg", "guild-quest/icon_cooldown_2.png"],
		["_imgProgressTextBg", "guild-quest/frame_quantity.png"],
		["_imgTimeLeftBg", "guild-quest/frame_time_quest.png"],
		["_imgReddot", "common_reddot.png"],
		["_imgQuestIcon", "guild-quest/icon_Quest.png"],
	],
	"GuildQuestItemWidget": [
		["_imgBg", "guild-quest/quest_item_box_2.png"],
		["_imgAccept", "guild-quest/quest_item_box.png"],
		["_imgClock", "icon_clock.png"],
	],
	"GuildQuestPopup": [
		["_imgPopup", "guild-quest/popup_4.png"],
		["_imgTitle", "title_nhiem_vu_2.png"],
		["_imgClose", "guild-quest/btn_cancel.png"],
		["_imgInfo", "guild-quest/btn_info.png"],
		["_imgTimeBg", "guild-quest/frame_time.png"],
		["_imgClock", "guild-quest/clock.png"],
		["_imgCouponInfoBg", "offer-coupon/tab_Quest.png"],
	],
	"GuildQuestProgressPopup": [
		["_imgPopup", "guild-quest/popup_5.png"],
		["_imgTitle", "title_nhiem_vu_2.png"],
		["_imgProgressBg", "guild-quest/frame_quest_progress_2.png"],
		["_imgProgress", "guild-quest/frame_quest_progress_3.png"],
		["_imgRewardBg", "ShapeRoundedRectangle_40px_15px.png"],
		["_imgTimeLeftBg", "guild-quest/frame_quest_progress_1.png"],
		["_imgClock", "guild-quest/clock.png"],
		["_imgCancel", "guild-info/btn_red.png"],
		["_imgGoTo", "guild-contribute/btn_green.png"],
		["_imgClose", "guild-quest/btn_cancel.png"],
	],
	"GuildQuestTypeIcon": [
		["_imgBg", "guild-quest/quest_icon_bg.png"],
	],
	"GuildContributeIcon": [
		["_imgBg", "guild-contribute/contribute_icon.png"],
		["_imgRedDot", "common_reddot.png"],
		["_imgAmountBg", "guild-contribute/frame_quantity_2.png"],
	],
	"GuildContributePopup": [
		["_imgPopup", "guild-contribute/popup_3.png"],
		["_btnClose", "common_btn_close.png"],
		["__imgBg", "guild-contribute/frame_XP_progress_1.png"],
		["__imgBg", "guild-contribute/frame_XP_progress_2.png"],
		["_imgProgress", "guild-contribute/frame_XP_progress_3.png"],
		["_imgXpIcon", "guild-info/icon_XP.png"],
	],
	"GuildContributeSuccessPopup": [
		["_imgPopup", "guild-contribute/ribbon.png"],
		["_imgCongrat", "ChucMung_9.png"],
		["_imgRewardBg", "guild-quest/frame_congrat_1.png"],
		["_imgClaim", "common_btn_green.png"],
	],
	"GuildContributeWidget": [
		["_imgBg", "guild-contribute/tab.png"],
		["_imgRewardTitleBg", "ShapeRoundedRectangle_20px_5px.png"],
		["_imgRewardIcon", "guild-contribute/pack1.png"],
		["_imgActionBg", "guild-contribute/btn_green.png"],
		["_imgContributeCost", "common_small_gold.png"],
		["_imgRedDot", "common_reddot.png"],
	],
	"GuildShopItemWidget": [
		["_imgBg", "guild-shop/tab_1.png"],
		["_imgItem", "icon_bomb.png"],
		["_imgBonus", "guild-shop/icon_hiem.png"],
		["_imgBuy", "guild-shop/btn_green_2.png"],
		["_imgCostIcon", "guild_contribute_point_small.png"],
		["_imgTimeBg", "guild-quest/frame_time.png"],
		["_imgClock", "guild-quest/clock.png"],
	],
	"GuildShopPopup": [
		["_imgBg", "dynamic-update/guild_bgr_5.png"],
		["_imgTitleBackground", "guild-shop/banner_name_shop.png"],
		["_imgDecor", "guild-shop/shop_deco.png"],
		["_imgInventory", "btn_inventory.png"],
		["_imgDecor2", "guild-shop/shop_art.png"],
		["_imgBack", "btn_exit_red.png"],
		["_imgPointBg", "ui_pannel_capsule_small.png"],
		["_imgPoint", "guild_contribute_point.png"],
	],
	"OfferCouponRewardItem": [
		["_imgBg", "ShapeRoundedRectangle_20px_5px.png"],
		["_imgItem", "offer-coupon/tab_Quest_Staff_Icon.png"],
	],
}


## the k-th node named N of the layout (nested layouts excluded) gets the k-th frame listed for N
static func applyTextures(node: BaseNode, layout: String, root: Node = null) -> void:
	var pairs: Array = TEXTURES.get(layout, [])
	if root == null:
		root = node.getRootNode()
	if pairs.is_empty() or root == null:
		return
	var byName := {}
	for c in root.find_children("*", "", true, false):
		if c.owner != root and c.owner != null and c.owner != root.owner:
			continue  # a nested layout's node
		var nm := String(c.name)
		if not byName.has(nm):
			byName[nm] = []
		byName[nm].append(c)
	var used := {}
	for p in pairs:
		var list: Array = byName.get(p[0], [])
		var k: int = used.get(p[0], 0)
		used[p[0]] = k + 1
		if k >= list.size():
			continue
		var tex := ResMgr.getTexture(p[1])
		var n: Node = list[k]
		if tex == null:
			continue
		if n is CanvasItem:  # the converter hides the nine-patches it found no texture for
			(n as CanvasItem).self_modulate.a = 1
		if n is BaseButton and not n is TextureButton:
			UIUtils.loadButtonTextures(n, p[1], p[1], p[1])
		elif n is Sprite2D:
			(n as Sprite2D).texture = tex
		elif n is TextureRect:
			(n as TextureRect).texture = tex
		elif n is NinePatchRect:
			(n as NinePatchRect).texture = tex
		elif n is TextureButton:
			(n as TextureButton).texture_normal = tex


## UIUtils.setContainer(widget, container): the widget takes the container's size and anchor point (pivot);
## the container sits at the widget's origin
static func setContainer(w: Control, container: Control) -> void:
	var sz := container.size
	var pivot := container.pivot_offset
	var root := (w as BaseNode).getRootNode() if w is BaseNode else null
	var offset := container.position
	if root and root != container:
		root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		root.position = -offset
	w.size = sz
	w.custom_minimum_size = sz
	w.pivot_offset = pivot


## a bar's width (node.width = w, left edge kept): a stretched layout node is pinned to its left anchor first
static func setBarWidth(n: Control, w: float) -> void:
	if n.anchor_right != n.anchor_left:
		n.set_anchor(SIDE_RIGHT, n.anchor_left)
	n.size.x = maxf(w, 0)


## the width a Cocos node takes (size * scale); a Cocos text sizes itself to its string
static func cocosWidth(n: Control) -> float:
	return n.size.x * n.scale.x


## a single-line label shrunk / grown to its text (anchor point kept), like a Cocos Text
static func fitLabelToText(label: Label) -> void:
	if not is_instance_valid(label):
		return
	var s := Utility._settings(label)
	var font: Font = s.font if s.font else label.get_theme_font(&"font")
	var w := maxf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x + s.outline_size * 2, 1)
	var oldW := label.offset_right - label.offset_left
	var ratio := label.pivot_offset.x / oldW if oldW > 0 else 0.5
	var ax := label.offset_left + label.pivot_offset.x  # the anchor point, relative to the left anchor
	label.offset_left = ax - ratio * w
	label.offset_right = label.offset_left + w + (label.anchor_left - label.anchor_right) * _parentWidth(label)
	label.pivot_offset.x = ratio * w


static func _parentWidth(n: Control) -> float:
	var p := n.get_parent() as Control
	return p.size.x if p else 0.0


## the node's left edge at x (parent space) through its offsets: right even before the anchors are applied (a node
## built outside the tree)
static func _setLeft(n: Control, x: float) -> void:
	var pw := _parentWidth(n)
	var w := _nodeWidth(n)
	n.offset_left = x - n.anchor_left * pw
	n.offset_right = x + w - n.anchor_right * pw


## UIUtils.alignCenterNodes(nodes, margin): visible nodes side by side, centred in their parent
static func alignCenterNodes(nodes: Array, margin: float = 0, parent: Control = null) -> void:
	nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	if nodes.is_empty():
		return
	for n in nodes:
		if n is Label:
			fitLabelToText(n)
	if parent == null:
		parent = nodes[0].get_parent()
	if parent == null:
		return
	var width := margin * (nodes.size() - 1)
	for n in nodes:
		width += _nodeWidth(n) * n.scale.x
	var x := parent.size.x * 0.5 - width * 0.5
	for n in nodes:
		var c := n as Control
		var w := _nodeWidth(c)
		# a scaled node is drawn around its pivot: its visual left = left + pivot * (1 - scale)
		_setLeft(c, x - c.pivot_offset.x * (1 - c.scale.x))
		x += w * c.scale.x + margin


static func _nodeWidth(n: Control) -> float:
	return n.offset_right - n.offset_left if n.anchor_left == n.anchor_right else n.size.x


## FlexBox (direction row, align-items center): children laid out by their size, justify "flex-start" / "center" /
## "flex-end", `gap` between them
static func flexRow(box: Control, nodes: Array, justify: String = "flex-start", gap: float = 0) -> void:
	nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	var total := gap * maxi(nodes.size() - 1, 0)
	for n in nodes:
		total += cocosWidth(n)
	var x := 0.0
	match justify:
		"center":
			x = (box.size.x - total) * 0.5
		"flex-end":
			x = box.size.x - total
	for n in nodes:
		var c := n as Control
		c.position = Vector2(x, (box.size.y - c.size.y * c.scale.y) * 0.5) + c.pivot_offset * (c.scale - Vector2.ONE)
		x += cocosWidth(c) + gap


## FlexBox (direction column): children top to bottom by their size, justify "flex-start" / "center" / "flex-end",
## align-items "flex-start" (left) / "center" / "flex-end" (right), `gap` between them
static func flexColumn(box: Control, nodes: Array, justify: String = "flex-start", align: String = "flex-start",
		gap: float = 0) -> void:
	nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	var total := gap * maxi(nodes.size() - 1, 0)
	for n in nodes:
		total += n.size.y * n.scale.y
	var y := 0.0
	match justify:
		"center":
			y = (box.size.y - total) * 0.5
		"flex-end":
			y = box.size.y - total
	for n in nodes:
		var c := n as Control
		var w := cocosWidth(c)
		var x := 0.0
		match align:
			"center":
				x = (box.size.x - w) * 0.5
			"flex-end":
				x = box.size.x - w
		c.position = Vector2(x, y) + c.pivot_offset * (c.scale - Vector2.ONE)
		y += c.size.y * c.scale.y + gap


## UIUtils.initPressableWidget for widgets inside a ScrollList: the press passes on to the list (drag), scale 0.9
## while held, the callback on a release inside the widget that did not drag (moved < 10 px)
static func initPressableInList(widget: Control, onPressed: Callable) -> void:
	if not is_instance_valid(widget):
		return
	widget.mouse_filter = Control.MOUSE_FILTER_PASS
	var base := widget.scale
	var start := [Vector2.ZERO]
	widget.gui_input.connect(func(e: InputEvent):
		if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			return
		widget.pivot_offset = widget.size * 0.5
		if e.pressed:
			start[0] = e.global_position
			widget.scale = base * 0.9
			Sound.playSoundEffect(SoundEffects.button_click)
		else:
			widget.scale = base
			if Rect2(Vector2.ZERO, widget.size).has_point(e.position) and e.global_position.distance_to(start[0]) < 10:
				onPressed.call())


## a view of another guild group by its class name (null while it is not ported: no global class yet)
static func globalClass(className: String) -> GDScript:
	for c in ProjectSettings.get_global_class_list():
		if String(c.get("class", "")) == className:
			return load(String(c.get("path", ""))) as GDScript
	return null


static func runningScene() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null


## ck.CountdownTimer: a label counting down to an expire time (seconds), refreshed every 0.5 s when less than a day
## is left; `onTick(secondsLeft)` / `onExpired()` callbacks (the JS overrides of _setTimeString / onTimeExpired)
class Countdown extends RefCounted:
	var _owner: Node = null
	var txtTimeLeft: Control = null
	var imgTimeLeft: Control = null
	var _expireTime := 0.0
	var timeStringFormat := "%s"
	var formatFunc: Callable = Callable()
	var onTick: Callable = Callable()
	var onExpired: Callable = Callable()
	var _timer: Timer = null

	func _init(owner: Node, txt: Control = null, img: Control = null) -> void:
		_owner = owner
		txtTimeLeft = txt
		imgTimeLeft = img
		_timer = Timer.new()
		_timer.wait_time = 0.5
		_timer.timeout.connect(_updateTime)
		if is_instance_valid(owner):
			owner.add_child(_timer)

	func _getTimeStr(seconds: float) -> String:
		var s: String = formatFunc.call(seconds) if formatFunc.is_valid() else TimeUtil.formatCountdownTime(seconds)
		return timeStringFormat % s if timeStringFormat != "" else s

	func _setTimeString(seconds: float) -> void:
		if is_instance_valid(txtTimeLeft):
			if txtTimeLeft is Label:
				(txtTimeLeft as Label).text = _getTimeStr(seconds)
			elif txtTimeLeft.has_method(&"setString"):
				txtTimeLeft.call(&"setString", _getTimeStr(seconds))
		if onTick.is_valid():
			onTick.call(seconds)

	func _updateTime() -> void:
		var timeLeft := _expireTime - TimeUtil.now()
		if _expireTime < 0 or timeLeft <= 0:
			stopUpdateTime()
			onTimeExpired()
		else:
			_setTimeString(timeLeft)

	func _startUpdateTime() -> void:
		if not is_instance_valid(_timer):
			return
		if _timer.get_parent() == null and is_instance_valid(_owner):
			_owner.add_child(_timer)
		if _timer.is_inside_tree():
			_timer.start()
		else:
			_timer.autostart = true

	func stopUpdateTime() -> void:
		if is_instance_valid(_timer):
			_timer.stop()
			_timer.autostart = false

	func onTimeExpired() -> void:
		stopUpdateTime()
		setTimeLeftVisible(false)
		if onExpired.is_valid():
			onExpired.call()

	func setExpireTime(seconds: float) -> void:
		_expireTime = seconds
		if _expireTime <= 0:
			onTimeExpired()
			return
		var timeLeft := _expireTime - TimeUtil.now()
		if timeLeft <= 0:
			onTimeExpired()
			return
		setTimeLeftVisible(true)
		_setTimeString(timeLeft)
		if timeLeft < 86400:
			_startUpdateTime()

	func setTimeLeftVisible(v: bool) -> void:
		if is_instance_valid(txtTimeLeft):
			txtTimeLeft.visible = v
		if is_instance_valid(imgTimeLeft):
			imgTimeLeft.visible = v

	func isExpired() -> bool:
		return _expireTime <= TimeUtil.now()


## OfferCouponRewardItem.js (layout Ccs.OfferCouponRewardItem): the offer coupon, its bonus percent and amount
## (a duration when useTimeDuration); tap = callback(self)
class CouponRewardItem extends BaseNode:
	const SECONDS_PER_ITEM := 86400  # OFFER_CONSTANT.OFFER_COUPON.SECONDS_PER_ITEM

	var _itemId := 0
	var _pressedCallback: Callable = Callable()

	## adopt the layout's nested instance (placeholder) or build a new one
	static func create(placeholder: Control = null) -> CouponRewardItem:
		var item := CouponRewardItem.new()
		if placeholder:
			EventUiUtils.adopt(item, placeholder)
		else:
			item.syncAllChild(Ccs.OfferCouponRewardItem)
		item.name = "OfferCouponRewardItem"
		GuildQuestUi.applyTextures(item, "OfferCouponRewardItem")
		if item.hasUi("_layoutInner"):
			GameUtils.initPressableWidget(item.ui("_layoutInner"), item._onClicked)
		return item

	func getItemId() -> int:
		return _itemId

	func setCoupon(itemId: int, amount: float, useTimeDuration: bool = false) -> void:
		_itemId = itemId
		var cfg := ItemsManager.getInstance().getItemConfig(itemId)
		if cfg and cfg.getIcon() != "" and hasUi("_imgItem"):
			UIUtils.loadTexture(ui("_imgItem"), cfg.getIcon())
		var inv := LobbyModule.getInstance().getInventoryItem(itemId)
		if hasUi("_txtPercent"):
			(ui("_txtPercent") as Label).text = "+" + StrUtils._str(inv.get("val1", 0)) + "%"
			(ui("_txtPercent") as Label).visible = not inv.is_empty()
		if hasUi("_txtAmount"):
			(ui("_txtAmount") as Label).text = TimeUtil.formatDurationTime(amount * SECONDS_PER_ITEM) if useTimeDuration \
				else "x" + StrUtils._str(amount)

	func hideTxtAmount() -> void:
		ui("_txtAmount").visible = false

	func setPressedCallback(cb: Callable) -> void:
		_pressedCallback = cb

	func _onClicked() -> void:
		if _pressedCallback.is_valid():
			_pressedCallback.call(self)
