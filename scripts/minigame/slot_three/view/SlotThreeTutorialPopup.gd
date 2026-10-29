## SlotThreeTutorialPopup — ported from src/game/mini-game/menu/slot-three/view/SlotThreeTutorialPopup.js
## (layout Res.SLOT_3_TUT_CSS): reward table "x<prize>" per icon line, in a scrolling list (ListView -> ScrollList,
## cc2gd rule 9). Created hidden by OracleSphereScene, shown with show_popup().
class_name SlotThreeTutorialPopup
extends PopupBehavior

## icon lines with a prize label; 12 is the jackpot line (text only)
const PRIZE_LINES := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18]

var _scroll: ScrollList = null


func _init() -> void:
	super()
	syncAllChild(Res.SLOT_3_TUT_CSS)
	_initPopup(150)
	visible = false
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # setSwallowTouches(true)
	_localize()
	_syncPrize()


func _ready() -> void:
	super()
	_initList()


func show_popup() -> void:
	super()
	_fixStaleVisibility(ui("_listView"))


## Godot quirk: in the jackpot line (three siblings named _imgIcon_12) the labels moved into the ScrollList while the
## popup was hidden keep a stale "visible in tree" flag and are never drawn; re-adding them refreshes it
func _fixStaleVisibility(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasItem and (c as CanvasItem).visible and not (c as CanvasItem).is_visible_in_tree() and (n as CanvasItem).is_visible_in_tree():
			var i := c.get_index()
			n.remove_child(c)
			n.add_child(c)
			n.move_child(c, i)
		_fixStaleVisibility(c)


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


## ListView (bounce) -> ScrollList holding the designer's lines in order, keeping their gaps
func _initList() -> void:
	var lv: Control = ui("_listView")
	var items: Array = lv.get_children().filter(func(c): return c is Control)
	items.sort_custom(func(a, b): return a.position.y < b.position.y)
	var gap := 0.0
	if items.size() > 1:
		gap = maxf(items[1].position.y - (items[0].position.y + items[0].size.y), 0.0)
	_scroll = ScrollList.new()
	_scroll.separation = gap
	_scroll.item_align = ScrollList.ItemAlign.CENTER
	_scroll.size = lv.size
	lv.clip_contents = true
	for it in items:
		var sz: Vector2 = it.size
		lv.remove_child(it)
		it.set_anchors_preset(Control.PRESET_TOP_LEFT)
		it.size = sz
		it.custom_minimum_size = sz
	lv.add_child(_scroll)
	for it in items:
		_scroll.add_item(it)


func _localize() -> void:
	var bet: Label = ui("_txtBet")
	bet.text = Localization.text("txt_bet_multiplier")
	Utility.reloadImageTexture(ui("_imgTitle"), "text_guide.png")
	bet.size = bet.get_minimum_size()
	UIUtils.setCocosX(ui("_imgIconBet"), bet.size.x)
	# gc.ismm(): Myanmar uses the number font for the prize labels — vn build keeps the layout font


func _syncPrize() -> void:
	var listPrize := SlotThreeData.getInstance().getListReward()
	(ui("_txtTutJackpot") as Label).text = Localization.text("txt_slot3_tut_jackpot")
	for i in PRIZE_LINES:
		if i - 1 < listPrize.size() and hasUi("_txtPrizeIcon_%d" % i):
			var lb: Label = ui("_txtPrizeIcon_%d" % i)
			lb.text = "x" + MeowUtils._numStr(listPrize[i - 1].getPrize())
			lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT  # Cocos anchor (1, 0.5): the right edges line up
