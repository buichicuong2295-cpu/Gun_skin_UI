## IapManager — drop-in wrapper cho Google Play Billing (zps_iap plugin).
##
## Pattern: THIN wrapper over Engine.get_singleton("zps_iap"). Không auto-query
## trong init_iap() — game chủ động gọi query_products() hoặc để buy() tự lazy-
## query khi cache miss (đúng flow mà showcase đã verify hoạt động).
##
## ╔════════════════════════════════════════════════════════════════════════╗
## ║ CÁCH DÙNG                                                              ║
## ╠════════════════════════════════════════════════════════════════════════╣
## ║ 1. Copy file này vào project: res://addons/iap/iap_manager.gd          ║
## ║ 2. Trong scene (vd Shop):                                              ║
## ║      var iap = IapManager.new()                                        ║
## ║      add_child(iap)                                                    ║
## ║      iap.init_iap(["zps.pack1", "zps.pack2"])                          ║
## ║      iap.products_ready.connect(_on_products_ready)                    ║
## ║      iap.purchased.connect(_on_purchased)                              ║
## ║      iap.purchase_failed.connect(_on_purchase_failed)                  ║
## ║ 3. Query khi UI cần price:                                             ║
## ║      iap.query_products()  # or để buy() lazy-query                   ║
## ║ 4. Buy:                                                                ║
## ║      iap.buy("zps.pack1")                                              ║
## ║      → nếu cache chưa có, tự query + retry buy                         ║
## ║ 5. Consume sau khi server grant hàng:                                  ║
## ║      iap.consume(purchase.purchase_token)                              ║
## ╚════════════════════════════════════════════════════════════════════════╝

class_name IapManager
extends Node

const PLUGIN_NAME := "zps_iap"
const PRODUCT_TYPE_INAPP := "inapp"
const PRODUCT_TYPE_SUBS := "subs"


## --- Signals game code connect vào ---

## Query product details trả về thành công. Arg: Array[String] = product IDs
## được Google Play xác nhận.
signal products_ready(available_product_ids: Array)

## Query product details thất bại (network / product chưa publish). Arg:
## response code, debug message, danh sách IDs bị miss.
signal products_failed(code: int, message: String, product_ids: Array)

## User mua thành công, HOẶC init detect 1 pack chưa consume từ session trước.
## Arg: Dictionary purchase với keys product_id, purchase_token, order_id,
## purchase_state, purchase_time, is_acknowledged, is_auto_renewing, quantity,
## signature, original_json.
signal purchased(purchase: Dictionary)

## User hủy hoặc Google Play báo lỗi.
signal purchase_failed(code: int, message: String)

## Consume thành công — pack có thể mua lại.
signal consumed(purchase_token: String)

## Consume lỗi.
signal consume_failed(code: int, message: String, purchase_token: String)

## Acknowledge (subscription / non-consumable) thành công.
signal acknowledged(purchase_token: String)

## Acknowledge lỗi.
signal acknowledge_failed(code: int, message: String, purchase_token: String)

## Billing client low-level events — thường game không cần, expose để debug.
signal plugin_connected()
signal plugin_disconnected()
signal plugin_connect_error(code: int, message: String)


## --- Internal state ---

var _iap: Object = null
var _product_ids: Array[String] = []
var _product_type: String = PRODUCT_TYPE_INAPP
var _is_plugin_available: bool = false

## Pending buy state: nếu buy() cache-miss, lưu product_id lại → khi query xong
## sẽ auto retry. Match theo flow showcase iap_check.gd đã verify hoạt động.
var _pending_buy_product_id: String = ""


## --- Public API ---

## Gọi 1 lần khi init shop / scene _ready. Match cocos flow 1:1:
## - store product IDs qua `set_product_ids` (pipe-separated String — JNI-safe,
##   tương đương cocos configDeveloperInfo listProductId)
## - connect signals
## - auto-query giống cocos onBillingSetupFinished → querySkuDetailsAsync
##
## Trả về true nếu plugin Android available (false trên editor/desktop).
func init_iap(product_ids: Array, product_type: String = PRODUCT_TYPE_INAPP) -> bool:
	if not Engine.has_singleton(PLUGIN_NAME):
		push_warning("[IapManager] Plugin '%s' not available (expected on editor/desktop)." % PLUGIN_NAME)
		_is_plugin_available = false
		return false

	_iap = Engine.get_singleton(PLUGIN_NAME)
	_product_ids.assign(product_ids)
	_product_type = product_type
	_is_plugin_available = true

	# Pass IDs sang Kotlin qua String (an toàn hơn Array[String] — typed array
	# bị Godot JNI marshal silently drop với batch nhiều phần tử, confirmed từ log).
	var joined: String = "|".join(PackedStringArray(_product_ids))
	print("[IapManager] init_iap: set_product_ids joined='%s'" % joined)
	_iap.set_product_ids(joined, "|")

	_connect_plugin_signals()

	# Auto-query giống cocos onBillingSetupFinished. Plugin đã startConnection
	# trong init{} → thường is_ready() == true ngay khi init_iap gọi.
	if _iap.is_ready():
		print("[IapManager] init_iap: plugin ready — querying stored products now")
		query_products()
	else:
		print("[IapManager] init_iap: plugin NOT ready — will query on 'connected' signal")
	return true


## Set obfuscated account ID cho Google Play purchase attribution / anti-fraud.
## Gọi trước buy() nếu game có user ID ổn định (server-side verification).
func set_user_ids(account_id: String, profile_id: String = "") -> void:
	if not _is_plugin_available: return
	_iap.set_obfuscated_account_id(account_id)
	if profile_id != "":
		_iap.set_obfuscated_profile_id(profile_id)


## Trigger query product details cho list đã đăng ký ở init_iap(). Kết quả về
## qua signal `products_ready` hoặc `products_failed`.
##
## Sử dụng `query_stored_products` (stored IDs Kotlin-side) thay cho
## `query_product_details(Array[String])` — typed array marshal không reliable
## qua JNI; stored-IDs pattern tương đương cocos querySkuDetailsAsync.
func query_products() -> void:
	if not _is_plugin_available:
		print("[IapManager] query_products: plugin not available — skip")
		return
	if _product_ids.is_empty():
		push_warning("[IapManager] query_products called but no product IDs — call init_iap() first")
		return
	print("[IapManager] query_products: calling query_stored_products type=%s" % _product_type)
	_iap.query_stored_products(_product_type)


## Query lại purchases user đã mua (restore flow). Kết quả dispatch qua
## `purchased` cho mỗi purchase.
func query_purchases() -> void:
	if not _is_plugin_available: return
	_iap.query_purchases(_product_type)


## Launch purchase flow. Behavior:
## - Cache HIT: call plugin.purchase() ngay, Google Play UI show.
## - Cache MISS: tự trigger query_product_details cho product_id này, KHI
##   products_ready fire sẽ tự retry buy → UI show. User chỉ thấy 1 loading ngắn.
##
## Return Dictionary từ plugin (immediate — không phải kết quả cuối):
##   status: 0 = flow launched OK (chờ signal `purchased`)
##           1 = rejected (có thể là cache miss đang được query, xem retry)
##   response_code, debug_message: khi status != 0.
func buy(product_id: String) -> Dictionary:
	if not _is_plugin_available:
		return {"status": 1, "debug_message": "Plugin not available"}
	return _try_buy(product_id, false)


## Consume 1 pack (consumable) sau khi server đã grant hàng. Kết quả về qua
## signal `consumed` hoặc `consume_failed`.
func consume(purchase_token: String) -> void:
	if not _is_plugin_available: return
	_iap.consume_purchase(purchase_token)


## Acknowledge subscription / non-consumable. Google Play yêu cầu
## acknowledge trong 3 ngày nếu không sẽ auto-refund.
func acknowledge(purchase_token: String) -> void:
	if not _is_plugin_available: return
	_iap.acknowledge_purchase(purchase_token)


## --- Cache getters (match cocos IAP API) ---

## Plugin Android có register không (Engine.has_singleton kiểm tra).
func is_plugin_available() -> bool:
	return _is_plugin_available


## Billing client đã connect + ready để query/purchase.
func is_ready() -> bool:
	return _is_plugin_available and _iap.is_ready()


## Product details đã cached sau query_products thành công.
func is_product_ready(product_id: String) -> bool:
	return _is_plugin_available and _iap.is_product_cached(product_id)


## Localized price string (e.g. "99,000 ₫" / "$0.99"). "" nếu chưa cache.
func get_local_price(product_id: String) -> String:
	if not _is_plugin_available: return ""
	return _iap.get_local_price(product_id)


## Số thực (VND: 99000.0, USD: 0.99). 0.0 nếu chưa cache.
func get_price_amount(product_id: String) -> float:
	if not _is_plugin_available: return 0.0
	return _iap.get_price_amount(product_id)


## Raw micros (1/1,000,000 currency unit).
func get_price_amount_micros(product_id: String) -> int:
	if not _is_plugin_available: return 0
	return _iap.get_price_amount_micros(product_id)


## ISO 4217 currency code ("VND", "USD", ...).
func get_currency(product_id: String) -> String:
	if not _is_plugin_available: return ""
	return _iap.get_currency_code(product_id)


func get_title(product_id: String) -> String:
	if not _is_plugin_available: return ""
	return _iap.get_title(product_id)


func get_description(product_id: String) -> String:
	if not _is_plugin_available: return ""
	return _iap.get_description(product_id)


## --- Convenience bundle getters (dùng nhanh cho UI) ---

## Trả về list product_id đã đăng ký ở init_iap() (bất kể đã cache hay chưa).
## Dùng khi shop UI cần iterate tất cả packs để layout.
func get_registered_product_ids() -> Array[String]:
	return _product_ids.duplicate()


## Trả về list product_id hiện tại đã cache details (query_products đã trả về).
## Dùng để filter pack nào sẵn sàng show giá, pack nào đang loading.
func get_ready_product_ids() -> Array[String]:
	var result: Array[String] = []
	if not _is_plugin_available: return result
	for pid in _product_ids:
		if _iap.is_product_cached(pid):
			result.append(pid)
	return result


## Bundle tất cả info của 1 product vào Dictionary — tránh game phải gọi 6 getter.
## Keys: product_id, price, amount, amount_micros, currency, title, description, cached.
## Nếu product chưa cache thì cached=false và các field khác là giá trị default.
func get_product_info(product_id: String) -> Dictionary:
	var cached: bool = is_product_ready(product_id)
	return {
		"product_id": product_id,
		"price": get_local_price(product_id),
		"amount": get_price_amount(product_id),
		"amount_micros": get_price_amount_micros(product_id),
		"currency": get_currency(product_id),
		"title": get_title(product_id),
		"description": get_description(product_id),
		"cached": cached,
	}


## Trả Array[Dictionary] cho mọi product đã cache — tương đương cocos
## `getProductsInfo()`. Dùng để dump toàn bộ shop list xuống UI 1 phát.
func get_products_info() -> Array:
	var result: Array = []
	if not _is_plugin_available: return result
	for pid in _product_ids:
		if _iap.is_product_cached(pid):
			result.append(get_product_info(pid))
	return result


## Dictionary product_id → formatted price. Pattern UI hay dùng:
##   var prices = iap.get_all_prices()
##   $Pack1Price.text = prices.get("zps.pack1", "loading...")
func get_all_prices() -> Dictionary:
	var result: Dictionary = {}
	if not _is_plugin_available: return result
	for pid in _product_ids:
		if _iap.is_product_cached(pid):
			result[pid] = _iap.get_local_price(pid)
	return result


## Raw plugin singleton — escape hatch khi game cần gọi method plugin trực tiếp
## (vd subscription offer token). Null trên editor/desktop.
func get_raw_plugin() -> Object:
	return _iap


## --- Internal ---

## Core buy logic. `is_retry` = true khi đây là auto-retry sau khi cache được
## populated — tránh infinite loop nếu query vẫn không trả về product.
func _try_buy(product_id: String, is_retry: bool) -> Dictionary:
	var result: Dictionary = _iap.purchase(product_id)
	if result.get("status", 0) == 0:
		return result

	var msg: String = str(result.get("debug_message", ""))
	# Plugin Kotlin's cache-miss message is deterministic — match để auto query.
	if not is_retry and msg.begins_with("You must query the product details"):
		_pending_buy_product_id = product_id
		_iap.query_product_details([product_id], _product_type)
	return result


## Connect plugin signals idempotent — skip nếu đã connect (plugin singleton
## là Engine global, giữ state qua scene reopen, connect lại sẽ error spam).
func _connect_plugin_signals() -> void:
	_connect_once("connected", _on_plugin_connected)
	_connect_once("disconnected", _on_plugin_disconnected)
	_connect_once("connect_error", _on_plugin_connect_error)
	_connect_once("purchases_updated", _on_plugin_purchases_updated)
	_connect_once("query_purchases_response", _on_plugin_query_purchases_response)
	_connect_once("purchase_error", _on_plugin_purchase_error)
	_connect_once("product_details_query_completed", _on_plugin_products_completed)
	_connect_once("product_details_query_error", _on_plugin_products_error)
	_connect_once("purchase_consumed", _on_plugin_consumed)
	_connect_once("purchase_consumption_error", _on_plugin_consume_error)
	_connect_once("purchase_acknowledged", _on_plugin_acknowledged)
	_connect_once("purchase_acknowledgement_error", _on_plugin_acknowledge_error)


## Guard connect — check is_connected để tránh duplicate connect khi user
## re-open scene (plugin singleton persist connections qua session).
## Note: native plugin v2 signals đôi khi has_signal() không detect được
## nhưng connect/is_connected vẫn work.
func _connect_once(signal_name: String, handler: Callable) -> void:
	if _iap.is_connected(signal_name, handler):
		return
	_iap.connect(signal_name, handler)


## Extract purchase_token tolerantly — plugin trả snake_case nhưng fallback
## camelCase nếu sau này lib khác theo Java convention.
func _extract_purchase_token(purchase) -> String:
	if purchase == null:
		return ""
	if purchase is Dictionary:
		if purchase.has("purchase_token"):
			return str(purchase["purchase_token"])
		if purchase.has("purchaseToken"):
			return str(purchase["purchaseToken"])
	return ""


## --- Plugin signal handlers ---

func _on_plugin_connected() -> void:
	print("[IapManager] signal 'connected' received")
	plugin_connected.emit()
	# Auto-query giống cocos: mỗi lần connect (init hoặc reconnect sau disconnect)
	# tự refresh product details. Nếu caller muốn control riêng, có thể ignore —
	# query chỉ gửi request, không phá gì.
	query_products()


func _on_plugin_disconnected() -> void:
	plugin_disconnected.emit()


func _on_plugin_connect_error(code: int, message: String) -> void:
	plugin_connect_error.emit(code, message)


func _on_plugin_purchases_updated(purchases) -> void:
	if purchases == null: return
	for p in purchases:
		if p is Dictionary:
			purchased.emit(p)


func _on_plugin_query_purchases_response(response) -> void:
	if not (response is Dictionary):
		return
	if response.get("status", 0) != 0:
		return
	var purchases = response.get("purchases", null)
	if not (purchases is Array):
		return
	for p in purchases:
		if p is Dictionary:
			purchased.emit(p)


func _on_plugin_purchase_error(code: int, message: String) -> void:
	purchase_failed.emit(code, message)


func _on_plugin_products_completed(details) -> void:
	print("[IapManager] signal 'product_details_query_completed' received  count=%d" % (details.size() if details is Array else 0))
	var ready_ids: Array = []
	if details is Array:
		for d in details:
			if d is Dictionary and d.has("product_id"):
				ready_ids.append(str(d["product_id"]))
	products_ready.emit(ready_ids)

	# Auto-retry buy if this query was triggered by cache-miss trong _try_buy.
	if _pending_buy_product_id != "":
		var pid := _pending_buy_product_id
		_pending_buy_product_id = ""
		if pid in ready_ids:
			_try_buy(pid, true)
		else:
			purchase_failed.emit(0, "product '%s' not in Play Console" % pid)


func _on_plugin_products_error(code: int, message: String, ids) -> void:
	print("[IapManager] signal 'product_details_query_error' received  code=%d msg=%s" % [code, message])
	var id_list: Array = []
	if ids is Array:
		for id in ids:
			id_list.append(str(id))
	products_failed.emit(code, message, id_list)

	# Abort pending buy nếu có.
	if _pending_buy_product_id != "":
		var pid := _pending_buy_product_id
		_pending_buy_product_id = ""
		purchase_failed.emit(code, "cannot fetch product '%s': %s" % [pid, message])


func _on_plugin_consumed(purchase_token: String) -> void:
	consumed.emit(purchase_token)


func _on_plugin_consume_error(code: int, message: String, purchase_token: String) -> void:
	consume_failed.emit(code, message, purchase_token)


func _on_plugin_acknowledged(purchase_token: String) -> void:
	acknowledged.emit(purchase_token)


func _on_plugin_acknowledge_error(code: int, message: String, purchase_token: String) -> void:
	acknowledge_failed.emit(code, message, purchase_token)
