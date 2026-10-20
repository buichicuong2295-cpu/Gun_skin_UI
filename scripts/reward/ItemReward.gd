## ItemReward — ported from src/reward-item/view/ItemReward.js (layout Res.ITEM_REWARD_CCS)
## Item icon with a slowly spinning highlight and "xN" amount. Zero-size node, origin = the item centre.
class_name ItemReward
extends BaseNode

var _id: int = 0
var _amount: float = 0
var _pressedCallback: Callable
var _imgHighlightBg: Control
var _imgBgr: Control
var _imageGift: Control
var _labelGiftAmount: Label
var _giftBox := Vector2.ZERO  # _imageGift's layout size (reloadImg container)


static func create() -> ItemReward:
	var r := ItemReward.new()
	r.syncAllChild(Res.ITEM_REWARD_CCS)
	r.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(r._rootNode)
	r._imgHighlightBg = r.ui("_imgHighlightBg")
	r._imgBgr = r.ui("_imgBgr")
	r._imageGift = r.ui("_imageGift")
	r._labelGiftAmount = r.ui("_labelGiftAmount")
	r._giftBox = r._imageGift.size
	r._labelGiftAmount.text = "0"
	r._imgBgr.visible = false
	return r


func _ready() -> void:
	# meow.action.rotateForever: 360 degrees every 12 s
	var t := _imgHighlightBg.create_tween().set_loops()
	t.tween_property(_imgHighlightBg, "rotation_degrees", 360.0, 12).from(0.0)


func setID(itemID) -> void:
	_id = int(itemID) if itemID != null else 0
	var itemFile := ItemUtils.getItemImage(_id)
	if itemFile == "":
		return
	reloadImg(_imageGift, itemFile, _giftBox, 0)


func setAmount(itemAmount) -> void:
	_amount = float(itemAmount) if itemAmount != null else 0.0
	var prefix := "x" if _id > 0 else ""
	_labelGiftAmount.text = prefix + MeowUtils.formatNumber(_amount, 4, true)  # StrUtils.formatNumber (comma form)


func setItem(itemID: int, amount: float) -> void:
	setID(itemID)
	setAmount(amount)


func getID() -> int: return _id
func getAmount() -> float: return _amount


func setBgrVisible(v: bool) -> void:
	_imgHighlightBg.visible = v


func setTxtAmountFontSize(fontSize: int) -> void:
	LabelStyle.setFontSize(_labelGiftAmount, fontSize)


## reloadImageTexture then shrink the content (not the scale) to fit the container
func reloadImg(widget: Control, res: String, container: Vector2, margin: float) -> void:
	Utility.reloadImageTexture(widget, res)
	var cs := widget.size
	if cs.x <= 0 or cs.y <= 0:
		return
	var s: float = min((container.x - margin) / cs.x, (container.y - margin) / cs.y)
	if s < 1.0:
		UIUtils.setCocosWidth(widget, cs.x * s)
		UIUtils.setCocosHeight(widget, cs.y * s)


func setImgBgVisible(v: bool) -> void:
	_imgBgr.visible = v


func getImgBgSize() -> Vector2:
	return _imgBgr.size


func setPressedCallback(callback: Callable) -> void:
	_pressedCallback = callback
	if callback.is_valid():
		GameUtils.initPressableWidget(_imageGift, func():
			if _pressedCallback.is_valid():
				_pressedCallback.call(self, _id))
