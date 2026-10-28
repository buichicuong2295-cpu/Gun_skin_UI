## AppleIapManager — wrapper cho AppleIapPlugin (iOS StoreKit).
##
## Pattern: THIN wrapper over Engine.get_singleton("AppleIapPlugin").
## API mirrors IapManager for Google Play để PaymentService có thể dùng chung logic.
##
## ╔════════════════════════════════════════════════════════════════════════╗
## ║ CÁCH DÙNG                                                              ║
## ╠════════════════════════════════════════════════════════════════════════╣
## ║ 1. Trong PaymentService:                                               ║
## ║      var iap = AppleIapManager.new()                                   ║
## ║      add_child(iap)                                                    ║
## ║      iap.init_iap(["com.app.pack1", "com.app.pack2"])                  ║
## ║      iap.products_ready.connect(_on_products_ready)                    ║
## ║      iap.purchased.connect(_on_purchased)                              ║
## ║      iap.purchase_failed.connect(_on_purchase_failed)                  ║
## ║ 2. Buy:                                                                ║
## ║      iap.buy("com.app.pack1")                                          ║
## ║ 3. Finish sau khi server verify (cmd 2201 SUCCESS/DUPLICATED):         ║
## ║      iap.finish_transaction(product_id)                                ║
## ║ 4. Restore (required cho App Store):                                   ║
## ║      iap.restore_purchases()                                           ║
## ╚════════════════════════════════════════════════════════════════════════╝

class_name AppleIapManager
extends Node

const PLUGIN_NAME := "AppleIapPlugin"


## --- Signals (match IapManager interface) ---

## Query product details trả về thành công. Arg: Array[String] = product IDs.
signal products_ready(available_product_ids: Array)

## Query product details thất bại.
signal products_failed(code: int, message: String, product_ids: Array)

## User mua thành công. Arg: Dictionary với keys product_id, transaction_id, receipt_base64.
signal purchased(purchase: Dictionary)

## User hủy hoặc App Store báo lỗi.
signal purchase_failed(code: int, message: String)

## Finish transaction thành công — pack có thể mua lại (consumable).
signal consumed(product_id: String)

## Restore completed.
signal restore_completed()

## Restore failed.
signal restore_failed(error: String)


## --- Internal state ---

var _iap: Object = null
var _product_ids: Array[String] = []
var _is_plugin_available: bool = false
var _product_cache: Dictionary = {}

## Product a buy() is waiting on: it missed the cache, so the list was re-queried
## and the sheet opens when StoreKit answers.
var _pending_buy_product_id: String = ""


## --- Public API ---

## Gọi 1 lần khi init. Trả về true nếu plugin iOS available.
func init_iap(product_ids: Array) -> bool:
	if OS.get_name() != "iOS":
		push_warning("[AppleIapManager] Not on iOS, plugin unavailable")
		_is_plugin_available = false
		return false

	if not Engine.has_singleton(PLUGIN_NAME):
		push_warning("[AppleIapManager] Plugin '%s' not found" % PLUGIN_NAME)
		_is_plugin_available = false
		return false

	_iap = Engine.get_singleton(PLUGIN_NAME)
	_product_ids.assign(product_ids)
	_is_plugin_available = true

	_connect_plugin_signals()

	print("[AppleIapManager] init_iap: requesting %d products" % product_ids.size())
	query_products()
	return true


## Trigger query product details. Kết quả về qua signal `products_ready`.
func query_products() -> void:
	if not _is_plugin_available:
		print("[AppleIapManager] query_products: plugin not available — skip")
		return
	if _product_ids.is_empty():
		push_warning("[AppleIapManager] query_products called but no product IDs")
		return
	print("[AppleIapManager] query_products: requesting %d products" % _product_ids.size())
	_iap.request_products(_product_ids)


## Launch purchase flow. Return Dictionary: status 0 = the sheet is on its way
## (result via purchased / purchase_failed), 1 = refused.
## Cache miss: re-request the WHOLE registered list (the native side may replace
## its product cache per request) and pay once StoreKit answers — the same
## lazy-query-then-retry IapManager does for Google.
func buy(product_id: String) -> Dictionary:
	if not _is_plugin_available:
		return {"status": 1, "debug_message": "Plugin not available"}
	if is_product_ready(product_id):
		_iap.pay(product_id)
		return {"status": 0}
	if not _product_ids.has(product_id):
		return {"status": 1, "debug_message": "Product '%s' not registered" % product_id}
	_pending_buy_product_id = product_id
	query_products()
	return {"status": 0}


## Finish transaction sau khi server đã grant hàng.
## QUAN TRỌNG: Phải gọi sau khi server verify thành công, nếu không iOS sẽ replay.
func finish_transaction(product_id: String) -> void:
	if not _is_plugin_available:
		return
	_iap.finish_transaction(product_id)
	consumed.emit(product_id)


## Alias cho finish_transaction (match IapManager interface).
func consume(purchase_token: String) -> void:
	finish_transaction(purchase_token)


## Restore purchases (required cho App Store review).
func restore_purchases() -> void:
	if not _is_plugin_available:
		return
	_iap.restore_completed_transactions()


## Re-process pending transactions (e.g. after login).
func verify_incomplete_purchase() -> void:
	if not _is_plugin_available:
		return
	_iap.verify_incomplete_purchase()


## --- Cache getters (match IapManager interface) ---

func is_plugin_available() -> bool:
	return _is_plugin_available


func is_ready() -> bool:
	return _is_plugin_available


func is_product_ready(product_id: String) -> bool:
	return _product_cache.has(product_id)


## Returns the StoreKit-localized price string for display.
##
## Source of truth is `local_price` — StoreKit's own fully-formatted, locale-aware
## price (e.g. "29.000 ₫", "$0.99"). We do NOT rebuild the string from digits +
## currency code anymore: StoreKit already knows the correct symbol placement,
## grouping separator and decimal precision for the user's App Store region.
##
## The `local_price` key comes from the AppleIapPlugin `products_received` payload
## contract (documented in addons/AppleIapPlugin/AppleIap.gd, `products_received`
## signal). The cache that holds it is populated in `_on_products_received`. We read
## straight from `_product_cache` instead of adding a native getter to AppleIap.gd —
## that is the minimal change and avoids depending on an unverified native API.
##
## One post-processing step is applied to the StoreKit string:
##   - Mojibake repair — the bridge can hand us a UTF-8-read-as-Latin-1 corrupted
##     string (the dong sign ₫ is the usual victim, surfacing as "Â<<"-style
##     garbage). `_repair_mojibake` RESTORES the correct characters rather than
##     rebuilding from scratch (port of the server MojibakeRepair algorithm).
##
## We deliberately keep ₫ (U+20AB) as-is — we do NOT swap it to đ. Every bundled
## font (font_game/number/title, Baloo, Kanit) was verified to contain the U+20AB
## glyph (2026-06-12), so ₫ renders correctly on both iOS and Android. The old
## "iOS font lacks ₫" workaround was a misdiagnosis: the "Â<<" symptom is encoding
## mojibake (a missing glyph would render as tofu □, not "Â<<"). Keeping ₫ also
## stays consistent with local-pay packs (NumberFormat.currency → "26.000 ₫").
func get_local_price(product_id: String) -> String:
	if not _is_plugin_available:
		return ""
	if not _product_cache.has(product_id):
		return ""
	var info: Dictionary = _product_cache[product_id]
	var local: String = str(info.get("local_price", ""))
	if local.is_empty():
		# Fall back to the raw native getter if the cached payload lacked the key.
		local = _iap.get_product_price(product_id)
		if local.is_empty():
			return ""
	return _repair_mojibake(local)


## Numeric price amount (match IapManager interface — returns 0.0 on iOS).
## AppleIap plugin only exposes localized price string (get_product_price),
## no raw numeric amount API. Callers should use get_local_price() for display
## and rely on ShopPack.price for server-side amount.
func get_price_amount(_product_id: String) -> float:
	return 0.0


func get_currency(product_id: String) -> String:
	if not _is_plugin_available:
		return ""
	return _iap.get_product_currency(product_id)


func get_title(product_id: String) -> String:
	if not _is_plugin_available:
		return ""
	return _iap.get_product_title(product_id)


func get_description(product_id: String) -> String:
	if not _is_plugin_available:
		return ""
	return _iap.get_product_description(product_id)


func get_registered_product_ids() -> Array[String]:
	return _product_ids.duplicate()


func get_ready_product_ids() -> Array[String]:
	var result: Array[String] = []
	for pid in _product_ids:
		if _product_cache.has(pid):
			result.append(pid)
	return result


func get_product_info(product_id: String) -> Dictionary:
	var cached: bool = is_product_ready(product_id)
	return {
		"product_id": product_id,
		"price": get_local_price(product_id),
		"currency": get_currency(product_id),
		"title": get_title(product_id),
		"description": get_description(product_id),
		"cached": cached,
	}


func get_all_prices() -> Dictionary:
	var result: Dictionary = {}
	for pid in _product_ids:
		if _product_cache.has(pid):
			result[pid] = get_local_price(pid)
	return result


## --- Internal ---

## Repair UTF-8-read-as-Latin-1 mojibake. Returns text unchanged if not mojibake.
## Port of the server MojibakeRepair algorithm, adapted to Godot's decoder reality.
static func _repair_mojibake(text: String) -> String:
	if text.is_empty():
		return text
	# Mojibake-as-latin1 only produces chars U+0000..U+00FF. Any char > 0xFF
	# (correct Vietnamese ế đ ọ, CJK, emoji) proves this is NOT this mojibake —
	# early-out so we never corrupt an already-correct string.
	# Also require at least one high-latin byte (0x80..0xFF): pure ASCII can't be mojibake.
	var has_high_latin: bool = false
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if c > 0xFF:
			return text
		if c >= 0x80 and c <= 0xFF:
			has_high_latin = true
	if not has_high_latin:
		return text
	# Restore original bytes: each char <= 0xFF maps 1:1 to one byte (Latin-1).
	var raw: PackedByteArray = PackedByteArray()
	for i: int in range(text.length()):
		raw.append(text.unicode_at(i))
	var decoded: String = raw.get_string_from_utf8()
	# Godot's get_string_from_utf8() is a REPLACE decoder: malformed bytes become
	# U+FFFD (verified empirically, 2026-06-12). This U+FFFD check is the GDScript
	# stand-in for the server's strict-decode-throws step — a real Latin-1 name like
	# "José" yields U+FFFD here, so we reject it and leave the text untouched.
	for i: int in range(decoded.length()):
		if decoded.unicode_at(i) == 0xFFFD:
			return text
	# Clean decode + SHORTER => multibyte UTF-8 sequences were merged back into single
	# characters => genuine mojibake. The "shorter" length is the positive signature.
	# If not shorter, it wasn't this mojibake — leave untouched.
	if decoded.length() < text.length():
		return decoded
	return text


func _connect_plugin_signals() -> void:
	if _iap.is_connected("products_received", _on_products_received):
		return
	_iap.connect("products_received", _on_products_received)
	_iap.connect("products_request_failed", _on_products_request_failed)
	_iap.connect("pay_succeeded", _on_pay_succeeded)
	_iap.connect("pay_failed", _on_pay_failed)
	_iap.connect("pay_restored", _on_pay_restored)
	_iap.connect("restore_finished", _on_restore_finished)
	_iap.connect("restore_failed", _on_restore_failed)


func _on_products_received(products: Array) -> void:
	print("[AppleIapManager] products_received: %d products" % products.size())
	var ready_ids: Array = []
	for p in products:
		if p is Dictionary and p.has("product_id"):
			var pid: String = str(p["product_id"])
			_product_cache[pid] = p
			ready_ids.append(pid)
	products_ready.emit(ready_ids)

	if _pending_buy_product_id != "":
		var pending := _pending_buy_product_id
		_pending_buy_product_id = ""
		if _product_cache.has(pending):
			_iap.pay(pending)
		else:
			purchase_failed.emit(0, "product '%s' not in App Store" % pending)


func _on_products_request_failed(error: String) -> void:
	print("[AppleIapManager] products_request_failed: %s" % error)
	products_failed.emit(0, error, _product_ids)

	if _pending_buy_product_id != "":
		var pending := _pending_buy_product_id
		_pending_buy_product_id = ""
		purchase_failed.emit(0, "cannot fetch product '%s': %s" % [pending, error])


func _on_pay_succeeded(product_id: String, transaction_id: String, receipt_base64: String) -> void:
	print("[AppleIapManager] pay_succeeded: product=%s tx=%s" % [product_id, transaction_id])
	var purchase := {
		"product_id": product_id,
		"transaction_id": transaction_id,
		"receipt_base64": receipt_base64,
		"platform": "ios",
	}
	purchased.emit(purchase)


func _on_pay_failed(product_id: String, error: String) -> void:
	print("[AppleIapManager] pay_failed: product=%s error=%s" % [product_id, error])
	purchase_failed.emit(0, error)


func _on_pay_restored(product_id: String) -> void:
	print("[AppleIapManager] pay_restored: product=%s" % product_id)
	var purchase := {
		"product_id": product_id,
		"transaction_id": "",
		"receipt_base64": "",
		"platform": "ios",
		"is_restored": true,
	}
	purchased.emit(purchase)


func _on_restore_finished() -> void:
	print("[AppleIapManager] restore_finished")
	restore_completed.emit()


func _on_restore_failed(error: String) -> void:
	print("[AppleIapManager] restore_failed: %s" % error)
	restore_failed.emit(error)
