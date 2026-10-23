@tool
class_name Firebase extends Node

signal firebase_initialized(project_id: String)
signal analytics_event_logged(event_name: String)
signal crash_exception_recorded(message: String)
signal google_login_succeeded(user_id: String, email: String, access_token: String)
signal google_login_failed(error: String)
signal google_logout_succeeded()

const PLUGIN_SINGLETON_NAME: String = "zps_firebase"

var _plugin_singleton: Object


func _ready() -> void:
	if _plugin_singleton == null:
		if Engine.has_singleton(PLUGIN_SINGLETON_NAME):
			_plugin_singleton = Engine.get_singleton(PLUGIN_SINGLETON_NAME)
			_connect_signals()
		elif not Engine.is_editor_hint():
			log_error("%s singleton not found!" % PLUGIN_SINGLETON_NAME)


func _connect_signals() -> void:
	_plugin_singleton.connect("firebase_initialized", _on_firebase_initialized)
	_plugin_singleton.connect("analytics_event_logged", _on_analytics_event_logged)
	_plugin_singleton.connect("crash_exception_recorded", _on_crash_exception_recorded)
	_plugin_singleton.connect("google_login_succeeded", _on_google_login_succeeded)
	_plugin_singleton.connect("google_login_failed", _on_google_login_failed)
	_plugin_singleton.connect("google_logout_succeeded", _on_google_logout_succeeded)


func init() -> void:
	if _plugin_singleton != null:
		_plugin_singleton.init()
	else:
		log_error("init: %s not initialized" % PLUGIN_SINGLETON_NAME)


func log_event(event: FirebaseEvent) -> void:
	if _plugin_singleton != null:
		_plugin_singleton.log_event(JSON.stringify(event.to_dict()))
	else:
		log_error("log_event: %s not initialized" % PLUGIN_SINGLETON_NAME)


func crash_log(message: String) -> void:
	if _plugin_singleton != null:
		_plugin_singleton.crash_log(message)
	else:
		log_error("crash_log: %s not initialized" % PLUGIN_SINGLETON_NAME)


func crash_set_user_id(id: String) -> void:
	if _plugin_singleton != null:
		_plugin_singleton.crash_set_user_id(id)
	else:
		log_error("crash_set_user_id: %s not initialized" % PLUGIN_SINGLETON_NAME)


func crash_record_exception(message: String) -> void:
	if _plugin_singleton != null:
		_plugin_singleton.crash_record_exception(message)
	else:
		log_error("crash_record_exception: %s not initialized" % PLUGIN_SINGLETON_NAME)


func crash_set_custom_key(key: String, value: String) -> void:
	if _plugin_singleton != null:
		_plugin_singleton.crash_set_custom_key(key, value)
	else:
		log_error("crash_set_custom_key: %s not initialized" % PLUGIN_SINGLETON_NAME)


func crash_set_custom_keys(data: Dictionary) -> void:
	if _plugin_singleton != null:
		_plugin_singleton.crash_set_custom_keys(JSON.stringify(data))
	else:
		log_error("crash_set_custom_keys: %s not initialized" % PLUGIN_SINGLETON_NAME)


func crash_set_enabled(enabled: bool) -> void:
	if _plugin_singleton != null:
		_plugin_singleton.crash_set_enabled(enabled)
	else:
		log_error("crash_set_enabled: %s not initialized" % PLUGIN_SINGLETON_NAME)


func crash_force_test_crash() -> void:
	if _plugin_singleton != null:
		_plugin_singleton.crash_force_test_crash()
	else:
		log_error("crash_force_test_crash: %s not initialized" % PLUGIN_SINGLETON_NAME)


func google_login() -> void:
	if _plugin_singleton != null:
		_plugin_singleton.google_login()
	else:
		log_error("google_login: %s not initialized" % PLUGIN_SINGLETON_NAME)


func google_logout() -> void:
	if _plugin_singleton != null:
		_plugin_singleton.google_logout()
	else:
		log_error("google_logout: %s not initialized" % PLUGIN_SINGLETON_NAME)


func google_silent_sign_in() -> void:
	if _plugin_singleton != null:
		_plugin_singleton.google_silent_sign_in()
	else:
		log_error("google_silent_sign_in: %s not initialized" % PLUGIN_SINGLETON_NAME)


func google_is_logged_in() -> bool:
	if _plugin_singleton != null:
		return _plugin_singleton.google_is_logged_in()
	return false


func _on_firebase_initialized(project_id: String) -> void:
	firebase_initialized.emit(project_id)


func _on_analytics_event_logged(event_name: String) -> void:
	analytics_event_logged.emit(event_name)


func _on_crash_exception_recorded(message: String) -> void:
	crash_exception_recorded.emit(message)


func _on_google_login_succeeded(user_id: String, email: String, access_token: String) -> void:
	google_login_succeeded.emit(user_id, email, access_token)


func _on_google_login_failed(error: String) -> void:
	google_login_failed.emit(error)


func _on_google_logout_succeeded() -> void:
	google_logout_succeeded.emit()


static func log_error(a_description: String) -> void:
	push_error("%s: %s" % [PLUGIN_SINGLETON_NAME, a_description])


static func log_info(a_description: String) -> void:
	print_rich("[color=purple]%s: INFO: %s[/color]" % [PLUGIN_SINGLETON_NAME, a_description])
