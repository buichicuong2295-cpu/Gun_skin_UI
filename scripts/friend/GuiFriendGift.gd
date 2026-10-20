## GuiFriendGift — ported from src/game/friend/ui/GuiFriendGift.js (layout Res.GFriendGift)
## Small popup over a friend's gift button: send a heart or a ring (free from my inventory when I have some, else its
## gold price). Any tap closes it. The node's origin is the panel centre.
class_name GuiFriendGift
extends BaseNode

const IID := ItemConstants.ITEM_ID

var _id := -111
var _nHearts := 0
var _nRings := 0
var _tween: Tween = null


func _init() -> void:
	super()
	syncAllChild(Res.GFriendGift)
	for n in ["labelHeartFree", "labelRingFree"]:
		(ui(n) as Label).text = Localization.text("txt_free")
		TextUtils.fitTextWidth(ui(n), (ui("btnHeart") as Control).size.x - 10)
	for n in ["labelHeartPrice", "labelRingPrice"]:
		Utility._settings(ui(n)).font = Utility.getNumberFont()
	setHeartFreeEnabled(false)
	setRingFreeEnabled(false)


## any tap closes it (listener that does not swallow)
func _input(e: InputEvent) -> void:
	if visible and e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		runActionDisappear.call_deferred()


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnHeart"):
		FriendModule.getInstance().sendFriendGiveGiftRequest(_id, FriendModule.GIFT_HEART)
	elif sender == ui("btnRing"):
		FriendModule.getInstance().sendFriendGiveGiftRequest(_id, FriendModule.GIFT_RING)


static func _price(id: int) -> int:
	return int(LobbyModule.getInstance().getGameItem(id).get("prizeByChannel", 0))


static func _owned(id: int) -> int:
	var d := ItemsManager.getInstance().getItemInventory(id)
	return int(d.getAmount()) if d else 0


func refresh() -> void:
	(ui("labelHeartPrice") as Label).text = MeowUtils.formatNumber(_price(IID.HEART), 13, true)
	(ui("labelRingPrice") as Label).text = MeowUtils.formatNumber(_price(IID.RING), 13, true)
	setNumHearts(_owned(IID.HEART))
	setNumRing(_owned(IID.RING))
	setHeartFreeEnabled(_nHearts > 0)
	setRingFreeEnabled(_nRings > 0)


func setFriendId(id: int) -> void:
	_id = id


func setNumHearts(n: int) -> void:
	_nHearts = n
	(ui("labelNumHearts") as Label).text = "x" + str(n)


func setNumRing(n: int) -> void:
	_nRings = n
	(ui("labelNumRings") as Label).text = "x" + str(n)


func setHeartFreeEnabled(free: bool) -> void:
	for n in ["labelNumHearts", "imageHeartFree", "labelHeartFree"]:
		ui(n).visible = free
	for n in ["labelHeartPrice", "imageHeartIconGold"]:
		ui(n).visible = not free


func setRingFreeEnabled(free: bool) -> void:
	for n in ["labelNumRings", "imageRingFree", "labelRingFree"]:
		ui(n).visible = free
	for n in ["labelRingPrice", "imageRingIconGold"]:
		ui(n).visible = not free


## ActionGame.windowAppear / windowDisappear on the panel
func runActionAppear(_node = null, _callback: Callable = Callable()) -> void:
	visible = true
	var p: Control = ui("imagePannel")
	if _tween:
		_tween.kill()
	p.scale = Vector2(0.3, 0.3)
	_tween = p.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(p, "scale", Vector2.ONE, 0.35)


func runActionDisappear() -> void:
	if not visible:
		return
	var p: Control = ui("imagePannel")
	if _tween:
		_tween.kill()
	_tween = p.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_property(p, "scale", Vector2(0.3, 0.3), 0.2)
	_tween.tween_callback(func(): visible = false)


## the item flies up from its icon: -1 when it came from the inventory, else -price gold
func runActionGiftItemSent(itemId: int) -> void:
	var heart := itemId == IID.HEART
	var btn: Control = ui("btnHeart" if heart else "btnRing")
	var icon: Control = ui("imageIconHeart" if heart else "imageIconRing")
	var owned := _nHearts if heart else _nRings
	var node := GuiRewardNode.new()
	btn.add_child(node)
	node.position = icon.position + icon.size * 0.5
	if owned > 0:
		if heart:
			setNumHearts(owned - 1)
		else:
			setNumRing(owned - 1)
		node.setIcon("common_small_heart.png" if heart else "common_small_ring.png")
		node.setReward(-1)
	else:
		node.setReward(-_price(itemId))
	node.runActionFly()
