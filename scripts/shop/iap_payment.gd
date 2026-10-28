## IapPayment — native in-app purchase. Ports the Google flow of src/game/shop/logic/GoogleIAP.js,
## GoogleIAPTransistion.js and PaymentInfo.js, plus the IAP parts of ShopModule.js; the Apple flow, which the JS left
## as a TODO, goes the same way.
## The store plugins are the ZPS Godot plugins (ZTask wiki "Godot Plugins"), as released:
##   - addons/zps_iap (Play Billing), used through its wrapper ZpsIap
##   - addons/AppleIapPlugin (StoreKit), used through its wrapper AppleIap behind AppleStore below, which gives it
##     the ZpsIap shape
## Flow, one native channel per platform (android: IAP_GOOGLE, ios: IAP_APPLE):
##   1. At login SHOP_GOOGLE_IAP_PACKAGES (key "1A" <-> pack id) arrives, then PAYMENT_IAP_INFO [packageName]. Its JSON
##      {package_name, packages: key -> store product id} gives the product ids, and the plugin loads them.
##   2. buyPackage(key, shopType): IAP_SHOP_TYPE caches the shop type on the server, then the store sheet opens.
##   3. A purchase is queued and saved to user://iap_pending.json, which the JS did not do. SHOP_IAP_VALIDATE then
##      sends [receipt, signature, packageName, shopType]:
##        - Google: the purchase JSON and its signature.
##        - Apple: the base64 app receipt and "" (server AsyncIAP.validateApple).
##      The queue head is resent every 10 s until its answer arrives.
##   4. The answer, byte 1 = ok, -1 = fail (the popup), consumes the Google purchase or finishes the Apple
##      transaction either way, as the JS does. The reward comes in SHOP_BUY_INFO.
##   5. After the products load (each login), the store's unfinished purchases are replayed and validated again:
##      Google query_purchases, Apple verify_incomplete_purchase.
## A Node under the root, so the plugin wrappers (Nodes) and the retry timer run.
class_name IapPayment
extends Node

const LOGTAG := "[IAP]"
const PENDING_FILE := "user://iap_pending.json"
const VALIDATE_RESEND_SEC := 10.0  # CONSTANTS.IAP_PROCESS_TIMEOUT
const RESULT_OK := 1

static var _instance: IapPayment = null
## tests: the channel of a native build on desktop (-1: by the platform)
static var testChannel := -1

var _native: Node = null  # ZpsIap / AppleStore (or a test fake with the same API)
var _products: Dictionary = {}  # pack key ("1A") -> store product id
var _transactions: Array = []  # {id, productId, receipt, sign, token, shopType}: waiting for SHOP_IAP_VALIDATE
var _intents: Dictionary = {}  # store product id -> shop type of a purchase started here
var _lockValidate := false
var _sentAt := 0.0
var _buying := false
var _queriedPending := false


static func getInstance() -> IapPayment:
	if _instance == null or not is_instance_valid(_instance):
		_instance = IapPayment.new()
		_instance.name = "IapPayment"
		var root := (Engine.get_main_loop() as SceneTree).root
		root.add_child.call_deferred(_instance)
	return _instance


func _init() -> void:
	_load()


## the native channel of this platform (-1: none, desktop / web)
static func nativeChannel() -> int:
	if testChannel >= 0:
		return testChannel
	if OS.has_feature("android"):
		return ShopConstant.CHANNEL.IAP_GOOGLE
	if OS.has_feature("ios"):
		return ShopConstant.CHANNEL.IAP_APPLE
	return -1


## the shop shows an IAP channel only when this build can pay on it (its platform and the store plugin is in)
static func isChannelAvailable(channel: int) -> bool:
	if channel != nativeChannel():
		return false
	if testChannel >= 0:
		return true
	return Engine.has_singleton("zps_iap") if channel == ShopConstant.CHANNEL.IAP_GOOGLE \
		else Engine.has_singleton("AppleIapPlugin")


## tests: a fake store with the ZpsIap API (init_iap / buy / consume / finish_transaction / query_purchases /
## verify_incomplete_purchase / get_local_price + signals purchased / purchase_failed / products_ready)
func setNative(native: Node) -> void:
	_native = native
	_connectNative()


func _createNative() -> void:
	if _native != null:
		return
	var channel := nativeChannel()
	if channel == ShopConstant.CHANNEL.IAP_GOOGLE:
		_native = ZpsIap.new()
	elif channel == ShopConstant.CHANNEL.IAP_APPLE:
		_native = AppleStore.new()
	else:
		return
	_native.name = "store"
	_connectNative()  # before add_child: the wrapper may emit as it enters the tree
	add_child(_native)


func _connectNative() -> void:
	_native.purchased.connect(_onPurchased)
	_native.purchase_failed.connect(_onPurchaseFailed)
	_native.products_ready.connect(_onProductsReady)


# ──────────────────────── Config (PAYMENT_IAP_INFO) ────────────────────────

## after SHOP_GOOGLE_IAP_PACKAGES: ask the store product ids of this app (ShopModule.js, android only there)
func onIapPackages() -> void:
	ShopModule.getInstance().cmdSendIapInfo(GC.getPackageName())


## PAYMENT_IAP_INFO: {package_name, packages: {key: product id}, license_key (old pluginx only)}
func onIapInfo(json: String) -> void:
	var cfg = JSON.parse_string(json)
	if not (cfg is Dictionary) or not (cfg.get("packages") is Dictionary):
		print(LOGTAG, " bad iap info: ", json.left(200))
		return
	_products = {}
	for key in cfg["packages"]:
		_products[str(key)] = str(cfg["packages"][key])
	print(LOGTAG, " %d products for %s" % [_products.size(), cfg.get("package_name", "")])
	_queriedPending = false
	_createNative()
	if _native:
		_native.init_iap(_products.values())
	_processQueue()


func getProductId(productKey: String) -> String:
	return str(_products.get(productKey, ""))


## the store's price text of a pack (local currency), "" before the products load / without a store
static func localPriceOf(packId: String) -> String:
	return _instance.getLocalPrice(packId) if _instance != null and is_instance_valid(_instance) else ""


func getLocalPrice(packId: String) -> String:
	if _native == null:
		return ""
	var productId := getProductId(ShopModuleData.getInstance().packId2ProductKey(packId))
	return str(_native.get_local_price(productId)) if productId != "" else ""


# ──────────────────────── Buy ────────────────────────

## buyGoogleIapPackage(productKey, shopType) -> requestPayProduct: false when the product is unknown
func buyPackage(productKey: String, shopType: int) -> bool:
	var productId := getProductId(productKey)
	if productId == "" or _native == null:
		print(LOGTAG, " no product for key '%s'" % productKey)
		PopupManager.inform(Localization.text("popup_invalid_product_id"), "emo_9.png")
		return false
	if _buying:
		return false
	_buying = true
	ShopModule.getInstance().sendCacheIAPShopType(productKey, shopType)
	_intents[productId] = shopType
	_save()
	if _native.has_method("set_user_ids"):
		_native.set_user_ids(str(LobbyModule.getInstance().myUserInfo.get("userId", "")))
	var r = _native.buy(productId)
	if r is Dictionary and int(r.get("status", 0)) != 0:
		print(LOGTAG, " buy %s did not start: %s" % [productId, r])
		_buying = false
		_intents.erase(productId)
		_save()
		ShopModule.getInstance().showPopupBuyFailed()
		return false
	return true


func _onPurchaseFailed(code: int, message: String) -> void:
	print(LOGTAG, " purchase failed %d %s" % [code, message])
	_buying = false  # cancel / fail: no popup (GoogleIAP.onPayResult)


## a new purchase, or one the store replays (unconsumed / unfinished): to the validate queue
func _onPurchased(p: Dictionary) -> void:
	_buying = false
	var productId := str(p.get("product_id", ""))
	var t := {"productId": productId, "shopType": int(_intents.get(productId, ShopConstant.SHOP_TYPE.SHOP_UNKNOWN))}
	if nativeChannel() == ShopConstant.CHANNEL.IAP_APPLE:
		t["id"] = str(p.get("transaction_id", ""))
		t["receipt"] = str(p.get("receipt_base64", ""))
		t["sign"] = ""
		t["token"] = ""
		if t["receipt"] == "":  # a restored non-consumable has no receipt here: nothing to validate
			_native.finish_transaction(productId)
			return
	else:
		t["token"] = str(p.get("purchase_token", ""))
		t["id"] = str(p.get("order_id", "")) if str(p.get("order_id", "")) != "" else t["token"]
		t["receipt"] = str(p.get("original_json", ""))
		t["sign"] = str(p.get("signature", ""))
	for q in _transactions:
		if q["id"] == t["id"]:
			return
	print(LOGTAG, " purchased %s (%s), shop type %d" % [productId, t["id"], t["shopType"]])
	_transactions.append(t)
	_save()
	_processQueue()


# ──────────────────────── Validate (SHOP_IAP_VALIDATE) ────────────────────────

func _processQueue() -> void:
	if _transactions.is_empty() or _lockValidate or not Net.isConnected():
		return
	var t: Dictionary = _transactions[0]
	_lockValidate = true
	_sentAt = Time.get_ticks_msec() / 1000.0
	ShopModule.getInstance().cmdSendShopIapValidateRequest(t["receipt"], t["sign"], GC.getPackageName(), t["shopType"])


## updateProcessIAPTransistions: the head is sent again when no answer came within VALIDATE_RESEND_SEC
func _process(_delta: float) -> void:
	if _transactions.is_empty():
		return
	if _lockValidate and Time.get_ticks_msec() / 1000.0 - _sentAt > VALIDATE_RESEND_SEC:
		_lockValidate = false
	_processQueue()


## onGoogleIAPValidateResponse: the head's answer; consumed / finished either way, the reward is SHOP_BUY_INFO
func onValidateResponse(result: int) -> void:
	SystemManager.hideProcessing()
	_lockValidate = false
	if _transactions.is_empty():
		return
	var t: Dictionary = _transactions.pop_front()
	print(LOGTAG, " validate %s: %d" % [t["id"], result])
	if result != RESULT_OK:
		ShopModule.getInstance().showPopupBuyFailed()
	if _native:
		if t["token"] != "":
			_native.consume(t["token"])
		else:
			_native.finish_transaction(t["productId"])
	_intents.erase(t["productId"])
	_save()
	_processQueue()


## the products are in: replay the purchases the store still holds (once per login)
func _onProductsReady(_ids: Array) -> void:
	if _queriedPending or _native == null:
		return
	_queriedPending = true
	if nativeChannel() == ShopConstant.CHANNEL.IAP_APPLE:
		_native.verify_incomplete_purchase()
	else:
		_native.query_purchases()


## ShopModule.reset (disconnect): the answer of a request in flight is lost, the head goes again after login
static func resetValidate() -> void:
	if _instance != null and is_instance_valid(_instance):
		_instance._lockValidate = false


func getPendingCount() -> int:
	return _transactions.size()


# ──────────────────────── Disk ────────────────────────

func _save() -> void:
	var f := FileAccess.open(PENDING_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"transactions": _transactions, "intents": _intents}))


func _load() -> void:
	if not FileAccess.file_exists(PENDING_FILE):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PENDING_FILE))
	if not (d is Dictionary):
		return
	if d.get("transactions") is Array:
		for t in d["transactions"]:
			if t is Dictionary and t.has("id") and t.has("receipt"):
				t["shopType"] = int(t.get("shopType", 0))
				_transactions.append(t)
	if d.get("intents") is Dictionary:
		for k in d["intents"]:
			_intents[str(k)] = int(d["intents"][k])


## AppleIap (the plugin's wrapper: pay / finish_transaction by product id, signals pay_succeeded / pay_failed /
## products_received) with the ZpsIap calls and signals IapPayment uses
class AppleStore extends Node:
	signal purchased(purchase: Dictionary)
	signal purchase_failed(code: int, message: String)
	signal products_ready(ids: Array)

	var _iap := AppleIap.new()

	func _init() -> void:
		_iap.name = "AppleIap"
		_iap.products_received.connect(func(products: Array):
			products_ready.emit(products.map(func(p): return str(p.get("product_id", "")))))
		_iap.products_request_failed.connect(func(error: String):
			print(LOGTAG, " apple products failed: ", error))
		_iap.pay_succeeded.connect(func(productId: String, transactionId: String, receipt: String):
			purchased.emit({"product_id": productId, "transaction_id": transactionId, "receipt_base64": receipt}))
		_iap.pay_failed.connect(func(productId: String, error: String):
			purchase_failed.emit(-1, "%s %s" % [productId, error]))
		# a consumable is never restored; finish one so it does not come back on every launch
		_iap.pay_restored.connect(func(productId: String): _iap.finish_transaction(productId))
		add_child(_iap)

	func init_iap(productIds: Array) -> bool:
		_iap.request_products(productIds)
		return _iap.is_platform_supported()

	func buy(productId: String) -> Dictionary:
		if not _iap.is_platform_supported():
			return {"status": 1, "message": "AppleIapPlugin not loaded"}
		_iap.pay(productId)
		return {"status": 0}

	func finish_transaction(productId: String) -> void:
		_iap.finish_transaction(productId)

	func verify_incomplete_purchase() -> void:
		_iap.verify_incomplete_purchase()

	func get_local_price(productId: String) -> String:
		return _iap.get_product_price(productId)
