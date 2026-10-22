class_name ZpsPlatform extends RefCounted

# DIVERGENCE: CCN2 ZpsPlatform was `@tool ... extends Node`, instantiated and
# added to the tree by the PlatformService autoload. Here it is a RefCounted
# process-wide singleton accessed via the static get_instance() — no autoload,
# no node. Callers do: ZpsPlatform.get_instance().reset_engine().

const PLUGIN_SINGLETON_NAME: String = "GodotZpsPlatform"

## Kiểu haptic impact — ánh xạ 1-1 với UIImpactFeedbackStyle. Chỉ có tác dụng trên iOS.
enum HapticStyle {
	LIGHT = 0,
	MEDIUM = 1,
	HEAVY = 2,
	SOFT = 3,
	RIGID = 4,
}

static var _instance: ZpsPlatform = null

var _plugin: Object


## Lazy singleton accessor. First call resolves the native plugin singleton
## (present only on Android/iOS builds with the AAR linked); later calls reuse it.
static func get_instance() -> ZpsPlatform:
	if _instance == null:
		_instance = ZpsPlatform.new()
		_instance._init_plugin()
	return _instance


func _init_plugin() -> void:
	if Engine.has_singleton(PLUGIN_SINGLETON_NAME):
		_plugin = Engine.get_singleton(PLUGIN_SINGLETON_NAME)
	elif not OS.has_feature("editor"):
		log_error("singleton not found")


## True when the native plugin is available (mobile build). False in editor /
## desktop / any build without the AAR — callers fall back accordingly.
func is_available() -> bool:
	return _plugin != null


# ---- Device Info ----

func get_device_model() -> String:
	return _plugin.get_device_model() if _plugin else ""

func get_device_name() -> String:
	return _plugin.get_device_name() if _plugin else ""

func get_os_version() -> String:
	return _plugin.get_os_version() if _plugin else ""

func get_android_api_level() -> int:
	return _plugin.get_android_api_level() if _plugin else 0

func is_emulator() -> bool:
	return _plugin.is_emulator() if _plugin else false

func get_available_ram() -> int:
	return _plugin.get_available_ram() if _plugin else 0

func get_total_ram() -> int:
	return _plugin.get_total_ram() if _plugin else 0

func get_available_internal_storage() -> int:
	return _plugin.get_available_internal_storage() if _plugin else 0

func get_total_internal_storage() -> int:
	return _plugin.get_total_internal_storage() if _plugin else 0

func get_available_external_storage() -> int:
	return _plugin.get_available_external_storage() if _plugin else 0

func get_total_external_storage() -> int:
	return _plugin.get_total_external_storage() if _plugin else 0


# ---- Network ----

func get_connection_status() -> int:
	return _plugin.get_connection_status() if _plugin else 0

func get_ip_address() -> String:
	return _plugin.get_ip_address() if _plugin else ""

func is_online() -> bool:
	return _plugin.is_online() if _plugin else false


# ---- Sharing & UI ----

func share(text: String, title: String) -> void:
	if _plugin:
		_plugin.share(text, title)

func copy_to_clipboard(text: String) -> void:
	if _plugin:
		_plugin.copy_to_clipboard(text)

func open_url(url: String) -> void:
	if _plugin:
		_plugin.open_url(url)

func show_toast(message: String) -> void:
	if _plugin:
		_plugin.show_toast(message)

func haptic_touch(style: HapticStyle = HapticStyle.LIGHT) -> void:
	if not _plugin:
		return
	# Android chưa nhận tham số style — giữ nguyên signature cũ để không vỡ binding.
	if OS.get_name() == "iOS":
		_plugin.haptic_touch(style)
	else:
		_plugin.haptic_touch()


# ---- In-App Review ----

func request_review() -> void:
	if _plugin:
		_plugin.request_review()


# ---- Preferences ----

func set_pref(key: String, value: String) -> void:
	if _plugin:
		_plugin.set_pref(key, value)

func get_pref(key: String, default_value: String = "") -> String:
	return _plugin.get_pref(key, default_value) if _plugin else default_value


# ---- App & System ----

func get_battery_level() -> int:
	return _plugin.get_battery_level() if _plugin else -1

func is_charging() -> bool:
	return _plugin.is_charging() if _plugin else false

func is_app_installed(package_name: String) -> bool:
	return _plugin.is_app_installed(package_name) if _plugin else false

func get_language_code() -> String:
	return _plugin.get_language_code() if _plugin else ""

## First-open / install timestamp from the native plugin, in epoch MILLISECONDS
## (Android firstInstallTime). 0 if unavailable (editor / plugin absent).
func get_first_open() -> int:
	return _plugin.get_first_open() if _plugin else 0

func reset_engine() -> void:
	if _plugin:
		_plugin.reset_engine()

func set_reset_data(data: String) -> void:
	if _plugin:
		_plugin.set_reset_data(data)

func get_reset_data() -> String:
	return _plugin.get_reset_data() if _plugin else ""


# ---- Logging ----

static func log_error(description: String) -> void:
	push_error("%s: %s" % [PLUGIN_SINGLETON_NAME, description])
