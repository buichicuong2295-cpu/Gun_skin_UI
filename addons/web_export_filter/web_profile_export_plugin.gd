@tool
extends EditorExportPlugin
## Web export of a prototype (tools/web_export/export.ps1 sets the env vars; outside web exports this does nothing).
##
## WEB_PROFILE=<name>: pack only the media (MEDIA_EXT: textures, sounds, Spine skeletons — ~95% of the pck) listed in
## tools/web_export/profiles/<name>.txt and the dependencies of the scenes / resources listed there. Scripts, scenes,
## .tres, json, fonts are always packed (small, and a missing one breaks code far from where it is used).
## Profile lines: a res:// file, or a folder ending in "/" (everything under it); "#" starts a comment.
## WEB_PROFILE_REPORT=<path>: write the kept / skipped sizes per folder there.
##
## WEB_TEXTURES=webp (default) | vram: the textures imported VRAM compressed (802 of 860, right for the phones' GPU
## memory) ship in the pck as BPTC + ASTC .ctex, ~1 byte per pixel each: the whole game is 1.2 GB, the login screen
## alone ~300 MB. webp packs each one as a lossy WebP PortableCompressedTexture2D instead (a few times smaller to
## download, RGBA8 in GPU memory once loaded) and points the original path at it with a "<path>.remap" file, the
## way the export remaps .tscn to .scn: ResourceLoader follows it for load(), ext_resource and uid alike.
## WEB_WEBP_QUALITY=0.85 by default. Encoded textures are cached in WEBP_CACHE by source + import options + quality
## (the first export of a profile spends most of its time encoding).

const PROFILE_DIR := "res://tools/web_export/profiles/"
## Spine skeletons too: the 393 .spine-json are 53 MB of the pck, the login screen loads 74 of them.
const MEDIA_EXT: PackedStringArray = ["png", "jpg", "jpeg", "webp", "mp3", "ogg", "wav", "spine-json", "skel"]
const IMAGE_EXT: PackedStringArray = ["png", "jpg", "jpeg", "webp"]
const WEBP_DIR := "res://.web_textures/"
const WEBP_CACHE := "user://web_export_cache/"

var _web := false
var _filtering := false
var _webp := false
var _webpQuality := 0.85
var _files: Dictionary[String, bool] = {}
var _folders: PackedStringArray = []
var _hits: Dictionary[String, int] = {}  # profile entry -> media files it kept (0 = typo / moved file)
var _kept: Dictionary[String, Vector2i] = {}  # folder -> (files, bytes)
var _skipped: Dictionary[String, Vector2i] = {}
var _webpCount := Vector2i.ZERO  # (textures, bytes written)
var _reportPath := ""


func _get_name() -> String:
	return "WebProfileExport"


func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_web = "web" in features
	_files.clear()
	_folders.clear()
	_hits.clear()
	_kept.clear()
	_skipped.clear()
	_webpCount = Vector2i.ZERO
	_filtering = false
	_webp = false
	if not _web:
		return
	var textures := OS.get_environment("WEB_TEXTURES")
	if textures not in ["", "webp", "vram"]:
		push_error("[WebExportFilter] WEB_TEXTURES=%s: use webp or vram" % textures)
	_webp = textures != "vram"
	if OS.get_environment("WEB_WEBP_QUALITY") != "":
		_webpQuality = clampf(OS.get_environment("WEB_WEBP_QUALITY").to_float(), 0.1, 1.0)
	print("[WebExportFilter] textures: %s" % ("webp q%.2f" % _webpQuality if _webp else "vram"))

	var profile := OS.get_environment("WEB_PROFILE")
	if profile == "":
		return
	var file := PROFILE_DIR + profile + ".txt"
	if not FileAccess.file_exists(file):
		push_error("[WebExportFilter] no profile %s (record one: tools/web_export/record.ps1)" % file)
		return
	_filtering = true
	var entries := parseProfile(FileAccess.get_file_as_string(file))
	for e in entries:
		_hits[e] = 0
		if e.ends_with("/"):
			_folders.append(e)
		else:
			_addWithDependencies(e)
	_reportPath = OS.get_environment("WEB_PROFILE_REPORT")
	print("[WebExportFilter] profile %s: %d entries" % [profile, entries.size()])


## The res:// entries of a profile text, in order, without comments / blank lines.
static func parseProfile(text: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for line in text.split("\n"):
		var s := line.get_slice("#", 0).strip_edges()
		if s.begins_with("res://"):
			out.append(s)
	return out


static func isMedia(path: String) -> bool:
	return path.get_extension().to_lower() in MEDIA_EXT


## A listed scene / resource drags its textures and sounds along (a .tscn -> AtlasTexture .tres -> sheet .png).
func _addWithDependencies(path: String) -> void:
	if _files.has(path):
		return
	_files[path] = true
	if isMedia(path) or not ResourceLoader.exists(path):
		return
	for dep in ResourceLoader.get_dependencies(path):
		var p := dep.get_slice("::", dep.get_slice_count("::") - 1)  # "uid://...::Type::res://path" or a bare path
		if p.begins_with("uid://"):
			var id := ResourceUID.text_to_id(p)
			p = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
		if p.begins_with("res://"):
			_addWithDependencies(p)


func _export_file(path: String, type: String, _features: PackedStringArray) -> void:
	if not _web or not isMedia(path):
		return
	if _filtering and not _keep(path):
		skip()
		return
	if _webp and type == "CompressedTexture2D" and path.get_extension().to_lower() in IMAGE_EXT \
			and _importMode(path) == 2 and _addWebp(path):
		skip()


func _keep(path: String) -> bool:
	var keep := _files.has(path)
	if keep:
		if _hits.has(path):
			_hits[path] += 1
	else:
		for f in _folders:
			if path.begins_with(f):
				keep = true
				_hits[f] += 1
				break
	var bucket := _kept if keep else _skipped
	var dir := path.get_base_dir() + "/"
	bucket[dir] = bucket.get(dir, Vector2i.ZERO) + Vector2i(1, _sizeOf(path))
	return keep


## compress/mode of an imported texture (0 lossless, 1 lossy, 2 VRAM compressed, ...); -1 when unreadable.
static func _importMode(path: String) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(path + ".import") != OK:
		return -1
	return int(cfg.get_value("params", "compress/mode", -1))


## Packs the source image as a WebP PortableCompressedTexture2D + "<path>.remap" to it; false: leave the .ctex.
## Applies the import options that change pixels (fix alpha border, premultiply, size limit, mipmaps).
func _addWebp(path: String) -> bool:
	var key := ("%s|%s|%.3f" % [FileAccess.get_md5(path), FileAccess.get_md5(path + ".import"), _webpQuality]).md5_text()
	var cached := WEBP_CACHE + key + ".res"
	var bytes := FileAccess.get_file_as_bytes(cached) if FileAccess.file_exists(cached) else _encodeWebp(path, cached)
	if bytes.is_empty():
		return false
	var target := WEBP_DIR + path.md5_text() + ".res"
	add_file(target, bytes, false)
	add_file(path + ".remap", ("[remap]\n\npath=\"%s\"\n" % target).to_utf8_buffer(), false)
	_webpCount += Vector2i(1, bytes.size())
	return true


## Encodes the source image into `cached` and returns its bytes; empty: leave the VRAM texture.
func _encodeWebp(path: String, cached: String) -> PackedByteArray:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		push_warning("[WebExportFilter] cannot read %s, keeping the VRAM texture" % path)
		return PackedByteArray()
	var cfg := ConfigFile.new()
	cfg.load(path + ".import")
	if bool(cfg.get_value("params", "process/fix_alpha_border", true)):
		img.fix_alpha_edges()
	if bool(cfg.get_value("params", "process/premult_alpha", false)):
		img.premultiply_alpha()
	var limit := int(cfg.get_value("params", "process/size_limit", 0))
	if limit > 0 and maxi(img.get_width(), img.get_height()) > limit:
		var s := float(limit) / maxi(img.get_width(), img.get_height())
		img.resize(maxi(1, roundi(img.get_width() * s)), maxi(1, roundi(img.get_height() * s)), Image.INTERPOLATE_CUBIC)
	if bool(cfg.get_value("params", "mipmaps/generate", false)):
		img.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, _webpQuality)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WEBP_CACHE))
	if ResourceSaver.save(tex, cached) != OK:
		push_warning("[WebExportFilter] cannot encode %s, keeping the VRAM texture" % path)
		return PackedByteArray()
	return FileAccess.get_file_as_bytes(cached)


func _export_end() -> void:
	if not _web:
		return
	if _webp:
		print("[WebExportFilter] %d textures packed as WebP (%.1f MB)" % [_webpCount.x, _webpCount.y / 1048576.0])
	if _filtering:
		var k := _total(_kept)
		var s := _total(_skipped)
		print("[WebExportFilter] kept %d media files (%.1f MB source), skipped %d (%.1f MB)" % [k.x, k.y / 1048576.0, s.x, s.y / 1048576.0])
		for e in _hits:
			if _hits[e] == 0 and (e.ends_with("/") or isMedia(e)):
				push_warning("[WebExportFilter] profile line matches no media file: %s" % e)
		if _reportPath != "":
			_writeReport(k, s)
	_web = false


func _writeReport(k: Vector2i, s: Vector2i) -> void:
	var lines: PackedStringArray = [
		"Media (texture / sound) per folder, sizes of the source files (the pck holds them re-encoded).",
		"KEPT %d files %.1f MB, SKIPPED %d files %.1f MB" % [k.x, k.y / 1048576.0, s.x, s.y / 1048576.0],
	]
	if _webp:
		lines.append("WebP textures in the pck: %d, %.1f MB" % [_webpCount.x, _webpCount.y / 1048576.0])
	lines.append_array(["", "== KEPT (in the profile) — biggest first =="])
	lines.append_array(_rows(_kept))
	lines.append_array(["", "== SKIPPED (not in the profile) — add a folder line to the profile to pack it =="])
	lines.append_array(_rows(_skipped))
	var f := FileAccess.open(_reportPath, FileAccess.WRITE)
	if f == null:
		push_error("[WebExportFilter] cannot write %s" % _reportPath)
		return
	f.store_string("\n".join(lines) + "\n")


static func _rows(bucket: Dictionary[String, Vector2i]) -> PackedStringArray:
	var dirs := bucket.keys()
	dirs.sort_custom(func(a, b): return bucket[a].y > bucket[b].y)
	var out: PackedStringArray = []
	for d in dirs:
		out.append("%8.2f MB  %4d  %s" % [bucket[d].y / 1048576.0, bucket[d].x, d])
	return out


static func _total(bucket: Dictionary[String, Vector2i]) -> Vector2i:
	var t := Vector2i.ZERO
	for d in bucket:
		t += bucket[d]
	return t


static func _sizeOf(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f != null else 0
