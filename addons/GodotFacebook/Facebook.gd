@tool
class_name Facebook extends Node

signal login_completed(result: Dictionary)
signal login_cancelled()
signal logout_completed()
signal share_completed(result: Dictionary)
signal share_cancelled()
signal game_request_completed(result: Dictionary)
signal game_request_cancelled()
signal graph_request_completed(result: Dictionary)
signal user_info_received(info: Dictionary)
signal deferred_app_link_received(data: Dictionary)

const PLUGIN_SINGLETON_NAME: String = "GodotFacebook"

var _plugin: Object


func _ready() -> void:
	if _plugin == null:
		if Engine.has_singleton(PLUGIN_SINGLETON_NAME):
			_plugin = Engine.get_singleton(PLUGIN_SINGLETON_NAME)
			_plugin.connect("login_completed", _on_login_completed)
			_plugin.connect("login_cancelled", _on_login_cancelled)
			_plugin.connect("logout_completed", _on_logout_completed)
			_plugin.connect("share_completed", _on_share_completed)
			_plugin.connect("share_cancelled", _on_share_cancelled)
			_plugin.connect("game_request_completed", _on_game_request_completed)
			_plugin.connect("game_request_cancelled", _on_game_request_cancelled)
			_plugin.connect("graph_request_completed", _on_graph_request_completed)
			_plugin.connect("user_info_received", _on_user_info_received)
			_plugin.connect("deferred_app_link_received", _on_deferred_app_link_received)
		elif not OS.has_feature("editor"):
			push_warning("%s: singleton not found" % PLUGIN_SINGLETON_NAME)


func is_platform_supported() -> bool:
	return OS.get_name() == "Android" and _plugin != null


# ─── Auth ──────────────────────────────────────────────────────────────────

func login(permissions: Array) -> void:
	if _plugin:
		_plugin.login(permissions)


func login_read(permissions: Array) -> void:
	if _plugin:
		_plugin.login_read(permissions)


func login_publish(permissions: Array) -> void:
	if _plugin:
		_plugin.login_publish(permissions)


func logout() -> void:
	if _plugin:
		_plugin.logout()


func is_logged_in() -> bool:
	return _plugin.is_logged_in() if _plugin else false


func get_access_token() -> String:
	return _plugin.get_access_token() if _plugin else ""


func get_user_id() -> String:
	return _plugin.get_user_id() if _plugin else ""


func get_user_name() -> String:
	return _plugin.get_user_name() if _plugin else ""


func get_user_first_name() -> String:
	return _plugin.get_user_first_name() if _plugin else ""


func get_user_last_name() -> String:
	return _plugin.get_user_last_name() if _plugin else ""


# Async — makes Graph API call to /me; triggers user_info_received signal.
# Sync getters above return cached Profile.getCurrentProfile() data.
func request_user_info(fields: String = "id,name,first_name,last_name,email") -> void:
	if _plugin:
		_plugin.request_user_info(fields)


func get_permissions() -> Array:
	return Array(_plugin.get_permissions()) if _plugin else []


# ─── Share ─────────────────────────────────────────────────────────────────

func share_link(url: String, quote: String = "") -> void:
	if _plugin:
		_plugin.share_link(url, quote)


func share_photo(image_path: String, caption: String = "") -> void:
	if _plugin:
		_plugin.share_photo(image_path, caption)


func send_game_request(message: String, params: Dictionary = {}) -> void:
	if _plugin:
		_plugin.send_game_request(message, params)


func can_present_share_dialog() -> bool:
	return _plugin.can_present_share_dialog() if _plugin else false


# ─── Graph API ─────────────────────────────────────────────────────────────

func graph_request(path: String, params: Dictionary = {},
		method: String = "GET") -> void:
	if _plugin:
		_plugin.graph_request(path, params, method)


# ─── App Events ────────────────────────────────────────────────────────────

func log_event(event_name: String, params: Dictionary = {}) -> void:
	if _plugin:
		_plugin.log_event(event_name, params)


func log_purchase(amount: float, currency: String,
		params: Dictionary = {}) -> void:
	if _plugin:
		_plugin.log_purchase(amount, currency, params)


func set_advertiser_id_collection_enabled(enabled: bool) -> void:
	if _plugin:
		_plugin.set_advertiser_id_collection_enabled(enabled)


func set_auto_log_app_events_enabled(enabled: bool) -> void:
	if _plugin:
		_plugin.set_auto_log_app_events_enabled(enabled)


func flush_events() -> void:
	if _plugin:
		_plugin.flush_events()


# ─── Deferred App Link ─────────────────────────────────────────────────────

# Call once at app start. Java layer caches result in SharedPreferences("fb_tracking")
# so the Facebook fetch only happens once per install.
func fetch_deferred_app_link() -> void:
	if _plugin:
		_plugin.fetch_deferred_app_link()


# ─── Signal relay ──────────────────────────────────────────────────────────

func _on_login_completed(result: Dictionary) -> void:
	login_completed.emit(result)

func _on_login_cancelled() -> void:
	login_cancelled.emit()

func _on_logout_completed() -> void:
	logout_completed.emit()

func _on_share_completed(result: Dictionary) -> void:
	share_completed.emit(result)

func _on_share_cancelled() -> void:
	share_cancelled.emit()

func _on_game_request_completed(result: Dictionary) -> void:
	game_request_completed.emit(result)

func _on_game_request_cancelled() -> void:
	game_request_cancelled.emit()

func _on_graph_request_completed(result: Dictionary) -> void:
	graph_request_completed.emit(result)

func _on_user_info_received(info: Dictionary) -> void:
	user_info_received.emit(info)

func _on_deferred_app_link_received(data: Dictionary) -> void:
	deferred_app_link_received.emit(data)


static func log_error(description: String) -> void:
	push_error("%s: %s" % [PLUGIN_SINGLETON_NAME, description])

static func log_warn(description: String) -> void:
	push_warning("%s: %s" % [PLUGIN_SINGLETON_NAME, description])
