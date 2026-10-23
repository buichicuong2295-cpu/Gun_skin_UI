@tool
extends EditorPlugin

const PLUGIN_NAME: String = "GodotFacebook"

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
	var _plugin_name: String = PLUGIN_NAME

	const CONFIG_FILE_PATH: String = "res://addons/GodotFacebook/export.cfg"
	const CONFIG_SECTION: String = "facebook"
	const KEY_APP_ID: String = "app_id"
	const KEY_CLIENT_TOKEN: String = "client_token"

	var _app_id: String = ""
	var _client_token: String = ""

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_name() -> String:
		return _plugin_name

	func _get_android_libraries(_platform: EditorExportPlatform,
			debug: bool) -> PackedStringArray:
		var build: String = "debug" if debug else "release"
		return PackedStringArray([
			_plugin_name + "/bin/" + build + "/" + _plugin_name + "-" + build + ".aar",
		])

	func _get_android_dependencies(_platform: EditorExportPlatform,
			_debug: bool) -> PackedStringArray:
		return PackedStringArray([
			"com.facebook.android:facebook-login:17.0.2",
			"com.facebook.android:facebook-share:17.0.2",
			"com.facebook.android:facebook-applinks:17.0.2",
		])

	func _export_begin(_features: PackedStringArray, _is_debug: bool,
			_path: String, _flags: int) -> void:
		_load_config()

	func _load_config() -> void:
		_app_id = ""
		_client_token = ""

		if not FileAccess.file_exists(CONFIG_FILE_PATH):
			push_error("[%s] export.cfg not found at %s — copy export.cfg.sample to export.cfg and fill in values." % [_plugin_name, CONFIG_FILE_PATH])
			return

		var config := ConfigFile.new()
		if config.load(CONFIG_FILE_PATH) != OK:
			push_error("[%s] Failed to load export.cfg." % _plugin_name)
			return

		_app_id = config.get_value(CONFIG_SECTION, KEY_APP_ID, "")
		_client_token = config.get_value(CONFIG_SECTION, KEY_CLIENT_TOKEN, "")

		if _app_id.is_empty():
			push_error("[%s] app_id is required in export.cfg." % _plugin_name)
		if _client_token.is_empty():
			push_error("[%s] client_token is required in export.cfg." % _plugin_name)

	func _get_android_manifest_element_contents(
			_platform: EditorExportPlatform, _debug: bool) -> String:
		var result := "\n\t<!-- Facebook package visibility -->\n"
		result += "\t<queries>\n"
		result += "\t\t<package android:name=\"com.facebook.katana\" />\n"
		result += "\t\t<package android:name=\"com.facebook.orca\" />\n"
		result += "\t</queries>\n"
		return result

	func _get_android_manifest_application_element_contents(
			_platform: EditorExportPlatform, _debug: bool) -> String:
		if _app_id.is_empty() or _client_token.is_empty():
			return ""
		var result := "\n\t\t<!-- Facebook SDK configuration -->\n"
		result += "\t\t<meta-data android:name=\"com.facebook.sdk.ApplicationId\"\n"
		result += "\t\t\tandroid:value=\"%s\" />\n" % _app_id
		result += "\t\t<meta-data android:name=\"com.facebook.sdk.ClientToken\"\n"
		result += "\t\t\tandroid:value=\"%s\" />\n" % _client_token
		result += "\t\t<activity android:name=\"com.facebook.FacebookActivity\"\n"
		result += "\t\t\tandroid:configChanges=\"keyboard|keyboardHidden|screenLayout|screenSize|orientation\" />\n"
		result += "\t\t<provider android:name=\"com.facebook.FacebookContentProvider\"\n"
		result += "\t\t\tandroid:authorities=\"com.facebook.app.FacebookContentProvider%s\"\n" % _app_id
		result += "\t\t\tandroid:exported=\"true\" />\n"
		return result


class IosExportPlugin extends EditorExportPlugin:
	const IOS_FRAMEWORKS: Array = [
		"UIKit.framework",
		"Security.framework",
		"SafariServices.framework",
	]
	const IOS_LINKER_FLAGS: Array = ["-ObjC"]

	# SPM packages added to the EXPORTED Godot iOS app's xcodeproj at the
	# `_end_generate_apple_embedded_project` hook. Must stay in sync with
	# ios/config/spm_dependencies.json (the wrapper plugin's own SPM list).
	# The user's app links these directly — our wrapper.a does NOT bundle them
	# (build_ios.sh strips them with `ar -d` after archive).
	const SPM_DEPENDENCIES: Array = [
		{
			"url": "https://github.com/facebook/facebook-ios-sdk",
			"version": "16.3.1",
			"products": ["FacebookCore", "FacebookLogin", "FacebookShare"],
		},
	]

	const CONFIG_FILE_PATH: String = "res://addons/GodotFacebook/export.cfg"
	const CONFIG_SECTION: String = "facebook"
	const KEY_APP_ID: String = "app_id"
	const KEY_CLIENT_TOKEN: String = "client_token"
	const KEY_DISPLAY_NAME: String = "display_name"

	var _plugin_name: String = PLUGIN_NAME
	var _app_id: String = ""
	var _client_token: String = ""
	var _display_name: String = ""
	# Captured from _export_begin so _export_end can derive the exported xcodeproj
	# path. Godot 4.7+ has a dedicated `_end_generate_apple_embedded_project(path,
	# will_build_archive)` callback that hands us the .xcodeproj path directly;
	# Godot 4.6 doesn't, so we reconstruct it from the export path here.
	var _export_path: String = ""
	# True iff the iOS export platform is the one being exported. _export_begin
	# fires for ALL platforms; we only want to react when it's iOS.
	var _is_ios_export: bool = false

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformIOS

	func _get_name() -> String:
		return _plugin_name

	func _export_begin(features: PackedStringArray, _is_debug: bool,
			path: String, _flags: int) -> void:
		# _export_begin fires for every platform — gate on the iOS feature tag.
		_is_ios_export = features.has("ios")
		if not _is_ios_export:
			return
		_export_path = path
		_load_config()
		for framework in IOS_FRAMEWORKS:
			add_apple_embedded_platform_framework(framework)
		for flag in IOS_LINKER_FLAGS:
			add_apple_embedded_platform_linker_flags(flag)
		# Godot 4.6 doesn't expose _get_ios_plist_content() as a virtual callback
		# (only 4.7+ does). Inject Info.plist keys imperatively here instead.
		var plist := _build_plist_content()
		if not plist.is_empty():
			add_apple_embedded_platform_plist_content(plist)

	# Godot 4.6 doesn't expose _end_generate_apple_embedded_project, so we hook
	# the generic _export_end and reconstruct the xcodeproj path from the
	# captured export path. (Godot 4.7+ should switch to the new callback.)
	func _export_end() -> void:
		if not _is_ios_export or _export_path.is_empty():
			return
		_inject_spm_dependencies_for_export_path(_export_path)

	# Derive the xcodeproj dir from the export path. Godot's export_path varies:
	#   - "./MyGame.ipa"        (full IPA build)         → ./MyGame.xcodeproj/
	#   - "./MyGame.xcodeproj"  (project-only export)    → use directly
	#   - "./MyGame"            (no extension)           → ./MyGame.xcodeproj/
	# Strip whichever known suffix is present so _inject_spm_dependencies()
	# can re-append `.xcodeproj` cleanly without double-suffixing.
	func _inject_spm_dependencies_for_export_path(a_export_path: String) -> void:
		var abs := ProjectSettings.globalize_path(a_export_path) if a_export_path.begins_with("res://") else a_export_path
		if not abs.is_absolute_path():
			# Godot returns project-relative paths for ./export/foo.ipa — convert.
			abs = ProjectSettings.globalize_path("res://").path_join(a_export_path)
		var base_dir := abs.get_base_dir()
		var basename := abs.get_file()
		if basename.ends_with(".ipa"):
			basename = basename.substr(0, basename.length() - 4)
		elif basename.ends_with(".xcodeproj"):
			basename = basename.substr(0, basename.length() - 10)
		_inject_spm_dependencies(base_dir, basename)

	# Writes a temporary Ruby script next to the exported xcodeproj, then runs
	# it for each SPM dep. Finally invokes `xcodebuild -resolvePackageDependencies`
	# so the packages are downloaded + Package.resolved is written.
	func _inject_spm_dependencies(a_base_dir: String, a_project_name: String) -> void:
		var project_file := "%s.xcodeproj" % a_project_name
		var project_path := a_base_dir.path_join(project_file)
		if not DirAccess.dir_exists_absolute(project_path):
			push_error("[%s] Exported Xcode project not found at '%s' — cannot inject SPM deps." % [_plugin_name, project_path])
			return

		var add_script_path := a_base_dir.path_join("add_dependency.rb")
		if not _create_script(add_script_path, ADD_DEPENDENCY_RUBY_SCRIPT):
			push_error("[%s] Failed to write add_dependency.rb to '%s'." % [_plugin_name, add_script_path])
			return

		print_rich("[color=lime][%s] Adding SPM dependencies to %s...[/color]" % [_plugin_name, project_path])
		for dep in SPM_DEPENDENCIES:
			for product in dep["products"]:
				var output: Array = []
				var code := OS.execute("ruby", [add_script_path, project_path, dep["url"], dep["version"], product],
						output, true, false)
				if code == 0:
					print_rich("[color=lime][%s]   ✓ %s @ %s (%s)[/color]" % [_plugin_name, product, dep["version"], dep["url"]])
				else:
					push_error("[%s]   ✗ %s failed to add: %s" % [_plugin_name, product, "\n".join(output)])

		# NOTE: do NOT run `xcodebuild -resolvePackageDependencies` here.
		# For SPM binary targets (FBSDK, AppsFlyerLib, Firebase, ...) a standalone
		# resolve creates SourcePackages/artifacts/<pkg>/<product>/ as EMPTY
		# directories without extracting the .xcframework inside. Then
		# `xcodebuild build` sees the dir exists, skips re-extraction, and fails
		# with "There is no XCFramework found at .../<product>.xcframework".
		# Letting `xcodebuild build` (CLI or Xcode GUI) handle both resolve AND
		# extract in one shot avoids the half-resolved state.
		var resolve_script_path := a_base_dir.path_join("resolve_dependencies.sh")
		var resolve_content := RESOLVE_DEPENDENCIES_BASH_SCRIPT % [
			ProjectSettings.globalize_path(a_base_dir.path_join(a_project_name)),
			a_project_name,
		]
		if not _create_script(resolve_script_path, resolve_content):
			push_warning("[%s] Failed to write resolve_dependencies.sh (non-fatal)." % _plugin_name)
		print_rich("[color=lime][%s] SPM deps injected. xcodebuild will resolve+extract on first build.[/color]" % _plugin_name)

	func _create_script(a_path: String, a_content: String) -> bool:
		var f := FileAccess.open(a_path, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(a_content)
		f.close()
		var output: Array = []
		var code := OS.execute("chmod", ["+x", a_path], output, true, false)
		return code == 0

	const ADD_DEPENDENCY_RUBY_SCRIPT := """
require 'xcodeproj'

project_path = ARGV[0]
url          = ARGV[1].strip
version      = ARGV[2].strip
product_name = ARGV[3].strip

unless File.exist?(project_path)
	puts \"Error: Xcode project not found at #{project_path}\"
	exit 1
end

if url.empty? || version.empty? || product_name.empty?
	puts \"Error: url, version, and product_name must all be non-empty.\"
	exit 1
end

begin
	project = Xcodeproj::Project.open(project_path)
	target = project.targets.first

	if target.nil?
		puts \"Error: No targets found in the Xcode project.\"
		exit 1
	end

	existing_dep = target.package_product_dependencies.find do |dep|
		dep.product_name == product_name
	end

	if existing_dep
		puts \"Warning: Product dependency '#{product_name}' already exists in the project. Skipping add.\"
	else
		pkg = project.root_object.package_references.find do |p|
			p.repositoryURL == url
		end

		if pkg
			puts \"Reusing existing package reference for '#{url}'.\"
		else
			pkg = project.new(Xcodeproj::Project::Object::XCRemoteSwiftPackageReference)
			pkg.repositoryURL = url
			pkg.requirement = {
				'kind' => 'upToNextMajorVersion',
				'minimumVersion' => version
			}
			project.root_object.package_references << pkg
		end

		ref = project.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
		ref.product_name = product_name
		ref.package = pkg
		target.package_product_dependencies << ref

		puts \"Added SPM dependency '#{product_name}' (#{url} @ #{version})\"
	end

	project.save
rescue => e
	puts \"An error occurred: #{e.message}\"
	exit 1
end
"""

	const RESOLVE_DEPENDENCIES_BASH_SCRIPT := """#!/bin/bash
set -e
xcodebuild -resolvePackageDependencies \\
		-project \"%s.xcodeproj\" \\
		-scheme \"%s\"
"""

	func _load_config() -> void:
		_app_id = ""
		_client_token = ""
		_display_name = ""

		if not FileAccess.file_exists(CONFIG_FILE_PATH):
			push_warning("[%s] export.cfg not found at %s — Info.plist Facebook keys won't be injected." % [_plugin_name, CONFIG_FILE_PATH])
			return

		var config := ConfigFile.new()
		if config.load(CONFIG_FILE_PATH) != OK:
			push_error("[%s] Failed to load export.cfg." % _plugin_name)
			return

		_app_id = config.get_value(CONFIG_SECTION, KEY_APP_ID, "")
		_client_token = config.get_value(CONFIG_SECTION, KEY_CLIENT_TOKEN, "")
		_display_name = config.get_value(CONFIG_SECTION, KEY_DISPLAY_NAME, "")

		if _app_id.is_empty():
			push_error("[%s] app_id is required in export.cfg for iOS." % _plugin_name)
		if _client_token.is_empty():
			push_error("[%s] client_token is required in export.cfg for iOS." % _plugin_name)

	func _build_plist_content() -> String:
		# Mirror Android manifest meta — write keys Facebook iOS SDK looks for at runtime.
		if _app_id.is_empty():
			return ""
		var lines: PackedStringArray = []
		lines.append("<key>FacebookAppID</key><string>%s</string>" % _app_id)
		lines.append("<key>FacebookClientToken</key><string>%s</string>" % _client_token)
		if not _display_name.is_empty():
			lines.append("<key>FacebookDisplayName</key><string>%s</string>" % _display_name)
		# URL types for fb<APP_ID> custom scheme (required for native login + share dialog).
		lines.append("<key>CFBundleURLTypes</key>")
		lines.append("<array>")
		lines.append("\t<dict>")
		lines.append("\t\t<key>CFBundleURLSchemes</key>")
		lines.append("\t\t<array>")
		lines.append("\t\t\t<string>fb%s</string>" % _app_id)
		lines.append("\t\t</array>")
		lines.append("\t</dict>")
		lines.append("</array>")
		# Schemes the app may query (Facebook + Messenger native apps for native-account login).
		lines.append("<key>LSApplicationQueriesSchemes</key>")
		lines.append("<array>")
		lines.append("\t<string>fbapi</string>")
		lines.append("\t<string>fbapi20130214</string>")
		lines.append("\t<string>fbapi20130410</string>")
		lines.append("\t<string>fbapi20130702</string>")
		lines.append("\t<string>fbapi20131010</string>")
		lines.append("\t<string>fbapi20131219</string>")
		lines.append("\t<string>fbapi20140410</string>")
		lines.append("\t<string>fbapi20140116</string>")
		lines.append("\t<string>fbapi20150313</string>")
		lines.append("\t<string>fbapi20150629</string>")
		lines.append("\t<string>fbapi20160328</string>")
		lines.append("\t<string>fbauth</string>")
		lines.append("\t<string>fb-messenger-share-api</string>")
		lines.append("\t<string>fbauth2</string>")
		lines.append("\t<string>fbshareextension</string>")
		lines.append("</array>")
		return "\n".join(lines)
