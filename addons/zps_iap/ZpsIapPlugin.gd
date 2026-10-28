@tool
extends EditorPlugin

const PLUGIN_NAME: String = "zps_iap"

var android_export_plugin: AndroidExportPlugin


func _enter_tree() -> void:
	android_export_plugin = AndroidExportPlugin.new()
	add_export_plugin(android_export_plugin)


func _exit_tree() -> void:
	remove_export_plugin(android_export_plugin)
	android_export_plugin = null


class AndroidExportPlugin extends EditorExportPlugin:
	var _plugin_name = PLUGIN_NAME

	func _supports_platform(platform):
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform, debug):
		var build = "debug" if debug else "release"
		return PackedStringArray([
			_plugin_name + "/bin/" + build + "/" + _plugin_name + "-" + build + ".aar",
		])

	func _get_android_dependencies(_platform, _debug):
		return PackedStringArray([
			"com.android.billingclient:billing:7.1.1",
		])

	func _get_name():
		return _plugin_name
