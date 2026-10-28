#
# AppleIapPlugin — Godot editor plugin for Apple In-App Purchase (iOS only)
#
@tool
extends EditorPlugin

const PLUGIN_NAME: String = "AppleIapPlugin"

var ios_export_plugin: IosExportPlugin


func _enter_tree() -> void:
	ios_export_plugin = IosExportPlugin.new()
	add_export_plugin(ios_export_plugin)


func _exit_tree() -> void:
	remove_export_plugin(ios_export_plugin)
	ios_export_plugin = null


class IosExportPlugin extends EditorExportPlugin:
	const IOS_FRAMEWORKS: Array = [
		"StoreKit.framework",
		"UIKit.framework",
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
