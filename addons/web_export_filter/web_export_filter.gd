@tool
extends EditorPlugin
## Registers WebProfileExportPlugin (web_profile_export_plugin.gd): a web export with $WEB_PROFILE set packs only the
## media its profile lists. See tools/web_export/README.md.

var _export_plugin: EditorExportPlugin = null


func _enter_tree() -> void:
	_export_plugin = preload("res://addons/web_export_filter/web_profile_export_plugin.gd").new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null
