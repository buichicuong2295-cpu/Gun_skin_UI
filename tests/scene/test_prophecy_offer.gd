## Prophecy, the Xin Xam offer (offline): PERSONALIZED_OFFER_LIST (placement filter, price 0 dropped, another
## placement ignored) -> the offer icon of ProphecyLayer (countdown), the tap -> ProphecyOfferPopup (the reward, the
## boss hint, the pay buttons of the gold shop channels, the Gold / Gem payment reward), the reward choice and a
## server reject (SELECT_PAYMENT_REWARD), a ZLP pay (the payment waits), the payment callback (wrong price / right
## price), the CLAIM (the popup closes, the icon goes), the freemode session end auto popup, an empty list.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_prophecy_offer.gd [shot_dir|-]
extends Node

const IID := ItemConstants.ITEM_ID
const CH := ShopConstant.CHANNEL

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return ProphecyManager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, type, msg))


func _offer(id: int, price: float, placement: String = ProphecyManager.OFFER_PLACEMENT) -> Dictionary:
	return {"offerID": id, "placement": placement, "price": price, "priceVnd": int(price),
		"expiresAtMillis": int(Time.get_unix_time_from_system() * 1000) + 3 * 3600 * 1000 + 5000,
		"rewards": [{"itemId": IID.BUFF_GOLDEN_CARP_PRIZE2, "amount": 2}],
		"paymentRewardItemIds": [IID.GOLD, IID.GEM], "selectedPaymentRewardItemId": IID.GOLD}


func _list(placement: String, offers: Array) -> bool:
	return _send(ProtoCmd.PERSONALIZED_OFFER_LIST, "payment.ResponsePersonalizedOfferList",
		{"placement": placement, "offers": offers})


## a shop channel with packs (gold: price * 10, gems: price / 100)
func _channel(ch: int, shopType: int, prices: Array) -> PaymentChannelInfo:
	var c := PaymentChannelInfo.new()
	c.channel = ch
	c.setShopType(shopType)
	for price in prices:
		var p := PaymentPackageInfo.new()
		p.channel = ch
		p.price = price
		p.amount = price * 10 if shopType == ShopConstant.SHOP_TYPE.SHOP_GOLD else price / 100
		p.shopType = shopType
		c.addPack(p)
	c.initChannelGifts()
	c.sortPackByPrice()
	return c


func _seedShops() -> void:
	var sm := ShopModule.getInstance()
	for t in [ShopConstant.SHOP_TYPE.SHOP_GOLD, ShopConstant.SHOP_TYPE.SHOP_DIAMOND]:
		var channels := [_channel(CH.ZLP, t, [20000.0, 50000.0, 100000.0]), _channel(CH.ATM, t, [22000.0, 100000.0]),
			_channel(CH.SMS, t, [20000.0, 50000.0])]
		var d: ShopModuleData = sm.getCacheShopData(t)
		d.setListChannelsData(channels)
		d.setDefaultChannel(CH.ZLP)
		d.setShopType(t)
	var prophecy := ProphecyManager.getInstance().getShopData()
	prophecy.setListChannelsData([_channel(CH.ATM, ShopConstant.SHOP_TYPE.SHOP_PROPHECY, [20000.0, 50000.0])])
	prophecy.setDefaultChannel(CH.ATM)


func _info() -> Dictionary:
	var packs := {1: {"price": 20000.0, "pointPerRoll": 2, "bonusFactor2": 1.5, "minBuffType": 1, "maxBuffType": 2}}
	return {"limitPerDay": 3, "todayCount": 0, "gemRollCount": 0, "defaultRollId": 1, "currentAccumulate": 0,
		"milestones": [{"id": 1, "itemId": IID.GOLD, "amount": 1000, "accumulateReq": 10}],
		"buffs": [{"id": IID.BUFF_DRAGON_PRIZE, "type": 1, "effect1": 10, "duration": 3600}], "canRoll": true,
		"timeEnd": int(TimeUtil.now()) + 86400 * 3, "rollPacks": packs, "theme": 0,
		"rewards": [{"itemId": IID.GOLD, "minAmountFactor": 1000, "maxAmountFactor": 5000}], "currencyId": 0,
		"variant": 1, "currentBuffSelected": 0}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var manager := ProphecyManager.getInstance()
	UserData.setBoolFromKey("Prophecy_Tut_" + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)), true)
	# the buff's fish (effect2New): the golden carp + the fish of Than Tai
	LobbyModule.getInstance().getBuffItemMap()[IID.BUFF_GOLDEN_CARP_PRIZE2] = {"effect1": 200, "effect2New": [
		RoomConstants.FishType.GOLDEN_CARP, RoomConstants.FishType.FISH_CATHANTAI]}
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	_send(ProtoCmd.PROPHECY_INFO, "prophecy.ResponseProphecyInfo", _info())
	_seedShops()

	# ── the list ──
	_check("list handled", _list(ProphecyManager.OFFER_PLACEMENT, [_offer(3, 0), _offer(7, 50000.0)]))
	_check("offer (price 0 dropped)", manager.getOffer() != null and int(manager.getOffer()["offerID"]) == 7)
	_list("endless_boss", [])
	_check("another placement: offer kept", manager.getOffer() != null and int(manager.getOffer()["offerID"]) == 7)
	_check("invalid offer: no popup", ProphecyOfferPopup.create({"price": 50000.0, "expiresAtMillis": 1}) == null)

	await _views(manager, scene)

	# ── the freemode session end ──
	manager.notifyFreemodeSessionEnded()
	_check("session end: not ready before the list", not manager.hasSessionEndOfferReady())
	_list(ProphecyManager.OFFER_PLACEMENT, [_offer(9, 50000.0)])
	_check("session end: ready", manager.hasSessionEndOfferReady())
	var closed := [false]
	manager.showSessionEndOfferPopup(scene, func(): closed[0] = true)
	_check("session end: shown once", not manager.hasSessionEndOfferReady())
	await get_tree().create_timer(0.5).timeout
	var popup := scene.get_node_or_null(ProphecyOfferPopup.POPUP_NAME) as ProphecyOfferPopup
	_check("session end popup", popup != null and popup._fromFlow == ProphecyManager.FROM_FLOW.FREEMODE_END)
	await _shot("prophecy_offer_session_end")
	if popup:
		popup._onBtnCloseClicked()
		await get_tree().create_timer(0.6).timeout
	_check("session end: callback", closed[0])

	# ── an empty list: the offer is gone ──
	_list(ProphecyManager.OFFER_PLACEMENT, [])
	_check("empty list: no offer", manager.getOffer() == null)
	manager.clearLogin()
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return _fail


func _views(manager: ProphecyManager, scene: Control) -> void:
	manager._showLayer()
	var layer := manager.getView() as ProphecyLayer
	await get_tree().create_timer(0.6).timeout
	var icon := layer.getOfferIcon() if layer else null
	_check("offer icon", icon != null and icon.getRemainSeconds() > 3 * 3600)
	_check("icon countdown", icon != null and icon._txtTime.text.begins_with("03:00:0"))
	await _shot("prophecy_offer_icon")
	if icon == null:
		return
	icon._onClicked()
	await get_tree().create_timer(0.6).timeout
	var popup := layer.get_node_or_null(ProphecyOfferPopup.POPUP_NAME) as ProphecyOfferPopup
	_check("popup", popup != null and popup._fromFlow == ProphecyManager.FROM_FLOW.MANUAL)
	if popup == null:
		return
	var btns := popup.getNodePay().getButtons()
	_check("pay buttons: a pack >= 50k on each channel", btns.size() == 3 and btns[0].getPack().getPrice() >= 50000.0)
	_check("reward", popup._txtItemQty.text == "x2" and popup._layoutBossHint.get_child_count() == 2)
	var ex := popup.getExchangeIcon()
	_check("payment reward icon (gold, 2 options)", ex != null and ex.getID() == IID.GOLD
		and popup.getExchangeOptions().size() == 2 and popup.getTokens().has(ex))
	await _shot("prophecy_offer_popup")
	# a popup it opens (the ZLP pay confirm) is drawn above it and above the layer's own widgets
	var confirm := PopupManager.showPopupConfirm("popup_confirm_zalo_pay", "pay?", "")
	_check("confirm drawn above the offer popup", confirm != null and _drawnAbove(confirm, popup) and _drawnAbove(popup, icon))
	if confirm:
		confirm.get_parent().remove_child(confirm)
		confirm.queue_free()

	# ── the reward choice: gem; the server rejects it ──
	popup.showPopupExchangeCurrency()
	await get_tree().create_timer(0.5).timeout
	await _shot("prophecy_offer_exchange")
	var gemWidget = null
	for w in popup._changeRewardPopup._options:
		if w.getItemId() == IID.GEM:
			gemWidget = w
	popup._onChangeReward(0, IID.GEM, gemWidget)
	_check("chose gem", int(manager.getOffer()["selectedPaymentRewardItemId"]) == IID.GEM and ex.getID() == IID.GEM)
	_send(ProtoCmd.PERSONALIZED_OFFER_SELECT_PAYMENT_REWARD, "payment.ResponsePersonalizedOfferSelectPaymentReward",
		{"offerID": 7, "paymentRewardItemId": IID.GOLD, "resultCode": 2})
	await get_tree().process_frame
	_check("rejected: back to gold", int(manager.getOffer()["selectedPaymentRewardItemId"]) == IID.GOLD
		and is_instance_valid(ex) and ex.getID() == IID.GOLD)
	popup = layer.get_node_or_null(ProphecyOfferPopup.POPUP_NAME) as ProphecyOfferPopup

	# ── pay (ZLP): the payment waits for the server callback ──
	var zlp = null
	for b in popup.getNodePay().getButtons():
		if b.getChannel() == CH.ZLP:
			zlp = b
	popup._onBtnPayClicked(zlp)
	var pending = manager.getPendingOfferPayment()
	_check("payment pending", pending != null and int(pending["offerID"]) == 7 and float(pending["price"]) == 50000.0)
	manager.onOfferPaymentSuccess(20000)
	_check("wrong price: no claim, pending cleared", manager.getPendingOfferPayment() == null and manager.getOffer() != null)
	manager.beginOfferPayment(7, 50000.0, ProphecyManager.FROM_FLOW.MANUAL)
	manager.onOfferPaymentSuccess(50000)
	_check("right price: claimed (sent)", manager.getPendingOfferPayment() == null)
	_send(ProtoCmd.PERSONALIZED_OFFER_CLAIM, "payment.ResponsePersonalizedOfferClaim", {"offerID": 7, "resultCode": 0})
	await get_tree().create_timer(0.6).timeout
	_check("claimed: no offer, popup closed, icon gone", manager.getOffer() == null
		and layer.get_node_or_null(ProphecyOfferPopup.POPUP_NAME) == null and layer.getOfferIcon() == null)
	layer.queue_free()
	await get_tree().process_frame


## the z a canvas item is sorted with (z_as_relative sums the parents)
func _effectiveZ(n: Node) -> int:
	var z := 0
	while n is CanvasItem:
		z += (n as CanvasItem).z_index
		if not (n as CanvasItem).z_as_relative:
			break
		n = n.get_parent()
	return z


## a drawn over b: a higher z, or the same z and later in the tree
func _drawnAbove(a: Node, b: Node) -> bool:
	var za := _effectiveZ(a)
	var zb := _effectiveZ(b)
	return za > zb or (za == zb and a.is_greater_than(b))
