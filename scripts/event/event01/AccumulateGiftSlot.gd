## AccumulateGiftSlot — ported from src/game/event/event01/ui/accumulateGiftSlot.js (layout Res.EVENT01_GIFT_SLOT)
## One gift of a milestone; holding a finger on it shows the VIP item hint, releasing hides it.
class_name AccumulateGiftSlot
extends BaseNode

const IID := ItemConstants.ITEM_ID

var itemID: int = 0
var imageBgr: Control
var spriteBoxItem: Control
var imageIcon: Control
var labelNum: Label


static func create() -> AccumulateGiftSlot:
	var s := AccumulateGiftSlot.new()
	s.syncAllChild(Res.EVENT01_GIFT_SLOT)
	LayoutUtils.freezeAnchors(s._rootNode)
	s.imageBgr = s.ui("imageBgr")
	s.spriteBoxItem = s.ui("spriteBoxItem")
	s.imageIcon = s.ui("imageIcon")
	s.labelNum = s.ui("labelNum")
	s._localize()
	return s


func _localize() -> void:
	LabelStyle.enableOutline(labelNum, Color(0, 0, 0), 1)


## gift: AccumulatePayModule.GiftList
func setInfo(gift) -> void:
	itemID = gift.itemID
	var str := GameUtils.formatTextAmountItem(itemID, gift.amount, 4)
	labelNum.text = str
	LabelStyle.setFontSize(labelNum, getSFont(str.length()))
	Utility.reloadImageTexture(imageIcon, getImage(itemID))
	var s: float = min(spriteBoxItem.size.x / imageIcon.size.x, spriteBoxItem.size.y / imageIcon.size.y) \
		if imageIcon.size.x > 0 and imageIcon.size.y > 0 else 1.0
	if s < 1.0:
		imageIcon.scale = Vector2(s, s)
	initTouchEvent()


static func getImage(id: int) -> String:
	match id:
		IID.BUFF_25: return "icon_buff25.png"
		IID.BUFF_50: return "icon_buff50.png"
		IID.BUFF_100: return "icon_buff100.png"
		IID.BOMB_5: return "icon_bombx5.png"
		IID.EVENT_HUD: return "Item_Avatar_VIP.png"
		IID.EVENT_RAINBOW: return "Item_Bullet_VIP.png"
		IID.EVENT_SUN: return "Item_Bullet_VIP_SUN.png"
		IID.GEM: return "common_diamond.png"
		IID.GOLD: return "common_gold.png"
		IID.BAT_WINGS: return "bat_wing_icon.png"
		IID.MEDAL: return "icon_medal.png"
		IID.GEM_001: return "gem_001.png"
		IID.GEM_002: return "gem_002.png"
		IID.GEM_003: return "gem_003.png"
		IID.GEM_004: return "gem_004.png"
		IID.GEM_005: return "gem_005.png"
		IID.GEM_006: return "gem_006.png"
		IID.GEM_007: return "gem_007.png"
	return ItemUtils.getItemImage(id)


static func getSFont(length: int) -> int:
	var r := 5.0 / length
	if r >= 1:
		return 20
	return int(floor(20 * r))


## TOUCH_ONE_BY_ONE (swallow) on imageBgr: show the hint while held
func initTouchEvent() -> void:
	if imageBgr.has_meta(&"_touch"):
		return
	imageBgr.set_meta(&"_touch", true)
	imageBgr.mouse_filter = Control.MOUSE_FILTER_STOP
	imageBgr.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				showHint()
			else:
				removeHint())


func showHint() -> void:
	var c := imageBgr.get_global_transform() * (imageBgr.size * 0.5)
	AccumulatePayModule.getInstance().showHintVip(c, itemID, getImage(itemID))


func removeHint() -> void:
	AccumulatePayModule.getInstance().removeHintItemVip()
