@tool
extends EditorPlugin

const PLUGIN_NAME: String = "zps_firebase"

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

	const ANDROID_DEPENDENCIES: Array = [
		"com.google.firebase:firebase-analytics:22.4.0",
		"com.google.firebase:firebase-crashlytics:19.4.3",
		"com.google.android.gms:play-services-auth:21.3.0",
	]
	const BUILD_GRADLE_PLUGIN_LINE := "id 'com.google.gms.google-services'"
	const SETTINGS_GRADLE_PLUGIN_LINE := "id 'com.google.gms.google-services' version '4.4.2' apply false"
	const BUILD_GRADLE_CRASHLYTICS_LINE := "id 'com.google.firebase.crashlytics'"
	const SETTINGS_GRADLE_CRASHLYTICS_LINE := "id 'com.google.firebase.crashlytics' version '3.0.3' apply false"

	# Where Gradle expects google-services.json to live (the Godot Android Build
	# Template root). The Google Services Gradle plugin reads it from here at
	# compile time to generate string resources.
	const GOOGLE_SERVICES_BUILD_TEMPLATE_PATH: String = "res://android/build/google-services.json"
	# Source paths searched in order. First hit wins. Lets devs commit
	# google-services.json to a path that ISN'T blown away when reinstalling
	# the Android Build Template (which wipes res://android/build/*).
	# Explicit `google_services_json` in export.cfg [firebase] beats all of these.
	const GOOGLE_SERVICES_DEFAULT_LOOKUP: Array = [
		"res://android/google-services.json",
		"res://google-services.json",
		"res://addons/zps_firebase/google-services.json",
	]

	const CONFIG_FILE_PATH: String = "res://addons/zps_firebase/export.cfg"
	const CONFIG_SECTION: String = "firebase"
	const KEY_GOOGLE_SERVICES_JSON: String = "google_services_json"


	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid


	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if debug:
			return PackedStringArray(["%s/bin/debug/%s-debug.aar" % [PLUGIN_NAME, PLUGIN_NAME]])
		else:
			return PackedStringArray(["%s/bin/release/%s-release.aar" % [PLUGIN_NAME, PLUGIN_NAME]])


	func _get_name() -> String:
		return PLUGIN_NAME


	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(ANDROID_DEPENDENCIES)


	func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		if not features.has("android"):
			return

		# Stage google-services.json into android/build/ if a source copy lives
		# elsewhere (so devs don't have to babysit a file inside a gitignored
		# build template dir).
		var has_google_services := _stage_google_services_json()

		if (not get_option("gradle_build/use_gradle_build")) or (not has_google_services):
			_clean_line_from_file("res://android/build/build.gradle", BUILD_GRADLE_PLUGIN_LINE)
			_clean_line_from_file("res://android/build/build.gradle", BUILD_GRADLE_CRASHLYTICS_LINE)
			_clean_line_from_file("res://android/build/settings.gradle", SETTINGS_GRADLE_PLUGIN_LINE)
			_clean_line_from_file("res://android/build/settings.gradle", SETTINGS_GRADLE_CRASHLYTICS_LINE)
			return

		_insert_line_if_missing("res://android/build/build.gradle",
				"id 'org.jetbrains.kotlin.android'", BUILD_GRADLE_PLUGIN_LINE)
		_insert_line_if_missing("res://android/build/build.gradle",
				BUILD_GRADLE_PLUGIN_LINE, BUILD_GRADLE_CRASHLYTICS_LINE)
		_insert_line_if_missing("res://android/build/settings.gradle",
				"id 'org.jetbrains.kotlin.android' version versions.kotlinVersion",
				SETTINGS_GRADLE_PLUGIN_LINE)
		_insert_line_if_missing("res://android/build/settings.gradle",
				SETTINGS_GRADLE_PLUGIN_LINE, SETTINGS_GRADLE_CRASHLYTICS_LINE)


	# Resolve google-services.json from (in order): export.cfg override → default
	# lookup paths → the build template itself (legacy). Copy whatever we find
	# into res://android/build/google-services.json so Gradle picks it up.
	# Returns true when the file ends up present at the build template path.
	func _stage_google_services_json() -> bool:
		var src := _resolve_google_services_source()
		if src.is_empty():
			return false
		if src == GOOGLE_SERVICES_BUILD_TEMPLATE_PATH:
			# Already in place — nothing to copy.
			return true
		# Build template dir might not exist yet (e.g. user hasn't installed
		# the Android Build Template). Bail quietly — Gradle build would have
		# failed anyway, no point staging into a missing dir.
		if not DirAccess.dir_exists_absolute("res://android/build"):
			push_warning("[zps_firebase] Found %s but android/build/ doesn't exist yet — install the Android Build Template via Project > Install Android Build Template first." % src)
			return false
		if not _copy_file(src, GOOGLE_SERVICES_BUILD_TEMPLATE_PATH):
			push_error("[zps_firebase] Failed to copy %s → %s" % [src, GOOGLE_SERVICES_BUILD_TEMPLATE_PATH])
			return FileAccess.file_exists(GOOGLE_SERVICES_BUILD_TEMPLATE_PATH)
		print_rich("[color=lime][zps_firebase] Staged google-services.json: %s → %s[/color]" % [
			src, GOOGLE_SERVICES_BUILD_TEMPLATE_PATH])
		return true


	func _resolve_google_services_source() -> String:
		var configured := _load_configured_google_services_path()
		if not configured.is_empty():
			if FileAccess.file_exists(configured):
				return configured
			push_warning("[zps_firebase] export.cfg %s='%s' but file does not exist — falling back to default lookup." % [
				KEY_GOOGLE_SERVICES_JSON, configured])
		for path in GOOGLE_SERVICES_DEFAULT_LOOKUP:
			if FileAccess.file_exists(path):
				return path
		# Last-resort: legacy location inside the build template itself.
		if FileAccess.file_exists(GOOGLE_SERVICES_BUILD_TEMPLATE_PATH):
			return GOOGLE_SERVICES_BUILD_TEMPLATE_PATH
		return ""


	func _load_configured_google_services_path() -> String:
		if not FileAccess.file_exists(CONFIG_FILE_PATH):
			return ""
		var config := ConfigFile.new()
		if config.load(CONFIG_FILE_PATH) != OK:
			return ""
		return String(config.get_value(CONFIG_SECTION, KEY_GOOGLE_SERVICES_JSON, "")).strip_edges()


	func _copy_file(src: String, dst: String) -> bool:
		var src_file := FileAccess.open(src, FileAccess.READ)
		if src_file == null:
			return false
		var bytes := src_file.get_buffer(src_file.get_length())
		src_file.close()
		var dst_file := FileAccess.open(dst, FileAccess.WRITE)
		if dst_file == null:
			return false
		dst_file.store_buffer(bytes)
		dst_file.close()
		return true


	func _insert_line_if_missing(file_path: String, after_line: String, insert_line: String) -> void:
		var text := FileAccess.open(file_path, FileAccess.READ).get_as_text()
		if text.contains(insert_line):
			return

		var lines := text.split("\n")
		var result := PackedStringArray()
		var inserted := false

		for line in lines:
			result.append(line)
			if not inserted and line.strip_edges() == after_line.strip_edges():
				var indent := ""
				for c in line:
					if c == " " or c == "\t":
						indent += c
					else:
						break
				result.append(indent + insert_line)
				inserted = true

		var file := FileAccess.open(file_path, FileAccess.WRITE)
		file.store_string("\n".join(result))
		file.close()


	func _clean_line_from_file(file_path: String, line_to_remove: String) -> void:
		if not FileAccess.file_exists(file_path):
			return
		var text := FileAccess.open(file_path, FileAccess.READ).get_as_text()
		if not text.contains(line_to_remove):
			return
		var file := FileAccess.open(file_path, FileAccess.WRITE)
		file.store_string(text.replace(line_to_remove, ""))
		file.close()


class IosExportPlugin extends EditorExportPlugin:
	const IOS_FRAMEWORKS: Array = [
		"UIKit.framework",
		"Security.framework",
		"SafariServices.framework",
	]
	const IOS_LINKER_FLAGS: Array = ["-ObjC"]

	# SPM packages added to the EXPORTED Godot iOS app's xcodeproj at the
	# `_end_generate_apple_embedded_project` hook. Must stay in sync with
	# ios/config/spm_dependencies.json. The user's app links these directly;
	# our wrapper.a does NOT bundle them (build_ios.sh strips them post-archive).
	#
	# NOTE on Analytics product naming:
	# - Firebase 10.x: "FirebaseAnalyticsWithoutAdIdSupport"
	# - Firebase 11.x+: renamed to "FirebaseAnalyticsCore" (same Analytics framework
	#   minus AdSupport linkage; new "FirebaseAnalyticsIdentitySupport" companion
	#   product opt-in for IDFA).
	# Picking FirebaseAnalyticsCore means the app does NOT need
	# NSUserTrackingUsageDescription and won't crash with
	# "Info.plist must contain an NSUserTrackingUsageDescription".
	# If you actually need IDFA tracking, switch to "FirebaseAnalytics" + add
	# NSUserTrackingUsageDescription to Info.plist via your app's plist or a
	# tracking-enabled plugin (e.g. godot-zps-tracking).
	#
	# NOTE on Firebase 12.x: requires iOS 15.0+. ios/config/config.properties
	# platform_version must be >= 15.0 (we bumped it).
	const SPM_DEPENDENCIES: Array = [
		{
			"url": "https://github.com/firebase/firebase-ios-sdk",
			"version": "12.13.0",
			"products": ["FirebaseAnalyticsCore", "FirebaseCrashlytics"],
		},
		{
			"url": "https://github.com/google/GoogleSignIn-iOS",
			"version": "7.1.0",
			"products": ["GoogleSignIn"],
		},
	]

	# Optional GoogleService-Info.plist path. Default: res://ios/GoogleService-Info.plist.
	# Override via export.cfg [firebase] google_service_info_plist key if needed.
	const CONFIG_FILE_PATH: String = "res://addons/zps_firebase/export.cfg"
	const CONFIG_SECTION: String = "firebase"
	const KEY_PLIST_PATH: String = "google_service_info_plist"
	# Google Sign-In credential keys — resolution priority for each value:
	#   1. Explicit key in this section (ios_url_scheme / ios_client_id)
	#   2. Legacy alias (reversed_client_id) — kept for back-compat
	#   3. Parsed from GoogleService-Info.plist (REVERSED_CLIENT_ID / CLIENT_ID)
	# Set both directly when you want Google Sign-In without bundling GoogleService-Info.plist
	# (e.g. credentials issued via the Google Cloud Console rather than Firebase Console).
	const KEY_IOS_URL_SCHEME: String = "ios_url_scheme"
	const KEY_IOS_CLIENT_ID: String = "ios_client_id"
	const KEY_LEGACY_REVERSED_CLIENT_ID: String = "reversed_client_id"
	const DEFAULT_PLIST_PATH: String = "res://ios/GoogleService-Info.plist"

	var _plist_path: String = DEFAULT_PLIST_PATH
	var _ios_url_scheme: String = ""
	var _ios_client_id: String = ""
	# Captured from _export_begin so _export_end can derive the exported xcodeproj
	# path. See FacebookPlugin.gd comments for the Godot 4.6 vs 4.7 callback story.
	var _export_path: String = ""
	var _is_ios_export: bool = false

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformIOS

	func _get_name() -> String:
		return PLUGIN_NAME

	func _export_begin(features: PackedStringArray, _is_debug: bool,
			path: String, _flags: int) -> void:
		_is_ios_export = features.has("ios")
		if not _is_ios_export:
			return
		_export_path = path
		_load_config()

		# Nuke any stale DerivedData for this xcodeproj name BEFORE Godot writes
		# the fresh project + SPM injection. Solves the recurring class of bugs
		# where SPM keeps half-resolved artifact dirs (empty `.xcframework`
		# folders) from a previous build, causing xcodebuild to fail with
		# "There is no XCFramework found at .../<product>.xcframework". CI in
		# particular hits this on rebuilds since gitlab-runner reuses cached
		# Xcode workspaces between jobs. Scoped to <ProjectName>-* so other
		# Xcode projects on the same machine aren't touched.
		_clean_derived_data_for_export_path(path)

		# Bundle GoogleService-Info.plist alongside the app — Firebase SDK looks
		# for it via [NSBundle mainBundle] pathForResource:@"GoogleService-Info" ofType:@"plist"]
		if FileAccess.file_exists(_plist_path):
			add_ios_bundle_file(_bundled_plist_path())
		else:
			push_warning("[zps_firebase] %s not found — Firebase will fail to configure on launch." % _plist_path)

		for framework in IOS_FRAMEWORKS:
			add_apple_embedded_platform_framework(framework)
		for flag in IOS_LINKER_FLAGS:
			add_apple_embedded_platform_linker_flags(flag)
		# Godot 4.6 doesn't expose _get_ios_plist_content() as virtual callback —
		# use imperative add_apple_embedded_platform_plist_content() instead.
		var plist := _build_plist_content()
		if not plist.is_empty():
			add_apple_embedded_platform_plist_content(plist)

	# Wipe Xcode DerivedData entries matching the exported project name.
	# Pattern: ~/Library/Developer/Xcode/DerivedData/<ProjectName>-<hash>/
	# Triggered at _export_begin so the fresh SPM resolve has nowhere to inherit
	# stale binary artifact dirs (the main reason gitlab CI was failing).
	#
	# Scoped by project basename — DOES NOT touch DerivedData of other Xcode
	# projects on the same developer machine. Use the full `rm -rf
	# ~/Library/Developer/Xcode/DerivedData/` form only on dedicated CI runners
	# where no other projects share the cache.
	func _clean_derived_data_for_export_path(a_export_path: String) -> void:
		var abs := ProjectSettings.globalize_path(a_export_path) if a_export_path.begins_with("res://") else a_export_path
		var basename := abs.get_file()
		if basename.ends_with(".ipa"):
			basename = basename.substr(0, basename.length() - 4)
		elif basename.ends_with(".xcodeproj"):
			basename = basename.substr(0, basename.length() - 10)
		if basename.is_empty():
			return
		# Xcode replaces spaces with underscores in DerivedData dir names.
		var dd_basename := basename.replace(" ", "_")
		# `~` won't expand inside GDScript paths — resolve via env HOME.
		var home := OS.get_environment("HOME")
		if home.is_empty():
			return
		var dd_root := home.path_join("Library/Developer/Xcode/DerivedData")
		if not DirAccess.dir_exists_absolute(dd_root):
			return  # Fresh machine, nothing to clean.

		var dir := DirAccess.open(dd_root)
		if dir == null:
			return
		var removed := 0
		dir.list_dir_begin()
		var entry := dir.get_next()
		while entry != "":
			if dir.current_is_dir() and entry.begins_with(dd_basename + "-"):
				var full := dd_root.path_join(entry)
				var output: Array = []
				var code := OS.execute("rm", ["-rf", full], output, true, false)
				if code == 0:
					removed += 1
			entry = dir.get_next()
		dir.list_dir_end()
		if removed > 0:
			print_rich("[color=lime][zps_firebase] Cleared %d stale DerivedData dir(s) matching '%s-*'[/color]" % [removed, dd_basename])

	# Godot 4.6: _export_end fires for all platforms after export completes.
	# Gate on _is_ios_export captured in _export_begin.
	func _export_end() -> void:
		if not _is_ios_export or _export_path.is_empty():
			return
		_inject_spm_dependencies_for_export_path(_export_path)
		_merge_cfbundle_url_types_for_export_path(_export_path)
		_add_crashlytics_run_script_for_export_path(_export_path)
		_propagate_dev_team_to_project_for_export_path(_export_path)

	# SPM resource bundle targets (Firebase_FirebaseCrashlytics,
	# GoogleSignIn_GoogleSignIn, GTMSessionFetcher_GTMSessionFetcherCore,
	# GoogleUtilities_GoogleUtilities-Environment, Firebase_FirebaseInstallations…)
	# require code signing under fastlane/CI's manual-signing flow but have no
	# target-level DEVELOPMENT_TEAM, so they MUST inherit it from the project's
	# XCBuildConfiguration. Godot only writes DEVELOPMENT_TEAM at the main app
	# target level (from application/app_store_team_id), leaving the project-level
	# settings empty — Archive fails with:
	#   error: Signing for "Firebase_FirebaseCrashlytics" requires a development team.
	# Mirror the team ID up to project level here. Idempotent.
	func _propagate_dev_team_to_project_for_export_path(a_export_path: String) -> void:
		var team_id: String = ""
		# get_option() throws if the preset hasn't declared the key — guard with
		# a try-like pattern (in_array of platform options).
		var v = get_option("application/app_store_team_id")
		if v != null:
			team_id = String(v).strip_edges()
		if team_id.is_empty():
			return  # Nothing to propagate.

		var abs := ProjectSettings.globalize_path(a_export_path) if a_export_path.begins_with("res://") else a_export_path
		var base_dir := abs.get_base_dir()
		var basename := abs.get_file()
		if basename.ends_with(".ipa"):
			basename = basename.substr(0, basename.length() - 4)
		elif basename.ends_with(".xcodeproj"):
			basename = basename.substr(0, basename.length() - 10)
		var project_path := base_dir.path_join("%s.xcodeproj" % basename)
		if not DirAccess.dir_exists_absolute(project_path):
			return

		var ruby_path := base_dir.path_join("set_project_dev_team.rb")
		if not _create_script(ruby_path, SET_PROJECT_DEV_TEAM_RUBY_SCRIPT):
			push_error("[zps_firebase] Failed to write set_project_dev_team.rb.")
			return

		var output: Array = []
		var code := OS.execute("ruby", [ruby_path, project_path, team_id], output, true, false)
		if code == 0:
			print_rich("[color=lime][zps_firebase] %s[/color]" % "\n".join(output).strip_edges())
		else:
			push_error("[zps_firebase] Failed to propagate DEVELOPMENT_TEAM: %s" % "\n".join(output))

	# Add a "Run Crashlytics Upload Symbols" Run Script build phase to the
	# exported xcodeproj. Without this, every release/archive build leaves
	# Firebase Crashlytics unable to symbolicate stack traces (Console shows
	# "Missing dSYM" warnings + crashes display as raw hex addresses).
	# Idempotent — skipped if the phase already exists.
	func _add_crashlytics_run_script_for_export_path(a_export_path: String) -> void:
		var abs := ProjectSettings.globalize_path(a_export_path) if a_export_path.begins_with("res://") else a_export_path
		if not abs.is_absolute_path():
			abs = ProjectSettings.globalize_path("res://").path_join(a_export_path)
		var base_dir := abs.get_base_dir()
		var basename := abs.get_file()
		if basename.ends_with(".ipa"):
			basename = basename.substr(0, basename.length() - 4)
		elif basename.ends_with(".xcodeproj"):
			basename = basename.substr(0, basename.length() - 10)
		var project_path := base_dir.path_join("%s.xcodeproj" % basename)
		if not DirAccess.dir_exists_absolute(project_path):
			return  # _inject_spm_dependencies already complained.

		var ruby_path := base_dir.path_join("add_crashlytics_run_script.rb")
		if not _create_script(ruby_path, ADD_CRASHLYTICS_RUN_SCRIPT_RUBY):
			push_error("[zps_firebase] Failed to write add_crashlytics_run_script.rb.")
			return

		var output: Array = []
		var code := OS.execute("ruby", [ruby_path, project_path], output, true, false)
		if code == 0:
			print_rich("[color=lime][zps_firebase] %s[/color]" % "\n".join(output).strip_edges())
		else:
			push_error("[zps_firebase] Failed to add Crashlytics Run Script:\n%s" % "\n".join(output))

	# When multiple iOS plugins each call add_apple_embedded_platform_plist_content()
	# with their own <key>CFBundleURLTypes</key>...<array>...</array> block, Godot
	# concatenates them as raw text — producing DUPLICATE top-level keys in the
	# generated Info.plist. Apple's plist parser then keeps only one (last-wins),
	# silently dropping every other plugin's URL scheme. For us that means
	# enabling Google Sign-In via this plugin kills Facebook's fb<APP_ID> scheme.
	# Fix: read the freshly-generated Info.plist, splice all CFBundleURLTypes
	# arrays into a single merged one, write back. Idempotent — no-op if 0 or 1
	# CFBundleURLTypes blocks exist.
	func _merge_cfbundle_url_types_for_export_path(a_export_path: String) -> void:
		var abs := ProjectSettings.globalize_path(a_export_path) if a_export_path.begins_with("res://") else a_export_path
		var base_dir := abs.get_base_dir()
		var basename := abs.get_file()
		if basename.ends_with(".ipa"):
			basename = basename.substr(0, basename.length() - 4)
		elif basename.ends_with(".xcodeproj"):
			basename = basename.substr(0, basename.length() - 10)
		var plist_path := base_dir.path_join(basename).path_join("%s-Info.plist" % basename)
		if not FileAccess.file_exists(plist_path):
			# Quietly skip — different Godot versions might lay out the bundle dir
			# differently; the build will still succeed without the merge if there
			# happened to be only one CFBundleURLTypes anyway.
			return

		var f := FileAccess.open(plist_path, FileAccess.READ)
		if f == null:
			return
		var content := f.get_as_text()
		f.close()

		const URLTYPES_KEY := "<key>CFBundleURLTypes</key>"
		var blocks: Array = []
		var search_from := 0
		while true:
			var key_idx := content.find(URLTYPES_KEY, search_from)
			if key_idx < 0:
				break
			var array_open := content.find("<array>", key_idx)
			if array_open < 0:
				break
			# CFBundleURLTypes is an array of dicts that each contain a
			# CFBundleURLSchemes <array>. Naïvely matching the first </array>
			# closes the INNER (CFBundleURLSchemes) array — corrupting the merge.
			# Walk forward maintaining <array>/</array> depth instead.
			var depth := 1
			var scan := array_open + 7  # 7 = len("<array>")
			var array_close := -1
			while scan < content.length():
				var next_open := content.find("<array>", scan)
				var next_close := content.find("</array>", scan)
				if next_close < 0:
					break
				if next_open >= 0 and next_open < next_close:
					depth += 1
					scan = next_open + 7
				else:
					depth -= 1
					if depth == 0:
						array_close = next_close
						break
					scan = next_close + 8  # 8 = len("</array>")
			if array_close < 0:
				break  # Malformed plist — bail out safely.
			# Inner content lies between <array> (7 chars) and the OUTER </array>.
			var inner := content.substr(array_open + 7, array_close - array_open - 7)
			blocks.append({
				"start": key_idx,
				"end": array_close + 8,  # 8 = len("</array>")
				"inner": inner,
			})
			search_from = array_close + 8

		if blocks.size() < 2:
			return  # Nothing to merge.

		# Build combined block: keep the original whitespace inside each <dict>...</dict>
		# entry verbatim and just concatenate.
		var merged := "%s\n\t<array>%s\n\t</array>" % [
			URLTYPES_KEY,
			"".join(blocks.map(func(b): return b["inner"])),
		]

		# Reassemble file: replace first block with merged, drop the rest entirely.
		var first: Dictionary = blocks[0]
		var result := content.substr(0, first["start"]) + merged
		var cursor: int = first["end"]
		for i in range(1, blocks.size()):
			var b: Dictionary = blocks[i]
			# Keep text between the previous block's end and this block's start
			# (other unrelated plist keys live in there).
			result += content.substr(cursor, b["start"] - cursor)
			cursor = b["end"]
		# Trailing text after the last block.
		result += content.substr(cursor)

		var out := FileAccess.open(plist_path, FileAccess.WRITE)
		if out == null:
			push_error("[zps_firebase] Could not open %s for writing — duplicate CFBundleURLTypes left in place." % plist_path)
			return
		out.store_string(result)
		out.close()
		print_rich("[color=lime][zps_firebase] Merged %d CFBundleURLTypes blocks in %s[/color]" % [
			blocks.size(), plist_path.get_file()])

	func _inject_spm_dependencies_for_export_path(a_export_path: String) -> void:
		# Handles three export_path shapes: ".ipa" (full build), ".xcodeproj"
		# (project-only) or no extension. _inject_spm_dependencies re-appends
		# ".xcodeproj", so we strip any known suffix first.
		var abs := ProjectSettings.globalize_path(a_export_path) if a_export_path.begins_with("res://") else a_export_path
		if not abs.is_absolute_path():
			abs = ProjectSettings.globalize_path("res://").path_join(a_export_path)
		var base_dir := abs.get_base_dir()
		var basename := abs.get_file()
		if basename.ends_with(".ipa"):
			basename = basename.substr(0, basename.length() - 4)
		elif basename.ends_with(".xcodeproj"):
			basename = basename.substr(0, basename.length() - 10)
		_inject_spm_dependencies(base_dir, basename)

	func _inject_spm_dependencies(a_base_dir: String, a_project_name: String) -> void:
		var project_file := "%s.xcodeproj" % a_project_name
		var project_path := a_base_dir.path_join(project_file)
		if not DirAccess.dir_exists_absolute(project_path):
			push_error("[zps_firebase] Exported Xcode project not found at '%s'." % project_path)
			return

		var add_script_path := a_base_dir.path_join("add_dependency.rb")
		if not _create_script(add_script_path, ADD_DEPENDENCY_RUBY_SCRIPT):
			push_error("[zps_firebase] Failed to write add_dependency.rb.")
			return

		print_rich("[color=lime][zps_firebase] Adding SPM dependencies to %s...[/color]" % project_path)
		for dep in SPM_DEPENDENCIES:
			for product in dep["products"]:
				var output: Array = []
				var code := OS.execute("ruby", [add_script_path, project_path, dep["url"], dep["version"], product],
						output, true, false)
				if code == 0:
					print_rich("[color=lime][zps_firebase]   ✓ %s @ %s[/color]" % [product, dep["version"]])
				else:
					push_error("[zps_firebase]   ✗ %s failed: %s" % [product, "\n".join(output)])

		# NOTE: do NOT run `xcodebuild -resolvePackageDependencies` here.
		# For SPM binary targets (Firebase, GoogleSignIn — and FBSDK, AppsFlyerLib
		# from sibling plugins), a standalone resolve creates
		# SourcePackages/artifacts/<pkg>/<product>/ as EMPTY directories without
		# extracting the .xcframework inside. Then `xcodebuild build` sees the
		# dir exists, skips re-extraction, and fails with:
		#   "There is no XCFramework found at .../<product>.xcframework"
		# Letting `xcodebuild build` (CLI or Xcode GUI) handle both resolve AND
		# extract in one shot avoids the half-resolved state. We still emit the
		# resolve_dependencies.sh on disk for manual debugging if needed.
		var resolve_script_path := a_base_dir.path_join("resolve_dependencies.sh")
		var resolve_content := RESOLVE_DEPENDENCIES_BASH_SCRIPT % [
			ProjectSettings.globalize_path(a_base_dir.path_join(a_project_name)),
			a_project_name,
		]
		if not _create_script(resolve_script_path, resolve_content):
			push_warning("[zps_firebase] Failed to write resolve_dependencies.sh (non-fatal).")
		print_rich("[color=lime][zps_firebase] SPM deps injected. xcodebuild will resolve+extract on first build.[/color]")

	func _create_script(a_path: String, a_content: String) -> bool:
		var f := FileAccess.open(a_path, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(a_content)
		f.close()
		var output: Array = []
		return OS.execute("chmod", ["+x", a_path], output, true, false) == 0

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
		puts \"Warning: '#{product_name}' already exists. Skipping.\"
	else
		pkg = project.root_object.package_references.find do |p|
			p.repositoryURL == url
		end

		if pkg
			puts \"Reusing package reference for '#{url}'.\"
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

		puts \"Added '#{product_name}' (#{url} @ #{version})\"
	end

	project.save
rescue => e
	puts \"Error: #{e.message}\"
	exit 1
end
"""

	const RESOLVE_DEPENDENCIES_BASH_SCRIPT := """#!/bin/bash
set -e
xcodebuild -resolvePackageDependencies \\
		-project \"%s.xcodeproj\" \\
		-scheme \"%s\"
"""

	# Walk every XCBuildConfiguration in the project's PBXProject build config
	# list (NOT the main target's list — that one already has DEVELOPMENT_TEAM
	# from Godot's exporter) and set DEVELOPMENT_TEAM. SPM-resolved targets
	# inherit project-level build settings, so this satisfies their signing
	# requirement without per-target patching.
	const SET_PROJECT_DEV_TEAM_RUBY_SCRIPT := """# encoding: utf-8
# frozen_string_literal: true
# Force UTF-8 default external encoding so Xcodeproj's file I/O doesn't choke
# on non-ASCII bytes (e.g. en-dashes Godot writes into Info.plist additions).
Encoding.default_external = Encoding::UTF_8
Encoding.default_internal = Encoding::UTF_8
require 'xcodeproj'

project_path = ARGV[0]
team_id      = ARGV[1].strip

unless File.exist?(project_path)
	puts \"Error: Xcode project not found at #{project_path}\"
	exit 1
end

begin
	project = Xcodeproj::Project.open(project_path)
	updated = 0
	# project.build_configurations returns the PROJECT-level configurations
	# (those owned by the PBXProject's buildConfigurationList) — NOT target
	# configurations. Setting DEVELOPMENT_TEAM here is inherited by every
	# target that doesn't override it (SPM resource bundles fall in this set).
	project.build_configurations.each do |config|
		current = config.build_settings['DEVELOPMENT_TEAM']
		next if current == team_id
		config.build_settings['DEVELOPMENT_TEAM'] = team_id
		updated += 1
	end
	project.save
	if updated > 0
		puts \"Propagated DEVELOPMENT_TEAM='#{team_id}' to #{updated} project-level build configuration(s)\"
	else
		puts \"DEVELOPMENT_TEAM already set at project level. Skipping.\"
	end
rescue => e
	puts \"Error: #{e.message}\"
	exit 1
end
"""

	# Adds a "Run Crashlytics Upload Symbols" PBXShellScriptBuildPhase to the
	# first app target. The script body invokes Firebase's `run` wrapper which
	# auto-discovers Crashlytics from the SPM checkout, picks up the dSYM via
	# Xcode env vars (${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}) and
	# uploads to the project keyed by GoogleService-Info.plist.
	#
	# Idempotent: looks up phase by name and bails if already attached.
	const ADD_CRASHLYTICS_RUN_SCRIPT_RUBY := """
require 'xcodeproj'

project_path = ARGV[0]
phase_name   = 'Run Crashlytics Upload Symbols'

unless File.exist?(project_path)
	puts \"Error: Xcode project not found at #{project_path}\"
	exit 1
end

begin
	project = Xcodeproj::Project.open(project_path)
	target = project.targets.first
	if target.nil?
		puts \"Error: No targets found in the Xcode project.\"
		exit 1
	end

	if target.shell_script_build_phases.any? { |p| p.name == phase_name }
		puts \"Crashlytics Run Script already attached. Skipping.\"
		exit 0
	end

	phase = target.new_shell_script_build_phase(phase_name)
	# Pin to /bin/sh — matches Firebase docs sample + survives Xcode shell drift.
	phase.shell_path = '/bin/sh'
	phase.shell_script = <<~'SCRIPT'
		# Firebase Crashlytics dSYM uploader (SPM install path).
		# `run` is the official wrapper; falls back to upload-symbols internally.
		# It auto-locates GoogleService-Info.plist via the built app bundle, so no
		# -gsp flag is required as long as the plist is bundled (Godot adds it
		# via add_ios_bundle_file in the IosExportPlugin._export_begin).
		RUN_SCRIPT_PATH=\"${BUILD_DIR%/Build/*}/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/run\"
		if [ ! -x \"$RUN_SCRIPT_PATH\" ]; then
			echo \"warning: Firebase Crashlytics run script not found at $RUN_SCRIPT_PATH — dSYM upload skipped. Did SPM resolve firebase-ios-sdk?\"
			exit 0
		fi
		\"$RUN_SCRIPT_PATH\"
		# Touch the marker file so Xcode sees the declared output exist —
		# silences the 'will be run during every build' warning without
		# breaking incremental builds.
		mkdir -p \"$(dirname \"$SCRIPT_OUTPUT_FILE_0\")\"
		touch \"$SCRIPT_OUTPUT_FILE_0\"
	SCRIPT
	# Input file list lets Xcode skip the phase when nothing changed, AND tells
	# Xcode to wait for the dSYM + Info.plist artifacts to exist before running.
	phase.input_paths = [
		'${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Resources/DWARF/${TARGET_NAME}',
		'$(SRCROOT)/$(BUILT_PRODUCTS_DIR)/$(INFOPLIST_PATH)',
	]
	# Declared output is a sentinel file in DerivedSources. Required so Xcode
	# stops emitting 'no outputs' warning. Real Crashlytics upload is a side
	# effect of `run` (HTTP POST) — there's no deterministic file on disk.
	phase.output_paths = [
		'${DERIVED_FILE_DIR}/firebase-crashlytics-uploaded.marker',
	]

	project.save
	puts \"Added '#{phase_name}' Run Script phase to target '#{target.name}'\"
rescue => e
	puts \"Error: #{e.message}\"
	exit 1
end
"""

	func _load_config() -> void:
		_plist_path = DEFAULT_PLIST_PATH
		_ios_url_scheme = ""
		_ios_client_id = ""

		if not FileAccess.file_exists(CONFIG_FILE_PATH):
			# Config file is optional; rely on defaults.
			return

		var config = ConfigFile.new()
		if config.load(CONFIG_FILE_PATH) != OK:
			push_error("[zps_firebase] Failed to load export.cfg.")
			return

		_plist_path = config.get_value(CONFIG_SECTION, KEY_PLIST_PATH, DEFAULT_PLIST_PATH)
		# Priority: explicit ios_url_scheme > legacy reversed_client_id alias.
		_ios_url_scheme = config.get_value(CONFIG_SECTION, KEY_IOS_URL_SCHEME, "")
		if _ios_url_scheme.is_empty():
			_ios_url_scheme = config.get_value(CONFIG_SECTION, KEY_LEGACY_REVERSED_CLIENT_ID, "")
		_ios_client_id = config.get_value(CONFIG_SECTION, KEY_IOS_CLIENT_ID, "")

		# Fall back to GoogleService-Info.plist for any value still empty. Lets
		# devs ship either (a) the plist only, (b) explicit credentials only, or
		# (c) the plist for some values and overrides for others.
		if FileAccess.file_exists(_plist_path):
			if _ios_url_scheme.is_empty():
				_ios_url_scheme = _read_plist_string(_plist_path, "REVERSED_CLIENT_ID")
			if _ios_client_id.is_empty():
				_ios_client_id = _read_plist_string(_plist_path, "CLIENT_ID")

	# Parse a top-level <key>NAME</key><string>VALUE</string> pair from an XML
	# .plist file. Minimal scan — Godot 4 doesn't ship a plist module and adding
	# a regex dep just for two strings isn't worth it.
	func _read_plist_string(path: String, key_name: String) -> String:
		var content := FileAccess.open(path, FileAccess.READ).get_as_text()
		var key_marker := "<key>%s</key>" % key_name
		var idx := content.find(key_marker)
		if idx == -1:
			return ""
		var rest := content.substr(idx + key_marker.length())
		var open_tag := rest.find("<string>")
		var close_tag := rest.find("</string>", open_tag)
		if open_tag == -1 or close_tag == -1:
			return ""
		return rest.substr(open_tag + 8, close_tag - open_tag - 8).strip_edges()

	# The native side signs in with [FIRApp defaultApp].options.clientID (the plist CLIENT_ID) when it is set and
	# only falls back to Info.plist GIDClientID. With an explicit ios_client_id of another Google project (ICA: the
	# plist is ica-zps 619092479776, the iOS app's client is 574641326671), GIDSignIn asked for the plist client's
	# URL scheme, which Info.plist doesn't register: NSException, the app crashed on the Google button. So the
	# bundled copy leaves out CLIENT_ID / REVERSED_CLIENT_ID (Analytics / Crashlytics don't use them) and the
	# configured client wins.
	const STRIPPED_PLIST_DIR: String = "res://.godot/zps_firebase"

	func _bundled_plist_path() -> String:
		if _ios_client_id.is_empty():
			return _plist_path
		var plist_client := _read_plist_string(_plist_path, "CLIENT_ID")
		if plist_client.is_empty() or plist_client == _ios_client_id:
			return _plist_path
		var text := FileAccess.get_file_as_string(_plist_path)
		var re := RegEx.create_from_string("\\s*<key>(CLIENT_ID|REVERSED_CLIENT_ID)</key>\\s*<string>[^<]*</string>")
		text = re.sub(text, "", true)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STRIPPED_PLIST_DIR))
		var out := STRIPPED_PLIST_DIR.path_join("GoogleService-Info.plist")
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f == null:
			push_error("[zps_firebase] cannot write %s: Google Sign-In will ask for the plist client's URL scheme." % out)
			return _plist_path
		f.store_string(text)
		f.close()
		print_rich("[color=lime][zps_firebase] Bundled GoogleService-Info.plist without CLIENT_ID: Google Sign-In uses %s[/color]" % _ios_client_id)
		return out

	func _build_plist_content() -> String:
		# Google Sign-In needs two Info.plist artifacts so the OAuth flow can
		# (a) redirect back into the app via custom URL scheme and (b) find the
		# client ID without going through Firebase's [FIRApp configure].
		var lines: PackedStringArray = []
		# Make "Crashlytics enabled" explicit at the bundle level so crashes that
		# happen BEFORE Firebase.init() runs are still captured. SDK default is
		# already true, but pinning it here protects against accidental override.
		lines.append("<key>FirebaseCrashlyticsCollectionEnabled</key>")
		lines.append("<true/>")
		if not _ios_url_scheme.is_empty():
			lines.append("<key>CFBundleURLTypes</key>")
			lines.append("<array>")
			lines.append("\t<dict>")
			lines.append("\t\t<key>CFBundleURLSchemes</key>")
			lines.append("\t\t<array>")
			lines.append("\t\t\t<string>%s</string>" % _ios_url_scheme.xml_escape())
			lines.append("\t\t</array>")
			lines.append("\t</dict>")
			lines.append("</array>")
		if not _ios_client_id.is_empty():
			# GIDClientID is the standard Info.plist key that GoogleSignIn-iOS
			# reads when no GIDConfiguration is provided programmatically. Our
			# native side also reads it as fallback when FIROptions.clientID is
			# unavailable (e.g. Firebase wasn't configured).
			lines.append("<key>GIDClientID</key>")
			lines.append("<string>%s</string>" % _ios_client_id.xml_escape())
		return "\n".join(lines)
