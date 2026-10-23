## CdnManifest — pure data: parse manifest JSON, compare versions, diff MD5 assets.
## NO I/O, NO Node. Fully unit-testable.
class_name CdnManifest
extends RefCounted


## Returns true if remote_version > local_version. Integer compare.
## Empty string parsed as 0.
static func is_newer(local_version: String, remote_version: String) -> bool:
	return int(local_version) < int(remote_version)


## Parse version.manifest JSON text. Returns empty dict if invalid.
## Uses JSON.new().parse() to avoid the engine ERROR log that
## parse_string() emits on malformed input (test-friendly + library-clean).
static func parse_version(json: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(json) != OK:
		return {}
	var parsed: Variant = j.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


## Parse project.manifest JSON text. Returns empty dict if invalid.
## Always normalizes `files` field to a dict (empty if missing).
static func parse_project(json: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(json) != OK:
		return {}
	var parsed: Variant = j.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	if not parsed.has("files") or typeof(parsed["files"]) != TYPE_DICTIONARY:
		parsed["files"] = {}
	return parsed


## Compare local vs remote file maps. Returns list of file names that need
## download (MD5 mismatch OR not present locally).
## Local entries not in remote are NOT included (caller's FINALIZING step
## removes them via remove_outdated).
static func diff_files(local: Dictionary, remote: Dictionary) -> Array[String]:
	var update_files: Array[String] = []
	for file_name: String in remote.keys():
		var remote_entry: Dictionary = remote[file_name]
		var remote_md5: String = String(remote_entry.get("md5", ""))
		var local_entry: Dictionary = local.get(file_name, {})
		var local_md5: String = String(local_entry.get("md5", ""))
		if remote_md5 != local_md5:
			update_files.append(file_name)
	return update_files
