@tool
extends EditorPlugin

const PLUGIN_NAME: String = "GodotZpsPlatform"

var android_export_plugin: AndroidExportPlugin
var ios_export_plugin: IosExportPlugin


func _enter_tree() -> void:
	android_export_plugin = AndroidExportPlugin.new()
	add_export_plugin(android_export_plugin)

	ios_export_plugin = IosExportPlugin.new()
	add_export_plugin(ios_export_plugin)


func _exit_tree() -> void:
	remove_export_plugin(android_export_plugin)
	android_export_plugin = null
	remove_export_plugin(ios_export_plugin)
	ios_export_plugin = null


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
			"com.google.android.play:review:2.0.2",
			"org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3",
		])

	func _get_name():
		return _plugin_name


class IosExportPlugin extends EditorExportPlugin:
	const IOS_FRAMEWORKS: Array = [
		"UIKit.framework",
		"SystemConfiguration.framework",
		"StoreKit.framework",
	]
	const IOS_LINKER_FLAGS: Array = ["-ObjC"]
	var _plugin_name: String = PLUGIN_NAME

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformIOS

	func _get_name() -> String:
		return _plugin_name

	func _export_begin(_features: PackedStringArray, _is_debug: bool,
			_path: String, _flags: int) -> void:
		for framework in IOS_FRAMEWORKS:
			add_apple_embedded_platform_framework(framework)
		for flag in IOS_LINKER_FLAGS:
			add_apple_embedded_platform_linker_flags(flag)
