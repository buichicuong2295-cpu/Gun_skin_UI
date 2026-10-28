## IAP (IapPayment) offline with a fake store and a fake socket:
##   - SHOP_GOOGLE_IAP_PACKAGES -> PAYMENT_IAP_INFO [packageName], whose JSON loads the store products, then the
##     unconsumed purchases are queried.
##   - Buy: the shop type is cached on the server (IAP_SHOP_TYPE), then the store opens.
##   - The purchase sends SHOP_IAP_VALIDATE [purchase JSON, signature, packageName, shop type], resent after 10 s.
##   - The answer consumes the purchase (ok or fail; a failure also shows the buy-failed popup).
##   - A purchase whose answer never came is still on disk for the next run.
##   - Apple: the base64 receipt + "" go out, the answer finishes the transaction.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_iap.gd
extends Node

const CHANNEL := ShopConstant.CHANNEL

var _fail := 0
var _net: _FakeClient = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


## the server's packet: [controller, cmd (short), error] + payload
static func _packet(cmd: int, payload: PackedByteArray) -> PackedByteArray:
	return PackedByteArray([1, cmd >> 8, cmd & 255, 0]) + payload


static func _str(s: String) -> PackedByteArray:
	var b := s.to_utf8_buffer()
	return PackedByteArray([b.size() >> 8, b.size() & 255]) + b


func _receive(cmd: int, payload: PackedByteArray) -> void:
	ShopModule.getInstance().onGameMessage(cmd, _packet(cmd, payload))


func _validates() -> Array:
	return _net.sent.filter(func(p): return p.getCmdId() == PacketId.SHOP_IAP_VALIDATE)


func run() -> int:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(IapPayment.PENDING_FILE))
	var oldClient = Net._client
	_net = _FakeClient.new()
	Net._client = _net
	Net._isConnected = true
	Net._loginSuccess = true
	IapPayment.testChannel = CHANNEL.IAP_GOOGLE
	var cheatPay := CheatModule.getInstance().getCheatPay()
	CheatModule.getInstance().setCheatPay(false)  # non-live cheat pay fakes the purchase instead of the store
	var iap := IapPayment.getInstance()
	var store := _FakeStore.new()
	iap.setNative(store)
	add_child(store)
	await get_tree().process_frame
	_check("the shop keeps the store's channel, not the other one",
		IapPayment.isChannelAvailable(CHANNEL.IAP_GOOGLE) and not IapPayment.isChannelAvailable(CHANNEL.IAP_APPLE))

	# config
	_receive(PacketId.SHOP_GOOGLE_IAP_PACKAGES, PackedByteArray([1]) + _str("1A") + _str("pack_1"))
	var info = _net.find(PacketId.PAYMENT_IAP_INFO)
	_check("1309 -> PAYMENT_IAP_INFO with the package name", info != null and info.packageName == GC.getPackageName())
	_receive(PacketId.PAYMENT_IAP_INFO, _str(JSON.stringify({"package_name": GC.getPackageName(),
		"packages": {"1A": "ica.pack1"}})))
	_check("the store loads the product ids", store.initIds == ["ica.pack1"])
	_check("product id by key", iap.getProductId("1A") == "ica.pack1")
	store.products_ready.emit(["ica.pack1"])
	_check("unconsumed purchases queried once the products are in", store.queried == 1)
	store.products_ready.emit(["ica.pack1"])
	_check("queried once per login", store.queried == 1)
	var pack := PaymentPackageInfo.new()
	pack.idIAP = "pack_1"
	pack.price = 1.99
	_check("an IAP pack shows the store price", pack.getPriceText() == "25.000 ₫")

	# buy
	PaymentQuickPayAPI.payIAP(pack, CHANNEL.IAP_GOOGLE, ShopConstant.SHOP_TYPE.SHOP_GOLD)
	_check("the shop type is cached on the server first", _net.find(ProtoCmd.IAP_SHOP_TYPE) != null)
	_check("the store sheet opens for the product", store.bought == ["ica.pack1"])
	PaymentQuickPayAPI.payIAP(pack, CHANNEL.IAP_GOOGLE, ShopConstant.SHOP_TYPE.SHOP_GOLD)
	_check("no second sheet while one is open", store.bought.size() == 1)
	var json := JSON.stringify({"orderId": "GPA.1", "productId": "ica.pack1", "purchaseToken": "tok1"})
	store.purchased.emit({"product_id": "ica.pack1", "purchase_token": "tok1", "order_id": "GPA.1",
		"original_json": json, "signature": "sig1"})
	var v: Array = _validates()
	_check("validate sent: purchase JSON, signature, package, shop type", v.size() == 1 and v[0].receiptData == json
		and v[0].sign == "sig1" and v[0].packageName == GC.getPackageName()
		and v[0].shopType == ShopConstant.SHOP_TYPE.SHOP_GOLD)
	_check("the purchase is saved on disk", IapPayment.new().getPendingCount() == 1)
	store.purchased.emit({"product_id": "ica.pack1", "purchase_token": "tok1", "order_id": "GPA.1",
		"original_json": json, "signature": "sig1"})
	await get_tree().process_frame
	_check("the same order replayed is queued once", iap.getPendingCount() == 1 and _validates().size() == 1)
	iap._sentAt -= IapPayment.VALIDATE_RESEND_SEC + 1
	await get_tree().process_frame
	_check("no answer in 10 s: sent again", _validates().size() == 2)
	_receive(PacketId.SHOP_IAP_VALIDATE, PackedByteArray([1, 0]))
	_check("ok: consumed, queue empty, nothing on disk", store.consumed == ["tok1"] and iap.getPendingCount() == 0
		and IapPayment.new().getPendingCount() == 0)

	# failure: consumed too, the popup
	store.purchased.emit({"product_id": "ica.pack1", "purchase_token": "tok2", "order_id": "GPA.2",
		"original_json": "{}", "signature": "s"})
	_check("a replayed purchase (no intent) goes as shop type unknown",
		_validates().back().shopType == ShopConstant.SHOP_TYPE.SHOP_UNKNOWN)
	_receive(PacketId.SHOP_IAP_VALIDATE, PackedByteArray([0xFF]))
	await get_tree().process_frame
	_check("fail: consumed too (the buy-failed popup)", store.consumed == ["tok1", "tok2"] and iap.getPendingCount() == 0)

	# disconnect before the answer: resent after login
	store.purchased.emit({"product_id": "ica.pack1", "purchase_token": "tok3", "order_id": "GPA.3",
		"original_json": "{}", "signature": "s"})
	var sentBefore := _validates().size()
	Net._isConnected = false
	ShopModule.getInstance().reset()
	await get_tree().process_frame
	_check("offline: nothing sent", _validates().size() == sentBefore)
	Net._isConnected = true
	await get_tree().process_frame
	_check("back online: sent again", _validates().size() == sentBefore + 1)
	_receive(PacketId.SHOP_IAP_VALIDATE, PackedByteArray([1]))

	# Apple
	IapPayment.testChannel = CHANNEL.IAP_APPLE
	var apple := _FakeStore.new()
	iap._native = null
	iap.setNative(apple)
	add_child(apple)
	_receive(PacketId.PAYMENT_IAP_INFO, _str(JSON.stringify({"packages": {"1A": "com.mpt.ica.pack1"}})))
	apple.products_ready.emit(["com.mpt.ica.pack1"])
	_check("ios: unfinished transactions replayed", apple.verified == 1)
	PaymentQuickPayAPI.payIAP(pack, CHANNEL.IAP_APPLE, ShopConstant.SHOP_TYPE.SHOP_OFFER)
	apple.purchased.emit({"product_id": "com.mpt.ica.pack1", "transaction_id": "1000", "receipt_base64": "QUJD",
		"platform": "ios"})
	v = _validates()
	_check("ios validate: base64 receipt, empty signature, shop type", v.back().receiptData == "QUJD"
		and v.back().sign == "" and v.back().shopType == ShopConstant.SHOP_TYPE.SHOP_OFFER)
	_receive(PacketId.SHOP_IAP_VALIDATE, PackedByteArray([1]))
	_check("ios ok: the transaction finished", apple.finished == ["com.mpt.ica.pack1"])

	# AppleStore: the plugin wrapper AppleIap's signals in the ZpsIap shape
	var appleStore := IapPayment.AppleStore.new()
	add_child(appleStore)
	var got := []
	appleStore.purchased.connect(func(p: Dictionary): got.append(p))
	appleStore.products_ready.connect(func(ids: Array): got.append(ids))
	appleStore._iap.products_received.emit([{"product_id": "com.mpt.ica.pack1", "local_price": "25.000 ₫"}])
	appleStore._iap.pay_succeeded.emit("com.mpt.ica.pack1", "1001", "QUJD")
	_check("AppleStore: products_received -> products_ready ids, pay_succeeded -> purchased",
		got.size() == 2 and got[0] == ["com.mpt.ica.pack1"] and got[1].get("receipt_base64") == "QUJD"
		and got[1].get("transaction_id") == "1001")
	_check("AppleStore without the plugin (desktop): buy does not start", int(appleStore.buy("x").get("status")) != 0)
	appleStore.queue_free()

	IapPayment.testChannel = -1
	CheatModule.getInstance().setCheatPay(cheatPay)
	Net._client = oldClient
	Net._isConnected = false
	Net._loginSuccess = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(IapPayment.PENDING_FILE))
	return _fail


## the ZpsIap API (IapPayment.AppleStore gives AppleIap the same)
class _FakeStore extends Node:
	signal purchased(purchase: Dictionary)
	signal purchase_failed(code: int, message: String)
	signal products_ready(ids: Array)

	var initIds: Array = []
	var bought: Array = []
	var consumed: Array = []
	var finished: Array = []
	var queried := 0
	var verified := 0

	func init_iap(ids: Array) -> bool:
		initIds = ids
		return true

	func buy(id: String) -> Dictionary:
		bought.append(id)
		return {"status": 0}

	func consume(token: String) -> void:
		consumed.append(token)

	func finish_transaction(id: String) -> void:
		finished.append(id)

	func get_local_price(id: String) -> String:
		return "25.000 ₫" if id != "" else ""

	func query_purchases() -> void:
		queried += 1

	func verify_incomplete_purchase() -> void:
		verified += 1


class _FakeClient extends GsnClient:
	var sent: Array = []

	func send(packet: OutPacket) -> void:
		sent.append(packet)

	func poll() -> void:
		pass

	func disconnectNow() -> void:
		pass

	func find(cmdId: int) -> OutPacket:
		for i in range(sent.size() - 1, -1, -1):
			if sent[i].getCmdId() == cmdId:
				return sent[i]
		return null
