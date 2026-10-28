@tool
class_name AppleIap extends Node

# Products
signal products_received(products: Array)        # Array of Dictionary with keys:
                                                  # product_id, title, description, price,
                                                  # currency_code, currency_symbol, local_price
signal products_request_failed(error: String)

# Purchase
signal pay_succeeded(product_id: String, transaction_id: String, receipt_base64: String)
signal pay_failed(product_id: String, error: String)
signal pay_restored(product_id: String)

# Restore flow
signal restore_finished()
signal restore_failed(error: String)

const PLUGIN_SINGLETON_NAME: String = "AppleIapPlugin"

var _plugin: Object


func _ready() -> void:
	if _plugin == null:
		if Engine.has_singleton(PLUGIN_SINGLETON_NAME):
			_plugin = Engine.get_singleton(PLUGIN_SINGLETON_NAME)
			_plugin.connect("products_received", _on_products_received)
			_plugin.connect("products_request_failed", _on_products_request_failed)
			_plugin.connect("pay_succeeded", _on_pay_succeeded)
			_plugin.connect("pay_failed", _on_pay_failed)
			_plugin.connect("pay_restored", _on_pay_restored)
			_plugin.connect("restore_finished", _on_restore_finished)
			_plugin.connect("restore_failed", _on_restore_failed)
		elif not OS.has_feature("editor"):
			push_warning("%s: singleton not found — plugin only loads on iOS device" % PLUGIN_SINGLETON_NAME)


func is_platform_supported() -> bool:
	return OS.get_name() == "iOS" and _plugin != null


# ─── Product catalog ─────────────────────────────────────────────────────────

# Call this first. App Store returns localized product info via products_received.
func request_products(product_ids: Array) -> void:
	if _plugin == null:
		push_warning("AppleIap: request_products called but plugin not initialized")
		return
	var arr := PackedStringArray()
	for id in product_ids:
		arr.append(str(id))
	_plugin.request_products(arr)


func get_product_price(product_id: String) -> String:
	return _plugin.get_product_price(product_id) if _plugin else ""


func get_product_currency(product_id: String) -> String:
	return _plugin.get_product_currency(product_id) if _plugin else ""


func get_product_local_currency(product_id: String) -> String:
	return _plugin.get_product_local_currency(product_id) if _plugin else ""


func get_product_title(product_id: String) -> String:
	return _plugin.get_product_title(product_id) if _plugin else ""


func get_product_description(product_id: String) -> String:
	return _plugin.get_product_description(product_id) if _plugin else ""


# ─── Purchase flow ──────────────────────────────────────────────────────────

# Initiates payment for product_id. App Store sheet appears.
# Result arrives via pay_succeeded / pay_failed signal.
# After pay_succeeded, you MUST call finish_transaction(product_id) once you've
# delivered the content to the user — otherwise iOS keeps replaying the
# transaction on every app launch.
func pay(product_id: String) -> void:
	if _plugin:
		_plugin.pay(product_id)


# Confirms the user got their content; removes the transaction from queue.
func finish_transaction(product_id: String) -> void:
	if _plugin:
		_plugin.finish_transaction(product_id)


# Triggers Apple's restore flow for non-consumable products.
# pay_restored fires once per restored product; restore_finished fires when done.
func restore_completed_transactions() -> void:
	if _plugin:
		_plugin.restore_completed_transactions()


# Re-process pending transactions (e.g. after login).
func verify_incomplete_purchase() -> void:
	if _plugin:
		_plugin.verify_incomplete_purchase()


# ─── Misc ───────────────────────────────────────────────────────────────────

func set_debug(enabled: bool) -> void:
	if _plugin:
		_plugin.set_debug(enabled)


func get_sdk_version() -> String:
	return _plugin.get_sdk_version() if _plugin else ""


# ─── Signal relays ──────────────────────────────────────────────────────────

func _on_products_received(products: Array) -> void:
	products_received.emit(products)

func _on_products_request_failed(error: String) -> void:
	products_request_failed.emit(error)

func _on_pay_succeeded(product_id: String, transaction_id: String, receipt_base64: String) -> void:
	pay_succeeded.emit(product_id, transaction_id, receipt_base64)

func _on_pay_failed(product_id: String, error: String) -> void:
	pay_failed.emit(product_id, error)

func _on_pay_restored(product_id: String) -> void:
	pay_restored.emit(product_id)

func _on_restore_finished() -> void:
	restore_finished.emit()

func _on_restore_failed(error: String) -> void:
	restore_failed.emit(error)


static func log_error(msg: String) -> void:
	push_error("%s: %s" % [PLUGIN_SINGLETON_NAME, msg])
