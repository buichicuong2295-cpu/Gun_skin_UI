## OfferCouponRewardItem — src/game/offer-coupon/OfferCouponRewardItem.js (layout Ccs.OfferCouponRewardItem): a magic
## wand reward (the daily quest rewards, QuestItemWidget; the guild quest popup's coupon info): the wand, its "+N%",
## "xN" (or the duration); tap = callback(self). Zero-size node, origin = the item centre.
class_name OfferCouponRewardItem
extends BaseNode

var _itemId := 0
var _pressedCallback: Callable = Callable()


## OfferCouponRewardItem.create()
static func create() -> OfferCouponRewardItem:
	var item := OfferCouponRewardItem.new()
	item.syncAllChild(Ccs.OfferCouponRewardItem)
	item.name = "OfferCouponRewardItem"
	GameUtils.initPressableWidget(item.ui("_layoutInner"), item._onClicked)
	return item


func getItemId() -> int:
	return _itemId


## the percent from the inventory item (val1); "xN", or the duration of N coupons (1 day each)
func setCoupon(itemId: int, amount: float, useTimeDuration: bool = false) -> void:
	_itemId = itemId
	var inv := LobbyModule.getInstance().getInventoryItem(itemId)
	if inv.is_empty():
		return
	(ui("_txtPercent") as Label).text = "+" + StrUtils._str(inv.get("val1", 0)) + "%"
	(ui("_txtAmount") as Label).text = OfferManager.getInstance().formatCouponDuration(amount) if useTimeDuration \
		else "x" + StrUtils._str(amount)


## UIUtils.fitMin(_root, w, h)
func setDesignSize(sz: Vector2) -> void:
	var root: Control = ui("_root")
	var s := minf(sz.x / root.size.x, sz.y / root.size.y)
	root.scale = Vector2.ONE * s


func hideTxtAmount() -> void:
	ui("_txtAmount").visible = false


func setPressedCallback(cb: Callable) -> void:
	_pressedCallback = cb


func _onClicked() -> void:
	if _pressedCallback.is_valid():
		_pressedCallback.call(self)
